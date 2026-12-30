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
| Characters | Up to five characters, each with one of five professions; permanent profession selection and independent levels. | Locked direction; all five slots available immediately (04.1). Duplicate professions permitted (04.2). Preserve Base trial and Lv30 + Foundation Boss. |
| Character and shared storage | Each character has its own wallet, materials and personal inventory. Share assets through explicit deposits and withdrawals in the account-wide Shared Stash. | Locked direction (04.4), superseding the earlier automatically shared wallet concept. No balance aggregation or reset. Gold and Cogs are both explicitly transferable (04.5). |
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
| Save | [V8 codec](../../../game/persistence/v101_profile_save_codec.gd), [profile runtime](../../../game/application/composition/v101_profile_runtime.gd), [bootstrap](../../../game/application/composition/v101_profile_bootstrap.gd) | Character rows hold wallets; bootstrap initializes char_1; the profile has a shared stash. Retain per-character wallets and inventory. Shared Stash item transfers exist; explicit shared currency storage/transfer is an extension and must be transactional. |
| Offline | [Offline implementation](../../../game/application/composition/v101_offline.gd), [integration test](../../../tests/integration/V101_LOOP_OFFLINE/test_offline_runtime.gd) | Existing cold-launch time-away reward grants XP, gold and cogs with an eight-hour cap. Reconcile with the new no-offline direction and retain save safety. |
| Qualification | [W18](../../v1.0.1/roadmap/W18.md) and [W21](../../v1.0.1/W21_WINDOWS_FEEDBACK.md) | Do not infer owner-device qualification or distribution approval from code presence. |

## 4. Discussion queue

| Order | Topic | State |
| --- | --- | --- |
| 01 | Core gameplay | Captured |
| 02 | Combat identity | Captured |
| 03 | Idle versus full Action | Resolved: preserve Idle scope |
| 04 | Roster and shared economy | 04.1–04.5 locked |
| 05 | Open-game simulation and offline rewards | 05.1 next |
| 06 | Death, loot and recovery | Open |
| 07 | Idle AI and combat readability | Open |
| 08 | Existing weapon families and build diversity | Open |
| 09 | Boss, farming and pacing | Open |
| 10 | Endgame and Rank II boundaries | Open |
| 11 | Consolidated design and delivery plan | Pending owner decisions |

### 04.1 — Roster slot availability (LOCKED)

Owner decision, 2026-12-30: all five character slots are available from the start. A player can create a Base character in any empty slot at any time, without a promotion prerequisite on another character. Each new character retains the existing Base trial, independent level and permanent Lv30 + Foundation Boss profession choice. This does not grant five pre-created characters, simultaneous farming or automatic Rank I promotion. The active-character limit is resolved in 04.3.

### 04.2 — Profession uniqueness (LOCKED)

Owner decision, 2026-12-30: duplicate professions are permitted. A player may use any combination of professions across the five character slots, including five characters of the same profession. Promotion remains permanent for each character, with the existing independent level, Foundation Boss and eligibility requirements. Profession choice is unrestricted by other roster members. Shared Stash transfers do not merge character progression, wallet balances or mastery.

### 04.3 — Concurrent character farming (LOCKED)

Owner decision, 2026-12-30: only one character may be active at any time. This applies to rendered combat and the future open-game low-power simulation. Switching characters must stop the previous character's run and settle its legitimate earned rewards exactly once before starting another run. Other characters do not farm concurrently. Safe switching, checkpoint and recovery details are implementation proposals to review; do not multiply reward rates.

### 04.4 — Personal wallets and explicit shared storage (LOCKED)

Owner correction, 2026-12-30: each character keeps its own currency, materials and inventory. Only the Shared Stash is account-wide. A player may deliberately deposit currency into shared storage to transfer it to another character, who then withdraws it into their personal wallet. Currency earned or spent during normal play stays on the active character and is not automatically pooled. Equipment and other transferable items are exchanged via the existing Shared Stash ownership boundary. This supersedes the earlier suggestion of a single pooled account wallet.

Preserve existing V8 character balances, item instances and owned inventories; no automatic balance aggregation or reset. Proposed implementation guardrail: any new shared currency balance starts empty for legacy profiles; deposit/withdraw is one atomic debit/credit operation with nonnegative balances, overflow checks, durable checkpoints and replay protection. The new storage capacity, transfer access timing and exact schema are implementation questions, not approved changes. Gold and Cogs transfer eligibility is resolved by 04.5.

### 04.5 — Gold and Cogs transfer (LOCKED)

Owner decision, 2026-12-30: both Gold and Cogs can be deliberately deposited into the account-wide Shared Stash and withdrawn into another character's personal wallet. Normal rewards and spending remain character-specific. This does not aggregate existing personal balances. Transfer UI, storage limits, the precise schema and transaction/recovery tests remain implementation details; existing item ownership and character progression stay intact.

### 05 — Open-game simulation and offline rewards

The owner previously chose no farming while the game is closed and a gameplay-render-free simulation while the game is open. Existing V8 cold-launch time-away rewards conflict with that direction. Preserve the same combat and reward authority, existing character-specific balances and the one-active-character rule.

### 05.1 — Existing time-away reward behavior (OPEN)

The no-offline direction is already recorded. Decide whether to remove cold-launch time-away rewards from the current Idle scope, or retain the existing capped system alongside open-game simulation as an explicit amendment.

- A: Disable new rewards for time away when closed or suspended. Earn only from actual combat ticks while open; preserve already granted rewards and read existing saves safely.
- B: Keep the current capped time-away system alongside open-game simulation, counting elapsed time without running combat separately and preventing double credit.

Advisor recommendation: A, consistent with the previous owner direction. This is a confirmation of the intended treatment of an existing implemented feature, not approval to erase V8 data. Exact suspension and speed behavior, mode entry/exit, and acceptance evidence remain to be discussed.

## 5. Planning guardrails

- No gameplay changes while design is under discussion.
- Do not reopen prior decisions just because older documents are stale.
- Mark proposals and unanswered questions separately from owner decisions.
- Preserve item identities, reward idempotency, deterministic combat and safe save reads.
- Before implementing, produce an owner-reviewed scope, migration approach, acceptance criteria, dependency order and rollback strategy. Treat Windows playtest and release evidence as separate gates.
