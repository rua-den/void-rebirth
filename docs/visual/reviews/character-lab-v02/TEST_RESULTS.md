# Exact-SHA test results: 1876fe8

Review scope is the isolated Character Lab at `1876fe8b2820fc83ef986b95ebabfdeb7cd8e4cf`. Prior visual compare is exact `4433509412117cde281d877178bc3fbd55d486c8`. Read AGENTS.md, canonical handoff, skill and visual acceptance checklist, candidate/developer report, prior review, complete source diff, layout/motion/texture provenance and both runtime scenes.

| Gate | Verdict | Observed |
|---|---|---|
| Complete diff and ownership | PASS | 21 paths from V0.1 to candidate include previously committed review evidence and concept docs. The candidate's changes since prior review publication are limited to the lab, production_core, validator and their documents. No project entry, combat, collision, gameplay timing, storage or test path changed. |
| Texture and exact owner-source hashes | PASS | Owner actual WebP SHA-256 `a899e47cd81782c655abf6c58db7f643e107af7c635931bcdddab9c104cb1b43`, checked-in core WebP `c8bfc70c3df427abad7184d8cbefee45cb57f38101f2a1a893df25c3340e8bf5`, profile `f602595a1961d78bfce903d3620e103690f7418d6c5a9eb39caaef535951ffa2`. Lab selected committed WebP, not optional RGBA PNG. |
| Asset/schema and key data | PASS | Repository validator exit 0. 14 region/pivots, 15 bones, 8 slots, 6 clips, 30 authored keys. A clean lab runtime observed both rigs, expected 16 tracks per clip and named slot behavior. No selection of new art variants. |
| Clean editor import / pinned engine | PASS | Linux Godot `4.7.2.stable.official.ed1daf0bf`, fresh test worktree and separate data/cache. Exit 0, no parse/import errors. |
| Expanded smoke | PASS | Exit 0; 780 sampled poses, 0 failures in checked-in smoke. Separate graphical audit completed without failed assertions or engine errors; virtual GL driver emitted a V-Sync warning only. |
| Independent offline geometry | PASS | Separate all-visible-texel rectangle hull/matrix FK reproduces 390-sample bounds: H 326.3824, half-width 228.9686 logical px, zero vertical run-foot gap; dense 1 kHz check (6,396) retained the results. Main-hand X travel 138.8368; main ahead of off-hand at strike 126.6725; opposite signed foot separations +141.4249/−81.4108. See [independent method](independent_geometry.py.txt) and logs. Lateral support and motion quality are not certified by these bounds. |
| Actual graphical scene | PASS | Exact packed scene on compatibility/OpenGL 4.5 llvmpipe, 1920×1080. Native 1× Movie Maker all six states in both directions. All six also observed through real 0.5× complete clips, dense frame samples/anchor poses; 0.25× capture Run + Attack. |
| Ground/UI / fixed contact marker | PASS | Review harness sampled 768 mirrored/unmirrored poses at 60 Hz, phase endpoints handled separately. Max residual floor error 0.0000611 logical px, minimum geometric UI margin 39.9998 px under the tested stage bounds. Fixed feet marker at (0,0); exact Death 0.55/0.82/1.20 snapshots clear floor/UI. Death holds and replay resets. |
| Playback / mirror / focused Space | PASS | Simulated actual keyboard press/release with Run focused and an echo event: Idle remained selected and both rigs paused and resumed. Independent focused-Space differential also reproduced V0.1 Idle→Run (still playing), versus V0.2 Idle→Idle (paused). Unfocused Space pauses; numeric 1–6 select both rigs. Existing buttons/sliders tested via the in-engine signals; speed tested 0.25/0.5/1/2× and zoom requests 0.6/1.9/2.1× cap at 1.75×, compact fixed 0.30×. Lead-hand anchor mirrors X and preserves Y; joint overlay visible. |
| Directional Attack / Dash | PASS | Strike/anticipation/recovery and tucked off-hand readable, Dash direction clear without unintended clipping in reviewed poses. This is a lab visual verdict, not a statement about production mechanics. |
| Run polish and production visuals | FAIL | Lateral support drift and passing-pose overlap; hard upper-limb and lower-body edges; front torso does not equal profile body. Hit reads but impact could be stronger. Geometry and still-image fidelity do not clear motion/production acceptance. |
| Applicable gameplay regression | PASS | Canonical exact-SHA runner exit 0: 17 suites, 47 scripts, 428/428 manifest tests and 6,137 asserts. Separate F00 2/2 (7 assertions); bootstrap and F14 MVP launch smokes PASS; injected failure/zero/timeout/missing or wrong engine/suite mismatch rejected. Includes canonical F07 wave 30 and farm, F15 facade. Headless ordinary main boot also exit 0. |
| Optional RGBA atlas and real equipment visual fit | NOT_RUN | Not in tested checkout; eight existing anchors are verified, not a future gear/class integration. |
| D08 seed-1 supplemental ordinary progression | PASS | Both classes cleared wave 30, 2/2 scenarios, 22 assertions; Warrior 52,632 steps / 9 attempts, Mage 52,902 / 1 attempt. Not a five-seed balance verdict. |
| Full D08 seed matrix / target device / owner acceptance | NOT_RUN | Headless suites are not the full ordinary seed matrix nor native Windows RTX gameplay/pacing. Reviewer recommendation is not owner visual approval. |

## Reproduction

From a clean detached candidate checkout, use pinned Godot and fresh XDG data. Obtain the locked runner dependencies through `python tools/bootstrap/setup.py`; never use a player save. The two included reviewer harness files are text-only evidence; put the graphical harness in a temporary non-project path with a `.gd` suffix.

```sh
godot --version
sha256sum assets/characters/production_core/{core_atlas,profile_head}.webp
python .claude/skills/void-production-art/scripts/validate_layout.py assets/characters/production_core/core_layout.json assets/characters/production_core/core_atlas.webp
godot --headless --path . --editor --import --quit
godot --headless --path . -s res://game/presentation/characters/production_lab/smoke_test.gd
python tools/bootstrap/check.py --godot /path/to/pinned/godot --output /absolute/fresh/results
godot --headless --path . --quit-after 120
godot --path . res://game/presentation/characters/production_lab/character_lab.tscn
# NumPy, SciPy and Pillow in an isolated Python environment:
python /absolute/scratch/independent_geometry.py /absolute/candidate/checkout
# Active graphical display, writable existing output directory:
VOID_REVIEW_OUTPUT=/absolute/scratch/output godot --path . --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 30 -s /absolute/scratch/graphical_audit.gd
# Add --write-movie /absolute/scratch/run.avi -- movie (normal) or -- slow (0.25x).
```

The graphical script captures Godot viewport pixels, not a concept image or post-generated pose. Continuous AVI was remuxed/re-encoded without time interpolation or cropping to H.264 MP4 (1920×1080, 30 fps). Elapsed movie time is not a performance test.

The canonical runner's higher-level `feature_verdict: BLOCKED` is not a regression failure: it still requires native Windows target-device observation. Preserve this separation. See [execution receipt](execution.txt) for exact counts and logs.
