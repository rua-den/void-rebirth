# Milo — RC audit fix verification (no gameplay or art changes)

**Previous packaging FAIL, corrected policy tests PASS in isolated author harness, actual corrected export NOT_RUN.** Owner reported the packaging failure. Fix only the generated asset-import metadata audit. Freeze V0.9.4 game/character/floor and defer V2 art work. No main merge or tag.

- Branch: `feature/production-character-lab`
- Exact fix: `091ed70a1f57da9b9d01eac5189167221f1ea0f9`; doc-only descendant acceptable if actual build SHA recorded.
- Failed reviewed head: `6ae869a6386e9461c7ff0541fcd6e1f22187ae9c`; [RC independent review](reviews/integration-v094/RC_INDEPENDENT_REVIEW.md).
- Reviewed game: `3a832b04fbfc8bb05b2431bf439cbbe8cc467413`; 709/709 source QA and eight exact traces. Main remains `029915647a2eb513ce675f76816e5087f088eeca`.
- Read [Windows RC build instructions](reviews/integration-v094/WINDOWS_RC.md).

## Change and author evidence

The previous actual Win64 PE/PCK and native resource ZIP export succeeded but audit rejected weapon_preview.svg.import, core_atlas.webp.import and profile_head.webp.import. Fix checks a final .import suffix against the exact selected, runtime-eligible source path and an explicit importer-backed extension list. No new staged inputs. Raw live JSON checks, other remap rules and exclusions unchanged. Tests cover all three observed sidecars and reject orphan metadata (even if the sidecar itself is selected), case/path mismatch, excluded docs/tests, scripts and live JSON sidecars.

Author executed all six policy tests in an isolated Python 3.13.5 harness, using the candidate's exact build-script prefix through audit_zip (8800 characters, FNV-1a 0xcda67673) and full test file (5844 characters, FNV-1a 0x59814edb). Bootstrap engine operations were stubbed to fail if invoked; no full checkout, actual inventory or engine export was exercised. Six passed in 0.019 s. The source prefix and tests were checked against candidate fingerprints. Godot is unavailable and direct GitHub DNS fails in author container. This is limited offline policy proof, not a completed export or Windows test.

## Required closure

1. Clean exact committed checkout; execute the unmodified `python tools/release/test_build_windows.py` (expected 6/6), `python tools/release/build_windows.py --check-only` (expected 401 source files), and `python tools/release/build_windows.py --godot <pinned Godot>`. Reuse official hash-verified TPZ if available. No manual normalization or monkeypatches. Preserve actual commands and exit codes. Require completed receipt, PE/PCK, resource audit, valid game ZIP and all recorded hashes; report failure with logs if any.
2. Verify both raw JSON hashes inside actual PCK, not just audit ZIP, and launch that exact pack outside repo on Linux with isolated data: Warrior/Mage Slash/Cast, equipment, normal Quit, reload and class switch. Preserve real rendered evidence and separate target-device status. Do not distribute the prior diagnostic ZIP or inherit its PASS.
3. Confirm no source/game/assets/project/test suites changed relative to reviewed V0.9.4; keep source QA distinct from package QA. Source regression again on final integration SHA. Record result in `docs/visual/reviews/integration-v094/RC_FIX_REVIEW.md` with exact SHA, logs and artifact identities; keep executable/template archives out of Git.
4. Win64 executable launch, native FPS/audio/focus/minimize and copied save on owner RTX A1000 laptop remain NOT_RUN unless actually tested. Owner art/integration approval pending. After packaging PASS, present the verified candidate for owner decision; use an owner-approved PR and exact integration CI before merge, then final-SHA package/device acceptance before tagging/shipping. Do not merge or tag proactively.

Prior review and all evidence remain intact.

## Owner clarification — prioritize native Full HD smoothness (2026-12-14)

