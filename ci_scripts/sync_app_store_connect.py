#!/usr/bin/env python3
"""Idempotent App Store Connect sync for Hammer + Nail IAPs + Game Center leaderboard.

Reads product metadata from Shop.storekit/Configuration.storekit and creates or
verifies matching In-App Purchases and the lifetime high-score leaderboard via
the official App Store Connect REST API.

Never logs secret values or JWT tokens.
"""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import sys
import time
from dataclasses import dataclass
from decimal import Decimal, InvalidOperation
from pathlib import Path
from typing import Any, Callable, Optional
from urllib.parse import urlencode

import jwt
import requests

API_BASE = "https://api.appstoreconnect.apple.com"
BUNDLE_ID = "com.app.Hammer---Nail"
LEADERBOARD_VENDOR_ID = "com.app.Hammer_Nail.highscores"
LEADERBOARD_REFERENCE_NAME = "Lifetime Nails Hammered"
LEADERBOARD_LOCALE_NAME = "Top Builders"
LEADERBOARD_SUFFIX = " nails"
LEADERBOARD_SUFFIX_SINGULAR = " nail"
LOCALE = "en-US"
NAME_MAX = 30
DESCRIPTION_MAX = 55
JWT_LIFETIME_SECONDS = 15 * 60
IMAGE_POLL_ATTEMPTS = 8
IMAGE_POLL_DELAY_SECONDS = 1.0
# Delivery states that mean a usable promotional image is already on the IAP.
IMAGE_READY_STATES = frozenset({"COMPLETE", "UPLOADED", "APPROVED"})

TYPE_MAP = {
    "Consumable": "CONSUMABLE",
    "NonConsumable": "NON_CONSUMABLE",
}

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_STOREKIT = ROOT / "Shop.storekit" / "Configuration.storekit"
DEFAULT_ASC_IMAGES = ROOT / "ci_scripts" / "asc_iap_images"


@dataclass(frozen=True)
class ProductSpec:
    product_id: str
    reference_name: str
    display_name: str
    description: str
    in_app_purchase_type: str  # CONSUMABLE | NON_CONSUMABLE
    usd_price: str  # e.g. "0.99"

    @property
    def api_name(self) -> str:
        return clamp_text(self.display_name, NAME_MAX)

    @property
    def api_description(self) -> str:
        return clamp_text(self.description, DESCRIPTION_MAX)


@dataclass
class ItemResult:
    key: str
    status: str
    detail: str = ""


class ASCError(Exception):
    """App Store Connect API or sync error with optional Apple payload."""

    def __init__(self, message: str, *, status: Optional[int] = None, body: Any = None):
        super().__init__(message)
        self.status = status
        self.body = body


def clamp_text(value: str, limit: int) -> str:
    text = (value or "").strip()
    if len(text) <= limit:
        return text
    return text[:limit].rstrip()


def normalize_private_key(raw: str) -> str:
    """Accept raw PEM or base64-encoded PEM (with optional escaped newlines)."""
    text = (raw or "").strip().strip('"').strip("'")
    if not text:
        raise ValueError("APP_STORE_CONNECT_API_KEY_P8 is empty")

    expanded = text.replace("\\n", "\n")
    if "-----BEGIN" in expanded:
        return expanded.strip()

    cleaned = "".join(text.split())
    try:
        decoded_bytes = base64.b64decode(cleaned, validate=False)
        decoded = decoded_bytes.decode("utf-8").strip().replace("\\n", "\n")
    except (ValueError, UnicodeDecodeError) as exc:
        raise ValueError(
            "APP_STORE_CONNECT_API_KEY_P8 must be raw PEM or base64-encoded PEM"
        ) from exc

    if "-----BEGIN" not in decoded:
        raise ValueError(
            "APP_STORE_CONNECT_API_KEY_P8 decoded successfully but is not a PEM key"
        )
    return decoded.strip()


def generate_token(*, key_id: str, issuer_id: str, private_key_pem: str, now: Optional[int] = None) -> str:
    issued_at = int(now if now is not None else time.time())
    payload = {
        "iss": issuer_id,
        "iat": issued_at,
        "exp": issued_at + JWT_LIFETIME_SECONDS,
        "aud": "appstoreconnect-v1",
    }
    headers = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    return jwt.encode(payload, private_key_pem, algorithm="ES256", headers=headers)


def load_products(storekit_path: Path) -> list[ProductSpec]:
    data = json.loads(storekit_path.read_text(encoding="utf-8"))
    products = data.get("products") or []
    specs: list[ProductSpec] = []
    for raw in products:
        product_id = raw["productID"]
        sk_type = raw["type"]
        if sk_type not in TYPE_MAP:
            raise ValueError(f"Unsupported StoreKit type for {product_id}: {sk_type}")
        localizations = raw.get("localizations") or []
        en = next(
            (loc for loc in localizations if loc.get("locale") in ("en_US", "en-US")),
            None,
        )
        if en is None:
            raise ValueError(f"Missing en_US localization for {product_id}")
        price = str(raw["displayPrice"]).strip()
        # Normalize to two-decimal string for Apple customerPrice matching.
        price = format(Decimal(price), "f")
        if "." in price:
            whole, frac = price.split(".", 1)
            price = f"{whole}.{frac[:2].ljust(2, '0')}"
        else:
            price = f"{price}.00"
        specs.append(
            ProductSpec(
                product_id=product_id,
                reference_name=raw["referenceName"],
                display_name=en["displayName"],
                description=en["description"],
                in_app_purchase_type=TYPE_MAP[sk_type],
                usd_price=price,
            )
        )
    specs.sort(key=lambda p: p.product_id)
    return specs


