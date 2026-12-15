# V0.9.3 — local stone readability A/B candidate

**REVIEW / runtime NOT_RUN.** Follow the owner's instruction to continue Milo's handoff before considering a main merge. V0.9.2 P3 is closed; its P2 remains partial. No gameplay or character redesign.

Base: `59dbda581a7b2a3a2dc30699e953323dd0eab38e` (Milo's review of V0.9.2 implementation `2d22a5e9c36ee573e90f4d946866cae89c8c1a50`). See [independent review](../integration-v092/INDEPENDENT_REVIEW.md). Prior candidate passed 709/709 and eight byte-identical traces. Fresh V0.9.1 canonical rerun timed out under concurrent load after 419 passes; paired traces and rendered A/B were completed. Do not promote earlier PASS to this new SHA.

## Single visual hypothesis

Milo's proposed smallest useful iteration is quieter, slightly lighter stone beneath the playable foreground. Keep the V0.9.2 rim #6b6078 and 3 logical px width, character fills #17171c/#29292f, 15 bones / 17 mounts, feet, animation, props, Warden fit and all simulation rules unchanged.

- Add a fixed ground-only vertex-alpha wash before the existing ring/edge marks. It mixes the existing painted masonry (including mortar, bevels, cracks, stains, grit and chips) toward muted slate #5c5e6a at 0.65 strength in the core. Ideal sRGB channel interpolation examples: mortar #12161e -> #42454f, dark stone #1b212c -> #454954, light stone #262e3b -> #494d5a; channel differences in the treated region shrink by 65%. These are color calculations, not measured native frame pixels or proof of perceptual acceptance.
- Core is the playfield plus 32 side / 128 top / 24 bottom world px, with a 100 px soft perimeter clipped to ground. The top extension covers player silhouettes above their feet near the spawn edge. No actor-following light, screen tint, shader, texture, render target, extra node, physics or per-frame CPU work. Up to nine additional static polygons on an existing ground redraw; draw-op estimate accounts for them. Outside the fade, stone is unchanged. Ring, props, lanterns, crystal light, vignette, enrage FX and UI remain unchanged.
- This is an A/B candidate, not a new locked art palette. Keep menu unselected-card backplates unchanged for this isolated test. If still dim, review a separate card-only change; do not combine unverified treatments or make the character lighter.
- Two existing presentation files, one existing test script, and this report. Two new V05 cases, expected 711 total if prior manifest unchanged.

## Required review

1. Clean import and pinned canonical 29 suites/77 scripts, F00 controls, F14 normal launch, affected labs. Test bounded fade/core, deterministic unchanged layout, full/low, empty ground, contrast math and draw-op budget. Do not run baseline and candidate canonical suites concurrently if this risks another timeout.
2. Capture matched native A/B against independently verified V0.9.2 (same pose, facing, tick, position, gear, scale, FX and viewport), ordinary and Warden fit at 720p/1080p, Warrior/Mage both facings at 1x/4x, real speed gameplay. Include dark tiles, near-edge travel, Mage cast flash, boss/enrage, and continuous earned Farm; verify the avatar torso/far leg read at native size, stone seams recede, floor isn't washed out, rim/feet unchanged, no abrupt perimeter border, decorations/lighting outside the local area unaffected. Include before/after full frames and actual pixels; do not accept solely on a magnified crop or color math. Compare enemies and existing effect readability as well. Report P2 remaining if not visually sufficient.
3. Repeat all eight authoritative trace comparisons against 2d22a5e, queue/facing and HUD P3, Warden safe fit, gear/save/retry. Confirm no changes to simulation, source locks or item art. Record actual full earned transition if feasible. Use prior reviewed evidence only as historical comparison.
4. Return exact-SHA test counts, native footage, stills, trace/evidence hashes and independently observed verdict. Windows RTX A1000 4GB FPS and human audio remain NOT_RUN unless tested. Owner acceptance and main merge remain pending.

Author performed source-scope checks and ideal color mixing calculation. Godot runtime and native A/B were not executed here.
