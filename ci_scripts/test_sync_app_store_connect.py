#!/usr/bin/env python3
"""Unit tests for sync_app_store_connect.py (no live App Store Connect calls)."""

from __future__ import annotations

import base64
import json
import sys
import unittest
from pathlib import Path
from urllib.parse import parse_qs, urlparse

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(Path(__file__).resolve().parent))

import sync_app_store_connect as sync  # noqa: E402

STOREKIT = ROOT / "Shop.storekit" / "Configuration.storekit"


def _valid_ec_pem() -> str:
    """Generate a real ephemeral ES256 private key for JWT encode tests."""
    from cryptography.hazmat.primitives import serialization
    from cryptography.hazmat.primitives.asymmetric import ec

    key = ec.generate_private_key(ec.SECP256R1())
    return key.private_bytes(
        encoding=serialization.Encoding.PEM,
        format=serialization.PrivateFormat.PKCS8,
        encryption_algorithm=serialization.NoEncryption(),
    ).decode("utf-8")


class LoadProductsTests(unittest.TestCase):
    def test_loads_all_thirteen_products(self):
        products = sync.load_products(STOREKIT)
        self.assertEqual(len(products), 13)
        ids = [p.product_id for p in products]
        self.assertEqual(
            set(ids),
            {
                "pro1",
                "bb1",
                "bb2",
                "bb3",
                "bb4",
                "ht1",
                "ho1",
                "hp1",
                "hy1",
                "hdb1",
                "hw1",
                "hbs1",
                "hsg1",
            },
        )

    def test_types_prices_and_localization_limits(self):
        products = {p.product_id: p for p in sync.load_products(STOREKIT)}

        self.assertEqual(products["pro1"].in_app_purchase_type, "NON_CONSUMABLE")
        self.assertEqual(products["pro1"].usd_price, "2.99")
        self.assertEqual(products["pro1"].reference_name, "Pro Hammer")
        self.assertEqual(products["pro1"].display_name, "Pro Hammer")

        self.assertEqual(products["bb1"].in_app_purchase_type, "CONSUMABLE")
        self.assertEqual(products["bb1"].usd_price, "1.99")
        self.assertEqual(products["bb4"].usd_price, "19.99")

        self.assertEqual(products["ht1"].in_app_purchase_type, "NON_CONSUMABLE")
        self.assertEqual(products["ht1"].usd_price, "0.99")
        self.assertEqual(products["ht1"].display_name, "Teal")

        for product in products.values():
            self.assertLessEqual(len(product.api_name), sync.NAME_MAX, product.product_id)
            self.assertLessEqual(
                len(product.api_description),
                sync.DESCRIPTION_MAX,
                product.product_id,
            )
            self.assertTrue(product.api_name)
            self.assertTrue(product.api_description)

        # Numeric Shop / ASC copy — exact grant amounts and Pro bonuses (≤ Apple's 55-char limit).
        self.assertIn("+500", products["bb1"].description)
        self.assertIn("+1,500", products["bb2"].description)
        self.assertIn("+4,000", products["bb3"].description)
        self.assertIn("+10,000", products["bb4"].description)
        self.assertIn("2×", products["pro1"].description)
        self.assertIn("16 hr", products["pro1"].description)
        self.assertLessEqual(len(products["pro1"].description), sync.DESCRIPTION_MAX)
        self.assertEqual(products["pro1"].api_description, products["pro1"].description)


