# F02 and F03 verification — first-combat core

Phase branch: `feature/phase01-first-combat`. Authority: owner delegation 2026-12-13 ([DECISIONS.md](../DECISIONS.md)); rules from [DELEGATED-2026-12-13](../decisions/DELEGATED-2026-12-13.md) (status DELEGATED, pending owner review). Toolchain: Godot 4.7.2.stable.official.ed1daf0bf, GUT 9.7.1, Windows 11, headless. No RNG used by F02/F03.

## F02 — HP, stats, damage and death

| Field | Value |
|---|---|
| Base / verified head | `7ccf049` / `e7d4f31d527df83a0a4fa0fef62a6e10f6a071df` (round 1) |
| Merge | `1650280` |
| Contract | F01 core-v2 (HP fields int per D11-e); F02 API proposed as F02-v1 |
| Tester | PASS: F02-AC01..AC04, DATA-1 (every D08 number + wave scaling at w=1/10/29 recomputed independently), F01-REG 45/45, SUITE-F02 30/30, six controls |
| Reviewer | PASS, no must-fix. Nits: F12 must expect `actor_dead` for a same-tick level-up of a dead player; DeathEvent is a subset of the D11-c record; one unreachable defensive clamp |
| Developer choices accepted | stat change on dead actor rejected; negative inputs and level < 1 rejected; damage to a 0-HP actor with unconsumed death accepted with applied 0 |

## F03 — targeting, movement, attacks, simulation host

| Field | Value |
|---|---|
| Base / verified head | `e7d4f31` / `10abccf31ac9ccf37b9dfffb370a02e36b54572a` (round 2) |
| Merge | `c595346` |
| Round 1 (`ceaca38`) | Tester PASS; Reviewer FAIL: R1 phase-0 stat-change failures always reported `actor_dead`, cause swallowed; R2 per-generation hit keys and sequence map unbounded in endless farm |
| Round 2 Tester | PASS: F03-AC01..AC05 with independently derived fixtures (Warrior vs brute hits 0..320 step 40, reach 58 inclusive with EPS, leash 280, Mage reach 312, grunt chase hits 161/221/281), cadence independence through the adapter, D16 caps (5/10/20 steps), focus pause without catch-up, stop/restart invalidation; R1/R2/R5 fixes incl. a 24000-tick bounded-bookkeeping probe; SUITE-F01/F02/F03 PASS (58 F03 tests), six controls |
| Round 2 Reviewer | PASS, no must-fix. Nits: minimize/focus state machine has no automated test; O(n^2) pending scan; `stop()` drops `stepped` listeners, so composition must re-subscribe after each `start()` |

## Integrated regression

`python tools/bootstrap/check.py` on the phase branch after each merge: exit 0, `automation_verdict` PASS (after `2988ff3` art, `1650280` F02, `c595346` F03). `feature_verdict` BLOCKED is the checker's F00 rendered-AC04 placeholder, recorded separately in [F00-bootstrap.md](F00-bootstrap.md).

## Integration notes for later features

- Register phase-1 intent sources so they are order-independent; intents execute in ascending actor id.
- Re-subscribe to `SimulationHost.stepped` after every `start()`.
- Phase 5 (waves, rewards, spawns) is not in the host yet; F04 adds it.
