#!/usr/bin/env python3
"""Unit tests for sync_app_store_connect.py (no live App Store Connect calls)."""

from __future__ import annotations

import base64
import hashlib
import json
import sys
import unittest
from pathlib import Path
from unittest import mock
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
        def request_fn(method, url, headers=None, json=None, data=None):
            parsed = urlparse(url)
            path = parsed.path
            self.calls.append((method, path, json, data))
            status, body = handler(method, path, parse_qs(parsed.query), json, data)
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

        def handler(method, path, query, body, data=None):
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
        result = sync.sync_product(client, "app-1", product, existing, images_dir=None)
        self.assertEqual(result.status, "updated")
        self.assertIn("iap=exists", result.detail)
        self.assertIn("locale=created", result.detail)
        self.assertIn("price=created", result.detail)
        methods = [c[0] for c in self.calls]
        self.assertNotIn(
            ("POST", "/v2/inAppPurchases"),
            [(m, p) for m, p, *_ in self.calls],
        )
        self.assertIn("POST", methods)

    def test_creates_missing_iap_in_live_mode(self):
        product = self.by_id["pro1"]
        existing: dict = {}

        def handler(method, path, query, body, data=None):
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
        result = sync.sync_product(client, "app-1", product, existing, images_dir=None)
        self.assertEqual(result.status, "created")
        self.assertIn("pro1", existing)

    def test_dry_run_skips_posts(self):
        product = self.by_id["bb1"]
        posts = []

        def handler(method, path, query, body, data=None):
            if method in {"POST", "PATCH", "PUT", "DELETE"}:
                posts.append((method, path))
            if method == "GET" and "/apps/" in path and path.endswith("/inAppPurchasesV2"):
                return 200, {"data": []}
            return 200, {"data": []}

        client = sync.ASCClient(
            token="t",
            dry_run=True,
            request_fn=lambda method, url, headers=None, json=None, data=None: FakeResponse(
                *handler(method, urlparse(url).path, parse_qs(urlparse(url).query), json, data)
            ),
        )
        result = sync.sync_product(client, "app-1", product, {}, images_dir=None)
        self.assertEqual(result.status, "would-create")
        self.assertEqual(posts, [])
        self.assertGreater(client._writes_blocked, 0)

    def test_leaderboard_skips_when_present(self):
        def handler(method, path, query, body, data=None):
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
        def handler(method, path, query, body, data=None):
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


class AscIapImageFileTests(unittest.TestCase):
    """Committed promotional PNGs must meet App Store Connect image rules."""

    REQUIRED_IDS = [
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
    ]

    def test_all_thirteen_asc_images_are_1024_rgb_no_alpha(self):
        import struct

        root = sync.DEFAULT_ASC_IMAGES
        self.assertTrue(root.is_dir(), f"Missing {root}")
        for product_id in self.REQUIRED_IDS:
            path = root / f"{product_id}.png"
            self.assertTrue(path.is_file(), f"Missing {path}")
            data = path.read_bytes()
            self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
            self.assertEqual(data[12:16], b"IHDR")
            width, height, bit_depth, color_type = struct.unpack(">IIBB", data[16:26])
            self.assertEqual((width, height), (1024, 1024), product_id)
            self.assertEqual(bit_depth, 8, product_id)
            # PNG color type 2 = RGB (no alpha). Type 6 = RGBA (rejected by ASC).
            self.assertEqual(color_type, 2, f"{product_id} must be RGB without alpha")


