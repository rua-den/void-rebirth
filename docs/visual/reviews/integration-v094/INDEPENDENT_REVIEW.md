# V0.9.4 independent review and V1 readiness

| Identity | Exact value |
| --- | --- |
| Candidate executed | `3a832b04fbfc8bb05b2431bf439cbbe8cc467413` |
| Dispatch (documentation only) | `d19dce03d87cd9bac078cf5022fa7db7c04659ab` |
| Original-floor A/B control | `2d22a5e9c36ee573e90f4d946866cae89c8c1a50` (V0.9.2) |
| Main and merge base | `029915647a2eb513ce675f76816e5087f088eeca` |
| Test environment | Linux x86-64, Godot `4.7.2.stable.official.ed1daf0bf`, GUT `9.7.1`; Godot Compatibility renderer, Mesa llvmpipe on X11 for framebuffer evidence, Dummy audio |

## Verdicts

- **Technical PASS on Linux: 709/709, 29 suites and 77 scripts, full clean import and normal F14 entry.** Six fail-closed controls and all six lab smokes passed. The automation exited 0; its separate target-device feature gate remains BLOCKED. See the exact-SHA command logs in [execution.zip](evidence/execution.zip).
- **Visual result:** PASS for the bounded, lean character revision in the rendered samples. P2 dark-on-dark leg separation remains **PARTIAL** at 720p Warden fit; unselected cards remain dim. Neither is a newly observed functional regression. Owner art acceptance is **PENDING**.
- **Release recommendation:** freeze V1 art rather than adding another body/floor pass. Ready for owner review as a source release candidate, not a signed-off Windows release. If V1 is a distributable, build a reproducible Windows package, launch that exact artifact on the owner laptop outside the source checkout, and perform the checklist below before tagging/shipping. Do not infer a Windows PASS from a Linux data-pack test. No branch merge or tag performed.

## What changed and what did not

V0.9.2 comparison yields five changed game/test/asset paths: one shared renderer, its live rim subclass, its lock manifest, and two tightened tests. The V0.9.3 nine-polygon floor wash and its two tests were removed together; the environment painter/layout and V05 tests match V0.9.2 blobs. Main is an ancestor of the candidate (verified after completing the shallow history); no unintegrated main delta was inferred from the initial shallow checkout.

The body change multiplies six capsule diameters by 1.075. The live extra rim diameter is 3.0 → 3.3, not a 10% increase to total character width. Head/hand fills, palette, motion keys, solved joints, 15 bones, 17 mounts, item geometry, camera/fit, world positioning, hitboxes, save code and simulation are unchanged relative to V0.9.2. The 16→17.2 shin diameter is offset by moving only the visible endcap up 0.6 logical pixels. The fill bottom is mathematically unchanged; the live rim extends 0.15 logical px farther radially, not a new floor/contact pose. No extra draw commands, floor layers, animations, assets, callbacks or shader. No proof of hardware frame rate from draw-call counts.

## Criterion results

