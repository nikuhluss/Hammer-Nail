# Game structure

How Hammer! is laid out, and where to change things.

## The loop

1. Hammer. Every nail pays 1 Builder Buck.
2. Hire helpers. They hammer for you, and each one costs 15% more than the last.
3. Buy upgrades. Own 1, 10, 25, and 50 of a helper and each unlocks an upgrade that doubles it.
4. Renovate. Start over with Blueprints, which boost everything for good and buy permanent perks.

Jobs mark progress and pay a small tip. Golden Nails and the sawdust pile are the only extras.
Before adding a system, check that it makes one of these four steps better.

## Screens

The header (news ticker, Builder Bucks, nails per second) and the four tabs stay on screen. One page
shows between them.

| Tab | What it holds | Code |
| --- | --- | --- |
| Build | The nail, Golden Nails, the sawdust pile | `GameViewController` |
| Store | Crew, Upgrades, Supplies | `StoreViewController`, `ShopViewController` |
| Renovate | Blueprints earned so far, and the way into the tree | `RenovateViewController` |
| More | Stats, looks, settings, save codes, start over, Test Workshop | `MoreViewController` |

The Blueprint tree opens full screen (`SkillTreeViewController`). Stats open as a sheet
(`StatsViewController`).

`GameViewController.refreshPage()` redraws the open page about four times a second. Pages compare
before they draw, so only call `gameDidChange()` after changing the game yourself.

The four layout rules that keep every button tappable are in [design-system.md](design-system.md#nothing-blocks-a-tap).

## Adding content

| To add | Edit | Notes |
| --- | --- | --- |
| A helper | `GameCatalog.helpers` | Its four upgrades follow from `UpgradeCatalog.helperTiers`. |
| An upgrade | `UpgradeCatalog` | It appears in the Store when its unlock rule passes. |
| A Blueprint tree node | `SkillTreeCatalog` | Give it a position, parents, and cost. The screen draws from this list. |
| A headline | `NewsTicker` | |

Run `PacingSimulationTests` after any change to a price or an output.

## What survives what

`SaveTiers.swift` keeps one list of what each kind of reset clears.

| Data | Renovate | Start over |
| --- | --- | --- |
| Crew, handles, upgrades, earned Builder Bucks, job progress | Cleared | Cleared |
| Blueprints, tree, achievements, earned looks | Kept | Cleared |
| Paid Builder Bucks and purchases | Kept | Kept |
| Settings and wall colour | Kept | Kept |

The Test Workshop is a separate save. It sends nothing to Game Center, and Builder Bucks bought
there go to the live save.
