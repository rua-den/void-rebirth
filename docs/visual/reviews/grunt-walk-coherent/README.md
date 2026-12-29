# Grunt R01 · Eight-key WALK review

**Visual HOLD — no expansion.** A is the eight-key interleaved pilot at 7ec21660. B is a full replacement cycle in this fixture only. The original pilot mixes leg identities around CD → D and DA → A. B keeps the bright leg in front of the dark leg through both transfers. At 1× the stride reads short and the upper body is rigid. At 0.25× the swinging boot becomes difficult to separate at keys 2 and 6. The fixed key holds still allow visible foot slip. Independent visual acceptance is pending.

| Native A/B | Right | Left |
|---|---|---|
| 1× | [60 frames](evidence/real-right.mp4) | [60 frames](evidence/real-left.mp4) |
| 0.25× | [240 frames](evidence/quarter-right.mp4) | [240 frames](evidence/quarter-left.mp4) |

Each pair below shows A then B. Top two rows face right, bottom two face left. Each direction runs 0–3 then 4–7. Crops come from quarter-speed framebuffer samples 5 + 15k, without resizing.

![Godot pairs](evidence/pairs.png)

## Pose brief and measurements

N is the camera-side leg with light tan wraps and a brown boot. F is the shadow-side leg with plum wraps and a dark boot. N occludes F during passing. Mirroring keeps the anatomy and shading attached. The support heel receives weight, the sole settles, then the opposite knee passes and rises. The rear leg lifts into its swing. The rightmost glove in the source holds a separate cleaver.

Each image is RGBA 256×256. Feet origin (128,202), last opaque row 201 in all eight. The sole marker is the opaque pixel under the stance ankle on row 201. World y is 699 with floor at 700. Grip is the measured glove center relative to the feet, before mirroring. World x is sampled at exact key entries in the first 0.25× cycle after warmup using the actual Godot sprite transform.

| Key | Phase | Support | Swing | Local grip | Sole x right | Sole x left |
|---|---|---|---|---|---:|---:|
|0|Contact|N|F toe off|(25,−32)|1479|1401|
|1|Down|N|F folds back|(25,−30)|1478.75|1401.25|
|2|Passing|N|F behind N|(25,−32)|1478.5|1401.5|
|3|Up|N|F advances|(25,−34)|1479.25|1400.75|
|4|Contact|F|N toe off|(25,−32)|1494|1386|
|5|Down|F|N folds back|(25,−30)|1493.75|1386.25|
|6|Passing|F|N crosses in front|(25,−32)|1493.5|1386.5|
|7|Up|F|N advances|(25,−34)|1494.25|1385.75|
|0 next|Contact|N|F toe off|(25,−32)|1509|1371|

[World trace](evidence/world.csv) includes the warmup endpoint for each case. Near/far are registered ankle pivots and grip is the live attachment pivot. At 7 → 0 rightward, F goes from (1494.25,692) to (1494,690), N from (1503.25,686) to (1509,692). Leftward F goes from (1385.75,692) to (1386,690), N from (1376.75,686) to (1371,692). The 15-unit step between successive support sites belongs to different feet. Same-foot key-entry spread is 0.75 units. Within a held key, the actor moves up to 3.5 units at quarter speed before the next drawing resets the foot. Across the full stance the sampled range is 4.25 units. The largest swing advance between key entries is 12.75 units (2 → 3 and 6 → 7). Review these transitions before accepting continuity.

## Source and reproducibility

[Generated sheet](inputs/raw.png) from ImageGen editing the four original atlas WALK references. The raw stride overshoots the 30-unit cycle. [Packing script](pack.gd) uses rigid cutouts from generated down poses 1 and 5, a shared torso, bandaged leg segments and separate boots, with eight hand-registered joint poses. The final [cells](inputs/) are assembled from those generated parts, not eight untouched crops. No cleaver pixels, recoloring or frame blending. [Enlarged keys](evidence/keys.png).

Godot 4.8 stable 6b1d9928d on Windows RTX A1000 Laptop GPU. Projected EnemyViews at gameplay scale, 60 units/s, 30 units/cycle. [Headless](evidence/newtest.log) and [native](evidence/newrender.log) checks cover registration and clocks. The direct atlas read warns about exported builds. Captures use 1920×1080 at 60 fps through quality-100 MJPEG to H.264. This is an isolated animation test.

Run from repo root with isolated user data. Set VOID_FIXTURE_DIR to an existing empty absolute folder only for capture.

```sh
godot --headless --editor --import --path .
godot --headless --path . -s docs/visual/reviews/grunt-walk-coherent/pack.gd
godot --headless --path . -s tools/visual/r01_review/grunt_walk_coherent.gd -- --require-candidate
godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 1920x1080 --path . -s tools/visual/r01_review/grunt_walk_coherent.gd -- --require-candidate
```

## ImageGen brief

Edit reference into EXACTLY EIGHT full-body right-facing walk animation sprites, 4 equal columns x 2 rows, wide 2:1 transparent pixel art sheet. Preserve same squat Grunt purple hood two magenta eyes bone pauldron ragged short cloak belt gloves. All 8 use IDENTICAL head torso armor and closed fists. No weapon. Short careful steps! Boots never more than one boot length apart horizontally. Camera-side leg N always has a lighter tan bandaged shin and brown boot. Background leg F always dark plum wraps and shadow boot. N passes IN FRONT OF F. BOTH toes always point right. Entire upper body remains identical except tiny bob. 
TOP ROW N supporting:
1 contact: light boot ahead right, dark toe behind.
2 down: light boot planted just ahead center, dark heel curling up behind left.
3 passing: light boot planted under hip, dark boot lifted close behind it, legs overlap.
4 up: light boot planted slightly left, dark knee swings forward with dark foot raised to right.
BOTTOM ROW F supporting, REVERSE the legs, same right-facing head:
5 contact: DARK boot ahead right, light toe behind left.
6 down: DARK boot planted just ahead center, light heel curling up behind left.
7 passing: DARK boot planted under hip, light knee bent in front, light boot raised near ankle.
8 up: DARK boot planted slightly left, light knee lifted forward and light boot raised right.
No labels, dividers, ground, shadows, glows, effects, or extra elements. Pixel-perfect 16-bit sprites. Eight complete isolated silhouettes.