The corrected RC export and Linux pack check are now independently PASS; see [RC fix review](reviews/integration-v094/RC_FIX_REVIEW.md) and [interactive release playtest](reviews/integration-v094/RC_PACKAGED_PLAYTEST.md). Preserve these exact package receipts. The latest interactive capture was 1280×720 at 24 fps on Linux llvmpipe; that recording is not a frame-time benchmark or Windows execution.

Owner explicitly wants smooth Full HD. Use the existing 1920×1080 / 60 FPS design target in [GAME_DESIGN.md](../GAME_DESIGN.md) and [F16 performance criteria](../features/F16-balance-performance.md) as the priority target-device gate. Project viewport and window override are already 1920×1080, canvas_items stretch, GL Compatibility; fullscreen is not forced. Do not alter these settings, simulation cadence, character lock, or FX quality speculatively.

- Test the actual Win64 RC on the RTX A1000 Mobile 4 GB / 32 GB RAM laptop, on AC power with the discrete GPU active. Record actual framebuffer/window client resolution, display refresh, VSync/FPS cap, engine, driver, CPU, GPU utilization/VRAM, memory, power and thermal conditions. Use a true 1920×1080 drawable area (fullscreen or suitable display/window); no downscaled 720p substitutes.
- Prioritize both Warrior and Mage, normal waves and Warden/Farm, 1× and 4×, representative UI/equipment/save/FX workload. Retain real game behavior and isolate test saves. 720p is a fallback/diagnostic comparison only, not the primary acceptance resolution.
- Report measured mean FPS, p95/p99 frame time, hitches and simulation progress against real time. 60 FPS corresponds to a 16.67 ms frame budget. Proposed protocol for owner confirmation: 30-second warm-up and three 120-second representative samples per workload, plus a sustained 30-minute Farm soak. Suggested initial smoothness goals at 60 Hz: approximately 60 sustained FPS, p95 at most 18 ms and p99 at most 25 ms; report missed refreshes/stalls and the actual distribution. These are proposed diagnostic thresholds, not newly approved F16 numeric budgets. If capped by refresh, distinguish cap from performance limit; optionally capture a separate uncapped diagnostic run. Never trade off simulation/animation correctness to meet FPS.
- If the target is missed, identify CPU versus GPU bottlenecks and propose the smallest measured presentation-only optimization (existing quality levels, effects, UI redraw or other verified hot paths) for owner review. Keep V2 map redesign out of scope; don't reduce resolution by default or make speculative optimizations. Do not infer PASS from Linux software rendering or video capture frame rate.

Native target-device FPS/audio and owner acceptance remain NOT_RUN/PENDING until measured. No new executable, code change, merge or tag is authorized by this clarification.

## Owner Windows editor log and source hygiene (2026-12-14)

Read [owner Windows smoke and findings](reviews/integration-v094/windows-evidence/LOCAL_SMOKE.md) and its original [godot.log](reviews/integration-v094/windows-evidence/godot.log). This was F5 on Godot 4.7 stable, not the pinned exported Win64 RC. The NVIDIA RTX A1000 Laptop GPU is confirmed. Startup, Warrior play, equip, death/return to menu and successful save checkpoints are observed; FPS and actual drawable resolution are absent. Windows EXE and 1080p60 acceptance remain NOT_RUN. There are 6 renderer triangulation errors from the death-burst diamond path; reproduce on pinned runtime before any targeted fix. Do not infer a confirmed geometric cause or reopen character/floor polish.

Owner requested removing generated repository clutter. Keep runtime .uid/.import metadata, source and all original review evidence. Removed only 270 new docs-generated sidecars/translation files, added docs/.gdignore and scoped Git ignores, restored cosmetic project.godot serialization. Re-run clean import, confirm no docs-generated sidecars and no resource references broken, and use the new exact source inventory for packaging (the earlier 401 count is historical, not a hard acceptance threshold after retaining runtime metadata). Keep previous package receipts and source QA at their original SHAs. Main remains unchanged; no merge or tag.
