# Menu clarity research — Hammer!

Research notes that guided the menu wording and layout pass. Currency is always **Builder Bucks**. Brand is **Hammer!**.

**Primary visual guide:** [Egg, Inc.](https://egg-inc.fandom.com/wiki/Research) — used as a **guide, not a template**. Patterns that fit Hammer! were adapted into the warm woodshop theme (no asset copying). Patterns that fight our mechanics, phone layouts, or existing systems were skipped or reshaped; see [Deviations from Egg, Inc.](#deviations-from-egg-inc).

## Egg, Inc. patterns we adopted (and where)

| Egg, Inc. pattern | Source | Where in Hammer! |
| --- | --- | --- |
| Clean card rows: icon + title + one-line effect + cost button | Research / Habs / Vehicles lists | Contractor Yard `YardItemCell` — SF Symbol icon, title, bold effect line, short blurb, Buy/Hire/Draft/Renovate pill |
| Big readable effect numbers before flavor text | Research rows (“+10% laying rate”) | Handles (`N nails per hit`, `from → to`); Helpers (`+/s each · total`); Jobs (`progress/required · Pays N Builder Bucks`); Perks (next-rank effect); Renovation gain headline |
| Current → next values on upgrades | Research levels / Epic Research ranks | Handle upgrades `2 → 4 nails per hit`; Blueprint Perks “Next: …”; Renovation `A% → B% production` |
| Progress bars toward goals | Prestige bar toward next Soul Egg; hab fill | Job progress, helper milestone progress, perk rank fill, Workshop achievement bars |
| Tabs / segments to group upgrade goals | Common Research vs Epic Research tabs | Yard: Handles / Helpers / Perks / Jobs (Perks ≈ durable “Epic” spend; Handles/Helpers ≈ run spend) |
| Prestige explains gain vs what resets vs what keeps | [Prestige / Soul Eggs](https://egg-inc.fandom.com/wiki/Prestige) | Blueprint Renovation: **YOU GAIN** / **RESETS** / **KEEPS** (incl. purchased unspent Builder Bucks) |
| Friendly short effect copy | “Increase egg laying rate by 10%” | Yard section subtitles; Shop section subtitles; cosmetic “Tap to equip”; Settings restore note |
| Affordability without color alone | Research cost buttons | `Need N more` shortfall on Yard buy pills + VoiceOver “Can't afford… Builder Bucks” |
| Welcome-back / offline as a moment | Genre offline summaries (Egg Inc farm-away feel) | “While You Were Away” + Foreman’s Shift Report tiles |

Sources:

- [Egg Inc Wiki — Research](https://egg-inc.fandom.com/wiki/Research)
- [Egg Inc Wiki — Prestige](https://egg-inc.fandom.com/wiki/Prestige)
- [Egg Inc Wiki — Habitats](https://egg-inc.fandom.com/wiki/Habitats)
- [Egg Inc Wiki — Vehicles](https://egg-inc.fandom.com/wiki/Vehicles)
- [r/EggsInc — Soul Egg / Prestige UI FAQ](https://www.reddit.com/r/EggsInc/comments/8noh7i/guidefaq_to_the_egg_of_prophecy_prophecy_eggspe/)

## Deviations from Egg, Inc. (guide, not template)

These Egg, Inc. habits were **intentionally not** mirrored 1:1 — and why.

| Egg, Inc. pattern skipped / reshaped | Why it’s wrong for Hammer! | What we do instead |
| --- | --- | --- |
| Full-bleed farm chrome, egg icons, purple Epic Research skin | Clashes with the warm woodshop / maple / brass theme and earlier contrast fixes | Woodshop cards, sawdust backgrounds, brass Blueprint chrome only on Perks / Renovation |
| Separate Hab + Vehicle screens with MAX buy | Hammer! has no hab/vehicle loop — progression is Handles, Helpers, Jobs, Perks | Keep one Contractor Yard with goal tabs; Helpers keep ×1 / ×10 / Max quantity (already clearer than a second screen) |
| Common Research tiers gated by “buy N upgrades to unlock tier” | Yard already uses sequential handles + job chapters; adding Egg-style research tiers would invent a system and confuse Builder Bucks spend | Keep existing unlock ladders; Locked rows name the prior grip / earlier jobs / Mountain Cabin |
| Prestige as a dedicated full-screen Soul Egg dashboard | Renovation is one Yard action after Cabin, not a constant mystical-egg economy | Keep Renovation on the Jobs tab with Egg-like Gain/Reset/Keep copy + confirm alert — no second currency UI |
| Golden Eggs vs Bocks dual currency on every research row | Single spend currency is **Builder Bucks**; Blueprints are prestige-only | Show Builder Bucks on Hire/Buy; Blueprints only on Perks (`Draft · N BP` with spoken “Blueprints”) |
| Dense multi-column research grids | iPhone SE + Dynamic Type — Egg’s dense farm HUD truncates badly | Vertical inset-grouped lists, wrapping titles, effect line above blurb |
| Long perk names on one line with fat cost pills | Blueprint perk titles + rank + Draft pill overflow on narrow phones | Keep long titles wrapping; put cost only on the button; effect line is “Next: …” only (no duplicated shortfall prose) |
| Contract cards as the primary mid-game loop | Hammer! mid-game is Work Orders + Trophy Shelf + cosmetics, not timed contracts | Workshop Trophy Shelf + job board clarity; no faux contract carousel |
| Silhouette “???” locked buildings | Workshop trophies already use blueprint outlines; Yard locked items need readable unlock text | Locked + requirement in words (and VoiceOver), not mystery silhouettes on spend screens |
| Egg Inc–style piggy / IAP framing | Shop already uses exact crate grants + Pro numbers; StoreKit product IDs must not change | Stronger section subtitles + color-pack “what you unlock”; Restore messaging aligned — no Piggy Bank UI |

## Other idle / incremental references

### Glanceable upgrade rows (Cookie Clicker)

Fixed ladder, price near the action, locked / affordable / unaffordable states that are not color-only; bulk totals must be honest.

Sources: [Game Design Lab — Cookie Clicker store](https://teemo.dev/game-design/cookie-clicker/systems/the-big-cookie-and-store-ui/) · [14 Idle Game UI Examples](https://incrementalgames.org/guides/idle-game-ui-examples)

### Prestige documentation (Idle Miner Tycoon)

Cost up front, confirmation, explicit reset vs keep lists. Color-only affordability caused real player anger when buttons stayed green while unaffordable.

Sources: [IMT Prestige wiki](https://idleminertycoon.fandom.com/wiki/Prestige) · [r/IdleMinerTycoon green-button bug](https://www.reddit.com/r/IdleMinerTycoon/comments/1fujgwn/upgrade_button_always_green_bug_this_and_new_ui/)

### Owned / locked / preview (Melvor Idle)

Explicit lock copy and irreversible-action previews with exact costs.

Sources: [Melvor Bank](https://wiki.melvoridle.com/w/Bank) · [Melvor equipment systems](https://teemo.dev/game-design/melvor-idle/systems/items-and-equipment-system/)

## Apple Human Interface Guidelines

- **Buttons:** Verb labels; one or two prominent actions; ≥44×44 pt; press states. [HIG — Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)
- **Labels:** Hierarchy via primary/secondary colors; Dynamic Type. [HIG — Labels](https://developer.apple.com/design/human-interface-guidelines/labels)
- **Lists:** Succinct text; grouped headers/footers; avoid truncation traps. [HIG — Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)
- **Writing / onboarding:** Consistent verbs; contextual tips over long tours. [HIG — Writing](https://developer.apple.com/design/human-interface-guidelines/writing) · [HIG — Onboarding](https://developer.apple.com/design/human-interface-guidelines/onboarding)

## Concrete patterns applied in Hammer!

| Pattern | How we apply it |
| --- | --- |
| Section headers + one-line “what this does” | Shop / Yard / Settings / Workshop / Customize |
| Exact numbers | Shop crates exact; Yard shortfalls show how much more; jobs show exact rewards |
| Current → next | Handles, Perks, Renovation production % |
| Owned / Equipped / Locked / Can’t afford | Text on every spend/cosmetic/trophy control |
| Cost next to action | Buy · / Hire · / Draft · / Need N more |
| Progress toward unlocks | Jobs, milestones, perk ranks, achievements |
| Menu ↔ screen name match | Jobsite Shop, Jobsite Settings, Workshop Trophy Shelf, Share Build Card |
| Prestige clarity | YOU GAIN / RESETS / KEEPS including purchased Builder Bucks, finishes, trophies |

## Audit summary (problems found)

Highest severity before this pass: Renovation was one dense paragraph that under-listed Keeps; Yard pills used `BB`/`BP`; menu labels didn’t match screen titles; Welcome Back didn’t say “while you were away”; Locked states lacked unlock requirements; VoiceOver often omitted Owned/Equipped/Locked.
