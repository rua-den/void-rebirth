# W24 final Frontier exact runtime atlas candidate

Base `f001cdea1475bcb74ca1d6dbea77044452a03dc0` (PR78 Canopy, actual 28/33).
The reviewed Frontier source preparation `238cddef565e70534d6bb0a910c9b961b11ae979` and fit checkpoint `04a9cdb8d462c22b4c4d3abae1045679e3f15979` are retained exactly. This candidate adds Phaser (22 parts), Rift Keeper (17), Lesson Rift (3), Herald of the Void (22), Encounter Rift (3). All 67 default fit regions map existing, uniquely named visible painters. Source and fitted preview bytes are unchanged from reviewed checkpoint; the optional Keeper maul split and duplicate inset remain HOLD/source-only and the original native Haft/MaulHead are retained. Herald spare shoulder remains held. No new painter, scene, animation, combat rule, save or renderer behavior.

Reproduce from repository root with Pillow, NumPy and SciPy:
```sh
python tools/visual/prepare_frontier_r01_candidates.py phaser rift_keeper lesson_rift herald_of_the_void encounter_rift
python tools/visual/fit_frontier_r01_candidates.py phaser rift_keeper lesson_rift herald_of_the_void encounter_rift
python tools/visual/publish_frontier_r01_parts.py
```
The final publish tool checks the already-reviewed exact source and preview SHA, intended mount count/paths and stock cue exclusions. Two invocations produced identical atlas and resource manifest bytes. See `W24_FRONTIER_FIT_PREP.md` for exact five original preview digests. Static actual registry validation returns 33 IDs on this **candidate**, not yet merged.

Existing stock art fallback remains reversible. Phaser Eye and independent 3 dorsal shards, Keeper Eye/stock maul, Herald Eye/EyeB/CoreGlow and hidden scaffold, and both stationary rift root-only 3-part paints remain separate. Original negative-scale host mirror retained; no double flip. Both portal types retain original hidden stock Body and limb nodes. Conditional stock paint suppressed only while exact matching atlas is active.

Dev RED: before atlas registration, three exact profile/toggle tests failed expected binding and missing mount assertions. GUT V04 + V101_LOOP_AREA_VIEW pinned Godot4.8: first combined run had 3 correct disposable-save-namespace guards (no product changes); rerun isolated namespace **110/110 PASS, 9,468 assertions**. Frontier source fit diagnostics 4/4 PASS. No native-frame measurements in these runs.

Actual legal cold-start Area08 fixed replay stock vs R01: W10 1,038 ticks, 16 rewards and W21 2,739 ticks, 1 reward, both arms PASS. Raw start/ticks/final identical; W21 boss-state identical. Natural Rift Keeper first action tick206, Phaser tick201, Lesson Rift actor15 appears snapshot338 through346 (exactly one stationary position, removed when Keeper dies at347; no fabricated death event). W21 Herald first action128, encounter rifts actors3/4 appear794, remain stationary through934/1249 and die935/1250. Phaser first action1202, Caster1156; Herald phases enter1/794/2035. These fixed replays are deterministic gameplay authority controls, not performance data.

Canonical native matrix expands to 33 exact profiles. To admit final source-bound W24 performance qualification after merge, the unchanged stage recipe also runs on path-filtered main pushes (same paths as PR) or a guarded main-only manual dispatch; PR uses exact PR head SHA and main push/dispatch uses exact github.sha. All artifacts retain existing source.txt commit/tree receipt, mirrored phase check, fixed native framebuffer and non-timed recipe. No threshold/renderer changes. Do not apply candidate evidence to a different main SHA.

Independent QA and visual Advisor, exact candidate native framebuffer/CI and authorized merge remain pending. No timed performance until main has all 33 reviewed exact atlas profiles AND final main native witness set.
