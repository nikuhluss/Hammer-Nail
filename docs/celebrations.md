# Celebrations and starting over — research and decisions

Notes for celebration toasts and the Houses screen. Currency is always **Builder Bucks**. Brand is **Hammer!**.

## Research — celebration feedback in idle / clicker games

| Source | Pattern | Takeaway for Hammer! |
| --- | --- | --- |
| Egg, Inc. | Short non-blocking toasts for research / prestige; farm chrome; clear “you gained X” | Non-modal toasts; big stamped gain line; woodshop chrome instead of farm purple |
| Cookie Clicker | Golden cookie sparkle + floating numbers; light feedback on every buy | Scale intensity: minor Store buy ≠ job complete ≠ house done |
| Idle Miner Tycoon / AdVenture Capitalist | Prestige / angel moments feel like events; cash register pops on buys | Major flourish only for a finished house; purchase toasts stay brief |
| Apple HIG — Motion | Meaningful motion; offer Reduce Motion alternatives | Spring entrance when allowed; fade-only + no confetti when Reduce Motion is on |
| Apple HIG — Feedback | Haptics reinforce success; never rely on color alone | Light / success / heavy haptics gated by Jobsite Settings; VoiceOver announcements on every celebration |

### Intensity ladder

| Intensity | Moments | Motion | Confetti | Haptics / sound |
| --- | --- | --- | --- | --- |
| **Minor** | Store purchase or shortfall | Short slide or fade | None | Light impact only |
| **Medium** | Job / Work Order complete, Craftsmanship Mark, Golden Nail, Supply Crate | Ribbon slide-in + art motion | Sawdust / wood-chip / nail burst | Job-complete knock + success haptic |
| **Major** | House finished | Dimmed flourish, hammer-shake, longer hold | Dense brass + wood burst | Heavy + success; job-complete knock |

### Visual language (illustrated woodshop banners)

- Everyday celebrations are **wide ribbon banners** with folded, notched tails. They slide in from the left and out to the right.
- **HOUSE DONE!** is a hanging blue pennant with a folded ribbon across the top.
- Each piece of chrome is one `CAShapeLayer` that fills and strokes the same path, so the border and fill always share corners. The old mismatch came from a header with an 8pt radius sitting inside a card with a 16pt radius.
- **Vector art** lives in `Assets.xcassets/Celebrations` as SVG. Every job has its own build plus a smiling hammer mascot. Other scenes cover the trophy, each helper, handle, both Golden Nail rewards, the toolbox, the supply crate and sunrise over the workshop. Houses are in `Assets.xcassets/Houses`.
- Visible copy is short. VoiceOver still announces the full original wording.
- Art pops in, bobs gently, and twinkles. With Reduce Motion on, banners only fade and the art and confetti stay off.
- Banners span the iPhone width, stop growing on iPad, and stack vertically at accessibility text sizes.

Screenshots: [`docs/screenshots/banners/`](screenshots/banners/README.md)

## Explaining a fresh start

Player feedback was that Blueprints, percentages, and a "wait a bit" hint were too much to take in.
The Houses screen follows from that:

1. A picture of the house, filled with color as nails go in.
2. One count: nails to go, or **Finished!**
3. **You get**: `×2 → ×4` on every nail, and the free helpers, each as a picture and a number.
4. **Starts over**: Bucks, crew, and upgrades, as `136 → 10`. Shown only when there is a choice to make.
5. One button, then one short confirmation, because it can't be undone.

What is kept is not listed. Purchased Builder Bucks that are still unspent stay, and the count shows it.

## Deliberately not copied

| Pattern skipped | Why |
| --- | --- |
| A second currency, a perk tree, or a reward that grows by waiting | Each one needs explaining. A house is done or it isn't |
| Cookie Clicker wrinkler / heavenly chip shop chrome | Wrong fantasy; we stay in the woodshop |
| Blocking modal for every job complete | Idle play must stay hammerable; jobs use queued top banners |
| Confetti when Reduce Motion is enabled | HIG accessibility |
| Renaming currency or inventing “Job Pay” | Product rule: always Builder Bucks |

## Code map

| Piece | Location |
| --- | --- |
| Intensity / factories | `CelebrationStyle.swift` |
| Art mapping | `CelebrationArtKind.swift` |
| Vector illustrations | `Assets.xcassets/Celebrations`, `CelebrationIllustrationView.swift` |
| Banner shapes and layout | `CelebrationBannerView.swift` |
| Presentation, motion, confetti | `CelebrationPresenter.swift` |
| Feedback | `HammerFeedbackPlayer.playCelebration` |
| House rules and numbers | `HouseCatalog.swift` |
| Houses screen | `HousesViewController.swift` |
| Banner screenshot previews (Debug) | `-CelebrationBannerPreview=<kind>` |
| Committed banner shots | `docs/screenshots/banners/` |
| Tests | `CelebrationTests.swift`, `HouseTests.swift` |
