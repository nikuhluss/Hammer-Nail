#!/usr/bin/env python3
"""Idempotent App Store Connect sync for Hammer! IAPs, Game Center, and listing.

Reads product metadata from Shop.storekit/Configuration.storekit and creates or
verifies matching In-App Purchases, the lifetime high-score leaderboard,
Phase 4 Game Center achievements, and App Store name/subtitle
(appInfoLocalizations) via the official App Store Connect REST API.

Also runs pre-submission steps from asc_presubmission.py: name/subtitle verify,
privacy/support URLs, age rating, EU-excluded availability, Free price,
iCloud KVS capability, and screenshot upload.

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
# Keep in sync with AchievementID in Hammer + Nail/Phase4Catalog.swift
ACHIEVEMENTS: list[dict[str, Any]] = [
    {"vendor": "com.app.Hammer_Nail.achievement.firstJob", "name": "First Nail Home", "points": 5},
    {"vendor": "com.app.Hammer_Nail.achievement.birdhouse", "name": "Tiny Roof Pride", "points": 10},
    {"vendor": "com.app.Hammer_Nail.achievement.shed", "name": "Backyard Crown", "points": 15},
    {"vendor": "com.app.Hammer_Nail.achievement.cabin", "name": "Timberline Finish", "points": 20},
    {"vendor": "com.app.Hammer_Nail.achievement.workOrder", "name": "Repeat Contractor", "points": 10},
    {"vendor": "com.app.Hammer_Nail.achievement.wornGrip", "name": "Broken In", "points": 5},
    {"vendor": "com.app.Hammer_Nail.achievement.crewTen", "name": "Small Crew", "points": 10},
    {"vendor": "com.app.Hammer_Nail.achievement.goldenFive", "name": "Five Golden Catches", "points": 10},
    {"vendor": "com.app.Hammer_Nail.achievement.goldenTwentyFive", "name": "Golden Nail Ace", "points": 20},
    {"vendor": "com.app.Hammer_Nail.achievement.renovation", "name": "First House", "points": 15},
    {"vendor": "com.app.Hammer_Nail.achievement.nailsTenThousand", "name": "Ten Thousand Driven", "points": 15},
    {"vendor": "com.app.Hammer_Nail.achievement.nailsOneMillion", "name": "Million Nail Club", "points": 25},
]
LOCALE = "en-US"
NAME_MAX = 30
DESCRIPTION_MAX = 55
JWT_LIFETIME_SECONDS = 15 * 60
IMAGE_POLL_ATTEMPTS = 8
IMAGE_POLL_DELAY_SECONDS = 1.0
# Statuses that mean Apple rejected the version-based (v2) route for this IAP.
V2_REJECTED_STATUSES = {403, 404, 409}
IN_REVIEW_STATES = {"READY_FOR_REVIEW", "WAITING_FOR_REVIEW", "IN_REVIEW"}
IMAGE_UNUSABLE_STATES = {"AWAITING_UPLOAD", "FAILED"}
IMAGE_PENDING_STATES = {"", "AWAITING_UPLOAD", "UPLOAD_COMPLETE"}
# v1 images that are neither live nor in review, so a new upload may replace them.
V1_REPLACEABLE_STATES = {"AWAITING_UPLOAD", "FAILED", "PREPARE_FOR_SUBMISSION", "REJECTED"}

# Player-facing App Store Connect listing (appInfoLocalizations). ≤30 chars each.
APP_STORE_NAME = "Hammer! Idle Woodshop Clicker"
APP_STORE_SUBTITLE = "Drive Nails, Upgrade & Build"
# App Info is only writable while Apple has an editable record for the next submission.
APP_INFO_EDITABLE_STATES = {"PREPARE_FOR_SUBMISSION"}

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


def build_app_info_localization_create_payload(app_info_id: str) -> dict[str, Any]:
    return {
        "data": {
            "type": "appInfoLocalizations",
            "attributes": {
                "locale": LOCALE,
                "name": APP_STORE_NAME,
                "subtitle": APP_STORE_SUBTITLE,
            },
            "relationships": {
                "appInfo": {
                    "data": {
                        "type": "appInfos",
                        "id": app_info_id,
                    }
                }
            },
        }
    }


def build_app_info_localization_update_payload(localization_id: str) -> dict[str, Any]:
    return {
        "data": {
            "type": "appInfoLocalizations",
            "id": localization_id,
            "attributes": {
                "name": APP_STORE_NAME,
                "subtitle": APP_STORE_SUBTITLE,
            },
        }
    }


def find_editable_app_info(client: ASCClient, app_id: str) -> Optional[dict[str, Any]]:
    """Return the editable App Info record, if Apple currently has one."""
    items = client.paginate(
        f"/v1/apps/{app_id}/appInfos",
        params={"limit": "50"},
    )
    editable = [
        item
        for item in items
        if (item.get("attributes") or {}).get("state") in APP_INFO_EDITABLE_STATES
    ]
    if not editable:
        return None
    # Prefer the newest editable record when Apple returns more than one.
    return editable[0]


def sync_app_store_listing(client: ASCClient, app_id: str) -> ItemResult:
    """Idempotently set App Store name + en-US subtitle via appInfoLocalizations.

    Apple only allows these fields while an App Info version is editable
    (typically PREPARE_FOR_SUBMISSION). When nothing is editable, log clearly
    and return a non-error skipped status so the CI job stays green.
    """
    key = "app-info.en-US"
    assert len(APP_STORE_NAME) <= NAME_MAX, APP_STORE_NAME
    assert len(APP_STORE_SUBTITLE) <= NAME_MAX, APP_STORE_SUBTITLE

    try:
        app_info = find_editable_app_info(client, app_id)
        if app_info is None:
            message = (
                "No editable App Info (state PREPARE_FOR_SUBMISSION). "
                f"Skipping App Store name/subtitle sync — create or open a version "
                f"in App Store Connect to set name='{APP_STORE_NAME}' "
                f"subtitle='{APP_STORE_SUBTITLE}'."
            )
            print(f"  note: {message}")
            return ItemResult(key, "skipped", message)

        app_info_id = app_info["id"]
        state = (app_info.get("attributes") or {}).get("state", "?")
        locs = client.paginate(
            f"/v1/appInfos/{app_info_id}/appInfoLocalizations",
            params={"limit": "50"},
        )
        existing = next(
            (
                loc
                for loc in locs
                if (loc.get("attributes") or {}).get("locale") == LOCALE
            ),
            None,
        )

        if existing is None:
            payload = build_app_info_localization_create_payload(app_info_id)
            client.post_json("/v1/appInfoLocalizations", payload)
            detail = (
                f"created en-US name/subtitle on App Info {app_info_id} ({state}): "
                f"'{APP_STORE_NAME}' / '{APP_STORE_SUBTITLE}'"
            )
            return ItemResult(
                key,
                "would-create" if client.dry_run else "created",
                detail,
            )

        attrs = existing.get("attributes") or {}
        current_name = (attrs.get("name") or "").strip()
        current_subtitle = (attrs.get("subtitle") or "").strip()
        if current_name == APP_STORE_NAME and current_subtitle == APP_STORE_SUBTITLE:
            return ItemResult(
                key,
                "ok",
                f"en-US name/subtitle already set on App Info {app_info_id} ({state})",
            )

        loc_id = existing["id"]
        try:
            client.patch_json(
                f"/v1/appInfoLocalizations/{loc_id}",
                build_app_info_localization_update_payload(loc_id),
            )
        except ASCError as exc:
            # Apple returns 409 when the App Info stopped being editable mid-flight.
            if exc.status == 409:
                message = (
                    f"App Info localization not editable right now ({exc}). "
                    f"Skipping — set name='{APP_STORE_NAME}' "
                    f"subtitle='{APP_STORE_SUBTITLE}' when a version is in "
                    "Prepare for Submission."
                )
                print(f"  note: {message}")
                return ItemResult(key, "skipped", message)
            raise

        detail = (
            f"updated en-US name/subtitle on App Info {app_info_id} ({state}): "
            f"'{current_name}'→'{APP_STORE_NAME}', "
            f"'{current_subtitle}'→'{APP_STORE_SUBTITLE}'"
        )
        return ItemResult(
            key,
            "would-update" if client.dry_run else "updated",
            detail,
        )
    except ASCError as exc:
        return ItemResult(key, "error", str(exc))
    except Exception as exc:  # noqa: BLE001
        return ItemResult(key, "error", f"{type(exc).__name__}: {exc}")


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


class V2RouteUnavailable(ASCError):
    """The version-based image route was rejected before any image bytes were sent."""


def image_state(image: dict[str, Any]) -> str:
    """v2 images report assetDeliveryState.state; v1 images report a plain state."""
    attrs = image.get("attributes") or {}
    delivery = attrs.get("assetDeliveryState")
    if isinstance(delivery, dict):
        return str(delivery.get("state") or "").upper()
    return str(delivery or attrs.get("state") or "").upper()


def remote_image_name(product_id: str, checksum: str) -> str:
    """v2 images expose no checksum, so carry it in the file name to detect changed art."""
    return f"{product_id}-{checksum[:12]}.png"


def image_matches_local(image: dict[str, Any], *, file_name: str, file_size: int, checksum: str) -> bool:
    if image_state(image) in IMAGE_UNUSABLE_STATES:
        return False
    attrs = image.get("attributes") or {}
    remote_checksum = (attrs.get("sourceFileChecksum") or "").strip().lower()
    if remote_checksum:
        return remote_checksum == checksum
    return attrs.get("fileName") == file_name and attrs.get("fileSize") == file_size


def parse_upload_operation_headers(raw: Any) -> dict[str, str]:
    return {str(item["name"]): str(item["value"]) for item in raw or []}


def execute_upload_operations(client: ASCClient, operations: list[dict[str, Any]], file_bytes: bytes) -> None:
    for op in operations:
        method = str(op.get("method") or "PUT").upper()
        if method != "PUT":
            raise ASCError(f"Unsupported uploadOperation method: {method}")
        offset = int(op["offset"])
        chunk = file_bytes[offset : offset + int(op["length"])]
        client.put_bytes(op["url"], chunk, headers=parse_upload_operation_headers(op.get("requestHeaders")))


def build_version_create_payload(iap_id: str) -> dict[str, Any]:
    return {
        "data": {
            "type": "inAppPurchaseVersions",
            "relationships": {
                "inAppPurchase": {"data": {"type": "inAppPurchases", "id": iap_id}}
            },
        }
    }


def build_version_localization_payload(version_id: str, attributes: dict[str, Any]) -> dict[str, Any]:
    return {
        "data": {
            "type": "inAppPurchaseLocalizations",
            "attributes": attributes,
            "relationships": {
                "version": {"data": {"type": "inAppPurchaseVersions", "id": version_id}}
            },
        }
    }


def build_image_reserve_payload(
    relationship: str, resource_type: str, resource_id: str, file_name: str, file_size: int
) -> dict[str, Any]:
    return {
        "data": {
            "type": "inAppPurchaseImages",
            "attributes": {"fileName": file_name, "fileSize": file_size},
            "relationships": {
                relationship: {"data": {"type": resource_type, "id": resource_id}}
            },
        }
    }


def fetch_iap_versions(client: ASCClient, iap_id: str) -> Optional[list[dict[str, Any]]]:
    """Versions, newest first, with images and localizations resolved. None if v2 is unavailable."""
    status, body = client.get_json(
        f"/v2/inAppPurchases/{iap_id}/versions",
        params={
            "limit": "200",
            "include": "images,localizations",
            "limit[images]": "50",
            "limit[localizations]": "50",
        },
        allow_statuses=V2_REJECTED_STATUSES,
    )
    if status in V2_REJECTED_STATUSES:
        return None
    included = {(item["type"], item["id"]): item for item in (body or {}).get("included") or []}

    def related(version: dict[str, Any], name: str) -> list[dict[str, Any]]:
        refs = ((version.get("relationships") or {}).get(name) or {}).get("data") or []
        return [included[(ref["type"], ref["id"])] for ref in refs if (ref["type"], ref["id"]) in included]

    versions = [
        {
            "id": version["id"],
            "state": (version.get("attributes") or {}).get("state"),
            "number": int((version.get("attributes") or {}).get("version") or 0),
            "images": related(version, "images"),
            "localizations": related(version, "localizations"),
        }
        for version in (body or {}).get("data") or []
    ]
    return sorted(versions, key=lambda v: v["number"], reverse=True)


def current_iap_version(versions: list[dict[str, Any]]) -> Optional[dict[str, Any]]:
    """The editable draft if there is one, otherwise the newest version not yet replaced."""
    draft = next((v for v in versions if v["state"] == "PREPARE_FOR_SUBMISSION"), None)
    return draft or next((v for v in versions if v["state"] != "REPLACED_WITH_NEW_VERSION"), None)


def list_product_images(client: ASCClient, iap_id: str) -> list[dict[str, Any]]:
    status, body = client.get_json(
        f"/v2/inAppPurchases/{iap_id}/images",
        params={"limit": "50"},
        allow_statuses={404},
    )
    return [] if status == 404 else (body or {}).get("data") or []


def collect_localizations(
    client: ASCClient, iap_id: str, product: ProductSpec, versions: list[dict[str, Any]]
) -> dict[str, dict[str, Any]]:
    """Live copy for every locale. StoreKit copy is used only when Apple has no English."""
    live = [v for v in versions if v["state"] not in {"PREPARE_FOR_SUBMISSION", "REPLACED_WITH_NEW_VERSION"}]
    sources = list(live[0]["localizations"]) if live else []
    sources += client.paginate(
        f"/v2/inAppPurchases/{iap_id}/inAppPurchaseLocalizations", params={"limit": "50"}
    )
    by_locale: dict[str, dict[str, Any]] = {}
    for loc in sources:
        attrs = loc.get("attributes") or {}
        if attrs.get("locale") and attrs.get("name"):
            by_locale.setdefault(
                attrs["locale"],
                {key: attrs[key] for key in ("locale", "name", "description") if attrs.get(key)},
            )
    by_locale.setdefault(
        LOCALE, {"locale": LOCALE, "name": product.api_name, "description": product.api_description}
    )
    return by_locale


def ensure_draft_version(
    client: ASCClient, iap_id: str, product: ProductSpec, versions: list[dict[str, Any]]
) -> tuple[str, list[dict[str, Any]], str]:
    """Return (draft id, its images, action), with every known locale present on the draft."""
    # Read the copy first: a failed read must not leave behind an incomplete draft.
    localizations = collect_localizations(client, iap_id, product, versions)

    current = current_iap_version(versions)
    if current and current["state"] == "PREPARE_FOR_SUBMISSION":
        version_id, images, action = current["id"], current["images"], "exists"
    else:
        try:
            _status, created = client.post_json(
                "/v1/inAppPurchaseVersions", build_version_create_payload(iap_id)
            )
        except ASCError as exc:
            if exc.status in V2_REJECTED_STATUSES:
                raise V2RouteUnavailable(str(exc), status=exc.status, body=exc.body) from exc
            raise
        version_id, action = created["data"]["id"], "created"
        images = client.paginate(
            f"/v1/inAppPurchaseVersions/{version_id}/images", params={"limit": "50"}
        )

    present = {
        (loc.get("attributes") or {}).get("locale")
        for loc in client.paginate(
            f"/v1/inAppPurchaseVersions/{version_id}/localizations", params={"limit": "50"}
        )
    }
    for locale, attributes in localizations.items():
        if locale not in present:
            client.post_json(
                "/v2/inAppPurchaseLocalizations",
                build_version_localization_payload(version_id, attributes),
            )
    return version_id, images, action


def finish_image_upload(
    client: ASCClient, api: str, reserved: Any, file_bytes: bytes, checksum: Optional[str] = None
) -> str:
    """PUT the bytes, commit, then poll briefly. Returns the last state seen."""
    image = reserved["data"]
    path = f"/{api}/inAppPurchaseImages/{image['id']}"
    operations = (image.get("attributes") or {}).get("uploadOperations") or []
    if not operations:
        raise ASCError(f"{api} image reservation returned no uploadOperations", body=reserved)
    execute_upload_operations(client, operations, file_bytes)

    attributes: dict[str, Any] = {"uploaded": True}
    if checksum:
        attributes["sourceFileChecksum"] = checksum
    client.patch_json(
        path, {"data": {"type": "inAppPurchaseImages", "id": image["id"], "attributes": attributes}}
    )

    state = ""
    for attempt in range(IMAGE_POLL_ATTEMPTS):
        if attempt:
            time.sleep(IMAGE_POLL_DELAY_SECONDS)
        _status, body = client.get_json(path)
        state = image_state((body or {}).get("data") or {})
        if state == "FAILED":
            raise ASCError(f"{api} image processing failed for {path}", body=body)
        if state not in IMAGE_PENDING_STATES:
            break
    return state or "UNKNOWN"


def upload_iap_image_v2(
    client: ASCClient,
    iap_id: str,
    product: ProductSpec,
    versions: list[dict[str, Any]],
    file_name: str,
    file_bytes: bytes,
) -> str:
    version_id, old_images, action = ensure_draft_version(client, iap_id, product, versions)
    # Only a draft's images are removed here; the approved version keeps its own.
    for image in old_images:
        client.delete(f"/v2/inAppPurchaseImages/{image['id']}", allow_statuses={404})
    try:
        _status, reserved = client.post_json(
            "/v2/inAppPurchaseImages",
            build_image_reserve_payload(
                "version", "inAppPurchaseVersions", version_id, file_name, len(file_bytes)
            ),
        )
    except ASCError as exc:
        if exc.status in V2_REJECTED_STATUSES:
            raise V2RouteUnavailable(str(exc), status=exc.status, body=exc.body) from exc
        raise
    state = finish_image_upload(client, "v2", reserved, file_bytes)
    return f"uploaded(v2;version={action};state={state})"


def upload_iap_image_v1(
    client: ASCClient,
    iap_id: str,
    images: list[dict[str, Any]],
    file_name: str,
    file_bytes: bytes,
    checksum: str,
) -> str:
    for image in images:
        if image_state(image) in V1_REPLACEABLE_STATES:
            client.delete(f"/v1/inAppPurchaseImages/{image['id']}", allow_statuses={404})
    _status, reserved = client.post_json(
        "/v1/inAppPurchaseImages",
        build_image_reserve_payload(
            "inAppPurchase", "inAppPurchases", iap_id, file_name, len(file_bytes)
        ),
    )
    state = finish_image_upload(client, "v1", reserved, file_bytes, checksum)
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
    checksum = hashlib.md5(file_bytes).hexdigest()
    file_name = remote_image_name(product.product_id, checksum)

    def has_match(images: list[dict[str, Any]]) -> bool:
        return any(
            image_matches_local(i, file_name=file_name, file_size=len(file_bytes), checksum=checksum)
            for i in images
        )

    versions = fetch_iap_versions(client, iap_id)
    current = current_iap_version(versions or [])
    product_images = [] if current else list_product_images(client, iap_id)
    matched = has_match(current["images"] if current else product_images)
    if matched and not force:
        return "exists"
    if current and current["state"] in IN_REVIEW_STATES:
        raise ASCError(
            f"Version {current['id']} is {current['state']}; not changing its image. "
            "Re-run the sync once the review finishes."
        )
    if client.dry_run:
        return "would-replace" if matched else "would-upload"

    if versions is not None:
        try:
            return upload_iap_image_v2(client, iap_id, product, versions, file_name, file_bytes)
        except V2RouteUnavailable as exc:
            print(f"  v2 image route unavailable ({exc}); falling back to v1")
    else:
        print("  v2 versions unavailable; falling back to v1")

    product_images = list_product_images(client, iap_id)
    if has_match(product_images) and not force:
        return "exists"
    return upload_iap_image_v1(client, iap_id, product_images, file_name, file_bytes, checksum)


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


def build_achievement_payload(detail_id: str, spec: dict[str, Any]) -> dict[str, Any]:
    return {
        "data": {
            "type": "gameCenterAchievements",
            "attributes": {
                "vendorIdentifier": spec["vendor"],
                "referenceName": spec["name"],
                "points": int(spec["points"]),
                "showBeforeEarned": True,
                "repeatable": False,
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


def build_achievement_localization_payload(achievement_id: str, spec: dict[str, Any]) -> dict[str, Any]:
    return {
        "data": {
            "type": "gameCenterAchievementLocalizations",
            "attributes": {
                "locale": LOCALE,
                "name": spec["name"],
                "beforeEarnedDescription": spec["name"],
                "afterEarnedDescription": spec["name"],
            },
            "relationships": {
                "gameCenterAchievement": {
                    "data": {
                        "type": "gameCenterAchievements",
                        "id": achievement_id,
                    }
                }
            },
        }
    }


def sync_achievements(client: ASCClient, app_id: str) -> list[ItemResult]:
    results: list[ItemResult] = []
    try:
        detail_id, _detail_action = ensure_game_center_detail(client, app_id)
    except Exception as exc:  # noqa: BLE001
        return [ItemResult("achievements", "error", f"{type(exc).__name__}: {exc}")]

    existing = client.paginate(
        f"/v1/gameCenterDetails/{detail_id}/gameCenterAchievements",
        params={"limit": "200"},
    )
    by_vendor = {
        (item.get("attributes") or {}).get("vendorIdentifier"): item
        for item in existing
        if (item.get("attributes") or {}).get("vendorIdentifier")
    }

    for spec in ACHIEVEMENTS:
        key = spec["vendor"]
        try:
            if key in by_vendor:
                results.append(ItemResult(key, "ok", "exists"))
                continue
            payload = build_achievement_payload(detail_id, spec)
            _status, created = client.post_json("/v1/gameCenterAchievements", payload)
            if client.dry_run:
                results.append(ItemResult(key, "would-create", "achievement"))
                continue
            achievement_id = created["data"]["id"]
            loc_payload = build_achievement_localization_payload(achievement_id, spec)
            client.post_json("/v1/gameCenterAchievementLocalizations", loc_payload)
            results.append(ItemResult(key, "created", f"points={spec['points']}"))
        except ASCError as exc:
            results.append(ItemResult(key, "error", str(exc)))
        except Exception as exc:  # noqa: BLE001
            results.append(ItemResult(key, "error", f"{type(exc).__name__}: {exc}"))
    return results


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
        description=(
            "Create/verify Hammer! IAPs, Game Center, and App Store name/subtitle "
            "in App Store Connect."
        )
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Preview creates/updates without POST/PATCH/PUT/DELETE calls.",
    )
    parser.add_argument(
        "--audit",
        action="store_true",
        help="Only report what the App Store listing still needs. Changes nothing.",
    )
    parser.add_argument(
        "--launch",
        choices=["prepare", "gather", "submit"],
        default="",
        help="Fill in the listing; also gather a draft submission; or also send it to App Review.",
    )
    parser.add_argument("--build", default="", help="Build number to attach with --launch.")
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
    parser.add_argument(
        "--skip-presubmission",
        action="store_true",
        help="Skip age rating, availability, URLs, iCloud, screenshot steps.",
    )
    parser.add_argument(
        "--skip-screenshots",
        action="store_true",
        help="Skip App Store screenshot upload (other pre-submission steps still run).",
    )
    parser.add_argument(
        "--screenshots-dir",
        type=Path,
        default=ROOT / "ci_scripts" / "asc_screenshots",
        help="Directory with iphone69/ and ipad13/ PNG folders for ASC upload.",
    )
    return parser.parse_args(argv)


def run_sync(
    *,
    dry_run: bool,
    storekit_path: Path,
    client: Optional[ASCClient] = None,
    images_dir: Optional[Path] = DEFAULT_ASC_IMAGES,
    force_images: bool = False,
    skip_presubmission: bool = False,
    skip_screenshots: bool = False,
    screenshots_dir: Optional[Path] = None,
    audit: bool = False,
    launch: str = "",
    build: str = "",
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
    print(f"App Store name:     {APP_STORE_NAME} ({len(APP_STORE_NAME)} chars)")
    print(f"App Store subtitle: {APP_STORE_SUBTITLE} ({len(APP_STORE_SUBTITLE)} chars)")

    if audit:
        import asc_audit

        return asc_audit.run_audit(client, app_id)
    if launch:
        import asc_launch

        return asc_launch.run_launch(client, app_id, build=build, gather_items=launch == "gather", submit=launch == "submit")

    existing = fetch_existing_iaps(client, app_id)
    print(f"Existing IAPs fetched: {len(existing)}")

    results: list[ItemResult] = []

    print("\n→ App Store name + subtitle (appInfoLocalizations)")
    listing = sync_app_store_listing(client, app_id)
    print(f"  {listing.status}: {listing.detail}")
    results.append(listing)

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

    print("\n→ Game Center achievements (Phase 4)")
    for item in sync_achievements(client, app_id):
        print(f"  {item.status}: {item.key} ({item.detail})")
        results.append(item)

    if not skip_presubmission:
        import asc_presubmission as presub

        results.extend(
            presub.run_presubmission(
                client,
                app_id,
                screenshots_dir=screenshots_dir
                or (ROOT / "ci_scripts" / "asc_screenshots"),
                skip_screenshots=skip_screenshots,
            )
        )
    else:
        print("\n→ Pre-submission steps skipped (--skip-presubmission)")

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
        skip_presubmission=args.skip_presubmission,
        skip_screenshots=args.skip_screenshots,
        screenshots_dir=args.screenshots_dir,
        audit=args.audit,
        launch=args.launch,
        build=args.build,
    )


if __name__ == "__main__":
    raise SystemExit(main())
