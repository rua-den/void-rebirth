# Milo — V0.9 main integration / combat verification

**REVIEW; Godot NOT_RUN by developer.** Current owner decision: V0.9 first; reverse merge to main only after tested and owner-approved. V1.0 only after that merge. Do not start V1.0, new art production or implement fixes as Tester.

- Branch: `feature/production-character-lab`
- Exact candidate: `e23571efee8c96d283bf4a2c2f76344e4cef7627`
- Main baseline: `029915647a2eb513ce675f76816e5087f088eeca`
- Mechanical merge: `e676bc1761a4658e7403b4f67c4d64c401c08c3b`
- Pre-sync lab and review: `5208ce9aa7bf1e8c896a52ee3efdd2e16edb1b02`
- Read [candidate](reviews/integration-v09/CANDIDATE.md), [updated roadmap](PRODUCTION_ART_V2_ROADMAP.md), [canonical workflow](../REVIEW_HANDOFF.md). Documentation-only dispatch descendant may be tested after proving identical implementation.

## Required execution

1. Pin main and candidate in isolated checkouts (separate profile/save, cache, XDG paths). Use Godot 4.7.2.stable.official.ed1daf0bf and repository-pinned GUT. Run clean import, bootstrap/check.py including full manifest (29 suites / 77 scripts), negative controls, F00 and actual normal MVP launch for each. Record actual test totals, errors and logs; old 428 count is not the new gate.
2. New regressions: tests/scenarios/V03/test_arena_view_integration.gd (fresh actor before resolved event, multi-tick reversal gait distance, stale death anchor) and tests/integration/F03/test_clock_adapter.gd (300 tick real combat trace, 1x/2x/4x + pause). Run all four on candidate; reproduce three V03 negatives on unmodified main implementation with isolated test-only overlay, then show candidate pass. Do not silently change test or implementation.
3. Combat parity: real Warrior and Mage runs with identical seed/profile/commands, compare canonicalized tick snapshots (generation/attempt/ref, HP, positions, cooldown, targets, event ids/order/amount), rewards/XP/equipment/inventory/save outcomes. Exercise 1x/2x/4x, pause/resume, hitch/minimize, class switch, death/retry/leave/reload, canonical 30-wave fixture, Warden enrage/adds and farm; label forced fixtures, preserve existing mechanics. Use F03/F05/F06/F07/F15/DEMO1 and existing live entry. Separate baseline defect from new regression; no balance edits or fabricated successful progression. Capture actual normal-launch combat and enemy/boss footage where reachable.
4. Re-run four motion_v07 smokes and two equipment_v08 smokes; verify V0.8.1 body/attachments, both inherited weapon labs and controls. Main live PlayerRig intentionally remains active; preview library is not equipped in game. No need to regenerate identical 41-video gallery unless source/visual parity changes. Preserve prior evidence and record actual recapture/spot-check scope.
5. Windows RTX A1000 4GB target test and performance if available, otherwise NOT_RUN. Linux software rendered footage is not FPS proof.

Return exact SHA test logs, baseline-vs-candidate parity traces, regression results, normal-launch video, independent review and blocker/bug list to `docs/visual/reviews/integration-v09/`. Note which must-fix belongs to domain, composition or presentation and smallest reproduction. No implementation edits, no main merge, no version tag. Owner approves final reverse merge after all applicable criteria pass. Recheck main head before release.
