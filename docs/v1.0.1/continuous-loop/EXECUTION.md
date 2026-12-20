# Continuous Loop — Execution Plan (P0–P5)

Status: **planning document**, 2026-12-19. It turns the phases of [CONTINUOUS_LOOP_PLAN](../CONTINUOUS_LOOP_PLAN.md) into assignable work packages. Base for planning: `develop/v1.0.1` at `e3b6a22563342d90e61cc6dd326be8fd396ffb24`. Design detail lives in the sister files of this folder: `SKILLS_AND_WEAPONS.md` (professions, skill trees, weapon tiers, mastery evolution), `WORLD_AND_LOOT.md` (areas, archetypes, elites, loot, economy) and `LOOP_SYSTEMS.md` (Loop Director, bounties, milestones, codex, Rift, offline rewards). This file owns **who does what, in which order, on which paths, with which evidence**.

This plan grants no implementation authority by itself. Each phase starts only when the owner opens it; each work package (WP) follows [REVIEW_HANDOFF](../../REVIEW_HANDOFF.md) (develop → test → review → fix → pass at one SHA), [AGENTS.md](../../../AGENTS.md), the [reuse lock R01–R08](../REUSE_ARCHITECTURE_LOCK.md) and the role skills (`orchestrate`, `develop`, `verify`, `review`). No main merge, tag, release or art promotion comes from this plan. No new EXT ids are introduced here; EXT references point to the register in CONTINUOUS_LOOP_PLAN §8.

---

## 0. Conventions used in every work package

### 0.1 Fields

Each WP lists:

- **Goal** — one deliverable.
- **Role** — Developer (D), Tester (T), Reviewer (R), Artist (A), Integrator (I). Every WP that changes code gets its own T and R at the same head SHA; they are not repeated in each entry.
- **Owned paths** — the allowlist. Paths marked *(new)* do not exist at `e3b6a22` and are proposed here; the Orchestrator freezes them in the assignment.
- **Serialized shared files** — files that only one writer may hold at a time (see §3.2). A WP that needs one gets a time-boxed lease from the Integrator.
- **Depends on** — WP ids that must be VERIFIED (not merely DONE) first.
- **Tests** — new GUT files and the suite id they register under. Suite registration in `tools/bootstrap/suites.json` is always done by the Integrator, never by the developer WP.
- **Acceptance** — criteria the Tester reports PASS/FAIL/BLOCKED/NOT_RUN one by one.
- **Size** — S (≤1 day of agent work, ≤300 changed lines), M (≤3 days, ≤900 lines), L (larger; must be split before dispatch unless stated).

### 0.2 Branch and worktree policy (AGENTS.md)

- Integration branch for every phase: `develop/v1.0.1`. Record the full starting SHA when the phase opens.
- Developer work happens in a **detached local worktree** created by `python .claude/skills/orchestrate/scripts/worktree.py dev <WP-id> <base-sha>`; check and review worktrees with `check` / `review` at the candidate head.
- A **temporary remote branch** is created only when the WP needs CI or a hand-off between machines. Naming: `task/<wp-id-lowercase>` (e.g. `task/p1-wp03`). Every such branch records in its first commit message: owner (the Orchestrator of the phase), base SHA, retirement condition = "retire after the WP head is INTEGRATED into develop/v1.0.1 and the evidence archive holds its CI artifacts", per the [recovery guide](../../maintenance/RECOVERY_GUIDE.md).
- One branch per WP across develop, test, review and fix rounds. Retries, screenshots, test runs and review comments never get their own branch.
- Evidence lives outside the repository in an evidence directory keyed by SHA: `<evidence-root>/build-<full-sha>/<WP-id>/` (the owner archive layout from FINAL_STATUS), or in CI artifacts.
- No automatic branch cleanup or force removal.

### 0.3 Canonical commands

- Full gate: `python tools/bootstrap/check.py --output <new-evidence-dir>` (exit 0 required; control probes must fail on purpose).
- Focused suite run during development: `python tools/bootstrap/check.py --suites <temp-manifest.json> --output <dir>` with a temporary manifest outside the repo that lists only the WP's suites.
- Rendered smoke on Windows: `python tools/bootstrap/check.py --rendered --output <dir>`, followed by human observation.
- Engine: pinned Godot 4.8 Standard + GUT 9.7.1 from `tools/bootstrap/toolchain.json`, installed with `python tools/bootstrap/setup.py --engine`.
- Report counts as in w2-progress: suites, GUT cases passed/total, real commands exit 0, control commands failing on purpose.

### 0.4 Test placement

- Pure domain logic: `tests/unit/<SUITE>/test_*.gd`.
- Composition, save, reward and controller paths: `tests/integration/<SUITE>/test_*.gd`.
- Rendered or scene checks: `tests/scenarios/<SUITE>/`.
- New suite ids use the prefix `V101_LOOP_` so they never collide with W1/W2 ids.
- Existing W2 suites (`V101_W2_*`) stay registered and must keep passing; an intentionally superseded oracle is changed only in the WP that owns the decision, with the EXT or V101-D reference in the test comment.

---

## 1. Phase P0 — W2 close-out

### 1.1 Goal

Close W2 on one exact SHA: every W2 Definition-of-Done gate PASS except the physical iGPU device gate (reported by Milo or NOT_RUN), plus three small engagement prerequisites that W2 playtests showed are missing (auto weapon skill, attribute coefficients, frame spikes).

### 1.2 Entry criteria

- Owner opens P0.
- `develop/v1.0.1` head recorded; canonical `check.py` exit 0 on that head (current reference: `f8c0954`, 56 suites, 1,331/1,331).
- W2 DoD table in `docs/wiki/w2-progress.md` is the baseline list of open gates (6, 7, 9, 10, 11).

### 1.3 Work packages

**P0-WP01 — Attribute coefficients and family scaling (EXT-06)**
- Role: D.
- Owned paths: `game/domain/stats/modifiers/attribute_scaling_rule.gd`, `game/domain/stats/base/fixture_stat_tables.gd`, `game/domain/stats/base/class_stat_profile.gd`, `game/content/classes/v1_roster.gd` (Base growth row only), `tests/unit/V101_LOOP_STATS/` *(new)*.
- Serialized: none (stats domain is not shared with other P0 lanes).
- Depends on: —.
- Tests (suite `V101_LOOP_STATS`):
  - `test_attribute_coefficients.gd` — STR +2 PATK, AGI +40 bps Attack Speed only, VIT +12 HP / +1 PDEF, INT +2 MATK / +1 MDEF; integer results; no change to Cast Speed, CDR or Projectile Speed from AGI (D28).
  - `test_family_scaling.gd` — Sword/Gloves STR, Dagger/Slingshot AGI, Wand INT add +1 ATK on their channel per point; swapping family recomputes once at the commit boundary.
  - `test_attack_speed_clamp.gd` — total Attack Speed clamps at +100%.
  - `test_base_growth.gd` — +8 HP, +1 PATK, +1 MATK per Base level; Lv1 equals the W2 baseline exactly.
- Acceptance: all four files pass; `V101_W1_STATS`, `V101_W2_EFFECTIVE_PRIMARY`, `V101_W2_PRE_DEFENSE_MATH` unchanged and green; one integration check shows a real allocated point changes authoritative damage (not only HUD).
- Size: M.

