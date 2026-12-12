# VOID REBIRTH — Independent Game Design & Technical Architecture Review

Review date: **2026-12-13, Asia/Bangkok**. Repository: [rua-den/void-rebirth](https://github.com/rua-den/void-rebirth). Requested branch: **main**. Review baseline: **fe81408d8295e2ef883b135420c683927fa7d307**.

**Post-review owner action — 2026-12-13:** the owner subsequently selected 1A / 2A / 3A, authorizing Phase 00, Godot 4.7.2 Standard + typed GDScript + Compatibility + GUT 9.7.1, and independent Warrior/Mage progression ownership for this base. The original assessment below remains historical evidence. See the dated [owner record](DECISIONS.md#owner-approval--2026-12-13), [current gates](ROADMAP.md#phase-00-entry-and-exit) and [execution handoff](PHASE00_EXECUTION.md). F00 implementation is now authorized and prepared on a feature branch; target-Windows acceptance and subsequent F01 implementation remain outstanding. This approval closes the missing owner/tooling-selection part of IR-01, not its execution-evidence requirements or the other gameplay findings. Future class switching and monetization remain deferred.

**Historical review verdict: NOT READY / NOT OWNER-AUTHORIZED TO BEGIN PHASE 00.** At the review baseline, the game direction and architectural boundaries were worth pursuing, but the applicable F00/F01 gates were open. Completing the entire gameplay design was not a prerequisite for bootstrap. The review itself updated documentation only. All F00–F16 were **DRAFT**, and decisions lacking owner approval remained unapproved.

Language revision: this is the complete English translation of the review published in commit b476006dd6ba70d8286da929dc33df13d314c163. Finding IDs, severities, evidence, recommendations, approval boundaries and the verdict are unchanged.

## 1. Scope, method and evidence limits

All **25/25 Markdown documents** were read: seven overview documents, 17 feature specifications and the feature index. The baseline GitHub tree contains only these documents: no project.godot, gameplay implementation, CI or test runner. main matched the requested baseline when the review began. The reading snapshot was checked against the GitHub tree using the Git blob SHA of every file: **70,978 bytes and 891 lines** in total. The complete coverage list appears at the end of this report.

The review covered four roles: Senior Game Designer, Game Technical Director, Senior Godot Developer, and QA/Test Architect. Separate gameplay, architecture and QA/workflow analyses were assigned to three agents. The lead reviewer read all source documents, reconciled their findings and checked the documentation changes. These were multiple reviewers within one agent environment, not certification by an external testing organization or evidence of executing Claude Code.

The [previous REVIEW_REPORT][B06] was treated as a historical source. Its verdict was not accepted as proof that this review is correct. Official Godot, OpenAI and Claude documentation supports tool-specific observations; it does not replace measurements of this game. Every source line number below refers to the **pinned baseline**, not the edited document.

Evidence categories:

- **Verified fact:** an observed document statement, a specific omission established by reading the full scope, or a structural check that was actually executed.
- **Inference/risk:** a possible consequence of an implementation or policy choice; not a reproduced runtime defect.
- **Recommendation:** a proposed correction or choice requiring an owner decision. Including it in a specification does not approve gameplay.
- **NOT_RUN:** Godot import, test runner execution, gameplay, rendered smoke checks, benchmarks, playtests and cross-tool Codex/Claude Code execution. Godot was not initialized during this review.

## 2. Assessment by objective

| Area | Independent assessment |
|---|---|
| Gameplay quality | An observable foundation exists: Warrior movement/chaining, Mage center-based casting, conquest followed by farming. Enjoyable combat and a satisfying reward cadence have not been demonstrated. |
| Progression and retention | One map cannot validate the farm-versus-advance trade-off. Item lifecycle, recovery before the first clear and the payoff of leveling remain unresolved. No retention data exists. |
| MVP feasibility | Reasonable for a 2D prototype if it retains one arena, two classes, placeholder art and minimal approved policies. Save/retry/economy work is substantial, not incidental. |
| Architecture | Dependency direction is sound. Early host/composition delivery, stat authority and consistency boundaries need explicit ownership. No implementation exists from which to conclude that overengineering has already occurred. |
| Backlog and parallel development | The explicit DAG is valid. Verification prerequisites, smaller tasks and shared-write assignments need clarification. |
| QA | Many relevant edge cases are identified. The baseline lacks precise expected outcomes and some false-PASS protections. The revision adds acceptance matrices; none has been executed. |
| Codex/Claude Code | Both can share a workflow. Documentation entry points have been added. Operational parity remains NOT_RUN. |
| Target laptop | The 2D direction is plausibly feasible on the stated hardware. Neither 1080p/60 FPS nor an enemy cap is verified. |
| Phase 00 | F00 lacks owner/tooling approval. F01 additionally needs applicable scope approval and contract/data-ownership slices. Implementation is not authorized. |

Severity definitions:

- **P0:** blocks starting the scope under consideration or permits a seriously incorrect readiness conclusion. The only P0 here is a **readiness/authorization gate**, not a production defect.
- **P1:** a gap that could break the core loop, progression consistency or system boundaries; resolve it before the affected feature proceeds.
- **P2:** a specification, verification or work-assignment weakness; resolve it before dispatch or acceptance of the affected milestone.
- **P3:** a minor presentation issue. Findings are not invented merely to populate every severity.

Totals: **1 P0, 8 P1, 8 P2, 0 P3**. P0 labels in the decision register must not be interpreted as a requirement to settle every gameplay decision before F00.

## 3. Findings

| ID | Severity | Finding | Affected gate |
|---|---|---|---|
| IR-01 | P0 | Phase 00 lacks owner approval and pinned technical choices | F00 entry; F01 entry/Phase 00 exit |
| IR-02 | P1 | A bounded inventory has no defined item lifecycle after reaching capacity | F10/F11/F14; F13/F15 integration |
| IR-03 | P1 | Retry economy does not yet guarantee a recovery path before the first conquest | F07/F09/F10/F12/F13/F15 |
| IR-04 | P1 | Reward commits, ownership and checkpoints lack a cross-system consistency invariant | F01 ownership slice; F10/F12/F13/F15 |
| IR-05 | P1 | Application host/composition has no explicit delivery owner before first combat | F03/F04; F05/F06/F07 consumers |
| IR-06 | P1 | Combat/stat/HP semantics are insufficient for agents to implement the same behavior | F02/F03/F05/F06/F11/F12 |
| IR-07 | P1 | Idle-session pause/minimize/suspend/backlog policy is undefined | F03 live adapter and consumers |
| IR-08 | P1 | Endless farm bounds entities but not retained history, state or save growth | F09/F10/F12/F13/F15/F16 |
| IR-09 | P1 | Farm-versus-advance validation exceeds the one-map MVP scope | GAME_DESIGN, D08, F15/F16 |
| IR-10 | P2 | F01 risks freezing too many contracts too early | Phase 00/F01 |
| IR-11 | P2 | Mage/Warrior comparison has a hidden verification prerequisite | F06 acceptance |
| IR-12 | P2 | T02 tasks are too broad; PASS evidence needs tighter linkage to the integration candidate | Task dispatch/integration |
| IR-13 | P2 | Bootstrap can falsely pass when no tests are discovered or only headless smoke runs | F00 |
| IR-14 | P2 | The shared workflow lacks tool entry points and operational parity evidence | Agent setup/handoff |
| IR-15 | P2 | The hardware target is not yet a measurable workload/budget contract | D08/D11; F04–F07/F16 |
| IR-16 | P2 | F16 could introduce a second tuning source or exceed file ownership | F16 |
| IR-17 | P2 | Boss behavior, readability and meaningful choice lack concrete playtest oracles | D08/D15; F07/F14/F15/F16 |

### IR-01 — P0: Phase 00 is not authorized to start

**Verified fact:** [INDEX, lines 3 and 25][B25] keeps every feature DRAFT. [DECISIONS, lines 27 and 33–37][B02] has no engine/tooling approval record. [ROADMAP, lines 7 and 19][B07] defines Phase 00 as F00 followed by F01. The user authorized only review and documentation updates for this task.

**Consequence:** finishing the review does not make F00 READY. F00 needs an exact engine patch/distribution, renderer, runner/tool version, local/CI execution contract and owner approval. F01 needs verified F00, scope approval, the D11 contract slice and the minimum D07 ownership/data slice.

**Documentation change:** ROADMAP now separates F00 entry, F01 entry and Phase 00 exit. D01–D06 and other gameplay slices gate their applicable consumers; they do not require the entire game to be designed before an empty-project bootstrap. **Closure remains open:** only the owner can approve these choices. No approval was created by this review.

### IR-02 — P1: a full inventory can make future loot ineffective

**Verified fact:** [D06, line 22][B02] proposes a bounded inventory and rejection of items when full. [F10, lines 22–29][B18] covers capacity/overflow, while [F11, lines 6 and 22][B19] covers equip/unequip. None of the 25 documents defines disposal or replacement, while [F09][B17] allows indefinite farming.

**Conditional risk:** if the owner selects finite capacity plus rejection without a way to reduce total owned items, inventory and equipment slots can both become saturated. Equipping an item does not delete the old item. This is not a reproduced runtime bug.

**Recommendation:** add **D14, unapproved**, to select a minimal item lifecycle, such as explicit discard or atomic replacement, or deliberately accept the limitation. Do not silently add shops, currencies or crafting. Acceptance must cover full inventory → legal action → outcome, cancellation/failure, equipped items, and prevention of item loss or duplication. F10 uses an ownership fixture before F11 exists; live integration is verified in F15, avoiding an F10 ↔ F11 dependency cycle.

### IR-03 — P1: recovery from a failed first conquest is not guaranteed

**Verified fact:** farm is for a conquered area ([F09, lines 6 and 29][B17]). Wave/attempt restart and reward entitlements remain candidates ([D02/D03/D06, lines 18–22 and 33][B02]).

**Conditional risk:** if retries yield no new rewards, an underpowered player may repeatedly die without a progression path. If every retry grants fresh rewards without restriction, repeating a failed wave or boss could outperform farming. Neither outcome has been shown to occur.

**Recommendation/gate:** the owner must settle the restart point, retry HP, retained rewards, the meaning of a new attempt and recovery before the first clear as one policy. Test an underpowered fixture and a legitimate retry fixture while still preventing rewards from duplicate events. Do not automatically allow pre-conquest farming, auto-respawn or a change to the 30-wave structure.

### IR-04 — P1: atomic save files do not guarantee consistent progression

**Verified fact:** [D02][B02] preserves committed rewards; [D06/D07][B02] combine per-kill delivery with safe checkpoints. [F10][B18] and [F12][B20] apply separate effects. [F13, lines 22–29][B21] requires temp/replace/roundtrip behavior but does not define whether a commit is in memory or durable on disk. Profile/class ownership is also unresolved.

**Risk:** a snapshot could include an item but omit EXP or its receipt, or contain an unlock without the corresponding checkpoint. Writing a structurally valid file does not establish that all fields represent one consistent gameplay boundary. Switching Warrior/Mage could unintentionally share or separate inventory, level and unlock state according to an agent's assumption.

**Recommendation:** D07 must specify field ownership, checkpoint timing, the loss window and success acknowledgement. Application coordinates a consistent snapshot of items, EXP, level, equipment, unlocks, checkpoint and consumed entitlement identity; the exact preserve/rollback policy remains an owner decision. F13/F15 now include fault points after death, each effect, unlock and receipt updates, and before/after temp write and replacement, plus class-switch/reload, corrupt, unsupported-version and full-storage cases. A local snapshot is sufficient for the MVP; an event store or distributed transaction framework is not required.

### IR-05 — P1: host and composition delivery occur too late in baseline ownership

**Verified fact:** [ARCHITECTURE, lines 9–10][B01] assigns simulation clock and command routing to application. [F03, lines 15–16][B11] lists only domain paths. [F05, line 15][B13] describes going through F03. [F15, lines 15–16][B23] owns composition, although Phase 01 already needs a runnable debug arena ([ROADMAP][B07]).

**Risk:** each controller or debug scene could create its own tick loop or initialization path, leaving F15 to combine divergent systems. Shared-file serialization already exists in the baseline; the missing elements are the delivery owner and timing, not the entire coordination process.

**Proposed correction:** F03 delivers a minimal application host and clock adapter; pure rules receive explicit steps. F04 delivers the first composition increment through one Orchestrator-assigned writer. F05/F06 submit intents through that host; F15 extends integration. No generic bus, DI container or custom physics framework is added. The proposed technical boundaries remain DRAFT documentation.

### IR-06 — P1: combat/stat behavior lacks a common set of expected outcomes

**Verified fact:** [F03][B11] does not select attack-delivery/collision semantics. [F05, line 34][B13] leaves pursuit versus patrol unresolved. [F06, line 26][B14] requires an approved center tolerance. [F11, lines 15 and 29][B19] names an HP policy, but D09 only specifies modifier mathematics. [F12, lines 15–26][B20] does not define which stats leveling changes or its HP effect.

**Risk:** agents could choose different instant/projectile behavior, damage at attack start versus impact, or absolute/proportional/healing HP rules. Repeated equipment swaps could accidentally heal; level and gear could recalculate stats twice. These are unresolved choices, not requirements to add projectiles or knockback.

**Recommendation:** **D15, unapproved**, separates combat and progression slices. F02 remains the final-stat/HP authority; F11/F12 supply approved contributions. Define rounding/clamps, mutation timing, current-HP rules, behavior for dead actors, and same-step damage/equip/level outcomes. The core slice is needed before its first consumer; a generic modifier engine is not required in F01.

### IR-07 — P1: idle-session time is undefined when normal application execution is interrupted

**Verified fact:** none of the 25 documents defines pause/menu/focus/minimize/OS-suspend behavior. [ARCHITECTURE, lines 23 and 29][B01] mentions fixed steps and bounded updates; [GAME_DESIGN, line 43][B04] does not authorize offline rewards.

**Risk:** continuing in the background, pausing or catching up after sleep changes both the experience and the economy. A large elapsed-time delta does not constitute owner approval for offline progression.

**Recommendation:** **D16, unapproved**, selects behavior for each application state, backlog handling and the relationship between simulation time and real time. The live adapter needs approved expected outcomes before implementation. Test cooldowns, spawns, HP, rewards, save acknowledgement and command availability across pause/resume or stalls. This policy is not required merely to create an empty project in F00.

### IR-08 — P1: bounded enemies do not make indefinite farming safe

**Verified fact:** [F09, lines 26–29][B17] only requires no unbounded entities. Stable idempotent entitlements are required by [ARCHITECTURE, lines 24 and 29][B01]. The baseline does not define receipt retention or save-growth limits.

**Risk:** storing every killed-spawn or consumed-reward ID forever can grow RAM and saves indefinitely despite a constant live-enemy cap. Queues and logs may accumulate as well. No leak has been measured.

**Recommendation:** owner/technical contracts must define run/attempt/cycle scope, retention/compaction and stale-work rejection. Bound active/retained nodes, pending spawns, command/event backlogs, receipts/history, logs and serialized save state. After compaction/reload, replay an old event and a legitimate new event. F09 proves bounds only for its own state; F15/F16 check the complete system with real F10/F12/F13 implementations. A lifetime journal is not the default requirement.

### IR-09 — P1: the MVP cannot validate the product's farm-versus-advance choice

**Verified fact:** [GAME_DESIGN, lines 12, 25, 27 and 37][B04] identifies farm/advance as a choice. Line 31 permits only one playable area, and [F08, lines 8 and 26][B16] prevents launching the placeholder.

**Consequence:** an unlock indicator is not a choice between two challenges with different risk/reward profiles. Completing one seeded scenario cannot demonstrate retention, build depth or a reason to return the next day.

**Documentation change:** preserve the one-map MVP and limit validation claims to readability, useful reward/gear feedback, understandable failure, retry and conquest-to-farm continuity, and short-term willingness to replay. Cross-area progression and retention need a separately approved milestone. Do not silently add a map, skill tree or rebirth system to make the pillar appear complete.

### IR-10 — P2: F01 can become a full-system design exercise before the prototype

**Verified fact:** [ARCHITECTURE, lines 16–27][B01] groups Definition, Runtime, Command, Event, Progression, RNG and Save into the F01 freeze. [F01, line 22][B09] has one broad schema/fixture task. [DECISIONS, line 33][B02] already permits slices but does not clearly map deliverables to consumers.

**Proposed correction:** register four slices: first combat, run/wave/farm, reward/progression and durable checkpoint. Phase 00 delivers only the immediately needed core plus minimum D07 identity/ownership. Unused save/economy specifics remain pending. Each slice records its owner, version, approved references, fixture and consumers. Completing the F01 core does not approve all future contracts.

### IR-11 — P2: F06 has a verification prerequisite outside the implementation DAG

**Verified fact:** [F06, line 11][B14] depends on F03/F04, while lines 22, 29 and 34 require a Warrior comparison. [FEATURE_BREAKDOWN, line 29][B03] permits F05/F06 to proceed in parallel.

**Proposed correction:** preserve parallel implementation. F06's comparative criterion waits for a versioned, verified F05 fixture and reports BLOCKED when it is missing. Mage-only local smoke is not full F06 verification. F15/F16 repeat the comparison in actual integration. This is a verification edge, not a cycle or a reason to introduce a runtime dependency between controllers.

### IR-12 — P2: task IDs exist, but work packages remain too broad

**Verified fact:** the baseline has **51 unique task IDs**, three per feature. [F04][B12] T02 combines spawning, AI, lifecycle counts and smoke checks; [F13][B21] T02 combines DTO, I/O, loading and recovery. The handoff already requires owned paths and an exact tested SHA ([REVIEW_HANDOFF, lines 15–37][B05]).

**Proposed correction:** retain the original IDs, narrow T02 and use T04+ for reviewable slices with explicit acceptance order. Before dispatch, assign the file allowlist, contract version, prerequisites, fixtures and integration owner. Rebase, conflict resolution or dependency changes require verification of the new candidate. A PASS for an older SHA does not transfer to untested integration. No additional feature inventory or orchestration framework is required.

### IR-13 — P2: bootstrap needs false-PASS controls beyond intentional failure

**Verified fact:** [F00, lines 26–29][B08] includes an intentional failing test but does not specify zero-test discovery, timeout/hang, wrong engine version or clean-cache import. Headless scene smoke does not demonstrate that the renderer works on Windows.

**Proposed correction:** separate import, runner, headless startup and rendered Windows startup. Zero discovered tests, skipped execution, missing/wrong engine and timeout must never yield PASS. Keep the negative fixture separate from the normal suite and still execute it as a control. D11 must select the exact command/tool contract; this review invents neither executed commands nor a runner version.

### IR-14 — P2: the shared workflow has no demonstrated Codex/Claude Code parity

**Verified fact:** [REVIEW_HANDOFF][B05] already defines a shared role/result protocol, but the baseline contains no root instruction entry points or adapter/parity evidence.

**Documentation change:** add root AGENTS.md pointing to the canonical handoff and CLAUDE.md importing the same file. The import avoids relying on direct AGENTS discovery being enabled in a particular Claude version/environment; official references appear below. Do not duplicate gameplay rules into two separate sets.

**Still open:** after setup is authorized, each tool records its version, loaded instructions, working directory, OS/shell and results for the same positive/negative fixtures. Compare behavior and the evidence schema; identical code or prose is not required. This review did not execute both tools to establish parity.

### IR-15 — P2: 1080p/60 is not yet a benchmark contract

**Verified fact:** [GAME_DESIGN, line 39][B04], [D08][B02] and [F16][B24] acknowledge that the target is unmeasured. Workload, cap, duration, budgets and actual CPU/power/driver details are missing.

**Recommendation:** pin the environment and normal/boss/stress/long-farm workloads. Measure frame-time tails, simulation progress, RAM/VRAM and state/save growth alongside FPS. A rendered Windows release/exported build provides laptop GPU/frame-time evidence; headless throughput is a separate evidence category. Preserve the F04–F07 early profiling already required by the baseline instead of delaying all measurements until F16.

### IR-16 — P2: tuning must retain one canonical source of values

**Verified fact:** [F16, line 16][B24] owns game/content/balance/, while class/wave/item/equipment/progression data belongs to other features ([F05][B13], [F06][B14], [F07][B15], [F10][B18], [F11][B19], [F12][B20]).

**Risk:** a balance override could duplicate authored values, or a tuning agent could edit another owner's files without coordination. The baseline does not show that either has happened.

**Proposed correction:** F16 receives a temporary, serialized path assignment for the existing authoritative definition. Do not create a directory or override merely because the proposed tree includes balance. Changing a mechanic requires a new decision; approved tuning must rerun affected regressions.

### IR-17 — P2: boss behavior and meaningful progression need player evidence

**Verified fact:** [F07, lines 6, 22 and 26][B15] primarily defines the boss through wave 30 and terminal events. [GAME_DESIGN, line 37][B04] proposes measurements, but [F14, line 34][B22] and [F15, lines 26 and 34][B23] do not provide sufficiently concrete usability/playtest oracles.

**Recommendation:** D08/D15 should approve an observable boss fixture, understandable failure feedback and pacing. A stat-only boss remains an option; a telegraph or skill system is not automatically added. Once combat and then gear are available, observe whether players identify targets, explain deaths, describe gear/level effects and choose to retry. F14 checks 1080p, the declared input/window support matrix, stale screens, repeated clicks and failure feedback. Thresholds require owner approval; do not invent a retention score.

## 4. Gameplay, progression and scope: what should be validated?

There is no evidence that the game is already enjoyable or that it has failed. Its design strengths are two recognizable class behaviors in a shared arena, modest combat-asset requirements and player-controlled map advancement. A key risk is that observation may outweigh decision-making: if gear merely increases numbers, leveling has no meaningful payoff and the next map cannot be played, much of a session could become waiting.

| Milestone | Evidence to collect within the current scope | Unsupported inference |
|---|---|---|
| Combat F05/F06 | Players recognize patrol/chaining versus center casting and can read targeting, damage and death | The classes are balanced or offer build depth |
| Rewards/gear F10–F12 | Rewards have observable effects; full-inventory policy does not accidentally block progression; players understand their retry options | An affix tree, shop or crafting system is required |
| Boss/conquest F07/F15 | The 30-wave flow works; boss payoff and failure/retry are understandable under approved rules | One seeded clear validates pacing for all players |
| Farm/save F09/F13/F15 | Stable difficulty, correct stop/reload behavior, and rewards that retain meaning within approved scope | Offline retention or a real trade-off between farming and advancing to another map |
| Validation F16 | Fixture-based pacing/class metrics and player observations with explicit limitations | D1/D7 retention or market success |

**Retain the scope:** one arena, Warrior/Mage, canonical 30 waves, a distinct farm mode, basic inventory/equipment/EXP, minimal HUD and checkpoint persistence if D07 is approved. Short debug fixtures are allowed but do not replace canonical tests.

**Keep outside the MVP:** a second playable map, evolution forms, wings, rebirth, additional classes, action mode, offline rewards, monetization, multiplayer, complex affixes/crafting and a final-art pipeline. Core-loop gaps should be resolved through minimal policies or explicit scope decisions, not spontaneous new systems.

Do not estimate a schedule in weeks from a 17-feature inventory. Actual effort depends on save/retry policy, actor workload, the input/support matrix and the visual quality selected by the owner.

## 5. Architecture and parallel development

**Verified baseline strengths:** 17 features and **51 explicit dependency edges**, with no cycle or unknown dependency ID; the three dependency representations agree. The original proposed subtrees have no cross-feature prefix collisions. Domain/presentation/persistence dependency direction, Resource/runtime separation, shared-file serialization and restrictions on unnecessary ECS/DI/network frameworks are already present.

This does not prove parallel implementation is safe: schemas and runtime semantics can conflict even when files do not overlap. Proposed minimal responsibilities:

| Authority | Delivery/consumer | Boundary |
|---|---|---|
| Content/contract custody | F01, extended by slice | Define only interfaces currently needed; do not invent unapproved economy/save schemas |
| HP/final stats | F02; F11/F12 supply contributions | One authority; formulas and HP timing follow D09/D10/D15 |
| Step/command/run-generation host | F03 | Separate clock adapter; pure rules accept explicit steps; no custom physics engine |
| Spawning and initial composition | F04 | One shared-composition writer; controllers reuse the accepted host |
| Reward/checkpoint consistency | Application coordinates F10/F12/F13 | One approved consistency boundary; atomic file I/O does not replace gameplay invariants |
| Complete loop | F15 | Extend already running systems; do not postpone the first wiring until F15 |
| Tuning | F16 receives the applicable path assignment | Do not duplicate authoritative authored values |

F05/F06/F07 may implement in parallel after their prerequisites. F06 comparison waits for a verified F05 fixture. F10/F12 may work in parallel after the shared entitlement contract is approved, using contract fixtures for unavailable consumers and verifying live integration in F15. F10 does not wait for the F11 implementation because F11 already depends on F10. Likewise, F04 uses its own spawn-accounting fixture instead of waiting for F07; F02 tests pure rules first, with actual application-host rejection checks in F03/F15.

Orchestrator assigns one writer for project configuration, CI, shared contracts, fixtures and composition. Worktrees, writable test saves, logs/evidence and process state must be isolated. A contract change or conflict resolution that changes the candidate requires evidence for the new SHA. A compatible interface fixture is not proof that a future feature already works.

## 6. QA: minimum evidence required after implementation is authorized

| Verification category | Critical cases | Current status |
|---|---|---|
| Bootstrap | Clean import; normal/intentional failure; zero tests; timeout; wrong version; separate headless and rendered startup | NOT_RUN |
| Pure contracts/combat | Nested mutation isolation; invalid/non-finite data; exact/overkill damage; dead/invalid targets; range/cooldown/tie/order | NOT_RUN; expected outcomes remain pending |
| Run lifecycle | Pending spawn with live=0; deferred/failure accounting; 29→30; same-step boss/player death; stop/retry/stale callbacks | NOT_RUN |
| Progression | Full inventory; approved disposal/replacement; duplicate versus new attempt; rejected loot plus EXP; equip/level/damage ordering | NOT_RUN; D14/D15 are unapproved |
| Persistence | Profile/class ownership; receipt/progression consistency; every crash boundary; corrupt/unsupported/full storage; valid recovery | NOT_RUN |
| UI/playtest | Repeated clicks; obsolete profile/actor screens; actual failure feedback; input/readability; reasons to retry | NOT_RUN |
| Long-run performance | Active and retained state, queues/receipts/log/save size, p95/p99 frame time, simulation time and resume | NOT_RUN |
| Tool parity | Both tools load the same rules/task manifest and preserve the same failure/evidence contract | NOT_RUN |

Every test needs an expected outcome derived from approved decisions. Adding a test-plan sentence is not executed coverage. Negative fixtures, missing tools or skipped execution cannot be converted into PASS. Recovery/persistence tests use isolated data, never a player's real save.

## 7. Feasibility on RTX A1000 Mobile, 4 GB VRAM and 32 GB RAM

**Technical inference:** 2D stickman combat, a flat arena and bounded effects are a reasonable direction to prototype on this laptop. **Unverified:** the exact CPU, driver, power/TGP/thermal behavior, actual workload and 60 FPS performance. GPU and RAM labels alone do not justify an enemy-count promise.

Godot identifies Compatibility as a suitable starting point for 2D games that do not require advanced rendering features. It is a **D11 candidate**, not a selected renderer or a VOID REBIRTH benchmark ([Godot renderers](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)). Godot also states that hardware needs depend on scope, renderer, resolution and settings, and recommends testing the actual project on target hardware ([system requirements](https://docs.godotengine.org/en/stable/about/system_requirements.html)).

**Recommended measurements after approval:** normal, boss/adds if approved, stress and sustained-farm workloads, with actor count, spawn rate, effects, HUD, inventory and save load recorded. Use a rendered Windows release/exported build. Record CPU/GPU/driver, engine/renderer, resolution, VSync/frame cap, AC/power mode, background workload, warm-up, duration and repeated runs. Report mean FPS, p95/p99 frame time, hitches, CPU/GPU timing where available, RAM/VRAM and queue/receipt/save growth. Mark unavailable counters explicitly.

60 FPS mathematically corresponds to approximately **16.67 ms per frame**; this is not an approved percentile budget. Fixed-step simulation can slow under overload when physics steps per frame are capped, so measure simulation progress alongside frame time ([ProjectSettings](https://docs.godotengine.org/en/stable/classes/class_projectsettings.html#class-projectsettings-property-physics-common-max-physics-steps-per-frame)). Headless results do not establish GPU performance.

Before adding spatial partitioning, pooling or multithreading, measure whether targeting/updates, draw/material changes, transparency/effects or state retention is the actual bottleneck. Sensible material/texture reuse and restrained visual noise are inexpensive candidates. Godot explains batching and state-change costs in [GPU optimization](https://docs.godotengine.org/en/stable/tutorials/performance/gpu_optimization.html). Neither a move to 3D nor paid tooling is required.

## 8. Codex and Claude Code: what compatibility means

The baseline already defines a canonical role/task/result contract. The revision adds **AGENTS.md** and **CLAUDE.md → @AGENTS.md**, with workflow details retained in REVIEW_HANDOFF. The [OpenAI guide](https://developers.openai.com/codex/guides/agents-md/) describes project instruction discovery; the [Claude Code guide](https://code.claude.com/docs/en/memory) describes CLAUDE/AGENTS files and imports. Discovery depends on version/configuration. Entry points alone do not demonstrate that two actual sessions loaded the correct instructions.

The proposed compatibility standard is the same approved decisions, base/prerequisite SHAs, owned paths, fixtures, command outcomes and result fields. Models need not produce byte-identical files, code or prose. If native subagent capabilities differ, use sequential role handoffs and state the independence limitation. The receiving agent inspects the current source rather than trusting the previous agent's summary.

After setup is authorized, run the same positive fixture and negative controls with each tool: intentional failure, zero tests, missing/wrong engine, timeout, unresolved decision and an exact-SHA handoff. A tool without Windows/GPU access reports NOT_RUN for that evidence; Linux headless success cannot substitute for it. Do not introduce a paid-service dependency or role-skill framework during this review.

## 9. Final Phase 00 verdict

| Gate | Minimum condition to proceed | Status after review |
|---|---|---|
| Start F00 | Owner-approved F00 scope; exact D11 engine/tooling/renderer/test contract; assigned base, paths and verifier | **BLOCKED; no approval** |
| Start F01 | Verified F00; approved F01 scope; D11 core contracts and minimum D07 identity/ownership; only D15 slices actually required by the current interface | **BLOCKED; prerequisites unavailable** |
| Exit Phase 00 | Executed evidence for F00 and core F01; explicit deferred-slice registry and next-consumer gates | **NOT_RUN** |
| Begin gameplay | Separate authorization and the next feature's applicable D01–D16 slices | **Not authorized** |

The shortest path is a separate F00/tooling decision followed by the F01 core. Rebirth, evolution, offline progression, the entire economy and every D01–D10 decision need not be finalized to start an empty-project bootstrap. Conversely, owner approval of F00 does not automatically authorize gameplay or Phase 01.

## 10. Documentation changes and remaining open issues

| Document group | Review changes |
|---|---|
| DECISIONS | Expanded commit/ownership/HP/payoff questions; added D14 item lifecycle, D15 combat/stat semantics and D16 session time; all remain candidates |
| GAME_DESIGN | Separated the product loop from one-map validation limits; added recovery questions and earlier playtests |
| ARCHITECTURE + F01–F04 | Staged contracts; one stat/HP authority; host and composition delivery before first combat |
| F05–F12 | Smaller tasks, conditional expected outcomes, comparison/fixture prerequisites, and retry/overflow/HP/lifecycle/bounded-state coverage |
| F13–F16 | Crash-point matrix, UI behavior, full-loop verification, rendered benchmarks and state-growth checks |
| ROADMAP/FEATURE_BREAKDOWN/INDEX | F00/F01 gates and verification prerequisites; unchanged implementation DAG and DRAFT statuses |
| REVIEW_HANDOFF + root entry points | One workflow, serialized shared-path assignments, exact-SHA retesting and tool-parity evidence boundaries |
| REVIEW_REPORT | Preserved historical review with a link to this independent review |
| INDEPENDENT_REVIEW | This report, its evidence and final verdict |

**Addressed at the documentation level:** missing delivery ownership, implicit verification gates, overly broad tasks/acceptance criteria, traceability and limits on claims. **Gameplay blockers remain open:** inventory/retry/save/HP/lifecycle choices, numeric workload/balance targets and owner approval. Updating a proposal is not a runtime fix, approval or PASS.

### Documentation validation recorded for the review

The following results were recorded for the original documentation revision in commit b476006dd6ba70d8286da929dc33df13d314c163. The English translation preserves this historical evidence. A Python static checker and git diff --check completed with exit code 0. A second independent consistency read checked hidden dependencies, shared ownership and approval gates.

| Executed check | Result |
|---|---|
| Coverage and source integrity | All 25 baseline files read in full; all 25 Git blob SHAs matched the GitHub tree; 70,978 bytes and 891 lines |
| Diff scope | 25 existing Markdown files updated; three new Markdown files: AGENTS.md, CLAUDE.md and INDEPENDENT_REVIEW.md; 28 Markdown files total; no project.godot or gameplay files created |
| Feature/decision status | All 17 features retain their original DRAFT status line; B01–B05 unchanged; D01–D16 remain in the candidate register; no new owner approval |
| Dependencies | All 51 implementation edges preserved; specifications, breakdown and index agree; no cycle; adding the F06→F05 verification edge is also acyclic |
| Task IDs | 82 unique IDs; all 51 original IDs retained; added tasks remain DRAFT |
| Links/format | 141 relative Markdown links and heading targets valid; consistent table columns; clean git diff --check |
| Findings | 17 unique IDs: 1 P0, 8 P1, 8 P2 and 0 P3 |
| Shared paths/prerequisites | F03 host; one writer at a time for F04/F15 composition; backward waits F02→F03, F04→F07 and F10→F11 replaced by contract fixtures, with live integration checked at the proper stage |

These are documentation-validation results. Engine/runtime/rendering/performance/playtest/tool-parity checks remain NOT_RUN. Structural checks do not make a feature VERIFIED or establish gameplay PASS.

## 11. Coverage: all 25 baseline documents

| # | Document | Coverage |
|---|---|---|
| 01 | [docs/ARCHITECTURE.md](ARCHITECTURE.md) | Read in full; [baseline][B01] |
| 02 | [docs/DECISIONS.md](DECISIONS.md) | Read in full; [baseline][B02] |
| 03 | [docs/FEATURE_BREAKDOWN.md](FEATURE_BREAKDOWN.md) | Read in full; [baseline][B03] |
| 04 | [docs/GAME_DESIGN.md](GAME_DESIGN.md) | Read in full; [baseline][B04] |
| 05 | [docs/REVIEW_HANDOFF.md](REVIEW_HANDOFF.md) | Read in full; [baseline][B05] |
| 06 | [docs/REVIEW_REPORT.md](REVIEW_REPORT.md) | Read in full; [baseline][B06] |
| 07 | [docs/ROADMAP.md](ROADMAP.md) | Read in full; [baseline][B07] |
| 08 | [docs/features/F00-bootstrap.md](features/F00-bootstrap.md) | Read in full; [baseline][B08] |
| 09 | [docs/features/F01-content-contracts.md](features/F01-content-contracts.md) | Read in full; [baseline][B09] |
| 10 | [docs/features/F02-combat-health.md](features/F02-combat-health.md) | Read in full; [baseline][B10] |
| 11 | [docs/features/F03-targeting-movement.md](features/F03-targeting-movement.md) | Read in full; [baseline][B11] |
| 12 | [docs/features/F04-arena-spawn.md](features/F04-arena-spawn.md) | Read in full; [baseline][B12] |
| 13 | [docs/features/F05-warrior-idle.md](features/F05-warrior-idle.md) | Read in full; [baseline][B13] |
| 14 | [docs/features/F06-mage-idle.md](features/F06-mage-idle.md) | Read in full; [baseline][B14] |
| 15 | [docs/features/F07-conquest-waves.md](features/F07-conquest-waves.md) | Read in full; [baseline][B15] |
| 16 | [docs/features/F08-world-selection.md](features/F08-world-selection.md) | Read in full; [baseline][B16] |
| 17 | [docs/features/F09-endless-farm.md](features/F09-endless-farm.md) | Read in full; [baseline][B17] |
| 18 | [docs/features/F10-loot-inventory.md](features/F10-loot-inventory.md) | Read in full; [baseline][B18] |
| 19 | [docs/features/F11-equipment.md](features/F11-equipment.md) | Read in full; [baseline][B19] |
| 20 | [docs/features/F12-exp-leveling.md](features/F12-exp-leveling.md) | Read in full; [baseline][B20] |
| 21 | [docs/features/F13-persistence.md](features/F13-persistence.md) | Read in full; [baseline][B21] |
| 22 | [docs/features/F14-hud-selection.md](features/F14-hud-selection.md) | Read in full; [baseline][B22] |
| 23 | [docs/features/F15-vertical-slice.md](features/F15-vertical-slice.md) | Read in full; [baseline][B23] |
| 24 | [docs/features/F16-balance-performance.md](features/F16-balance-performance.md) | Read in full; [baseline][B24] |
| 25 | [docs/features/INDEX.md](features/INDEX.md) | Read in full; [baseline][B25] |

External tool references were consulted on 2026-12-13: Godot renderers, system requirements, command-line tutorial, ProjectSettings, GPU optimization and Resource; the OpenAI AGENTS guide; and the Claude Code memory/instruction guide. Stable documentation is a reference at the review date, not an engine pin for D11. The [Godot CLI guide](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html) distinguishes import/headless/scene commands; [Resource](https://docs.godotengine.org/en/stable/classes/class_resource.html) supports the nested-mutation isolation checks. Actual execution commands and exact APIs must be checked against the version selected by the owner.

[B01]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/ARCHITECTURE.md
[B02]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/DECISIONS.md
[B03]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/FEATURE_BREAKDOWN.md
[B04]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/GAME_DESIGN.md
[B05]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/REVIEW_HANDOFF.md
[B06]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/REVIEW_REPORT.md
[B07]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/ROADMAP.md
[B08]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F00-bootstrap.md
[B09]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F01-content-contracts.md
[B10]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F02-combat-health.md
[B11]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F03-targeting-movement.md
[B12]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F04-arena-spawn.md
[B13]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F05-warrior-idle.md
[B14]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F06-mage-idle.md
[B15]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F07-conquest-waves.md
[B16]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F08-world-selection.md
[B17]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F09-endless-farm.md
[B18]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F10-loot-inventory.md
[B19]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F11-equipment.md
[B20]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F12-exp-leveling.md
[B21]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F13-persistence.md
[B22]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F14-hud-selection.md
[B23]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F15-vertical-slice.md
[B24]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F16-balance-performance.md
[B25]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/INDEX.md
