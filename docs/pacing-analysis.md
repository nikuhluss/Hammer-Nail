# Pacing analysis

This compares the Hammer! economy on `main` at `1890c36` (before) with the retuned economy (after). All currency is Builder Bucks. Times are minutes:seconds from a fresh save.

## Summary

| Milestone | Before | After |
| --- | --- | --- |
| First purchase (Worn Grip) | 0:04 | 0:06 |
| First helper (Apprentice) | 0:46 | 0:35 |
| First Golden Nail | 1:45 | 1:47 |
| First Nail Gun | 1:45 | 3:00 |
| First synergy (Nail Gun Tap Assist) | 4:33 | 7:23 |
| Build a Backyard Shed (job 9) | 6:57 | 13:30 |
| First Crane Crew | 6:57 | 16:26 |
| First renovation and perks | 10:39 | 38:38 |
| Blueprints at first renovation | 11 (2.1×) | 11 (2.1×) |
| Blueprints if waiting 10 more minutes | 68 | 18 |
| Length of second run | 2:26 | 12:37 |
| Separate purchase moments in run 1 | 13 | 60 |
| Longest gap, first 10 min (target < 90s) | 73s | 75s |
| Longest gap, after 10 min (target < 180s) | n/a | 93s |

"n/a" means the run ended before a gap started in that window.

## Research

Sources: Anthony Pecorella's *The Math of Idle Games* series (Kongregate) and his GDC talk *Quest for Progress*, plus the well-known systems in Cookie Clicker, AdVenture Capitalist, Egg, Inc. and Idle Miner Tycoon.

| Principle | Guidance | How Hammer! applies it |
| --- | --- | --- |
| Cost growth | `cost = base × r^owned`, usually r = 1.07–1.15. Cookie Clicker uses 1.15; AdVenture Capitalist varies by business. | Helpers keep 1.15. |
| Production vs cost | Linear production falls behind exponential cost, which creates a soft wall. | Milestone 2× boosts at 10, 25 and 50 owned push the wall out. |
| Purchase cadence | A buy every few seconds at first, stretching toward minutes. | Stage payments keep income flowing during long jobs. |
| Unlock cadence | Introduce something new every few minutes early on. | Handle, helper, Golden Nail, Nail Gun and synergy arrive in sequence. |
| Taps vs idle | Taps lead early and idle takes over. Cookie Clicker keeps clicks relevant by tying them to production. | Stronger early helpers; Nail Gun Tap Assist adds 12% of idle output to each tap. |
| Prestige | Pecorella's rule of thumb is to reset for +50–200% prestige currency, using a log or square-root formula. A first reset around 30–60 minutes for about 2× is a common target. | First renovation near 39 minutes for 11 Blueprints (2.1×). |
| Offline | Idle Miner and Egg, Inc. cap offline earnings so returning feels good without replacing play. | 8 hours, or 16 with Pro Hammer, unchanged. |

## Simulation

`ci_scripts/pacing_sim.py` reads the "after" numbers straight from `GameCatalog.swift`, `Phase3Catalog.swift` and `ProgressionReveal.swift`. `Hammer + NailTests/PacingSimulationTests.swift` plays the same strategy through the real `GameModel`. Both pin the same checkpoint times and must agree within 10%.

- The player taps 4 times a second for 40 seconds, then rests for 20. A quarter of taps are Perfect Strikes.
- The player buys whatever adds the most nails per second per Builder Buck, looking ahead to the next crew milestone. If the best buy is more than 15 seconds of income away, the player takes the best affordable option worth at least a quarter as much.
- Every Golden Nail is caught. Rewards follow the 55% Foreman Rush rate in a fixed pattern.
- The player renovates as soon as Build a Mountain Cabin is done and spends Blueprints on the cheapest perk ranks.
- A gap is the time between two moments when the player buys something. Several buys in the same second count once.

Run `python3 ci_scripts/pacing_sim.py` for the report or add `--check` to verify the targets.

## Problems and fixes

1. **The first run was over in about 11 minutes.** The last four jobs each took about a minute, less than half as long as the Shed before them. Job lengths now grow with production, so every job takes longer than the one before and renovation arrives near 39 minutes.
2. **Income came in lumps.** Builder Bucks only arrived when a job ended, giving 13 purchase moments in a run. An earlier draft of this change stretched jobs without fixing that and produced a 265-second gap from 22:01 to 26:26 during Build a Treehouse. Jobs from Frame a Closet onward now pay 70% of their reward in evenly spaced stages. The total reward is unchanged.
3. **Early helpers were poor value.** Every helper gave the same 0.01 nails/s per Builder Buck, so handles won easily. Helpers are stronger, and the Apprentice and Crane Crew are cheaper.
4. **Work Orders farmed Blueprints.** The first Work Order was 5% the length of the Cabin, and ten minutes of them raised the payout from 11 to 68 Blueprints. Work Orders now start at 15 million nails.
5. **The goal button hid new features.** It always preferred the cheapest helper, so synergies, perks and renovation were rarely suggested. Renovation also sat below 13 finished jobs.
6. **Starter Toolbox was weak and delayed.** Rank 1 gave 50 Builder Bucks, and buying it after renovating did nothing until the next run.

