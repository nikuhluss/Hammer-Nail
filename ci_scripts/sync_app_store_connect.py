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
LEADERBOARD_VENDOR_ID = "com.app.Hammer---Nail.highscores"
LEADERBOARD_REFERENCE_NAME = "Lifetime Nails Hammered"
LEADERBOARD_LOCALE_NAME = "Top Builders"
LEADERBOARD_SUFFIX = " nails"
LEADERBOARD_SUFFIX_SINGULAR = " nail"
LOCALE = "en-US"
NAME_MAX = 30
DESCRIPTION_MAX = 55
JWT_LIFETIME_SECONDS = 15 * 60

TYPE_MAP = {
    "Consumable": "CONSUMABLE",
    "NonConsumable": "NON_CONSUMABLE",
}

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_STOREKIT = ROOT / "Shop.storekit" / "Configuration.storekit"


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
        allow_statuses: Optional[set[int]] = None,
    ) -> tuple[int, Any]:
        method_u = method.upper()
        if self.dry_run and method_u in {"POST", "PATCH", "PUT", "DELETE"}:
            self._writes_blocked += 1
            print(f"  [dry-run] skip {method_u} {path}")
            return 0, {"dry_run": True, "method": method_u, "path": path, "body": json_body}

        url = path if path.startswith("http") else f"{API_BASE}{path}"
        if params:
            # Preserve filter[...] keys exactly.
            url = f"{url}?{urlencode(params, doseq=True)}"

        if self._request_fn is not None:
            response = self._request_fn(
                method_u,
                url,
                headers=self._headers(),
                json=json_body,
            )
        else:
            response = self.session.request(
                method_u,
                url,
                headers=self._headers(),
                json=json_body,
                timeout=60,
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
                "scoreRangeStart": "0",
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


def sync_product(
    client: ASCClient,
    app_id: str,
    product: ProductSpec,
    existing: dict[str, dict[str, Any]],
) -> ItemResult:
    key = product.product_id
    try:
        iap = existing.get(product.product_id)
        if iap is None:
            payload = build_iap_create_payload(app_id, product)
            status, body = client.post_json("/v2/inAppPurchases", payload)
            if client.dry_run:
                return ItemResult(key, "would-create", "IAP + localization + price")
            iap_id = body["data"]["id"]
            existing[product.product_id] = body["data"]
            iap_action = "created"
        else:
            iap_id = iap["id"]
            iap_action = "exists"

        loc_action = ensure_localization(client, iap_id, product)
        price_action = ensure_price_schedule(client, iap_id, product.usd_price)
        detail = f"iap={iap_action}; locale={loc_action}; price={price_action}"
        if iap_action == "created" or loc_action.endswith("created") or price_action.endswith("created"):
            status_label = "updated" if iap_action == "exists" else "created"
        elif any(x.startswith("would") for x in (iap_action, loc_action, price_action)):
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
        help="Preview creates/updates without POST/PATCH calls.",
    )
    parser.add_argument(
        "--storekit",
        type=Path,
        default=DEFAULT_STOREKIT,
        help="Path to Configuration.storekit (default: repo Shop.storekit config).",
    )
    return parser.parse_args(argv)


def run_sync(*, dry_run: bool, storekit_path: Path, client: Optional[ASCClient] = None) -> int:
    products = load_products(storekit_path)
    if len(products) != 13:
        raise SystemExit(f"Expected 13 products in StoreKit config, found {len(products)}")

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

    app_id = lookup_app_id(client)
    print(f"App ID:    {app_id}")

    existing = fetch_existing_iaps(client, app_id)
    print(f"Existing IAPs fetched: {len(existing)}")

    results: list[ItemResult] = []
    for product in products:
        print(f"\n→ {product.product_id} ({product.in_app_purchase_type}, ${product.usd_price})")
        result = sync_product(client, app_id, product, existing)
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
    return run_sync(dry_run=args.dry_run, storekit_path=args.storekit)


if __name__ == "__main__":
    raise SystemExit(main())