def prices_equal(a: str, b: str) -> bool:
    try:
        return Decimal(str(a)) == Decimal(str(b))
    except (InvalidOperation, TypeError):
        return str(a).strip() == str(b).strip()


def format_apple_errors(body: Any) -> str:
    if not isinstance(body, dict):
        return str(body)
    errors = body.get("errors")
    if not isinstance(errors, list) or not errors:
        return json.dumps(body, sort_keys=True)[:500]
    parts = []
    for err in errors:
        if not isinstance(err, dict):
            parts.append(str(err))
            continue
        code = err.get("code", "?")
        title = err.get("title", "")
        detail = err.get("detail", "")
        parts.append(f"[{code}] {title}: {detail}".strip())
    return "; ".join(parts)


class ASCClient:
    def __init__(
        self,
        *,
        token: str,
        session: Optional[requests.Session] = None,
        dry_run: bool = False,
        request_fn: Optional[Callable[..., requests.Response]] = None,
    ):
        self.token = token
        self.session = session or requests.Session()
        self.dry_run = dry_run
        self._request_fn = request_fn
        self._writes_blocked = 0

    def _headers(self) -> dict[str, str]:
        return {
            "Authorization": f"Bearer {self.token}",
            "Content-Type": "application/json",
            "Accept": "application/json",
        }

    def request(
        self,
        method: str,
        path: str,
        *,
        params: Optional[dict[str, Any]] = None,
        json_body: Any = None,
        data: Optional[bytes] = None,
        headers: Optional[dict[str, str]] = None,
        allow_statuses: Optional[set[int]] = None,
    ) -> tuple[int, Any]:
        method_u = method.upper()
        if self.dry_run and method_u in {"POST", "PATCH", "PUT", "DELETE"}:
            self._writes_blocked += 1
            size_note = f" ({len(data)} bytes)" if data is not None else ""
            print(f"  [dry-run] skip {method_u} {path}{size_note}")
            return 0, {"dry_run": True, "method": method_u, "path": path, "body": json_body}

        url = path if path.startswith("http") else f"{API_BASE}{path}"
        if params:
            # Preserve filter[...] keys exactly.
            url = f"{url}?{urlencode(params, doseq=True)}"

        req_headers = dict(headers) if headers is not None else self._headers()

        if self._request_fn is not None:
            response = self._request_fn(
                method_u,
                url,
                headers=req_headers,
                json=json_body,
                data=data,
            )
        else:
            response = self.session.request(
                method_u,
                url,
                headers=req_headers,
                json=json_body,
                data=data,
                timeout=120,
            )

        status = response.status_code
        try:
            body: Any = response.json() if response.content else None
        except ValueError:
            body = response.text

        allowed = allow_statuses or set()
        if status >= 400 and status not in allowed:
            raise ASCError(
                f"{method_u} {path} failed ({status}): {format_apple_errors(body)}",
                status=status,
                body=body,
            )
        return status, body

    def get_json(self, path: str, *, params: Optional[dict[str, Any]] = None, allow_statuses: Optional[set[int]] = None) -> tuple[int, Any]:
        return self.request("GET", path, params=params, allow_statuses=allow_statuses)

    def post_json(self, path: str, json_body: Any) -> tuple[int, Any]:
        return self.request("POST", path, json_body=json_body)

    def patch_json(self, path: str, json_body: Any) -> tuple[int, Any]:
        return self.request("PATCH", path, json_body=json_body)

    def delete(self, path: str, *, allow_statuses: Optional[set[int]] = None) -> tuple[int, Any]:
        return self.request("DELETE", path, allow_statuses=allow_statuses)

    def put_bytes(
        self,
        url: str,
        data: bytes,
        *,
        headers: Optional[dict[str, str]] = None,
    ) -> tuple[int, Any]:
        """PUT raw bytes to an uploadOperations URL (usually unauthenticated / time-limited)."""
        return self.request("PUT", url, data=data, headers=headers or {})

    def paginate(self, path: str, *, params: Optional[dict[str, Any]] = None) -> list[dict[str, Any]]:
        items: list[dict[str, Any]] = []
        next_path: Optional[str] = path
        next_params = params
        while next_path:
            _status, body = self.get_json(next_path, params=next_params)
            data = (body or {}).get("data") or []
            if isinstance(data, list):
                items.extend(data)
            elif data:
                items.append(data)
            links = (body or {}).get("links") or {}
            nxt = links.get("next")
            if nxt:
                next_path = nxt
                next_params = None
            else:
                next_path = None
        return items