## Tuning changes

| Helper | Cost before | Cost after | Nails/s before | Nails/s after |
| --- | --- | --- | --- | --- |
| Apprentice | 50 | 40 | 0.5 | 1 |
| Nail Gun | 200 | 200 | 2 | 3.5 |
| Framing Crew | 1,000 | 1,000 | 10 | 15 |
| Pneumatic Rig | 5,000 | 5,000 | 50 | 75 |
| Crane Crew | 25,000 | 22,000 | 250 | 300 |

| Setting | Before | After |
| --- | --- | --- |
| Titanium Core | 75 nails per hit | 100 nails per hit |
| Fix a Fence Board reward | 55 | 60, enough for Taped Grip after Worn Grip |
| Stage payments | None | 2–9 per job from Frame a Closet on, 4 per Work Order |
| Work Order #1 | 100,000 nails, 80,000 reward, ×1.35 | 15,000,000 nails, 900,000 reward, ×1.2 |
| Blueprint nail bonus | √(nails / 100,000) | √(nails / 2,000,000) |
| Apprentice Framing Boost | +2% per Apprentice | +4% per Apprentice |
| Golden Nail interval | 75–140s | 80–140s |
| Golden Nail burst | 28% of job reward | 15% of job reward |
| Starter Toolbox | 50 / 200 / 1,000 / 5,000 / 25,000 | 500 / 1,500 / 4,000 / 10,000 / 25,000 |
| Renovation hint | "Strong" at 8+ Blueprints | Based on relative gain (1.45× strong, 1.2× fair) |

A Starter Toolbox rank bought during the first three jobs of a run now pays out immediately. The smaller burst offsets the fact that several Golden Nails can appear during one long job.

Left unchanged: helper cost growth, crew milestones, synergy costs, perk costs, the +10% per Blueprint, offline caps, Supply Crate amounts, IAP products and prices, and Game Center IDs and thresholds. The 10,000 and 1,000,000 nail achievements are still reached during the first run.

## Reveals and nudges

`ProgressionReveal.swift` controls visibility only. Any purchase the player can afford is allowed, including with Supply Crate Builder Bucks. Players who have renovated see everything.

| Feature | Appears |
| --- | --- |
| Morning Toolbox card | After the first job |
| Golden Nails | After three jobs |
| Helper rows | Every helper owned or affordable, plus the next one |
| Crew Synergies | After hiring a Nail Gun or better |
| Perks tab | With the first Blueprints |

The goal button now reads "New:" for a newly available helper type, synergy or perk, and puts a strong renovation first. Tapping it opens the matching Yard tab. The Jobs tab scrolls to the active job or to Renovation.

## Results

### Jobs

| Job | Nails before | Nails after | Stage payments | Done before | Done after | Took before | Took after |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1. Hang a Picture Frame | 25 | 35 | 0 | 0:04 | 0:06 | 0:04 | 0:06 |
| 2. Fix a Fence Board | 55 | 100 | 0 | 0:11 | 0:18 | 0:07 | 0:12 |
| 3. Build a Birdhouse | 140 | 300 | 0 | 0:26 | 0:35 | 0:15 | 0:17 |
| 4. Repair a Porch Step | 350 | 600 | 0 | 0:46 | 1:23 | 0:20 | 0:48 |
| 5. Frame a Closet | 800 | 1,600 | 2 | 1:21 | 2:19 | 0:35 | 0:56 |
| 6. Build a Picnic Table | 2,000 | 4,500 | 3 | 2:17 | 3:52 | 0:56 | 1:33 |
| 7. Renovate a Kitchen Wall | 5,000 | 17,000 | 4 | 3:30 | 6:10 | 1:13 | 2:18 |
| 8. Raise a Deck | 15,000 | 65,000 | 5 | 4:33 | 9:34 | 1:03 | 3:24 |
| 9. Build a Backyard Shed | 50,000 | 320,000 | 6 | 6:57 | 13:30 | 2:24 | 3:56 |
| 10. Build a Treehouse | 110,000 | 1,100,000 | 6 | 7:56 | 18:12 | 0:59 | 4:42 |
| 11. Raise a Timber Barn | 280,000 | 4,000,000 | 7 | 8:43 | 23:55 | 0:47 | 5:43 |
| 12. Finish a Tiny House | 750,000 | 15,000,000 | 7 | 9:35 | 30:30 | 0:52 | 6:35 |
| 13. Build a Mountain Cabin | 2,000,000 | 34,000,000 | 9 | 10:38 | 38:37 | 1:03 | 8:07 |

### Upgrades and events