class FakeStore:
    """Stateful stand-in for the App Store Connect IAP version and image endpoints."""

    UPLOAD_HOST = "upload.example.test"

    def __init__(self):
        self.versions: list[dict] = []
        self.version_images: dict[str, list[dict]] = {}
        self.version_locs: dict[str, list[dict]] = {}
        self.product_images: list[dict] = []
        self.product_locs: list[dict] = []
        self.fail: dict[tuple[str, str], int] = {}
        self.calls: list[tuple[str, str]] = []
        self.uploaded = b""
        self.upload_headers: list[dict] = []
        self.commits: list[dict] = []
        self.next_id = 0

    def add_version(self, version_id, state, number, locs=(), images=()):
        self.versions.append(
            {
                "type": "inAppPurchaseVersions",
                "id": version_id,
                "attributes": {"state": state, "version": number},
            }
        )
        self.version_locs[version_id] = list(locs)
        self.version_images[version_id] = list(images)

    def new_id(self, prefix):
        self.next_id += 1
        return f"{prefix}-{self.next_id}"

    def all_images(self):
        return self.product_images + [i for group in self.version_images.values() for i in group]

    def request(self, method, url, headers=None, json=None, data=None):
        parsed = urlparse(url)
        path = parsed.path
        self.calls.append((method, path))
        if parsed.netloc == self.UPLOAD_HOST:
            self.upload_headers.append(headers)
            self.uploaded += data
            return FakeResponse(200, None)
        if (method, path) in self.fail:
            return FakeResponse(self.fail[(method, path)], {"errors": []})
        return FakeResponse(*self.route(method, path, json))

    def route(self, method, path, body):
        tail = path.rsplit("/", 1)[-1]
        if method == "GET" and tail == "versions":
            return 200, self.versions_body()
        if method == "GET" and "/inAppPurchaseVersions/" in path:
            version_id = path.split("/")[3]
            source = self.version_images if tail == "images" else self.version_locs
            return 200, {"data": source[version_id]}
        if method == "GET" and tail == "images":
            return 200, {"data": self.product_images}
        if method == "GET" and tail == "inAppPurchaseLocalizations":
            return 200, {"data": self.product_locs}
        if method == "POST" and path == "/v1/inAppPurchaseVersions":
            version_id = self.new_id("ver")
            self.add_version(version_id, "PREPARE_FOR_SUBMISSION", 99)
            return 201, {"data": self.versions[-1]}
        if method == "POST" and path == "/v2/inAppPurchaseLocalizations":
            version_id = body["data"]["relationships"]["version"]["data"]["id"]
            attrs = body["data"]["attributes"]
            self.version_locs[version_id].append(localization(**attrs))
            return 201, {"data": {"id": "loc"}}
        if method == "POST" and tail == "inAppPurchaseImages":
            return 201, {"data": self.reserve(path, body["data"])}
        if "/inAppPurchaseImages/" in path:
            image = next(i for i in self.all_images() if i["id"] == tail)
            if method == "DELETE":
                for group in [self.product_images, *self.version_images.values()]:
                    group[:] = [i for i in group if i["id"] != tail]
                return 204, None
            if method == "PATCH":
                self.commits.append(body["data"]["attributes"])
                if path.startswith("/v1/"):
                    image["attributes"]["state"] = "PREPARE_FOR_SUBMISSION"
                    image["attributes"]["sourceFileChecksum"] = body["data"]["attributes"][
                        "sourceFileChecksum"
                    ]
                else:
                    image["attributes"]["assetDeliveryState"] = {"state": "COMPLETE"}
            return 200, {"data": image}
        raise AssertionError(f"Unexpected call {method} {path}")

    def reserve(self, path, data):
        size = data["attributes"]["fileSize"]
        half = size // 2
        image = {
            "type": "inAppPurchaseImages",
            "id": self.new_id("img"),
            "attributes": {
                **data["attributes"],
                "uploadOperations": [
                    {
                        "method": "PUT",
                        "url": f"https://{self.UPLOAD_HOST}/{offset}",
                        "offset": offset,
                        "length": length,
                        "requestHeaders": [{"name": "Content-Type", "value": "image/png"}],
                    }
                    for offset, length in ((0, half), (half, size - half))
                ],
            },
        }
        if path.startswith("/v2/"):
            self.version_images[data["relationships"]["version"]["data"]["id"]].append(image)
        else:
            assert data["relationships"]["inAppPurchase"]["data"]["id"] == "iap-bb2"
            self.product_images.append(image)
        return image

    def versions_body(self):
        data, included = [], []
        for version in self.versions:
            images = self.version_images[version["id"]]
            locs = self.version_locs[version["id"]]
            included += images + locs
            data.append(
                {
                    **version,
                    "relationships": {
                        "images": {"data": [{"type": i["type"], "id": i["id"]} for i in images]},
                        "localizations": {"data": [{"type": x["type"], "id": x["id"]} for x in locs]},
                    },
                }
            )
        return {"data": data, "included": included}


def localization(locale, name, description="Text"):
    return {
        "type": "inAppPurchaseLocalizations",
        "id": f"loc-{locale}-{name}",
        "attributes": {"locale": locale, "name": name, "description": description},
    }