def build_iap_create_payload(app_id: str, product: ProductSpec) -> dict[str, Any]:
    return {
        "data": {
            "type": "inAppPurchases",
            "attributes": {
                "name": product.reference_name,
                "productId": product.product_id,
                "inAppPurchaseType": product.in_app_purchase_type,
            },
            "relationships": {
                "app": {
                    "data": {
                        "type": "apps",
                        "id": app_id,
                    }
                }
            },
        }
    }


def build_localization_payload(iap_id: str, product: ProductSpec) -> dict[str, Any]:
    return {
        "data": {
            "type": "inAppPurchaseLocalizations",
            "attributes": {
                "locale": LOCALE,
                "name": product.api_name,
                "description": product.api_description,
            },
            "relationships": {
                "inAppPurchaseV2": {
                    "data": {
                        "type": "inAppPurchases",
                        "id": iap_id,
                    }
                }
            },
        }
    }


def build_price_schedule_payload(iap_id: str, price_point_id: str) -> dict[str, Any]:
    price_ref = "${price1}"
    return {
        "data": {
            "type": "inAppPurchasePriceSchedules",
            "relationships": {
                "inAppPurchase": {
                    "data": {
                        "type": "inAppPurchases",
                        "id": iap_id,
                    }
                },
                "baseTerritory": {
                    "data": {
                        "type": "territories",
                        "id": "USA",
                    }
                },
                "manualPrices": {
                    "data": [
                        {
                            "type": "inAppPurchasePrices",
                            "id": price_ref,
                        }
                    ]
                },
            },
        },
        "included": [
            {
                "type": "inAppPurchasePrices",
                "id": price_ref,
                "attributes": {
                    "startDate": None,
                },
                "relationships": {
                    "inAppPurchaseV2": {
                        "data": {
                            "type": "inAppPurchases",
                            "id": iap_id,
                        }
                    },
                    "inAppPurchasePricePoint": {
                        "data": {
                            "type": "inAppPurchasePricePoints",
                            "id": price_point_id,
                        }
                    },
                },
            }
        ],
    }


def build_game_center_detail_payload(app_id: str) -> dict[str, Any]:
    return {
        "data": {
            "type": "gameCenterDetails",
            "relationships": {
                "app": {
                    "data": {
                        "type": "apps",
                        "id": app_id,
                    }
                }
            },
        }
    }


def build_leaderboard_payload(detail_id: str) -> dict[str, Any]:
    return {
        "data": {
            "type": "gameCenterLeaderboards",
            "attributes": {
                "vendorIdentifier": LEADERBOARD_VENDOR_ID,
                "referenceName": LEADERBOARD_REFERENCE_NAME,
                "defaultFormatter": "INTEGER",
                "submissionType": "BEST_SCORE",
                "scoreSortType": "DESC",
            },
            "relationships": {
                "gameCenterDetail": {
                    "data": {
                        "type": "gameCenterDetails",
                        "id": detail_id,
                    }
                }
            },
        }
    }


def build_leaderboard_localization_payload(leaderboard_id: str) -> dict[str, Any]:
    return {
        "data": {
            "type": "gameCenterLeaderboardLocalizations",
            "attributes": {
                "locale": LOCALE,
                "name": LEADERBOARD_LOCALE_NAME,
                "formatterSuffix": LEADERBOARD_SUFFIX,
                "formatterSuffixSingular": LEADERBOARD_SUFFIX_SINGULAR,
            },
            "relationships": {
                "gameCenterLeaderboard": {
                    "data": {
                        "type": "gameCenterLeaderboards",
                        "id": leaderboard_id,
                    }
                }
            },
        }
    }


def lookup_app_id(client: ASCClient, bundle_id: str = BUNDLE_ID) -> str:
    _status, body = client.get_json(
        "/v1/apps",
        params={"filter[bundleId]": bundle_id, "limit": "1"},
    )
    data = (body or {}).get("data") or []
    if not data:
        raise ASCError(f"No app found for bundle ID {bundle_id}")
    return data[0]["id"]


def fetch_existing_iaps(client: ASCClient, app_id: str) -> dict[str, dict[str, Any]]:
    items = client.paginate(
        f"/v1/apps/{app_id}/inAppPurchasesV2",
        params={"limit": "200"},
    )
    by_product: dict[str, dict[str, Any]] = {}
    for item in items:
        attrs = item.get("attributes") or {}
        product_id = attrs.get("productId")
        if product_id:
            by_product[product_id] = item
    return by_product


def ensure_localization(client: ASCClient, iap_id: str, product: ProductSpec) -> str:
    locs = client.paginate(
        f"/v2/inAppPurchases/{iap_id}/inAppPurchaseLocalizations",
        params={"limit": "50"},
    )
    for loc in locs:
        attrs = loc.get("attributes") or {}
        if attrs.get("locale") == LOCALE:
            return "exists"
    payload = build_localization_payload(iap_id, product)
    client.post_json("/v1/inAppPurchaseLocalizations", payload)
    return "created" if not client.dry_run else "would-create"


