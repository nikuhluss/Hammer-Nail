# App Store submission checklist — Hammer!

App Store Connect Apple ID: **6852210837**  
Bundle ID: **com.app.Hammer---Nail**  
App Store name: **Hammer! Idle Woodshop Clicker**  
Subtitle: **Drive Nails, Upgrade & Build**  
Currency copy: **Builder Bucks** (do not rename)

Secrets for automation live **only** in GitHub Actions (`APP_STORE_CONNECT_API_KEY_P8`, `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APPLE_TEAM_ID`). Never paste them into chat or logs.

After merge to `main`, run **Actions → Sync App Store Connect** (also runs on pushes that touch the sync script / IAP images). The sync is idempotent.

---

## Automated after merge (Sync App Store Connect workflow)

| Item | What the sync does |
|------|--------------------|
| Name / subtitle verify | Read-only check of en-US `appInfoLocalizations` vs expected name/subtitle; logs MATCH/MISMATCH + App Info state in the job summary. Writes when editable (`PREPARE_FOR_SUBMISSION`). |
| Privacy / support / marketing URLs | Sets `privacyPolicyUrl` on editable App Info localization; sets `supportUrl` + `marketingUrl` on editable version localization. Uses GitHub Pages (`https://nikuhluss.github.io/Hammer-Nail/…`) when the site is live. While it returns 404, uses the public GitHub blob URLs for `site/privacy.md` and `site/support.md`, with the repository URL for marketing. |
| Age rating | PATCHes `ageRatingDeclaration` with the honest answers below (expect **4+**). |
| Pricing & availability | App price schedule → **Free** (IAPs unchanged). Availability = all territories **except the 27 EU member states**. `availableInNewTerritories` = **false** (so new storefronts do not auto-enable and reintroduce DSA trader obligations). |
| iCloud KVS | Ensures bundle ID capability **ICLOUD** with **XCODE_6** setting; project already has `com.apple.developer.ubiquity-kvstore-identifier`. |
| Screenshots | Uploads PNGs from `ci_scripts/asc_screenshots/{iphone69,ipad13}/` into en-US sets `APP_IPHONE_67` (6.9″) and `APP_IPAD_PRO_3GEN_129` (13″), replacing the set. If any PNG is a size Apple won't take (use 1320×2868 and 2064×2752), that set is left as it is and the sync fails. Generate locally/CI with `ci_scripts/capture_asc_screenshots.sh`. Scenes: main hammering, Store, Customize, Blueprint Renovation confirm, RENOVATED! celebration, Workshop Trophy Shelf. |
| IAPs + Game Center | Existing behavior: 13 IAPs, leaderboard, achievements, promo images. |

### Age rating answers (API)

All content frequencies **NONE**; booleans **false**:

- No cartoon/fantasy, realistic, or prolonged violence  
- No sexual content / nudity / graphic nudity  
- No profanity or crude humor  
- No horror or fear themes  
- No mature/suggestive themes  
- No gambling (real or simulated)  
- No contests  
- No alcohol / tobacco / drugs  
- No medical or treatment information  
- No unrestricted web access  
- No user-generated content, messaging/chat, social media, shared location, dating  
- No advertising, loot boxes, parental controls, age assurance, health/wellness topics  
- **Has In-App Purchases** (declared via IAP products, not this questionnaire) → App Store shows **4+** with an IAP badge  

---

## App Privacy (“nutrition label”) — manual (no public API)

Verified against code (Dec 2026):

- No accounts, no first-party servers  
- No ads, no third-party analytics/tracking SDKs (`NSPrivacyTracking` = false)  
- StoreKit IAP handled by Apple  
- Optional Game Center (scores/achievements via Apple)  
- Optional iCloud Key-Value Storage for save sync (Apple)  
- Local saves on device  

**Recommended App Privacy answers in App Store Connect:**

| Question | Answer |
|----------|--------|
| Do you or your third-party partners collect data from this app? | **No, we do not collect data from this app** (“Data Not Collected”) |

Notes for the owner:

- Game Center and iCloud are **Apple-provided** services; selecting **Data Not Collected** is appropriate when the developer does not collect data beyond what Apple processes for those optional features.  
- The embedded `PrivacyInfo.xcprivacy` still lists gameplay content / purchase history API types used with Apple frameworks for Required Reason API compliance — that is separate from the App Privacy nutrition label.  
- In-app + public privacy policy text live in `PrivacyPolicyViewController` / `site/privacy.html` and must stay aligned.

---

## Still manual

| Step | Why |
|------|-----|
| Enable GitHub Pages | **Settings → Pages → Source: GitHub Actions**. Workflow: `deploy-pages.yml`. Until enabled, sync uses the blob URLs above. After the first deploy, re-run Sync App Store Connect to switch to the Pages URLs. |
| App Privacy nutrition label | No public ASC API — click through using the table above. |
| Real-device smoke test | Confirm hammering, all five tabs, the Blueprint tree, Customize, IAP restore, iCloud sync, Game Center on a physical iPhone/iPad. |
| External TestFlight testers | Invite in ASC → TestFlight (automation uploads builds via Release workflow). |
| App Review contact + notes | Phone/email for App Review, demo account N/A (no login), notes: single-player idle; IAPs are cosmetics/Pro/Builder Bucks crates; Game Center optional. |
| Submit for Review | ASC → version → **Add for Review** / **Submit**. Sync never submits. |
| Export compliance | Already `ITSAppUsesNonExemptEncryption = NO` in the project. Confirm in ASC if prompted. |
| Content rights | Confirm you own or have rights to all art/audio. |

---

## Local commands

```bash
# Unit tests for sync + pre-submission helpers (no Apple calls)
python3 ci_scripts/test_sync_app_store_connect.py
python3 ci_scripts/test_asc_presubmission.py

# Preview ASC sync
python3 ci_scripts/sync_app_store_connect.py --dry-run

# Capture 6.9″ iPhone + 13″ iPad screenshots (simulators)
chmod +x ci_scripts/capture_asc_screenshots.sh
./ci_scripts/capture_asc_screenshots.sh
```

Privacy & support site sources: `site/`. In-app policy: `AppLegal.privacyPolicy` in `PrivacyPolicyViewController.swift`.
