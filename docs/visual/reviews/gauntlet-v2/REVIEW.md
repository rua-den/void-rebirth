# Solar Forge Gauntlet V2 — independent QA and art review

**Candidate:** 9bcee9e4d24a0512b8b9651ba34c8c9984f7d539  
**Base:** e44e8796862f0361ad63facf2490728d0fe8cf78 (approved comparison source, not a V2 approval)  
**Branch:** feature/weapon-silhouette-lab  
**Role:** independent Godot technical art, art direction and QA.  
**Status:** REVIEW; **technical PASS** for exercised lab and baseline checks; **visual HOLD** for hard-art separation; **performance NOT_RUN**. Owner sign-off is pending. Keep V2's direction; do not lock this mesh-free design as-is.

## Art direction: keep the cold design and fix the guard first

V2 is an upgrade with **heat OFF**. The blue steel cuff, cyan stripe, raised orange core and stepped gold knuckles read as separate materials rather than a single icon. The owner direction of keeping the character simple and putting the detail budget in the weapon is sound. The problem is where the mass sits: the rear gold shoulder/cuff and the near/far gloves compete with one another and with the face. At about 0.058 s of wind-up they collapse into a single shape; at 0.32× this looks like a single gold badge that subsequently shoots outward. Some overlap is inherited from the underlying pose, but V2 makes it more persistent and larger. Static fire makes the shape noisier and can cover the connecting arm; hiding fire does not fix the core issue.

| Criterion | V1 /10 | V2 /10 | Reason |
|---|---:|---:|---|
| Weapon silhouette | 6 | 7 | V2 tip reads more as a fist. In guard, two gauntlets read as one large shape. |
| Premium visual quality | 5 | 8 | Even cold, V2's bevels, cuff and inset core have a clear material hierarchy. |
| Color harmony | 6 | 8 | Restrained cyan offsets warm gold; hot orange competes with the central core. |
| Armor layering | 5 | 8 | Clear cuff, support shell, plates and hinge up close; nearby layers flatten in the guard. |
| Crystal and energy details | 4 | 8 | Orange facets are convincing against the dark socket; at 0.32× they read mainly as one orange accent. |
| Punch impact | 6 | 6 | The extended fist reads larger, but the wind-up loses the second hand. The pose/timing are identical; there is no target contact or hit feedback in this lab. |
| Gameplay-scale readability | 6 | 6 | Gold and cyan improve weapon recognition on both test grounds, not the ability to track two hands. Dark ground also reduces contrast for the original black body in both versions. |
| Consistency with the stickman | 8 | 6 | Keeping the body unchanged works in principle, but the oversized near glove eats the cheek silhouette and the other elbow. |

**Smallest useful fixes, without changing the skeleton or animation:** keep the forward knuckle mass; pull the high inner shoulder plate and rear cuff toward the wrist by a small amount to open a visible gap to cheek/other glove. Separate the far-hand layer/value at the guard without changing its grip point. At 0.32× prioritize one chunky highlight and one dark knuckle notch over thin accent lines. Keep heat OFF as the design-lock check; if retained, shorten the backward tongues so the wrist/forearm connection remains legible. Re-render the cold ready, ~0.058 s wind-up and ~0.18 s extension on both backgrounds and facings before owner approval.

## Technical verification

The diff from base to candidate is **five additions exclusively under** game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2/. V1, V0.8 rig and authored animation, character body, project settings, combat/hitboxes and earlier evidence are unchanged. No implementation change was made for this review. GUT and render runs used separate read-only-source worktrees, disposable editor caches and isolated user data. The review drivers lived outside the game implementation.

