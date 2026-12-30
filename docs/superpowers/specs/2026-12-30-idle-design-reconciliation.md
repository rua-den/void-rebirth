# VOID REBIRTH — Idle design reconciliation

**Status:** All 11 design discussion groups are settled. [Production plan and proposed team](../plans/2026-12-30-idle-production-plan.md) await owner approval. This document records design decisions; it does not authorize runtime implementation, release, migration, asset promotion or merge into main.

- Planning handoff: Codex started this branch; Dot continues the same discussion with the game owner.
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
| Death | Keep loot and EXP. | Locked direction; before a forced death-triggered area change, attempt eligible ground-loot pickup (06.1). Other existing retry/reward rules remain. |
| Offline farming | Retain existing time-away rewards; reduce maximum eligible absence from 8 hours to 4 hours. | Locked (05.1), superseding the earlier no-offline direction. Keep reward channels, rate calculation and replay protection unchanged unless explicitly amended. |
| Low-power play | Simulate combat without rendering gameplay while the game remains open. | Locked direction. Preserve selected game speed (05.2) and provide a full lightweight farm statistics dashboard (05.3). |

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
| Offline | [Offline implementation](../../../game/application/composition/v101_offline.gd), [integration test](../../../tests/integration/V101_LOOP_OFFLINE/test_offline_runtime.gd) | Existing cold-launch time-away reward grants XP, gold and cogs with an eight-hour cap. Retain the system and reduce cap to four hours (05.1). Preserve save safety. |
| Qualification | [W18](../../v1.0.1/roadmap/W18.md) and [W21](../../v1.0.1/W21_WINDOWS_FEEDBACK.md) | Do not infer owner-device qualification or distribution approval from code presence. |

## 4. Discussion queue

| Order | Topic | State |
| --- | --- | --- |
| 01 | Core gameplay | Captured |
| 02 | Combat identity | Captured |
| 03 | Idle versus full Action | Resolved: preserve Idle scope |
| 04 | Roster and shared economy | 04.1–04.5 locked |
| 05 | Open-game simulation and offline rewards | 05.1–05.3 locked |
| 06 | Death, loot and recovery | 06.1–06.2 locked |
| 07 | Idle AI and combat readability | 07.1 locked |
| 08 | Existing weapon families and build diversity | 08.1 locked |
| 09 | Boss, farming and pacing | 09.1 locked |
| 10 | Endgame and Rank II boundaries | 10.1 locked |
| 11 | Consolidated design and delivery plan | 11.1 locked; production plan and team pending approval |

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

The owner wants low-power simulation without gameplay rendering while the game is open. Existing time-away rewards are retained with a reduced cap under 05.1. Preserve the same combat and reward authority, existing personal balances, and the one-active-character rule. Open-game combat ticks and time-away rewards must never credit the same elapsed interval twice.

### 05.1 — Offline reward cap (LOCKED)

Owner decision, 2026-12-30: retain existing Offline Farming and reduce the maximum eligible time-away duration from eight hours to four hours. This supersedes the earlier no-offline decision. Preserve the current XP, Gold and Cogs reward channels, measured rate calculation, eligibility conditions, clock guards, and duplicate-claim protections unless separately amended by the owner. Do not revoke previously credited rewards. The proposed implementation changes the cap from 28,800 seconds to 14,400 seconds and updates cap/clock/replay tests. Source audit also found the old 28,800-second bound in [farm_rates.gd](../../../game/application/farm/farm_rates.gd) `quote()`, in addition to `V101Offline.CAP_SECONDS`; check call sites and consolidate or update every relevant path so no eight-hour quote survives; actual runtime code and saves remain untouched by this design update.

### 05.2 — Open-game low-power simulation speed (LOCKED)

