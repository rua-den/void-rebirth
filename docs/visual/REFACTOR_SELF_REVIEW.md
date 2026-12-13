# Presentation isolation refactor — self-review

Status: **REVIEW / runtime verification BLOCKED. Not VERIFIED.** Owner requested solo implementation and self-review; no independent Tester or Reviewer claim. No V00–V15 art scope, balance tuning or main merge authorized by this work.

- Baseline: `cab7b30edd284cd2cef53f7f1f555c502d4173ea` (visual review documents).
- Plan commit: `986f4784f797704e33a8c9107ae32a9eaaf4b39e`.
- Initial implementation: `94b9b915376f8015968d86b27c1d4f11210dd891`.
- Reviewed code head after self-review fixes: `54a70d70d0bb7c02c58eb0d3c1b503c8236a3a3c`.
- This subsequent document commit records the review only; rerun tests on the actual branch head.

## Changes
| Slice | Result |
|---|---|
| R01 | UI widget factory and five independent screen/HUD modules (class picker, area picker, menu, inventory, HUD). Each receives model, state flags and named Callable ports; no direct MvpGame or domain import. Normal composition retains lifecycle, save/quit, command routing, pending results and focus/scroll. mvp_main.gd 666 -> 435 lines (35% fewer; code relocated, not total code reduction). |
| R02 | Arena floor and enemy renderers are separate scripts. Stickman glyph shapes extracted into stickman_parts.gd; legacy rig/arena public types, paths and pose/projection remain. Art assets unchanged. |
| R03 | MvpGame additive combat_events_resolved batch signal, emitted after existing notifications from accepted StepResult scope. Primitive rows carry generation, persisted attempt, character, tick, event ID, actor/target IDs and explicitly formula_damage for hit; no applied HP or position invented. Existing actor-only signal and observer-free fast path retained. |
| R04 | Six GUT tests for callback-only class/area selection, inventory commands, HUD model update, rig compatibility, event projection scope/copy/order, and actual facade observer delivery. Existing F14 tests untouched. New test script is a separate explicit GUT run; bootstrap suite manifest unchanged. |

## Self-review findings
- SR01 must-fix, fixed: inventory extraction shadowed the unequip Callable with a local Button. Renamed callback to request_unequip; added test for actual slot/item ID and confirm/cancel ports.
- SR02 nit, fixed: portrait factory name could collide with its local portrait variable; renamed to make_portrait and updated consumers. Restored ArenaView.render contract comment.
- SR03 open, BLOCKED: no Godot executable or GDScript parser in this execution environment; direct git transport DNS failed. Cannot assert parse, import, test, or rendered equivalence. New GDScript UID metadata must be generated/reviewed with the pinned import according to repo policy, not fabricated.
- SR04 deferred: resolved observer is an additive seam, not a full G1 event bridge. Actual applied damage, pre-removal positions, full per-session consumer deduplication and effect lifetime policy remain for approved G1/V03/V04/V09. There is no new VFX listener in normal launch. Do not derive applied damage from formula_damage or stale snapshot.
- SR05 deferred: legacy root still rebuilds UI on structural layout signature; no state/appearance change or unrelated bug fix is intended. Replace that mechanism in approved V08/V10 work, not silently in this extraction.
- SR06 deferred: canonical seed-1 combat failure and full D08 performance/balance/crash checks remain separate blockers. Exact reference binary lock and visual approval remain open.

## Evidence actually executed (static connector audit)
- GitHub compare baseline -> reviewed code head: 15 changed paths, all within plan allowlist. Domain, controllers, simulation host/clock, persistence, content, assets, project.godot, CI and existing tests unchanged. MvpGame +37/-0 only.
- Compared exact text of 19 root functions including dispatch, action completion, run boundary, startup, quit, fallback, input, refresh and discard; identical. Compared 11 rig pose/identity/size functions; identical. Compared 6 ArenaView snapshot/health/legacy functions; identical. These checks do not prove execution or pixel equality.
- Inspected all six UI module imports; no facade/domain/controller/persistence imports. Verified preload targets appear among changed files. Read and checked extracted drawing code and host's event construction. Observer projection uses existing formula damage and character/attempt stamps, not new mechanics.
- Container probe: `command -v godot`, `command -v godot4`, `command -v gdlint`: no executable returned. `git ls-remote https://github.com/rua-den/void-rebirth.git refs/heads/feature/visual-ux-overhaul`: exit 128, could not resolve host. GitHub connector successfully retrieved blobs and constructed commits; no local checkout or engine run.

## Acceptance matrix
| Check | Verdict |
|---|---|
| Path allowlist and protected gameplay source unchanged | PASS (static diff only) |
| Existing key UI lifecycle/rig/arena function text unchanged | PASS (static comparison only) |
| UI builders have no facade/domain imports and preload targets present | PASS (static comparison only) |
| F14 smoke, existing/new GUT tests, clean import | NOT_RUN / environment BLOCKED |
| Matched-seed gameplay and save/reward trace parity with and without observer | NOT_RUN |
| Actual 1080p normal launch and rendered parity on Windows | NOT_RUN |
| Independent Tester + Reviewer at same SHA | BLOCKED (solo self-review only; runtime unavailable) |

## Reproduce on owner machine (not executed here)
From a fresh isolated worktree at branch head, with isolated user data and pinned Godot/GUT:
```powershell
python tools/bootstrap/setup.py --engine
python tools/bootstrap/check.py
.tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/unit/F14/test_presentation_boundaries.gd -gexit
python tools/bootstrap/check.py --rendered
.tools\godot\Godot_v4.7.2-stable_win64_console.exe --path .
```
Record exact SHA, commands, exits, discovered test count, logs, generated UID metadata, screenshots and traces. Normal-launch smoke is not proof of actual visual equivalence; compare both classes, equip/unequip, pause, retry, stop and reload. Independently compare matched-tick snapshots/events/loot/save across baseline and candidate including subscriber/no subscriber. Existing failing progression remains a reported baseline failure, not an allowed new regression.

## Verdict
Structure is improved for parallel UI and visual development; gameplay rules unchanged by diff. Code is a review candidate, not a tested/stable foundation yet. Finish runtime verification and G1 freeze before dispatching parallel implementation. No independent verification or main merge.
