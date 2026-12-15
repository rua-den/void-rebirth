# Solar Forge gauntlet V2 — owner-requested visual audition

Status: REVIEW / runtime NOT_RUN / owner approval PENDING.
Base: e44e8796862f0361ad63facf2490728d0fe8cf78, the independent V1 evidence commit on feature/weapon-silhouette-lab.
Character dependency: same V0.8 equipment rig as V1. Do not import the evolving V0.8.1 branch until separately reviewed.
Owner reference: hand-drawn Gauntlets/Bow/Scythe sheet shared in chat. Gold oversized fist casing, dark steel cuff with cyan stripe, orange faceted central crystal, pronounced individual knuckle tips, optional warm flames. The V2 design intentionally uses one shared mirrored hand asset rather than reproducing the asymmetric sizes of the drawing. Temporary name Solar Forge, not a class or item lock.

## Implementation

- New GauntletArt Node2D draws layered flat polygons and antialiased edges in Godot. One art CanvasItem per glove; static geometry, optional local flame shapes; no texture/shader/light/particle dependencies.
- Existing glove parent retains the real wrist origin and visibility controls. V2 inherits the existing rig and swaps only the two glove art children. V1, bow, scythe, character body, animations, project settings, hitboxes and gameplay remain unmodified.
- Dedicated comparison scene samples identical V1/V2 ready and punch poses at 1.35x and actual gameplay 0.32x. Detached art on the right compares cold and heated designs; D toggles a dark test backdrop (not an actual arena).
- Flame toggle is art only. No attack timing, stats, damage, projectile, camera shake, glow, or attack effect system. Do not infer target-device FPS without testing.

## Run and capture

Use the repo-pinned Godot, isolated checkout and user-data directory.
```sh
godot --headless --path . --editor --import --quit
godot --path . --resolution 1920x1080 res://game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2/gauntlet_lab.tscn
godot --path . --resolution 1920x1080 res://game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2/gauntlet_lab.tscn -- --capture
```
F6 scene; R ready; P punch; Space play/pause; H heat; M mirror; B body only; D backdrop; S actual PNG. Capture mode freezes six samples: cold ready, heated punch at 0.18 s, heated punch on dark backdrop, both facings. PNGs are saved to user:// and printed by absolute path. The original V1 comparison panel remains identical in pose. Detached art specimens remain visible in body-only mode by design.

## Milo independent verification

Read root AGENTS.md and docs/REVIEW_HANDOFF.md. Test exact candidate SHA; verify only new files under gauntlet_v2 differ from base. Run clean import, graphical capture, original equipment smoke and relevant baseline regressions. Report commands/exit codes. No change to implementation during independent review.
- Inspect all six actual PNGs: V2 reads as a fist at native scale, visible knuckle separation, cyan cuff, faceted orange core, gold plates, no panel clipping. Check contrasting backdrops; flag outline/contrast defects.
- Check both wrist origins remain unchanged, glove artwork rigidly follows hand orientation, mirrored art is correct, body-only hides gloves and heat, toggle restores them. Compare identical V1/V2 body poses.
- Sample ready and complete punch at 120 Hz in both facings. Flag unintended forearm/head/torso overlap, glove-to-glove overlap that obscures the pose, or floor clearance problems. Cuff intentionally covers wrist and part of forearm; flame is not a collision shape. Check heat on/off. Inspect whole action, not just the selected impact screenshot.
- Save original 1920x1080 framebuffer PNGs, optional complete real-time punch MP4, and report to docs/visual/reviews/gauntlet-v2/. Keep previous V1 review intact. No image-generation substitute. Record actual frame dimensions and hashes; explicitly mark skipped tests NOT_RUN. Windows/performance and visual owner approval are pending until evidence.
- If the art masks hands/arms or fails silhouette review, return the smallest changes to the developer. No merge and no character-lock change.

Developer static source implementation only: current environment has no Godot executable and cannot resolve GitHub from its shell. Runtime, rendered image, independent review and target device tests are NOT_RUN for V2. Prior V1 PASS does not transfer.
