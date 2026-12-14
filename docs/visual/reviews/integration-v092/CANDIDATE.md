# V0.9.2 — bounded live presentation polish

**REVIEW / Godot execution NOT_RUN by author.** Owner requested continuing Milo's V0.9.1 handoff before discussing a main merge. No new mechanics, asset redesign, reverse merge or V1.0 declaration.

Base: `8143b02642e9f8f2ba77e09d3d40ad8a50ea68e7` (Milo's evidence for V0.9.1 implementation `0ae4f393413dc452b25586441e0276be4af791e4`). [Independent review](../integration-v091/INDEPENDENT_REVIEW.md): 709/709 and eight exact matched traces, all previously reviewed visual findings passed on Linux; remaining P2 and P3 polish. That PASS is historical, not new-SHA evidence.

## Changes

- P2 readability: change only live rim tint from `#50495c` to `#6b6078`, a muted violet lift. The rim stays 3 logical px wider than the underlying capsules; no new draw calls, nodes, shaders, texture or lighting pass. Locked `#17171c` primary and `#29292f` far-limb fills, 15 bones, 17 mounts, rounded bare feet, body proportions, pose, weapon and gear geometry unchanged. The ideal solid-color sRGB contrast ratio against the primary fill rises from 2.08:1 to 3.04:1; this is a color calculation, not sampled in-game contrast or proof of readability. The Warden safe fit and all arena transforms remain unchanged.
- P3 HUD callbacks: keep the one-shot viewport and pre-mount paused rig. In ClassPreview._ready, after child tree entry, disable _process on the still rig and the still wrapper. Animated menu and arena rigs retain normal processing. No change to the neutral pose, fit, class prop, fallback art or image sizing.
- Strengthen existing V03/V07 checks: verify exact rim/width and existing body palette/geometry, active arena/menu rig processing, looping menu wrapper, and mounted still wrapper/rig both not processing. No additional test cases expected (709 if the canonical manifest remains unchanged).
- Only two production presentation files, two existing tests and this report. No domain/application/controller/content, authored motion/lock data or project configuration changes.

## Required independent review

1. Pinned clean import, full canonical 29-suite/77-script manifest, F00 negative controls, F14 normal launch, affected lab smokes. Run strengthened V03/V07 cases on the exact new implementation.
2. Compare before/after native frames from matched seed-1 Warrior and Mage, both facings at 1x and 4x, menu cards and smaller Warden fit. Use identical lighting/position/scale and real game nodes. Verify the rim is visibly helpful without a bright outline, sole stripe, body recolor or shape change; inspect both 1920x1080 and 1280x720, especially the dark tiles. If this is inadequate, report P2 as still open instead of changing the locked body.
3. Inspect real normal/defeated/retry HUD portraits for both classes: viewport renders once, neutral texture hash remains fixed within each class/state, no visual change after a test-only private-rig transform, correct sword/staff, both ClassPreview and mounted PlayerRig report is_processing() == false across subsequent frames. Verify live menu hover/loop and actual arena remain animated, headless fallback intact, rebuild frees nodes.
4. Preserve V0.9.1 results: rerun eight matching combat traces (six facade + two live ArenaView), resolved-cue direction/TTL/hurt/pause regression, Warden reveal/enrage and farm, save/gear/retry; compare against independently verified 0ae4f39. Record full wave-29-to-30 pre-reveal if feasible (prior evidence covered layout fixture and reveal, not the full earned transition). No tuning.
5. Capture native Godot video and before/after screenshots, exact-SHA logs and evidence hashes. Windows RTX A1000 4GB target FPS and audible playback remain NOT_RUN unless actually exercised. Owner acceptance and merge remain pending.

Author checked source substitutions, computed color contrast and reviewed changed-path scope. No Godot executable available in author environment; all new runtime, rendered results and benchmarks NOT_RUN.