**P0-WP02 — Smart auto weapon skill (EXT-02)**
- Role: D.
- Owned paths: `game/controllers/idle/idle_player_source_factory.gd`, `game/controllers/idle/auto_skill_policy.gd` *(new)*, `game/presentation/hud/skill_button.gd` (toggle only), `tests/unit/V101_LOOP_AUTOSKILL/` *(new)*, `tests/integration/V101_LOOP_AUTOSKILL/` *(new)*.
- Serialized: `game/application/simulation/intent_source.gd` (read-only; no edit expected — if an edit is needed the WP stops and asks for a lease).
- Depends on: —.
- Tests (suite `V101_LOOP_AUTOSKILL`):
  - `test_auto_skill_policy.gd` — per family: cast only when off cooldown and a valid target is inside the active's range; Slingshot/Dagger skip targets below one normal hit of HP; Wand prefers boss.
  - `test_auto_skill_intents.gd` — the policy only emits intents; simulation rejects illegal ones with the existing `intent_rejection.gd` reasons; no direct effect call.
  - `test_auto_skill_manual_parity.gd` — manual Q/click and auto produce identical authoritative traces for the same accepted tick.
  - `test_auto_skill_toggle_persist.gd` — toggle state survives save/reopen (needs the P0 schema bump, §8).
- Acceptance: tests pass; `V101_W2_CADENCE_MATRIX` still identical at 1×–4× and across render cadences with auto ON and OFF.
- Size: M.

**P0-WP03 — Reward batching per step (frame spikes, part 1)**
- Role: D.
- Owned paths: `game/application/composition/v101_w2_reward_composer.gd`, `game/application/composition/v101_conquest_rewards.gd`, `game/application/composition/v101_w2_mastery_reward_credit.gd`, `tests/integration/V101_LOOP_PERF/` *(new)*.
- Serialized: `game/application/composition/mvp_game.gd` (lease from Integrator for the call-site change only).
- Depends on: —.
- Tests (suite `V101_LOOP_PERF`):
  - `test_reward_batch_equivalence.gd` — N kills in one step produce exactly the same wallet, items, mastery and XP x100 as the pre-change per-kill path (golden trace from `V101_W2_ORDINARY_REWARD_PIPELINE`).
  - `test_reward_batch_idempotent.gd` — replaying a step's receipts cannot double-grant; entitlement ledger unchanged.
- Acceptance: equivalence holds on 3 seeds; existing reward suites green; profiler capture shows per-kill reward work no longer appears as a frame spike (evidence §9).
- Size: M.

**P0-WP04 — Off-frame wave-boundary save (frame spikes, part 2)**
- Role: D.
- Owned paths: `game/persistence/profile_save_store.gd`, `game/persistence/save_snapshot.gd`, `tests/integration/V101_LOOP_PERF/test_async_checkpoint.gd`, `tests/integration/V101_LOOP_PERF/test_async_checkpoint_faults.gd`.
- Serialized: save codec (`v101_profile_save_codec.gd`) — read only; `mvp_game.gd` call site via Integrator lease after WP03 releases it.
- Depends on: P0-WP03 (lease order on `mvp_game.gd`).
- Design: snapshot on the boundary step (cheap, immutable), serialize + write on a worker, commit by the existing temp→primary rename; a newer checkpoint supersedes an unfinished older one; game exit waits for the pending write.
- Tests:
  - `test_async_checkpoint.gd` — the snapshot is taken at the boundary tick; later mutation does not leak into it; final file bytes equal the synchronous path.
  - `test_async_checkpoint_faults.gd` — inject failure at each existing `_interrupt` point (`after_temp_to_primary` etc.); reopen yields either the previous or the new checkpoint, never a mix, never duplicated items or wallet.
- Acceptance: tests pass; `V101_W1_PERSISTENCE`, `V101_W2_WALLET`, `V101_W2_PACK_SALVAGE` green; cold-reopen fixture still identical.
- Size: M.

**P0-WP05 — Persistent wallet HUD and Pack-safe FPS readout**
- Role: D (+A only if an icon file is added; placeholder icon ids are allowed).
- Owned paths: `game/presentation/hud/combat_hud.gd`, `game/presentation/hud/toast_strip.gd`, `game/presentation/ui/icons/` (ids only), `tests/scenarios/V101_LOOP_HUD/` *(new)*.
- Serialized: none.
- Depends on: —.
- Tests (suite `V101_LOOP_HUD`): `test_wallet_counter.gd` — counter reads the committed wallet read model and updates after the reward commit only; `test_fps_not_occluded.gd` — FPS label stays visible with the Pack popup open.
- Acceptance: tests pass; real Godot capture at 1080p and 720p (§9.3).
- Size: S.

**P0-WP06 — Rank I panel string consistency**
- Role: D.
- Owned paths: `game/presentation/mvp/rank_progression/`.
- Depends on: —.
- Tests: extend `tests/integration/V101_W2_BASE/test_v101_rank_progression_menu.gd` assertions for the final English labels (the WP owns this file for the duration).
- Acceptance: no mixed-language labels in the Rank I flow; capture of each panel state.
- Size: S.

**P0-WP07 — Schema bump v2→v3 (settings for auto skill)**
- Role: D (persistence custodian).
- Owned paths: `game/persistence/v101_profile_save_codec.gd`, `game/persistence/profile_save_store.gd` (version routing only, after WP04 is integrated), `tests/integration/V101_LOOP_SAVE/` *(new)*.
- Serialized: save codec (exclusive for the whole WP).
- Depends on: P0-WP04 INTEGRATED.
- Tests (suite `V101_LOOP_SAVE`): `test_v3_default_on_missing.gd`, `test_v3_rejects_unknown.gd`, `test_v2_to_v3_reopen.gd` (a real W2 v2 file reopens with `auto_skill=true` default, rolls and wallet byte-identical), `test_v3_fault_injection.gd`.
- Acceptance: §8 rules; V1 files untouched and ignored (D37).
- Size: S.

**P0-WP08 — Windows cold reopen (DoD gate 6)**
- Role: T (on a Windows export).
- Owned paths: none (evidence only).
- Depends on: P0-WP04, P0-WP07 INTEGRATED; an exact Win64 export from `tools/release/build_windows.py` at the candidate SHA.
- Procedure: fresh QA namespace → play to first Pack item, Silver item and wallet > 0 → kill process during the wave-boundary write (task kill) → relaunch → compare item ids, rolls, wallet, reserve, frontier with the pre-kill read model dump. Repeat with a clean exit.
- Acceptance: identical state or the previous checkpoint; no duplicate grant; report exact export hash.
- Size: S.

**P0-WP09 — Organic Lv.30 + Warden promotion run (DoD gate 7)**
- Role: T.
- Depends on: P0-WP01..WP05 INTEGRATED (auto skill and coefficients change pacing, so measure after them).
- Procedure: the measurement contract of `W2_ORGANIC_XP_PACING.md` §"Future measurement contract", at 1×, fresh Base, no edited files. Run to Lv.30 or stop at 4 h and report "> 4 h, below Lv.30".
- Note: with only Area 01 the D39 target is not expected to be met; P0 records the number, P1 fixes the route. The gate is **real Lv.30 + durable Warden + Rank I commit + reopen**, not the time.
- Acceptance: capture rows per §9.2; Rank I commit and reopen observed.
- Size: M (wall time).

**P0-WP10 — Stage-gate review (DoD gate 9) and captures (gate 10)**
- Role: R (independent, fresh context) + T for captures.
- Depends on: all P0 WPs INTEGRATED on one SHA.
- Acceptance: canonical `check.py` exit 0 on that SHA; reviewer GO/HOLD with findings classified; captures of Rank I choice and full-Pack state added under `docs/wiki/media/<sha>/` by the wiki owner.
- Size: S.

### 1.4 Dependency graph and critical path

```mermaid
flowchart LR
  WP01[P0-WP01 coefficients] --> WP09
  WP02[P0-WP02 auto skill] --> WP07
  WP03[P0-WP03 reward batch] --> WP04[P0-WP04 async save]
  WP04 --> WP07[P0-WP07 schema v3]
  WP07 --> WP08[P0-WP08 Windows cold reopen]
  WP05[P0-WP05 HUD] --> WP09[P0-WP09 organic Lv30]
  WP02 --> WP09
  WP03 --> WP09
  WP06[P0-WP06 strings] --> WP10
  WP08 --> WP10[P0-WP10 review + captures]
  WP09 --> WP10
```