def find_usa_price_point_id(client: ASCClient, iap_id: str, usd_price: str) -> str:
    points = client.paginate(
        f"/v2/inAppPurchases/{iap_id}/pricePoints",
        params={"filter[territory]": "USA", "limit": "200"},
    )
    for point in points:
        attrs = point.get("attributes") or {}
        if prices_equal(attrs.get("customerPrice", ""), usd_price):
            return point["id"]
    raise ASCError(
        f"No USA price point matching customerPrice={usd_price} for IAP {iap_id}"
    )


def ensure_price_schedule(client: ASCClient, iap_id: str, usd_price: str) -> str:
    status, _body = client.get_json(
        f"/v2/inAppPurchases/{iap_id}/iapPriceSchedule",
        allow_statuses={404},
    )
    if status == 200:
        return "exists"
    if client.dry_run and status == 0:
        # dry-run GET still runs; 0 only for blocked writes
        pass
    price_point_id = find_usa_price_point_id(client, iap_id, usd_price)
    payload = build_price_schedule_payload(iap_id, price_point_id)
    client.post_json("/v1/inAppPurchasePriceSchedules", payload)
    return "created" if not client.dry_run else "would-create"


# ---------------------------------------------------------------------------
# In-App Purchase promotional images (payment sheet / App Store promotions)
# Never submits an IAP or version for App Review.
# ---------------------------------------------------------------------------


def image_delivery_state(attrs: dict[str, Any]) -> str:
    state = attrs.get("assetDeliveryState")
    if isinstance(state, dict):
        return str(state.get("state") or "").upper()
    if state:
        return str(state).upper()
    if attrs.get("uploaded") is True:
        return "UPLOADED"
    return ""


def image_matches_local(
    attrs: dict[str, Any],
    *,
    file_name: str,
    file_size: int,
    checksum: str,
) -> bool:
    """True when an existing ASC image looks like our local PNG (idempotent skip)."""
    remote_name = (attrs.get("fileName") or "").strip()
    remote_size = attrs.get("fileSize")
    remote_sum = (attrs.get("sourceFileChecksum") or "").strip().lower()
    name_ok = remote_name == file_name or remote_name.endswith(f"/{file_name}")
    size_ok = remote_size is not None and int(remote_size) == int(file_size)
    sum_ok = bool(remote_sum) and remote_sum == checksum.lower()
    if sum_ok:
        return True
    if name_ok and size_ok:
        return True
    return False


def parse_upload_operation_headers(raw: Any) -> dict[str, str]:
    headers: dict[str, str] = {}
    if not raw:
        return headers
    if isinstance(raw, dict):
        return {str(k): str(v) for k, v in raw.items()}
    if isinstance(raw, list):
        for item in raw:
            if not isinstance(item, dict):
                continue
            name = item.get("name") or item.get("Name")
            value = item.get("value") or item.get("Value")
            if name is not None and value is not None:
                headers[str(name)] = str(value)
    return headers


def execute_upload_operations(client: ASCClient, operations: list[dict[str, Any]], file_bytes: bytes) -> None:
    for op in operations:
        method = str(op.get("method") or "PUT").upper()
        url = op.get("url")
        if not url:
            raise ASCError("uploadOperation missing url")
        offset = int(op.get("offset") or 0)
        length = int(op.get("length") if op.get("length") is not None else (len(file_bytes) - offset))
        chunk = file_bytes[offset : offset + length]
        headers = parse_upload_operation_headers(op.get("requestHeaders"))
        if method != "PUT":
            raise ASCError(f"Unsupported uploadOperation method: {method}")
        client.put_bytes(str(url), chunk, headers=headers)


def list_images_for_iap(client: ASCClient, iap_id: str) -> list[dict[str, Any]]:
    """Collect promotional images from v2 and v1 list endpoints (best-effort)."""
    images: list[dict[str, Any]] = []
    seen: set[str] = set()

    for path in (
        f"/v2/inAppPurchases/{iap_id}/images",
        f"/v1/inAppPurchases/{iap_id}/images",
    ):
        status, body = client.get_json(path, params={"limit": "50"}, allow_statuses={404, 403, 409})
        if status >= 400:
            continue
        data = (body or {}).get("data") or []
        if isinstance(data, dict):
            data = [data]
        for item in data:
            image_id = item.get("id")
            if image_id and image_id in seen:
                continue
            if image_id:
                seen.add(image_id)
            images.append(item)
    return images


def find_matching_ready_image(
    images: list[dict[str, Any]],
    *,
    file_name: str,
    file_size: int,
    checksum: str,
) -> Optional[dict[str, Any]]:
    for image in images:
        attrs = image.get("attributes") or {}
        state = image_delivery_state(attrs)
        if state and state not in IMAGE_READY_STATES and state not in {"", "PROCESSING"}:
            # Still consider COMPLETE/UPLOADED only; ignore FAILED.
            if state in {"FAILED", "INVALID"}:
                continue
        if image_matches_local(attrs, file_name=file_name, file_size=file_size, checksum=checksum):
            if not state or state in IMAGE_READY_STATES or state == "PROCESSING":
                return image
    return None


def build_version_create_payload(iap_id: str) -> dict[str, Any]:
    return {
        "data": {
            "type": "inAppPurchaseVersions",
            "relationships": {
                "inAppPurchase": {
                    "data": {
                        "type": "inAppPurchases",
                        "id": iap_id,
                    }
                }
            },
        }
    }