| Check | Outcome |
|---|---|
| Godot version, clean headless import, graphical candidate launch | **PASS.** 4.7.2.stable.official.ed1daf0bf; candidate import and scripted capture both exited 0. Linux Xorg, Compatibility OpenGL 4.5 / Mesa 25.0.7 llvmpipe. Software VSync warning only during rendered capture. |
| Wrist attachment, hand orientation and untouched poses | **PASS.** 356 pose/facing samples across complete 1.0 s ready and 0.46 s punch at 120 Hz plus endpoints, compared with V1 at 1.35× and 0.32×. Pose dictionaries are exactly equal; 1,424 paired mount checks. Maximum art-to-marker and hand-axis errors were zero in the probe. Bone center and mirror differences are below 0.002 rig-local px. |
| Heat, mirror, floor, body-only | **PASS.** Mirror and authored art were aligned; visible fill stayed above the floor in cold/hot samples. In body-only mode both equipped gloves and flames hide; detached art cards intentionally stay visible. Restoring re-exposes the same props; heat holds its selected state. |
| Hard-art overlap | **VISUAL HOLD.** V1/V2 glove-to-glove overlap is **0/242 vs 242/242** ready and **32/114 vs 74/114** punch samples. Maximum V2 pairwise solid-fill intersection in punch is ~2,581 rig px² at 0.0583 s. This is a pair of polygons, not union area or a hitbox test. V2 hard-art/head overlap was near-continuous; flame geometry is analyzed separately. The intended same-arm cuff overlap was not the defect under review. |
| Panel coverage | **PASS for the six canonical poses.** All rows visible at 1.35× and native 0.32×. No viewport cropping. Neutral light/dark lab cards are contrast checks, not arena proof. |
| Baseline V0.8 and motion checks | **PASS.** V0.8 equipment: 202 cases / 19,988 samples; procedural motion and rig checks: zero failures. Bootstrap automation: exit 0, 430/430 tests and all six expected negative controls. The bootstrap retains its own feature BLOCKED verdict because target Windows visual acceptance is NOT_RUN. The optional nonprocedural sprite-run smoke is **BLOCKED** on the missing owner-only atlas on both base and candidate; it is not a V2 regression. |
| Windows, target GPU, resource budget and FPS | **NOT_RUN.** Source has one art CanvasItem per glove, procedural geometry and no texture, shader, light or particle dependency. That is an implementation observation, not a frame-time, batching or memory measurement. |
| Arena contact, damage and game feel | **NOT_RUN.** This presentation-only scene has no opponent, combat state or hit timing. The 0.180 s frame is the selected extension/impact pose, not gameplay hit confirmation. |

## Capture provenance and reproducibility

- **12 stills:** six original branch capture PNGs, four extra matched heat-OFF frames, one body-only frame and one cold wind-up frame at 7/120 s. The four supplemental heat-ON captures matched the canonical heat-ON images byte for byte and are not stored twice. Close-ups are the lab's native specimen panels, not crops or redraws. All originals are 1920×1080, checked for PNG integrity.
- **Two MP4s:** both encode the same 354 real 1920×1080 Godot viewport frames (120 pose samples per source second, plus terminal punch poses). Right-facing cold/light ready cycle and complete punch, then left-facing hot/dark ready cycle and complete punch. At 1×: 177 H.264 frames, 60 fps playback, 2.95 s. At 0.25×: 354 frames, 30 fps playback, 11.80 s. Both fully decoded with FFmpeg, silent. These are deterministic playback speeds, **not measured runtime FPS**.
- The six canonical screenshots use the exact order and flags in MILO_HANDOFF.md with a real display. The external review driver freezes only the unmodified lab's sample controls, waits for Godot's frame_post_draw, then saves the real viewport. See [capture driver](evidence/capture_driver.gd.txt), [test evidence](test-evidence.txt) and [SHA-256 manifest](SHA256SUMS.txt).
- Open [index.html](index.html) locally after checkout for the gallery, or open the media directly in this folder. [Cold ready](gauntlet_v2_ready_right.png) · [Wind-up repro](occlusion_peak_right.png) · [1×](gauntlet_v2_1x.mp4) · [0.25×](gauntlet_v2_025x.mp4).

**Decision:** A clear direction improvement over V1; not approved for design lock. Preserve major art forms and fix silhouette separation before retesting. Main is not merged.
