# Run V0.4 — full-body sprite A/B experiment

Base: 46cebc6173c1a5fbb72bd436583904e5c40fb24d. Owner approved using the corrected 12-frame Run sheet and requested prominent foreground weapons in future. Scope: isolated new comparison lab, sprite renderer, art preparation and one foreground attachment demonstration. No existing scene, motion JSON, skeleton, concept, gameplay, project configuration, class or action clip changed.

## Executed author checks
- Exact owner source dimensions and RGBA verified; SHA-256 recorded in asset README.
- Twelve extracted 384×384 RGBA frames; every pixel matches the corresponding atlas region, no clipped silhouettes; all glove markers fall on nontransparent pixels (alpha 252–253). Clearance [0,0,0,0,50,7,0,0,2,1,50,1] logical pixels.
- Offline GIF and contact sheet generated at 60 ms/frame, preserving source order. Two halves have similar arm poses; source stride and airborne spacing may still need artist iteration. Marker accuracy and apparent hand grip require visual review, not just alpha checks.
- Godot not installed in author container. Runtime/import/smoke, visual comparison, regression and owner sign-off NOT_RUN. Binary PNG is supplied separately as an exact-hash ZIP because the GitHub connector cannot transfer it directly from the container. Missing or wrong atlas is explicitly reported in the lab.

## Local test
1. Extract the supplied owner asset ZIP into checkout root (see asset README).
2. Run pinned Godot import. Execute `godot --headless --path . -s res://game/presentation/characters/production_lab/sprite_run_smoke.gd`.
3. Open `game/presentation/characters/production_lab/run_sprite_lab.tscn` and F6. Both variants use shared time, static ground, 0.72 s period, 1.60x and 0.30x scales. Pause/scrub, step frames, mirror and select 0.25x/0.5x/1x/2x. Run at least ten uninterrupted loops per facing at normal speed. Capture A/B without weapon first, then enable foreground sword and inspect every frame.
4. Verify the original V0.3 lab and gameplay regressions unchanged. Assess image scale, uneven limb alternation, pivot drift, flight height, cadence, loop seam and action readability independently. This experiment does not establish production-quality motion or equipment reuse. No new states, no class expansion, no merge pending owner decision.