def build_version_localization_payload(version_id: str, product: ProductSpec) -> dict[str, Any]:
    return {
        "data": {
            "type": "inAppPurchaseLocalizations",
            "attributes": {
                "locale": LOCALE,
                "name": product.api_name,
                "description": product.api_description,
            },
            "relationships": {
                "version": {
                    "data": {
                        "type": "inAppPurchaseVersions",
                        "id": version_id,
                    }
                }
            },
        }
    }


def build_v2_image_reserve_payload(version_id: str, file_name: str, file_size: int) -> dict[str, Any]:
    return {
        "data": {
            "type": "inAppPurchaseImages",
            "attributes": {
                "fileName": file_name,
                "fileSize": file_size,
            },
            "relationships": {
                "version": {
                    "data": {
                        "type": "inAppPurchaseVersions",
                        "id": version_id,
                    }
                }
            },
        }
    }


def build_v1_image_reserve_payload(iap_id: str, file_name: str, file_size: int) -> dict[str, Any]:
    return {
        "data": {
            "type": "inAppPurchaseImages",
            "attributes": {
                "fileName": file_name,
                "fileSize": file_size,
            },
            "relationships": {
                "inAppPurchase": {
                    "data": {
                        "type": "inAppPurchases",
                        "id": iap_id,
                    }
                }
            },
        }
    }


def ensure_version_english_localization(
    client: ASCClient,
    version_id: str,
    product: ProductSpec,
) -> str:
    """Ensure the draft version has en-US copy without overwriting an existing localization."""
    locs = client.paginate(
        f"/v1/inAppPurchaseVersions/{version_id}/localizations",
        params={"limit": "50"},
    )
    for loc in locs:
        attrs = loc.get("attributes") or {}
        if attrs.get("locale") == LOCALE:
            # Preserve whatever name/description Apple already has — never blank it out.
            return "exists"
    payload = build_version_localization_payload(version_id, product)
    # Prefer v2 create; fall back to v1 if needed.
    try:
        client.post_json("/v2/inAppPurchaseLocalizations", payload)
    except ASCError as exc:
        if exc.status not in {404, 403, 409}:
            raise
        client.post_json("/v1/inAppPurchaseLocalizations", payload)
    return "created" if not client.dry_run else "would-create"


def ensure_editable_iap_version(
    client: ASCClient,
    iap_id: str,
    product: ProductSpec,
) -> tuple[str, str]:
    """Reuse PREPARE_FOR_SUBMISSION draft or create one. Never submits for review."""
    status, body = client.get_json(
        f"/v2/inAppPurchases/{iap_id}/versions",
        params={"limit": "50", "include": "localizations"},
        allow_statuses={404, 403, 409},
    )
    if status in {404, 403, 409}:
        raise ASCError(
            f"v2 versions unavailable for IAP {iap_id} ({status})",
            status=status,
            body=body,
        )

    versions = (body or {}).get("data") or []
    draft = next(
        (
            v
            for v in versions
            if (v.get("attributes") or {}).get("state") == "PREPARE_FOR_SUBMISSION"
        ),
        None,
    )
    if draft is not None:
        version_id = draft["id"]
        ensure_version_english_localization(client, version_id, product)
        return version_id, "exists"

    payload = build_version_create_payload(iap_id)
    _status, created = client.post_json("/v1/inAppPurchaseVersions", payload)
    if client.dry_run:
        return "dry-run-version", "would-create"
    version_id = created["data"]["id"]
    ensure_version_english_localization(client, version_id, product)
    return version_id, "created"


def delete_version_images(client: ASCClient, version_id: str) -> int:
    """Remove images on a draft version so a replacement can be reserved (best-effort)."""
    removed = 0
    status, body = client.get_json(
        f"/v1/inAppPurchaseVersions/{version_id}/images",
        params={"limit": "50"},
        allow_statuses={404, 403},
    )
    if status >= 400:
        # Some tenants expose images only via include on the version resource.
        return 0
    data = (body or {}).get("data") or []
    if isinstance(data, dict):
        data = [data]
    for image in data:
        image_id = image.get("id")
        if not image_id:
            continue
        # Prefer v2 delete; fall back to v1.
        try:
            client.delete(f"/v2/inAppPurchaseImages/{image_id}", allow_statuses={404})
        except ASCError:
            client.delete(f"/v1/inAppPurchaseImages/{image_id}", allow_statuses={404})
        removed += 1
    return removed


def poll_image_delivery_state(
    client: ASCClient,
    image_id: str,
    *,
    api_prefix: str,
    attempts: Optional[int] = None,
    delay: Optional[float] = None,
) -> str:
    attempts_n = IMAGE_POLL_ATTEMPTS if attempts is None else attempts
    delay_s = IMAGE_POLL_DELAY_SECONDS if delay is None else delay
    last = ""
    for index in range(max(1, attempts_n)):
        _status, body = client.get_json(f"/{api_prefix}/inAppPurchaseImages/{image_id}")
        attrs = ((body or {}).get("data") or {}).get("attributes") or {}
        last = image_delivery_state(attrs) or "UNKNOWN"
        if last in IMAGE_READY_STATES or last in {"FAILED", "INVALID"}:
            return last
        if index + 1 < attempts_n and delay_s > 0 and not client.dry_run:
            time.sleep(delay_s)
    return last or "UNKNOWN"


