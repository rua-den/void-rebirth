# VOID REBIRTH — V0.9.2 independent review

- Candidate: `2d22a5e9c36ee573e90f4d946866cae89c8c1a50`; dispatch `ea9c75a50558f8309b1d2947ca4182da4f4289b8` differs only in two handoff docs.
- Runtime baseline: V0.9.1 `0ae4f393413dc452b25586441e0276be4af791e4`. `main` stayed `029915647a2eb513ce675f76816e5087f088eeca`.
- Godot `4.7.2.stable.official.ed1daf0bf`, GUT 9.7.1 (259 installed files verified against the pinned archive). Linux X11, GL Compatibility, Mesa llvmpipe, Dummy audio. Two clean, isolated worktrees and separate test profiles. No source, test expectation, setting, asset, balance, save schema or main-branch edits by the reviewer.

## Verdict

**Technical PASS on Linux:** clean import, 709/709 tests (29 suites, 77 scripts), standalone F00 2/2, six negative controls rejected the intended fault, F14 normal-launch marker, six motion/equipment smokes and two lab launches. The runner returned exit 0; its separate Windows/human feature gate remains blocked. The fresh V0.9.1 canonical rerun produced 419 passes before its F07_CANONICAL deadline expired under concurrent load; the earlier published 709/709 baseline is historical. The eight parity pairs and rendered A/B above were freshly rerun on the exact baseline.

| Criterion | Verdict | Evidence |
|---|---|---|
| Scope and unchanged authoritative gameplay | **PASS** | Two presentation files, assertion-only changes in two existing tests and candidate documentation. Eight byte-identical trace pairs against V0.9.1 (Warrior/Mage at 1×, 2× and 4× via the facade, both classes at 4× through ArenaView). Ordered snapshots and events include combat, pause/hitch, loot, inventory/equip, checkpoint/reload, retry and class switching. Not a new balance study. |
| P3 — mounted HUD callbacks | **PASS** | Both the ClassPreview and its private rig report `is_processing() == false` in all six rendered class × state cases; V0.9.1 was true/true in all six. Menus still process and animate. Neutral sword/staff portraits are correct and frozen within each class across normal, defeat and retry. Test-only rig translation across two later rendered frames does not change the texture. Initial render remains available using the one-shot viewport. |
| Queue, facing, TTL, hurt, pause and grip | **PASS** | Exact V03 regression and 20 native controlled queue frames: four class/facing combinations, cue/pause does not change pose or direction, replacement action takes the new direction when it starts. Maximum grip error in the controlled frames was 0.000271 logical px. Controlled cues do not stand in for damage or a real combat hit. |
| P2 — darker tiles and Warden fit | **PARTIAL; keep open** | Same-frame capture shows a real, subtle arm/leg edge lift at ordinary scale and no luminous new contour or sole stripe. At 720p boss fit the bright prop leads the eye but the dark torso and far leg still merge into masonry, especially through Mage's cast flash. Unselected menu cards are still dim; selected stage and prop are clearer. No body, sole, pose, rig or boss-fit changes required. |
| Warden / earned progression | **PASS for the observed continuous seed-1 attempt.** Mage reached wave 29 at tick 48,799, the last sampled wave-29 state was tick 51,920 (fit 1.0, boss absent), reveal at 51,926 (fit 0.737), enrage at 52,377, boss cleared at 52,902 and Farm at 53,082 (fit 1.0, boss absent). Actual game and earned equipment, no restart between these phases. A separate resumed wave-30 save also rendered reveal, enrage and Farm. A boss-absent frame labeled `pre-reveal` by the reviewer harness at 52,902 is **post-boss**, not proof of a separate pre-reveal reserve frame; excluded from visual evidence. Native 720p samples, not a claim of every transition frame. |
| Windows RTX A1000 4 GB FPS and audible output | **NOT_RUN** | Dummy audio and software renderer are correctness/appearance coverage only, not performance or sound evidence. |
| Owner art acceptance, merge or release | **PENDING / NOT DONE** | Do not read this independently verified technical result as visual signoff or permission to merge. |

## What the A/B shows

The 40 native A/B frames cover two resolutions, both roles, both directions and 1×/4× arena clocks, plus both menu selections/hero actions. Each arena comparison matches tick, position, facing, pose/time and view scale (1.0 or 0.7371). On the actual MVP scene, the reviewer cleared any automatic *presentation* cue before setting a controlled comparison pose; there was no custom camera and no gameplay, source or hit injection. Wave 30 A/B is a fixture; the earned samples are separate. The menu composites are scaled to fit the sheet; arena crops include original pixels and labeled 2× crops. Full-size 720p Warden frames are included.

Across the eight 720p boss-fit crop pairs, 105–135 pixels per pose brightened (median changed-pixel luma lift about 11.6–14.6 on an 8-bit scale). Same-size ordinary 720p crops changed 212–265 pixels. The rim remains approximately 0.29 px of projected added radial width at 720p boss fit before AA. That is a geometry estimate, not a measured outline thickness; pixel counts are from the captured crop, not proof of perceptual acceptance. The noticeable improvement under zoom is not enough to call the hardest in-game case fixed.

**Smallest useful next iteration:** A/B the existing look against a slightly lighter, quieter local stone treatment beneath the playable foreground at 720p Warden fit and in normal arena, at real playback speed. Lower local seam/detail contrast before trying a thicker edge. Only if the unselected cards still read poorly, adjust their backplate separately. Keep body fills, rounded bare feet, pose, timings, world lighting outside the local area and Warden fit locked.

### Evidence

- [Actual Godot video: Warrior and Mage, normal entry and gameplay](evidence/VOID-V092-Native-Godot.mp4)
- [Arena 720p A/B](evidence/arena-ab-720.png) · [Arena 1080p A/B](evidence/arena-ab-1080.png) · [Full 720p Warden baseline](evidence/warden-fit-baseline-720.png) / [candidate](evidence/warden-fit-candidate-720.png)
- [Menu 720p](evidence/menu-ab-720.jpg) · [Menu 1080p](evidence/menu-ab-1080.jpg) · [HUD lifecycle](evidence/hud-ab.jpg)
- [Earned continuous wave 29, Warden reveal/enrage and Farm](evidence/earned-transition.jpg)
- [Pixel receipt](evidence/rim-pixels.json) · [Execution receipts, exact harnesses, JUnit, logs and traces](evidence/execution.zip) · [SHA-256](evidence/SHA256SUMS.txt)

Commands are archived with the receipts: `bash run-suites.sh cand`, `bash run-parity.sh parity 1 2 4`, `bash run-parity.sh presentation_parity 4`, `bash labs.sh`, and `render-v092.sh` for native comparison and HUD/queue probes. Rerun from the pinned worktree with Godot and the original GUT archive; the Xvfb harness requires a clean display and temporary test profile. Native video is a short edited comparison of two genuine X11 gameplay captures, not a frame-time measurement.
