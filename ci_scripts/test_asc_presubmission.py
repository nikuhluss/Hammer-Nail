#!/usr/bin/env python3
"""Unit tests for asc_presubmission.py (no live App Store Connect calls)."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path
from urllib.parse import parse_qs, urlparse

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(Path(__file__).resolve().parent))

import asc_presubmission as pre  # noqa: E402
import sync_app_store_connect as sync  # noqa: E402


class FakeResponse:
    def __init__(self, status: int, body):
        self.status_code = status
        self._body = body
        self.content = b"{}" if body is not None else b""

    def json(self):
        return self._body


class TerritoryHelpersTests(unittest.TestCase):
    def test_eu_has_twenty_seven_members(self):
        self.assertEqual(len(pre.EU_TERRITORY_CODES), 27)
        self.assertIn("DEU", pre.EU_TERRITORY_CODES)
        self.assertIn("FRA", pre.EU_TERRITORY_CODES)
        self.assertNotIn("USA", pre.EU_TERRITORY_CODES)
        self.assertNotIn("GBR", pre.EU_TERRITORY_CODES)

    def test_desired_excludes_eu(self):
        codes = ["USA", "GBR", "DEU", "JPN", "FRA", "CAN"]
        desired = pre.desired_available_territories(codes)
        self.assertEqual(desired, {"USA", "GBR", "JPN", "CAN"})

    def test_available_in_new_territories_default_is_false(self):
        # Sensible default when excluding EU for DSA: do not auto-add future storefronts.
        self.assertFalse(pre.AVAILABLE_IN_NEW_TERRITORIES)


class AgeRatingTests(unittest.TestCase):
    def test_honest_answers_are_all_none_or_false(self):
        for key, value in pre.AGE_RATING_ATTRIBUTES.items():
            if key == "gamblingAndContests":
                continue
            if isinstance(value, bool):
                self.assertFalse(value, key)
            else:
                self.assertEqual(str(value).upper(), "NONE", key)

    def test_age_rating_matches_ignores_unknown_keys(self):
        current = {
            **{k: v for k, v in pre.AGE_RATING_ATTRIBUTES.items() if k != "gamblingAndContests"},
            "someNewAppleField": True,
        }
        self.assertTrue(pre.age_rating_matches(current, pre.AGE_RATING_ATTRIBUTES))

    def test_age_rating_mismatch(self):
        current = dict(pre.AGE_RATING_ATTRIBUTES)
        current["gambling"] = True
        self.assertFalse(pre.age_rating_matches(current, pre.AGE_RATING_ATTRIBUTES))

    def test_patch_payload_drops_legacy_alias(self):
        payload = pre.build_age_rating_patch("ard-1", pre.AGE_RATING_ATTRIBUTES)
        attrs = payload["data"]["attributes"]
        self.assertNotIn("gamblingAndContests", attrs)
        self.assertEqual(attrs["violenceCartoonOrFantasy"], "NONE")
        self.assertFalse(attrs["unrestrictedWebAccess"])


class AvailabilityPayloadTests(unittest.TestCase):
    def test_inline_ids_use_dollar_brace_form(self):
        payload = pre.build_availability_payload("app-1", ["USA", "JPN"], available_in_new=False)
        self.assertFalse(payload["data"]["attributes"]["availableInNewTerritories"])
        included_ids = [i["id"] for i in payload["included"]]
        self.assertEqual(included_ids, ["${USA}", "${JPN}"])
        link_ids = [
            d["id"] for d in payload["data"]["relationships"]["territoryAvailabilities"]["data"]
        ]
        self.assertEqual(link_ids, included_ids)
        self.assertEqual(
            payload["included"][0]["relationships"]["territory"]["data"]["id"], "USA"
        )


class ICloudPayloadTests(unittest.TestCase):
    def test_icloud_uses_xcode_6_setting(self):
        payload = pre.build_icloud_capability_payload("bid-1")
        attrs = payload["data"]["attributes"]
        self.assertEqual(attrs["capabilityType"], "ICLOUD")
        self.assertEqual(attrs["settings"][0]["key"], "ICLOUD_VERSION")
        self.assertEqual(attrs["settings"][0]["options"][0]["key"], "XCODE_6")


class SiteUrlTests(unittest.TestCase):
    def test_urls_point_at_pages_or_env(self):
        urls = pre.site_urls()
        self.assertTrue(urls["privacy"].endswith("/privacy.html"))
        self.assertTrue(urls["support"].endswith("/support.html"))
        self.assertIn("github.com/nikuhluss/Hammer-Nail", urls["privacy_blob_fallback"])


class ScreenshotDisplayTypeTests(unittest.TestCase):
    def test_maps_69_and_13_to_supported_api_enums(self):
        # Apple has no APP_IPHONE_69 / APP_IPAD_13 — use the supported set keys.
        self.assertEqual(pre.SCREENSHOT_SETS["iphone69"], "APP_IPHONE_67")
        self.assertEqual(pre.SCREENSHOT_SETS["ipad13"], "APP_IPAD_PRO_3GEN_129")


class VerifyNameSubtitleTests(unittest.TestCase):
    def test_reports_match(self):
        calls = []

        def handler(method, path, query, body, data=None):
            calls.append((method, path))
            if path.endswith("/appInfos"):
                return 200, {
                    "data": [
                        {
                            "id": "info-1",
                            "attributes": {"state": "PREPARE_FOR_SUBMISSION"},
                        }
                    ]
                }
            if path.endswith("/appInfoLocalizations"):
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
            self.fail(f"Unexpected {method} {path}")

        client = sync.ASCClient(
            token="t",
            request_fn=lambda method, url, headers=None, json=None, data=None: FakeResponse(
                *handler(
                    method,
                    urlparse(url).path,
                    parse_qs(urlparse(url).query),
                    json,
                    data,
                )
            ),
        )
        result = pre.verify_name_subtitle(client, "app-1")
        self.assertEqual(result.status, "ok")
        self.assertIn("MATCH", result.detail)


class AvailabilitySyncTests(unittest.TestCase):
    def test_skips_when_already_configured(self):
        desired = sorted(pre.desired_available_territories(["USA", "DEU", "JPN", "GBR"]))

        def handler(method, path, query, body, data=None):
            if path.endswith("/territories"):
                return 200, {
                    "data": [
                        {"id": "USA", "type": "territories"},
                        {"id": "DEU", "type": "territories"},
                        {"id": "JPN", "type": "territories"},
                        {"id": "GBR", "type": "territories"},
                    ]
                }
            if path.endswith("/appAvailabilityV2"):
                return 200, {
                    "data": {
                        "id": "avail-1",
                        "type": "appAvailabilities",
                        "attributes": {"availableInNewTerritories": False},
                    }
                }
            if "territoryAvailabilities" in path:
                return 200, {
                    "data": [
                        {
                            "id": "ta-usa",
                            "attributes": {"available": True},
                            "relationships": {
                                "territory": {"data": {"type": "territories", "id": "USA"}}
                            },
                        },
                        {
                            "id": "ta-jpn",
                            "attributes": {"available": True},
                            "relationships": {
                                "territory": {"data": {"type": "territories", "id": "JPN"}}
                            },
                        },
                        {
                            "id": "ta-gbr",
                            "attributes": {"available": True},
                            "relationships": {
                                "territory": {"data": {"type": "territories", "id": "GBR"}}
                            },
                        },
                        {
                            "id": "ta-deu",
                            "attributes": {"available": False},
                            "relationships": {
                                "territory": {"data": {"type": "territories", "id": "DEU"}}
                            },
                        },
                    ]
                }
            self.fail(f"Unexpected {method} {path} {body}")

        client = sync.ASCClient(
            token="t",
            request_fn=lambda method, url, headers=None, json=None, data=None: FakeResponse(
                *handler(
                    method,
                    urlparse(url).path,
                    parse_qs(urlparse(url).query),
                    json,
                    data,
                )
            ),
        )
        result = pre.sync_availability_exclude_eu(client, "app-1")
        self.assertEqual(result.status, "ok")
        self.assertEqual(set(desired), {"USA", "JPN", "GBR"})


class ICloudSyncTests(unittest.TestCase):
    def test_enables_when_missing(self):
        posts = []

        def handler(method, path, query, body, data=None):
            if path.endswith("/bundleIds") and method == "GET":
                return 200, {
                    "data": [
                        {
                            "id": "bid-1",
                            "attributes": {"identifier": sync.BUNDLE_ID},
                        }
                    ]
                }
            if path.endswith("/bundleIdCapabilities") and method == "GET":
                return 200, {"data": []}
            if path.endswith("/bundleIdCapabilities") and method == "POST":
                posts.append(body)
                return 201, {"data": {"id": "cap-1"}}
            self.fail(f"Unexpected {method} {path}")

        client = sync.ASCClient(
            token="t",
            request_fn=lambda method, url, headers=None, json=None, data=None: FakeResponse(
                *handler(
                    method,
                    urlparse(url).path,
                    parse_qs(urlparse(url).query),
                    json,
                    data,
                )
            ),
        )
        result = pre.sync_icloud_capability(client)
        self.assertEqual(result.status, "created")
        self.assertEqual(len(posts), 1)
        self.assertEqual(
            posts[0]["data"]["attributes"]["capabilityType"], "ICLOUD"
        )


if __name__ == "__main__":
    unittest.main()
