# Tokens (source: `src/client/BaseUI.luau`, `BaseUI.Colors`)

> Outdated for looks since 2026-12-27: see `docs/STYLE_GUIDE.md`. Kept for technical hints only.

Use the NAME, never the RGB. Names keep their ROLE even when a restyle changes the tone
(PARCH is "window background" even though it is night blue now).

## Colors by role

| Role | Token | Now (RGB) |
| --- | --- | --- |
| Window background | `C.PARCH` | 11, 26, 46 (night blue) |
| Card on a window | `C.PARCH_LIGHT` | 16, 42, 71 (auto-skinned by `BaseUI.new`) |
| Bar rails, hollows | `C.PARCH_DARK` | 6, 15, 28 |
| Window title band | `C.HEADER` | 16, 42, 71 |
| Outline of EVERYTHING | `C.OUTLINE` | 5, 16, 28 |
| Backdrop behind windows | `C.BACKDROP` | 2, 8, 16 |
| Main text on night | `C.TEXT` | 243, 234, 214 (cream) |
| Secondary text on night | `C.INK_SOFT` | 184, 200, 222 |
| Captions, labels | `C.SEPIA` | 214, 176, 108 |
| Text ON gold / turquoise fills | `C.INK` | 5, 16, 28 |
| Gold: rules, fills, primary button | `C.BRASS` / `C.BRASS_LIGHT` / `C.BRASS_DARK` | 217,162,74 / 246,207,124 / 168,119,20 |
| Positive action (buy, confirm, play) | `C.FOREST` | 31, 160, 144 (turquoise) |
| Strong accent, VIP | `C.BORDEAUX` | 192, 64, 42 (carnelian) |
| Alert, close | `C.BORDEAUX_LIGHT` | 226, 80, 60 |
| Alerts (soft) | `C.VELVET` | 128, 38, 52 |
| Disabled | `C.DISABLED` | 78, 98, 124 |
| Navigation | `C.BLUE` | 70, 140, 220 |
| Premium / limited | `C.PURPLE` | 110, 92, 200 |
| Section titles | `C.ORANGE` | 240, 134, 56 |

Semantic rule from the guide: green/turquoise = buy/confirm, red = close/cancel, blue =
navigation, orange-yellow = titles, violet = premium. A button's color tells its job.

Rarity colors are NOT tokens: `RelicInfo.getRarity(id).color`.

Theme names for `BaseUI.skinButton(button, kind)`: `laiton`/`bronze`/`bordeaux` → yellow stud,
`vert` → green, `velours` → red, `bleu`, `violet`, `orange`, `creme` → blue, `bois` → gray.

## Fonts (KNOWN GAP, waiting for the owner's style choice)

The guide says FredokaOne (body) / LuckiestGuy (titles). The code today uses GothamBold (108x),
GothamBlack (38x), Montserrat Heavy (stud buttons), FredokaOne once (TombUI). Until the owner
decides: new screens use what their neighbours use (GothamBlack for big labels, GothamBold for
body) so the HUD stays coherent; do not introduce a 4th font.

## Sizes

- Corner radius: 12 px banners and cards, 14 px buttons, 8 px pills.
- Stroke: 3 px outline (Border), 2 px text stroke.
- HUD text max size 22-24; window titles 36-40; body 18-20.
- Banner heights: 34 small chip, 56-60 big banner. Side buttons 48 high, 140-170 wide.
- Scale factor for phone: `math.clamp(gui.AbsoluteSize.X / 1100, 0.62, 1)`.

## Future: engine stylesheets

Roblox UI styling (`StyleSheet`, `StyleRule`, `StyleDerive`, `StyleLink`, tokens as attributes,
themes, queries for screen size and input) can apply these tokens to every ScreenGui at engine
level (docs: https://create.roblox.com/docs/ui/styling.md, updated 2026-12-18). Moving BaseUI to
it is a structural change: `/conseil` first.