class PemAndJwtTests(unittest.TestCase):
    def test_normalize_raw_pem(self):
        pem = _valid_ec_pem()
        self.assertIn("BEGIN PRIVATE KEY", sync.normalize_private_key(pem))

    def test_normalize_base64_pem(self):
        pem = _valid_ec_pem()
        encoded = base64.b64encode(pem.encode("utf-8")).decode("ascii")
        restored = sync.normalize_private_key(encoded)
        self.assertEqual(restored.strip(), pem.strip())

    def test_normalize_escaped_newlines(self):
        pem = _valid_ec_pem()
        escaped = pem.replace("\n", "\\n")
        restored = sync.normalize_private_key(escaped)
        self.assertIn("BEGIN PRIVATE KEY", restored)
        self.assertNotIn("\\n", restored)

    def test_generate_jwt_claims(self):
        pem = _valid_ec_pem()
        token = sync.generate_token(
            key_id="KEY1234567",
            issuer_id="ISSUER-UUID",
            private_key_pem=pem,
            now=1_700_000_000,
        )
        # Decode without verification to inspect claims (header still readable).
        header = jwt_header(token)
        claims = jwt_claims_unverified(token)
        self.assertEqual(header["alg"], "ES256")
        self.assertEqual(header["kid"], "KEY1234567")
        self.assertEqual(claims["iss"], "ISSUER-UUID")
        self.assertEqual(claims["aud"], "appstoreconnect-v1")
        self.assertEqual(claims["iat"], 1_700_000_000)
        self.assertEqual(claims["exp"], 1_700_000_000 + 15 * 60)


def jwt_header(token: str) -> dict:
    header_b64 = token.split(".")[0]
    padded = header_b64 + "=" * (-len(header_b64) % 4)
    return json.loads(base64.urlsafe_b64decode(padded))


def jwt_claims_unverified(token: str) -> dict:
    payload_b64 = token.split(".")[1]
    padded = payload_b64 + "=" * (-len(payload_b64) % 4)
    return json.loads(base64.urlsafe_b64decode(padded))


class FakeResponse:
    def __init__(self, status_code: int, payload):
        self.status_code = status_code
        self._payload = payload
        self.content = b"{}" if payload is not None else b""

    def json(self):
        if isinstance(self._payload, Exception):
            raise self._payload
        return self._payload


