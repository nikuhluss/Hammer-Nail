# Simplified UX — layout & information overhaul

Playtest feedback from build 27 asked for a layout that anyone can pick up
without reading much. Currency stays **Builder Bucks**. Economy values, pacing,
IAP IDs, Game Center IDs, bundle ID, and save keys are unchanged.

## Navigation

| Before | After |
| --- | --- |
| Jobsite Shop + Contractor Yard lived in the burger menu | Removed from the menu |
| Big centered **Contractor Yard** button on the HUD | Replaced by a side **nail tab** |

The nail tab is an upright nail doodle (`DesignDoodle.nail`) with a small coin
hint, peeking from the screen edge **opposite** the hammer
(`NailTabEdge.opposite(of:)`). It sits under the HUD card so it never covers
3D helper figures. 44pt+ hit target. Opens one **Shop** sheet
(`ShopHubViewController`) with segments **Yard** and **Jobsite**.

The burger menu keeps Leaderboard, Workshop Trophy Shelf, Customize Workshop,
**Progress**, Jobsite Settings, and Share Build Card.

## Short numbers

`ShortNumberFormatter` is the single on-screen formatter (HUD, cards, banners,
Welcome Back, Progress, celebrations). VoiceOver uses `spoken(_:)` for full
precision.

| Range | Example |
| --- | --- |
| &lt; 1,000 | `999` |
| Thousands → trillions | `1.2K`, `45.6K`, `185K`, `2.5M`, `1.2B`, `3.4T` |
| Beyond T | letter ladder `aa`, `ab`, … `az`, `ba`, … (×1,000 each step) |

Rates look like `1.15K/s`. Progress pairs use short forms (`53.3K/100K`) or a
percent. Labels use monospaced digits so values don’t jitter.

`ConstructionTheme.formatBucks` / `formatNailsPerSecond` call into this
formatter. Shop IAP copy still uses exact counts via `ShopProductCopy`.

## Yard cards

Shop-style cards: **effect (icon + numbers) → title/level → price pill**.
Blurbs move to a long-press tip. Price pills show a coin (or sparkle for
Blueprints) plus a short number; VoiceOver keeps full “Builder Bucks” wording.

Within each list, **still-to-do** rows sit above an expandable **Owned (N)**
row (`ShopListOrdering` + collapse). Helpers stay fully listed (always buyable).

### Yard wallet chips

- Always: **coin + short balance** (e.g. `185K`).
- **Perks tab only:** blueprint chip `14 (+140%)`, plus spendable count when &gt; 0.
- No “Spend” wording.

## Progress pane

`ProgressOverviewViewController` is a single pane of glass: job, next goal,
totals, crew, Blueprints, Craftsmanship Marks. Opened from the menu or by
tapping the HUD card. The HUD itself shows only Builder Bucks, rate, and job
progress.

Blueprints use the same boost language as renovation: `14 (+140%)`,
`Renovate +11 → +250%`, and `Perks N` when spendable.

## Blueprints

Plain model everywhere:

> Blueprints = permanent boost. Renovate to cash them in.

Boost is always a **percent above base** (`+0%`, `+140%`, …) — never absolute
`240%` / “production” / “lifetime” / “unspent” on player-facing chrome.

Renovation screen (compact for 6.1″): illustration → one-liner →
`Boost  +140% → +250%` with a `+11` chip → readiness badge
(`Great time!` / `Good time` / `Wait a bit`) → side-by-side Reset/Keep icon
rows (1–3 words) → **Renovate**.

First appearance shows one skippable tip
(`PlayerFeedbackPreferences.hasSeenBlueprintsTip`), never again.

## Files

| Piece | Location |
| --- | --- |
| Short numbers | `ShortNumberFormatter.swift` |
| List ordering | `ShopListOrdering.swift` |
| Shop hub | `ShopHubViewController.swift` |
| Progress | `ProgressOverviewViewController.swift` |
| Nail edge helper | `NailTabEdge` in `HammerSide.swift` |
| Tests | `ShortNumberFormatterTests`, `SimplifiedUXTests` |
| Screenshots | `docs/screenshots/simplified-ux/` |

## Screenshots

![HUD with nail tab](screenshots/simplified-ux/01-hud-nail-tab.png)
![Shop / Yard cards](screenshots/simplified-ux/02-shop-yard-cards.png)
![Progress](screenshots/simplified-ux/03-progress.png)
![Blueprints / renovation](screenshots/simplified-ux/04-blueprints-renovation.png)
![Large numbers](screenshots/simplified-ux/05-large-numbers.png)
