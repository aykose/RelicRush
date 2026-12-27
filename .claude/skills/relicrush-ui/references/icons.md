# Icons

> Outdated for looks since 2026-12-27: see `docs/STYLE_GUIDE.md`. Kept for technical hints only.

Every icon goes through `src/shared/Config/Icons.luau` (`Icons.get(name)`). A screen never holds
an asset id. One icon family on screen at a time: the cartoon "1st Outline" look (full color,
thick dark outline). No thin line icons, no emoji, no mixed flat/3D on the same bar.

## Order of sources (try 1, then 2, then 3)

1. **Stud-UI / Check-UI library, already in the repo** (1022 icons, MIT, hosted on Roblox, no
   upload needed). Catalog: `.claude/skills/stud-ui-clean-roblox/references/icon-catalog.md`.
   Always take the `… 1st Outline` variant. Copy the id into `Icons.Ids` with a comment
   `-- Stud-UI « <exact name> »`.
2. **Our own icons** (`tools/icons/make_icons.py`, PNGs in `assets/ui/icons/`) for what Stud-UI
   lacks (amphora, net, white arrow today). Same look: thick outline in `C.OUTLINE` tone,
   2-3 flat colors + one highlight, 256 x 256 transparent PNG, centered with 8 % margin.
   Upload with the Studio MCP `upload_image`, then put the id in `Icons.Ids`.
3. **Outside packs, only with a license that allows commercial Roblox use, after the owner says
   yes**:
   - Kenney (kenney.nl): CC0, no credit needed. Good for generic UI symbols.
   - game-icons.net: CC BY 3.0, 4000+ silhouettes (pickaxe, tomb, brush...). Needs credit in the
     game description; they are 1-color silhouettes, so recolor them and add the outline to match.
   - itch.io packs (K7_42 "Cartoon UI Icon Pack", DeveloperPlaceBruno "Cartoon UI Pack",
     kedrem "Simulator Icon Pack", Gummy Icons): read the LICENSE file in the download each time;
     some forbid use in paid items (MozertGFX) or resale.
   Note the source and license next to the id in `Icons.luau`.

Never: Flaticon/Icons8 free tiers (attribution rules and resale limits), icons ripped from other
Roblox games, AI-generated look-alikes of another game's icons.

## Wanted for the overhaul (Pit, Workshop, Tomb, Market) - proposed mapping

| Need | Proposal | Source |
| --- | --- | --- |
| Pickaxe (Pit, tool upgrade) | own icon (Stud-UI has Axe, Shovel, Hammer but no pickaxe) | 2 |
| Bag / backpack | `Item/Backpack/... 1st Outline` (today `bag` is used) | 1 |
| Gangue (rock to restore) | own icon: grey rock with a gold crack | 2 |
| Restore / Workshop | `Item/Hammer/... 1st Outline` or own brush icon | 1 / 2 |
| Timer (restore, Tomb) | `Item/Clock/... 1st Outline` | 1 |
| Dynamite block | `Item/Bomb/... 1st Outline` | 1 |
| Tomb | own icon: stone door with gold glyph (Egypt look exists in `eg_*`) | 2 |
| Trade | `Main/Trade/... 1st Outline` | 1 |
| Market / Bazaar | `Main/Shopping Cart/... 1st Outline` | 1 |
| Search (catalogue) | `Main/Magnifying Glass/... 1st Outline` | 1 |
| Clubs | `Player/4 Players/... 1st Outline` | 1 |

Check `icon-catalog.md` for the exact variant names before wiring them.

## Size and placement

- On a button: `BaseUI.buttonIcon(button, name, size)` (it centres on the face above the bevel);
  then `BaseUI.insetText(button, left)` for the text.
- Size = 70-80 % of the button height. Round side buttons: icon 60 % of the disc.
- Alone: `BaseUI.icon(parent, name, props)` with a `UIAspectRatioConstraint` 1:1.
- After wiring, verify the ids load (no grey square) in Play; `stud-ui-clean-roblox/src/CheckUIIcons.luau`
  has the full list if a name is unsure.