Critical path: WP03 → WP04 → WP07 → WP08 → WP10 (save chain), in parallel with WP09's wall time. WP09 is the longest single item (up to 4 h of real play plus setup).

---

## 2. Phase P1 — Base loop continuity (W2.5)

### 2.1 Goal

A fresh Base character plays from Lv.1 to Lv.30 through Areas 01–03 with no dead end, sees elites, bounties and milestones, and reaches Lv.30 in 2–3 h at 1× in a measured run (D39).

### 2.2 Entry criteria

- P0 INTEGRATED and reviewed GO.
- Owner decision recorded on **EXT-05** (Foundation Boss move). If not confirmed, P1 runs with the Warden as Foundation Boss and P1-WP06 is skipped.
- `WORLD_AND_LOOT.md` and `LOOP_SYSTEMS.md` content tables frozen for Areas 02–03, Spitter, Shieldbearer, elites and bounty templates.

### 2.3 Work packages

**P1-WP01 — Area content contract and Area 02/03 rows**
- Role: D (content custodian).
- Owned paths: `game/content/areas/arena_definition.gd`, `game/content/areas/area_catalog.gd` *(new)*, `game/content/waves/wave_fixture.gd`, `game/content/world/`, `tests/unit/V101_LOOP_AREAS/` *(new)*.
- Depends on: P0 done.
- Tests (suite `V101_LOOP_AREAS`): `test_area_catalog_ids.gd` (stable ids area_01..area_08 reserved, 01–03 populated), `test_area_wave_rows.gd` (20 waves + boss for 02/03, Area 01 rows byte-identical), `test_area_xp_multiplier_field.gd` (×1.0/×1.8/×3.0 stored as bps 10000/18000/30000).
- Acceptance: Area 01 traces unchanged (`V101_W2_CADENCE_MATRIX` golden); all ids validated at load.
- Size: M.

**P1-WP02 — Shared primitive `actor_facing`**
- Role: D.
- Owned paths: `game/domain/combat/movement/actor_facing.gd` *(new)*, `tests/unit/V101_LOOP_PRIMITIVES/test_actor_facing.gd`.
- Serialized: `game/application/simulation/simulation_host.gd`, `game/domain/combat/actions/combatant.gd` (Integrator lease; one field + one update call).
- Tests: facing derived from the last accepted movement or attack heading; unchanged while idle; deterministic across render cadences; never read by presentation as authority.
- Acceptance: no existing trace changes (facing is new state, read by nobody yet).
- Size: S.

**P1-WP03 — Shared primitives `frontal_damage_reduction` (N11) and `hold_range` (N12)**
- Role: D.
- Owned paths: `game/domain/combat/health/frontal_damage_reduction.gd` *(new)*, `game/domain/combat/movement/hold_range.gd` *(new)*, `tests/unit/V101_LOOP_PRIMITIVES/`.
- Serialized: `game/domain/combat/actions/action_damage_math.gd` (lease; one hook point, applied once after DEF, before the minimum-one rule); movement hook in `simulation_host.gd` (Integrator lease).
- Depends on: P1-WP02.
- Tests: `test_frontal_reduction.gd` (arc edge inclusive/exclusive, attacker behind = no reduction, projectile uses flight heading), `test_hold_range.gd` (keeps the distance band, respects arena bounds and leash, skips the tick when no legal retreat point exists, deterministic).
- Acceptance: R02 reuse review: no per-archetype branch.
- Size: M.

**P1-WP03b — Shared primitives area impact with telegraph (N1) and ground zone (N6)**
- Role: D.
- Owned paths: `game/domain/combat/actions/impact_shape.gd` *(new)*, `game/domain/combat/actions/ground_zone.gd` *(new)*, `tests/unit/V101_LOOP_PRIMITIVES/`.
- Serialized: `action_damage_math.gd` and `simulation_host.gd` (same leases as WP03, taken in sequence, never together).
- Depends on: P1-WP02 (cone uses facing).
- Tests: `test_impact_shape.gd` (circle/cone/line/ring membership at edges, `max_targets`, stable order distance then actor id), `test_telegraph.gd` (warning published before impact, impact tick fixed, minimum telegraph from WORLD_AND_LOOT EXT-46), `test_ground_zone.gd` (pulse every K ticks, lifetime bounded, no double hit per pulse).
- Acceptance: needed by Mire Matron, Quarry Colossus and every later boss; one data-only variant proof (R02).
- Size: L.

`heal_allies_in_radius` moves to P2 with the N10 heal primitive (first used by Totem in Area 05). Canonical primitive list: SKILLS_AND_WEAPONS.md N1–N13.

**P1-WP04 — Spitter and Shieldbearer archetypes (data only)**
- Role: D.
- Owned paths: `game/controllers/enemies/`, `game/content/definitions/` (enemy rows), `tests/integration/V101_LOOP_ARCHETYPES/` *(new)*.
- Depends on: P1-WP01, P1-WP03.
- Tests: `test_spitter_projectile.gd` (uses existing projectile flight; first contact), `test_shieldbearer_front.gd` (uses frontal reduction), `test_archetype_no_engine.gd` (static check: no new class extends the combat engine; behavior is a composition record).
- Size: M.

**P1-WP05 — Area unlock, return and target farming**
- Role: D.
- Owned paths: `game/application/world/world_selection_service.gd`, `game/domain/progression/world/world_progression_state.gd`, `game/application/farm/farm_entry_policy.gd`, `tests/integration/V101_LOOP_AREAS/`.
- Serialized: save codec (fields land in the P1 schema WP, see P1-WP11).
- Depends on: P1-WP01.
- Tests: `test_area_unlock_gate.gd` (boss clear AND level ≥ band start), `test_area_return.gd` (prior areas selectable, farm per area), `test_area_progress_reopen.gd`.
- Size: M.

**P1-WP06 — Foundation Boss move to Area 03 (EXT-05, owner confirm)**
- Role: D.
- Owned paths: `game/domain/progression/attributes/v101_first_advancement.gd`, `tests/integration/V101_W2_BASE/test_w2_reward_rank1_f5.gd` (oracle update with an `EXT-05` comment), `tests/integration/V101_LOOP_AREAS/test_foundation_area03.gd`.
- **Gate: owner confirmation of EXT-05 must be recorded in the assignment before READY.** Without it this WP is BLOCKED and skipped.
- Tests: Lv.30 + Quarry Colossus clear → promotion allowed; Lv.30 + Warden only on a new save → not allowed; a save that already holds a durable Warden Foundation clear keeps its credit.
- Size: S.

**P1-WP07 — Loop Director (EXT-01)**
- Role: D.
- Owned paths: `game/application/loop/loop_director.gd` *(new)*, `game/application/loop/loop_director_state.gd` *(new)*, `tests/unit/V101_LOOP_DIRECTOR/` *(new)*, `tests/integration/V101_LOOP_DIRECTOR/` *(new)*.
- Serialized: `game/application/conquest/conquest_director.gd` (read only), `mvp_game.gd` (Integrator lease for wiring).
- Depends on: P1-WP05.
- Tests: `test_director_state_table.gd` (every state × event has exactly one next state), `test_director_retry_fallback.gd` (2 retries then fallback to best cleared area farm), `test_director_auto_advance.gd` (ON/OFF), `test_director_reopen.gd`, `test_director_no_idle_state.gd` (soak: 500 simulated outcomes, never a state without a scheduled next action).
- Size: L → split: WP07a state machine (pure), WP07b wiring.

