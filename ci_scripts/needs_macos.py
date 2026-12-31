#!/usr/bin/env python3
"""Decide whether a change set needs the macOS Xcode job.

Docs, site pages, and App Store image drops can skip the simulator build.
Anything that can change the app, tests, signing, or CI scripts still needs macOS.
"""

from __future__ import annotations

import argparse
import sys
from pathlib import PurePosixPath

# Paths that cannot affect the compiled game or the Xcode test bundle.
_SKIP_PREFIXES = (
    "docs/",
    "site/",
    "ci_scripts/asc_screenshots/",
    "ci_scripts/asc_iap_images/",
    "ci_scripts/asc_iap_review/",
    "ci_scripts/asc_achievement_images/",
)
_SKIP_NAMES = {".gitignore", "LICENSE", "LICENSE.md"}


def needs_macos(paths: list[str]) -> bool:
    """Return True when any path can affect the app, tests, or macOS CI scripts."""
    if not paths:
        # Empty diff (or unknown) should still build: safer than a silent skip.
        return True
    return any(not _is_skippable(path) for path in paths)


def _is_skippable(path: str) -> bool:
    normalized = path.strip().lstrip("./")
    if not normalized:
        return True
    if normalized in _SKIP_NAMES:
        return True
    if normalized.startswith(_SKIP_PREFIXES):
        return True
    # Markdown notes anywhere, including the repo root.
    if PurePosixPath(normalized).suffix.lower() == ".md":
        return True
    return False


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("paths", nargs="*", help="Changed paths relative to the repo root")
    parser.add_argument(
        "--from-stdin",
        action="store_true",
        help="Read newline-separated paths from stdin",
    )
    args = parser.parse_args(argv)
    paths = list(args.paths)
    if args.from_stdin:
        paths.extend(line.strip() for line in sys.stdin if line.strip())
    print("true" if needs_macos(paths) else "false")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
