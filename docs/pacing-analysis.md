# Pacing

`Hammer + NailTests/PacingSimulationTests.swift` plays the real `GameModel` from a fresh save and
fails if these targets slip. Times are minutes:seconds.

## The simulated player

- Taps 4 times a second for 40 seconds, then rests for 20.
- Buys whatever adds the most nails per second per Builder Buck.
- Catches every Golden Nail.
- Renovates once the Blueprints on offer are a big jump, the same moment the game suggests it.

## Where things land

| Milestone | Time |
| --- | --- |
| First Apprentice | 0:03 |
| First handle (Worn Grip) | 0:15 |
| First Nail Gun | 0:29 |
| First helper upgrade | 1:06 |
| First Golden Nail | 1:47 |
| First Framing Crew | 3:52 |
| First Pneumatic Rig | 7:54 |
| First Crane Crew | 16:10 |
| First Sawmill | 29:15 |
| First renovation | 42:14 for 5 Blueprints |
| First Prefab Factory | 69:35, in the second run |
| Second renovation | 72:11 |
| First robots | 106:50, in the fourth run |

| Longest wait for a purchase | Limit | Now |
| --- | --- | --- |
| First 10 minutes | 60 s | 37 s |
| Later | 150 s | 82 s |

## Design rules

- Helpers cost 15% more each time, and each new type costs roughly ten times the last.
- Upgrades double output to push the wall out.
- Taps lead early and idle leads late. Swing upgrades borrow from crew output to keep tapping useful.
- N Blueprints take N⁴ × 100,000 nails in one run, so waiting always earns more, but ever more slowly.

## Save compatibility

`EconomyMigration.swift` converts older saves to schema 7 once:

- Progress on the current job keeps its share of the new length.
- Blueprints already waiting are kept, up to 2,000.
- Blueprints spent on retired tree nodes and Builder Bucks spent on crew synergies are refunded.