def commit_image_upload(
    client: ASCClient,
    *,
    api_prefix: str,
    image_id: str,
    checksum: Optional[str] = None,
) -> None:
    attributes: dict[str, Any] = {"uploaded": True}
    if checksum and api_prefix == "v1":
        attributes["sourceFileChecksum"] = checksum
    payload = {
        "data": {
            "type": "inAppPurchaseImages",
            "id": image_id,
            "attributes": attributes,
        }
    }
    client.patch_json(f"/{api_prefix}/inAppPurchaseImages/{image_id}", payload)


def upload_iap_image_v2(
    client: ASCClient,
    *,
    iap_id: str,
    product: ProductSpec,
    file_name: str,
    file_bytes: bytes,
    checksum: str,
) -> str:
    version_id, version_action = ensure_editable_iap_version(client, iap_id, product)
    if version_id.startswith("dry-run"):
        return f"would-upload(v2;version={version_action})"

    # Replace any draft images so reserve does not 409 on a single-slot IAP.
    delete_version_images(client, version_id)

    reserve = build_v2_image_reserve_payload(version_id, file_name, len(file_bytes))
    _status, body = client.post_json("/v2/inAppPurchaseImages", reserve)
    if client.dry_run:
        return f"would-upload(v2;version={version_action})"

    image = (body or {}).get("data") or {}
    image_id = image.get("id")
    if not image_id:
        raise ASCError("v2 image reserve response missing id", body=body)
    attrs = image.get("attributes") or {}
    operations = attrs.get("uploadOperations") or []
    if not operations:
        raise ASCError("v2 image reserve response missing uploadOperations", body=body)

    execute_upload_operations(client, operations, file_bytes)
    commit_image_upload(client, api_prefix="v2", image_id=image_id)
    state = poll_image_delivery_state(client, image_id, api_prefix="v2")
    if state in {"FAILED", "INVALID"}:
        raise ASCError(f"v2 image upload ended in state={state} for {product.product_id}")
    return f"uploaded(v2;version={version_action};state={state})"


def upload_iap_image_v1(
    client: ASCClient,
    *,
    iap_id: str,
    product: ProductSpec,
    file_name: str,
    file_bytes: bytes,
    checksum: str,
) -> str:
    reserve = build_v1_image_reserve_payload(iap_id, file_name, len(file_bytes))
    _status, body = client.post_json("/v1/inAppPurchaseImages", reserve)
    if client.dry_run:
        return "would-upload(v1)"

    image = (body or {}).get("data") or {}
    image_id = image.get("id")
    if not image_id:
        raise ASCError("v1 image reserve response missing id", body=body)
    attrs = image.get("attributes") or {}
    operations = attrs.get("uploadOperations") or []
    if not operations:
        raise ASCError("v1 image reserve response missing uploadOperations", body=body)

    execute_upload_operations(client, operations, file_bytes)
    commit_image_upload(client, api_prefix="v1", image_id=image_id, checksum=checksum)
    state = poll_image_delivery_state(client, image_id, api_prefix="v1")
    if state in {"FAILED", "INVALID"}:
        raise ASCError(f"v1 image upload ended in state={state} for {product.product_id}")
    return f"uploaded(v1;state={state})"


def sync_iap_image(
    client: ASCClient,
    iap_id: str,
    product: ProductSpec,
    *,
    images_dir: Path,
    force: bool = False,
) -> str:
    """Upload or verify the promotional image for one IAP. Never submits for review."""
    image_path = images_dir / f"{product.product_id}.png"
    if not image_path.is_file():
        raise ASCError(f"Missing ASC image file: {image_path}")

    file_bytes = image_path.read_bytes()
    file_name = image_path.name
    file_size = len(file_bytes)
    checksum = hashlib.md5(file_bytes).hexdigest()

    existing_images = list_images_for_iap(client, iap_id)
    match = find_matching_ready_image(
        existing_images,
        file_name=file_name,
        file_size=file_size,
        checksum=checksum,
    )
    if match is not None and not force:
        return "exists"

    if client.dry_run:
        # Read-only preview: report intent without creating versions or uploading.
        if match is not None and force:
            return "would-replace"
        return "would-upload"

    # Prefer v2 (version-scoped) route; fall back to deprecated v1 when versions are rejected.
    try:
        return upload_iap_image_v2(
            client,
            iap_id=iap_id,
            product=product,
            file_name=file_name,
            file_bytes=file_bytes,
            checksum=checksum,
        )
    except ASCError as exc:
        if exc.status not in {404, 403, 409}:
            raise
        print(f"  v2 image route unavailable ({exc.status}); falling back to v1")
        return upload_iap_image_v1(
            client,
            iap_id=iap_id,
            product=product,
            file_name=file_name,
            file_bytes=file_bytes,
            checksum=checksum,
        )


