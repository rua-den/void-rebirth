# Independent VOID REBIRTH Character Lab review

**Verdict: FAIL for visual production readiness. PASS for isolated prototype execution. No visual approval or merge.**

| Field | Value |
|---|---|
| Role | Independent reviewer and tester; separate static cross-check |
| Scope | V01/V03 production-character-lab experiment only |
| Branch / tested head | `feature/production-character-lab` / `4433509412117cde281d877178bc3fbd55d486c8` |
| Control base | `b6f416f5e9aa31d82505ac6656f99f7299fb5b84` |
| Target engine | Godot `4.7.2.stable.official.ed1daf0bf` |
| Environment | Linux x86-64, Godot Compatibility/OpenGL 4.5, Mesa llvmpipe on a virtual display; isolated test data; no player save loaded |
| Reference | Private original owner turnaround, 1536×1152, decoded WebP despite PNG label in repo; SHA-256 `a899e47cd81782c655abf6c58db7f643e107af7c635931bcdddab9c104cb1b43` exactly matches ASSET.md. Not redistributed. |
| Texture under test | Committed `core_atlas.webp`, 192×255, SHA-256 `c8bfc70c3df427abad7184d8cbefee45cb57f38101f2a1a893df25c3340e8bf5`; 256×340 logical atlas. No optional PNG loaded. |
| Publication scope | This review and evidence only. Prepared on top of descendant `2db226c3c691a87941640bc2cf004efd17b3907d`, which changes the compact preview from ~141 px to ~98 px and updates documentation. Findings are tied to **4433509**, not a retest or approval of the branch tip. |

## Acceptance results

| # | Criterion | Result | Evidence / observation |
|---|---|---|---|
| 1a | Review skill, rig, atlas and layout | PASS | Read Claude canonical skill and Codex shim, acceptance checklist, atlas provenance, layout, Godot scenes, rig and test. Pillow validator passed 14 regions; checked-in WebP hash matched. Runtime independently confirmed all 14 Sprite2D regions, pivot offsets and parent-relative joints. |
| 1b | Production asset contract and validation | FAIL | The layout lacks parent, draw layer, named slots and neutral-reference data required by skill step 4; these are in script. Compact atlas has hard alpha and visible cut lines. Existing validator is a structural gate, not padding/overlap/production approval. |
| 2 | Clean import, parse and exercised runtime | PASS | Fresh detached worktree and user folders: editor import, smoke and normal entry exited 0; no parse errors or `ERROR:` strings. Graphical lab ran and recorded with no runtime error; only software-driver V-Sync warning. |
| 3 | Provided smoke test | PASS | 15 bones, 8 markers, six clips, 16 tracks per clip. Smoke checks structure and track target nodes, not visual quality. |
| 4 | Open actual Character Lab scene | PASS | Instantiated the checked-in packed scene in a live graphical Godot viewport; original lab UI, close-up and compact render visible. No replacement scene, generated concept or post-drawn rig. |
| 5a | Play Idle, Run, Attack, Dash, Hit Reaction and Death | PASS | All six played on both rigs using existing button callbacks. Run selected through injected numeric key input as well. Death stopped and held its terminal pose, and Replay restarted it. |
| 5b | Directional read, pose quality and fluidity | FAIL | Idle clear. Run crosses the legs into a narrow silhouette and shows off-floor frames. Attack opens both arms at impact. Dash is the most readable silhouette; its return is an intentional preview loop, not a combat regression. Hit recoils and recovers; sampled pose is mild at compact scale. Death visibly crosses the floor and overlays UI. See findings. |
| 6a | Skeleton hierarchy, pivots, markers and mirror | PASS | Pelvis root, 14 parent/joint/pivot/region tuples, eight named Marker2D parents. A hand marker reflected across rig X while Y stayed fixed; compact rig mirrored too. Mirror is not a new facing drawing. |
| 6b | Grounded feet FX anchor | FAIL | `vfx_feet` is parented to the animated pelvis. At Death 0.82 s, it was (+97, −31) in rig coordinates, not a stable floor marker. Its ground-origin use is unsafe before integration. |
| 6c | Pause, replay, speed and zoom controls | PASS | Buttons/sliders exercised through the connected Godot signals; pause held playback, resume advanced it, replay reset Death, both rigs followed speed. Five fixed frames advanced 0.0417 s at 0.25× and 0.3333 s at 2×. Close-up scaled from 0.6× to 2.1× while compact stayed at 0.43×. |
| 6d | Documented Space shortcut with focused controls | FAIL | Focused Run consumes Space as activation (press/release switched to Run and kept playback on); with focus cleared, Space paused. |
| 7a | Compare against original owner concept | PASS | Exact-source comparison performed. The neutral render preserves round head, glowing eyes/chest mark, oversized gauntlets/boots and front-turnaround proportions (~2.9 head-heights), not the sheet's conflicting 4.5-head annotation. |
| 7b | Production visual fidelity, continuity and texture | FAIL | The front cutouts do not reproduce the concept's directional run/wind-up silhouettes or independent side/back views. Shoulder/cuff and leg contours reveal joins and pixel stair-stepping at close-up. No fully detached limb observed in reviewed samples; this is not an all-frame separation proof. |
| 7c | Owner approval of rendered motion/fidelity | NOT_RUN | No formal sign-off. The review does not turn prior positive still feedback into approval. |
| 8 | Screenshot and continuous footage evidence | PASS | [Ten screenshots](VOID-Core-Lab-4433509-frames.jpg), [exact pose close-ups](critical-inspection.jpg), [continuous Godot capture](VOID-Core-Lab-4433509.mp4), [execution receipt](execution.txt). Movie Maker captured 419 frames at 30 fps, 13.967 s at 1920×1080; evidence MP4 is a decoded/re-encoded 1280×720 H.264 copy. 419 decoded frames, 410 distinct; no cut or frame interpolation. |
| 9 | Combat, hitboxes, gameplay timing, save, and normal entry unchanged | PASS | `b6f416f..4433509` is exactly 16 additions limited to lab, atlas, skill and documentation. No existing path was changed. `project.godot` still launches `res://game/presentation/mvp/mvp_main.tscn`; normal entry also ran headless for 120 frames. No gameplay call path from the lab. |
| 10 | Findings and recommendations | PASS | Severity, priority, and fixes below. No implementation edits in this review. |
| — | Native Windows, target device pacing, full combat/save regression | NOT_RUN | This is Linux software rendering, not an RTX A1000 benchmark. Code/diff isolation and short normal boot do not execute full combat/save regressions. |

