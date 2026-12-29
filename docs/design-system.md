# Hammer! design system

Soft, whimsical woodshop chrome that matches the illustrated celebration banners
(`docs/screenshots/banners/`). Currency is always **Builder Bucks**. Brand is **Hammer!**.

## Goals

- One cohesive look: cream parchment, soft walnut ink, honey secondary, warm orange primary, soft blueprint blue, sage owned.
- Rounded, friendly type (SF Pro Rounded via `UIFontDescriptor.SystemDesign.rounded`) with Dynamic Type.
- Continuous corner curves, soft shadows, consistent stroke widths and spacing.
- Illustrated touches (soft padlock, stitch borders, twinkles) without clutter.
- Accessibility: WCAG AA text contrast, VoiceOver labels, Reduce Motion press/celebration paths, soft dark-mode palette variants.

## Source of truth

| Piece | File |
| --- | --- |
| Palette, type, spacing, radii, shadows, chrome helpers, doodle art | `Hammer + Nail/DesignSystem.swift` |
| Legacy bridge (Yard / Shop / format helpers still call these) | `Hammer + Nail/ConstructionTheme.swift` |
| Celebration ribbon / kraft / brass themes | `CelebrationStyle.swift`, `CelebrationBannerView.swift` |
| Blueprint / brass Phase 3 chrome | `Phase3Chrome.swift` |

`ConstructionTheme` fonts and nav-bar helpers now forward to `DesignTypography` / `DesignChrome` so existing call sites pick up rounded type automatically.

## Tokens

### Palette (`DesignPalette` / `ConstructionTheme`)

| Token | Role |
| --- | --- |
| Cream / parchment / sawdust | Screen backgrounds |
| Walnut / ink | Primary text |
| Walnut soft / inkSecondary | Secondary text |
| Honey / hardHat | Secondary buttons (Contractor Yard) |
| Warm orange / safetyOrange / shopBuyFill | Primary CTAs |
| Soft blueprint | Links, job accents, About actions |
| Sage / ownedBadgeFill | Owned / success |
| Mist / steel | Borders only (never sole affordability cue) |

Dark Mode uses softer cream-on-walnut surfaces via dynamic `DesignPalette` colors; opaque light cards remain the default modal fill for contrast.

### Typography (`DesignTypography`)

All UI fonts prefer **SF Pro Rounded** + Dynamic Type:

- HUD: `hudStat`, `hudSecondary`, `hudMeta`
- Lists: `headline`, `subheadline`, `footnote`
- Buttons: `buttonPrimary`, `buttonSecondary`, `buttonPill`
- Fixed Core Graphics (Build Card): `roundedFixed(size:weight:)`

### Shape & motion

- Radii: chip 8 · pill 14 · card 16 · sheet 20 · button 14 (`DesignRadius`)
- `cornerCurve = .continuous` via `DesignChrome.applyContinuousCorners`
- Soft card / button / pill shadows (`DesignShadow`)
- Gentle press scale (skipped when Reduce Motion is on)

### Buttons

| Style | Helper | Look |
| --- | --- | --- |
| Primary | `DesignChrome.stylePrimaryButton` | Warm orange, white label |
| Secondary | `DesignChrome.styleSecondaryButton` | Honey, walnut label |
| Pill | `DesignChrome.stylePillButton` | Compact cost / Ready cues |

## Settings layout (HIG)

Canonical order in `SettingsSectionID.displayOrder`:

1. Sound & Haptics  
2. Hammer Side  
3. **Game Center**  
4. iCloud  
5. **Purchases** — Restore Purchases (+ short note)  
6. **About** — Privacy Policy, Support, version/build, credits  

Game Center stays above Purchases. Privacy Policy and Restore Purchases are no longer free-floating at the bottom without section context. Shop may still offer Restore for the IAP flow.

## Where it applies

HUD stats, Ready pill, HAMMER / CONTRACTOR YARD, Jobsite menu, Contractor Yard rows (incl. soft padlock locked state), Customize, Blueprint Renovation, Welcome Back, Trophy Shelf, Build Card, Shop, Settings, alerts, empty states. SceneKit key/fill lighting and helper materials are warmed slightly to match parchment without changing gameplay.

## Screenshots

Committed samples: `docs/screenshots/design-system/`.  
Banner reference: `docs/screenshots/banners/`.

## Tests

`Hammer + NailTests/DesignSystemTests.swift` — section order, contrast, rounded design, tokens, soft padlock.

## Out of scope

No changes to Builder Bucks economy formulas, prices, IAP IDs, Game Center IDs, bundle ID, or save keys (parallel balance pass owns those).