**P1-WP08 — Elites (EXT-11)**
- Role: D.
- Owned paths: `game/application/spawning/elite_promotion.gd` *(new)*, `game/content/definitions/elite_affixes.gd` *(new)*, `tests/unit/V101_LOOP_ELITES/` *(new)*.
- Serialized: `game/application/spawning/spawn_service.gd` (lease; one promotion hook), loot outer-gate table (read only, reward multiplier applied in composer via lease).
- Depends on: P1-WP04.
- Tests: `test_elite_rate.gd` (1% per ordinary enemy on its own RNG stream; 10,000 spawns within binomial 99% bounds), `test_elite_stream_isolation.gd` (combat and loot streams unchanged when elites toggle), `test_elite_rewards.gd` (×3 XP, gate 100%, Silver weight ×2, gold ×3, one entitlement), `test_elite_affixes.gd` (Hasted/Armored/Vampiric/Volatile use shared effects only).
- Size: M.

**P1-WP09 — Bounty Board (EXT-15)**
- Role: D.
- Owned paths: `game/domain/bounties/` *(new)*, `game/application/bounties/bounty_service.gd` *(new)*, `game/presentation/screens/menu/` (bounty panel only), `tests/unit/V101_LOOP_BOUNTY/`, `tests/integration/V101_LOOP_BOUNTY/` *(new)*.
- Depends on: P1-WP07 (auto-claim hook), P1-WP11 (schema).
- Tests: `test_bounty_progress_receipts.gd` (only authoritative kill receipts and committed transactions count), `test_bounty_claim_once.gd`, `test_bounty_replace.gd`, `test_bounty_reroll_cost.gd`, `test_milestone_chest_queue.gd` (max 5, full Pack keeps the chest queued, never lost).
- Size: M.

**P1-WP10 — Milestones, base set (EXT-16)**
- Role: D.
- Owned paths: `game/domain/milestones/` *(new)*, `tests/unit/V101_LOOP_MILESTONES/` *(new)*.
- Depends on: P1-WP11.
- Tests: stable ids, once per character, granted from committed events only, reopen preserves.
- Size: S.

**P1-WP11 — Schema v3→v4 (areas, director, bounties, milestones)**
- Role: D (persistence custodian, exclusive codec lease).
- Owned paths: `game/persistence/v101_profile_save_codec.gd`, `game/persistence/profile_save_store.gd`, `tests/integration/V101_LOOP_SAVE/`.
- Depends on: P1-WP05 and P1-WP07a field lists frozen.
- Tests: default-on-missing for each new block; v3 file reopens unchanged; fault injection at every write step; unknown v5 rejected with recoverable diagnostic.
- Size: M.

**P1-WP12 — Next-goal HUD**
- Role: D.
- Owned paths: `game/presentation/hud/progress_track.gd`, `game/presentation/hud/next_goal_banner.gd` *(new)*.
- Depends on: P1-WP09, P1-WP10.
- Tests: `tests/scenarios/V101_LOOP_HUD/test_next_goal.gd` — shows the nearest of next level / mastery / bounty / area gate from read models only.
- Size: S.

**P1-WP13 — Organic pacing run Start→Lv.30 (D39 gate)**
- Role: T.
- Depends on: all P1 WPs INTEGRATED.
- Procedure: §9.2 capture rows; fresh 1×; foreground; real stopwatch from Start Run accepted to first Lv.30; record kills/s per area band from `[PERF_WORK]`/trace receipts.
- Acceptance: 2–3 h → PASS; otherwise FAIL with measured kills/s per band and a retune proposal touching area XP multipliers only (CONTINUOUS_LOOP_PLAN §4.4).
- Size: M (wall time).

### 2.4 Dependency graph and critical path

```mermaid
flowchart LR
  A1[WP01 area rows] --> A4[WP04 archetypes]
  A2[WP02 facing] --> A3[WP03 frontal + hold range] --> A4
  A2 --> A3b[WP03b area impact + ground zone] --> A4
  A1 --> A5[WP05 unlock/return] --> A7[WP07 Director]
  A5 --> A11[WP11 schema v4]
  A7 --> A11
  A4 --> A8[WP08 elites]
  A11 --> A9[WP09 bounties]
  A7 --> A9
  A11 --> A10[WP10 milestones]
  A9 --> A12[WP12 next-goal HUD]
  A10 --> A12
  A6[WP06 Foundation move, owner confirm] --> A13
  A8 --> A13[WP13 organic Lv30 run]
  A12 --> A13
```

Critical path: WP01 → WP05 → WP07 → WP11 → WP09 → WP12 → WP13.

---

## 3. Parallel lanes and one-writer schedule

### 3.1 Lanes

At most five role agents run at once (REVIEW_HANDOFF). Lanes per phase:

| Phase | Lane A (domain) | Lane B (application) | Lane C (persistence) | Lane D (presentation) | Lane E (test/evidence) |
|---|---|---|---|---|---|
| P0 | WP01 stats | WP02 auto skill, WP03 rewards | WP04, WP07 | WP05, WP06 | WP08, WP09, WP10 |
| P1 | WP02, WP03, WP04, WP08 | WP05, WP07, WP09 | WP11 | WP12 | WP13 |
| P2 | resources, skill data, families | skill learn/slot, tactics | schema v5 | skill tree UI, class select | balance sim, Lv.50 runs |
| P3 | areas 06–08, loot | enhancement, merchant | schema v6 | codex, merchant UI | Lv.80 sim, band samples |
| P4 | Rift rows | offline rewards | schema v7 | away panel | clock tamper, Rift runs |

Developers in lane A and lane B never share a path; when one needs the other's file it waits for that WP to be INTEGRATED.

### 3.2 Serialized shared files (one writer at a time)

| File | Custodian | Rule |
|---|---|---|
| `game/application/simulation/simulation_host.gd` | Integrator | Lease ≤ one WP; change must be one hook, reviewed for determinism |
| `game/domain/combat/actions/combatant.gd` (ActorCombatState data) | Integrator | Same |
| `game/domain/combat/actions/action_damage_math.gd` | Combat custodian | Hook points only; every change reruns `V101_W2_PRE_DEFENSE_MATH` |
| `game/application/composition/mvp_game.gd` (MvpGame) | Integrator | Call-site wiring only; feature logic lives in its own module |
| `game/persistence/v101_profile_save_codec.gd`, `profile_save_store.gd`, `v101_item_wire_codec.gd` | Persistence custodian | One schema WP per phase (§4); nobody else edits |
| `tools/bootstrap/suites.json` | Integrator | Registers verified suites after INTEGRATED |
| `project.godot`, CI workflow, `tools/bootstrap/*` | F00 owner | Separate serialized assignment |
| Content tables (`game/content/**`) for balance numbers | Content custodian per phase | Tuning WPs get a narrow temporary ownership transfer |
| `docs/wiki/**` | Wiki owner | Updated after INTEGRATED, pinned to the SHA |

### 3.3 Lease protocol

1. WP assignment names the shared file and the exact function(s) to touch.
2. Integrator grants the lease and records `lease: <file> → <WP-id> @ <base-sha>` in the phase status.
3. The WP's diff to that file is reviewed first; on INTEGRATED the lease is released.
4. A second WP needing the same file rebases on the integrated SHA before starting.

---

## 4. Phase P2 — Rank I core (W3a)

### 4.1 Goal

Five professions are playable from Lv.30 to Lv.50 in a normal launch: class growth, resource, skill tree (see `SKILLS_AND_WEAPONS.md`), two class-active slots, ten new weapon families, tactics and auto class skills, Areas 04–05.

### 4.2 Entry criteria

- P1 INTEGRATED, GO, and P1-WP13 PASS or an accepted retune.
- `SKILLS_AND_WEAPONS.md` frozen: tree shape, node ids, ranks, SP costs, resource numbers, family normal/active/passive values, tier mapping, mastery evolution stages.
- Owner opens W3 (AGENTS.md: W3 needs separate authorization).

### 4.3 Work packages

