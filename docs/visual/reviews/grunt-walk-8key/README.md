# Grunt R01 WALK: interleaved 8-key review pilot

**Status: HOLD — 4 real middle poses unavailable.** ImageGen returned 429 at the art lane's attempt, and no synthetic interpolation or generated substitute was accepted.

This branch is an isolated presentation comparison, not a runtime feature. Source: main 4ab8151f8c028584d2d5cf1e9251b20ab04fa4f1, approved Grunt R01 atlas and gear. The fixture creates real EnemyLayer/EnemyView instances with projected snapshots, not a live player encounter. Both use the original feet pivot (-128,-202), 30 world-unit cycle and a controlled horizontal speed of 60 world units/s. This yields two cycles per second in the fixture. Natural battle's directional and speed variation is deliberately removed; no claim about game-world combat timing. A is the actual production four-key R01 renderer. B's lab-only sprite is mounted with the same source scene and attachments, retains the four original textures and grip transforms at even indices, and inserts new keys only in the intervening phases. Default actors and all runtime game files remain untouched.
 
## Real input contract

Art lane deposits files in this directory's `inputs/`:
- `walk_ab.png`, `walk_bc.png`, `walk_cd.png`, `walk_da.png`: distinct 256 × 256 transparent body-only frames, registered to feet (128,202). Ground foot y201 +/-2 with alpha >=0.5. Keep original silhouette/material/light and no baked cleaver.
- `grips.json`: an object keyed by those four names, each with `position` (2 actual measured feet-local pixel coordinates, NOT atlas coordinates) and `angle_deg` (approved visual angle of the existing prop). The lab validates shape, distinct RGBA pixel hashes, transparency border, ground registration, and grip coverage. These automatic checks do not certify visual quality.

There is no placeholder file or interpolated art fallback. A failed gate shows baseline control A/B with **HOLD**; `--require-candidate` returns status 3 rather than pretending real B exists. No code or art is approved for integration from this pilot alone.

## Test and capture

Use the repository-pinned Godot 4.8; with an isolated user directory import and run:
```sh
godot --headless --editor --import --path .
godot --headless --path . -s tools/visual/r01_review/grunt_walk_8key.gd
godot --headless --path . -s tools/visual/r01_review/grunt_walk_8key.gd -- --require-candidate
```

The dedicated GitHub Actions workflow runs only on this branch's relevant pushes. It attempts the actual 1920x1080 native framebuffer capture with software X11/GL after validated real inputs exist. Native scale is 1×, two full cycles, right and left, recorded at 60fps; 1× playback lasts 1s and 0.25× lasts 4s, not a time-compressed simulation. The sequence has 60/240 frames per direction. End-to-end human visual judgment must review contact, silhouette, heel/toe motion, cleaver consistency and perceived smoothness. Local X11 socket was unavailable; no fake screenshots or MP4. OS/hardware playtests and candidate visual judgment remain NOT_RUN.

Local Godot 4.8.0 (6b1d9928d): headless baseline gate passed 5,124 checks across 4 cases, 600 post-warmup samples; original keys 0–3 observed in every direction/rate. Missing inputs rejected with exit 3. Actual candidate/visual capture: BLOCKED, not run.
