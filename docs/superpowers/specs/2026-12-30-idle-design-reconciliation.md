# VOID REBIRTH — Idle design reconciliation

**Status:** Owner discussion in progress. This document records decisions and open questions; it does not authorize runtime implementation, release, migration, asset promotion or merge into main.

- Owner of planning branch: Codex, working with the game owner.
- Branch: `plan/idle-design-reconciliation`.
- Baseline: main at `e09f61e08dae916d637772bf44110391e223b644` (PR #51).
- Retirement condition: owner-approved reconciliation and implementation plan integrated through review, then branch retirement under the recovery guide.
- Scope: preserve the existing Idle RPG through Rank I Lv80. Full Action controls and PvP remain future work.

## 1. Authoritative prior design

Read [V101-D01–D87](../../v1.0.1/DECISIONS.md), [master scope](../../v1.0.1/MASTER_SPEC.md), [continuous loop plan](../../v1.0.1/CONTINUOUS_LOOP_PLAN.md), [W12–W18 plan](../../v1.0.1/W12_W18_PLAN.md) and [Windows feedback](../../v1.0.1/W21_WINDOWS_FEEDBACK.md). Preserve existing locks unless an explicit owner decision supersedes them. Dated status documents are historical; live code and evidence must be checked at the relevant SHA.

## 2. Owner decisions captured on 2026-12-30

| Subject | Owner direction | Status / impact |
| --- | --- | --- |
| Current release scope | Keep the old Idle plan. Make Idle good before working on Action. | Locked. Retains D38 scope; no full movement controls, dash or Action implementation in this work. |
| Manual skill use | Preserve the existing Idle manual skill behavior. | Locked by the scope correction; the earlier observation-only Auto discussion must not remove existing manual skill requests. |
| Future Action | Long-term free switching between Auto and Manual, equal combat power, with the earlier 70/30 preference as a design target. | Deferred to the Action discussion; controls, dodge and timing are unapproved. |
| Class resources | Each profession has its own resource and accumulation mechanics. | Locked; retain existing Rage, Focus, Mana, Chi and Energy. |
| Auto tactics | Presets for new players, Custom Rules for advanced players. | Locked; keep existing rules and improve usability/behavior. |
| Characters | Five characters covering five professions; permanent profession selection and independent levels. | Locked direction; all five slots available immediately (04.1). Duplicate professions permitted (04.2). Preserve Base trial and Lv30 + Foundation Boss. |
| Shared account economy | Share money, stash and material between characters. | Locked direction; current wallet is character-owned. Migration, storage and implementation scope need planning. |
| Weapons | Multiple weapon families per profession with different playstyles. | Locked; preserve the existing 15 families, no new family approved. |
| Death | Keep loot and EXP. | Locked direction; clarify uncollected ground loot, first-clear rewards and retry boundaries. |
| Offline farming | No rewards for time with game closed. | Locked direction from the earlier discussion; conflicts with current offline reward code. |
| Low-power play | Simulate combat without rendering gameplay while the game remains open. | Locked direction; exact pause/suspend, speed and UI behavior need clarification. |

## 3. Findings from source inspection

Static inspection only; no new Godot runs or playtest claims.

| Area | Current implementation | Reconciliation |
| --- | --- | --- |
| Idle control | [Auto cast phase](../../../game/application/simulation/auto_cast_phase.gd), [game facade](../../../game/application/composition/mvp_game.gd) | Preserve existing manual skill requests and Shared Battle Core. |
| Resource | [Class catalog](../../../game/content/classes/v101_class_catalog.gd) | Five existing resources. Do not rename or replace them. |
| Tactics | [Rule vocabulary](../../../game/controllers/idle/tactics_rules.gd) | Three presets, six rule slots, typed conditions and actions. Review effectiveness and usability. |
| Weapons | [Item template](../../../game/content/items/v101_item_template.gd) | Three families for each of five professions. Review meaningful differences. |
| World | [Area catalog](../../../game/content/areas/area_catalog.gd) | Eight area IDs, eight main boss IDs. Verify runtime and pacing separately. |
| Save | [V8 codec](../../../game/persistence/v101_profile_save_codec.gd), [profile runtime](../../../game/application/composition/v101_profile_runtime.gd), [bootstrap](../../../game/application/composition/v101_profile_bootstrap.gd) | Character rows hold wallets; bootstrap initializes char_1; the profile has a shared stash. Multi-character lifecycle and shared economy require a single consistent save transaction. |
| Offline | [Offline implementation](../../../game/application/composition/v101_offline.gd), [integration test](../../../tests/integration/V101_LOOP_OFFLINE/test_offline_runtime.gd) | Existing cold-launch time-away reward grants XP, gold and cogs with an eight-hour cap. Reconcile with the new no-offline direction and retain save safety. |
| Qualification | [W18](../../v1.0.1/roadmap/W18.md) and [W21](../../v1.0.1/W21_WINDOWS_FEEDBACK.md) | Do not infer owner-device qualification or distribution approval from code presence. |

## 4. Discussion queue

| Order | Topic | State |
| --- | --- | --- |
| 01 | Core gameplay | Captured |
| 02 | Combat identity | Captured |
| 03 | Idle versus full Action | Resolved: preserve Idle scope |
| 04 | Roster and shared economy | 04.1–04.2 locked; 04.3 next |
| 05 | Open-game simulation and offline rewards | Open |
| 06 | Death, loot and recovery | Open |
| 07 | Idle AI and combat readability | Open |
| 08 | Existing weapon families and build diversity | Open |
| 09 | Boss, farming and pacing | Open |
| 10 | Endgame and Rank II boundaries | Open |
| 11 | Consolidated design and delivery plan | Pending owner decisions |

### 04.1 — Roster slot availability (LOCKED)

Owner decision, 2026-12-30: all five character slots are available from the start. A player can create a Base character in any empty slot at any time, without a promotion prerequisite on another character. Each new character retains the existing Base trial, independent level and permanent Lv30 + Foundation Boss profession choice. This does not grant five pre-created characters, simultaneous farming or automatic Rank I promotion. The active-character limit remains a separate decision.

### 04.2 — Profession uniqueness (LOCKED)

Owner decision, 2026-12-30: duplicate professions are permitted. A player may use any combination of professions across the five character slots, including five characters of the same profession. Promotion remains permanent for each character, with the existing independent level, Foundation Boss and eligibility requirements. Profession choice is unrestricted by other roster members. Shared stash and future shared wallet do not merge character progression or mastery.

### 04.3 — Concurrent character farming (OPEN)

The shared economy makes concurrent farming a significant balance decision. The owner previously chose open-game simulation with rendering disabled; the number of concurrent simulations was not decided.

- A: One active character at a time, whether rendered or in low-power simulation. Switching characters stops the previous character's run.
- B: One foreground character plus up to four background simulated characters while the game remains open.
- C: Multiple concurrent characters in simulation, unlocked by account progression, with a cap to be designed.

Advisor recommendation: A for the current Idle release. It preserves the current single-run economy and runtime model, and makes resource use predictable. B and C require separate per-character combat state, reward scheduling, save handling and economy rebalancing. Switching and checkpoint details remain open.

## 5. Planning guardrails

- No gameplay changes while design is under discussion.
- Do not reopen prior decisions just because older documents are stale.
- Mark proposals and unanswered questions separately from owner decisions.
- Preserve item identities, reward idempotency, deterministic combat and safe save reads.
- Before implementing, produce an owner-reviewed scope, migration approach, acceptance criteria, dependency order and rollback strategy. Treat Windows playtest and release evidence as separate gates.