**P2-WP01 — Resource primitive and action costs (EXT-07)**
- D. Owned: `game/domain/combat/resources/` *(new)*, `game/domain/combat/actions/action_def.gd` (cost field; combat custodian lease), `tests/unit/V101_LOOP_RESOURCE/` *(new)*.
- Tests: `test_resource_regen.gd` (per-class regen per tick at 60 Hz, cap 100, integer x100 units), `test_resource_generation.gd` (hit dealt/taken, kill, combo window, from-behind via `actor_facing`), `test_resource_cost_reject.gd` (insufficient resource rejects intent, no partial spend), `test_resource_cancel_refund.gd` (cancel policy per D29 explicit).
- Size: M.

**P2-WP01b — Remaining shared primitives N2, N4, N5, N8, N9, N10, N13 (one sub-slice each)**
- D, one writer per sub-slice, in this order: N2 typed status → N10 heal (incl. `heal_allies_in_radius`) → N13 on-death spawn → N4 displacement incl. knockback → N5 pierce/chain → N8 conditional modifier → N9 action counter. Owned: `game/domain/combat/effects/` *(new)*, `game/domain/combat/movement/` (N4), `tests/unit/V101_LOOP_PRIMITIVES/`.
- Serialized: `action_damage_math.gd`, `simulation_host.gd`, spawn service (N13) under the combat custodian lease, one sub-slice at a time.
- Tests per sub-slice: deterministic fixture across render cadences, boss immunity rules (Stun immune, half Slow), no revive through heal, spawn once per death, displacement endpoint respects body collision, counter reset on family swap, plus one R02 data-only variant.
- Gate: P2-WP04 (Warrior) needs N2, N4 and N8; P2-WP10 needs N10 and N13. Drop N4 blink or N6 variants first if schedule slips (SKILLS_AND_WEAPONS risk K2).
- Size: L (7 × S/M).

**P2-WP02 — Class profiles and growth**
- D. Owned: `game/content/classes/warrior/`, `.../archer/` *(new)*, `.../wizard/` *(new; the V1 `mage` folder stays as historical)*, `.../brawler/` *(new)*, `.../assassin/` *(new)*, `game/content/classes/v101_class_catalog.gd` *(new)*.
- Tests: `tests/unit/V101_LOOP_CLASSES/test_class_catalog.gd` (5 classes, frozen ids, 3 families each, growth rows), `test_rank1_growth.gd`.
- Size: M.

**P2-WP03 — Skill data model, learn and slot transactions (EXT-08)**
- D. Owned: `game/domain/skills/` *(new)*, `game/application/skills/skill_loadout_transaction.gd` *(new)*, `tests/unit/V101_LOOP_SKILLS/`, `tests/integration/V101_LOOP_SKILLS/` *(new)*.
- Depends on: P2-WP01, P2-WP02.
- Tests: `test_skill_point_ledger.gd` (+1 per level from Lv.31, +1 per first Rank I boss, reserve release grants none), `test_skill_learn_costs.gd` (learn 1, ranks 1/2/2/3), `test_skill_book_gate.gd`, `test_skill_slot_transaction.gd` (2 class slots + weapon slot; out of battle or safe boundary only; invalid → no mutation), `test_skill_data_variant.gd` (a data-only skill variant needs no code, R-lock).
- Size: L → split: WP03a ledger + costs, WP03b slot transaction.

**P2-WP04 — Warrior vertical slice**
- D (+A for placeholder cues). Owned: Warrior skill content, Saber and Hammer family content in `game/content/definitions/` (paths frozen in assignment), `tests/integration/V101_LOOP_WARRIOR/` *(new)*.
- Depends on: P2-WP03.
- Tests: every Warrior node casts through the shared action path; Saber cleave target cap; Hammer stun ≤0.5 s, boss immune; Whirl/Earthsplitter traces deterministic.
- Gate: independent review of R01–R08 compliance **before** P2-WP05 starts.
- Size: L (single slice by design; the template for the others).

**P2-WP05..WP08 — Archer, Wizard, Brawler, Assassin slices**
- One developer per profession, in parallel, each owning only its class folder and its two family content files plus its own suite (`V101_LOOP_ARCHER`, `..._WIZARD`, `..._BRAWLER`, `..._ASSASSIN`).
- Depends on: P2-WP04 GO.
- Any new primitive found necessary → stop, write a design note, separate WP.
- Size: L each.

**P2-WP09 — Tactics rules engine (EXT-09)**
- D. Owned: `game/controllers/idle/tactics/` *(new)*, `tests/unit/V101_LOOP_TACTICS/` *(new)*.
- Depends on: P2-WP03.
- Tests: first-match rule order, fallback to default AI, query-only (no mutation), max 6 rules, every condition/action pair, presets Aggressive/Balanced/Defensive movement distances.
- Size: M.

**P2-WP10 — Areas 04–05 and Splitter/Totem**
- D. Owned: area rows 04–05, archetype rows; uses `heal_allies_in_radius`.
- Depends on: P1 area contract, P2-WP04.
- Size: M.

**P2-WP11 — Schema v4→v5 (class, skills, tactics, loadouts)**
- Persistence custodian. Depends on: P2-WP03, P2-WP09 field lists.
- Size: M.

**P2-WP12 — Rank I playable flow and UI**
- D. Owned: `game/presentation/mvp/rank_progression/`, `game/presentation/mvp/skills/`, `game/presentation/screens/classes/`.
- Tests: scenario `V101_LOOP_RANK1_UI`: choose class → refund → learn → slot → fight → reopen.
- Size: M.

**P2-WP13 — Balance simulation and Lv.50 runs**
- T. Headless balance sim per profession × family (fixed seeds) + one real 1× sample of 1 h in Area 04 per profession.
- Acceptance: each profession reaches Lv.50 in normal launch (accelerated QA fixture allowed only in an isolated namespace and never as a reward path); kills/s per band recorded.
- Size: L (wall time, parallel per profession).

Critical path: WP01 → WP03 → WP04 → (WP05..08 in parallel) → WP11 → WP12 → WP13.

```mermaid
flowchart LR
  R1[WP01 resources] --> S3[WP03 skills]
  C2[WP02 classes] --> S3
  S3 --> W4[WP04 Warrior slice]
  W4 --> X[WP05-08 four professions]
  S3 --> T9[WP09 tactics]
  W4 --> A10[WP10 areas 04-05]
  X --> V11[WP11 schema v5]
  T9 --> V11
  V11 --> U12[WP12 Rank I UI]
  U12 --> B13[WP13 balance + Lv50 runs]
  A10 --> B13
```

---

## 5. Phase P3 — Rank I content to Lv.80 (W3b)

### 5.1 Goal and entry

Goal: Areas 06–08, smart/target loot, enhancement, Void Merchant, full codex, auto-salvage filter; Lv.30→80 simulated in 17–25 h. Entry: P2 GO; `WORLD_AND_LOOT.md` tables for Areas 06–08, loot pools, enhancement and merchant frozen.

### 5.2 Work packages

- **P3-WP01 — Areas 06–08, Charger/Caster/Phaser** (D, M). Charger reuses dash with telegraph; Caster uses Magic channel projectile; Phaser short blink reuses movement. Suite `V101_LOOP_AREAS_LATE`.
- **P3-WP02 — Smart loot 70/30 and target farming (EXT-10)** (D, M). Owned: `game/domain/rewards/loot/` (new `v101_smart_loot_pool.gd`), `game/content/items/`. Tests: profession weighting over 10,000 seeded draws within bounds; equipment RNG stream unchanged for Base; area "Drops here" list equals the real table.
- **P3-WP03 — Tier 2/3 item templates** (D, M). Mapping from `SKILLS_AND_WEAPONS.md`; eligibility checks D06 (level, rank, class); Base keeps Tier 1.
- **P3-WP04 — Enhancement (EXT-12)** (D, M). Owned: `game/domain/inventory/enhancement/` *(new)*, item wire field `enhance_level`. Tests: caps per quality, +4% per level floored once, cost 20·n² gold and 2·n cogs, never fails/destroys, atomic with wallet, reopen.
  - **Owner confirm (EXT-12 salvage refund):** the salvage-refund part (`v101_salvage_payouts.gd` change: locked 1/2/3 + 50% of spent cogs) is a separate sub-WP **P3-WP04b**, BLOCKED until the owner confirms. WP04 ships without refund if not confirmed.
