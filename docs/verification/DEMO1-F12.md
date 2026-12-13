# DEMO1 and F12 verification

Phase branch: `feature/phase01-first-combat`. Authority: owner delegation 2026-12-13; rules from [DELEGATED-2026-12-13](../decisions/DELEGATED-2026-12-13.md) (DELEGATED, pending owner review). Toolchain: Godot 4.7.2.stable.official.ed1daf0bf, GUT 9.7.1, Windows 11.

## DEMO1 — first-combat debug play scene

Purpose: a launchable scene for the owner to watch idle combat before waves, loot and HUD exist. It completes F05-T04/F06-T04 debug presentation and the F06-T05 Warrior-vs-Mage comparison. The enemy stream is a **debug feeder**, not F07 waves; there is no EXP, loot or save yet.

Launch (from the repository root):

```
.tools\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://game/presentation/debug/first_combat/first_combat.tscn
```

Keys: `1` Warrior, `2` Mage (restart with that class), `R` retry (new attempt), `Space` pause/resume, `F` speed x1/x2/x4, `Esc` quit. The player eventually dies to the endless debug stream; that is expected at this stage.

| Field | Value |
|---|---|
| Verified head | `5ad7af4bf140175e906bdb8edaf9d3d45bd5c63d` (round 3; merge `4d2a6cd`) |
| Round 1 `b701e7a`/`da69a10` | Reviewer FAIL: tests did not prove death-stop, retry isolation or class switch |
| Round 2 `7a2f79b` | Reviewer FAIL: feeder-stop assertions vacuous (`accounting()` returns a copy) |
| Round 3 Tester | PASS: DEMO1 11/11; mutation (a) removing the death feeder-stop fails `test_no_spawning_after_player_death` (pending 8 != 0); mutation (b) skipping controller re-registration on retry fails two tests; rendered smoke exit 0 (`DEMO1_SMOKE class=warrior frames=300 tick=304 kills=1 dead=false max_dist=178.2`); check.py PASS |
| F06-T05 comparison (seed 20261213, 1200 ticks) | Warrior max abs position 178.2, mean hit distance 40.4; Mage max abs position 0.0, mean hit distance 141.3 |
| Round 3 Reviewer | PASS, no must-fix. Nits: hit-distance tally skips killing blows (both classes equally); `skip_spawn_pass()` not isolated by a test |

## F12 — EXP and leveling (pure domain)

| Field | Value |
|---|---|
| Base / verified head | `b701b0e` / `a2586351c92ea5b05cd0b87441ba2384280d9cd9` (round 1; merge `3a77e4b`) |
| Note | The developer was stopped after committing and sent no report; Tester and Reviewer treated every claim as unknown |
| Tester | PASS: thresholds 24/195/528/1088 (L1/L10/L19/L29), multi-level award with remainder, cap 30 discards surplus, ledger once per (character, attempt, spawn), wave scaling grunt 6/8/12, swarmer 3/4/6, brute 20/27/42 at w=1/10/29, boss 500, data equals D08/D10, Warrior L1->L5 payoff 220->300 HP / 18->30 attack via F02 with delta reconciliation, same-tick dead player rejected by combat state while the record keeps the level, HUD model; SUITE PASS |
| Reviewer | PASS, no must-fix. Nits: ledger grows within one endless-farm attempt (drop on attempt change), string key separator, boss wave-0 accepted, `from_dict` INF handling, two optional tests |
| Integration status | Not wired into combat yet (F15 composes EXP awards with kill events) |

## Shared fixes during integration

- `f119876`: `*.import text eol=lf`, because CRLF checkouts made every `--import` dirty the asset metadata.
- Manifest merges (`tools/bootstrap/suites.json`) are mechanical unions; the integrated `check.py` passed after each merge (`4d2a6cd`: suites F01-F06, F12, DEMO1).

## F10 — loot, entitlements and inventory (pure domain)

