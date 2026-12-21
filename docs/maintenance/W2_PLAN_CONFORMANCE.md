# W2 plan conformance and audit follow-up · 19 December 2026

Scope: compare `develop/v1.0.1` at `c91d748057c6ba9499a87c3e998ba8d2dfd5c11e` with the [final W2 plan](../visual/reviews/w1-live-swap-windows/FINAL_W2_PLAN.md) and re-check the ten findings of the [full audit](VOID_REBIRTH_FULL_AUDIT.md), which audited `c5d607a93b51`. This is a source review plus one canonical run. It adds no gameplay, balance, save or art change.

## Evidence

- Pinned Godot 4.8 Standard and GUT 9.7.1 installed with `tools/bootstrap/setup.py --engine`.
- `tools/bootstrap/check.py` exit 0, automation verdict PASS: 63 real commands exit 0; seven control commands fail on purpose; 1,241 of 1,241 GUT cases passed (summed from the per-suite logs). Feature verdict BLOCKED: it needs rendered, target-device observation.
- Evidence directory is outside the repository; the run started with untracked generated `.import`/`.uid` files from a manual import, so its `dirty` flag is true. No tracked file was modified.

## Locked plan values against code

| Plan item | Code reading | Result |
| --- | --- | --- |
| Pack 30, Stash 24 independent | `V101ProfileItems.PACK_CAPACITY = 30`, `SHARED_STASH_CAPACITY = 24` | Match |
| Slingshot reach 280, 420 u/s, 81-tick life | `_SLING_RANGE`, `_SLING_SPEED`, `_SLING_TTL` in the W2 weapon content | Match |
| Gloves normal 30, Dagger normal 35 | 30.0 and 35.0 normal ranges | Match |
| Weapon actives 3 s / 4 s / 4 s | Slingshot 180, Gloves 240, Dagger 240 ticks | Match |
| Currency small / large / boss | 30% 1–3 and 10% 1; 40% 2–5 and 20% 1–3; 100% 100–150 and 100% 30–40, separate deterministic draws | Match |
| Equipment outer chance 45 / 35 / 100 | `drop_chance_bps`: 4500, 3500, 10000 | Match |
| Salvage Bronze 1, Silver 2, Gold 3 | Both currencies pay the same value | Match |
| Mastery threshold 100 + 25 steps + 5 steps², Lv.5 +10%, Lv.8 80% splash radius 48 | Constants and `threshold_x100` | Match |

Not re-derived here: affix counts, first-Bronze rules, wallet transaction order, Rank I commit and reopen. They keep their existing focused suites, which passed.

## Audit findings at this head

| ID | State at `c91d748` | Basis |
| --- | --- | --- |
| SAVE-001 | Addressed | Local lease in `profile_save_store.gd`, rechecked before write |
| INV-001 | Addressed | `protects_last_weapon` guards salvage |
| PROG-001 | Addressed | `allocate_base_attribute` facade command and menu buttons |
| UI-001 | Addressed | `_can_focus` skips retiring ancestors, fallback to a default |
| TEST-002 | Addressed | `required_cases` plus a missing-case control |
| TOOL-001 | Addressed | 4.8 pinned in toolchain, CI and exports |
| TEST-001 | Addressed | Test now records a real draw pass |
| TOOL-002 | Addressed | Writes are read back and the tool exits nonzero on failure |
| ARCH-001, PERF-001 | Partial | Combat read model split and redundant Conquest snapshots removed; a wider facade split and a matched native profile remain |

Source reading shows the fix. It does not show behavior: the lease and focus paths were not exercised by a second process or a real pointer in this pass.

## Gaps against the plan's exit gate

- NOT_RUN: rendered Godot captures of the promoted UI, physical Windows iGPU FPS, cold save and reopen on Windows, the elapsed 1× Lv.30 playthrough, and CI for this exact SHA (the remote was unreachable from this machine).
- Documented scope limits, not plan violations: the Pack uses the SLG text fallback for the Slingshot, the equipped Base menu preview omits the R01 prop, and Rank I is a preview without combat.
- Repository hygiene: a manual import generates `.uid` files for several `game/` scripts and `.import` files for the W2 R01 atlases that are not tracked. Decide separately whether to commit them.

## Verdict

No code deviates from the locked W2 values checked above, and eight of ten audit findings are closed in source. Public release, W3 and merging to `main` stay on hold. The remaining gates need target-device and owner observation.
