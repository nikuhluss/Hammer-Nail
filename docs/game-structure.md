# Game structure

How Hammer! is laid out, and where to change things.

## The loop

1. Hammer. Every nail pays 1 Builder Buck.
2. Hire helpers. They hammer for you, and each one costs 15% more than the last.
3. Buy upgrades. Own 1, 10, 25, and 50 of a helper and each unlocks an upgrade that doubles it.
4. Build a house. Fill it with nails, then start the next one. Crew, upgrades, and Builder Bucks start
   over, every nail counts double, and a new kind of helper joins for free.

There is no second currency and nothing to choose or time. A house is done or it isn't.
Show real numbers and counts to the player, never percentages.

Jobs mark progress and pay a small tip. Golden Nails and the sawdust pile are the only extras.
Before adding a system, check that it makes one of these four steps better.

## Screens

The header (news ticker, Builder Bucks, nails per second) and the four tabs stay on screen. One page
shows between them.

| Tab | What it holds | Code |
| --- | --- | --- |
| Build | The nail, Golden Nails, the sawdust pile | `GameViewController` |
| Store | Crew, Upgrades, Supplies | `StoreViewController`, `ShopViewController` |
| Houses | The house being built, what finishing it gives, what starts over | `HousesViewController` |
| More | Stats, looks, settings, save codes, start over, Practice Workshop | `MoreViewController` |

Stats open as a sheet (`StatsViewController`).

Behind the nail, the crew works on random tasks (`WorkerTasks.swift`) and a small building goes up with
the current job.

`GameViewController.refreshPage()` redraws the open page about four times a second. Pages compare
before they draw, so only call `gameDidChange()` after changing the game yourself.

The four layout rules that keep every button tappable are in [design-system.md](design-system.md#nothing-blocks-a-tap).

## Adding content

| To add | Edit | Notes |
| --- | --- | --- |
| A helper | `GameCatalog.helpers` | Its four upgrades follow from `UpgradeCatalog.helperTiers`. |
| An upgrade | `UpgradeCatalog` | It appears in the Store when its unlock rule passes. |
| A house | `HouseCatalog.houses` | Add `house-<id>` to `Assets.xcassets/Houses`, 160×136, ground line at 132. |
| Something for the crew to do | `WorkerTask` | Give it a tool on the arm and a motion. Keep it off the nail. |
| A headline | `NewsTicker` | |

Run `PacingSimulationTests` after any change to a price or an output.

## What survives what

`SaveTiers.swift` keeps one list of what each kind of reset clears.

| Data | New house | Start over |
| --- | --- | --- |
| Crew, handles, upgrades, earned Builder Bucks, job progress | Cleared | Cleared |
| Finished houses, achievements, earned looks | Kept | Cleared |
| Paid Builder Bucks and purchases | Kept | Kept |
| Settings and wall colour | Kept | Kept |

The Practice Workshop is a separate save. It sends nothing to Game Center, and Builder Bucks bought
there go to the live save.
