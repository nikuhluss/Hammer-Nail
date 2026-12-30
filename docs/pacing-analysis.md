# Pacing

`Hammer + NailTests/PacingSimulationTests.swift` plays the real `GameModel` from a fresh save and
fails if these targets slip. Times are minutes:seconds.

## The simulated player

- Taps 4 times a second for 40 seconds, then rests for 20.
- Buys whatever adds the most nails per second per Builder Buck.
- Catches every Golden Nail.
- Starts the next house the moment one is finished.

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
| First house | 32:57 |

| House | Nails | Time to build |
| --- | --- | --- |
| Cottage | 20M | 33 min |
| Farmhouse | 250M | 25 min |
| Townhouse | 6B | 21 min |
| Beach House | 200B | 17 min |
| Windmill | 5T | 25 min |
| Lighthouse | 40T | 44 min |
| Mansion | 150T | 47 min |
| Castle | 500T | 60 min |

Later houses take 4 times the nails of the one before. CI plays the first three.

| Longest wait for a purchase | Limit | Now |
| --- | --- | --- |
| First 10 minutes | 60 s | 37 s |
| Later | 150 s | 82 s |

## Design rules

- Helpers cost 15% more each time, and each new type costs roughly ten times the last.
- Upgrades double output to push the wall out.
- Taps lead early and idle leads late. Swing upgrades borrow from crew output to keep tapping useful.
- Every house doubles all nails. The reward never grows by waiting, so there is no "right moment" to explain.

## Save compatibility

`EconomyMigration.swift` converts older saves once. Blueprints are converted while decoding `GameState`:

- Progress on the current job keeps its share of the new length.
- Blueprints become houses worth at least the same boost, plus one house if any perks were bought.
- A renovation that was waiting becomes a finished house.
- Builder Bucks spent on crew synergies are refunded.