class IapImageSyncTests(unittest.TestCase):
    def setUp(self):
        self.product = {p.product_id: p for p in sync.load_products(STOREKIT)}["bb2"]
        self.png = (sync.DEFAULT_ASC_IMAGES / "bb2.png").read_bytes()
        self.checksum = hashlib.md5(self.png).hexdigest()
        self.store = FakeStore()
        patcher = mock.patch.object(sync, "IMAGE_POLL_DELAY_SECONDS", 0)
        patcher.start()
        self.addCleanup(patcher.stop)

    def tearDown(self):
        for method, path in self.store.calls:
            self.assertNotRegex(path, r"(?i)submission", f"{method} {path} submits for review")

    def sync(self, *, dry_run=False, force=False):
        client = sync.ASCClient(token="t", dry_run=dry_run, request_fn=self.store.request)
        return sync.sync_iap_image(
            client, "iap-bb2", self.product, images_dir=sync.DEFAULT_ASC_IMAGES, force=force
        )

    def writes(self):
        return [c for c in self.store.calls if c[0] != "GET"]

    def image(self, **overrides):
        attrs = {
            "fileName": sync.remote_image_name("bb2", self.checksum),
            "fileSize": len(self.png),
            "assetDeliveryState": {"state": "COMPLETE"},
            **overrides,
        }
        return {"type": "inAppPurchaseImages", "id": "img-old", "attributes": attrs}

    def locales(self, version_id):
        return {
            x["attributes"]["locale"]: x["attributes"]["name"]
            for x in self.store.version_locs[version_id]
        }

    def test_uploads_to_existing_draft_and_second_run_skips(self):
        self.store.add_version("draft", "PREPARE_FOR_SUBMISSION", 1, [localization("en-US", "Edited")])
        self.assertEqual(self.sync(), "uploaded(v2;version=exists;state=COMPLETE)")
        self.assertEqual(self.store.uploaded, self.png)
        self.assertEqual(self.store.commits, [{"uploaded": True}])
        self.assertEqual(self.locales("draft"), {"en-US": "Edited"})
        self.assertNotIn(("POST", "/v1/inAppPurchaseVersions"), self.store.calls)

        self.store.calls.clear()
        self.assertEqual(self.sync(), "exists")
        self.assertEqual(self.writes(), [])

    def test_upload_urls_never_receive_the_api_token(self):
        self.store.add_version("draft", "PREPARE_FOR_SUBMISSION", 1)
        self.sync()
        self.assertEqual(self.store.upload_headers, [{"Content-Type": "image/png"}] * 2)

    def test_new_draft_copies_live_copy_for_every_locale(self):
        self.store.add_version(
            "old", "REPLACED_WITH_NEW_VERSION", 1, [localization("en-US", "Ancient")]
        )
        self.store.add_version(
            "live",
            "APPROVED",
            2,
            [localization("en-US", "Custom Crate"), localization("fr-FR", "Caisse")],
        )
        self.store.product_locs = [
            localization("en-US", "Product Copy"),
            localization("de-DE", "Kiste"),
        ]
        self.assertIn("version=created", self.sync())
        self.assertEqual(
            self.locales("ver-1"),
            {"en-US": "Custom Crate", "fr-FR": "Caisse", "de-DE": "Kiste"},
        )

    def test_storekit_copy_is_used_only_when_apple_has_none(self):
        self.sync()
        self.assertEqual(self.locales("ver-1"), {"en-US": self.product.api_name})

    def test_failed_localization_read_creates_no_draft(self):
        self.store.add_version("live", "APPROVED", 1)
        self.store.fail[("GET", "/v2/inAppPurchases/iap-bb2/inAppPurchaseLocalizations")] = 500
        with self.assertRaises(sync.ASCError):
            self.sync()
        self.assertEqual(self.writes(), [])

    def test_skips_when_approved_version_has_image(self):
        self.store.add_version("live", "APPROVED", 1, images=[self.image()])
        self.assertEqual(self.sync(), "exists")
        self.assertEqual(self.writes(), [])

    def test_changed_art_replaces_draft_image(self):
        old = self.image(fileName=sync.remote_image_name("bb2", "0" * 32))
        self.store.add_version("draft", "PREPARE_FOR_SUBMISSION", 1, images=[old])
        self.assertIn("uploaded(v2", self.sync())
        self.assertNotIn("img-old", [i["id"] for i in self.store.version_images["draft"]])

    def test_unfinished_upload_is_not_a_match(self):
        for state in ("AWAITING_UPLOAD", "FAILED"):
            with self.subTest(state=state):
                self.store = FakeStore()
                self.store.add_version(
                    "draft",
                    "PREPARE_FOR_SUBMISSION",
                    1,
                    images=[self.image(assetDeliveryState={"state": state})],
                )
                self.assertIn("uploaded(v2", self.sync())

    def test_force_replaces_a_matching_image(self):
        self.store.add_version("draft", "PREPARE_FOR_SUBMISSION", 1, images=[self.image()])
        self.assertEqual(self.sync(dry_run=True, force=True), "would-replace")
        self.assertEqual(self.writes(), [])
        self.assertIn("uploaded(v2", self.sync(force=True))
        self.assertEqual(len(self.store.version_images["draft"]), 1)

    def test_version_in_review_is_left_alone(self):
        self.store.add_version("review", "IN_REVIEW", 1)
        with self.assertRaisesRegex(sync.ASCError, "IN_REVIEW"):
            self.sync()
        self.assertEqual(self.writes(), [])

    def test_dry_run_is_read_only(self):
        self.store.add_version("live", "APPROVED", 1)
        self.assertEqual(self.sync(dry_run=True), "would-upload")
        self.assertEqual(self.writes(), [])

    def test_falls_back_to_v1_when_v2_is_rejected(self):
        for route in (
            ("GET", "/v2/inAppPurchases/iap-bb2/versions"),
            ("POST", "/v1/inAppPurchaseVersions"),
            ("POST", "/v2/inAppPurchaseImages"),
        ):
            for status in (403, 404, 409):
                with self.subTest(route=route, status=status):
                    self.store = FakeStore()
                    self.store.fail[route] = status
                    self.assertEqual(self.sync(), "uploaded(v1;state=PREPARE_FOR_SUBMISSION)")
                    self.assertEqual(self.store.uploaded, self.png)
                    self.assertEqual(
                        self.store.commits,
                        [{"uploaded": True, "sourceFileChecksum": self.checksum}],
                    )
                    self.store.calls.clear()
                    self.assertEqual(self.sync(), "exists")
                    self.assertNotIn("PUT", [m for m, _ in self.store.calls])

    def test_server_error_does_not_fall_back(self):
        self.store.fail[("POST", "/v2/inAppPurchaseImages")] = 500
        with self.assertRaises(sync.ASCError):
            self.sync()
        self.assertNotIn(("POST", "/v1/inAppPurchaseImages"), self.store.calls)


