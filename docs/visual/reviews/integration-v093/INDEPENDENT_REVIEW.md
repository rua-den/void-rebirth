# VOID REBIRTH — V0.9.3 independent review

- Exact implementation: `1338f995ba1bb0751f6a5d2fd4ba3967908e6561`. Dispatch `0493b4a9c4aa9c0bb90e7fcc3629465934645844` changes two docs only.
- Runtime baseline: `2d22a5e9c36ee573e90f4d946866cae89c8c1a50` (V0.9.2). Main preserved at `029915647a2eb513ce675f76816e5087f088eeca`.
- Godot `4.7.2.stable.official.ed1daf0bf`, GUT 9.7.1 pinned, Linux X11, GL Compatibility / Mesa llvmpipe, Dummy audio. No implementation, fixtures, gameplay, assets or main changes by the reviewer.

## Verdict

**Technical PASS on Linux: 711/711 tests, 29 suites / 77 scripts.** Clean import, standalone F00 2/2, all six fail-closed controls, F14 normal launch, six lab smokes and two lab entries passed. The two added V05 cases made 311 and 7 assertions. The runner returned exit 0; the independent Windows/human acceptance gate remains blocked. No concurrent full baseline run; the V0.9.2 canonical pass was already recorded and runtime comparisons were repeated on its exact SHA.

| Gate | Independent judgment |
|---|---|
| P2: native silhouette readability | **PASS on the sampled Linux cases.** At normal and smaller Warden fit, the torso, grounded foot and trailing leg read much better without a new outline, recolor or sole stripe. During the Mage flash the flash can still cover the torso momentarily, but the lower body no longer disappears into the stone. Top-edge visual placement reads. |
| P2: environment look | **PARTIAL; not ready to lock.** The fade is soft; I did not see a hard rectangle at the perimeter. But 0.65 is too strong for the ordinary arena: much of the floor turns into a flat grey-lit patch, with the masonry and some ring contrast taking a visible hit. The recessed stone character is stronger in V0.9.2. This is a material tradeoff, not a rig bug. |
| Static scope / draw cost | **PASS.** Deterministic layout signatures, stone count, scene layers, glow count and existing process flags match full/low. Existing estimate reads 2148→2157 in full and 575→584 in low for the same fixture; no extra nodes or new per-frame callback. These are draw-command estimates, not FPS or driver measurements. |
| Combat and player presentation regressions | **PASS in tested scope.** All eight fresh paired traces match byte-for-byte, including six facade class/speed combinations and actual ArenaView nodes in the headless parity harness at 4× for both roles. Queue/facing retains action pose and grip through pause; P3 verified for normal, defeat and retry in both roles. No locked-color, mount, rig, pose, save, timing, hitbox or balance edits in candidate scope. |
| Menu isolation | **PASS for isolation.** Both selected/unselected card arrangements and hero action frames are pixel-identical at both resolutions. Unselected models are still dim. If needed, adjust only their backplate in a separate review. |
| Warden / Farm | **PASS in the sampled continuous earned Mage run.** Same seed-1 attempt; last wave-29 sample tick 51,920 (no boss, fit 1.0), reveal 51,926 (fit 0.737), enrage 52,377, boss defeated 52,902, Farm 53,082 (fit 1.0). A separate restored earned wave-30 profile also produced reveal/enrage/Farm. No distinct pre-reveal reservation frame observed in the six-tick interval. Earned proof uses accelerated stepping with sampled actual frames, not a timing/FPS recording. |
| Windows RTX A1000 4 GB target FPS and human audio | **NOT_RUN.** Dummy audio/llvmpipe results cannot establish these. |
| Owner art lock/release/main merge | **PENDING / NOT DONE.** |

### What changed visually

48 matched native frame pairs cover both resolutions, both classes and facings, 1×/4×, ordinary and Warden fit, selected/unselected menu cards and explicit upper-edge/body fixtures. The matched arena poses remove any already-queued automatic **visual** cue before the review cue; the underlying combat, equipment, camera, tick and actor position are the same on both builds. Edge rows deliberately move only the drawn rig to a fixed top-edge coordinate; they are not a movement route or hit test. The 11.2 s split-screen video separately shows moving Warrior in the ordinary arena and Mage at Warden fit, both 1× then 4×. Those segments render actual Godot frames from the same seed; the Mage video uses a wave-30 fixture. Matching speed-switch ticks are 608 for Warrior and 209 for Mage. The native capture environment is not a frame-rate benchmark.

A conservative silhouette mask compares the player frame with the corresponding reviewer-only frame with the node hidden. At native 720p and Warden fit, representative Mage dark-pixel floor-to-silhouette separation rose from about **20 to 55** in 8-bit luma units; diagnostic sample, not an accessibility threshold. The full-frame luma lift is not tiny: approximately 52% of ordinary arena pixels and 30% of Warden-fit pixels differ by more than five luma units in the fixed pose comparisons. In 24 of the 32 center-pose pairs no pixel outside the projected fade region differed by more than one luma unit. The first left-facing 1× render at each class/wave/resolution showed additional exterior pixel drift despite matching pose and tick; these eight pairs are not used to claim exterior pixel equivalence. No hard fade seam was visible. Layout and lens framing remained identical. Full-size images are included so the quieter texture and the lighter stage can be judged separately from magnified crops.

**Recommended smallest follow-up:** Keep the mechanism, rim, palette, body/feet and Warden camera. On this branch, A/B exactly one lower-strength setting (I would start at **0.45**, not tested here) against 0.65 at 720p Warden fit and ordinary arena. Accept it only if the far leg still reads during movement and the floor keeps more of V0.9.2's stone depth. Don't mix in the menu card change or move on to main before owner decision.

### Evidence

- [Synchronized actual Godot gameplay](evidence/VOID-V093-Godot-AB.mp4)
- [Full 720p comparison sheet](evidence/floor-full-ab-720.jpg) · [720p actual pixels and crops](evidence/floor-crops-720.png) · [1080p actual pixels and crops](evidence/floor-crops-1080.png)
- Full Warden 720p [baseline](evidence/warden-mage-720-v092.png) / [candidate](evidence/warden-mage-720-v093.png); 1080p [baseline](evidence/warden-mage-1080-v092.png) / [candidate](evidence/warden-mage-1080-v093.png)
- Full ordinary arena 720p [baseline](evidence/arena-warrior-720-v092.png) / [candidate](evidence/arena-warrior-720-v093.png); 1080p [baseline](evidence/arena-warrior-1080-v092.png) / [candidate](evidence/arena-warrior-1080-v093.png)
- [Menu 720p](evidence/menu-ab-720.jpg) · [Menu 1080p](evidence/menu-ab-1080.jpg) · [Earned Warden and Farm](evidence/earned-transition.jpg)
- [Pixel receipt](evidence/floor-pixels.json) · [Test logs, code, trace digests and runtime receipts](evidence/execution.zip) · [SHA-256](evidence/SHA256SUMS.txt)
