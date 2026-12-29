# Celebrations & Blueprint Renovation — research and decisions

Notes for the celebration toast redesign and Blueprint Renovation clarity pass. Currency is always **Builder Bucks**. Brand is **Hammer!**.

## Research — celebration feedback in idle / clicker games

| Source | Pattern | Takeaway for Hammer! |
| --- | --- | --- |
| Egg, Inc. | Short non-blocking toasts for research / prestige; farm chrome; clear “you gained X” | Non-modal toasts; big stamped gain line; woodshop chrome instead of farm purple |
| Cookie Clicker | Golden cookie sparkle + floating numbers; light feedback on every buy | Scale intensity: minor Yard buy ≠ job complete ≠ renovation |
| Idle Miner Tycoon / AdVenture Capitalist | Prestige / angel moments feel like events; cash register pops on buys | Major flourish only for Renovation; purchase toasts stay brief |
| Apple HIG — Motion | Meaningful motion; offer Reduce Motion alternatives | Spring entrance when allowed; fade-only + no confetti when Reduce Motion is on |
| Apple HIG — Feedback | Haptics reinforce success; never rely on color alone | Light / success / heavy haptics gated by Jobsite Settings; VoiceOver announcements on every celebration |

### Intensity ladder

| Intensity | Moments | Motion | Confetti | Haptics / sound |
| --- | --- | --- | --- | --- |
| **Minor** | Yard buy / hire / draft (success or shortfall) | Short spring or fade | None | Light impact only |
| **Medium** | Job / Work Order complete, Craftsmanship Mark, Golden Nail, Toolbox stamp, Supply Crate | Bounce + ribbon stamp | Sawdust / wood-chip / nail burst | Job-complete knock + success haptic |
| **Major** | Blueprint Renovation complete | Dimmed flourish, hammer-shake, longer hold | Dense brass + wood burst | Heavy + success; job-complete knock |

### Visual language (woodshop banners, not generic cards)

- **Hanging wooden-sign banners** with rope loops, continuous-corner chrome, and **notched ribbon / pennant stamps** (`JOB DONE!`, `MARKED!`, `RENOVATED!`)
- Border + fill share one layer (`cornerRadius` + `cornerCurve = .continuous` + `borderWidth`) so the stroke never mismatches the fill
- Event-specific vector illustrations (`CelebrationIllustrationView`) — picnic table, barn, trophy, golden nail, opening crate, blueprint + bunting, etc. — with a smiling hammer mascot on job clears
- Short readable copy; the art carries the moment
- Light bob / sparkle on the art when motion is allowed; `CAEmitterLayer` chips (wood, sawdust, nail, brass) — skipped under Reduce Motion
- Warm palette from `ConstructionTheme` + `Phase3Chrome` (safety orange, brass, blueprint navy, stamp green)

## Research — explaining prestige

| Source | Pattern | Takeaway |
| --- | --- | --- |
| Egg, Inc. Prestige / Soul Eggs | Gain number first; what resets vs what keeps | Keep Gain / Reset / Keep; show **120% → 230%** style production |
| AdVenture Capitalist angels | “Start over stronger” one-liner | Pitch: **Start a fresh job site — build faster forever.** |
| Cookie Clicker ascension | Heavenly chips as permanent power | Emphasize permanent Blueprint multiplier; spending perks never reduces it |
| Idle Miner Tycoon Prestige | Confirm cost/reset; anger when UI lies | Exact numbers; second confirmation; purchased Builder Bucks called out when kept |

### Renovation screen structure

1. Blueprint header + one-line pitch  
2. Before → after comparison (Blueprints + production % + “about N% faster…”)  
3. “Is now a good time?” hint (strong / fair / early from bonus size — **copy only**, no balance change)  
4. **You reset** / **You keep** lists with icons (accurate to `GameModel.performBlueprintRenovation`)  
5. Primary CTA **Renovate & build faster** → second confirm alert → major celebration  

### Accuracy rules (unchanged)

- Earned Builder Bucks reset; **purchased unspent** Builder Bucks are kept  
- Handles, Pro, cosmetics, perks, synergies, trophies, achievements, lifetime nails kept  
- Helpers / job progress / Work Orders / run nails reset  
- No price, IAP, Game Center, bundle, or save-key changes  

## Deliberately not copied

| Pattern skipped | Why |
| --- | --- |
| Egg Inc full-screen Soul Egg dashboard / second prestige currency UI | Renovation is one Yard action after Mountain Cabin — not a constant egg economy |
| Cookie Clicker wrinkler / heavenly chip shop chrome | Wrong fantasy; we stay woodshop + blueprint |
| Blocking modal for every job complete | Idle play must stay hammerable; jobs use queued top banners |
| Confetti when Reduce Motion is enabled | HIG accessibility |
| Renaming currency or inventing “Job Pay” | Product rule: always Builder Bucks |
| Changing blueprint math / Starter Toolbox amounts | Balance freeze for this pass |

## Code map

| Piece | Location |
| --- | --- |
| Intensity / factories | `CelebrationStyle.swift` |
| Art kinds | `CelebrationArtKind.swift` |
| Vector illustrations | `CelebrationIllustrationView.swift` |
| Banner / flourish + confetti + ribbon chrome | `CelebrationPresenter.swift` |
| Feedback | `HammerFeedbackPlayer.playCelebration` |
| Renovation model | `RenovationSummary.swift` |
| Renovation UI | `RenovationConfirmViewController.swift` |
| Yard entry | `YardViewController` Review → confirm VC |
| Banner screenshot previews | `-CelebrationBannerPreview=job\|mark\|golden\|renovated` |
| Committed banner shots | `docs/screenshots/banners/` |
| Tests | `CelebrationsAndRenovationTests.swift` |
