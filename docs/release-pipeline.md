# Release pipeline

Free, Apple-native delivery for **Hammer!** (Xcode project `Hammer + Nail`): GitHub Actions validates every PR, and merges to `main` can upload to App Store Connect / TestFlight using your App Store Connect API key (no paid CI or third-party release tools).

## PR validation gate

Workflow: [`.github/workflows/ci.yml`](../.github/workflows/ci.yml)

On every pull request and push to `main`, CI starts with a cheap Ubuntu **Tooling checks** job (`ci_scripts/fast_check.sh tooling`). Docs, site, and App Store image-only pull requests stop there. App changes continue on one free Apple Silicon macOS runner (`macos-latest`) and:

1. Runs `ci_scripts/sanity_check.sh` (privacy manifest, entitlements, export compliance, product IDs, workflow files).
2. Runs the full `Hammer + NailTests` suite on an iOS Simulator through `ci_scripts/fast_check.sh test`.
3. Builds an unsigned **Release** binary for `generic/platform=iOS` (catches Release-only compile/link issues).

Local and CI use the same entry point. Speed notes and timings: [`docs/ci-speed.md`](ci-speed.md).

### Auto re-run when no macOS runner is assigned

GitHub-hosted `macos-latest` jobs are sometimes never assigned a runner. GitHub then cancels the job after about **15 minutes** with `runner_id: 0` and empty `steps`. This repo stays on GitHub-hosted runners only (no self-hosted).

| Helper | Workflow |
|--------|----------|
| [`.github/workflows/auto-rerun-ci.yml`](../.github/workflows/auto-rerun-ci.yml) | Re-runs **CI** (push to `main` and same-repo PRs; skips fork PRs) |
| [`.github/workflows/auto-rerun-release.yml`](../.github/workflows/auto-rerun-release.yml) | Re-runs **Release** on `main` |

Shared policy lives in [`ci_scripts/gha_auto_rerun.py`](../ci_scripts/gha_auto_rerun.py) (unit tests: `python3 ci_scripts/test_gha_auto_rerun.py`):

- **Never-assigned / queue cancels** (`runner_id` 0, empty steps): up to **8** total attempts.
- **Genuine CI test/build failures**: never auto-re-run.
- **Genuine Release failures**: at most **2** total attempts (one `rerun-failed-jobs`).
- **Backoff** before each re-run request: `2 × run_attempt` minutes (cap 14), on cheap `ubuntu-latest`.
- **CI**: skip if a newer CI run exists for the same branch + event (`cancel-in-progress` supersession).
- **Release**: skip if `main` has moved (protects the `release-main` concurrency group).
- Permissions: `actions: write`, `contents: read` on `GITHUB_TOKEN` only.

Worst case if every Release attempt is a ~15 minute never-assigned cancel: about **8 × 15 min** queue waits + **2+4+6+8+10+12+14 = 56 min** backoff ≈ **3 hours** before the budget is exhausted. GitHub’s hard cap is **50 re-runs** per run; this repo stops at 8.

### Require CI before merging

In GitHub: **Settings → Branches → Add branch protection rule** for `main`:

- Enable **Require a pull request before merging**
- Enable **Require status checks to pass before merging**
- Add the check named **Build, Test & Sanity** (job from `CI`)
- Optionally require branches to be up to date before merging

Until secrets for upload are configured, release upload is skipped on `main` without failing the branch.

## Automatic TestFlight / App Store Connect upload

Workflow: [`.github/workflows/release.yml`](../.github/workflows/release.yml)

Triggers: push to `main`, or **Actions → Release → Run workflow**.

1. Re-runs validation (tests + Release build + sanity).
2. If the four secrets below are present, archives with Apple cloud signing and uploads via `xcodebuild -exportArchive`.
3. If any secret is missing, prints a clear summary and **skips upload** (validation still must pass; `main` stays green).

Concurrency group `release-main` (`cancel-in-progress: false`) serializes uploads. If a macOS job never gets a runner, [`.github/workflows/auto-rerun-release.yml`](../.github/workflows/auto-rerun-release.yml) re-requests the same run (see **Auto re-run when no macOS runner is assigned** above) and refuses to re-run once `main` has moved.

Build numbers use `CURRENT_PROJECT_VERSION=${{ github.run_number }}` so App Store Connect never rejects a duplicate build number.

### Ephemeral signing certificates

Each free `macos-latest` runner starts with an empty keychain. With `-allowProvisioningUpdates`, Xcode mints a new Apple Development / Distribution certificate on every Release run. Apple caps how many of those can be active; once the account is full, archive fails with “Choose a certificate to revoke.”

`ci_scripts/cleanup_ci_certs.py` (stdlib + `openssl`, same API key as archive) runs in the publish job:

1. **preflight** (after Write API key, before Archive) — lists certificates via the App Store Connect API, keeps the **oldest unexpired** Development/Distribution cert per type (so a local MacBook cert stays), revokes newer excess, and writes remaining IDs to `$RUNNER_TEMP/pre_existing_cert_ids.json`.
2. **cleanup** (`if: always()`, before Cleanup API key) — revokes only certificates created during **this** run (IDs not in the snapshot), limited to development/distribution types so Mac-only, Push/APNs and PassKit certs are never touched. Any cleanup error is logged as a warning and does not fail the job.

```bash
# Local unit tests (no live Apple calls)
python3 ci_scripts/test_cleanup_ci_certs.py
```

