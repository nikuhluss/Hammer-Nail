# Pacing analysis — Hammer!

Currency is always **Builder Bucks**. Brand is **Hammer!**.

This document compares a headless simulation of the economy **before** and **after** the
pacing polish. The simulator mirrors `GameCatalog` / `Phase3Catalog` / `GameModel` formulas
exactly (verified in `ci_scripts/pacing_sim.py` and `PacingSimulationTests.swift`).

## Research summary (idle / incremental math)


Sources: Anthony Pecorella, *The Math of Idle Games* Parts I–III (Kongregate / GDC Europe 2016);
Cookie Clicker; AdVenture Capitalist; Egg, Inc.; Idle Miner Tycoon.

| Principle | Guidance | Hammer! application |
| --- | --- | --- |
| Exponential costs | `cost = base × growth^owned`, growth typically **1.07–1.15** | Helpers use **1.15** (Cookie Clicker–like) |
| Linear / poly production | Production grows slower than cost → natural soft wall | Helpers linear × milestone 2× at 10/25/50 |
| Time-to-purchase | Early buys every few seconds; stretch to minutes | Job payouts + handle ladder fund frequent early Yard spends |
| Always a choice | Player should usually have an affordable or near-affordable meaningful buy | Avoid multi-minute dead zones; keep next handle/helper in reach |
| Unlock cadence | New mechanic every few minutes early | Helpers → synergies → Work Orders → Renovation / Perks |
| Click vs idle | Clicks dominate early; idle takes over; click power scales with production | Handles + Nail Gun Tap Assist; early jobs short |
| Prestige timing | First prestige ~**30–60 min**; worth it near **~2×** production | Blueprint Renovation after Cabin; +10% per Blueprint |
| Offline | Cap prevents overnight runaway; still a welcome-back moment | 8h / 16h Pro + Offline Crew perk |
| Avoid walls | Milestone multipliers + prestige reset the exponential | Crew milestones + Renovation |


## Simulation assumptions

- Tap rate while active: **4 taps/sec**
- Active duty cycle: **55%** (sessions of play mixed with short idle)
- Strategy: greedy best nails-per-Builder-Buck (handles, helpers, synergies)
- Golden Nails: caught every mid-interval spawn; alternating Foreman Rush / BB burst
- No IAP / Pro Hammer (fair free-player path)
- First Renovation taken when production gain ≥ ~1.9× (research: prestige worth it near 2×)

## Before vs after — key milestones

| Milestone | Before | After | Target |
| --- | --- | --- | --- |
| Job 1 Picture | 10s | 10s | ≤ 15s |
| Job 2 Fence | 22s | 24s | ≤ 45s |
| Job 3 Birdhouse | 51s | 75s | 1–3 min |
| Job 4 Porch | 1.5 min | 2.2 min | 2–5 min |
| Job 5 Closet | 1.9 min | 2.4 min | 4–8 min |
| Job 6 Picnic | 2.4 min | 5.8 min | 6–12 min |
| Job 7 Kitchen | 4.0 min | 8.9 min | 10–18 min |
| Job 8 Deck | 5.5 min | 14.1 min | 15–25 min |
| Job 9 Shed | 7.8 min | 20.1 min | 20–35 min |
| Job 10 Treehouse | 9.0 min | 26.4 min | 25–40 min |
| Job 11 Barn | 10.2 min | 33.1 min | 30–50 min |
| Job 12 Tiny House | 11.1 min | 37.5 min | 35–55 min |
| Job 13 Cabin | 12.4 min | 43.2 min | 40–60 min |
| First Renovation | 12.39 min | 43.25 min | 30–60 min |
| Tap vs idle nail share | 0.219/0.781 | 0.225/0.775 | early tap-heavy → idle |
| Longest purchase gap | 95.8s | 265.0s | avoid multi-minute walls early |
| Longest dead zone | 95.8s | 265.0s | < 90s early / < 3 min mid |

## Problems found (baseline)

- **First Renovation too early (~12 min)** vs 30–60 min prestige window — Cabin completed before mid-game systems had room to breathe.
- **Mid/late chapters blurred together** (Shed→Cabin in ~5 min) — exponential helper growth outran job nail requirements.
- **Idle overtakes too early** on a full-run average; opening minutes need tap dominance (after: ~89% taps in first 5 min in the Swift/Python sims).
- **Perks tab / late helpers / Golden Nails visible before meaningful** — empty Perks before Blueprints; Crane hireable on day one if the wallet somehow spiked.

## Fixes applied (after)

See PR description and catalog comments in `GameCatalog.swift` / `Phase3Catalog.swift` /
`ProgressionReveal.swift`. Summary of levers:

- Stretched mid/late job nails + Builder Bucks so Cabin / first Renovation lands ~**43 min**
- Softened helper NPS / raised bases; strengthened handle click ladder so early taps matter
- Work Order bases raised with Cabin so the post-board handoff is not an instant second Renovation
- Golden Nail interval 95–170s (was 75–140); synergy costs nudged later
- Reveal timing: Perks tab after Blueprints/Renovation; helper chapter gates + chain unlock; Golden Nail after Birdhouse or first hire; synergies section after crew exists
- **Save compatibility**: no key/format changes; owned levels kept; new costs apply to next purchases only

## Income mix (after)

- Tap nails: **0.225**
- Idle nails: **0.775**
- Golden Nail claims: **21**
- Avg seconds between purchases: **15.85**

## Regenerating

```bash
python3 ci_scripts/pacing_sim.py --markdown docs/pacing-analysis.md
```

Swift twin asserts target ranges: `Hammer + NailTests/PacingSimulationTests.swift`.
