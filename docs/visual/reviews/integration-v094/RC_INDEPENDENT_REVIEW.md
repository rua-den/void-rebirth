# V1 RC independent gate review

- Exact branch candidate: `6ae869a6386e9461c7ff0541fcd6e1f22187ae9c`; packaging implementation `e3b265dd547828397cce49cfe510c4b4e50f9261`.
- Main: `029915647a2eb513ce675f76816e5087f088eeca`. It is an ancestor of the candidate. Local merge-tree produces the exact candidate tree, with no conflict. No merge, tag, or real Windows execution.
- Game/asset/project/test paths are byte-identical to independently reviewed V0.9.4 `3a832b04fbfc8bb05b2431bf439cbbe8cc467413`. The new diff adds release tooling, export configuration and documentation; do not reopen art.

## Must fix before merging a release-ready main

**RC packaging: FAIL on the unmodified candidate.** Four policy unit tests and the real committed-source allowlist check passed (401 files). The actual package command used pinned Godot 4.7.2 stable and the SHA-256-verified official Standard TPZ. Cold import, Win64 x86-64 PE/PCK export and the engine's same-preset resource ZIP export succeeded. The script then exited 1 during its inventory audit, before publishing any distributable. The original receipt stays `INCOMPLETE`.

```text
Release build failed: Unapproved exported resource: assets/characters/production_core/run_v04/weapon_preview.svg.import
```

All three rejected entries in the 422-file native resource ZIP are Godot-generated import metadata, and in each case the matching source **is already allowlisted**:

| Rejected metadata | Committed source allowed |
| --- | --- |
| `assets/characters/production_core/run_v04/weapon_preview.svg.import` | yes |
| `assets/characters/production_core/core_atlas.webp.import` | yes |
| `assets/characters/production_core/profile_head.webp.import` | yes |

The audit normalizes `.remap`/`.gdc` but does not handle generated `.import` metadata for an allowed asset, when the exact metadata filename is not committed. Add a narrow check: accept metadata only if its exact source path without the final `.import` is selected (restrict to importer-backed asset extensions). Continue rejecting metadata for excluded source/roots. Keep the live raw-JSON hash checks. Add one acceptance and one rejection test, then rerun the **unmodified committed** build on the fix SHA. Do not accept every `.import` file, widen the source allowlist, change runtime assets or publish the diagnostic binary.

## Merge versus release

| Gate | Status |
| --- | --- |
| Git ancestry and integration tree | **PASS**. Fast-forward compatible at the verified refs. This is not owner approval or proof of remote branch policy. |
| Packaging policy and staged committed inventory | **PASS** for the four existing policy tests and 401 files. Existing tests do not cover generated asset-import metadata. |
| Original committed Win64 build | **FAIL**, reproducible audit rejection, no valid distributable. |
| Native Windows execution, actual FPS/audio/focus/minimize on RTX A1000, copied-owner-save test | **NOT_RUN**. No Windows environment attached. |
| Owner art acceptance, merge and final tag | **PENDING**. |

For a release-ready `main`: fix the narrow audit issue, run the actual build on the exact corrected SHA, use a PR against current `main` and wait for exact integration CI. After owner authorization, merge. Build from the final integration SHA and verify the resulting executable on the owner laptop before tagging `v1.0.0` and distributing it. A source-only integration decision can distinguish the already-reviewed game from the broken pack script, but do not call the current head a Windows release candidate.

## Independent execution details

- `python tools/release/test_build_windows.py`: 4/4 PASS.
- `python tools/release/build_windows.py --check-only`: PASS, 401 staged files.
- `python tools/release/build_windows.py --godot /usr/local/bin/godot`: **exit 1**; import, export and resource ZIP Godot commands exited 0. Verified official TPZ SHA-256 `f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011`. See original incomplete receipt and logs in [rc-evidence/execution.zip](rc-evidence/execution.zip).
- The exact head re-ran all 29 canonical GUT suites: **709 passed / 0 failed / 0 skipped**, pinned GUT 9.7.1, clean import and normal launch. The CI workflow does not trigger on a plain push to this feature branch, and no open main-targeting PR or exact-head GitHub workflow run was found at the review check. Local PASS is not remote PR CI.
- **Reviewer diagnostic only:** allow exactly the three generated metadata names above by normalizing each back to its already selected source; no tracked change and no game change. Rebuilt package ZIP SHA-256 `d22903c9d6f3a0fdb7bbd26bf248e9a095fc9dd1e79f7ad453b0c2605bee6cd7`, EXE SHA-256 `d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562`, PCK SHA-256 `13af34fdb52b86477604a3d82734bc92e00c2d01ae8d3823302bd0a14b918ce9`. Verified both raw JSON hashes from inside the actual extracted PCK, not just the resource ZIP; normal entry outside repo on Linux, both live 15-bone rigs played Slash I/Cast. Equipped Ironbound Mail for each via the game facade, pressed normal Quit, relaunched and verified both separate profiles restored the gear and were playable again. [Rendered Godot reload evidence](rc-evidence/diagnostic-pck-reloaded-720p.jpg). Do not distribute the diagnostic ZIP as an RC or transfer its PASS to the checked-in audit.
- Linux Dummy audio emitted `AudioStreamWAV`/`AudioStreamPlaybackWAV` shutdown warnings under the scripted test. The same classes were reported on the full source-tree control, so this is not isolated to packed content. No script/resource error, save failure or crash in the tested pack path. Human Windows audio and native behavior must still be tested.
