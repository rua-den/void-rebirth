# VOID Asset Studio V0.1 · validation record

**Scope:** `experiment/void-asset-studio-r01` only. Starting commit `19a1f44abf64dd147535b76e5000b2646f33302e`, product fixes `bb51f771515069adfec6269fcd2ff263e0ee48f7`. No W2 runtime integration, main merge, game saves, domain or balance changes. **Verdict: PASS for the Linux staging workbench and local adapter contract; HOLD for native Windows hardware qualification and production art promotion.** Independent QA reran the joined product + native harness at `db3f473f60fa6cc812c46ffc3bd44aca2895a5b6`: 10/10 clean-venv tests, 2/2 offline processing cases, 8 browser-downloaded ZIPs loaded by Godot (14 static registrations and one eight-frame clip), and byte-identical re-renders of all four native plates. No must-fix regression remained in the tested scope. [Independent report](ASSET_STUDIO_QA.md) and [machine-readable evidence](qa/evidence/independent_results.json). Final handoff adds documentation/evidence only. [Issues](ASSET_STUDIO_ISSUES.md) · [visual review](validation/ASSET_STUDIO_VISUAL_REVIEW.html) · [single-file offline HTML](validation/VOID-R01-Visual-Review.html) · [Windows guide](ASSET_STUDIO_WINDOWS_GUIDE.md) · [integration and motion backlog](ASSET_STUDIO_INTEGRATION_PLAN.md).

## Audit: 27/27 original paths