def sync_product(
    client: ASCClient,
    app_id: str,
    product: ProductSpec,
    existing: dict[str, dict[str, Any]],
    *,
    images_dir: Optional[Path] = None,
    force_images: bool = False,
) -> ItemResult:
    key = product.product_id
    try:
        iap = existing.get(product.product_id)
        if iap is None:
            payload = build_iap_create_payload(app_id, product)
            status, body = client.post_json("/v2/inAppPurchases", payload)
            if client.dry_run:
                image_note = ""
                if images_dir is not None:
                    image_note = "; image=would-upload"
                return ItemResult(key, "would-create", f"IAP + localization + price{image_note}")
            iap_id = body["data"]["id"]
            existing[product.product_id] = body["data"]
            iap_action = "created"
        else:
            iap_id = iap["id"]
            iap_action = "exists"

        loc_action = ensure_localization(client, iap_id, product)
        price_action = ensure_price_schedule(client, iap_id, product.usd_price)
        image_action = "skipped"
        if images_dir is not None:
            image_action = sync_iap_image(
                client,
                iap_id,
                product,
                images_dir=images_dir,
                force=force_images,
            )
        detail = (
            f"iap={iap_action}; locale={loc_action}; price={price_action}; image={image_action}"
        )
        actions = (iap_action, loc_action, price_action, image_action)
        if iap_action == "created" or any(
            x.endswith("created") or x.startswith("uploaded") for x in actions
        ):
            status_label = "updated" if iap_action == "exists" else "created"
        elif any(x.startswith("would") for x in actions):
            status_label = "would-create"
        else:
            status_label = "ok"
        return ItemResult(key, status_label, detail)
    except ASCError as exc:
        return ItemResult(key, "error", str(exc))
    except Exception as exc:  # noqa: BLE001 - continue remaining items
        return ItemResult(key, "error", f"{type(exc).__name__}: {exc}")


def ensure_game_center_detail(client: ASCClient, app_id: str) -> tuple[str, str]:
    status, body = client.get_json(
        f"/v1/apps/{app_id}/gameCenterDetail",
        allow_statuses={404},
    )
    if status == 200 and body and body.get("data"):
        return body["data"]["id"], "exists"

    payload = build_game_center_detail_payload(app_id)
    _status, created = client.post_json("/v1/gameCenterDetails", payload)
    if client.dry_run:
        return "dry-run-detail", "would-create"
    return created["data"]["id"], "created"


def ensure_leaderboard(client: ASCClient, detail_id: str) -> tuple[str, str]:
    boards = client.paginate(
        f"/v1/gameCenterDetails/{detail_id}/gameCenterLeaderboards",
        params={"limit": "200"},
    )
    for board in boards:
        attrs = board.get("attributes") or {}
        if attrs.get("vendorIdentifier") == LEADERBOARD_VENDOR_ID:
            return board["id"], "exists"

    payload = build_leaderboard_payload(detail_id)
    _status, created = client.post_json("/v1/gameCenterLeaderboards", payload)
    if client.dry_run:
        return "dry-run-leaderboard", "would-create"
    return created["data"]["id"], "created"


def ensure_leaderboard_localization(client: ASCClient, leaderboard_id: str) -> str:
    locs = client.paginate(
        f"/v1/gameCenterLeaderboards/{leaderboard_id}/localizations",
        params={"limit": "50"},
    )
    for loc in locs:
        attrs = loc.get("attributes") or {}
        if attrs.get("locale") == LOCALE:
            return "exists"
    payload = build_leaderboard_localization_payload(leaderboard_id)
    client.post_json("/v1/gameCenterLeaderboardLocalizations", payload)
    return "created" if not client.dry_run else "would-create"


def sync_leaderboard(client: ASCClient, app_id: str) -> ItemResult:
    key = LEADERBOARD_VENDOR_ID
    try:
        detail_id, detail_action = ensure_game_center_detail(client, app_id)
        board_id, board_action = ensure_leaderboard(client, detail_id)
        loc_action = "skipped"
        if board_id and not board_id.startswith("dry-run"):
            loc_action = ensure_leaderboard_localization(client, board_id)
        elif client.dry_run and board_action.startswith("would"):
            loc_action = "would-create"
        detail = f"detail={detail_action}; board={board_action}; locale={loc_action}"
        if "error" in (detail_action, board_action, loc_action):
            status = "error"
        elif any(x.startswith("would") for x in (detail_action, board_action, loc_action)):
            status = "would-create"
        elif any(x == "created" for x in (detail_action, board_action, loc_action)):
            status = "created" if board_action == "created" else "updated"
        else:
            status = "ok"
        return ItemResult(key, status, detail)
    except ASCError as exc:
        return ItemResult(key, "error", str(exc))
    except Exception as exc:  # noqa: BLE001
        return ItemResult(key, "error", f"{type(exc).__name__}: {exc}")


def print_summary(results: list[ItemResult], *, stream=sys.stdout) -> None:
    print("", file=stream)
    print("Summary", file=stream)
    print(f"{'Item':<42} {'Status':<12} Detail", file=stream)
    print("-" * 90, file=stream)
    for item in results:
        print(f"{item.key:<42} {item.status:<12} {item.detail}", file=stream)