- **P3-WP05 — Void Merchant (EXT-13)** (D, M). Offers, refresh rule, Wave-skip as a service applied to the next run (no item, no Pack slot), gold only, own RNG stream.
- **P3-WP06 — Codex and milestones full set** (D, S). No stat power; titles cosmetic.
- **P3-WP07 — Auto-salvage filter (EXT-14)** (D, S). Off by default; never equipped or locked items; uses the existing salvage transaction.
- **P3-WP08 — Schema v5→v6** (persistence custodian, M). Item `enhance_level`, merchant state, codex, filter setting, book fragments.
- **P3-WP09 — Balance simulation Lv.30→80 and band samples** (T, L). Sim 17–25 h; one real 1 h sample per band within ±25% of the model; currency source/sink ratio 0.8–1.2 per hour.

```mermaid
flowchart LR
  P1[WP01 areas 06-08] --> P9[WP09 balance]
  P2[WP02 smart loot] --> P3[WP03 tier 2/3]
  P3 --> P4[WP04 enhancement]
  P4 -.owner confirm.-> P4b[WP04b salvage refund]
  P4 --> P8[WP08 schema v6]
  P5[WP05 merchant] --> P8
  P6[WP06 codex] --> P8
  P7[WP07 auto-salvage] --> P8
  P8 --> P9
```

Critical path: WP02 → WP03 → WP04 → WP08 → WP09.

---

## 6. Phase P4 — Endgame and retention (W3c)

Goal: Lv.80 characters have repeatable goals: Void Rift, offline rewards, Rank II hooks. Entry: P3 GO.

- **P4-WP01 — Void Rift floors (EXT-17)** (D, M). Owned: `game/application/rift/` *(new)*, Rift rows on Area 08 base. Tests: floor scaling +6% HP / +4% ATK, one stacking elite affix per 5 floors, floors 1–50 deterministic per seed, personal best per character.
  - **Owner confirm (EXT-17 Rift Gold):** Gold-quality drops from floor 10 are sub-WP **P4-WP01b**, BLOCKED until confirmed; without it Rift pays cogwheels and Silver only.
- **P4-WP02 — Offline rewards (EXT-18)** (D, M). Owned: `game/application/offline/` *(new)*. Tests: 50% of best measured farm rate, cap 8 h, no items, no Mastery, reserve at cap, clock tamper (backwards, +days, timezone change) yields zero or cap, idempotent per reopen.
- **P4-WP03 — Gear Score and Class Fragments hooks** (D, S). Display only; fragments are an item category with no consumer yet.
- **P4-WP04 — "While you were away" panel** (D, S).
- **P4-WP05 — Schema v6→v7** (persistence custodian, S). Rift best floor, offline timestamp + monotonic marker, fragments.
- **P4-WP06 — Retention check** (T, M). A Lv.80 QA character has ≥10 h of open goals (bounties, Rift floors, enhancement caps) listed from read models; clock tamper suite green.

Critical path: WP01 → WP05 → WP06 (WP02 in parallel).

---

## 7. Phase P5 — Presentation promotion and qualification (W4–W5)

Exactly as [IMPLEMENTATION_PLAN](../IMPLEMENTATION_PLAN.md) W4/W5. Work packages:

- **P5-WP01** Art promotion per family/class via `void-production-art` and `draw-asset` — candidates on the shared art branch, promotion only after Godot fit/readability/performance proof (A).
- **P5-WP02** Functional UI pass: eight-slot equip/stash, attributes, skill setup, area select, character creation wired to real commands (D).
- **P5-WP03** Deterministic regression traces across render cadences and 1×–4× for all 15 families (T).
- **P5-WP04** Exact Win64 exports via `tools/release/build_windows.py`; cold save/reopen on Windows (T).
- **P5-WP05** Native performance: Milo's physical iGPU and the RTX A1000 4 GB; Compatibility renderer, 1080p/60 target (T + owner observation).
- **P5-WP06** Stage-gate review and owner GO/HOLD; public release stays HOLD until separately approved (R).

---

## 8. Save schema roadmap

Current: V1 `ProfileSaveCodec.SAVE_VERSION = 1` (ignored by V1.0.1, never imported — D37), V1.0.1 `V101ProfileSaveCodec.SAVE_VERSION = 2` with closed root fields and `settings.wallet_schema = gold_cogs_u53_v1`.

| Version | Phase / WP | New data | Default when read from previous version |
|---|---|---|---|
| v3 | P0-WP07 | `settings.auto_skill` (bool) | `true` |
| v4 | P1-WP11 | per-character `areas{area_id: {unlocked, boss_cleared, best_wave}}`, `director{state, area_id, auto_advance, auto_retry}`, `bounties{active[3], completed_count, chest_queue[≤5], rng_cursor}`, `milestones[]` | Area 01 from existing frontier/boss flag; Director `FARM` of best cleared area or `CONQUEST` of frontier; fresh bounty draw on first open; milestones empty (no retroactive grant) |
| v5 | P2-WP11 | `class_id`, `skill_points{earned, spent}`, `skills{node_id: rank}`, `skill_slots[2]`, `tactics{preset, rules[≤6]}`, `book_inventory` | Base characters: no class, zero points; Rank I preview characters from W2: keep their committed profession, `earned` recomputed from level (no double grant) |
| v6 | P3-WP08 | item `enhance_level` (item wire schema bump), `merchant{offers[4], refresh_counter}`, `codex{}`, `settings.auto_salvage`, `book_fragments` | `enhance_level = 0`, other blocks empty, filter off |
| v7 | P4-WP05 | `rift{best_floor}`, `offline{last_utc, monotonic_marker}`, `class_fragments` | 0 / now (first open grants nothing) / 0 |

Rules for every bump:

1. Exactly one schema WP per phase, held by the persistence custodian with an exclusive codec lease.
2. Read N−1 with explicit defaults; write only N. Unknown higher version → recoverable diagnostic, file untouched.
3. Closed keys stay closed: unknown fields are rejected, not ignored.
4. Fault injection at every existing `_interrupt` point plus the async writer (P0-WP04): reopen yields N−1 or N state, never a mix; no duplicated item ids, wallet or entitlements.
5. Golden files: one real save per previous version is checked in under `tests/integration/V101_LOOP_SAVE/fixtures/` *(new)* (synthetic QA profile, no owner data) and must reopen byte-stable for rolled values.
6. Legacy W2 items keep their original rolls and bytes (affix-count lock).

---

## 9. Measurement and evidence plan

### 9.1 What is measured, when

| Phase | Measurement | Where | Pass rule |
|---|---|---|---|
| P0 | Frame time p99 at 4×, Area 01 Wave 29 | RTX A1000 native window, exact SHA | ≤ 16.7 ms |
| P0 | Windows cold reopen | Win64 export | identical state or previous checkpoint |
| P0 | Organic Lv.30 + Warden + Rank I commit | 1×, fresh QA namespace | reached and reopened (time recorded, not gated) |
| P1 | Start→Lv.30 wall time | 1×, foreground, fresh | 2–3 h |
| P1 | Kills/s per band (1–10, 10–20, 20–30) | same run | recorded; feeds multiplier retune |
| P1 | Dead-end check | Director log | zero idle-without-next-action intervals |
| P2 | Lv.30→50 per profession | balance sim + 1 h real sample each | reached; kills/s per band recorded |
| P3 | Lv.30→80 total | balance sim | 17–25 h |
| P3 | 1 h sample per band 30–80 | real 1× | within ±25% of model |
| P3 | Gold/cog source vs. sink per hour | sim + samples | ratio 0.8–1.2 |
| P4 | Offline clock tamper | unit + integration | zero or cap only |
| P5 | iGPU and RTX A1000 FPS | physical devices | foundation targets; owner observation |

