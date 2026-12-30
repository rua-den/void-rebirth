# VOID REBIRTH Idle production plan — documentation review receipt

**Disposition:** Review corrections completed; plan ready for the owner's decision, **not approved for execution**. Owner asked to review and push only. No development/QA agents, gameplay code, save migration, new art, branch merge or release were launched.

- Input planning HEAD: `2c1440a237f7a6960dd88655d26f01c9c94ab60a` on `plan/idle-design-reconciliation`.
- Runtime source reviewed: main `d1efb11b7027ab0c2419923d62dd0195958ae069` (W21.5 PR #52); original reconciliation base `e09f61e08dae916d637772bf44110391e223b644` (PR #51).
- [Reviewed plan](2026-12-30-idle-production-plan.md) and [canonical owner locks](../specs/2026-12-30-idle-design-reconciliation.md). Reviewed AGENTS, V101-D01–D87, master scope, continuous-loop rules, W12–W18 including W15/W17/W18, W21, reuse lock R01–R08 and enemy overhaul handoff. Checked actual files at the runtime SHA, not only those historical proposals.
- Meaning of severity below: risk **in the plan if implemented as previously worded**, not a claimed defect reproduced in shipped runtime.

## Findings and corrections

| Risk | Finding before review | Disposition in revised plan |
| --- | --- | --- |
| HIGH H1 — migration | V8 uses `SAVE_VERSION` both as latest schema and offline/Rift introduction threshold. `decode` would otherwise initialize clock/windows/Rift on a previously valid v8 read after merely bumping the constant; exact root/row validation and the accepted-version list also depend on it. | M2.2 proposes explicit next version at approval (v9 on current base), separate historical introduction threshold, v8 validation/duplicate-key protection, preserve nonempty offline windows, last grant and Rift pending/best. Old/new backups and exact binary/data pair rollback; never downgrade in place. |
| HIGH H2 — boundary transaction | `V101ProfileRuntime.pick_up_floor_loot` publishes in memory before disk; `MvpGame._run_loop_command` then checkpoints and separately reserves the next attempt. Also `_checkpoint("step_boundary")` may return OK at asynchronous write start. | M1.3a and M1.3b separate test/commit gates. Inject failure before admission checkpoint and after it but before reservation; no reroll/re-admission, no travel/next spawn before durable checkpoint. Hold auto continuation while async outcome is unresolved. Existing volatile floor semantics on cold crash retained. |
| HIGH H3 — four-hour cap | Both actual paths still use 28,800 seconds; existing GUT cases assert old 8h bounds and maximum-rate ×864. A cap-only fix would leave contradictory tests or bank an excess interval. | M1.1 names both files and required test cases, exact 14,399/14,400/14,401 raw amounts, max-rate ×432, full observed UTC high-water, one `offline|anchor` receipt, rollback and active/suspend guards. Fake-clock cap evidence is distinct from actual away/reopen/soak. |
| MED M1 — filter and ownership | Manual floor pickup intentionally bypasses filters per W21; current automatic path uses `AudioPrefs.pickup_rules` + `V101ProfileItems.matches_pickup`. The separate W16 economy filter can legitimately auto-salvage an opted-in duplicate Bronze drop. | New automatic death pickup uses existing eligibility only, no alteration of manual pickup or W16 policy. Scope by selected character/attempt/generation/floor ID, exact existing roll, 50 Pack / 24 shared item stash; no recovery mailbox. |
| MED M2 — measured read model | Tactics phase records decision and tick, but `MvpGame.get_read_model` exposes draft/counts in MENU, not the last decision or a full summary. Wallet/level differences and nominal hit values are not reliable earned counters. | Correct source claim in §2. M1.2/M3.1 use authoritative scoped events/receipts, actual applied damage, accepted actions, distinct live/offline and Rift payouts, explicit missing labels, bounded session counters surviving auto retry. No new combat/reward driver. |
| MED M3 — fair recommendation | Freshness wording allowed all samples to become invalid after each earned level/mastery increment or mixed provenance to masquerade as current. | M3.2 tags bounded measurement provenance as a proposal, retains five uninterrupted cycles, labels historical/unknown and measured coverage, no automatic travel, no change to existing offline XP-source validity or Director fallback. |
| MED M4 — executability and acceptance | Broad red/green bullets did not pin existing case names, new test names, focused runner invocations or clear M1 versus M2 boundary. | §4 provides named cases/suite IDs, exact red/green invocation using validated manifest selection, distinct M1.3a/b gates, M1 uses existing selected character only; owner gets roster/stash in M2. Preserve full canonical/required-case and four-shard controls. |
| MED M5 — performance / current main | Reduced load cannot be inferred from hidden drawing, fewer delivered ticks, software renderer or older stock art baseline. W21.5 has an actual compact Pack and skill-loadout transaction; PR #51 made 33 high-detail enemies default on. | M1.2/M4 match seed/speed/tick throughput/settings/art, including `enemy_clarity_v2` opt-outs, separate `enemy_motion` default off and player opt-in flags; preserve W21.5 code/UI. Keep old W18 hardware/soak gates and proposed throughput criterion distinct; physical-device/visual/technical status separate. |
| LOW L1 — finite starter entitlement | “Starter resale exploit” could be read as permission to block legitimate newly created Base gear transfers. | M2 tests duplicate/replayed grants; legitimate once-per-new-Base gear remains. Any actual balance concern requires owner direction rather than a new restriction. |

## Owner-lock coverage

All 15 explicit numbered locks remain unchanged in the canonical spec. Earlier groups 01–03 retain the five professions/resources, shared fixed-tick Idle core, existing manual skills/presets/custom rules and deferred Action/PvP. Rank I Lv80 and eight authored Areas remain the release ceiling; do not promote D30–D32 future Rank II/III into this plan.

| Lock | Required proof in reviewed plan |
| --- | --- |
| 04.1 | M2.1 five immediately available slots, four optional new Base rows from existing profile, sixth rejected; no auto-created roster. |
| 04.2 | M2.1 duplicate professions, independent gated promotion and identity-preserving rows. |
| 04.3 | M0/M2.1 one run owner, settle old earned events before switch, reject stale callbacks; M1 parity. |
| 04.4 | M0/M2.2 retain personal wallets/materials/Pack; shared item stash and explicit deposit/withdraw only. |
| 04.5 | M2.2 both currencies, atomic exact bounded debit-credit, replay/overflow/crash tests. |
| 05.1 | M1.1 both cap paths at 14,400s, existing reward channels/rates/clock/receipts. |
| 05.2 | M1.2 chosen speed preserved, equal-tick authority and no duplicate live/away time. |
| 05.3 | M1.2 dashboard fields and restore live rendering, actual presentation workload qualification. |
| 06.1 | M1.3a only death-triggered different-Area change; filters, capacity and original rolls; checkpoint before travel. |
| 06.2 | M1.3b optional stop default off, paid wave boundary/durable hold, warnings/loss stats and resume. |
| 07.1 | M3.1 concise actual result plus expanded AI/combat, no required interruption, bounded observation. |
| 08.1 | M3.1/M4 played Conquest, Farm, Rift and legal build comparison; no player Sandbox/Practice. |
| 09.1 | M3.2 per-character comparable measured medians by EXP/Gold/Cogs, manual choice only. |
| 10.1 | M4 exact W17 reward restriction, floor 1–10 = 45 Cogs + one T3 Silver, pending exact claim and legal starts. |
| 11.1 | M0 safety → M1 Farm/Simulation first → M2 roster/stash second → M3/M4. |

## Evidence, open gates and next action

Static review checked exact current owner/source functions `V101Offline.settle/stamp/record/best`, `farm_rates.quote`, `V101ProfileSaveCodec.decode/_validate_envelope/_validate_character`, `MvpGame._run_loop_command/_checkpoint/get_read_model`, `V101ProfileRuntime.pick_up_floor_loot/_commit_menu_update/select_character/rift_write`, `SimulationHost._emit_hit_event`, `TacticsPhase.run`, `AudioPrefs`, `LivePlayerRig._build_body_renderer` and `EnemyLayer.set_enemy_motion`. Existing test paths, names and focused manifest format checked against `tools/bootstrap/suites.json` and `check.py`. The quote arithmetic was checked in integer units only; no Godot process or tests were run.

Plan fixes are proposals for implementation, not new owner locks. Remaining choices deliberately awaiting owner approval: actual team, one integration branch and base when work starts, exact schema/migration packet (including whether recommendation metadata needs persisted fields), local setting/UI/projection details, and any tuning beyond the locked rules. Actual M0–M4 technical tests, live screenshots, fake-clock tests, data migration, Windows/A1000/iGPU benchmarks, device soaks and owner acceptance all **NOT_RUN for this review**. Existing main receipts remain historical; no new CI PASS or performance improvement claimed. If owner later approves execution, pin latest reviewed main and begin M0 only; do not start development from this receipt alone.
