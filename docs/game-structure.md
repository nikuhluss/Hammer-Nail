# Game structure

How Hammer! is laid out, and where to change things.

## Screens

The header (news ticker, Builder Bucks, nails per second) and the five tabs stay on screen. One page
shows between them.

| Tab | What it holds | Code |
| --- | --- | --- |
| Build | The nail, Golden Nails, quick buttons, the sawdust pile | `GameViewController` |
| Store | Crew, Upgrades, Supplies | `StoreViewController`, `ShopViewController` |
| Special | Renovation, switches, Biscuit, seasons, quick-button pins, looks | `SpecialViewController` |
| Stats | Totals, multipliers, owned upgrades, Craftsmanship Marks | `StatsViewController` |
| More | Settings, About, Version History, start over, save codes, Test Workshop | `MoreViewController` |

The Blueprint tree opens full screen over the tabs (`SkillTreeViewController`).

`GameViewController.refreshPage()` redraws the open page about four times a second. Pages compare
before they draw, so only call `gameDidChange()` after changing the game yourself.

## Adding content

| To add | Edit | Notes |
| --- | --- | --- |
| A Blueprint tree node | `SkillTreeCatalog` | Give it a position, parents, and cost. The screen draws from this list. |
| An upgrade | `UpgradeCatalog` | It appears in the Store when its unlock rule passes. |
| A Special card | `SpecialCard` | `requiredNodes` decides when it shows. |
| A quick button | `QuickButton` | Same rule: it needs its tree node. |
| A headline | `NewsTicker` | |

## What survives what

`SaveTiers.swift` keeps one list of what each kind of reset clears.

| Data | Renovate | Start over |
| --- | --- | --- |
| Crew, earned Builder Bucks, upgrades, job progress, Biscuit's level | Cleared | Cleared |
| Handles, synergies, Kept Tools, Blueprints, tree, Marks | Kept | Cleared |
| Paid Builder Bucks and purchases | Kept | Kept |
| Settings, pins, wall and sawdust colours | Kept | Kept |

The Test Workshop is a separate save. It sends nothing to Game Center, and Builder Bucks bought
there go to the live save.
