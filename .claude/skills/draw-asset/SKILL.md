---
name: draw-asset
description: Draw original 2D placeholder/production assets for VOID REBIRTH as hand-authored SVG (dark-fantasy stickman silhouettes, enemies, props, UI icons), render PNG previews with the pinned Godot, self-check them, and record provenance. Used by the artist subagent or directly when the owner asks for an asset. Requires owner-approved asset scope.
argument-hint: "<asset list or task id>  e.g. 'warrior idle, slime enemy, arena floor tile'"
---

# Draw asset

Art direction comes from `docs/GAME_DESIGN.md` (silhouette-first 2D, clear telegraphs, limited effects, high contrast, readable HUD) and `references/style-guide.md`. Read both before drawing.

## Gate

Assets are new scope (F00 excluded any asset pipeline). Draw only when the owner has approved the asset scope for the current phase or explicitly asked for this asset. Otherwise stop and report `blocked: asset scope not approved`.

## Originality (hard rule)

Draw from the style guide and the game's own design only. Never trace, recreate or imitate a recognizable character, logo, UI or sprite from another game - explicitly not MU Online, Smith Legend or any other title named as inspiration. No copied paths, no fonts or images pulled from the web, no third-party asset packs. Generic shapes (a sword, a slime blob, a stickman) drawn from scratch are fine.

## Format

- Hand-written **SVG 1.1**, one asset per file, `viewBox` origin `0 0`, explicit `width`/`height` equal to the logical size in the style guide. Only basic elements (`path`, `rect`, `circle`, `ellipse`, `polygon`, `polyline`, `line`, `g`) with `fill`/`stroke` attributes. No `<text>`, `<image>`, filters, masks, CSS, scripts or external references (Godot's ThorVG importer and reproducibility).
- Colors only from the style-guide palette.
- Animation frames are separate files: `<asset>_<state>_<nn>.svg` (`warrior_idle_00.svg`, `warrior_attack_02.svg`).
- Location: `assets/<category>/<asset>/` (`characters`, `enemies`, `props`, `tiles`, `ui`, `fx`), or the paths owned in the assignment.

## Procedure

1. List the assets and states to draw, with their size class from the style guide.
2. Write each SVG. Keep the silhouette readable first: draw the outline shape, check it, then add at most 2-3 interior details.
3. Render previews (pinned engine, no window):

```bash
"<engine>" --headless --path . -s "<abs>/.claude/skills/draw-asset/scripts/render_preview.gd" -- \
    artifacts/assets/<task>/preview 2 assets/<category>/<asset>/*.svg
```

   The script writes `<name>@2x.png` per file and `contact_sheet.png` on a dark and a light background. A non-zero exit or "invalid SVG" is a failure.
4. Open `contact_sheet.png` (Read the image) and self-check against `references/style-guide.md` -> "Acceptance checklist". Fix and re-render until it passes. Also check at scale 1 for the in-game size.
5. Write `assets/<category>/<asset>/ASSET.md`: purpose, files, size, palette colors used, states/frames, "Original work drawn for VOID REBIRTH by <agent role>, <date>; no external sources", and how it was previewed.
6. Commit SVG + ASSET.md only (previews stay in git-ignored `artifacts/`). Godot generates `.import` files on import; commit them only if the assignment says so.
7. Return the result contract with the preview paths so the Reviewer and the owner can look at them. The owner's visual approval is required before an asset is marked done.
