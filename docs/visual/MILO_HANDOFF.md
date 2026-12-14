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