Owner decision, 2026-12-30: Simulation Mode retains the currently selected game speed. Entering or exiting the mode must not force a speed change, introduce a simulation-only speed multiplier, or restart the current run. Rendered gameplay and Simulation Mode use the same authoritative combat ticks, reward rules, death and retry logic. Disabling gameplay rendering is a presentation optimization. Character switching, pause, suspension and offline settlement must not duplicate elapsed combat or rewards. The implementation and equivalence tests remain pending.

### 05.3 — Simulation Mode interface (LOCKED)

Owner decision, 2026-12-30: provide a full lightweight statistics dashboard while Simulation Mode is active. Replace the battlefield presentation with the dashboard, showing the active character and level, HP/class resource, area/wave, status and current speed, session XP, Gold, Cogs, kill count, loot count, death count, elapsed farming time, and a control to restore normal combat rendering. The previous mockup illustrates the intended information; its sample values and visual layout are not balance or final UI specifications. Actor animation, VFX and gameplay rendering are disabled. Existing combat, loot, retry and progression rules remain authoritative. Dashboard refresh cadence, input availability, minimize/suspend behavior and performance measurements are implementation details to verify.

### 06 — Death, loot and recovery

Preserve earned EXP and acquired loot on death as previously directed. The [Loop Systems specification §1.8a](../../v1.0.1/continuous-loop/LOOP_SYSTEMS.md) already distinguishes acquired items from uncollected floor loot: the current floor buffer holds up to 20 drops, evicts oldest first, survives same-area retry and Farm cycles, and clears on area change, return to menu or quit. The [continuous loop plan](../../v1.0.1/CONTINUOUS_LOOP_PLAN.md) defines two automatic same-wave Conquest retries, followed by fallback to Farm of the highest cleared area on the third death, with an option to disable auto-retry. Rift has a separate death/end-run policy. Preserve existing rules except the death-triggered pickup amendment in 06.1.

### 06.1 — Ground loot when death forces an area change (LOCKED)

Owner decision, 2026-12-30: before automatic death-triggered fallback changes the Area, attempt to collect existing eligible floor drops using the current pickup settings/filters and available personal Pack capacity. Retain committed EXP, currencies and collected items. Uncollected drops retain normal area-exit behavior; no recovery mailbox, capacity bypass, forced salvage or new drop rolls. Same-area retry retains its existing floor buffer behavior. First-clear and Rift outcome rules remain unchanged. Apply the same policy in rendered and Simulation Mode; stage pickup and transition safely and prove no duplicate items or rewards on retries.

### 06.2 — Full personal inventory during unattended farming (LOCKED)

Owner decision, 2026-12-30: add an optional setting to pause farming when the personal Pack is full; default remains continue farming. When enabled, pause at the next safe wave boundary, retain legitimate rewards and current progression, display a clear inventory-full reason and allow resuming after inventory management. When disabled, continue XP/currency rewards and normal floor-buffer rules, with a visible inventory-full warning and overflow/lost-drop statistics. No forced disposal, automatic salvage of rejected items, automatic transfer to Shared Stash or recovery capacity increase. Apply the same behavior in rendered and Simulation Mode. Pending implementation details include exact safe boundary, settings persistence, resume semantics and deterministic acceptance tests.

### 07 — Idle AI and combat readability

Preserve the existing three presets, six typed custom-rule slots, class-specific defaults and shared Battle Core. [Tactics evaluator](../../../game/controllers/idle/tactics_evaluator.gd) already returns the first matching rule, selected target, chosen cast, held slots, blocked reason and fallback; [Tactics phase](../../../game/application/simulation/tactics_phase.gd) records the last decision and per-rule match counts. The W15 plan already specifies a menu preview, normal scheduler validation and manual input priority. W13–W14 propose hazard-aware movement thresholds by preset. Do not redesign these mechanics or add Action controls in this Idle release; verify their actual behavior before changing it.

### 07.1 — Combat and AI feedback after a run (LOCKED)