|Paths (count)|Responsibility / audit result|
|---|---|
|`.gdignore`, `.gitignore`, `.gitattributes` (3)|Workbench ignored by Godot importer; output, venv, Python cache, ckpt/safetensors excluded; native launchers use CRLF. No model weights or secrets introduced. Not a guarantee that every file a user creates is ignored; keep arbitrary model formats, QA temp and wheelhouse outside Git.|
|`README.md` (1)|Correctly labels Forge local processing vs optional ComfyUI inference; SD1.5-compatible checkpoint is a user prerequisite only for generation. R01 is eight static stills.|
|`Start.cmd`, `Comfy-4GB.cmd` (2)|Studio obtains pinned wheels on first bootstrap, then local; portable ComfyUI runs independently. Quoted paths + pushd/popd, CPython x64, batch-one graph, 512/384, CPU VAE/low-VRAM/0.7 GB reserve. Native cmd.exe and target inference NOT_RUN.|
|`index.html`, `app.js` (2)|Browser controls, form constraints, history, fixed foot-pivot transformation and draw loop, downloads. Same-origin local JS; no CDN, telemetry or third-party frontend required. An inactive-tab validation defect was corrected.|
|`studio.py` (1)|Loopback HTTP/download and jobs facade; serializes jobs; success manifest controls history. Body/type/count checks, explicit errors, no external accounts. Successful jobs and valid sources rejected by Forge are intentionally retained, not a memory leak. Back up or archive output manually.|
|`comfy.py` (1)|Adapter invokes only loopback API; checkpoint discovery, built-in 7-node workflow, submit→history→view. No proxies, redirects, free-form graph or external model. Timeout stops polling, **not** an existing GPU job. Failure fixture coverage separate from real inference.|
|`pipeline.py` (1)|Validates PNG, shells out to local vendored Forge via the same interpreter; converts output to a bounded atlas, scene or SpriteFrames with manifest-local pivot. Does not invent art or animation. Only packaged render resources included in ZIP.|
|`requirements.txt`, `test_studio.py` (2)|Exact NumPy 2.3.5, Pillow 12.2.0, SciPy 1.17.0, Windows CP312 x64 wheels resolved (Linux download is not native install). Initial 5-test suite extended to 10 including adapter and HTTP lifecycle.|
|`vendor/LICENSE`, `forge_core.py`, `forge_matte.py`, `generate2dsprite.py` (4)|MIT + three Python modules, all byte-identical to [upstream 5375f7d](https://github.com/0x0funky/agent-sprite-forge/tree/5375f7d274acc40ef20638d9bcc9777dc6eba599/skills/generate2dsprite/scripts). Launcher does not install an agent skill or invoke a hosted AI provider.|
|`library/void_r01/{manifest.json,enemies.png}` (2)|Recomputed packed SHA-256 `9792c907ccf398ee72b72f15d6f1d564c69be4a48a12340247b80c854fb6a13d` matched manifest. 1536×768 RGBA, 4 columns × 2 rows × 384. Generator/source hash in manifest is a declaration: original source was not in this pack for rehash.|
|`library/void_r01/{swarmer,grunt,brute,spitter,shieldbearer,hollow_warden,mire_matron,quarry_colossus}.tscn` (8)|Each exports Node2D + Sprite2D, references one atlas, correct rect + local pivot, region clipping, single root mirror. All 8 instantiated, not inferred from filenames.|
|**Total 27**|No gameplay path was needed to write or import Studio. Isolated read-only copies of the canonical comparison rigs are staged only while running the separate bench.|

**Upstream SHA-256 (reviewed bytes):** LICENSE `d63ddc781bf0d15753fe0ba22c7cd5828dabb7776465ea4d4939558d4909b0fa`; core `f53c2ec8fc803e22640a152a0e67abd274e0398f95149be68901ee435e795131`; matte `fab8940d3a85e6665130b9ea98a3cabad253b8755c2ad7eb11d1a1b3ce65cf38`; generate `43c377af67643ec281087b546721e20fa9476d8ade863e7049509dea2599841d`.

## Functional and adapter gates

- Initial independent baseline: 5/5 existing tests, Chromium downloads and restart; two user-visible defects reproduced (palette transparency and inactive controls). Developer post-fix: 10/10 unit tests, Chromium full local happy/error/fixture flow, Windows wheels resolved; portable exported 8-frame clip loaded with correct 8 FPS and fixed offset `(-64,-119)` and frame advanced. The independent joined-SHA run confirmed the tested routes; its separate benchmark medians/tails are in the QA report, not averaged into the author numbers. The eight built-in R01 cells never constitute a clip.
- Protocol fixture verifies discovery, checkpoint choice, graph submission, polling and retrieval of a PNG. Distinguish a real Forge processing subprocess operating on a fixture PNG from real SD sampling. No generated fallback sold as inference. Existing local ComfyUI, a licensed compatible checkpoint and target GPU must all be present before reporting real inference.
- Runtime resource ownership: one busy build at a time, no per-instance monster texture clone, closed image/HTTP/ZIP contexts where applicable, durable completed history by manifest. The isolated crowd is a short benchmark, not an hours-long leak test. At the joined candidate, 51 consecutive library cycles (204 requests: jobs/info/atlas/ZIP) kept 4 open descriptors and 1 idle thread at each sample. Server RSS 24,520→24,556 KiB; this is a short read-only check, not an assertion of leak-free behavior under indefinite repeated imports. [Raw measurements](validation/evidence/studio_retention.json).
- Full VOID gameplay regression, integration into live W2, CI and platform release NOT_RUN (out of scope). No physical Windows, RTX A1000, iGPU or native WDDM memory acceptance.

## Decision at actual display sizes

|R01 entity|Bounds (w×h), pivot in its 384 px cell|Observed two-facing result and integration caution|
|---|---|---|
|Swarmer|326×219, (128,345)|Forward hooks identify right/left; the longest claw extends below the planted feet. Fine hook separation disappears first at 48 px.|
|Grunt|326×212, (159,356)|Blade projects clearly from the hood in both directions. At 48 px it reads by eye/blade contrast rather than facial detail.|
|Brute|326×258, (164,356)|Broad fists and orange seams survive mirroring. Stock is taller at unit scale; do not infer collision size from the wideset fists.|
|Spitter|326×241, (171,355)|Yellow sac/muzzle stays distinct at 48 px and clearly identifies direction. Brightest normal competes with the player's subdued rim.|
|Shieldbearer|326×323, (145,352)|Shield face and forward edge remain distinct on light/dark; shield tip sits lower than the feet. Do not auto-ground to the shield.|
|Hollow Warden|326×292, (156,356)|Blade/cape silhouette is immediate at 96–128 px; crown detail merges at 48. Keep an explicit boss scale rather than the same cell span as Grunt.|
|Mire Matron|326×295, (183,356)|Green sac and radial legs identify her; narrow leg tips merge at 48 px. Do not read the narrowest contact as the center of the rig.|
|Quarry Colossus|326×283, (181,355)|Amber crystal ridge separates from the broad fists in both facings. A fixed 128 px cell loses much of the stock boss's height advantage.|

All eight passed the staging bounds/guard/scene registration checks. This is a **visual recommendation**, not owner approval for live equipment or progression.

## Native evidence

Linux x86_64, Godot `4.8.stable.official.6b1d9928d`, OpenGL Compatibility/Mesa 25.0.7 llvmpipe LLVM 19.1.7, X11 software display, 1280×720. Source art/stock references at baseline; identical across Studio fixes. Rendered each of eight shipped scenes at **48/64/96/128 px cell width** native +X on dark and mirrored −X on light (8×4×2 = 64). A registered 128 px display cell does not mean the opaque silhouette is 128 px tall. Captures are actual viewport PNGs; no reconstruction of missing motion or pixels.

- [Atlas audit](validation/evidence/atlas_audit.json): 8/8 exact rectangles and alpha bounds, 28 px minimum transparent guard, no edge clipping or neighboring silhouette. Opaque/chroma-colored accents alone are not matte spill: a targeted check for R>190,B>190,G<65,A≥32 adjoining any 4-neighbor A<32 yielded 0 boundary hits for all eight. No obvious continuous magenta fringe on either native field. This is not proof of color accuracy for every pixel.
- Bottom of nontransparent bounds minus pivot y: Swarmer **11 source px**, Shieldbearer **4**, Spitter/Quarry **1**, remaining **0**. Claw/shield tips can extend below feet. Do not reanchor to the lowest alpha pixel automatically. Packed atlas index, per-scene SHA-256 references and pivots are in the audit/manifest. Real source regeneration not attempted.
- 8 original stock scenes vs 8 R01 scenes plus a separate live-equipment Kane + 5 normals + 3 bosses tableau. Independent visual inspection agrees R01 detail competes with Kane; 48 px loses fine features, high-contrast shield/sac/crest survive. Keep role sizing separate: equal cell sizes understate some bosses vs stock. Art acceptance and gameplay telegraph acceptance remain OPEN.
- Stress uses identical 1280×720 software backend, 61 warm-up frames, 120 measured wall intervals per count, independently started processes. Every crowd had one shared PNG texture RID; `region_filter_clip_enabled` and the registered negative offset were true for each spawned art node. No HUD, simulation, collisions, combat, AI or animation. Small horizontal transforms prevent a completely idle scene. Logs warned the virtual driver could not switch VSync; no fixed-refresh promise.

|Actors|p50/p95/p99 ms|Median draw calls|Sampled process peak RSS MiB|
|---:|---:|---:|---:|
|30|6.125 / 11.665 / 14.112|1|205.9|
|60|12.475 / 46.851 / 87.752|1|205.6|
|100|9.853 / 21.603 / 26.334|1|205.5|
|200|11.654 / 23.228 / 27.613|1|205.5|

[Per-count JSON](validation/evidence/) includes raw renderer counters. Texture bytes 17,620,099 and reported video bytes 24,046,091 were constant; on llvmpipe they are engine counters backed by host memory, **not physical dedicated VRAM**. 60 actors had a worse tail than 100/200, so these single runs can't set a portable FPS guarantee or establish capacity. Do not extrapolate throughput from the four medians.

Reproduce: run `python -m unittest -v` in a clean Studio venv, launch `python studio.py --no-browser` then use its displayed loopback link. With an actual desktop OpenGL adapter run `python validation/run_native.py --out <new-directory>`; optional `--preview` opens the isolated encounter. It does not launch the real game. [Windows guide](ASSET_STUDIO_WINDOWS_GUIDE.md) includes the target retest.