### GitHub Secrets to add

**Settings → Secrets and variables → Actions → New repository secret**

| Secret | Value |
|--------|--------|
| `APP_STORE_CONNECT_API_KEY_P8` | Full contents of the `.p8` private key file from App Store Connect |
| `APP_STORE_CONNECT_API_KEY_ID` | Key ID (e.g. `AB12CD34EF`) |
| `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID (UUID on the App Store Connect API keys page) |
| `APPLE_TEAM_ID` | Your 10-character Team ID (Apple Developer membership details) |

#### Create the API key (free, Apple-native)

1. [App Store Connect](https://appstoreconnect.apple.com) → **Users and Access** → **Integrations** → **App Store Connect API**
2. Create a key with **App Manager** (or Admin) access
3. Download the `.p8` once; paste its full text into `APP_STORE_CONNECT_API_KEY_P8`
4. Copy Key ID → `APP_STORE_CONNECT_API_KEY_ID`
5. Copy Issuer ID → `APP_STORE_CONNECT_ISSUER_ID`
6. Copy Team ID from [developer.apple.com/account](https://developer.apple.com/account) → `APPLE_TEAM_ID`

Signing uses `-authenticationKeyPath` / `-authenticationKeyID` / `-authenticationKeyIssuerID` with `-allowProvisioningUpdates`. No manual `.p12` or provisioning profile rotation.

After upload, open **App Store Connect → TestFlight** and wait for processing. Submit for review from App Store Connect when ready.

## Optional: Xcode Cloud (also free with Apple Developer)

Apple includes **25 compute hours/month** of [Xcode Cloud](https://developer.apple.com/xcode-cloud/) with the Apple Developer Program. You can use it as a companion or alternative:

1. Open the project in Xcode → **Product → Xcode Cloud → Create Workflow**
2. Connect the GitHub repo `nikuhluss/Hammer-Nail`
3. Archive for **App Store Connect** on changes to `main`
4. Keep GitHub Actions CI as the PR gate (fast unit tests), and/or mirror TestFlight uploads in Xcode Cloud

Xcode Cloud and this GitHub Actions release workflow both talk to the same App Store Connect app; use one or both. Neither requires a paid third-party service.

## App Store Connect IAP + image sync + pre-submission

Workflow: [`.github/workflows/sync-app-store-connect.yml`](../.github/workflows/sync-app-store-connect.yml) (push to `main` on sync/site paths, or manual **Actions → Sync App Store Connect**).

`ci_scripts/sync_app_store_connect.py` creates/verifies the 13 IAPs, Game Center leaderboard/achievements, App Store name/subtitle (`appInfoLocalizations`), and uploads App Store Connect–compliant promotional images from `ci_scripts/asc_iap_images/<product_id>.png` (used on Apple’s payment sheet). It never submits an IAP for App Review. Name/subtitle updates are skipped with a clear log when no editable App Info exists. Use **dry_run** to preview; **force_images** to replace existing matching images.

Pre-submission helpers in `ci_scripts/asc_presubmission.py` (same workflow):

- Verify en-US name/subtitle (read-only report + sync when editable)
- Privacy / support / marketing URLs (`site/` → GitHub Pages or blob fallbacks)
- Age rating declaration (honest 4+ answers)
- Availability: all territories except EU-27; `availableInNewTerritories=false`
- App price Free (IAPs unchanged)
- Enable iCloud (XCODE_6) on the bundle ID if missing
- Upload screenshots from `ci_scripts/asc_screenshots/{iphone69,ipad13}/`

Full checklist + App Privacy click-through answers: [`docs/app-store-submission.md`](app-store-submission.md).

```bash
# Regenerate StoreKit (512) + ASC (1024 RGB) artwork
swift ci_scripts/generate_shop_artwork.swift

# Unit tests for the sync scripts (no live Apple calls)
python3 ci_scripts/test_sync_app_store_connect.py
python3 ci_scripts/test_asc_presubmission.py

# Capture 6.9" iPhone + 13" iPad screenshots
./ci_scripts/capture_asc_screenshots.sh

# Preview sync (read-only)
python3 ci_scripts/sync_app_store_connect.py --dry-run
```

### Public privacy / support site

Sources: [`site/`](../site/). Workflow [`.github/workflows/deploy-pages.yml`](../.github/workflows/deploy-pages.yml) deploys to GitHub Pages when Pages is enabled (**Settings → Pages → GitHub Actions**). Until then, sync uses the blob URLs documented in `docs/app-store-submission.md`.

## Local commands

```bash
# Same checks CI runs: Python tooling, sanity, unit tests, unsigned Release build
./ci_scripts/fast_check.sh

# Individual steps
./ci_scripts/fast_check.sh tooling
./ci_scripts/fast_check.sh sanity
./ci_scripts/fast_check.sh test
./ci_scripts/fast_check.sh release-build
```

## What the validation layer protects

- Idle economy math (nails/tap, Builder Bucks jobs, helpers, Pro 2×, offline 8h / 16h Pro)
- Persistence round-trips, legacy save migration, corrupt-save backup recovery
- StoreKit product ID catalog alignment (`pro1`, `bb1`–`bb4`, color packs)
- Game Center presentation / leaderboard ID stability
- Bundle privacy manifest + export compliance settings
- App Store executable name (`HammerAndNail`) while the Home Screen label is **Hammer!**
