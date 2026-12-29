# Grunt R01 WALK: interleaved 8-key review pilot

**REVIEW ONLY · Visual HOLD** — Four actual ImageGen in-betweens are present. Registration and native capture passed. Near/far boot contrast alternates, but the light trailing boot at CD changes abruptly into D's original support pose. The new wraps and hood highlights also differ slightly. No claim of exact visual identity or smoother motion. Do not promote.

| Actual Godot A/B | Right | Left |
|---|---|---|
| 1× · 60 frames | [MP4](evidence/real-right.mp4) | [MP4](evidence/real-left.mp4) |
| 0.25× · 240 frames | [MP4](evidence/quarter-right.mp4) | [MP4](evidence/quarter-left.mp4) |

Windows · Godot 4.8 stable 6b1d9928d · RTX A1000 Laptop GPU · GL Compatibility. Source checkout 8405f0f441b849d8ae0fa1a9782bd9a0966ed3b1. Required candidate passed 6,944 headless checks and 8,144 with framebuffer capture. All 600 native PNGs encoded in order at 60 fps through quality-100 MJPEG to H.264. No retiming or frame interpolation. The fixture warns that direct atlas PNG loading is source-only.

[Raw RGBA sheet](inputs/raw.png) from the second ImageGen edit of the four original WALK cells. Row-major AB, BC, CD, DA. Uniform nearest-neighbor scales 0.206, 0.202, 0.203, 0.204. All four lowest opaque rows are 201 at alpha ≥ 0.5. Measured forward glove centers in 256 px cells are (157,171), (160,165), (159,169), (154,171). [Grips](inputs/grips.json) subtract (128,202) and use the halfway angle between adjacent original cleaver rotations.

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

The dedicated GitHub Actions workflow runs only on this branch's relevant pushes. It attempts the actual 1920x1080 native framebuffer capture with software X11/GL after validated real inputs exist. Native scale is 1×, two full cycles, right and left, recorded at 60fps; 1× playback lasts 1s and 0.25× lasts 4s, not a time-compressed simulation. The sequence has 60/240 frames per direction. End-to-end human visual judgment must review contact, silhouette, heel/toe motion, cleaver consistency and perceived smoothness. During the initial baseline run the local X11 socket was unavailable; no fake screenshots or MP4. OS/hardware playtests and candidate visual judgment were NOT_RUN in that baseline.

Historical baseline before these inputs, Godot 4.8.0 (6b1d9928d): headless baseline gate passed 5,124 checks across 4 cases, 600 post-warmup samples; original keys 0–3 observed in every direction/rate. Missing inputs rejected with exit 3. Actual candidate/visual capture: BLOCKED, not run.