Owner decision, 2026-12-30: add a concise Battle Summary with optional expanded AI and combat details. Use measured damage dealt/taken, kill count, combat duration, DPS derived from recorded data, significant received damage sources, skill use and blocked reasons where recorded. Reuse existing tactics decision evidence. Show a concise result for victory, death or fallback without requiring interaction to continue auto farming; detailed views are opened on demand. Simulation Mode may share this read-only summary. Do not change combat, reward authority or AI decisions for reporting purposes. Avoid unbounded logs and unsupported causal diagnoses. Counter definitions, history limits, trigger boundaries, refresh and final UI remain implementation details.

### 08 — Existing weapon families and build diversity

Keep the existing five professions, fifteen weapon families, per-character/per-family mastery, hybrid stat scaling, learned skill slots and approved respec/economy rules. [W15](../../v1.0.1/roadmap/W15.md) already specifies family mechanics and matched-tier comparisons at authored campaign stages. [D17–D19 and D74](../../v1.0.1/DECISIONS.md) cover mastery and paid skill respec. Do not add new weapon families or replace the tree just to create more builds. Qualification should test all existing families at equivalent gear, level and legal skill investment, compare single-target/AOE/survival/resource use, and fix demonstrably weak or redundant families. The player-facing comparison workflow is separate from engineering fixtures.

### 08.1 — Player build testing workflow (LOCKED)

Owner decision, 2026-12-30: test builds through actual gameplay (Conquest, Farm, Rift) and compare the outcomes using the approved Battle Summary. No dedicated Practice Mode or Build Sandbox in the current Idle scope. Retain legal equipment, skill investment, mastery, respec and rewards. Engineering balance fixtures remain separate from player gameplay and are required for qualifying all 15 weapon families.

### 09 — Boss, farming and pacing

Preserve the eight existing areas, area/level/boss gates, Boss Rematch, Target Farming (D35), and existing retry/fallback policies amended only by 06.1 and 06.2. The [Loop Systems specification](../../v1.0.1/continuous-loop/LOOP_SYSTEMS.md) already calls for area drop lists and a personal best Farm rate; [farm_rates.gd](../../../game/application/farm/farm_rates.gd) measures XP, Gold and Cogs per simulation tick across completed cycles, selecting the highest median XP rate from full five-sample windows. Distinguish this measured XP-rate selector from the Director's existing highest-cleared-area fallback. Verify runtime linkage and actual measurements before modifying either.

### 09.1 — Farming area recommendation (LOCKED)

Owner decision, 2026-12-30: recommend the most efficient eligible cleared Area for the player's selected EXP, Gold or Cogs farming goal using measured per-character Farm rates. Display comparable rates per area and distinguish unmeasured and stale samples. The player decides where to farm; no automatic switching. Retain existing item drop-source/target-farming lists, Director fallback and offline reward source rules. Normalize comparisons to a consistent simulation-time basis; clearly label any estimates at selected speed. The specific sampling freshness policy, UI and qualification remain implementation details. Never invent measurements or increase rewards based on the recommendation.

### 10 — Endgame and Rank II boundaries

Keep the current Idle release through Rank I Lv80 (D33). Rank II unlock criteria remain the previously approved future scope (D30–D32); no Rank II content, advancement, Action mode or PvP implementation is authorized. Preserve EXP Reserve, Farm, Boss Rematch, Void Rift records and legal starts. [W17](../../v1.0.1/roadmap/W17.md) documents the formerly pending reward choice, now resolved by 10.1, and [v101_rift.gd](../../../game/application/composition/v101_rift.gd) contains the corresponding Cogs formula and T3 Silver offer path. The full runtime reward transaction and replay behavior still require qualification.

### 10.1 — Void Rift rewards (LOCKED)

