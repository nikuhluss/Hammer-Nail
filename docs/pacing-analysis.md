# Pacing

`Hammer + NailTests/PacingSimulationTests.swift` plays the real `GameModel` from a fresh save and
fails if these targets slip. All currency is Builder Bucks. Times are minutes:seconds.

## The simulated player

- Taps 4 times a second for 40 seconds, then rests for 20. A quarter of taps are Perfect Strikes.
- Buys whatever adds the most nails per second per Builder Buck.
- Catches every Golden Nail.
- Renovates as soon as Build a Mountain Cabin is done.

## Where things land

| Milestone | Time |
| --- | --- |
| First handle (Worn Grip) | 0:06 |
| First Apprentice | 0:35 |
| First Golden Nail | 1:47 |
| First swing upgrade | 3:20 |
| First Nail Gun | 3:20 |
| First crew upgrade | 7:12 |
| First Framing Crew | 8:07 |
| First Pneumatic Rig | 11:19 |
| First Crane Crew | 19:53 |
| First Sawmill | 24:23 |
| First renovation | 32:39 for 11 Blueprints |
| Second renovation | 42:27 |
| First Prefab Factory | 48:56, in the second run |

| Target | Limit | Now |
| --- | --- | --- |
| Longest wait for a purchase, first 10 minutes | 90 s | 74 s |
| Longest wait for a purchase, later | 180 s | 103 s |

## Design rules

- Helpers cost 15% more each time. Crew milestones and upgrades double output to push the wall out.
- Long jobs pay part of their reward in stages, so income never arrives in one lump.
- Taps lead early and idle leads late. Tap upgrades that borrow from crew output keep tapping useful.
- Prestige pays by square root, so waiting longer always earns more Blueprints but at a falling rate.

## Save compatibility

`PacingMigration.swift` converts saves from before schema 5. Schema 6 added upgrades, the Blueprint
tree, and the Test Workshop. Older saves load with those fields empty and keep everything they had.
