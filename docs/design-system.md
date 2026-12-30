# Hammer! design system

The whole game shares the soft, playful look of the illustrated celebration banners
([`screenshots/banners/`](screenshots/banners/)): cream paper, walnut ink, rounded type,
and small outlined illustrations. The currency is always written **Builder Bucks**.

## Where things live

| Piece | Location |
| --- | --- |
| Colors, type, spacing, radii, strokes, shadows, motion, buttons, art helpers | `Hammer + Nail/DesignSystem.swift` |
| Older color and font names, now aliases of the tokens above | `Hammer + Nail/ConstructionTheme.swift` |
| Blueprint and brass colors, stat tiles, punch strip | `Hammer + Nail/Phase3Chrome.swift` |
| Small icons | `Assets.xcassets/Doodles` (`DesignDoodle`) |
| Illustrations for jobs, helpers, perks, and rewards | `Assets.xcassets/Celebrations` (`CelebrationArtKind`) |
| Tests | `Hammer + NailTests/DesignSystemTests.swift` |

## Color

| Token | Hex | Use |
| --- | --- | --- |
| `cream` | `#F8EEDB` | Screen background |
| `card` | `#FFF9EE` | Cards and panels |
| `parchment` | `#F1E4CC` | Locked rows, unavailable pills, tracks |
| `walnut` | `#2E1A0E` | Primary text |
| `walnutSoft` / `walnutMuted` | `#5E3F29` / `#7A4E2C` | Secondary text |
| `honey` | `#F6C65B` | Secondary actions, with walnut text |
| `warmOrange` | `#B84C10` | Primary actions, with white text |
| `orangeInk` | `#A8460F` | Orange text and links |
| `tangerine` | `#ED731F` | Decoration only, such as progress bars |
| `blueprint` | `#2C5684` | Blueprint text and fills |
| `sage` / `sageInk` | `#3B7A50` / `#2F5E3C` | Switches and success text |
| `ownedFill` | `#24573A` | Owned badges |
| `outline` | `#4A2C17` | Illustration outlines, borders, shadows |

Each accent also has a pale `…Wash` surface. Every text color clears 4.5:1 on every light
surface, and every button style clears 4.5:1. `DesignSystemTests` enforces both.

The game has always used one fixed light palette. `DesignChrome.applyAppAppearance(to:)`
pins the window to light mode, so system controls and alerts match it in Dark Mode too.
The same call and the `AccentColor` asset tint system alerts.

## Type

`DesignTypography` builds SF Pro Rounded with `UIFontDescriptor.withDesign(.rounded)` and
scales it through `UIFontMetrics`. Use `rounded(_:weight:)` for a text style or
`scaled(size:weight:)` for a custom base size. The HUD, tabs, and buttons cap their growth
so they stay on screen. `roundedFixed` is reserved for rendered images, the navigation bar,
and segmented controls, which offer the Large Content Viewer.

## Shape, spacing, and motion

- Spacing: 4, 8, 12, 16, 24, 32.
- Radii: chip 10, pill 16, button 18, card 20, sheet 28, all with `.continuous` corners.
- Strokes: 1, 1.5 (default), 2.5.
- Shadows are tinted walnut and kept soft.
- Buttons shrink slightly when pressed. With Reduce Motion on, presses, panel entrances,
  and the Customize preview spin are skipped.

## Components

```swift
let button = DesignChrome.makeButton(.primary, title: "Back to the Board")
DesignChrome.styleCard(card, shadowed: true)
DesignChrome.addStitchBorder(to: card)
let icon = DesignArt.imageView(.lock)
let art = DesignArt.tile(.job(jobID: job.id))
```

| Style | Look | Use |
| --- | --- | --- |
| `.primary` | Orange, white text | The main action on a screen |
| `.secondary` | Honey, walnut text | Supporting actions |
| `.blueprint` | Blue, white text | Rare accents |
| `.quiet` | Cream with border | Cancel and utility actions |
| `.pill`, `.pillUnavailable`, `.pillSuccess` | Capsule | Cost and status pills |

Use `styleLegacyButton` only where code changes a button's fill in place.

HUD goal cues follow the same palette: honey wash for **Ready:**, sage wash
with a star for **New:** nudges (helpers, upgrades), and cream for progress.

## Nothing blocks a tap

Four rules, defined in `JobsiteLayout.swift`:

1. Every control has its own space. Two controls never overlap.
2. Every control is at least 44 points tall and wide.
3. Messages (toasts, job banners, the rush timer) never take touches and never sit on a control.
4. The Golden Nail only lands in the open play area, above everything else in it.

Two more follow from them. Only one message shows at a time, and it waits if another screen is open.
A Store row that has just moved ignores taps for a moment, so nobody buys the wrong thing.

`TapSafetyTests` builds every tab at four sizes, from a small iPhone to a 13-inch iPad, and fails if
a button is too small, overlapped, or covered. A new screen should be added to that test.

## Illustrations

Doodles are 48-point SVGs drawn like the banner art: a `#4A2C17` outline about 2.6 wide,
round caps and joins, and flat warm fills. To add one, add an imageset named
`doodle-<name>` and a matching `DesignDoodle` case. Locked items use the doodle padlock
and owned items use the doodle check. Keep stitched borders for one or two focal panels
per screen.

In the 3D scene, lighting is warmer and softer, the hammer and board have rounder edges,
and helper figures are rounded with small faces. Geometry counts stay low.

## Settings

`SettingsSectionID.displayOrder` sets the order of the grouped list:

1. Sound & Haptics
2. Hammer Side
3. Game Center
4. iCloud
5. Purchases, with Restore Purchases

About Hammer! is its own screen on the More tab: Privacy Policy, Support, Credits, and Version.

Support and Credits open in-app pages, so they work offline. Keep the Support answers in
`SettingsAboutCopy` consistent with `site/support.md`. The Supplies section of the Store repeats Restore
Purchases and Privacy Policy in a footer below its catalog.

## Screenshots

These predate the tabbed layout. Each shows an older look on the left and the design-system look on
the right, and they still describe the colours and shapes in use.

![HUD](screenshots/design-system/hud.png)
![Customize](screenshots/design-system/customize.png)
![Settings](screenshots/design-system/settings.png)
![Renovation](screenshots/design-system/renovation.png)
![Welcome Back](screenshots/design-system/welcome_back.png)

`ASCScreenshotUITests/testCaptureDesignSystemExtras` captures the tabs, the Houses screen,
Settings, and Welcome Back. `ci_scripts/capture_asc_screenshots.sh` captures the App Store set.