Owner decision, 2026-12-30: keep the current restricted W17 rewards for Idle V1.0.1. Each completed floor pays `2 + floor(floor_id / 2)` Cogs; every tenth floor is a boss floor and also offers one T3 Silver item. Floors 1–10 therefore pay 45 Cogs and one Silver item in total. No new one-time milestone rewards or Gold-quality drops. No Gold currency, XP, mastery, Class Fragments, books, area receipts or bounty rewards from Rift. Farm remains the reliable equipment and progression route. This settles the W17 reward choice, not the runtime verification: qualify exactly-once credit per character/run/floor and the existing pending-item behavior with a full Pack. Rank II/III, Action and PvP remain deferred.

### 11 — Consolidation and delivery order (owner priority locked; plan and team proposed)

Decision groups 01–10 are settled. Group 11 orders the work; it does not reopen those decisions. Consolidated breakdown:

| Keep and verify | Amend existing behavior | Add to the existing systems |
| --- | --- | --- |
| One rewarded Battle Core; Idle with manual skill requests; five professions, fifteen weapon families; Rank I Lv80 ceiling; Conquest, Farm and W17 Rift reward rules. | Four-hour offline cap in both calculation paths; collect eligible ground loot before death forces travel; optional stop after the current wave on full Pack (default: continue). | Five immediately available character slots, one active character, explicit Shared Stash transfers for Gold and Cogs; open-game Simulation dashboard at selected speed; optional Battle Summary details and measured Area suggestions with manual selection. |

**Delivery sequence (owner chose Farm first):**

1. Establish the safety baseline: record a legacy save's owned items, personal balances and rewards; check single-active-character ownership, time accounting, crash/reload and one payment per earned event. Do not convert old wallets into shared money or retroactively alter rewards.
2. First playtest slice (05–06), **Farm:** compare the same run with the battlefield visible and with the dashboard, then close/reopen; confirm identical combat, no double pay and a four-hour cap. Include death-transition pickup and full-Pack handling.
3. Second playtest slice (04), **Roster:** create a second character, switch safely, deposit and withdraw Gold/Cogs, then reload; verify both characters' independent progression, wallet and item ownership. Extend the same checks across all five slots and duplicate professions.
4. Use real run data for Battle Summary and Area recommendations. Verify the fifteen weapon families in legal gameplay, Rift payouts, no duplicate rewards, and actual Windows behavior. Distinguish deterministic checks, physical-device measurements and owner playtest; a green suite is not release approval.

Proposed roles when separately authorized: OC owns scope and integration; gameplay/save developer owns reward and save transactions; UI developer projects existing data without issuing rewards; independent QA checks replay/reload and parity. Owner-device performance and visual acceptance remain separate. No team launch is requested by this document.

### 11.1 — First owner playtest (LOCKED)

Owner decision, 2026-12-30 16:22 ICT: A — Simulation and Farm first. After common save and reward correctness checks, the first Windows playtest must demonstrate unattended farming with the Simulation dashboard, selected speed retained, death/Pack handling and the four-hour offline cap. Five-slot roster switching plus explicit Shared Stash Gold and Cogs transfers follow as the second playtest; neither slice is removed from V1.0.1. Battle Summary, measured area recommendations, existing class/family/Rift qualification and integrated acceptance follow. Confirm the actual rendering/load reduction on device; no performance saving is presumed.

All 15 explicit numbered locks in groups 04–11 are recorded. Groups 01–03 retain the earlier agreed direction. The [consolidated production plan](../plans/2026-12-30-idle-production-plan.md) provides the Keep/Amend/Add map, M0–M4 gates, concrete tests, migration/rollback, branch discipline and a proposed lean team. It is a proposal requiring explicit owner approval before execution.

## 5. Planning guardrails

- No gameplay changes while design is under discussion.
- Do not reopen prior decisions just because older documents are stale.
- Mark proposals and unanswered questions separately from owner decisions.
- Preserve item identities, reward idempotency, deterministic combat and safe save reads.
- Before implementing, produce an owner-reviewed scope, migration approach, acceptance criteria, dependency order and rollback strategy. Treat Windows playtest and release evidence as separate gates.