| Criterion | Result and evidence |
| --- | --- |
| Original floor, simulation, content | **PASS.** Exact original environment blobs. Eight byte-identical trace pairs: Warrior/Mage each 1×, 2×, 4× through the application facade, plus both classes at 4× through the instantiated ArenaView. See run archive for digests. |
| Soles, motion and mount math | **PASS.** Existing smoke cadence on 41 clips/drills each facing: 18,744 base-lock samples at 240 Hz and 19,988 equipment samples across 202 gear cases. Min revised weapon/head clearance 2.558 logical px. Independent driving stance diagnostic matches at 18 cycles/direction: median X-span 1.205, maximum 1.214 world px. Not a measured Windows input/animation latency or exhaustive pixel scan. |
| Actual silhouettes, original floor | **PASS for bounded change / PARTIAL for P2.** 24 matched samples each at 720p and 1080p across class, facing, normal/Warden fit, 1×/4×, menu and upper edge. Shared method from V0.9.3 but uses V0.9.2 as control; original gameplay stone is visible in both. [Native 720p crops](evidence/ab-crops-720.png), [1080p crops](evidence/ab-crops-1080.png), [frame pixel stats](evidence/visual-pixels.json). Controlled diagnostic poses use test-only cue/rig placement; the Warden stills select wave 30 as a fixture, not proof of progression. |
| Portraits, gear, hero and labs | **PASS in samples.** Both menu cards/large hero preview captured without visible cropping; unselected card remains low contrast. 6 HUD lifecycle samples (both classes × running/defeat/retry); wrapper and rig processing false, texture stable after private test offset. Both classes render bare, tiers 1/2/3, hurt/death in live arena; the gear tier items are fixture-admitted and equipped through the actual application facade. Native current labs sampled both facings, armor, sword/staff, bow, gauntlet, shield and scythe. Shield samples are in the execution archive. No new visibly detached limb or persistent clipping in captured poses. [Fit stills](evidence/live-fit-crops.png), [lab comparison](evidence/lab-ab.jpg), [menu comparison](evidence/menu-ab.jpg). |
| Queue, facing, pause, TTL, save lifecycle | **PASS under covered cases.** 20 directed native frames for queued opposite cue, pause, accepted replacement and grip; TTL/save/reload/character switch are also in the exact-SHA regressions. Pose fixtures are not authoritative combat timing. |
| Windows package and hardware | **NOT_RUN.** Only Linux connected. A scratch Windows Desktop resource ZIP exported with Godot 4.7.2 from the exact source retains both live-motion JSON files even without an explicit include filter in the tested preset. Both export variants are byte-identical. Linux booted the pack outside the checkout and rendered both live rigs: Warrior Slash I, Mage Cast, three armor tiers, hurt and death. This is package-content proof, not a Win64 executable. No tracked export preset exists at the candidate. Human audible playback and RTX A1000 4 GB frame-time target remain untested. |
| Earned Warden and Farm | **PASS.** Fresh seed-1 Mage run, same attempt with earned drops only. Wave-29 sample 51,920 fit 1.0, Warden reveal 51,926 fit 0.737, enrage 52,377, post-boss 52,902, Farm 53,082 fit 1.0. [Godot progression stills](evidence/earned-transition.jpg). The reviewer batch-stepped part of the run; no native pacing benchmark or distinct wave-30 pre-reveal reserve frame claimed. |

## What the pixels show

[Godot movie A/B](evidence/VOID-V094-Godot-AB.mp4), 11.2 s at 30 fps, V0.9.2 left and V0.9.4 right. Warrior receives real autonomous combat from tick 400 (1×), changes to 4× at tick 608, and ends at tick 1376. Separate Mage wave-30 fixture: ticks 65/209/721. Start, speed and terminal ticks match the control. See the 1:1 stills for readability; the side-by-side downsizes the original frames.

**Ordinary arena:** the shoulder-to-torso line and legs have more continuous mass, easiest to see against a bright stone or at the close lab scale. Head and hands do not read as larger; the grip line is stable. The overall outline is still lean. No reason to increase thickness again simply to improve a distant frame.

**Warden / 720p:** the eye catches the sword/staff and hit/cast effect first; the far shin can still disappear momentarily against a dark seam or during the lightning beat. The body change is deliberately small, and it cannot replace the contrast gain from V0.9.3's floor experiment. The original floor keeps its texture, depth, and ring readability. Keep the readability defect for V2 environment work; do not reinstate the V0.9.3 wash or brighten the whole arena for V1.

**Menu:** selected outline and class name are distinct. The unselected card remains low-contrast mainly at effective gameplay thumbnail size; its identity is legible through the class label and weapon. Defer a card-only backplate if it becomes a V2 priority. No need to widen the character again.

**Diagnostic shutdown:** Movie Maker and forced `--quit-after` emitted ObjectDB shutdown warnings. Equivalent warnings were observed in the baseline Movie Maker run; normal menu Quit and Quit after a real run both exited without those warnings in candidate and baseline. Do not treat the forced-exit warning as a demonstrated normal-quit regression.

## V1 gate for a distributable

1. On the exact release SHA, commit a reproducible Win64 export workflow/preset with the final allowlist. Keep review media and QA/test artifacts out of the distributable. The source branch includes ~116 MiB of review evidence before this report; that is not the runtime size.
2. Launch the packaged executable outside the repo using fresh and copied V1 saves. Open Warrior and Mage, play Slash and Cast, equip/unequip, save, relaunch and switch class. Confirm correct motion and no missing resource/parse errors. Capture the executable SHA-256.
3. On the RTX A1000 4 GB laptop, check 720p/1080p ordinary play and Warden at 1× and 4×. Record frame times, plus focus loss/minimize/restore/manual pause, and confirm audio via human listening. Do not use the software-GPU video speed as a hardware benchmark.
4. Owner confirms the lean silhouette and explicitly approves the integration/tag. Preserve the original V0.9.3 study for V2.

Scope: review artifacts only. No implementation modification, no release build/preset committed, no main merge, and no owner approval claimed.