def write_github_summary(results: list[ItemResult], *, dry_run: bool) -> None:
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if not path:
        return
    lines = [
        f"## App Store Connect sync{' (dry-run)' if dry_run else ''}",
        "",
        "| Item | Status | Detail |",
        "| --- | --- | --- |",
    ]
    for item in results:
        detail = item.detail.replace("|", "\\|")
        lines.append(f"| `{item.key}` | {item.status} | {detail} |")
    failed = [r for r in results if r.status == "error"]
    lines.append("")
    if failed:
        lines.append(f"**Failed:** {len(failed)} item(s). See job logs for Apple error details.")
    else:
        lines.append("All items created or verified successfully.")
    with open(path, "a", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")


def require_env(name: str) -> str:
    value = os.environ.get(name, "").strip()
    if not value:
        raise SystemExit(
            f"Missing required environment variable `{name}`. "
            f"Add the GitHub Actions secret `{name}` under "
            "Settings → Secrets and variables → Actions, then re-run this workflow."
        )
    return value


def parse_args(argv: Optional[list[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Create/verify Hammer + Nail IAPs and Game Center leaderboard in App Store Connect."
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Preview creates/updates without POST/PATCH/PUT/DELETE calls.",
    )
    parser.add_argument(
        "--storekit",
        type=Path,
        default=DEFAULT_STOREKIT,
        help="Path to Configuration.storekit (default: repo Shop.storekit config).",
    )
    parser.add_argument(
        "--images-dir",
        type=Path,
        default=DEFAULT_ASC_IMAGES,
        help="Directory of App Store Connect IAP PNGs named <product_id>.png.",
    )
    parser.add_argument(
        "--skip-images",
        action="store_true",
        help="Do not upload or verify IAP promotional images.",
    )
    parser.add_argument(
        "--force-images",
        action="store_true",
        help="Re-upload IAP images even when a matching image already exists.",
    )
    return parser.parse_args(argv)


def run_sync(
    *,
    dry_run: bool,
    storekit_path: Path,
    client: Optional[ASCClient] = None,
    images_dir: Optional[Path] = DEFAULT_ASC_IMAGES,
    force_images: bool = False,
) -> int:
    products = load_products(storekit_path)
    if len(products) != 13:
        raise SystemExit(f"Expected 13 products in StoreKit config, found {len(products)}")

    if images_dir is not None:
        missing = [p.product_id for p in products if not (images_dir / f"{p.product_id}.png").is_file()]
        if missing:
            raise SystemExit(
                f"Missing ASC IAP images in {images_dir}: {', '.join(missing)}. "
                "Run: swift ci_scripts/generate_shop_artwork.swift --asc-only"
            )

    if client is None:
        key_id = require_env("APP_STORE_CONNECT_API_KEY_ID")
        issuer_id = require_env("APP_STORE_CONNECT_ISSUER_ID")
        raw_key = require_env("APP_STORE_CONNECT_API_KEY_P8")
        private_key = normalize_private_key(raw_key)
        token = generate_token(key_id=key_id, issuer_id=issuer_id, private_key_pem=private_key)
        client = ASCClient(token=token, dry_run=dry_run)
    else:
        client.dry_run = dry_run

    mode = "DRY-RUN" if dry_run else "LIVE"
    print(f"App Store Connect sync ({mode})")
    print(f"Bundle ID: {BUNDLE_ID}")
    print(f"StoreKit:  {storekit_path}")
    print(f"Products:  {len(products)}")
    if images_dir is not None:
        print(f"Images:    {images_dir} (force={force_images})")
    else:
        print("Images:    skipped")

    app_id = lookup_app_id(client)
    print(f"App ID:    {app_id}")

    existing = fetch_existing_iaps(client, app_id)
    print(f"Existing IAPs fetched: {len(existing)}")

    results: list[ItemResult] = []
    for product in products:
        print(f"\n→ {product.product_id} ({product.in_app_purchase_type}, ${product.usd_price})")
        result = sync_product(
            client,
            app_id,
            product,
            existing,
            images_dir=images_dir,
            force_images=force_images,
        )
        print(f"  {result.status}: {result.detail}")
        results.append(result)

    print("\n→ Game Center leaderboard")
    lb = sync_leaderboard(client, app_id)
    print(f"  {lb.status}: {lb.detail}")
    results.append(lb)

    print_summary(results)
    write_github_summary(results, dry_run=dry_run)

    failures = [r for r in results if r.status == "error"]
    if failures:
        print(f"\n{len(failures)} item(s) failed.", file=sys.stderr)
        return 1
    print("\nDone.")
    return 0


def main(argv: Optional[list[str]] = None) -> int:
    args = parse_args(argv)
    if not args.storekit.is_file():
        print(f"StoreKit configuration not found: {args.storekit}", file=sys.stderr)
        return 1
    images_dir: Optional[Path] = None if args.skip_images else args.images_dir
    return run_sync(
        dry_run=args.dry_run,
        storekit_path=args.storekit,
        images_dir=images_dir,
        force_images=args.force_images,
    )


if __name__ == "__main__":
    raise SystemExit(main())
