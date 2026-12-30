# Celebrations & Blueprint Renovation — research and decisions

Notes for the celebration toast redesign and Blueprint Renovation clarity pass. Currency is always **Builder Bucks**. Brand is **Hammer!**.

## Research — celebration feedback in idle / clicker games

| Source | Pattern | Takeaway for Hammer! |
| --- | --- | --- |
| Egg, Inc. | Short non-blocking toasts for research / prestige; farm chrome; clear “you gained X” | Non-modal toasts; big stamped gain line; woodshop chrome instead of farm purple |
| Cookie Clicker | Golden cookie sparkle + floating numbers; light feedback on every buy | Scale intensity: minor Store buy ≠ job complete ≠ renovation |
| Idle Miner Tycoon / AdVenture Capitalist | Prestige / angel moments feel like events; cash register pops on buys | Major flourish only for Renovation; purchase toasts stay brief |
| Apple HIG — Motion | Meaningful motion; offer Reduce Motion alternatives | Spring entrance when allowed; fade-only + no confetti when Reduce Motion is on |
| Apple HIG — Feedback | Haptics reinforce success; never rely on color alone | Light / success / heavy haptics gated by Jobsite Settings; VoiceOver announcements on every celebration |

### Intensity ladder

| Intensity | Moments | Motion | Confetti | Haptics / sound |
| --- | --- | --- | --- | --- |
| **Minor** | Store purchase or shortfall | Short slide or fade | None | Light impact only |
| **Medium** | Job / Work Order complete, Craftsmanship Mark, Golden Nail, Toolbox stamp, Supply Crate | Ribbon slide-in + art motion | Sawdust / wood-chip / nail burst | Job-complete knock + success haptic |
| **Major** | Blueprint Renovation complete | Dimmed flourish, hammer-shake, longer hold | Dense brass + wood burst | Heavy + success; job-complete knock |

### Visual language (illustrated woodshop banners)

- Everyday celebrations are **wide ribbon banners** with folded, notched tails. They slide in from the left and out to the right.
- **RENOVATED!** is a hanging blueprint pennant with a folded ribbon across the top.
- Each piece of chrome is one `CAShapeLayer` that fills and strokes the same path, so the border and fill always share corners. The old mismatch came from a header with an 8pt radius sitting inside a card with a 16pt radius.
- **Vector art** lives in `Assets.xcassets/Celebrations` as SVG. Every job has its own build plus a smiling hammer mascot. Other scenes cover the trophy, each helper, handle, perk and synergy, both Golden Nail rewards, the toolbox, the supply crate, sunrise over the workshop, and the blueprint unrolling into a new job site.
- Visible copy is short. VoiceOver still announces the full original wording.
- Art pops in, bobs gently, and twinkles. The renovation blueprint unrolls. With Reduce Motion on, banners only fade and the art and confetti stay off.
- Banners span the iPhone width, stop growing on iPad, and stack vertically at accessibility text sizes.

Screenshots: [`docs/screenshots/banners/`](screenshots/banners/README.md)

## Research — explaining prestige

| Source | Pattern | Takeaway |
| --- | --- | --- |
| Egg, Inc. Prestige / Soul Eggs | Gain number first; what resets vs what keeps | Keep Gain / Reset / Keep; show boost as **+20% → +130%** above base |
| AdVenture Capitalist angels | “Start over stronger” one-liner | Pitch: **Blueprints = permanent boost. Renovate to cash them in.** |
| Cookie Clicker ascension | Heavenly chips as permanent power | Emphasize permanent Blueprint multiplier; spending perks never reduces it |
| Idle Miner Tycoon Prestige | Confirm cost/reset; anger when UI lies | Exact numbers; second confirmation; purchased Builder Bucks called out when kept |

### Renovation screen structure

1. Illustration + one-line pitch  
2. Big boost comparison (`Boost  +140% → +250%`) with a small `+11` chip  
3. Readiness badge (`Great time!` / `Good time` / `Wait a bit`)  
4. Side-by-side **Reset** / **Keep** icon rows (1–3 words each)  
5. Primary CTA **Renovate** → second confirm alert → major celebration  

### Accuracy rules (unchanged)

- Earned Builder Bucks reset; **purchased unspent** Builder Bucks are kept  
- Handles, Pro, cosmetics, perks, synergies, trophies, achievements, lifetime nails kept  
- Helpers / job progress / Work Orders / run nails reset  
- No price, IAP, Game Center, bundle, or save-key changes  

## Deliberately not copied

| Pattern skipped | Why |
| --- | --- |
| Egg Inc full-screen Soul Egg dashboard / second prestige currency UI | Renovation is one action on the Special tab after Mountain Cabin — not a constant egg economy |
| Cookie Clicker wrinkler / heavenly chip shop chrome | Wrong fantasy; we stay woodshop + blueprint |
| Blocking modal for every job complete | Idle play must stay hammerable; jobs use queued top banners |
| Confetti when Reduce Motion is enabled | HIG accessibility |
| Renaming currency or inventing “Job Pay” | Product rule: always Builder Bucks |
| Changing blueprint math / Starter Toolbox amounts | Balance freeze for this pass |

## Code map

| Piece | Location |
| --- | --- |
| Intensity / factories | `CelebrationStyle.swift` |
| Art mapping | `CelebrationArtKind.swift` |
| Vector illustrations | `Assets.xcassets/Celebrations`, `CelebrationIllustrationView.swift` |
| Banner shapes and layout | `CelebrationBannerView.swift` |
| Presentation, motion, confetti | `CelebrationPresenter.swift` |
| Feedback | `HammerFeedbackPlayer.playCelebration` |
| Renovation model | `RenovationSummary.swift` |
| Renovation UI | `RenovationConfirmViewController.swift` |
| Entry | `SpecialViewController` → confirm screen → Blueprint tree |
| Banner screenshot previews (Debug) | `-CelebrationBannerPreview=<kind>` |
| Committed banner shots | `docs/screenshots/banners/` |
| Tests | `CelebrationsAndRenovationTests.swift` |