| Upgrade | Before | After |
| --- | --- | --- |
| Worn Grip | 0:04 | 0:06 |
| Taped Grip | 0:26 | 0:18 |
| Hickory Handle | 0:46 | 1:23 |
| Fiberglass Shaft | 1:45 | 4:06 |
| Shock-Absorbing | 3:30 | 8:03 |
| Titanium Core | 4:33 | 16:12 |
| First Apprentice | 0:46 | 0:35 |
| First Nail Gun | 1:45 | 3:00 |
| First Framing Crew | 2:17 | 8:03 |
| First Pneumatic Rig | 5:45 | 12:05 |
| First Crane Crew | 6:57 | 16:26 |
| Apprentice Framing Boost | 5:45 | 8:10 |
| Nail Gun Tap Assist | 4:33 | 7:23 |
| Pneumatic Crane Boost | 7:56 | 16:26 |
| First Golden Nail | 1:45 | 1:47 |

### Perks

| Perk | Rank 1 before | Rank 1 after | Rank 2 before | Rank 2 after | Rank 3 before | Rank 3 after |
| --- | --- | --- | --- | --- | --- | --- |
| Crew Discount | 10:39 | 38:38 | 10:39 | 38:38 | 13:05 | 51:15 |
| Starter Toolbox | 10:39 | 38:38 | 10:39 | 38:38 | 13:05 | 51:15 |
| Lucky Jobsite | 10:39 | 38:38 | 10:39 | 38:38 | 14:57 | 59:11 |
| Stronger Perfect Strikes | 10:39 | 38:38 | 13:05 | 51:15 | 14:57 | 59:11 |
| Better Offline Crew | 10:39 | 38:38 | 13:05 | 51:15 | 14:57 | 59:11 |

### Time between purchases

| Window | Median before | Median after | Longest before | Longest after |
| --- | --- | --- | --- | --- |
| 0–2 min | 22s | 14s | 59s | 48s |
| 2–10 min | 59s | 28s | 73s | 75s |
| After 10 min | n/a | 40s | n/a | 93s |

The longest early gap is now 75s starting at 9:55 (Build a Backyard Shed). The longest later gap is 93s starting at 34:30 (Build a Mountain Cabin). The tests require under 90s in the first 10 minutes and under 180s after that.

### Tap share of nails

| Minutes | Tap share before | Tap share after |
| --- | --- | --- |
| 1 | `████████████████████` 99% | `██████████████████░░` 92% |
| 2–3 | `██████████████████░░` 88% | `████████████████░░░░` 79% |
| 4–6 | `██████████████░░░░░░` 68% | `█████████░░░░░░░░░░░` 44% |
| 7–10 | `██████░░░░░░░░░░░░░░` 29% | `████████░░░░░░░░░░░░` 40% |
| 11–20 | run over | `█████░░░░░░░░░░░░░░░` 27% |
| 21–30 | run over | `████░░░░░░░░░░░░░░░░` 22% |
| 31–38 | run over | `████░░░░░░░░░░░░░░░░` 22% |

Shares are averaged per minute. Late taps settle near a fifth of output because of Nail Gun Tap Assist.

### Renovation timing

Renovating is worthwhile as soon as it unlocks, at 38:38, because 11 Blueprints give 2.1× production. The second run takes 12:37 and the third 7:56.

| Time spent on Work Orders | Blueprints before | Blueprints after |
| --- | --- | --- |
| None | 11 | 11 |
| 5 min | 48 | 14 |
| 10 min | 68 | 18 |
| 20 min | 110 | 25 |

### Other play styles

| Play style | Renovation before | Renovation after | Gaps before (early / late) | Gaps after (early / late) |
| --- | --- | --- | --- | --- |
| Default (4 taps/s) | 10:39 | 38:38 | 73s / n/a | 75s / 93s |
| 3 taps/s | 12:59 | 42:47 | 151s / 67s | 51s / 106s |
| 5 taps/s | 10:26 | 37:33 | 103s / n/a | 70s / 117s |
| Mostly idle (15s on, 45s off) | 15:11 | 46:10 | 101s / 75s | 72s / 122s |
| Ignores every Golden Nail | 15:04 | 58:11 | 151s / 101s | 120s / 167s |
| Holds nonstop (10 hits/s) | 6:57 | 23:12 | 72s / n/a | 58s / 66s |

The gap targets are enforced for the default player. Ignoring every Golden Nail can stretch one early gap to about two minutes.

## Save compatibility

Save keys and format are unchanged. The schema version moves from 4 to 5 so a one-time migration in `PacingMigration.swift` can run:

- Progress in the current job keeps the same percentage.
- Stage payments for progress already made are credited, so the job still pays in full.
- Run nails are scaled by 20, matching the new divisor, so pending Blueprints stay exactly the same. Lifetime nails are untouched.

Owned handles, helpers, synergies, perks, Blueprints and purchased Builder Bucks carry over. No upgrade got weaker or more expensive and no job reward dropped. `PacingTuningTests.swift` covers this.