| Field | Value |
|---|---|
| Base / verified head | `b701b0e` / `9a3b7b422ba6354acfe1ea5fdbc048f5e0441fb5` (round 1; merge `45172d8`) |
| Note | Drafted by an interrupted developer; a second developer reviewed the draft against the decisions and committed it unchanged |
| Tester | PASS: items, tables (tier1 9, tier2 8, tier3 9, boss 3) and drop % (grunt 12, swarmer 6, brute 30) equal D08; every pick roll 1..total of every table checked with the real RNG; tier by wave 10/11/20/21/farm; starter drop (one draw, no drop roll); boss always from the boss table; full inventory rejects with `loot_rejected` and the RNG stream stays identical to a non-full run over 400 mixed deliveries; duplicate key draws nothing; new attempt re-grants; discard atomic; snapshot/restore round-trip; SUITE-F10 48/48 |
| Reviewer | PASS, no must-fix. Nits: roller should reject an empty table before drawing; `restore` accepts non-canonical id suffixes; more restore negative cases; the full-vs-roomy test depends on seed 123 (behaviour proven by the Tester's seed-independent probe); entitlement ledger grows within one endless-farm attempt |
| Integration status | Not wired into combat yet (F15 composes loot with kill events; F11 owns equipment) |

## F11 — equipment (pure domain) and the F02 max-HP rule change

| Field | Value |
|---|---|
| Base / verified head | `5053886` / `66a33b5299fd33b783b58f31eb883cec6f5840c0` (round 2; merge `1694c77`) |
| Decisions | Advisor addenda committed in `c9fa889` (DELEGATED, pending owner review): every max-HP change uses `hp = clamp(hp + delta, 1, new_max)` (an equip/unequip roundtrip no longer heals; replaces the D15-h decrease clause and changes F02); equipment saved as `{slot: {item_instance_id, template_id}}` with invalid entries dropped with a notice |
| Round 1 `409d60b` | Reviewer FAIL: restore accepted another character's item id; swap rollback untested. Round 1 also surfaced the two decision gaps above |
| Round 2 Tester | PASS: warden_edge attack 44, hollow_plate 385 HP / 8 defense, percent points add (402), all slots, level scaling, injured roundtrip neutral (120/220 -> 285/385 -> 120/220), floor 1 (100/385 -> 1/220 -> 166/385), swap = one delta, dead actor unchanged, failed actions leave state unchanged, swap with full inventory, discard guard, exact swap rollback, partial restore with notices, all suites PASS (F02 32/32 with the new rule) |
| Round 2 Reviewer | PASS, no must-fix. Nits: wrong-slot restore test not isolated from the uniqueness rule; id suffix accepts non-canonical integers (same as F10); doc-comment wrap |
| Integration status | Not wired into UI yet (F14 inventory panel, F13 save) |

## F07 — 30-wave conquest director with boss; DEMO1 now plays waves

| Field | Value |
|---|---|
| Base / verified head | `1694c77` / `772fe702850faf93d9cfe91b32e34888bc696813` (round 2; merge `fc780ba`, integrated check.py PASS) |
| Round 1 `1b1ae85` | Reviewer FAIL: a rejected spawn completed the wave (or hung the boss wave); scaled enemy stats not pinned by tests |
| Round 2 Tester | PASS at suite level: F07 + DEMO1 39/39, check.py PASS, rendered smoke exit 0. Run under a 12-minute limit before the hard stop: the Tester did not re-derive values or audit test strength itself; the Reviewer read the tests in both rounds |
| Round 2 Reviewer | PASS, no must-fix. Nits: after a failed spawn, later bypass-cap requests of the same pass can still be placed (failure path only); interleaved doc comments |
| Covered | 30 waves with boss at wave 30 (canonical headless run with a debug-strong player as scaffolding), wave composition and scaling, completion only with pending 0 / live 0 / player alive, intermission 120, failure and retry identity, single ConquestCompleted, boss enrage once with 4 adds, D04 farm cycles after conquest, spawn failure fails the run loudly |
| **Open gaps (not VERIFIED)** | D01 30% heal on wave completion not applied (no host heal API); D15-j enraged speed/interval not switched (no API); schedule shuffle uses a director-owned RNG seeded per attempt instead of the spawner stream (D11-d deviation); live enemies are not cleared on failure (D02) |
| DEMO1 change | Debug feeder replaced by the director. Overlay shows `Wave n/30`, intermission countdown, enrage message, `CONQUERED`, `FAILED - R retry`. R retries the same wave after a failure |
