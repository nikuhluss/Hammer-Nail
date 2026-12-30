# Simplified UX — layout & information overhaul

Playtest feedback from build 27 asked for a layout that anyone can pick up
without reading much. Currency stays **Builder Bucks**. Economy values, pacing,
IAP IDs, Game Center IDs, bundle ID, and save keys are unchanged.

## Navigation

| Before | After |
| --- | --- |
| Jobsite Shop + Contractor Yard lived in the burger menu | Removed from the menu |
| Big centered **Contractor Yard** button on the HUD | Replaced by a side **nail tab** |

The nail tab is a doodle (`DesignDoodle.nail`) peeking from the screen edge
**opposite** the hammer (`NailTabEdge.opposite(of:)`). It opens one **Shop**
sheet (`ShopHubViewController`) with segments **Yard** and **Jobsite**.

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

Within each list, **still-to-do** rows (affordable first, then locked) sit above
**completed / maxed / owned** rows (`ShopListOrdering`).

## Progress pane

`ProgressOverviewViewController` is a single pane of glass: job, next goal,
totals, crew, Blueprints, Craftsmanship Marks. Opened from the menu or by
tapping the HUD card. The HUD itself shows only Builder Bucks, rate, and job
progress.

## Blueprints

Plain model everywhere:

> Blueprints = permanent boost. Renovate to cash them in.

Wallet / Progress show **You have N (+X%)** and, when relevant, **Renovate now**
and **Spend** counts — no “lifetime / unspent / production” jargon unless the
player actually has Blueprints to spend. First appearance shows one skippable
tip (`PlayerFeedbackPreferences.hasSeenBlueprintsTip`), never again.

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