## Defects and proposed fixes

1. **P1 · Must fix before visual lock — Attack does not read as a directed strike.** At exact 0.22 / 0.34 / 0.48 s, the wind-up is upright with one arm raised, then both arms open into a near-symmetric spread around the nominal strike. The owner sheet's attack wind-up is compact, lowered and directional. Retarget the torso/hips and make the attacking hand travel on a distinct axis while the off-hand stays tucked; review all three phases and the compact-scale loop before adding VFX. Presentation only; no combat timing or hitbox edits. [Rig attack keys](https://github.com/rua-den/void-rebirth/blob/4433509412117cde281d877178bc3fbd55d486c8/game/presentation/characters/production_lab/core_rig.gd#L167-L175).
2. **P1 · Must fix — Death floor penetration and UI overlap.** At exact 0.55 and 0.82 s, the fall extends below the preview floor; the close-up overlaps the state/help text and the compact view also breaks its floor. The foot FX anchor floats above the floor after rotation. Offset the fall against a deliberate contact pose, reserve/clamp the preview canvas, and make floor FX use a rig-space ground marker or independent projected contact. Compare screenshots at both sizes; do not alter physics. [Death keys and marker](https://github.com/rua-den/void-rebirth/blob/4433509412117cde281d877178bc3fbd55d486c8/game/presentation/characters/production_lab/core_rig.gd#L190-L200).
3. **P2 · Must fix before production art reuse — Run reads front-on; hard seams on bent cutouts.** At 0.00 and 0.32 s the feet alternate between a visible gap to the floor and a compressed/crossed silhouette, unlike the owner's directional running pose. Raised arms expose rough shoulder and wrist transitions; harsh edges become more obvious at close-up. Author a dedicated directional silhouette and plant at least the intended contact foot per contact frame; redraw hidden overlap under cuffs and under shoulder/knee pivots, use lossless higher-resolution soft-alpha parts and extruded gutters. Recheck neutral, exact attack phases and the compact loop.
4. **P2 · Must fix before claiming complete lab controls — Focused Space is inconsistent.** The handler uses `_unhandled_key_input`; a focused Run button takes Space as accept. Reserve Space in the lab's input path without breaking toggles/slider keyboard navigation; add focused/unfocused regression cases.
5. **P2 · Production gate — Manifest and optional override are underspecified.** Put the hierarchy, draw order, neutral anchor and slots in one canonical manifest or update the skill to make a separate authoritative rig schema explicit. Validate finite numeric values, no invalid rect overlap, pivot coverage, valid parent chains and slot anchors; separately verify alpha/extrusion. Optional PNG selection is size-only; record and verify the asset version/hash and compare exports explicitly. Improve smoke to assert keyed values and playback, not only track paths/counts.
6. **P3 · Documentation nit — Asset extension and scale.** The matching-hash owner master is actual WebP in Library; label provenance by detected format, not suffix. Keep later ~98 px measurements distinct from this review's ~141 px compact view. Neither label resolves the original sheet's contradictory proportion annotation by itself.

## Reproduction and boundaries

From a fresh checkout pinned to the tested SHA, with isolated XDG folders or a dedicated Windows test profile:

```sh
godot --version
python .claude/skills/void-production-art/scripts/validate_layout.py assets/characters/production_core/core_layout.json assets/characters/production_core/core_atlas.webp
godot --headless --path . --editor --import --quit
godot --headless --path . -s res://game/presentation/characters/production_lab/smoke_test.gd
godot --headless --path . --quit-after 120
godot --path . res://game/presentation/characters/production_lab/character_lab.tscn
git diff --name-status b6f416f5e9aa31d82505ac6656f99f7299fb5b84 4433509412117cde281d877178bc3fbd55d486c8
```

The recording harness instantiated the exact scene, used its controls, let each state advance at fixed 30 fps and captured the viewport with Godot Movie Maker. Supplemental exact pose snapshots used the same scene and sought the selected clip times. No generated art is in the evidence. Rendered assets are from the checked-in atlas; the full owner reference, private chat locator and all personal data stay out of Git.

Next: address the two P1s first, rerun the capture at the chosen compact target size on the new exact SHA, then ask the owner to approve the rendered result before any gameplay integration.
