# Main Stickman Character Lab

**Owner-requested isolated visual prototype. Not gameplay integration.**

Open `game/presentation/characters/production_lab/character_lab.tscn` in the repository's pinned Godot editor and press **F6** (Run Current Scene). F5 remains the normal game. The preview shows the same cutout rig at close-up and at ~98 px, not an image of a concept board. Use the six state buttons or keys 1–6, Space or Pause, Replay, Mirror, Show joints / slots, speed and close-up scale.

## What is real

14 separately textured sprites on a 15-bone Skeleton2D (pelvis plus parts), eight Marker2D anchors and six AnimationPlayer clips. The branch includes a compact alpha WebP of the segmented owner front-turnaround. To evaluate the cleaner full-resolution original-derived atlas, place the optional transparent `core_atlas.png` (256x340) in `assets/characters/production_core/` and allow Godot to import; the rig automatically chooses it. The prototype does not use procedural character-body drawing.

The rig is assembled on _ready() and the AnimationLibrary is built in code; inspect the Remote scene tree while running. This is an intentional experiment, not a frozen editor-authored production rig. Only front art exists; mirror is not a profile. Large joint bends may expose seams. The pose timings and in-place movement are illustrative; dash returns to origin for repeated preview, and death is one-shot. No actual damage, combat events, gameplay timing, hitbox, class progression or save changes. Do not integrate until the owner approves the actual visual and motion.

## Local verification (Windows PowerShell)

From repository root, set `$Godot` to the exact pinned executable used by this checkout.

```powershell
& $Godot --headless --path . --editor --import --quit
& $Godot --headless --path . -s res://game/presentation/characters/production_lab/smoke_test.gd
& $Godot --path . res://game/presentation/characters/production_lab/character_lab.tscn
```

Inspect stderr and exit codes; an engine error is not a pass even if the process exits 0. Capture idle, run, strike, dash, hit, death, mirror and joint-overlay screenshots plus continuous video. Compare close-up and game-scale with the original owner reference. Record seams, pose readability, any feet floating, and parse/import/render errors. Run existing gameplay regressions separately before any eventual integration. No normal-launch changes in this branch.

## Author evidence and open gates

- Source SHA and asset provenance: [ASSET.md](../../../../assets/characters/production_core/ASSET.md).
- Structural check: 14 part rectangles/pivots/alpha PASS for full-resolution RGBA and compact WebP, using Pillow; neutral assembled PNG visually inspected outside engine.
- Godot import, smoke, rendered Windows preview, animation quality, regression: **NOT_RUN**; author container has no Godot executable. No performance or visual approval claimed.
- Owner visual sign-off, full-res redraw, final rig contract, additional facing views, class/evolution assets and gameplay integration: pending.

## Concept V1 alignment

The imported art-branch specification proposes 90–105 px neutral height at 1920×1080. The small preview uses approximately 98 px. See `docs/visual/concept-v1/README.md`. Its eleven original PNG imports remain pending; the owner-chat cutout used here is a separate source until exact hashes are reconciled. No class/evolution approval is implied.