class AppStoreListingSyncTests(unittest.TestCase):
    """App Store name/subtitle via appInfoLocalizations (no live ASC calls)."""

    def setUp(self):
        self.calls = []

    def _client(self, handler) -> sync.ASCClient:
        def request_fn(method, url, headers=None, json=None, data=None):
            parsed = urlparse(url)
            path = parsed.path
            query = parse_qs(parsed.query)
            self.calls.append((method, path, query, json, data))
            status, payload = handler(method, path, query, json, data)
            return FakeResponse(status, payload)

        return sync.ASCClient(token="test-token", dry_run=False, request_fn=request_fn)

    def test_name_and_subtitle_within_apple_limits(self):
        self.assertEqual(sync.APP_STORE_NAME, "Hammer! Idle Woodshop Clicker")
        self.assertEqual(sync.APP_STORE_SUBTITLE, "Drive Nails, Upgrade & Build")
        self.assertLessEqual(len(sync.APP_STORE_NAME), sync.NAME_MAX)
        self.assertLessEqual(len(sync.APP_STORE_SUBTITLE), sync.NAME_MAX)
        self.assertEqual(len(sync.APP_STORE_NAME), 29)
        self.assertEqual(len(sync.APP_STORE_SUBTITLE), 28)

    def test_skips_when_no_editable_app_info(self):
        def handler(method, path, query, body, data=None):
            if method == "GET" and path.endswith("/appInfos"):
                return 200, {
                    "data": [
                        {
                            "id": "info-live",
                            "attributes": {"state": "READY_FOR_DISTRIBUTION"},
                        }
                    ]
                }
            self.fail(f"Unexpected call {method} {path}")

        client = self._client(handler)
        result = sync.sync_app_store_listing(client, "app-1")
        self.assertEqual(result.status, "skipped")
        self.assertIn("No editable App Info", result.detail)
        self.assertTrue(all(c[0] == "GET" for c in self.calls))

    def test_updates_existing_en_us_localization(self):
        patches = []

        def handler(method, path, query, body, data=None):
            if method == "GET" and path.endswith("/appInfos"):
                return 200, {
                    "data": [
                        {
                            "id": "info-edit",
                            "attributes": {"state": "PREPARE_FOR_SUBMISSION"},
                        }
                    ]
                }
            if method == "GET" and path.endswith("/appInfoLocalizations"):
                return 200, {
                    "data": [
                        {
                            "id": "loc-1",
                            "attributes": {
                                "locale": "en-US",
                                "name": "Hammer + Nail",
                                "subtitle": "Old Subtitle",
                            },
                        }
                    ]
                }
            if method == "PATCH" and path.endswith("/appInfoLocalizations/loc-1"):
                patches.append(body)
                attrs = body["data"]["attributes"]
                self.assertEqual(attrs["name"], sync.APP_STORE_NAME)
                self.assertEqual(attrs["subtitle"], sync.APP_STORE_SUBTITLE)
                self.assertNotIn("locale", attrs)
                return 200, {"data": {"id": "loc-1", "attributes": attrs}}
            self.fail(f"Unexpected call {method} {path}")

        client = self._client(handler)
        result = sync.sync_app_store_listing(client, "app-1")
        self.assertEqual(result.status, "updated")
        self.assertEqual(len(patches), 1)

    def test_idempotent_when_already_set(self):
        def handler(method, path, query, body, data=None):
            if method == "GET" and path.endswith("/appInfos"):
                return 200, {
                    "data": [
                        {
                            "id": "info-edit",
                            "attributes": {"state": "PREPARE_FOR_SUBMISSION"},
                        }
                    ]
                }
            if method == "GET" and path.endswith("/appInfoLocalizations"):
                return 200, {
                    "data": [
                        {
                            "id": "loc-1",
                            "attributes": {
                                "locale": "en-US",
                                "name": sync.APP_STORE_NAME,
                                "subtitle": sync.APP_STORE_SUBTITLE,
                            },
                        }
                    ]
                }
            self.fail(f"Unexpected call {method} {path}")

        client = self._client(handler)
        result = sync.sync_app_store_listing(client, "app-1")
        self.assertEqual(result.status, "ok")
        self.assertTrue(all(c[0] == "GET" for c in self.calls))

    def test_creates_missing_en_us_localization(self):
        posts = []

        def handler(method, path, query, body, data=None):
            if method == "GET" and path.endswith("/appInfos"):
                return 200, {
                    "data": [
                        {
                            "id": "info-edit",
                            "attributes": {"state": "PREPARE_FOR_SUBMISSION"},
                        }
                    ]
                }
            if method == "GET" and path.endswith("/appInfoLocalizations"):
                return 200, {"data": []}
            if method == "POST" and path.endswith("/appInfoLocalizations"):
                posts.append(body)
                attrs = body["data"]["attributes"]
                self.assertEqual(attrs["locale"], "en-US")
                self.assertEqual(attrs["name"], sync.APP_STORE_NAME)
                self.assertEqual(attrs["subtitle"], sync.APP_STORE_SUBTITLE)
                return 201, {"data": {"id": "loc-new"}}
            self.fail(f"Unexpected call {method} {path}")

        client = self._client(handler)
        result = sync.sync_app_store_listing(client, "app-1")
        self.assertEqual(result.status, "created")
        self.assertEqual(len(posts), 1)

    def test_conflict_on_patch_is_skipped_not_error(self):
        def handler(method, path, query, body, data=None):
            if method == "GET" and path.endswith("/appInfos"):
                return 200, {
                    "data": [
                        {
                            "id": "info-edit",
                            "attributes": {"state": "PREPARE_FOR_SUBMISSION"},
                        }
                    ]
                }
            if method == "GET" and path.endswith("/appInfoLocalizations"):
                return 200, {
                    "data": [
                        {
                            "id": "loc-1",
                            "attributes": {
                                "locale": "en-US",
                                "name": "Old",
                                "subtitle": "Older",
                            },
                        }
                    ]
                }
            if method == "PATCH" and path.endswith("/appInfoLocalizations/loc-1"):
                return 409, {
                    "errors": [
                        {
                            "status": "409",
                            "title": "Conflict",
                            "detail": "The provided resource data is not valid.",
                        }
                    ]
                }
            self.fail(f"Unexpected call {method} {path}")

        client = self._client(handler)
        result = sync.sync_app_store_listing(client, "app-1")
        self.assertEqual(result.status, "skipped")
        self.assertIn("not editable", result.detail.lower())


if __name__ == "__main__":
    unittest.main()