class IdempotentSyncTests(unittest.TestCase):
    def setUp(self):
        self.products = sync.load_products(STOREKIT)
        self.by_id = {p.product_id: p for p in self.products}
        self.calls: list[tuple[str, str, dict | None]] = []

    def _client(self, handler) -> sync.ASCClient:
        def request_fn(method, url, headers=None, json=None):
            parsed = urlparse(url)
            path = parsed.path
            self.calls.append((method, path, json))
            status, body = handler(method, path, parse_qs(parsed.query), json)
            return FakeResponse(status, body)

        return sync.ASCClient(token="test-token", dry_run=False, request_fn=request_fn)

    def test_create_payload_structure(self):
        product = self.by_id["bb2"]
        payload = sync.build_iap_create_payload("app-1", product)
        self.assertEqual(payload["data"]["type"], "inAppPurchases")
        self.assertEqual(payload["data"]["attributes"]["productId"], "bb2")
        self.assertEqual(payload["data"]["attributes"]["inAppPurchaseType"], "CONSUMABLE")
        self.assertEqual(payload["data"]["attributes"]["name"], "Medium Supply Crate")
        self.assertEqual(payload["data"]["relationships"]["app"]["data"]["id"], "app-1")

        loc = sync.build_localization_payload("iap-1", product)
        self.assertEqual(loc["data"]["attributes"]["locale"], "en-US")
        self.assertLessEqual(len(loc["data"]["attributes"]["name"]), 30)
        self.assertLessEqual(len(loc["data"]["attributes"]["description"]), 55)

        price = sync.build_price_schedule_payload("iap-1", "price-point-1")
        self.assertEqual(price["data"]["type"], "inAppPurchasePriceSchedules")
        self.assertEqual(
            price["data"]["relationships"]["baseTerritory"]["data"]["id"], "USA"
        )
        self.assertEqual(
            price["included"][0]["relationships"]["inAppPurchasePricePoint"]["data"]["id"],
            "price-point-1",
        )

        board = sync.build_leaderboard_payload("detail-1")
        vendor_id = board["data"]["attributes"]["vendorIdentifier"]
        self.assertEqual(vendor_id, sync.LEADERBOARD_VENDOR_ID)
        self.assertEqual(vendor_id, "com.app.Hammer_Nail.highscores")
        self.assertRegex(vendor_id, r"^[A-Za-z0-9_.]+$")
        attrs = board["data"]["attributes"]
        self.assertNotIn("scoreRangeStart", attrs)
        self.assertNotIn("scoreRangeEnd", attrs)
        self.assertEqual(attrs["defaultFormatter"], "INTEGER")
        self.assertEqual(attrs["submissionType"], "BEST_SCORE")
        self.assertEqual(attrs["scoreSortType"], "DESC")

    def test_skips_existing_iap_creates_missing_locale_and_price(self):
        product = self.by_id["ht1"]
        existing = {
            "ht1": {
                "type": "inAppPurchases",
                "id": "iap-ht1",
                "attributes": {"productId": "ht1"},
            }
        }

        def handler(method, path, query, body):
            if method == "GET" and path.endswith("/inAppPurchaseLocalizations"):
                return 200, {"data": []}
            if method == "POST" and path.endswith("/inAppPurchaseLocalizations"):
                self.assertEqual(body["data"]["attributes"]["name"], "Teal")
                return 201, {"data": {"id": "loc-1"}}
            if method == "GET" and path.endswith("/iapPriceSchedule"):
                return 404, {"errors": [{"status": "404"}]}
            if method == "GET" and "/pricePoints" in path:
                self.assertEqual(query.get("filter[territory]"), ["USA"])
                return 200, {
                    "data": [
                        {
                            "type": "inAppPurchasePricePoints",
                            "id": "pp-099",
                            "attributes": {"customerPrice": "0.99"},
                        }
                    ]
                }
            if method == "POST" and path.endswith("/inAppPurchasePriceSchedules"):
                self.assertEqual(
                    body["data"]["relationships"]["baseTerritory"]["data"]["id"], "USA"
                )
                return 201, {"data": {"id": "sched-1"}}
            self.fail(f"Unexpected call {method} {path}")

        client = self._client(handler)
        result = sync.sync_product(client, "app-1", product, existing)
        self.assertEqual(result.status, "updated")
        self.assertIn("iap=exists", result.detail)
        self.assertIn("locale=created", result.detail)
        self.assertIn("price=created", result.detail)
        methods = [c[0] for c in self.calls]
        self.assertNotIn(
            ("POST", "/v2/inAppPurchases"),
            [(m, p) for m, p, _ in self.calls],
        )
        self.assertIn("POST", methods)

    def test_creates_missing_iap_in_live_mode(self):
        product = self.by_id["pro1"]
        existing: dict = {}

        def handler(method, path, query, body):
            if method == "POST" and path.endswith("/v2/inAppPurchases"):
                self.assertEqual(body["data"]["attributes"]["productId"], "pro1")
                self.assertEqual(
                    body["data"]["attributes"]["inAppPurchaseType"], "NON_CONSUMABLE"
                )
                return 201, {
                    "data": {
                        "type": "inAppPurchases",
                        "id": "iap-pro1",
                        "attributes": {"productId": "pro1"},
                    }
                }
            if method == "GET" and path.endswith("/inAppPurchaseLocalizations"):
                return 200, {
                    "data": [
                        {
                            "id": "loc-en",
                            "attributes": {"locale": "en-US"},
                        }
                    ]
                }
            if method == "GET" and path.endswith("/iapPriceSchedule"):
                return 200, {"data": {"id": "sched-existing"}}
            self.fail(f"Unexpected call {method} {path}")

        client = self._client(handler)
        result = sync.sync_product(client, "app-1", product, existing)
        self.assertEqual(result.status, "created")
        self.assertIn("pro1", existing)

    def test_dry_run_skips_posts(self):
        product = self.by_id["bb1"]
        posts = []

        def handler(method, path, query, body):
            if method in {"POST", "PATCH", "PUT", "DELETE"}:
                posts.append((method, path))
            if method == "GET" and "/apps/" in path and path.endswith("/inAppPurchasesV2"):
                return 200, {"data": []}
            return 200, {"data": []}

        client = sync.ASCClient(
            token="t",
            dry_run=True,
            request_fn=lambda method, url, headers=None, json=None: FakeResponse(
                *handler(method, urlparse(url).path, parse_qs(urlparse(url).query), json)
            ),
        )
        result = sync.sync_product(client, "app-1", product, {})
        self.assertEqual(result.status, "would-create")
        self.assertEqual(posts, [])
        self.assertGreater(client._writes_blocked, 0)

    def test_leaderboard_skips_when_present(self):
        def handler(method, path, query, body):
            if method == "GET" and path.endswith("/gameCenterDetail"):
                return 200, {"data": {"type": "gameCenterDetails", "id": "gcd-1"}}
            if method == "GET" and path.endswith("/gameCenterLeaderboards"):
                return 200, {
                    "data": [
                        {
                            "id": "lb-1",
                            "attributes": {
                                "vendorIdentifier": sync.LEADERBOARD_VENDOR_ID
                            },
                        }
                    ]
                }
            if method == "GET" and path.endswith("/localizations"):
                return 200, {
                    "data": [{"id": "lbl-1", "attributes": {"locale": "en-US"}}]
                }
            self.fail(f"Unexpected call {method} {path}")

        client = self._client(handler)
        result = sync.sync_leaderboard(client, "app-1")
        self.assertEqual(result.status, "ok")
        self.assertTrue(all(c[0] == "GET" for c in self.calls))

    def test_leaderboard_creates_when_missing(self):
        def handler(method, path, query, body):
            if method == "GET" and path.endswith("/gameCenterDetail"):
                return 404, {"errors": [{"status": "404"}]}
            if method == "POST" and path.endswith("/gameCenterDetails"):
                return 201, {"data": {"id": "gcd-new"}}
            if method == "GET" and path.endswith("/gameCenterLeaderboards"):
                return 200, {"data": []}
            if method == "POST" and path.endswith("/gameCenterLeaderboards"):
                attrs = body["data"]["attributes"]
                vendor_id = attrs["vendorIdentifier"]
                self.assertEqual(vendor_id, sync.LEADERBOARD_VENDOR_ID)
                self.assertEqual(vendor_id, "com.app.Hammer_Nail.highscores")
                self.assertRegex(vendor_id, r"^[A-Za-z0-9_.]+$")
                # scoreRangeStart requires scoreRangeEnd; omit both for unlimited scores
                if "scoreRangeStart" in attrs:
                    self.assertIn("scoreRangeEnd", attrs)
                self.assertNotIn("scoreRangeStart", attrs)
                self.assertNotIn("scoreRangeEnd", attrs)
                self.assertEqual(attrs["scoreSortType"], "DESC")
                return 201, {"data": {"id": "lb-new"}}
            if method == "GET" and path.endswith("/localizations"):
                return 200, {"data": []}
            if method == "POST" and path.endswith("/gameCenterLeaderboardLocalizations"):
                attrs = body["data"]["attributes"]
                self.assertEqual(attrs["name"], "Top Builders")
                self.assertEqual(attrs["formatterSuffix"], " nails")
                self.assertEqual(attrs["formatterSuffixSingular"], " nail")
                return 201, {"data": {"id": "lbl-new"}}
            self.fail(f"Unexpected call {method} {path}")

        client = self._client(handler)
        result = sync.sync_leaderboard(client, "app-1")
        self.assertEqual(result.status, "created")


class PriceMatchTests(unittest.TestCase):
    def test_prices_equal(self):
        self.assertTrue(sync.prices_equal("0.99", "0.99"))
        self.assertTrue(sync.prices_equal("0.990", "0.99"))
        self.assertTrue(sync.prices_equal("19.99", "19.99"))
        self.assertFalse(sync.prices_equal("0.99", "1.99"))


if __name__ == "__main__":
    unittest.main()
