#!/usr/bin/env python3
"""Unit tests for asc_launch.py (no live App Store Connect calls)."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import asc_launch as launch  # noqa: E402
import sync_app_store_connect as sync  # noqa: E402
from test_asc_presubmission import fake_client  # noqa: E402


class ListingTests(unittest.TestCase):
    def test_every_purchase_and_achievement_has_its_words_and_pictures(self):
        listing = launch.load_listing()
        self.assertEqual(set(listing["iapReviewNotes"]), {"pro1", "crate", "color"})
        for product in sync.load_products(sync.DEFAULT_STOREKIT):
            self.assertTrue(launch.iap_picture(product.product_id).is_file())
        for spec in sync.ACHIEVEMENTS:
            self.assertTrue((launch.ACHIEVEMENT_IMAGES / f"{spec['vendor'].rsplit('.', 1)[-1]}.png").is_file())


class SubmissionTests(unittest.TestCase):
    def apple(self, refuse: bool):
        calls = []

        def handler(method, path, query, payload):
            if method != "GET":
                calls.append((method, path, payload))
            if method == "POST" and path == "/v1/reviewSubmissions":
                return 201, {"data": {"type": "reviewSubmissions", "id": "sub"}}
            if refuse and path == "/v1/reviewSubmissionItems":
                return 409, {"errors": [{"detail": "Contact phone is missing"}]}
            return 200, {"data": []}

        return fake_client(handler), calls

    def test_gathering_never_submits(self):
        client, calls = self.apple(refuse=False)
        self.assertEqual(launch.gather(client, "app", {"id": "v"}), ("sub", []))
        self.assertFalse([c for c in calls if c[0] == "PATCH"])

    def test_whatever_apple_still_needs_is_reported(self):
        client, _calls = self.apple(refuse=True)
        _submission, problems = launch.gather(client, "app", {"id": "v"})
        self.assertIn("Contact phone is missing", problems[0])

    def test_already_added_items_are_not_blockers(self):
        def handler(method, path, query, payload):
            if method == "POST" and path == "/v1/reviewSubmissions":
                return 201, {"data": {"type": "reviewSubmissions", "id": "sub"}}
            if path == "/v1/reviewSubmissionItems":
                return 409, {"errors": [{"detail": "inAppPurchaseVersion was already added to this reviewSubmission."}]}
            return 200, {"data": []}

        client = fake_client(handler)
        _submission, problems = launch.gather(client, "app", {"id": "v"})
        self.assertEqual(problems, [])

    def test_associated_submit_errors_are_unpacked(self):
        body = {"errors": [{"meta": {"associatedErrors": {"/v1/apps/1": [{"code": "X", "title": "Nope", "detail": "Privacy missing"}]}}}]}
        self.assertEqual(launch.associated_errors(body), ["/v1/apps/1: X Nope: Privacy missing"])

    def test_purchases_go_on_sale_where_the_app_is(self):
        client, calls = self.apple(refuse=False)
        launch.sell_purchase_in(client, {"id": "i"}, {"USA", "CAN"})
        sent = calls[0][2]["data"]
        self.assertFalse(sent["attributes"]["availableInNewTerritories"])
        self.assertEqual([t["id"] for t in sent["relationships"]["availableTerritories"]["data"]], ["CAN", "USA"])

    def test_unchanged_words_are_not_sent_again(self):
        client, calls = self.apple(refuse=False)
        item = {"type": "appStoreVersionLocalizations", "id": "l", "attributes": {"keywords": "a"}}
        self.assertEqual(launch.patch_changes(client, item, {"keywords": "a"}), "ok")
        self.assertEqual(calls, [])

    def test_manual_release_is_requested_when_needed(self):
        client, calls = self.apple(refuse=False)
        version = {"type": "appStoreVersions", "id": "v", "attributes": {"releaseType": "AFTER_APPROVAL"}}
        self.assertEqual(launch.set_manual_release(client, version), "updated")
        self.assertEqual(calls[0][2]["data"]["attributes"]["releaseType"], "MANUAL")

    def test_review_contact_is_filled_only_when_missing(self):
        listing = launch.load_listing()
        calls = []

        def handler(method, path, query, payload):
            if method != "GET":
                calls.append((method, path, payload))
            if method == "GET" and path.endswith("/appStoreReviewDetail"):
                return 200, {"data": {"type": "appStoreReviewDetails", "id": "r", "attributes": {
                    "contactFirstName": "Pat",
                    "contactLastName": "Lee",
                    "contactEmail": "pat@example.com",
                    "contactPhone": "555",
                    "notes": listing["reviewNotes"],
                    "demoAccountRequired": False,
                }}}
            return 200, {"data": []}

        client = fake_client(handler)
        self.assertEqual(launch.set_review_notes(client, {"id": "v"}, listing), "ok")
        self.assertEqual(calls, [])

    def test_leaderboard_picture_file_exists(self):
        self.assertTrue(launch.LEADERBOARD_IMAGE.is_file())


if __name__ == "__main__":
    unittest.main()