Linux/Xvfb or VM results are labeled as such and never substitute for Windows or physical-device gates.

### 9.2 Capture row format

Every pacing or performance row uses exactly these fields (tab- or comma-separated, one row per checkpoint):

```
build_sha, tree_sha, host, os, gpu, renderer, resolution, seed, attempt,
hud_speed, area_id, wave_or_cycle, character_level, xp_x100, mastery_x100,
monotonic_elapsed_s, delivered_steps_per_s, kills, kills_per_s,
frame_p50_ms, frame_p99_ms, loadout, auto_skill, director_state,
interruptions, notes
```

- `delivered_steps_per_s` comes from `game/presentation/telemetry/playtest_performance_sampler.gd` (`[PERF]`/`[PERF_WORK]`).
- Kills and XP come from sanitized reward receipts, not from the HUD.
- A field not measured is written as `NOT_RUN`, never estimated. Dividing a 1× time by four is not a 4× measurement.
- Only sanitized checkpoints, hashes and selected proof clips are archived — no profile contents or owner data.

### 9.3 Captures

- Real Godot window captures for every promoted UI state, at 1080p and 720p, stored under `docs/wiki/media/<sha>/` by the wiki owner after INTEGRATED; static concept art is never runtime evidence.
- `tools/visual/wiki_capture.gd` is the capture entry point where it applies.

---

## 10. Review gates and GO/HOLD

### 10.1 Per WP

- Developer returns a clean head SHA and an allowlisted diff.
- Tester and Reviewer run independently at that SHA. Any FAIL or `must-fix` → back to Developer; a new SHA invalidates both reports.
- At most **three** fix rounds; after the third the WP is BLOCKED and reported to the owner with the cause.
- VERIFIED = Tester PASS on every criterion + no open `must-fix`, same SHA.

### 10.2 Per phase (stage gate)

- All WPs INTEGRATED on one SHA; canonical `check.py` exit 0 on that SHA.
- Phase measurement rows (§9.1) recorded, with NOT_RUN where applicable.
- Independent stage-gate Reviewer (fresh context) returns **GO** or **HOLD**:
  - GO: no open must-fix; every phase exit criterion PASS or explicitly accepted by the owner as NOT_RUN with reason.
  - HOLD: any must-fix, any FAIL on an exit criterion, or evidence not tied to the exact SHA.
- Three stage-gate rounds maximum, then explicit GO/HOLD to the owner.

### 10.3 Owner-confirm items placed at their WP

| Item | WP | Behavior until confirmed |
|---|---|---|
| EXT-05 Foundation Boss in Area 03 | P1-WP06 | BLOCKED; Warden stays Foundation Boss; P1 otherwise proceeds |
| EXT-12 salvage refund on enhanced items | P3-WP04b | BLOCKED; enhancement ships, salvage pays only the locked 1/2/3 table |
| EXT-17 Gold quality on Rift floors | P4-WP01b | BLOCKED; Rift pays cogwheels and Silver |
| W3 start (AGENTS.md) | P2 entry | P2 does not open |
| Main merge, tag, release | after P5 | never from this plan |

The Orchestrator collects open questions and sends them to the owner once per phase.

---

## 11. Risk register

| # | Risk | Trigger | Mitigation |
|---|---|---|---|
| K1 | Pacing model wrong (constant kills/s) | P1-WP13 outside 2–3 h, or P3 band sample off by >25% | Retune area XP multipliers only (one table WP); never the level curve; re-measure |
| K2 | Per-class engine creep | Reviewer finds a class-specific branch in shared combat code | R01–R08 must-fix; split into shared primitive WP with design note |
| K3 | Shared file contention | Two WPs need `mvp_game.gd` / host in the same week | Lease protocol §3.3; wiring-only edits; feature logic in own module |
| K4 | Save corruption across bumps | Fault-injection failure or golden file drift | One schema WP per phase; N−1 golden fixtures; block phase GO |
| K5 | Async save races | Exit during pending write; two windows | Exit waits for pending write; lease recheck before write (SAVE-001 fix); two-process test in P0-WP04 |
| K6 | Determinism regression | Cadence matrix or trace diff after a WP | New RNG streams per system (director, bounties, elites, merchant); rerun `V101_W2_CADENCE_MATRIX` on every combat WP |
| K7 | Frame spikes return with new systems | p99 > 16.7 ms in P1+ samples | Per-phase perf row; reward work stays batched; no per-tick UI rebuild |
| K8 | Offline reward abuse | Clock moved backward/forward | Cap 8 h, zero on negative, no items, monotonic marker |
| K9 | Owner-confirm items stall | No answer at phase entry | Ship without the confirm-only sub-WP; never block the rest |
| K10 | Evidence mislabeled | Linux/VM numbers reported as Windows | Row fields `host/os/gpu/renderer` mandatory; reviewer rejects |
| K11 | Scope growth from P2 content | New status or primitive "needed" by one skill | Stop, design note, separate WP; do not prebuild unused statuses |
| K12 | Agent concurrency overload | >5 role agents | Orchestrator queue; lanes in §3.1 |

---

## 12. First P0 sprint — ready to assign

Base: `develop/v1.0.1` head at phase open (record full SHA; planning reference `e3b6a22563342d90e61cc6dd326be8fd396ffb24`). Integration owner: Orchestrator. Evidence root: `<evidence-root>/build-<sha>/`.

| # | Task | Role | Depends | Ready? |
|---|---|---|---|---|
| S1 | P0-WP01 attribute coefficients + family scaling | Developer | — | READY |
| S2 | P0-WP02 auto weapon skill policy (without persistence test) | Developer | — | READY |
| S3 | P0-WP03 reward batching | Developer (+ `mvp_game.gd` lease) | — | READY |
| S4 | P0-WP05 wallet HUD + FPS visibility | Developer | — | READY |
| S5 | P0-WP06 Rank I panel strings | Developer | — | READY |
| S6 | Independent Tester + Reviewer for S1–S5 at their head SHAs | Tester, Reviewer | each S | after each head |
| S7 | P0-WP04 async checkpoint | Developer | S3 INTEGRATED | DRAFT |
| S8 | P0-WP07 schema v3 + auto-skill persistence test | Developer (codec custodian) | S7, S2 INTEGRATED | DRAFT |
| S9 | P0-WP08 Windows cold reopen on export | Tester | S8 | DRAFT |
| S10 | P0-WP09 organic Lv.30 run | Tester | S1–S5 INTEGRATED | DRAFT |

Concurrency: S1–S5 are five developers at once only if testers wait; recommended start S1, S2, S3 + one Tester + one Reviewer (five agents), then S4/S5.

### 12.1 Assignment block (per task)

```
feature_id: V101-LOOP-P0
task_ids: P0-WP0x
goal / non-goals: <from §1.3>
approved_decision_refs: V101-D12, D13, D14, D25, D28 (as applicable); EXT-02 / EXT-06
contract_versions: DATA_CONTRACT_LOCK C01–C16, ASSET_ANIMATION_LOCK A01–A08, LOCK_V1.json, save v2 (v3 for S8)
owned_paths: <exact list from the WP>
serialized_leases: <file → WP @ sha, or none>
base_sha: <full SHA>
prerequisite_verified_shas: <SHAs or none>
acceptance_checks: <WP test files + regression suites named in the WP>
environment: Godot 4.8 Standard, GUT 9.7.1, tools/bootstrap/check.py
test_save_and_evidence_dir: <evidence-root>/build-<sha>/<WP-id>/ (isolated user data)
integration_owner: Orchestrator
```

### 12.2 Result contract (every role returns exactly these fields)

