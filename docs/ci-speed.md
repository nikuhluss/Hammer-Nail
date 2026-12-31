# CI speed

Hammer! stays on free GitHub-hosted runners. The slow part of a pull request is usually waiting for a macOS machine, then one Xcode job that compiles the app, boots a simulator, and runs the unit tests. This page is the design for making that path short and the same locally and in CI.

## What was slow

Measured from recent `CI` and `Release` runs on `main` and from a cold local profile on this Mac (Xcode 27.2). GitHub’s successful `macos-26-arm64` CI jobs used Xcode 26.6.

| Step | Recent GitHub CI (assigned runner) | Local cold profile |
|------|------------------------------------|--------------------|
| Queue before a runner starts | 0–5 min when capacity is free; ~15 min cancel with `runner_id` 0 when it is not | n/a |
| Config sanity | ~2 s | 13 s |
| Unit tests (`xcodebuild test`) | 4 min 41 s–5 min 10 s | 6 min 39 s wall; 112 s of that was test execution |
| Unsigned Release build | 60–73 s | 23 s |
| Whole CI job after assignment | about 6–11 min | n/a |

A merge to `main` currently asks for **three** macOS jobs: CI, Release validation (the same tests and Release build again), and the archive/upload job. The latest successful `main` Release (`1769787`) spent two earlier attempts cancelled with no runner, then 6 min 34 s validating and 3 min 30 s archiving and uploading.

Inside the test step, ordinary logic tests finish in milliseconds. The time sits in a few UIKit layout suites (`TapSafetyTests`, `ShellPageTests`, `HelperWorkshopNodesTests`) and in Xcode defaults that CI does not use: code coverage instrumentation, and a simulator sysdiagnose after some test runs.

The launch-prep branch `claude/youthful-lovelace-yo7acm` adds a live-board UI test to Release validation. On that branch’s successful Release run `52891233418`, **Play the live game** took 13 min 11 s. That step stays on Release; this change only makes the shared unit-test and Release-build commands faster and keeps workflow edits small so that branch can merge cleanly.

## What we changed

1. **One command.** `ci_scripts/fast_check.sh` is what a Mac runs locally and what CI runs. Modes: `tooling`, `sanity`, `test`, `release-build`, `all`.
2. **Faster Xcode test flags.** Coverage off, index store off, `ONLY_ACTIVE_ARCH=YES`, and `-collect-test-diagnostics never` so a failed or warning-bearing run does not wait on `simctl diagnose`.
3. **Ubuntu first.** Python tests for the CI scripts run on `ubuntu-latest` before any macOS job. Those tests were previously easy to skip on a pull request.
4. **Skip macOS when the app cannot have changed.** Docs, `site/`, Markdown, and App Store image folders set `needs_macos=false`. The macOS job is skipped, and a skipped required check counts as success. Pushes to `main` always run Xcode.
5. **Still one macOS job per code change.** Build and test stay on the same runner. Splitting them would ask GitHub for a second scarce Mac.

Local measurement with the new test flags: unit-test execution fell from **112 s to 37 s** (`./ci_scripts/fast_check.sh test`, 49 s wall including the incremental rebuild). On the hosted `macos-latest` runner the same flags did not shorten the unit-test step: run `52923226106` spent 5 min 41 s there, including 255 s of test execution, versus 4 min 41 s–5 min 10 s and about 209 s of test execution before. The layout suites still dominate that step, and runner speed varies. Serial and parallel test runs were within 2 s of each other locally, so CI leaves the scheme’s parallel setting alone.

## Before / after

| Path | Before | After (expected) |
|------|--------|------------------|
| Typical app pull request | Baseline assigned job ~6–7 min; unit tests 4 min 41 s–5 min 10 s; Release build 60–73 s | Run `52923226106` on `6cd7f33`: Ubuntu tooling 8 s, then macOS job 7 min 8 s after a 5 min queue. Unit tests 5 min 41 s, Release build 73 s. App-PR macOS time stayed in the same range as before. |
| Docs / screenshot-only pull request | Full macOS job, ~6–11 min plus queue | Ubuntu only, about 8 s. Not separately timed on GitHub; the path check is covered by `ci_scripts/test_needs_macos.py`. |
| Merge to `main` Release, runners free | Latest success: validate 6 min 34 s, then archive/upload 3 min 30 s. Earlier attempts on that merge were runner-starved cancels. | Same two Release macOS jobs and the same TestFlight upload. Validate uses the shared script. Release cannot run from this branch. Estimate: validate stays about 6–7 min, archive unchanged, because the unit-test step did not get shorter on the hosted runner. |
| Starved macOS queue | Each extra macOS job is another 15 min cancel lottery | Docs-only changes request zero Macs. Code changes still request one Mac for CI, and `main` still requests the Release jobs. Auto re-run is unchanged. |

## How to run locally

```bash
# Full local gate, same steps as CI
./ci_scripts/fast_check.sh

# Pieces
./ci_scripts/fast_check.sh tooling
./ci_scripts/fast_check.sh sanity
./ci_scripts/fast_check.sh test
./ci_scripts/fast_check.sh release-build
```

`DESTINATION` overrides the simulator, for example `DESTINATION='platform=iOS Simulator,name=iPhone 16'`.

## What we did not do

- **Swift package extracted for `swift test` on Ubuntu.** Most game rules are Foundation-only, but the suite still hosts inside the iOS app, and several tests use UIKit or SceneKit. The launch-prep branch is also rewriting `GameModel`, saves, the number formatter, and the pacing tests, so a package split now would collide with that merge. After that branch lands, a Foundation package is the next lever if logic tests need to leave the simulator.
- **DerivedData or compilation-cache restore.** A cold GitHub compile of this app is about one minute. Restoring a large cache on a fresh runner often costs as much as it saves, and a cache miss still has to compile.
- **A second macOS job for `build-for-testing`.** That helps a shard matrix. Here it would double macOS demand during the runner shortage.
- **Dropping Release validation tests.** TestFlight still re-runs the unit tests on `main`. Skipping them would make upload depend on a separate CI run that can itself be waiting for a runner.
- **Self-hosted Macs, larger runners, or paid cache services.** The owner asked to stay on free GitHub-hosted runners.
- **Changing the TestFlight upload, signing, build number, bundle ID, IAP IDs, Game Center IDs, or save keys.**

## Overlap with the launch-prep branch

`claude/youthful-lovelace-yo7acm` edits `.github/workflows/release.yml` to add **Play the live game** after unit tests. This branch edits the same file to call `fast_check.sh` for sanity, tests, and the unsigned Release build. Keep both: the live-board step, and the shared fast commands. `ci.yml` is untouched on the launch-prep branch.
