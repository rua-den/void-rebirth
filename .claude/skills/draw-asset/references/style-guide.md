# VOID REBIRTH placeholder style guide v0

Status: **proposal** for the owner to approve or change. Applies to MVP placeholder art (GAME_DESIGN: placeholder art is acceptable). Nothing here is a balance or gameplay rule.

## Look

Dark fantasy, silhouette-first stickmen on a dark arena. Characters read by **shape and one accent color**, not by detail. High contrast against the default background `#090b11` (the bootstrap clear color). Effects are few and short.

## Palette

| Token | Hex | Use |
|---|---|---|
| `bg` | `#090b11` | Background (do not draw large areas in it) |
| `ground` | `#1d212b` | Floor tiles, arena base |
| `ground-edge` | `#2c3240` | Tile edges, props shading |
| `bone` | `#e8e4dc` | Player body lines (both classes) |
| `warrior` | `#d9a441` | Warrior accent: weapon, shoulder, telegraph |
| `mage` | `#5fa8ff` | Mage accent: staff orb, cast telegraph |
| `enemy` | `#b3413b` | Enemy body / eyes |
| `enemy-dark` | `#6e2622` | Enemy shading |
| `boss` | `#8a46c9` | Boss accent |
| `loot` | `#7bd389` | Loot / pickup |
| `ui-text` | `#f2efe8` | UI glyphs |
| `ui-panel` | `#141824` | UI panel fill |
| `danger` | `#ff5a4f` | Damage / danger telegraph |

Add a color only with owner approval; record it here.

## Sizes (logical pixels, at scale 1)

| Class | Canvas | Notes |
|---|---|---|
| Player character | 32 x 64 | Feet on the bottom edge, centered on x = 16; head ~12 px diameter |
| Normal enemy | 32 x 32 to 48 x 48 | Grounded on bottom edge |
| Boss | 96 x 96 to 128 x 128 | Must still read as a silhouette at 50% |
| Tile | 32 x 32 | Seamless on all edges |
| Prop | multiple of 16 | |
| UI icon | 24 x 24 | 2 px stroke, centered, 2 px padding |
| Loot icon | 16 x 16 | |

Stroke widths: body 3 px, details 2 px, never below 1.5 px at scale 1. Round caps and joins for characters.

## Classes and identity

- **Warrior**: melee, heavy. Wider stance, a sword or axe drawn in `warrior` on the leading side, a shoulder pad shape.
- **Mage**: ranged, light. Narrow stance, staff taller than the head with a `mage` orb, a hood triangle.
- Both use `bone` for the body so class identity is carried by silhouette + accent, which also works for color-blind players.
- Enemies use `enemy`/`enemy-dark`, never `bone`, so they never read as a player.

## States and frames (when asked)

`idle` (2 frames), `move` (4), `attack` (3: wind-up, hit, recover), `cast` (3), `hurt` (1), `death` (3). The wind-up / cast frame shows a clear telegraph in the accent or `danger` color.

## Acceptance checklist (self-check on the contact sheet)

1. SVG renders with exit 0; size equals the size class.
2. Silhouette alone (imagine it filled black) tells what it is and which class/team.
3. Readable on both the dark and the light tile; nothing important drawn in `bg`.
4. Only palette colors; stroke widths within the rules.
5. Frames of one state align (feet on the same baseline, same canvas).
6. Nothing resembles a specific existing game's character, logo or UI.
7. `ASSET.md` complete with provenance.