```
role:
feature_id:
task_ids:
status: DRAFT | READY | IN_PROGRESS | REVIEW | VERIFIED | INTEGRATED | BLOCKED
verdict: PASS | FAIL | BLOCKED | NOT_RUN
base_sha:
head_sha:
changed_paths:
approved_decision_refs:
contract_versions:
prerequisite_verified_shas:
tool_and_version:
verifier:
commands_and_exit_codes:
environment_and_seed:
acceptance_results:
evidence_paths_or_links:
regressions:
blockers:
deviations:
next_steps:
```

PASS requires actual execution and evidence. NOT_RUN is explicit and never counts as PASS. No manufactured logs or performance numbers.

---

## 13. Progress delta · 2026-12-19

This work was done on `develop/v1.0.1` while this plan was being written. The orchestrator recorded it. Use these states when assigning P0 work.

| Item | State | Where |
|---|---|---|
| Review fixes R-01 to R-07: playtest log carries no absolute paths, Q is blocked while the Pack is open, the cooldown ring shows at least 1 tick, degenerate enemy polygons warn, and the wiki labels match the UI | INTEGRATED | `50a3a42`; Tester PASS and Reviewer clear at that SHA |
| Owner decisions: the five-family skill table is removed, Pack icons stay large, and the weapon active auto-casts with no toggle | Recorded | `FINAL_W2_PLAN.md`, "Owner decision delta · 2026-12-19" |
| Rank I skill-tree preview (teaser) from the Base menu. Read-only; its gate comes from `first_advancement_status` | INTEGRATED | merge `15cc57b` of `12af17b` (Tester PASS 1,339 GUT + rendered, Reviewer clear); spec in `docs/v1.0.1/W2_SKILL_TREE_PREVIEW.md` |
| Auto-cast of the weapon active (P0-WP02 baseline, always on) | INTEGRATED | `3b94dd1` (fix round 1: the ready active takes priority over the next normal); Tester PASS for all five families, Reviewer clear |
| P0-WP01 attribute/family coefficients | INTEGRATED | `79df554`. Fixture tables, not final balance (EXT-06 default). |
| P0-WP03 reward batch per step | INTEGRATED (partial) | `b9da2ed`: equivalence and idempotence tests, one fewer decode per step. Acceptance "no per-kill frame spike" not fully met; see waiver below. |
| P0-WP05 HUD wallet + FPS | INTEGRATED | `23c77d7`. |
| P0-WP06 Rank I English strings | INTEGRATED | `d2f3f9b`. |
| P0-WP02 smart per-family policy | INTEGRATED | `b599724`, merged as `3a96470`. Owner-delegated decisions: Dagger uses ANY, because the skip rule left it at 0.6 casts/1000; Slingshot holds at most 30 ticks. Tester PASS for gate and rendered cadence, Reviewer clear. |
| P0-WP04 async wave-boundary checkpoint | INTEGRATED | `75dfbb3`, merged as `0b00673`. Tester PASS (gate, hard-kill ×11, quit drain, menu actions, failed-write notice), Reviewer clear (nit WP04-06). |
| P0-WP08 Windows cold reopen on export | PASS | Export at `b7cde26` (code `0b00673`), exe sha256 `41eb292f…5309c19`, pck `96b0628f…0be933`. Real W2 route, fresh namespace: Pack items, a Silver item, wallet > 0. 35 kills during checkpoint writes (tmp-complete, rename-gap and committed layouts): relaunch always equals the previous or new checkpoint, recovery from `.bak` in the rename gap, no duplicate grant. 5 clean exits keep the newest checkpoint. Limits: no non-zero reserve; not an iGPU run. Evidence `D:/stu/void-rebirth-recovery/p0/wp08-b7cde2602e12ee0b77b1f4a1bb6e9b2b61d5f55b/`. |
| P0-WP09 organic Lv.30 + Warden + Rank I run | PASS (gate) | Win64 export `b7cde26`, 1×, fresh Base: Warden cleared at ~16.6 min (one failed attempt), Lv.30 at 218.3 min (D39 2–3 h not met, as expected with Area 01 only), Rank I Warrior committed, clean reopen kept rank_1/reserve. Milestones s: Lv5 455, Lv10 1295, Lv15 2616, Lv20 4961, Lv25 8336, Lv30 13107. 2 deaths. Findings for P1: Pack sat full (30/30) most of the run so drops were lost; every drop was a Bronze Tier I weapon (no armour/accessory); salvage only from the menu interrupts Farm. Evidence `D:/stu/void-rebirth-recovery/p0/wp09-b7cde26/`. |
| P0-WP11 presentation frame spikes (new, from WP03) | INTEGRATED | `46d2a00`, merged as `fa7c840`. Tester PASS, Reviewer clear (nits N1..N4). |
| P0-WP12 4× late-wave catch-up hitch (new, from WP11 testing) | INTEGRATED | `aa9da4b`, merged as `86268b0`. Rendered 4× wave 15 p99 39.5 ms, max 136 ms (base max 450–600 ms). Remaining reward-transaction cost → P0-WP13 (deferred). |
| UI refresh Menu→HUD + enemies (owner request 2026-12-20) | INTEGRATED | UI-A `ed970f2`, UI-B `1c17cdb`, UI-C `f910181`, UI-D `836480f`, UI-E `be54312` (menu fit), merged as `50d728b`. |
| P0-WP10 stage gate | **GO — P0 CLOSED** | `50d728b`: canonical check.py exit 0 (63 suites, 1,428 tests, 0 failures); fresh-context Reviewer GO, no code must-fix (P1: S-1..S-5); gate-10 captures in `docs/wiki/media/50d728b/`. Open: physical iGPU (Milo); WP03 waiver below. |

The changes below apply to section 1.3 and to the sprint in section 12.

- **P0-WP02** shrinks to the smart per-family policy: Slingshot and Dagger skip targets with HP below one normal hit, and the Wand prefers the boss. It is built on the sim-side baseline above, not on a new controller path. Drop `test_auto_skill_toggle_persist.gd` until the owner asks for a toggle.
- **P0-WP07** (schema v3) loses its only stated driver. It stays DRAFT and is not scheduled.
- **P0-WP05**: the FPS label now covers the Pack popup by owner request (commit `41f332a`). Test `test_fps_not_occluded.gd` against the current layout. Do not restore the old position.
- **P0-WP08**: an agent-run cold reopen on Windows has already passed at `e3b6a22`, using a dev build, a hard kill and a graceful close. It still needs an exact Win64 export and the async-save path, so the WP is still open.
- **WP03 waiver (orchestrator decision under owner delegation 2026-12-20):** P0 closes with the residual reward-transaction cost of about 50–70 ms per kill step at waves 11–14 (4×). WP11 and WP12 removed the presentation spikes and bound the per-frame sim work (rendered 4× wave 15: p99 39.5 ms, max 136 ms). The residue moves to **P0-WP13 → P1** (incremental validation, cached detached catalog). This is a recorded deviation from WP03 acceptance, not a threshold change; the owner may reopen it.
- **P1 backlog from the P0 stage gate:** S-1 `_settle()` in `note_conquest_completion`/`note_retired_reward_scope`; S-2 derive `SkillTreeModel.PROFESSIONS` from domain constants or add a parity test; S-3 store predelete comment/drain; S-4 side-effecting getters; WP09 findings (Pack full drops lost, Bronze-weapon-only drops, salvage only in menu); WP12-N1 (4× slower than 4× under overload); Rank I entry button enabled and classes pickable before the gate opens (confirm stays disabled); menu status line still says "equip a supplied Base trial weapon" with a weapon equipped.
- **Sprint order now:** S1 (WP01), S3 (WP03) and S5 (WP06) first. Then S4 (WP05) and the WP02 smart policy once the auto-cast baseline is integrated. Run at most 2 Godot-heavy agents at once, because full gates timed out under heavier load.
