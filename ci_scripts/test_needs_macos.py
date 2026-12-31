#!/usr/bin/env python3
"""Unit tests for needs_macos.py."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import needs_macos as nm  # noqa: E402


class NeedsMacOSTests(unittest.TestCase):
    def test_empty_diff_still_builds(self):
        self.assertTrue(nm.needs_macos([]))

    def test_docs_and_site_skip_macos(self):
        self.assertFalse(
            nm.needs_macos(
                [
                    "docs/ci-speed.md",
                    "site/privacy.html",
                    "README.md",
                    "ci_scripts/asc_screenshots/iphone69/01-main-hammering.png",
                ]
            )
        )

    def test_swift_change_needs_macos(self):
        self.assertTrue(nm.needs_macos(["docs/ci-speed.md", "Hammer + Nail/GameModel.swift"]))

    def test_workflow_change_needs_macos(self):
        self.assertTrue(nm.needs_macos([".github/workflows/ci.yml"]))

    def test_asset_catalog_image_needs_macos(self):
        self.assertTrue(nm.needs_macos(["Hammer + Nail/Assets.xcassets/AppIcon.appiconset/icon.png"]))


if __name__ == "__main__":
    unittest.main()
