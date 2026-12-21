# VOID REBIRTH · Independent full engineering audit


**Decision: HOLD public release and W3. Conditional GO for owner-authorized W2 stabilization only.**  
**Audited source**: [develop/v1.0.1 at c5d607a93b51](https://github.com/rua-den/void-rebirth/commit/c5d607a93b5107b9cbc57f68806433d3d6399726), tree `b68fc442b1fcc5d56888ae20d16e24aaa60bd492` · **18 December 2026** · **Technical report language:** English.


This one file contains all deliverables: executive decision, source/requirements audit, prioritized findings, summarized independent runtime evidence, architecture and debt, test gaps, scope-limited verdicts, and per-file source coverage. No raw logs, private paths, actual user saves, or additional artifacts are required to interpret it. References to source use the *audited* commit, not the later commit that may publish this report.


**Start here:** [Findings](#findings) · [What actually ran](#validation) · [Combat](#s05) · [Save safety](#s09) · [Roadmap](#s18) · [18 verdicts](#s19) · [67 traceability entries](#traceability) · [file coverage](#coverage).


<a id="s00"></a>

## 00. Engineering decision: HOLD the release, keep the shared combat core


The development branch does launch as the rewarded W2 Base on the tested Linux engine. Real button handlers equip the first weapon, enter battle, earn XP, swap Sword to Wand and return to menu. All five weapons use one authoritative combat path; earned currency belongs to the earning character. The blocking problem is elsewhere: two legitimate W2 processes can use the same save directory and overwrite newer progress. A fresh character can also permanently lose the ability to enter battle by salvaging every available weapon, and earned attribute points have no playable spending path.

**HOLD public release, W3 feature expansion and play using a valued save.** GO for narrowly scoped W2 stabilization only, if separately authorized. This is a review, not implementation permission. Continue only with one synthetic/copy profile and one running process. Before any valued single-instance play, make an independent backup of both closed files. If multiple processes are already open, focusing or normally quitting either can publish a whole profile: preserve existing files before deciding how to recover. No owner incident was observed; no owner save was read.

### Why green CI is not enough

- Existing [exact revision CI](https://github.com/rua-den/void-rebirth/actions/runs/50270083220): independently downloaded, hash-verified JUnit and tested identities for 55 suites, 1,225 passes, 71,615 assertions, three smoke logs and six expected-negative controls. The second process, last recoverable item, normal point-spend path and native visuals are not certified by those numbers.
- Fresh unmodified 4.7.2 canonical run: 16 suites/475 cases/8,098 assertions completed; the 17th stopped at the fixed 120 s F07 deadline. No failing damage assertion was returned. Do not call this a fresh all-green run. Fresh raw 4.8: 84/84 distinct focused tests in 13 scripts, 9,497 assertions, including the seeded 30-wave fixture, in addition to clean import/start/cold tests. Not a 4.8 canonical, Windows, pixel, or player pacing pass.
- A 4.8 cold shutdown showed two named audio objects still retained, later isolated to a playing-ambient/immediate-exit timing case on both engines; eight warm cycles returned to 127 menu nodes and zero orphan nodes. No sustained memory leak or native FPS bottleneck established.

The 1,978-path ledger separates 216 main-linked scripts from 45 further game scripts and from evidence, resources and tests. Each of the 261 game/theme scripts has a file-specific semantic note. Coverage is not a claim that all code branches or all 1,978 files were run. See [findings](#findings), [requirements](#traceability), [evidence](#validation), [18 decisions](#s19) and the [approval-only roadmap](#s18).


Pinned sources: [profile_save_store.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/profile_save_store.gd) · [v101_profile_items.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/v101_profile_items.gd) · [attribute_allocation.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/attribute_allocation.gd).


<a id="findings"></a>

### Prioritized findings · complete register


**Ten confirmed items: P0 1 / P1 2 / P2 5 / P3 2. Four are player-facing product defects (SAVE-001, INV-001, PROG-001, UI-001).** The other six are engineering findings: two test defects, one qualification gap, two technical-debt items, one offline-tool defect. An import default changing is not counted as a separate game bug; audio retention is an unresolved signal, not an eleventh confirmed finding.


| ID / severity | Problem | Impact / evidence | Smallest next action | Effort / priority |
|---|---|---|---|---|
| SAVE-001 · P0 | Second live instance can permanently erase newer committed progress | product defect · [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/profile_save_store.gd#L178-L200) | Choose a single-writer operating-system lease or equivalent serialized compare-and-commit; reject stale whole-profile candidates before altering either copy. Preserve current files; do not change schema as the first move. | M / 0: before parallel-instance play or release |
| INV-001 · P1 | Salvaging the last usable weapon leaves a valid Base save with no playable path | product defect · [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/v101_profile_items.gd#L275-L290) | Refuse or explicitly rescue the last accessible eligible weapon at the transaction boundary; do not automatically mint a weapon on every load. | S / 1: before fresh progression playtest |
| PROG-001 · P1 | Earned Base attributes cannot be spent through normal play | product defect · [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/attribute_allocation.gd#L87-L92) | Add one revision-checked menu transaction plus minimal allocation UI; use existing ledger, validation, persistence and derived-stat route. Confirm currently unspecified conversion coefficients separately. | M / 1: before claiming complete W2 progression |
| UI-001 · P2 | Several legitimate keyboard actions leave the UI without a focus owner | product defect · [reproduction](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/mvp/mvp_main.gd#L864-L884) | Restore a semantic enabled peer/fallback in the new visible tree after layout; exclude retiring ancestors, with explicit first-visit defaults. | S / 2: before keyboard usability sign-off |
| TEST-002 · P2 | Canonical gate accepts a partial suite if each listed script still emits one passing case | test defect · [reproduction](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/bootstrap/check.py#L269-L291) | Register critical expected case IDs (or compute and validate supported discovery from a separate manifest) with a negative control that omits only a long required case. | S / 2: before relying on green gates for release |
| TOOL-001 · P2 | Neither canonical CI nor release packager accepts the owner’s Godot 4.8 | qualification gap · [reproduction](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/bootstrap/check.py#L150-L163) | Keep pinned 4.7.2 lane. Authorize a separate pinned 4.8 candidate lane and templates, then rerun canonical+export/device gates before a project migration. | M / 2: before 4.8 release claim |
| ARCH-001 · P2 | Combat, save, legacy adapters and view models share high-fanout production facades | technical debt · [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/mvp_game.gd#L177-L253) | After correctness fixes, extract one pure detached view projection or one transaction seam with characterization tests; preserve existing hosts and time/HP/reward authorities. | M / 3: before major W3 content expansion |
| PERF-001 · P2 | Authoritative per-tick checks materialize overlapping detached full actor snapshots | technical debt · [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/conquest/conquest_director.gd#L148-L166) | Profile in a matched native farm; if confirmed relevant, use existing scoped read/query or share one immutable snapshot at the correct phase. Do not expose mutable state to views. | M / 3: before scaling enemy count; not a measured hardware failure |
| TEST-001 · P3 | A visual negative test cannot directly observe its claimed “no paint” result | test defect · [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/unit/V09/test_fx_polish.gd#L136-L145) | Replace the constant with observable no-draw behavior or a deterministic visible draw-recording boundary in the test; no need to weaken the harness. | XS / 4: targeted follow-up |
| TOOL-002 · P3 | Offline WAV capture can report successful exit when all output writes fail | tooling defect · [reproduction](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/audio/audio_render.gd#L14-L22) | Check output-directory creation, aggregate failures and exit nonzero if any expected file is missing/invalid. | XS / 4: before relying on automated audio exports |


### Detailed evidence and cross-review


#### SAVE-001 · P0 · Second live instance can permanently erase newer committed progress


**Classification:** CONFIRMED_BY_SOURCE; DATA_LOSS; PRODUCT_DEFECT. **Affected:** W2 save writer; [ProfileSaveStore.save_snapshot](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/profile_save_store.gd#L178-L200). **Reach:** Normal menu selection/loadout, Start and later checkpoints use the same OS save namespace.


**Cause and trigger.** Session revisions are local; ordinary writes validate shape, not last-observed durable state. No interprocess ownership spans read and promotion; only a single backup rotates. Two legitimate W2 sessions (including F5 and EXE only when they share the same user directory) opened the same profile. Older one later performs normal writes.

**Expected → observed.** A stale or second process is refused; a completed newer profile remains recoverable. An older well-formed whole-profile candidate is accepted. Next normal rotation can leave both normal recovery files older.

**Impact / evidence.** Loss of items, wallet, XP, mastery and profession progress since the older copy was read; conditional on multiple writers, not an owner incident. Runtime initialize 167–189; select 253–269; start/reserve 673–700, receipts 1185–1199; LoadoutTransaction 234/272; store 198,230–259,273; compose one fixed namespace. Normal focus/quit mvp_game.gd:916–933/1281–1298 → v101_profile_runtime.gd:1166–1198 flushes selected Base even when initially clean; only periodic autosave tests dirty. This is another triggering path of the same root cause. Independent line-by-line source proof only; no hazardous playback or real profile involved.

**Why tests missed it.** F13 and V2 storage-failure tests; Rank I expected-primary guard; UI stale command tests. One runtime revision and fault simulation are not competing long-lived processes; optional proof is absent from ordinary writes.

**Remediation, not executed.** Choose a single-writer operating-system lease or equivalent serialized compare-and-commit; reject stale whole-profile candidates before altering either copy. Preserve current files; do not change schema as the first move. **Regression:** Two independent ordinary sessions with a disposable profile; prove second cannot retire the latest committed state, including double-publication Start and recovery after writer exits. **Effort/risk:** M; High: persistence + Windows/Linux lifecycle. **Dependencies:** W2 runtime, store, normal/F5 launch, backup, platform lifecycle. **Decision:** Choose single-instance/read-only or explicit takeover UX. **Cross-review:** Lead + gameplay/data independently.


#### INV-001 · P1 · Salvaging the last usable weapon leaves a valid Base save with no playable path


**Classification:** CONFIRMED_BY_SOURCE; GAMEPLAY_CORRECTNESS; PRODUCT_DEFECT. **Affected:** Base inventory / start gate; [V101ProfileItems.stage_salvage_pack](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/v101_profile_items.gd#L275-L290). **Reach:** Ordinary Pack View > Salvage > confirmation before first battle or after unequipping.


**Cause and trigger.** Salvage checks ownership and location, not availability of another accessible equip-eligible weapon. No repeat starter grant, shop or playable unarmed route. One playable Base, no usable reserve in Stash or another playable character, no weapon equipped, last usable copy in Pack. Each disposal was deliberately confirmed.

**Expected → observed.** A legitimate menu command should not remove the only way to enter combat and acquire gear. The last copy can be settled for currency. Start then remains disabled after cold load.

**Impact / evidence.** Persistent progression softlock within normal W2 UI; intentional item consumption is not save corruption. A manual external backup is not a product recovery path. MvpGame 345–354,812–823,850–875; V101ProfileRuntime 291–330,592–597; V101ProfileBootstrap 23–45. Source proof; did not intentionally destroy items in any profile.

**Why tests missed it.** test_v101_pack_salvage.gd; test_w2_reward_playtest.gd; Pack start and stale-confirmation cases. They prove the transaction and gate separately, not existence of a recovery path after a successful final disposal.

**Remediation, not executed.** Refuse or explicitly rescue the last accessible eligible weapon at the transaction boundary; do not automatically mint a weapon on every load. **Regression:** Single Base, empty stash, final weapon, with/without a truly accessible replacement; re-open without duplicate starter or payout. **Effort/risk:** S; Medium: roster/Stash eligibility. **Dependencies:** Inventory owner, salvage quote, start gate. **Decision:** Choose refusal versus deliberately designed recovery. **Cross-review:** Lead + gameplay/data independently.


#### PROG-001 · P1 · Earned Base attributes cannot be spent through normal play


**Classification:** CONFIRMED_BY_SOURCE; PROGRESSION; PRODUCT_DEFECT. **Affected:** Base progression and primary-scaled skills; [AttributeAllocation.allocate](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/attribute_allocation.gd#L87-L92). **Reach:** Fresh W2 Base profile: earn XP and gain levels through normal combat.


**Cause and trigger.** The ledger and serialization exist, but no production caller exposes allocation. The current W2 composition supplies empty family growth rule arrays. Gain unspent points on a fresh character and attempt to allocate any of STR/AGI/VIT/INT.

**Expected → observed.** D12/D13 grant manually distributable points; their approved effects should be attainable through normal Base play. Points accrue (145 by Lv30); every .allocate call in repository GDScript is under tests. Fresh allocations remain zero. Percentage bonuses over zero do not give effective primaries; locked STR/AGI bonus terms have no earned allocation to use.

**Impact / evidence.** Base progression choices and a component of Gloves/Dagger growth are inaccessible; base action multipliers still deal damage. No arbitrary growth rates inferred. DECISIONS D12/D13/D16; FINAL_W2_PLAN §1; profile codec new_character 37–44; conquest rewards 269–275; runtime 1241–1277; effective primary 59–64. Fresh authentic L5 product character in the isolated long 4.8 run retained 20 earned/20 unspent and all four allocations at zero after two legitimate retries. Audited every .allocate call, command surface and player HUD. No synthetic fixture is credited as owner gameplay.

**Why tests missed it.** test_attribute_allocation.gd, test_typed_hp_reconciliation.gd, test_v101_w2_visible_weapon_kit.gd; tests set points directly. Fixtures exercise the model and coefficients, not a menu commit from earned unspent points.

**Remediation, not executed.** Add one revision-checked menu transaction plus minimal allocation UI; use existing ledger, validation, persistence and derived-stat route. Confirm currently unspecified conversion coefficients separately. **Regression:** Earn a level normally, spend a single point via the real UI, check remaining/effective values, reject stale input, switch family and cold-reopen. **Effort/risk:** M; Medium: serialized stats and existing saves. **Dependencies:** Stats, Base menu, W2 profile owner, equipment skill context. **Decision:** Approve allocation interaction and any currently unapproved scaling rates. **Cross-review:** Lead + gameplay/data independently.


#### UI-001 · P2 · Several legitimate keyboard actions leave the UI without a focus owner


**Classification:** CONFIRMED_BY_REPRODUCTION; USER_EXPERIENCE; PRODUCT_DEFECT. **Affected:** Keyboard navigation, inventory and battle; [MvpMain._restore_focus / _focus_default](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/mvp/mvp_main.gd#L864-L884). **Reach:** Fresh W2 first menu, Pack, equip, Start and Return. Real viewport Enter dispatched to a deliberately focused live control..


**Cause and trigger.** The screen replaces queued ancestor subtrees; name-based restoration can choose a retiring child with no directly queued flag. Other screens do not contain the prior semantic control, and the default can be disabled. Keyboard Enter on MenuInventory, Equip_item_1, StartRun or ReturnToMenu; allowing the tree to settle.

**Expected → observed.** Focus remains on a visible enabled control appropriate to the new state. Four stable actions yielded null focus, including opening and closing Pack. Inspect_item_1 and Speed_4 retained their focus. Commands did execute.

**Impact / evidence.** Lost keyboard position; additional Tab/pointer navigation may recover. Not a total input lock and not a Windows graphics result. mvp_main.gd:386–397,411–415,864–884; the key-focus result below. Actual Godot 4.8 SceneTree with viewport key press/release, distinct fresh synthetic profile; nodes resumed for settling. Same focus transitions independently observed under the pinned Godot 4.7.2; not a 4.8-only regression.

**Why tests missed it.** Existing menu focus/default tests including V06 use different startup/fixture cases. Testing the presence and focus mode of a control does not test actual focus ownership after a deferred rebuild.

**Remediation, not executed.** Restore a semantic enabled peer/fallback in the new visible tree after layout; exclude retiring ancestors, with explicit first-visit defaults. **Regression:** Dispatch real viewport Enter on fresh Pack, Equip, Start, Speed, Return; verify command and next live keyboard focus. **Effort/risk:** S; Medium: screen flow, keyboard and mouse coexistence. **Dependencies:** mvp_main.gd screen lifecycle and inventory controls. **Decision:** No gameplay policy decision. **Cross-review:** Runtime reproduced; lead checked owner code and after-frame trace.


#### TEST-002 · P2 · Canonical gate accepts a partial suite if each listed script still emits one passing case


**Classification:** CONFIRMED_BY_REPRODUCTION; TEST_COVERAGE; TEST_DEFECT. **Affected:** CI test discovery; [Run.run_suites](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/bootstrap/check.py#L269-L291). **Reach:** All registered suites; matters for protected long-run or gameplay witnesses.


**Cause and trigger.** The verifier checks JUnit consistency, listed class ownership, one case per script and nonzero assertions, but not expected individual case identities for these suites. A script containing multiple expected tests emits only the short passing sibling, e.g. the F07_CANONICAL 30-wave witness is absent.

**Expected → observed.** Specific required feature witnesses may not vanish behind a different case in the same file. The unchanged validator marked the isolated synthetic one-passing-case oracle PASS. This is not a claim that any actual CI run omitted its case.

**Impact / evidence.** A green gate may silently lose essential coverage in a future discovery or filtering regression. tools/bootstrap/check.py:269–291, tests/scenarios/F07/test_canonical_conquest.gd:17–42; the validation sensitivity observation below. Unmodified Run.run_suites evaluated a diagnostic synthetic JUnit with only the named short witness; report-only, not a production/CI test.

**Why tests missed it.** Six negative controls include missing script/manifest and zero suites; they do not require each mandatory case within a nonempty script. Counting scripts and checking JUnit’s self-declared case count are not independent discovery oracles.

**Remediation, not executed.** Register critical expected case IDs (or compute and validate supported discovery from a separate manifest) with a negative control that omits only a long required case. **Regression:** Require the 30-wave witness and positive damage/cold-restore witnesses; small case passes alone must fail discovery. **Effort/risk:** S; Medium if parameterized and nested tests are not handled. **Dependencies:** check.py, suite manifest, CI. **Decision:** No product design decision. **Cross-review:** Runtime independently demonstrated; lead independently verified code and outcome.


#### TOOL-001 · P2 · Neither canonical CI nor release packager accepts the owner’s Godot 4.8


**Classification:** CONFIRMED_BY_REPRODUCTION; COMPATIBILITY; QUALIFICATION_GAP. **Affected:** Engine, checks and exports; [Run.preflight](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/bootstrap/check.py#L150-L163). **Reach:** All canonical test runs, not a normal runtime game error.


**Cause and trigger.** Exact executable version guard expects 4.7.2 official; CI/toolchain/release pin follows it. Run canonical preflight using installed 4.8 official binary.

**Expected → observed.** A compatibility lane should qualify the intended engine without weakening the current release lane. Existing guard correctly exits nonzero for 4.8 before tests; it does not report a 4.8 gameplay failure.

**Impact / evidence.** Passing 4.7.2 cannot sign off 4.8, new import payloads, GUT acceptance, templates or Windows. toolchain.json godot.version_output; check.py:150–163; .github/workflows/bootstrap.yml; build_windows.py validates trusted tools/templates. See 10 and VALIDATION_RESULTS. Unmodified canonical preflight on an isolated clone; see recorded result and wrong_version.

**Why tests missed it.** Wrong-engine negative control works by design; only the 4.7.2 CI matrix currently exists. Single-version lane; developer quick start promises only 4.7.2.

**Remediation, not executed.** Keep pinned 4.7.2 lane. Authorize a separate pinned 4.8 candidate lane and templates, then rerun canonical+export/device gates before a project migration. **Regression:** Matrix must reject wrong binaries per lane; run matched 4.8 GUT, clean import, explicit asset diff review, exact Win64 export/cold pass. **Effort/risk:** M; Medium–high: import/packaging/device. **Dependencies:** Build/CI, vendor GUT, export templates, target device. **Decision:** Select supported versions and migration policy. **Cross-review:** Lead + runtime.


#### ARCH-001 · P2 · Combat, save, legacy adapters and view models share high-fanout production facades


**Classification:** CONFIRMED_BY_SOURCE; MAINTAINABILITY; TECHNICAL_DEBT. **Affected:** Application composition; [MvpGame.get_read_model and _on_phase5_pre_spawn](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/mvp_game.gd#L177-L253). **Reach:** Normal W2 entry references the facade; W1 legacy and W2 reward paths are mutually gated.


**Cause and trigger.** MvpGame wires multiple version lanes, projections, equip, confirmation, checkpoints, rewards and scene lifecycles; V101ProfileRuntime owns admission, staged rewards and presentation rows. Shared-file dependencies make unrelated work collide. Change wallet, Rank I views, passive/skill projection, or checkpoint policy across milestones.

**Expected → observed.** Incremental changes preserve one authority and can be tested without broad unrelated changes. MvpGame has 64 first-party script edges in a static conservative graph; V101ProfileRuntime 47; mixed legacy and W2 observers remain in the same code path file. This is coupling, not two simultaneous W2 engines.

**Impact / evidence.** Parallel edits compete; detached dictionary contracts have high verification cost. Underlies missing end-to-end ownership checks; no rewrite justified. MvpGame 79–109,177–253,599–686,1018–1067,1134–1200,1281–1325; runtime 774–897,1013–1079,1185–1209; the complexity measurements below. Semantic source trace and class-reference inventory; no fabricated hours or frame loss.

**Why tests missed it.** Host/component and candidate integration suites; structural foundation checks prevent some outward dependencies. Current tests can pass for each feature separately; structural change cost is outside assertions.

**Remediation, not executed.** After correctness fixes, extract one pure detached view projection or one transaction seam with characterization tests; preserve existing hosts and time/HP/reward authorities. **Regression:** Same-seed equal-tick trace plus exact store/old-fixture and real menu checks before/after. **Effort/risk:** M; High if mixed with storage or balance. **Dependencies:** MvpGame, V101ProfileRuntime, MVP UI; one writer per shared module. **Decision:** No broad rewrite; authorize seams one at a time. **Cross-review:** Lead.


#### PERF-001 · P2 · Authoritative per-tick checks materialize overlapping detached full actor snapshots


**Classification:** CONFIRMED_BY_SOURCE; PERFORMANCE; TECHNICAL_DEBT. **Affected:** Simulation projection and conquest; [ConquestDirector._on_pre_spawn](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/conquest/conquest_director.gd#L148-L166). **Reach:** Ordinary active W2 battle even without opening inventory; additional snapshots when observers are connected.


**Cause and trigger.** Whole-actor snapshot used for targeted liveness and boss queries in each pre-spawn. Running view separately asks for another full snapshot. IDs are sorted, and ref-counted detached records/actor arrays created per call. Each sim tick; density of living enemies and 1x–4x tick count scale the work.

**Expected → observed.** Liveness checks need not pay for full detached view allocation; no change to simulation ordering or protected observer copies. The source and isolated microbenchmark identify extra work with actor count. We do not attribute physical-device FPS or claim it is the largest native bottleneck without sampling.

**Impact / evidence.** CPU/allocation risk on a high-speed crowded run; on overloaded hosts the fixed catch-up cap intentionally discards whole-tick debt. ConquestDirector 138–156, SimulationHost.snapshot:671 onward, MvpGame 1102–1108, CombatSession.snapshot 121–122; section 11 for benchmark and limits. Non-product external microbenchmark of existing resolution path, synthetic actors; see evidence. Real native device profiler NOT_RUN.

**Why tests missed it.** Canonical equal-tick regressions and telemetry; neither asserts allocations per actor or measured device frame-time. Determinism tests fix equal accepted ticks, not cost to generate those ticks.

**Remediation, not executed.** Profile in a matched native farm; if confirmed relevant, use existing scoped read/query or share one immutable snapshot at the correct phase. Do not expose mutable state to views. **Regression:** Compare authoritative traces/HP, pre-spawn death/boss ordering and fixed capture under identical actor count/speed, plus timed samples on target. **Effort/risk:** M; Medium: phase order and snapshot ownership. **Dependencies:** SimulationHost, ConquestDirector, observer; do not split HP authority. **Decision:** Approve target workload/threshold before optimization. **Cross-review:** Lead + gameplay/data.


#### TEST-001 · P3 · A visual negative test cannot directly observe its claimed “no paint” result


**Classification:** CONFIRMED_BY_SOURCE; TEST_COVERAGE; TEST_DEFECT. **Affected:** FX test oracle; [test_delayed_effect_is_not_drawn_before_its_start](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/unit/V09/test_fx_polish.gd#L136-L145). **Reach:** Registered V09 test, not a production FX defect.


**Cause and trigger.** Test calls FxPainter.paint then asserts the literal true. Engine errors may be noticed separately but no draw count or pixels are read. An incorrect, silent draw dispatch or wrong visual is returned without a captured engine error.

**Expected → observed.** Changing the guarded outcome should make the test fail. The explicit assertion always passes; no assertion on commands or pixels for this case.

**Impact / evidence.** Inflates apparent coverage of this one negative path. Does not invalidate other GUT cases or prove FX is wrong. tests/unit/V09/test_fx_polish.gd:136–145 and tools/bootstrap/check.py:285–291. Static oracle review; diagnostic mutation not necessary to establish literal truth.

**Why tests missed it.** V09 test is actually registered; separate render/player evidence is required. The harness validates GUT did assert, not whether the assertion compares a behavioral value.

**Remediation, not executed.** Replace the constant with observable no-draw behavior or a deterministic visible draw-recording boundary in the test; no need to weaken the harness. **Regression:** Pair negative-age versus active-age with an observed invocation/pixel change. **Effort/risk:** XS; Low. **Dependencies:** Tests/FX view only. **Decision:** No design decision. **Cross-review:** Lead.


#### TOOL-002 · P3 · Offline WAV capture can report successful exit when all output writes fail


**Classification:** CONFIRMED_BY_REPRODUCTION; DEVELOPMENT_WORKFLOW; TOOLING_DEFECT. **Affected:** Offline audio evidence exporter; [AudioRender._init](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/audio/audio_render.gd#L14-L22). **Reach:** Developer/offline audio capture only; not the normal game playback path..


**Cause and trigger.** Directory creation is not checked, each save_to_wav error is only printed, then the script unconditionally quits with 0. Offline generator receives a synthetic destination which cannot be a directory.

**Expected → observed.** Nonzero completion if it cannot make/write the requested WAV set. Seventeen reported writes failed with save_error=13; process still exited 0.

**Impact / evidence.** An automated evidence job can falsely announce a usable WAV set; no ordinary player audio loss demonstrated. audio_render.gd:14–22 reports errors in each row but calls quit(0) unconditionally. External synthetic nondirectory in a disposable copy; 4.8 observed exit 0 and seventeen ERR_FILE_CANT_WRITE reports, no user files involved.

**Why tests missed it.** test_audio_synth.gd tests sample/stream properties, not the offline CLI delivered files. Sample quality or zero exit is not proof valid WAV outputs exist.

**Remediation, not executed.** Check output-directory creation, aggregate failures and exit nonzero if any expected file is missing/invalid. **Regression:** One writable temporary directory must yield the complete valid set; a nondirectory must be rejected. **Effort/risk:** XS; Low; offline diagnostic contract only. **Dependencies:** Offline WAV exporter and audio evidence tooling. **Decision:** No design decision. **Cross-review:** Runtime reproduced; lead verified implementation.


<a id="s01"></a>

## 01. Scope, immutable baseline and evidence rules


Revision **c5d607a93b5107b9cbc57f68806433d3d6399726**, tree **b68fc442b1fcc5d56888ae20d16e24aaa60bd492**, parent c22ca69b81e6ef7af81f325b8e9867ca9704decb. The remote develop head, checkout HEAD and tree were checked separately. Three branch heads were verified: develop/v1.0.1, main c3dc43ffde18727b6369dd94c065bf68a0f69021 and art/production-assets 5f14c9c81908d33f291793a51d6bd8bcea29336d. An immutable earlier F5 snapshot 9fb66ec6… is not the current branch. The revision, tree, parent and stable/art tips above were checked against live refs during this audit.

One lead (composition, architecture, end-to-end ownership, static inventory, evidence adjudication and integration), supporting A (gameplay/data: 134 distinct noncomposition scripts), supporting B (presentation/platform, toolchain, independent 4.8 diagnostics). The orchestrator requested an explicit gpt-6.2-astra/max for each of these three accepted tasks. This identifies the task requests; no inference about hidden runtime identity, and no fallback. Orchestrator coordinates owner reports; not a fourth technical reviewer.

Review surface: every tracked file inventoried; every game GDScript and UI theme script semantically reviewed. We additionally audited the runner, dependency pins, export allowlist, required specifications, integration records, and high-risk oracles; the test catalogue links each declared case, not a claim of line-by-line inspection of every fixture. No C# assembly, tracked shader, standalone PowerShell or shell file at this revision. Godot descriptors, dynamic resource paths, source registration and importer outputs checked separately. Historical video binaries inventoried, not rewatched wholesale.

Environment: Linux x86_64 headless cloud guest; AMD EPYC shared CPU, Godot 4.8.stable.official.6b1d9928d and existing pinned 4.7.2.stable.official.ed1daf0bf, GUT 9.7.1. All launch/user directories isolated. No engine/dependency install, writes to remote refs/CI/issues/PRs, owner worktree, production save or art. Runtime importer and canonical runner use their own copies, never the review baseline. Owner's physical Windows machine, native iGPU, exact Win64 export templates and external original-ref recovery bundle unavailable. No destructive fault recreation. Source-confirmed is not the same as reproduced.

Authority order: current owner W2 decisions including the dated amendments in [final W2 plan](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/visual/reviews/w1-live-swap-windows/FINAL_W2_PLAN.md), active W1 boundary and reference fixtures, D01–D39 and SSoT contracts, then historical docs/CI for provenance. New W2 reward path supersedes optional-W1 new-game assumptions. Verify the owner’s 4.8 separately from the tooling’s 4.7.2; do not replace one with the other. The requested Windows external reports directory was not accessible; this is the private portable review copy.


Pinned sources: [AGENTS.md](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/AGENTS.md) · [project.godot](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/project.godot) · [toolchain.json](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/bootstrap/toolchain.json).


<a id="validation"></a>

### Validation and provenance ledger


| Evidence lane | Command / method (normalized temporary paths) | Exact result / limit |
|---|---|---|
| Fresh pinned canonical | python3 tools/bootstrap/check.py --godot <verified-4.7.2> --output <new-output> | FAIL, exit 1. Real 4.7.2 ed1daf0bf/GUT 9.7.1; 16/55 completed (475 cases, 8,098 assertions); F07_CANONICAL timed out at the original 120 s; 38 subsequent suites, post-suite smokes and controls not run by this invocation. No timeout loosened. |
| Existing CI, independently re-inspected | download existing GitHub Actions artifact 17214362707; verify SHA-256; compare root-level JUnit case names to manifest/source | 55/55 suites, 1,225/1,225 passes, 71,615 assertions; F07 long and short witnesses present; 3 smokes / 6 expected-negative controls; feature BLOCKED. No workflow dispatched. |
| Owner engine canonical | python3 tools/bootstrap/check.py --godot <official-4.8> --output <new-output> | FAIL as designed at wrong_version before GUT; 4.8 is not a qualified canonical run. |
| Clean 4.8 project import | godot --headless --editor --path <fresh-archive> --import | PASS 22.397s, 57 texture imports; 53 tracked .import sidecars changed only in scratch; no tracked script/scene/config differences. |
| 4.8 parse/resource load | godot --headless --path <stage> --script <external-resource-probe> | 286/286: 261 scripts, 23 scenes, 2 resources. Driver-level shaders/pixels not checked. |
| Ordinary no-argument startup / cold | godot --headless --path <stage> --quit-after 90 --verbose (clean, cold and after journey) | PASS, fresh and cold ready initial Base; no flags required; display reports minimized, so do not credit startup as simulation. Occasionally 2 named audio objects retained at exit. |
| 4.8 direct GUT, noncanonical | godot --headless --path <isolated-stage> -s addons/gut/gut_cmdln.gd -gconfig= -gtest=<selected-resources> -gexit -gdisable_colors -gjunit_xml_file=<output> | 84 distinct cases / 13 scripts / 9,497 assertions on qualifying independent invocations; 95 gross executions incl 11 cases refused in an initially unmarked fixture context, all 11 later passed from the unedited real canonical runner-created scratch config with fresh HOME/XDG; no fixture guard disabled. |
| 4.8 seeded W30 / F00 / F14 | Direct F07 script; existing F00 and F14 smoke command against correct scratch context | Both named F07 cases passed, 16 asserts, 83.347s wall / 79.601s GUT. Strengthened character fixture, not organic pacing. F00 stock headless marker passed; F14 initially rejected an unmarked root as intended then passed on authentic isolated stage. |
| Actual product UI journey, synthetic fresh save | External read/controller SceneTree driver, real W2 main scene and menu handlers; controlled public clock with non-minimized window observation | Five legitimate swaps; W10 t7256 L3 current XP 3.00 and Pack30; W10 intermission t8216 L3 current XP 16.50. Real death W15 t13536, retry; real second death W16, retry; final W16 L5, 19.00 current XP, 20/20 points unspent; cold reopen kept values. 3,835 controlled calls, two retries. 93.355s total process not player pacing. |
| Eight warm lifecycle loops | Ordinary Start→Return menu buttons repeatedly on the isolated 4.8 main scene | 127 menu nodes; zero orphans after each return. Headless, bounded, no growing leak proof. |
| Key input / focus | Real viewport Enter down/up on explicit control; independent 4.8 and 4.7.2 stages | Pack open/close, Equip, Start, Return clear focus; Inspect/Speed retain focus. UI-001. |
| Runner oracle sensitivity | Unmodified run_suites fed synthetic short-only F07 JUnit in isolation | Unexpected PASS with mandatory long case omitted; actual exact CI had both. No real CI manipulation. TEST-002. |
| Offline WAV evidence utility | godot --headless -s res://game/presentation/audio/audio_render.gd -- --out=<synthetic-unwritable-output> | 17 save errors, exit 0; no user files; utility/QA only. TOOL-002. |
| CPU and memory | Isolated host.snapshot CPU microbenchmark, scene-clock observations, alternating baseline/4.8 process samples | Sampling shared Linux CPU, no renderer; detailed numeric results in section 11. |
| Native Windows, iGPU, EXE/PCK, graphics and audio | NOT RUN | No Windows device, GPU/DRI or matching 4.8 Win64 templates; dummy Xorg listener unavailable; no screenshots, hardware FPS, sound, device-only restore or native export acceptance. |
| Archive and organic pacing | NOT RUN | External original Git bundle unavailable; no independently restored 207 archival heads. Real product W10/W16 crossed on controlled clock; actual elapsed native 1×/4× L30/L80 and 30–60min farm not measured. |


**4.8 selected-case rollup** (distinct IDs; no double-counting initially rejected cases):


| Unmodified test script | Unique passing cases | Assertions in qualifying passes |
|---|---|---|
| [test_locked_melee_sequence.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_locked_melee_sequence.gd) | 6 | 999 |
| [test_projectile_trace.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_projectile_trace.gd) | 5 | 57 |
| [test_v101_locked_weapon_content.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_locked_weapon_content.gd) | 7 | 248 |
| [test_v101_pack_recovery.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_pack_recovery.gd) | 3 | 201 |
| [test_v101_pack_salvage_ui.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_pack_salvage_ui.gd) | 8 | 323 |
| [test_v101_w2_visible_weapon_kit.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_w2_visible_weapon_kit.gd) | 15 | 2864 |
| [test_v101_weapon_skill_panel.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_weapon_skill_panel.gd) | 10 | 1355 |
| [test_w2_cadence_matrix.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_cadence_matrix.gd) | 1 | 2044 |
| [test_w2_inventory_acceptance.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_inventory_acceptance.gd) | 5 | 617 |
| [test_w2_product_entry_route.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_product_entry_route.gd) | 5 | 126 |
| [test_w2_reward_rank1_f5.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_reward_rank1_f5.gd) | 3 | 314 |
| [test_canonical_conquest.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/scenarios/F07/test_canonical_conquest.gd) | 2 | 16 |
| [test_damage_and_death.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/unit/F02/test_damage_and_death.gd) | 14 | 333 |


<a id="s02"></a>

## 02. Full code review and coverage reconciliation


Read the [per-file ledger](#coverage) for the exact path, lines, layer, dependencies, reachability, method, runtime qualification, findings and remaining work on each tracked file. The [graph](#s03) contains the main-scene closure rather than guessing that every .gd ships or executes.

|Distinct measurement|Count|Meaning|
|---|---:|---|
|All tracked files|1,978|All paths indexed, not all semantically code-reviewed|
|Tracked GDScript|449|Includes test/tool/historical fixtures|
|Game scripts|260|37,590 physical lines, includes lab/preview and authoring|
|Nonlab game scripts|236|Conservative candidate pool, not all product-linked|
|Statically main-linked first-party scripts|216|215 game plus theme; 31,767 physical lines; semantic coverage 216/216|
|Further game scripts semantically inspected|45|24 lab and 21 other non-main-linked game scripts; compiled is not executed|
|All unique game/theme semantic sheets|261|134 A + 116 B + 10 lead composition + 1 theme; no multiple counting|
|Declared canonical test methods|1,225|140 registered test scripts; nine additional off-manifest declarations indexed separately; green historical exact JUnits matched individually|

The conservative closure has 32 application, 19 content, four controller, 76 domain, eight persistence, one platform, 75 presentation and one theme script. A class reference includes factories, gated legacy helpers, fixture constructors and type annotations even if a specific branch never runs. Conversely assembled gear paths and atlas manifests are checked through the resource scanner and targeted loadout/visual code, not inferred from static reach alone. No active code was declared dead solely because the scan missed an edge.

Coverage worked outward from actual startup: menu/profile admission and simulated clock → loadout/actors/content → controller/host/spawning → impact/HP/death → reward entitlement/character/wallet/items → checkpoint → view models, input, audio, rendering, launcher and export. The most important cross-layer tests came from comparing the success condition at the end of one subsystem with the precondition at the start of the next: a perfectly valid salvage can leave Start permanently unavailable; a perfectly valid stale graph can be unsafe to publish.

Non-code depth is deliberately different: scenes/resources parsed/loaded, imports compared, JSON registries checked, code/test infrastructure selectively read, tests case-indexed, external/historical artifacts inventory-only unless individually named. Source oracles do not establish rendered assets, Windows rename/power-loss durability, hour-scale balance, native performance, or bundle restoration. These are explicit gaps, not silently marked complete.


Pinned sources: [mvp_main.tscn](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/mvp/mvp_main.tscn) · [mvp_game.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/mvp_game.gd) · [v101_w2_playtest_policy.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_w2_playtest_policy.gd).


<a id="s03"></a>

## 03. Architecture, ownership and proposed boundaries


Actual path: MvpMain (SceneTree, input, presentation) → MvpGame (use cases) → CombatSession / SimulationHost (fixed phases) → typed scheduler/delivery, targets and ActorCombatState (outcomes). ConquestDirector/ConquestRun consume the completed step; V101ConquestRewards stages scoped receipts and candidate graph; V101ProfileRuntime publishes; ProfileSaveStore serializes a detached profile. CombatVisualProjection consumes committed data in the other direction; no presentational hit confirmation controls HP or rewards.

|Subject|Owner|Boundary worth preserving|
|---|---|---|
|Tick/attempt, actors and pending commands|SimulationHost, SimulationClockAdapter|Input submits intents; UI does not step damage or change authoritative positions|
|HP/death|ActorCombatState, host lifecycle|One live HP state; max-HP reconciliation does not revive|
|Stats and skill definitions|Typed StatCalculator, contributors, V101W1BattleContent/W2 definitions|Freeze attack inputs at acceptance; read target DEF at impact|
|Targets, damage, projectiles|TargetSelector, ActionScheduler/Delivery/Flight, shared damage math|Scoped references; projectile movement and same-tick impact precede death/reward publication|
|Run and spawn|ConquestDirector/Run, SpawnService|Wave completion consumes authoritative removals; attempt/generation invalidate stale IDs|
|Mastery/XP/reward|V101ConquestRewards + combat-stamped original family and scoped receipt|Single staged candidate for entitled kill; delayed Wand does not consult new menu selection|
|Inventory/equipment/wallet|V101ProfileItems + V101LoadoutTransaction, V101ProfileRuntime|Single instance location; wallet per character, stash global; save commits publish, not screens|
|Save graph and disk|Runtime’s selected graph; ProfileSaveStore disk front door|In-process staging good; **missing process-wide writer authority** (SAVE-001)|
|UI/animation|MvpMain, screen builders, visual projector, rigs/audio/FX|Detached read models and resolved contacts; keyboard focus bug is in view lifecycle, not combat|

Reuse-lock judgment: keep one host, HP authority, action delivery system and payment path. Five weapons vary data and a few shared primitives, not five engines. Legacy classes in the same files are a maintenance surface; their presence alone does not prove duplicate live writers. No evidence the UI sets HP, a skill panel awards currency, or a display rate changes damage at equal accepted ticks. Physical Class→typed adapters and legacy paths must stay covered when code is moved.

Ownership weakness: the facade handles both scene projection and transaction policy, and the runtime combines selected-character admission, reward staging, read models and disk coordination. Many dynamic dictionaries across this boundary are detached safely, but the key/shape contract is hidden from a type checker. A broad refactor would cut across high-degree files and invite two owners. First fix the real write boundary. Subsequently isolate a pure view projector or a single transaction boundary behind characterization tests, one change at a time; do not split simulation authority just to reduce file length.

Graph review: 22 active domain→content class references reflect dependency on definitions/fixtures; one domain→application edge in WaveSchedule uses SpawnRequest.make_id to create an ID. No active domain→presentation/persistence script edge found. The active script relation has two multi-node strongly connected components: EnemyRig ↔ EnemyPart and EnvironmentLayout ↔ EnvironmentDepth. These are local drawing/layout coupling, not evidence of duplicate gameplay mutation. If the wave ID algorithm becomes shared across new modes, move that value primitive to a neutral contract without reversing the runtime ownership direction.


Pinned sources: [combat_session.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/combat_session.gd) · [actor_combat_state.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/health/actor_combat_state.gd) · [wave_schedule.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/waves/conquest/wave_schedule.gd) · [v101_conquest_rewards.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_conquest_rewards.gd) · [combat_visual_projection.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/projection/combat_visual_projection.gd) · [v101_loadout_transaction.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_loadout_transaction.gd).


<a id="s04"></a>

## 04. Code quality and technical debt


Strong features: semantically scoped ActorRef, validation results rather than silently constructing invalid sessions, explicit admission/commit separation, save-safe numeric parsing, stable deterministic ordering and pending-state cleanup. Weakest boundary: a clean in-memory revision is treated as uniqueness of durable state across sessions, which it cannot establish. Another misleading assumption is that any successfully salvaged item must leave a playable loadout. Both failures pass their immediate local validators.

|Metric|Hotspot|Engineering consequence|
|---|---|---|
|Physical file lines / active script fan-out|MvpGame 1,573 / 64; MvpMain 1,326 / 32; V101ProfileRuntime 1,287 / 47; SimulationHost 1,072 / 41|The facade and runtime are common edit points; host is large but enforces phase order, so splitting it mechanically is risky|
|Fan-in|ValidationResult 76; ActorRef 48; VoidTokens 29; V101ItemTemplate 27|High fan-in for value types is appropriate; change shared ID/validation shape only with contract tests|
|Functions|InventoryScreen.build 232 lines, 90 branch tokens; V101ConquestRewards.stage 159/64; V101ProfileRuntime._stage_memory_reward_step 122/58; ProfileSaveStore.save_snapshot 108/44|Readability and sign-off cost concentrated in UI state and transaction staging; long store routine has genuine ordered preconditions|
|Duplication|AudioDirector and FxLayer share scoped combat/reward identity and dedup logic (e.g. lines 287–294 / 231–238)|Potential asymmetry from future edits. Similar loops are not a second kill-reward owner; extract only if semantics and lifecycle align|
|Mutable graphs|Runtime selected profile + computed views; phase-scoped host dictionaries, presentation caches|Protect writers/immutable snapshots, especially across disk and late callbacks. No new mutable global service|

Method: count tracked physical lines including comments; top-level function ranges end at last nonblank/non-comment line before the next function; control proxy counts if/elif/for/while/and/or after stripping comments. These are not measured McCabe or cognitive-complexity values. Scan normalized eight nonempty-line windows for repeated spans; nested overlapping matches are examples, not a total duplicate-code percentage. Graph is literal resource and named class references, not reflection-aware execution. Representative ranks and method ranges are given above; they are audit triage, not a numeric source-quality score. Stale comments (e.g. runtime salvage called “dormant” although an ordinary menu calls it) should be corrected opportunistically, not prioritized ahead of loss protection.

See the [technical-debt register](#debt) for A–J: keep old W1 compat storage, projection boundaries and kit primitives; defer architecture cosmetics, unused builders and unneeded abstract factories. Do not merge storage, economy, layout and asset migration in one remediation. Classes that are hard to isolate (facade → real save → keyboard/model) need cross-boundary witnesses, not more tests which directly fabricate valid internal state.


Pinned sources: [mvp_game.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/mvp_game.gd) · [v101_profile_runtime.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_profile_runtime.gd) · [inventory_screen.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/screens/inventory/inventory_screen.gd) · [audio_director.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/audio/audio_director.gd) · [fx_layer.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/fx/fx_layer.gd).


<a id="debt"></a>

### Debt A–J: priority, location and regression risk


| Class / related finding | Location | Concrete obligation and appropriate phase | Effort / risk |
|---|---|---|---|
| A · ARCH-001 | [mvp_game.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/mvp_game.gd#L79-L109) | 64 statically linked script dependencies and mixed commands/legacy/view projection. Change one seam at a time; retain typed host. pre-W3 | M / High |
| B · PROG-001 | [attribute_allocation.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/attribute_allocation.gd#L87-L92) | Manual point allocation lacks binding; retain single stat owner and approved formulas while repairing fresh Base path. W2 correctness | M / Medium |
| C · SAVE-001 | [profile_save_store.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/profile_save_store.gd#L230-L259) | No process-wide guard for ordinary full-profile writes; optional Rank I precondition is not a global lock. immediate before multiple-instance use | M / High |
| D · PERF-001 | [conquest_director.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/conquest/conquest_director.gd#L148-L166) | Repeated full actor snapshots; benchmark before altering phase boundaries. scale qualification | M / Medium |
| E · TEST-002 | [check.py](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/bootstrap/check.py#L269-L291) | A nonempty sibling can hide omission of required test in the same script. before gate trust | S / Medium |
| E · TEST-001 | [test_fx_polish.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/unit/V09/test_fx_polish.gd#L136-L145) | One no-op visual oracle asserts a literal, not a draw/pixel counter. after functional blockers | XS / Low |
| F · unscored | [v101_w2_weapon_visuals.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/v101_w2_weapon_visuals.gd#L1-L32) | Functional projectiles do not prove installed/slotted art; avoid marking intake art shipped. Match all five pose/contact clips to exact export and owner direction. before visual acceptance | M / Low to simulation |
| G · TOOL-001 | [check.py](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/bootstrap/check.py#L150-L163) | CI proves one pinned Linux runner; no current 4.8 release lane. before 4.8 acceptance | M / Medium |
| H · unscored | [v101_profile_runtime.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_profile_runtime.gd#L288-L291) | Comment says salvage backend is dormant, whereas normal facade and menu now call it. Treat old candidate words as history; correct misleading comments when next touching subsystem. opportunistic | XS / Low |
| I · TOOL-001 | [project.godot](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/project.godot#L9-L17) | 4.7 feature tag and checksum-pinned tooling coexist with owner 4.8. Isolate and review imported sidecar churn before changing declared support. engine matrix | M / High |
| J · unscored | [mvp_game.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/mvp_game.gd#L94-L109) | W1 retained for compatibility fixtures; W2 constructor still instantiates legacy item/loot fixture even on typed launch. Do not delete just because linked; do not add another owner. defer until ownership seam requires change | S / Medium |
| C · INV-001 | [v101_profile_items.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/v101_profile_items.gd#L275-L290) | Removal/credit is atomic but eligibility ignores recoverability of playable loop. before economy approval | S / Medium |


<a id="s05"></a>

## 05. Combat, determinism and runtime timing


A foreground action captures an accepted actor/target scope, weapon family, frozen typed ATK/primary stats, effective timing and action token. The host orders requests, applies movement, evaluates post-movement reach, releases or advances flights, resolves sorted simultaneous hits, records deaths, then publishes one completed step. The source’s ATK is not recomputed from the new loadout on impact; the victim contributes current matching DEF. The physical/magic channels are separate. Settled HP uses minimum-one/remaining-HP caps. A damage number from a render event cannot itself credit a kill.

Melee contact is not a range-blind click. Wand tracks its original live scoped target and cannot retarget on loss. Slingshot releases straight, nonpiercing flights; earliest swept contact wins, stable actor ID breaks ties. Dagger’s three children must resolve on its original target and stop on invalidation. Skill/normal lanes intentionally share cooldown per channel across equipment; swapping does not reset timers or revoke airborne bolts. Distinguish *request* mid-action from *commit* at safe delivery/recovery boundaries. Same-tick deaths either pay a genuinely scoped lethal participant once or do not grant it; no confirmed duplicate reward/double damage on the current path.

The clock is 60 Hz. Input delta is capped at 0.25s; 1×–4× allows up to 5/10/15/20 steps per frame; excess whole-step debt is discarded, retaining the fraction. A minimization discards suspended catch-up time. It follows that equal accepted ticks and commands should agree, but equal wall time on overloaded hardware need not. W2 autosave uses wall time on a separate boundary. 4.8 headless DisplayServer reported minimized: a normal 90-frame startup alone did not play. Independent controlled visible-window observations drove the real adapter to wave 4 and 14 XP at ticks 2,399 and 2,396 at 1×/4×, respectively. Those are not equal-tick trajectories and do not prove cross-platform bitwise float determinism.

Fresh 4.8 typed damage, weapon kit, projection and two-case seeded conquest test passed; existing exact 4.7.2 cadence/retired-token/ordinary reward suites also passed. Equal-tick deterministic behavior within the specified command/fixture scope is supportable. Floating-point movement/trace across platforms, a live 4× late farm and organic boss clear were not demonstrated. No confirmed numerical combat defect identified; the strongest player-facing effect is outside the damage formula: earned STR/AGI cannot be allocated (PROG-001). The following source links anchor the phase-order and event-ownership claims.

A separate longer ordinary W2 controlled 4× journey used five legitimate swaps then Sword auto; sampled W10 at tick 7,256, W10 intermission at 8,216, lost genuinely at W15 and W16, retried twice and returned to menu at L5. No synthetic stat or forced kill was injected. This supplies product W10/real retry evidence, not honest native pacing.


Pinned sources: [fixed_step_accumulator.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/fixed_step_accumulator.gd) · [simulation_host.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/simulation_host.gd) · [action_scheduler.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/action_scheduler.gd) · [action_delivery.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/action_delivery.gd) · [action_flight.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/action_flight.gd) · [target_selector.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/targeting/target_selector.gd) · [test_w2_cadence_matrix.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_cadence_matrix.gd).


<a id="s06"></a>

## 06. Five Base families: design versus implementation


Neutral base values; CD is before CDR and uses the 60 Hz simulation clock. Each family equips one normal, one dedicated weapon active and one passive, not five simultaneously equipped active skills. No Rank I Bow substitution. The current asset’s visual approval is a separate question from a projectile’s collision.

|Family|Reach, delivery|Normal and active|Only while equipped|
|---|---|---|---|
|Sword|30; physical contact|100%, 30-tick normal; 180% Physical active at +12 / 3s CD|+5 flat Physical ATK|
|Wand|300; locked homing bolt|100% Magic, 30 ticks; 185% Magic release +12 / 2.5s CD; 300 u/s, radius 8, 61-tick expiry|+5 flat Magic ATK|
|Slingshot|280; straight first eligible contact per shot|85% Physical / 36; 3×110%, offsets +12/+20/+28, end40 / 3s; 420 u/s, radius3, 280 range, expiry81|+5% attack speed; accepted first-release heading frozen across children|
|Gloves|30; single frontal melee|110% / 33; 120% Physical +20% effective STR summed before DEF and rounded once, +12/end34 / 4s|+5% VIT, +3% STR; not DEX|
|Dagger|35; strict original opponent|80% / 24; 160% Physical +10% effective AGI **total** split at +8/+13/+18, end28 / 4s|+5% AGI; invalid original target stops remaining children|

Sword/Wand use one accepted channel term at 18,000/18,500 basis points, not separately rounded terms. The Dagger first floors its aggregate, distributes quotient/remainder once, then each contact faces current DEF/minimum/clamping. Slingshot is not homing or piercing; it can hit an intervening eligible opponent. 3×110% means at most 330% pre-DEF, not promised applied damage or three hits on one selected enemy. The active/normal and ID/receipt routes use shared primitives. Current action panels project frozen definitions and relevant remaining cooldown; UI is not authoritative.

Subtle distinction: +5% Slingshot attack speed changes the neutral windup/recovery segment quantization (12/24 →12/23) but the independent base normal cooldown remains 36 at neutral CDR. This does *not* promise 5% faster uninterrupted normal starts in that configuration; ask only if sustained shots/s rather than independent AS/CD was the intended experience. No design change inferred.

Levels, scoped ownership, held-family mastery and frozen loadouts verified in code and precise focused headless tests; the four equipped primaries remain organically zero on a fresh W2 Base without a spend path. Sword/Wand art maps to production R02, Gloves has a structural held mapping; Slingshot review-only R01 and Dagger’s chosen art/attack presentation are not all-five native pixel acceptance. No Windows physical frame or owner art sign-off was generated in this review.


Pinned sources: [v101_w1_battle_content.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w1_battle_content.gd) · [v101_w2_base_weapon_content.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w2_base_weapon_content.gd) · [v101_w2_trial_weapon_definitions.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w2_trial_weapon_definitions.gd) · [v101_w2_playtest_policy.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_w2_playtest_policy.gd) · [test_pre_defense_action_math.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_pre_defense_action_math.gd) · [test_locked_melee_sequence.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_locked_melee_sequence.gd).


<a id="s07"></a>

## 07. Character, progression and boss gates


A new W2 profile bootstraps one Level-1 Base, no equipped item, five distinct trial weapons in personal Pack. EQUIP is a real precondition for Start, not a load failure. There are eight slots in the representation, but the playable reward loop emits weapons, not a full 8-slot loot collection. Existing character scope matters; a seeded second Base fixture is not a new-character creation control.

Trial XP: small 1, brute 1.5, Foundation Warden 4, stored as hundredths. Level cost is 15+8L+L² XP to leave level L: sum L=1…29 gives 12,470 XP to level 30. Base grants 5 attribute points per gained level, 145 by level 30. The four primaries and validator exist. However no production caller spends points: see **PROG-001**. Automatic baseline/growth input arrays in the current Base composition do not justify inventing final class/weapon coefficients. New Gloves/Dagger still deal base damage; their primary-dependent addend cannot grow organically through manual allocation.

Matching family earns 100% of qualifying character XP separately, including at cap, from the accepted lethal action. Mastery’s cumulative threshold is 100+25(L−1)+5(L−1)²; level is capped by character level but excess XP is banked. Lv5 (280) +10% dual ATK only for matching held line; Lv8 (520) normal-only 80% of pre-DEF normal power to at most one distinct hostile within 48; stable selection, target’s own DEF, no secondary chaining or all-family passive. Preserve earned older banks, no retroactive refill.

One authored current gameplay area. Finite waves culminate in Warden on wave 30; active-wave regen 2 HP/s, no death revival; defeated player attempts retry under a new scope. Farm requires a genuine clear, loops at authored wave20. First Rank I requires current Level 30 plus the selected Base’s durable Foundation clear, valid eligible equipment, and explicit selection/confirmation; cancel writes nothing. Level and legitimate reserve retained; the current W2 slice grants read-only Rank I and does not release reserve or expose full Rank I combat. That is a scope boundary, not an undisclosed implemented Lv80 career. Ordinary character creation for a second career is not available in this W2 UI.

Independent source arithmetic: W10 cumulative 75.5 XP, W29 569; a campaign approximately 573–583 depending on optional ordinary deaths. Wave20 farm gives 26.5 XP; cadence-only floor ~78.59min at 1× or 19.65 ideal 4× ignores enemy survival, spawn cap, stalls and IO. This is a lower bound, *not* an observed owner session or assurance of the 2–3h/20–30h targets. Fresh controlled product play crossed W10 at tick 7,256 / Level 3 / 3 XP in current level, and W10 intermission at 8,216 / Level 3 / 16.5 XP; later two genuine deaths/retries, W16 / Level 5, established 20 earned and 20 unspent with all four primaries zero. The W30 GUT case is a strengthened seeded fixture. Class progression hours and native wall-clock W10/L30 pacing remain NOT RUN. The calculations above are source-derived; runtime and long-term pacing evidence are separated below.


Pinned sources: [exp_fixture_data.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/progression/exp_fixture_data.gd) · [attribute_allocation.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/attribute_allocation.gd) · [effective_primary_snapshot.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/stats/modifiers/effective_primary_snapshot.gd) · [v101_weapon_mastery_rules.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/mastery/v101_weapon_mastery_rules.gd) · [v101_first_advancement.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/v101_first_advancement.gd) · [wave_fixture.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/waves/wave_fixture.gd) · [test_w2_reward_rank1_transaction.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_reward_rank1_transaction.gd).


<a id="s08"></a>

## 08. Inventory, rewards, salvage and probabilities


Pack 30 and shared Stash 24 are independent capacities; 30×30 describes logical item icons, not 900 slots. A profile-wide monotonic instance ID belongs to exactly one equip/Pack/Stash location; transfers retain rolled values. An occupied-slot swap may use the new item’s vacated Pack place. A full destination or stale revision does not pre-remove the item. Equipped item salvage is not an in-battle action. The private character wallet is numeric, independent of Pack slots and the shared Stash.

|Enemy|P(item)|Unconditional Bronze / Silver / Gold|Gold and cog rolls (independent)|
|---|---:|---|---|
|Small|45%|45% / 0 / 0|30% ×1–3; 10% ×1 (means .60/.10)|
|Medium/large rules; actual brute uses large|35%|23⅓% / 11⅔% / 0|40% ×2–5; 20% ×1–3 (means 1.40/.40)|
|Boss|100%|54.545% / 36.364% / 9.091%|Guaranteed 100–150 / 30–40 (means 125/35)|

Two-stage roll (outer percentage, then eligible normalized weights); boss Gold is weight 5 out of 55, not 5% of kills. Five family weights equal once quality is determined. New Bronze 20–22 with zero affixes; Silver 23–25 with one; Gold 26–28 with two distinct affixes; allowed +1…2 Phys DEF, +1…2 Magic DEF and +2…4 HP. Original instance values remain persisted through clean transfer/reopen. The first eligible ordinary kill substitutes a single guaranteed Bronze award; a boss does not consume its marker. Full Pack intentionally forfeits that item and consumes that ordinary guarantee, never increments the item ID nor blocks XP/wallet. This is designed item overflow, not a save-loss defect.

Gold/cog balances are credited to the earning character using scoped kill receipts; salvage requires both currencies fit and stages both payout and single owned-instance removal. Bronze 1+1, Silver 2+2, Gold 3+3. No evidence of duplicate payments, ordinary gambling, or trading. Death/swap/other-character effects are covered in the existing exact artifact; normal 4.8 journey separately verified early XP/swap, not every rarity.

**INV-001:** For a single Base with empty Stash, deliberate confirmed removal of the last eligible Pack weapon leaves no Start/no combat/no in-game source of a replacement. Bootstrap grants only on new profile; a valid saved empty inventory stays empty. Protect the last accessible eligible copy or explicitly design a recovery route. Do not auto-grant on every empty load. Where another accessible eligible copy exists, this exact trigger does not apply. **SAVE-001** can separately roll back earlier legitimate inventory or private wallet values; not a duplicate economy producer.


Pinned sources: [v101_profile_items.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/v101_profile_items.gd) · [v101_w2_trial_reward_content.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w2_trial_reward_content.gd) · [v101_currency_roll.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/rewards/loot/v101_currency_roll.gd) · [v101_w2_equipment_rewards.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/rewards/loot/v101_w2_equipment_rewards.gd) · [v101_salvage_payouts.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/v101_salvage_payouts.gd) · [test_w2_inventory_acceptance.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_inventory_acceptance.gd).


<a id="s09"></a>

## 09. Save and recovery: the complete state transition that matters


The current W2 policy binds a fixed logical directory in the Godot user directory; W1/old trial histories are separate. ProfileSaveStore validates decodable primary/backup, rejects known incompatible/forward/content-invalid evidence, writes a temp snapshot, rereads it, rotates a valid previous primary into a single backup, and promotes temp. Dirty/corrupt/recovery paths are not all treated as a new game. The codec validates exact finite/safe numeric fields, identity/location consistency and v2 objects; profiles from other schemas must not be silently upgraded. If the save fails, the facade can retain current in-memory state; normal user quit fails closed on a recoverable failure, not “always lose on quit.” Filesystem process/power crashes on native Windows were not tested.

**SAVE-001 (P0, independently confirmed by source).** Two legitimate app instances open the **same OS save namespace** while both can write the same Base. This can include editor F5 and an exported app if those settings/users really match. Session revision starts in each process separately. Normal equip/selection, Start’s publications, and ordinary checkpoints do not require a matching current primary. One old but structurally valid full profile can replace a newer durable profile. The first intervening rotation may leave the newer graph in backup; a subsequent ordinary publication can replace even that backup. Retaining a single backup is not a concurrency policy. [Disk writer](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/profile_save_store.gd#L178-L284).

**An idle window is not necessarily harmless:** MvpGame.request_focus_checkpoint/request_quit_checkpoint lines 916–933 dispatch _checkpoint at 1281–1298; V101ProfileRuntime.checkpoint_current / _checkpoint_receipt_prefix at 1166–1198 writes the selected Base even if its revision is “clean.” Only periodic autosave uses a dirty check. UI revision guards, temp readback and the exact expected-primary proof on Rank I do not protect other whole-graph writes. Checking before/after an unlocked rename is not equivalent to atomic system-wide writer serialization.

Disposition: reject concurrent/stale writers before touching either file. Choose a single-process lease/serialized compare-and-commit plus clear recovery UX appropriate to target platform; preserve opaque/incompatible bytes. Make sure two processes cannot both pass the first check; do not conflate a process-local boolean with an OS-wide lease. Requalify clean recovery, existing v2 lineage, F5/export, backup retention and every normal writer. Owners should not close a suspected stale process on the assumption this is safe. No production save was read and no dangerous multiwriter scenario replayed.

Raw JSON byte order is not a logical equality guarantee; Rank I deliberately binds to exact approved primary bytes. Distinct epoch/identification of structurally identical copied historical +20 W2 payload is separately a migration/provenance policy issue: normal namespaces differ, and this audit did not demonstrate automatic import or actual owner corruption. Do not delete old saves or migrate by matching item name only. No full hardware power-loss/fsync claim or new migration policy is inferred.


Pinned sources: [profile_save_store.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/profile_save_store.gd) · [v101_profile_save_codec.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/v101_profile_save_codec.gd) · [v101_item_wire_codec.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/v101_item_wire_codec.gd) · [v101_profile_bootstrap.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_profile_bootstrap.gd) · [v101_profile_runtime.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_profile_runtime.gd) · [mvp_game.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/mvp_game.gd).


<a id="s10"></a>

## 10. Godot 4.8 qualification is partial, not a migration or a game launch failure


**Observed:** 4.8.stable.official.6b1d9928d Standard Linux x86_64. The clean editor import completed in 22.397s (sampled peak 887,776 KiB); all 261 first-party game/theme scripts, 23 scenes and 2 native resource files loaded: 286/286. The default no-arg W2 path initialized the five-item fresh profile and reopened cold. Existing GUT 9.7.1 (259 file digests verified) ran targeted typed-combat, skill-panel, projectile, seeded conquest and follow-on cases; see the [validation ledger below](#validation) for separate successful, invalid-environment and retest rows. A real W2 scene journey reached W16 without changing the product. No compiler error on these files.

**Independently confirmed gate mismatch:** project advertises 4.7 “GL Compatibility”; CI, exact executable check and Windows templates are pinned to 4.7.2 official ed1daf0bf. The unchanged canonical guard refused the owner engine (exit 1, wrong_version, before canonical tests). This is desirable for a pinned lane; it is a qualification gap, not evidence that the game cannot start in 4.8. A locally successful direct GUT invocation neither bypasses the canonical guard nor establishes a matching export template.

4.8 clean import rewrote exactly 53 *tracked importer sidecars* on the disposable copy (e.g. texture compression and mipmap alpha-coverage default fields), without changing tracked scripts, baked scenes or project.godot. No source was migrated. File-system cache differences and renderer/driver defaults can matter even when all PackedScenes load. No standalone tracked shader sources at this SHA; this does not certify engine shaders or textures on actual hardware. Audio shutdown diagnostics and keyboard focus were reviewed separately; keyboard issue also occurs on 4.7.2 and is not a 4.8 regression.

Native display, render timings, OS focus/minimize/restore, system audio, export PCK lookup, Windows file locking and persistence, GPU backend, font layout and physical iGPU remain NOT RUN. Xorg dummy listener could not initialize on this isolated runner; the dummy DisplayServer returned no graphics adapter/API. No screenshot or video is represented as a live render. Respect Godot’s [4.8 migration guidance](https://docs.godotengine.org/en/4.8/tutorials/migrating/upgrading_to_godot_4.8.html) and [official release binaries](https://godotengine.org/download/archive/4.8-stable/); local project compatibility must still be proved by the project tests. Keep the 4.7.2 lane; authorize a parallel exact 4.8 lane, validate artifacts and physical export, then decide migration.


Pinned sources: [project.godot](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/project.godot) · [toolchain.json](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/bootstrap/toolchain.json) · [check.py](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/bootstrap/check.py) · [windows_templates.json](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/release/windows_templates.json).


<a id="s11"></a>

## 11. Performance and memory: a measured hot path, not a native FPS claim


**Most defensible candidate:** ConquestDirector obtains a full detached host snapshot per pre-spawn check even to answer targeted liveness/identity questions; the running view obtains additional projections. SimulationHost sorts actor identities and creates detached actor rows. This keeps the boundary safe but scales with density and step count. It is not evidence that this is the largest native CPU or GPU contributor.

|Isolated 4.8 microbenchmark|1 actor|8 actors|24 actors|
|---|---:|---:|---:|
|Full detached snapshot median µs per call|15.512|107.304|399.116|
|Read one actor’s liveness median µs per call|4.264|4.248|4.680|

100 warm-up full snapshots; nine batches × 250 per path, median of per-batch averages, shared host, synthetic actor count, no graphics, not p99 latency or an interchangeable alternative for every full snapshot. 24 is synthetic stress, not an assertion of normal area cap. Nine-batch ranges from the same immutable host implementation are summarized below; the executable probe was external, not part of production. Verify on the target before optimizing and keep reductions phase-correct.

**Real scene’s controlled clock calls (not render frames):** at 1× 2,400 calls, median 1.245ms, p95 3.043ms, p99 11.426ms, max 134.699ms; 4× 600 calls, median 5.755ms, p95 9.372ms, p99 51.166ms, max 89.080ms. The two sequences had different actual tick counts and include the host’s scheduling noise. Do not convert into monitor FPS or attribute spikes to IO without a trace. Other candidates: HUD copies/serializes detached shapes at 4 Hz and on meaningful changes; enemy bar placement can scan overlapping boxes; multiple pending-step projections at 4×; synchronous checkpoint writes. Existing caps/reduced FX/retired-body queues are useful protections.

Eight warm Start→Return cycles ended at 127 menu nodes and zero orphan nodes. In the longer 93.355s controlled test, Pack reached 30; two genuine deaths and retries; final menu again 127 nodes/zero orphans. Sampled peak RSS 168,628 KiB in that journey; first clean editor import is a different process and workload. Some verbose exits reported retained AudioStreamWAV/AudioStreamPlaybackWAV refs, and one other run an ObjectDB warning; the focused audio experiment below narrows the trigger. Stable warm counts are reassuring, not proof of zero growth. No sustained gameplay memory leak established. A bounded order-of-shutdown observation is confirmed; responsibility on a real sound driver and any sustained memory growth remain unproven, not new P0/P1 defects.

To qualify: exact Win64 release on physical modern iGPU at native 1920×1080 and agreed low-end resolution, capture CPU/GPU P50/P95/P99/max, GC/allocations/scene caches and I/O timing for Pack 30/24 Stash, 1×/4× real crowded waves, repeated death/Return and 30–60 min late farm. Compare like seeds and close/open behavior; avoid inventing acceptance thresholds or porting renderer/profiler work into the save fix.


Pinned sources: [conquest_director.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/conquest/conquest_director.gd) · [simulation_host.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/simulation_host.gd) · [spawn_service.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/spawning/spawn_service.gd) · [arena_view.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/arena/arena_view.gd) · [enemy_layer.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/enemies/enemy_layer.gd) · [audio_director.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/audio/audio_director.gd).


**Matched engine calibration, not FPS.** Eight executions used the same unedited synthetic starting primary/backup, same seed, identical UI sequence and controlled clock, two vCPUs and alternating engine order. Every 1× pair reached W4 with 13.00 current XP at tick 2,399; every 4× pair W4 with 13.00 at tick 2,396. A separately randomized preliminary comparison was discarded.

|Engine / speed|Pipeline total per trial (range of two)|P95 per controlled call (range)|
|---|---:|---:|
|4.7.2 / 1×, 2,400 calls|5.811–5.975 s|5.116–5.281 ms|
|4.8 / 1×, 2,400 calls|5.727–6.076 s|5.934–6.320 ms|
|4.7.2 / 4×, 600 calls|5.150–5.707 s|19.657–23.279 ms|
|4.8 / 4×, 600 calls|4.089–6.404 s|15.444–31.181 ms|

The 1× ranges overlap and 4× ordering reverses. No defensible cross-engine speed regression or advantage; this is observer-inclusive CPU only, not native frame-time or a GPU sample.

**Shutdown isolation:** 4.8 empty control had no warning; AudioDirector plus one playing ambient immediately exiting retained exactly one AudioStreamWAV and one AudioStreamPlaybackWAV in 2/2 tests. Freeing the synthetic audio scene and allowing it to settle for 0.45s before quitting removed the warnings in 2/2 checks. The pinned 4.7.2 comparator produced the same pattern (one test per condition). This supports an audio teardown interaction, not an established growing gameplay leak. Test orderly shutdown/drain; do not add a hardcoded production delay from this result.


<a id="s12"></a>

## 12. Presentation and animation: authentic events, incomplete last-mile art


Production path: completed StepResult → CombatVisualProjection / presentation bridge → ArenaView → enemy/player rigs, ranged path, FX and audio. Committed family/accepted action identity drives cues, not the selected UI tab. The stock body and optional atlas paths share projection; historical production lab and preview scripts are not default product controllers. Rendering interpolation does not own HP, kill attribution or reward issuance. Locking origin matters when switching weapons midflight; a Wand bolt should not become a Sword hit from a menu change.

|Asset/gesture|Confirmed here|Not certified here|
|---|---|---|
|Sword/Wand|Runtime R02 references and held family change; true 4.8 Sword→Wand|Physical 1080p grip alignment, swing/readability and contact timing on both facings|
|Gloves|R01 held/runtime mapping; two-handed gesture/rig structural witnesses|Owner’s visual punch approval in motion, clipping under swap/death|
|Dagger|R01 mapping, original-target staged contacts, scoped projection|Owner cadence/overhead arc across all mirrored poses and actual pixels|
|Slingshot|Correct family, no Bow substitute; owns its facing at action start, shoots straight|Candidate R01 not registered as accepted held production art; exact icon/pose release and both facings visually outstanding|
|Enemies, HUD, FX/audio|Enemy scopes, fading retention, bounded effect rows and render-input checks; bounded lifecycle|Physical AA, crowd overlap, projectile/trail visibility, VFX density semantics, sound on device|

Multiple captures in tracked history are valuable references, not current frames in this review. Source art or PNG dimensions do not establish native in-engine fit. No Godot-rendered screenshot/video from this head on a target device was produced. No perceptual quality score. Qualify with the exact export: five families idle → normal → active → live swap → hit/death and Return, near/far shots and both facings at 1080p; compare family-committed contact and actual victim/frame. Keep candidate art separate until the owner approves. Per-path semantic notes are included in the coverage appendix.


Pinned sources: [combat_visual_projection.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/projection/combat_visual_projection.gd) · [arena_view.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/arena/arena_view.gd) · [v101_w2_weapon_visuals.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/v101_w2_weapon_visuals.gd) · [live_player_rig.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/live/live_player_rig.gd).


<a id="s13"></a>

## 13. Usability: a real focus regression, not an assertion that controls are dead


The menu exposes Base with empty equipment intentionally: select Pack → inspect real item ID and rolled values → compare with the same slot, equip, then Start. The first load’s five item copies are genuine; a disabled Start is meaningful but a missing initial keyboard target undermines discoverability. In-battle Speed 1–4 and live weapon commands act on the real session; Return requests a save. Shared Stash menu-only, Pack and Stash capacity independent. The read-only Rank I preview must not be mistaken for another playable character. The presentation uses actual kit/cooldown rows rather than inventing class actives.

**UI-001**: Headless native Godot viewport dispatched real Enter press/release with an explicitly focused live control. On the next settled tree, Pack open and close (MenuInventory), Equip_item_1, StartRun, and ReturnToMenu lost focus, even though the commands themselves completed. Inspect_item_1 and Speed_4 retained it. Reproduced on the 4.8 and 4.7.2 runtimes. MvpMain._restore_focus/_focus_default searches by prior name, filters directly queued controls not queued ancestors, and lacks a valid fallback when the same name is absent/disabled. Recommend semantic focus restoration once the replacement tree is live; assert get_focus_owner and visibility/enabled status, not merely emittable button signals. A later Tab/mouse may recover; do not call it a total menu lock. The observed key→next-focus transitions are described above; no framebuffer pixels were claimed.

INV-001 is not merely copywriting: confirm does irreversibly salvage the only usable weapon. Guard the transaction and communicate why a request is refused. PROG-001 is more than a missing label: no authorized application transaction exists to spend points. A stale already-open save window can publish on focus loss; a warning dialog alone is not a concurrency mechanism.

Logical default and override 1920×1080; icons are 30 logical pixels within larger hit controls. Static structure and headless viewports do not show text wrap, clipping, localization, contrast, overlapping enemy bars or UI accessibility on a physical display. No real pointer, screen reader, controller or touch conformance claim. Run keyboard-only and mouse-only journeys at 1080p and smaller window after correcting the focused-tree issue.


Pinned sources: [mvp_main.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/mvp/mvp_main.gd) · [inventory_screen.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/screens/inventory/inventory_screen.gd) · [test_menu_flow.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/unit/V06/test_menu_flow.gd) · [test_v101_pack_salvage_ui.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_pack_salvage_ui.gd).


<a id="s14"></a>

## 14. Test reliability and ways a green run can mislead


Exact reviewed [CI run](https://github.com/rua-den/void-rebirth/actions/runs/50270083220) and [artifact](https://github.com/rua-den/void-rebirth/actions/runs/50270083220/artifacts/17214362707): validated published SHA-256 728441ec6f6e90a6dfde7318a46c522bc2a3a670e82381642f832cb0ccc42f56. Read the artifact root report and top-level 55 JUnits (not nested copied historical Windows receipts): 1,225 passes, 71,615 assertions, all source-registered case identities accounted for, including the long W30 witness. Three smoke logs; expected failing controls for intentional assertion, zero tests, timeout, missing/wrong engine and suite mismatch. Feature verdict still BLOCKED. 140 unique manifest scripts, 262 W2 declared cases, nine additional nonmanifest declarations (runner demos, optional F15 bot and F00 cases) not included in those 1,225. No line/branch coverage percentage was measured.

|Signal|What it establishes|What it does not|
|---|---|---|
|Foundation runner, known negatives and exact JUnit|Dependency identity, recognized broken harness cases, actual tracked test identities in this recorded run|Future omitted critical case or every real UI workflow|
|Typed F02/weapon/projectile suites, cadence matrices|Frozen channels, normalized timing, phase ordering and scoped hits in selected fixtures|Physical frame pacing/late-game balance or native export|
|Synthetic advanced Rank I and mastered stats|Boundary calculations and persistence when a witness is manufactured consistently|Organic fresh point spending or actual hours to get there|
|Fresh local strict 4.7.2|16 suites, 475 cases/8,098 assertions before F07_CANONICAL timeout; default 120s unchanged|A fresh green complete suite, or failure of a damage assertion|
|Fresh direct 4.8|Selected GUT scripts, actual menu/retry journey, specific focus defect and seeded W30|4.8 canonical, test completeness or Windows device|

**TEST-002:** an unmodified verifier accepted a synthetic one-passing-case report for the two-case F07 script after the required 30-wave witness was withheld but the short sibling remained. This is a benign checker-sensitivity test, not evidence the actual CI omitted tests: exact artifact shows both. Add a required-case manifest or independently computed discovery and an omission negative control. **TEST-001:** tests/unit/V09/test_fx_polish.gd:136–145 calls paint() then checks assert_true(true); it may catch a runtime error but cannot tell that delayed paint actually drew nothing.

The three most important missing end-to-end invariants are independent writer ownership, at least one possible playable gear path after legal disposal, and spending newly earned points / persisted resulting effects. Add the real fresh keyboard transition. See [gaps](#gaps): each recommendation prioritizes the behavior not the number of test cases. A controlled synthetic oracle plus negative offline-art output test were feasible; production gameplay or destructive save mutation was not performed. Retain binary and timeout integrity; do not casually increase the deadline or remove the slow witness to produce green.


Pinned sources: [suites.json](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/bootstrap/suites.json) · [check.py](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/bootstrap/check.py) · [test_canonical_conquest.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/scenarios/F07/test_canonical_conquest.gd) · [test_fx_polish.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/unit/V09/test_fx_polish.gd) · [test_w2_cadence_matrix.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_cadence_matrix.gd).


<a id="gaps"></a>

### Prioritized regression gaps and acceptance oracles


| Priority | Missing or insufficient witness | Acceptance condition |
|---|---|---|
| P0 first | Independent long-lived legitimate writers + idle focus/quit, synthetic isolated directory only | Latest acknowledged whole-profile state and both copies remain protected; second process read-only/refused or serialized. Distinguish concurrent from same-frame UI calls. |
| P1 | Last accessible eligible weapon in one fresh Base; compare with genuine Stash replacement and full Pack | Refusal makes no wallet/ID changes, or approved rescue truly restores Start; no endless starter regrant after cold load. |
| P1 | Earn a level via authentic production encounter → spend through actual menu → cold reopen | Exact unspent decrease, effective supported primary changes, old/stale request rejected, on-equip effect visible on correct channel. |
| P2 | Mandatory long case discovery and constant visual oracle | Dropping long case fails even when short sibling passes; delay-active FX cases observe actual paint/recorded draw rather than assert true. |
| P2 | W2 keyboard-only fresh menu→Pack→equip→Start→Return/retry | Real viewport key, settled live visible enabled focus owner, mouse path unaffected. |
| P2 | 4.8 exact new canonical and release templates without overriding 4.7.2 | Both lane pins fail on wrong engine and full expected case IDs execute; 4.8 Win64 no-arg/F5 cold product running on native hardware. |
| P2 | Full Pack/Stash, crowded repeated 4× farm/return, debug and release | Device frame percentiles, traced missed budget and stable memory, scoped events/rewards persist; separate device audio exit retention from growth. |
| P2 | Organic wall-clock W10→L30 on declared desktop workload | Record balance, XP ledger, controller choices, pauses and wall clock; no accelerated manual delta, overpower fixture or shortened campaign. |
| P3 | Offline WAV positive and negative output | Successful capture yields all valid outputs; invalid directory returns nonzero and is not counted as delivered. |


<a id="s15"></a>

## 15. Build, exports and branch-operational qualification


Bootstrap pins Standard 4.7.2 official executable per OS, GUT 9.7.1 exact revision/archive and 259 dependency file checks. CI calls the same bootstrap gate; optional harness diagnostics may intentionally exit nonzero. Normal 4.8 raw tests are separate and named. Project config and native icons declared at 1080p GL Compatibility. Editor F5 includes log target plus rewarded W2 alias; default no-arg exported code uses same W2 policy. Malformed/retired selector rejection precedes store creation; keeping that boundary protects old saves.

Windows Desktop export preset uses x86_64, separate PCK, release templates, GL compatibility and native icon; editor lab, docs/tests/tools/addons and other nonruntime roots are excluded by preset and a first-party stage allowlist. build_windows.py builds material from committed input, checks allowed paths/required runtime roots incl explicitly loaded JSON, verifies template/PE/payload and checks packaging. A stage allowlist overlapping a preset deserves an asset-load smoke from the *export*, not just script compilation in the editor. Dynamic atlas/held/gear references and 53 regenerated .import sidecars are a particular migration gate. Actual unsigned current Win64 EXE/PCK or templates were not produced or launched here; do not synthesize a download link or tell the owner to install an engine.

TOOL-001: version qualification gap. Keep 4.7.2 passing and add separately authorized matched 4.8 runner/templates rather than disabling protection. TOOL-002: offline AudioRender utility prints each save_to_wav error but exits zero even if all 17 output WAVs fail. Proven on clearly synthetic non-directory output. It is not used to play normal audio and is not a game startup issue; return failure when directory creation or any write fails and verify target data. No tool/CI/source modified here.

An exact existing CI artifact was downloaded by ID rather than launching workflows. Clean source archive import and source git status were isolated from historical data. Commands, runtime limitations and exit conditions appear in [validation results](#validation); environment-independent CLI examples there normalize only private temp paths. No replacement/upgrade, patch, commit or release candidate was created.


Pinned sources: [export_presets.cfg](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/export_presets.cfg) · [build_windows.py](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/release/build_windows.py) · [toolchain.json](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/bootstrap/toolchain.json) · [windows_templates.json](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/release/windows_templates.json) · [audio_render.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/audio/audio_render.gd).


<a id="s16"></a>

## 16. Consolidation and recovery: behavior checked, restore not certified


The current subject is ten commits ahead, zero behind the earlier owner F5 snapshot 9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1. The comparison records 40 changed paths and zero changes under game/, assets/, project.godot or export_presets.cfg across this exact range. Current branch changes include test/CI and documentation as well as reference evidence: do not call the whole difference documentation-only. The final commit c5d607a9 versus its immediate parent is an administrative closeout, not a fresh engine feature. Stable main is intentionally different from develop.

Reconciled tracked maintenance inventory: 207 named original heads and 207 distinct original full SHAs; 2 original retained, 119 archive/delete, 86 safe/delete = 205 marked deleted. New develop plus the two originals accounts for the three observed current heads, not three original retained heads. No cleanup performed in this audit. [Inventory](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/maintenance/BRANCH_INVENTORY.csv), [integration matrix](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/maintenance/INTEGRATION_MATRIX.md), [recovery instructions](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/maintenance/RECOVERY_GUIDE.md).

Behaviorally checked preserved surfaces: new W2 entry/old selector refusal, unique starter copies, five kits / correct Sling not Bow, held-family passives/mastery including delayed origin, split inventory, wallet/loot/first-drop policy, one-confirm Rank I and read-only UI, scoped retry/reset and stale-scope rejection. Candidate Sling art remains separate; end-user render and Win64 device gates did not silently transfer into develop. Historical replay hash/evidence demonstrates what its old candidate did, not today’s profiled hardware or this audit’s fresh run.

The owner’s external recovery manifest names a full bundle with SHA-256 241f058546bdb529b1d179620cfee26bcbe6992e178ebb89f083f1eefac6e885. Exact bundle not accessible from this cloud; no bundle hash verification, git bundle verify, 207-ref restore or independent byte-for-byte restoration performed. Documentation and row consistency are verified; historical recovery receipts are not independently restored here. Do not conclude every retired experiment is present in game. Before any future cleanup, compare exact archived ref/content and evidence, restore a sample to a new isolated destination, and preserve stable props/user data. No deletion, merge, branch resurrection or mirror push is proposed now.


Pinned sources: [BRANCH_INVENTORY.csv](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/maintenance/BRANCH_INVENTORY.csv) · [INTEGRATION_MATRIX.md](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/maintenance/INTEGRATION_MATRIX.md) · [RECOVERY_GUIDE.md](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/maintenance/RECOVERY_GUIDE.md) · [VALIDATION_REPORT.md](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/maintenance/VALIDATION_REPORT.md).


<a id="s17"></a>

## 17. W3 readiness: HOLD expansion, not the combat design


Useful base to retain: deterministic command/phase seams, single authoritative HP, actual five-family kit definitions, scoped projectiles/rewards, staged graph commits, separate character wallet and shared stash, explicit W1/W2 namespace and intent/read-model separation. Adding one data-only variant or basic enemy that uses existing range, targeting, timing, channel and delivery should not require another combat engine. Real new shared mechanics need a small bounded primitive plus witnesses; do not add an abstract system before any accepted content uses it.

**Blockers before new major scope:** single-writer save correctness and preservation of existing progress; a legal path to recover from last-weapon removal; a real attribute allocation transaction driving bonuses; credible case-level release gate; honest owner decision on 4.7.2/4.8 support; minimum representative performance and rendered evidence for the expansion’s workload. Gating on these does not authorize fixing them. Real UI keyboard fallback and clear W2 acceptance must precede a claim of full usability. It would be unsound to tackle Rank I stats, bigger inventories and new skills while the organic primary ledger and disk writer are not safely usable.

|Change proposal|Smallest justified approach|Defer/reject|
|---|---|---|
|Another weapon/skill/effect|Author against the shared scheduler, typed delivery and stat inputs; test one new expression in ordinary play|Per-family engine, separate HP or VFX-triggered damage|
|Another profession or area|Only after policy/earned loop; explicit gate, roster and scoped reward tests|Baking final Lv80/15-family balance into current preview|
|More enemies and loot|Profile repeated snapshots first; retain bounded reusable effects/roll groups|Threading/pathfinding overhaul on an unmeasured device|
|New input platform|Map intents to existing application facade, new headless + device tests|Mixing touch/controller design with a save fix|
|Stronger presentation|Approve missing art; test real exact export at 1080p; keep render as consumer|Replacing stock renderer/rig before a measured defect|

W2 development verdict is a *limited* GO for owner-authorized stabilization, not approval to merge, release, develop W3 or start implementation in this assignment. First separate writers and transactions, then qualify on the actual target. Open Rank I tree/XP pacing, class scaling numbers and later modes must be specified deliberately rather than inferred from fixture data.


Pinned sources: [REUSE_ARCHITECTURE_LOCK.md](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/v1.0.1/REUSE_ARCHITECTURE_LOCK.md) · [MASTER_SPEC.md](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/v1.0.1/MASTER_SPEC.md) · [DECISIONS.md](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/v1.0.1/DECISIONS.md).


<a id="s18"></a>

## 18. Proposed order, prerequisites and acceptance (do not execute)


Sequence A immediately; attach I-style behavioral regressions to every fix rather than waiting for a late QA pass. C’s last-weapon protection can be designed in parallel with A but **one** writer integrates the shared profile runtime/transaction boundary. B mostly preserves verified behavior; do not rewrite a working action system to increase audit throughput. Effort XS/S/M/L is relative, not a time estimate.

|Phase / priority|Affected files / prerequisite|Smallest action, benefits and proof|Effort / risk / decision|
|---|---|---|---|
|A • Critical integrity, SAVE-001|ProfileSaveStore, V101ProfileRuntime, startup/lifecycle; preserve closed backups first|Single writer from open through commit or equivalent serialized compare-and-commit; reject stale before touching either file. Require two independent legitimate writers including idle focus/quit, Start and crash/lease exit; both durable copies safe. Recheck one-process temp/rollback.|M / high; owner chooses refusal/read-only/takeover UX. One writer for store + publication.|
|B • Combat correctness|Host/scheduler/typed definitions; lock current vectors|No confirmed broad damage fix. Preserve equal-tick deterministic trace, stopped Dagger, Sling first intercept, delayed Wand provenance, source + target DEF order. Write one new real-path witness only where a gap exists.|S / medium; QA/weapon data may work separately without changing scheduler contracts.|
|C • Progression/economy, INV-001 + PROG-001|Profile items, inventory menu, runtime and attributes; stage after A’s write contract|Reject last reachable usable weapon or intentional rescue; real earned point spend, stale rejection, cold reopen and matching bonus. No blind restock. Test empty Stash vs eligible replacement; no duplication or payout on rejection.|S + M / medium-high; owner chooses rescue policy, allocation interaction and outstanding coefficients. Distinct UI prototypes may run in parallel; serialize runtime changes.|
|D • Engine migration, TOOL-001|Bootstrap/toolchain, CI, export templates, .import; no gameplay patch prerequisite|Keep current 4.7.2 evidence intact; add separate 4.8 lane with checksum-pinned engine/templates; review 53 sidecars; canonical discovery, cold import and exported asset lookup.|M / high; owner chooses supported engine matrix; externally staged qualification parallel to A/C.|
|E • Performance/memory, PERF-001|Host snapshot, conquest pre-spawn, views and audio teardown; need representative hardware workload|Obtain 1080p Windows profile/hitch/IO/memory trace, trace two WAV refs at exit. If relevant, use narrow scoped read or reuse an immutable snapshot at correct phase. Confirm identical authoritative trace and stable long farm.|M / medium; approve hardware and threshold; defer speculative caching/threads. One writer per host/phase seam.|
|F • Targeted architecture, ARCH-001|MvpGame/profile runtime, read models; after A/C behavior tests|Extract one detached view projector or single transaction seam; compare stable graph and end-to-end output. Do not separate HP/rewards into competitors.|M / high if broadened; one integration writer, other lanes may author fixtures.|
|G • Debt/tooling, TOOL-002|offline audio_render.gd and focused utility test; separate from in-game audio|Treat all WAV write failure as command failure; retain positive success with actual files. Correct stale “dormant” comments on next touch; contain duplication, avoid rewrite.|XS–S / low; independent utility owner; cosmetic work deferrable.|
|H • UI/presentation, UI-001|MvpMain focus lifecycle, actual five assets; owner decisions on Sling/Dagger poses|Explicit valid focus fallback on each new stage, verify viewport Enter + actual focused visible control. Physical 1080p family/facing/cooldown/pose clips on exact build; avoid substituting Bow.|S UI / M acceptance / medium; independent art review; one view owner.|
|I • Gate reliability, TEST-002 / TEST-001|check.py, suites.json, V09 FX tests; case identity list/parameterized semantics|Require mandatory long witness and meaningful no-paint oracle; tests catch absent/changed behavior without changing deadlines. Run existing negatives plus omitted sibling. Integrate early with A/C/D.|S / medium; QA owns tests, CI owner approves manifest policy; no changes in audit.|
|J • W2 stabilization|All higher-risk defects closed, supported engine/device known|Run exact fresh canonical and raw cross-version lane; private copy native F5/EXE save/switch/real desktop focus, W30/retry, organic W10/L30 wall-clock, inherited W1 nonimport. Verify G10 all-five visuals and low-end performance.|L verification / high release risk; owner judges acceptable art, pacing and release scope.|
|K • Future readiness|A/C closed, primary allocation meaningful, J evidence, one-writer ownership|Approve next bounded W3 slice only if W2 behavior and persistence remain green; first data-only addition and one rollback plan. Keep Rank II/III/network outside current scope.|M planning / medium; separate explicit owner authorization.|

Before public release: no open P0; resolve progression/inventory/UI; qualifying pinned engine/export, clean/cold target device, recovered copies, durable historical data, accessibility and tangible visual evidence. Before W3: at minimum A/C plus proportional F/I and measured target baselines. Before additional owner play on valued saves: A. Safe to defer: cosmetic comment grooming, nonactive labs, extra content, render-pipeline rewrite, network scaffolding. An additional feature team or branch is not a mitigation for missing writer ownership.


Pinned sources: [profile_save_store.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/profile_save_store.gd) · [v101_profile_items.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/v101_profile_items.gd) · [attribute_allocation.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/attribute_allocation.gd) · [check.py](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/bootstrap/check.py).


<a id="s19"></a>

## 19. Eighteen scoped technical verdicts


GO is limited to the evidence and scope in that row; it is not permission to implement or ship. HOLD identifies an actual defect or missing mandatory acceptance combined with a clear decision gate. INSUFFICIENT EVIDENCE means the requested broad property could neither be fairly certified nor disproved.

|#|Area|Verdict|Evidence, boundary, uncertainty and next action|
|---:|---|---|---|
|1|Overall gameplay correctness|HOLD|Early authentic W2 loop, retry and five kits work; P1 organic points and final weapon break ordinary progression. Close INV/PROG and repeat fresh route.|
|2|Combat determinism|GO|Equal accepted fixed-tick/input scope, stable phase/actor ordering, case-specific exact/4.8 evidence. Not equal wall time or cross-platform bitwise movement; add device trace.|
|3|Weapon correctness|GO|For **five Base combat kits and typed delivery only**, not all rendered art or organic primary growth. Source plus targeted GUT/real swaps. Preserve frozen terms; resolve PROG/UI and qualify art separately.|
|4|Character progression|HOLD|Real XP, reserve and mastery; PROG-001 prevents spending earned points, Rank I intentionally read-only. Add real transaction and fresh cold proof.|
|5|Save/data integrity|HOLD|Strong one-process codecs and rollback; SAVE-001 irrecoverable stale writes with same namespace. Serialize writers and verify recovery on target.|
|6|Inventory/economy safety|HOLD|Scoped receipts, caps and instance uniqueness supported; last reachable weapon can be salvaged, plus same-store integrity exposure. Resolve INV/SAVE and retest.|
|7|Godot 4.8 compatibility|INSUFFICIENT EVIDENCE|Raw import/compile and actual Linux headless play pass; current canonical rejects, export/native unavailable. Decide engine policy and qualify matched template/device.|
|8|Runtime performance|INSUFFICIENT EVIDENCE|Controlled 4× CPU and snapshot scaling measured; no GPU frame timings, late farm, native iGPU. Capture and profile target.|
|9|Memory/resource lifecycle|INSUFFICIENT EVIDENCE|Eight cycles return to 127 nodes/zero orphans; observable audio exit warnings without sustained growth proof. Soak/profile native audio and process exit.|
|10|Architecture maintainability|GO|Bounded W2 stabilization with real layered owners; measured facade/runtime coupling makes unbounded parallel expansion unsafe. Preserve shared authoritatives and extract one seam after tests.|
|11|Technical-debt condition|HOLD|Functional debt at persistence/earned progression boundary cannot wait; facade and repeated snapshot copies are secondary. Prioritize A/C then proof-led F/E.|
|12|Automated test reliability|HOLD|Exact artifact is real/complete; missing critical-case oracle and literal visual assertion, plus fresh strict timeout. Repair TEST-002; repeat canonical without increasing threshold.|
|13|Presentation readiness|HOLD|Functional consumed events/stock art; Slingshot R01 and all-five native clips not accepted. Produce exact native render, no substitute.|
|14|UI/usability|HOLD|Ordinary actions work; real Enter loses focus after Pack/equip/Start/Return; no complete allocation UI. Resolve UI-001/PROG-001, then native/resized keyboard proof.|
|15|Owner playtest on valued save|HOLD|P0 same-namespace risk. A bounded single-process disposable synthetic playtest is possible; cannot call release/valued-profile generally safe.|
|16|Continued W2 development|GO|Only corrective stabilization after explicit owner approval; no funded work started. Bound writers/eligibility/earned path, one integration surface.|
|17|W3 development readiness|HOLD|Do not add new feature scopes before W2 persistence, progression, reachable inventory, gate reliability and target baselines.|
|18|Public release readiness|HOLD|P0 + P1s, unsupported owner-engine lane, missing exact native/iGPU/export and visual sign-off. Existing job itself marks feature BLOCKED.|

**Bottom line:** keep host, typed combat math, family data, staged reward projection and W1 history. Correct the durable writer first, then the two ways legitimate progress becomes unusable, then qualify the actual engine/device. No substantive combat arithmetic defect or definite persistent memory leak was proved. Stop after presenting the report; every proposed change requires a new owner decision.


Pinned sources: [project.godot](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/project.godot) · [INTEGRATION_MATRIX.md](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/maintenance/INTEGRATION_MATRIX.md) · [FINAL_W2_PLAN.md](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/visual/reviews/w1-live-swap-windows/FINAL_W2_PLAN.md).


<a id="traceability"></a>

## Appendix A. Requirement traceability · 67 entries


39 canonical [D01–D39 decisions](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/v1.0.1/DECISIONS.md), eight W1 boundary groups and twenty W2 requirements. The dated [final W2 decisions](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/visual/reviews/w1-live-swap-windows/FINAL_W2_PLAN.md) supersede earlier affix, Mastery, multi-hit, launch and payout assumptions; the [W1 packet](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/docs/v1.0.1/W1_PACKET.md) is a compatibility boundary. Every row’s runtime root is the ordinary W2 MvpMain→MvpGame flow unless specifically marked fixture, future or hardware. A linked test identifies a relevant oracle, not a claim every case was rerun at 4.8. Later rank/mode plans are not counted as missing W2 bugs.


### V101 requirements


| ID / status | Required / owner-approved scope | Implementation / relevant test | Current behavior / difference and finding |
|---|---|---|---|
| V101-D01 · IMPLEMENTED_PARTIALLY_VERIFIED | New Base character can equip Tier 1 Bronze/Silver gear and try exactly five trial weapon families: Sword, Slingshot, Wand, Gloves, Dagger. Each equipped family grants its normal attack, one weapon active and one weapon passive. Class selection unlocks class-specific skill tree and two additional weapon families; detailed unlock requirements remain data. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_w2_playtest_policy.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_locked_weapon_content.gd) | Five Base normal/active/passive kits reachable; expanded class families intentionally not playable in this slice. |
| V101-D02 · PARTIALLY_IMPLEMENTED | Permanent profession choice per character. Create another Base character for another profession; no class switching or rebirth exception. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_profile_runtime.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_reward_rank1_transaction.gd) | Permanent committed Rank I and read-only existing roster; create-another-Base flow not available to a fresh W2 owner, future tranche. |
| V101-D03 · IMPLEMENTED_PARTIALLY_VERIFIED | First advancement requires level and Foundation Boss defeat; no mandatory mastery of all five trial weapons. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/v101_first_advancement.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_reward_rank1_transaction.gd) | Current character must have Level 30 and real durable own Foundation clear; no five-family mastery gate. |
| V101-D04 · IMPLEMENTED_PARTIALLY_VERIFIED | Base to Rank I at level 30 plus Foundation Boss defeat. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/v101_first_advancement.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_reward_rank1_f5.gd) | Bound menu confirmation uses approved level/boss plus valid current gear; no fresh organic Level 30 journey in audit. |
| V101-D05 · IMPLEMENTED_PARTIALLY_VERIFIED | Continuous Character Level across ranks; no reset or separate Class Level. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/v101_first_advancement.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_reward_rank1_transaction.gd) | Level and historical legitimate earnings retained at Rank I boundary; no enabled Rank I combat. |
| V101-D06 · IMPLEMENTED_PARTIALLY_VERIFIED | Equipment eligibility checks Character Level, Class Rank and class/weapon restrictions; eligible lower-tier items remain usable. Base is Tier 1. Rank-to-tier mapping beyond Base and required levels are TBD. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/v101_profile_items.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_locked_weapon_content.gd) | Eligibility with rank, level, family and slot; bounded Base tier. Later mappings not invented. |
| V101-D07 · IMPLEMENTED_PARTIALLY_VERIFIED | Individual item instances have rolled stats, with quality-specific ranges. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/rewards/loot/v101_w2_equipment_rewards.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_item_quality_contract.gd) | Actual per-instance quality/main rolls and affixes, deterministic admitted identity. |
| V101-D08 · IMPLEMENTED_PARTIALLY_VERIFIED | Main stat values and secondary affix types/values are random. Roll once on creation; persisted item instance does not reroll on equip/load/transfer. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/rewards/loot/v101_w2_equipment_rewards.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_inventory_acceptance.gd) | W2 creation rolls once; transfer/equip/cold reload preserve item IDs and stored values, not rerolled. |
| V101-D09 · SUPERSEDED | Bronze: one secondary affix; Silver: two. Tier and quality are distinct. Additional qualities are future scope. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w2_trial_reward_content.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_item_quality_contract.gd) | D09 original Bronze1/Silver2 valid historical; dated W2 supersession new Bronze0/Silver1/Gold2, retain prior rolls. |
| V101-D10 · IMPLEMENTED_PARTIALLY_VERIFIED | Exactly eight equipment slots: Weapon, Helmet, Chest, Pants, Gloves, Boots, Necklace, Ring. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/v101_profile_items.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_inventory_acceptance.gd) | Eight slot IDs retained; weapon-only active early loot does not imply eight shipped equipment art sets. |
| V101-D11 · IMPLEMENTED_AND_VERIFIED | HP shared; separate Physical ATK, Magic ATK, Physical DEF, Magic DEF. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/health/actor_combat_state.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/unit/F02/test_damage_and_death.gd) | Shared HP authority; physical/magic attack and respective target defenses. Fresh 4.8 focused GUT and actual battle. |
| V101-D12 · PARTIALLY_IMPLEMENTED | Automatic baseline class growth plus manually allocated attribute points on leveling. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/attribute_allocation.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/unit/V101_W1_STATS/test_typed_hp_reconciliation.gd) | Earned points and ledger exist, fresh play has no action to manually spend; baseline growth config is partial/untuned. **PROG-001** |
| V101-D13 · PARTIALLY_IMPLEMENTED | Four primary attributes STR, AGI, VIT, INT; DEX is not separate. Coefficients are TBD. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/stats/modifiers/effective_primary_snapshot.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_effective_primary_snapshot.gd) | Four stat IDs, no DEX; fresh allocations unusable. Final coefficients undecided. **PROG-001** |
| V101-D14 · PARTIALLY_IMPLEMENTED | Hybrid scaling: class determines base growth; weapon family determines attack attribute scaling. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_profile_runtime.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_w2_visible_weapon_kit.gd) | Typed hooks, damage-channel constants and some primary terms exist; current fresh context does not deliver full class/weapon growth; no numerical coefficients inferred. **PROG-001** |
| V101-D15 · IMPLEMENTED_PARTIALLY_VERIFIED | Refund allocated attribute points free at successful class advancement; preserve level and legitimate progression. Ordinary respec policy TBD. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/v101_first_advancement.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_reward_rank1_transaction.gd) | Advancement refunds allocated points in supported fixture; organic allocation absent. General respec not part of W2. **PROG-001** |
| V101-D16 · PARTIALLY_IMPLEMENTED | Attribute points per level: Base +5, Rank I +7, Rank II +10. Initial point grant and boundary implementation documented separately as proposals. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_conquest_rewards.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_reward_rank1_transaction.gd) | Base +5/level accrues but cannot be spent organically; Rank I +7/Rank II +10 refer to later playable slices. **PROG-001** |
| V101-D17 · IMPLEMENTED_PARTIALLY_VERIFIED | Weapon skill effectiveness combines equipment tier and per-character, per-family Weapon Mastery. Swapping to another item in same family retains mastery. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/mastery/v101_weapon_mastery_rules.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_mastery_loadout_binding.gd) | Family mastery stays with character/family, not item; current active gate Base Tier1 only. |
| V101-D18 · IMPLEMENTED_PARTIALLY_VERIFIED | Mastery EXP derived from earned Character EXP while using the relevant weapon; separate grant, not deducted from Character EXP. Ratio TBD. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_w2_mastery_reward_credit.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_mastery_credit_gamepath.gd) | 100% separate W2 XP to accepted lethal family, not retroactive or all-family. Legacy10% is not W2. |
| V101-D19 · IMPLEMENTED_PARTIALLY_VERIFIED | Weapon skill evolves at mastery milestones; no extra independent mastery skill tree. Specific stages, cap and effects TBD. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/mastery/v101_weapon_mastery_rules.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_mastery_lv8_splash.gd) | Lv5 matching dual ATK; Lv8 one normal-only nonrecursive splash. No independent skill tree. |
| V101-D20 · OUT_OF_CURRENT_SCOPE | Class skills use Skill Points and Skill Books (or book fragments for special unlocks); ordinary skills learned with points. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/v101_first_advancement.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_rank_progression_status.gd) | Real Class Skill Book/skill-tree spend is beyond current read-only Rank I W2 slice. |
| V101-D21 · OUT_OF_CURRENT_SCOPE | Skill Points from level-ups plus special one-time boss/milestone rewards. Rates and thresholds TBD. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/v101_profile_save_codec.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_rank_progression_status.gd) | Full skill-point grants/special milestones beyond Base W2, not assumed implemented. |
| V101-D22 · IMPLEMENTED_PARTIALLY_VERIFIED | Weapon active has dedicated slot. Base 0 class-active slots, Rank I 2, Rank II 3, Rank III 4. Learned eligible passives active; equipped weapon passive only for the current family. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w2_base_weapon_content.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_weapon_skill_panel.gd) | Base has 0 class actives, one cooldown-only weapon active, passive only when equipped; five-sheet display is not five grants. |
| V101-D23 · IMPLEMENTED_PARTIALLY_VERIFIED | Weapon active uses cooldown only; Class Active uses cooldown and class-specific resource. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/action_scheduler.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_locked_weapon_content.gd) | Weapon actives use shared appropriate lane cooldown; class resource spend deferred with class skills. |
| V101-D24 · OUT_OF_CURRENT_SCOPE | Every class has baseline time-based resource regeneration plus class-specific combat generation. Proposed resource names/mechanics are not yet locked. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_profile_runtime.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_rank_progression_status.gd) | Class resources, gain/regen not playable in current preview; no invented sample implementations. |
| V101-D25 · PARTIALLY_IMPLEMENTED | Smart Auto Battle default plus player-configurable conditions/priorities. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/controllers/idle/idle_player_source_factory.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_locked_weapon_content.gd) | Automatic controller is live; no W2 custom rule authoring screen. Long-term D25 stays ahead of Base slice. |
| V101-D26 · PARTIALLY_IMPLEMENTED | Movement policy combines class, weapon and selectable tactical preference (Aggressive/Balanced/Defensive). | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/controllers/idle/idle_player_source_factory.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_locked_weapon_content.gd) | Weapon/controller range/kiting policies are active; a player tactical preference selector is not an active W2 control. |
| V101-D27 · IMPLEMENTED_AND_VERIFIED | Damage timing varies by action type (melee contact, projectile travel/impact, spell cast/release/impact, instant effects). Battle domain owns damage, not visuals. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/action_delivery.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_projectile_trace.gd) | Melee contact, straight first-contact and locked homing run through authoritative host; visuals consume outcomes. Fresh raw typed GUT and source. |
| V101-D28 · IMPLEMENTED_PARTIALLY_VERIFIED | Independent Attack Speed, Cast Speed, Cooldown Reduction, Projectile Speed. Do not couple all four to AGI. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/action_timing.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_locked_weapon_content.gd) | Separate attack, cast, projectile speed and CDR; discrete ceiling and a separate normal cooldown can limit sustained AS. |
| V101-D29 · IMPLEMENTED_PARTIALLY_VERIFIED | Action Queue + Cancel Window; legal transitions are authoritative and defined per action. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/action_scheduler.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_locked_melee_sequence.gd) | Scoped active action plus pending request and authored cancellation; late token does not reset cooldown. |
| V101-D30 · OUT_OF_CURRENT_SCOPE | Rank II requires level, advancement boss, Gear Score and Class Fragments; no mandatory mastery gate. Future implementation. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/v101_first_advancement.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_rank_progression_status.gd) | Rank II level/gear score/fragments/advancement boss not requested in current W2. |
| V101-D31 · IMPLEMENTED_PARTIALLY_VERIFIED | Rank I unlock at level 30, Rank II at 80, Rank III at 150. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/v101_first_advancement.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_reward_rank1_transaction.gd) | Rank I L30 requirement real; thresholds 80/150 are futural design, not current playable ranks. |
| V101-D32 · PARTIALLY_IMPLEMENTED | Rank-level cap plus bounded EXP Reserve released after successful advancement. Mastery continues on original battle EXP at cap; reserve release cannot grant duplicate mastery. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_conquest_rewards.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_reward_rank1_transaction.gd) | Reserve and independent family XP bank; current read-only Rank I deliberately preserves reserve without release. Future progression not current. |
| V101-D33 · PARTIALLY_IMPLEMENTED | V1.0.1 playable through Rank I level 80: five professions, fifteen families and progression/battle systems. Rank II/III gameplay, Action/PvP and menu/visual overhaul deferred. Minimum functional UI and presentation integration are required. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_profile_runtime.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_reward_rank1_f5.gd) | V1.0.1 overall goal broader; shipped branch presently Base+read-only Rank I only, not Level80 fifteen-family content. |
| V101-D34 · PARTIALLY_IMPLEMENTED | Sequential Area unlocking, level/boss gates, return to prior maps, Infinite Farming after boss. Area count and exact level bands TBD. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/waves/conquest/conquest_run.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/scenarios/F07/test_canonical_conquest.gd) | One authored area, wave30 Foundation and repeatable farm; multi-area progression is future content. Seeded 4.8 fixture W30; controlled product W16. |
| V101-D35 · PARTIALLY_IMPLEMENTED | Smart Loot prioritizes current profession; off-class drops allowed. Target Farming via authored area/enemy/boss tables. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/rewards/loot/v101_w2_equipment_rewards.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_ordinary_rewards_pipeline.gd) | Equal five-family Base trial plus authored enemy groups; profession-smart loot/target farming later. |
| V101-D36 · IMPLEMENTED_PARTIALLY_VERIFIED | Personal Inventory plus profile-wide Shared Stash; transfer retains item instance ID and rolled stats, equip still checks eligibility. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/v101_profile_items.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_inventory_acceptance.gd) | Base personal Pack30, shared Stash24; identity persists; one process sufficient for in-memory invariants. Last weapon salvage risk independent. **INV-001;SAVE-001** |
| V101-D37 · IMPLEMENTED_PARTIALLY_VERIFIED | Closed Beta clean reset of all V1.0 progression, items and characters. No migration or legacy gameplay mode; everyone starts Base in a new save namespace/schema. Do not destructively erase old files as part of implementation; old data is ignored, not imported. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_w2_playtest_policy.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_product_entry_route.gd) | Fresh W2 namespace, retain earned W2, old V1 not imported/deleted or offered as menu. Copied structurally identical historical data lacks distinct epoch proof. |
| V101-D38 · IMPLEMENTED_PARTIALLY_VERIFIED | One shared Battle Core, mode-specific Balance Rulesets. V1.0.1 implements Idle only; future Action/PvP consume the same authoritative rules with mode-specific tuning. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/simulation_host.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_cadence_matrix.gd) | One typed battle core under actual Idle controller; future Action/PvP not product modes or network guarantees. |
| V101-D39 · IMPLEMENTED_NOT_VERIFIED | Balanced progression targets: level 30 in 2–3 hours, level 80 in 20–30 hours cumulative farm time. Targets, not hard guarantees. | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/progression/exp_fixture_data.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/scenarios/F07/test_canonical_conquest.gd) | Proposed pacing targets not measured: fresh controlled real run only to W16/L5; seeded W30 not owner elapsed time or L30/L80. |


### W1 requirements


| ID / status | Required / owner-approved scope | Implementation / relevant test | Current behavior / difference and finding |
|---|---|---|---|
| W1-01 · SUPERSEDED | W1 rollback; no current menu choice | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_w2_playtest_policy.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_product_entry_route.gd) | W1 retained in Git/tests and separate inputs; not a new launch option. |
| W1-02 · IMPLEMENTED_PARTIALLY_VERIFIED | One HP authority; typed damage and stat contributions | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/health/actor_combat_state.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/unit/F02/test_damage_and_death.gd) | Current W2 reuses the protected W1 host and channel math, not separate HP. |
| W1-03 · IMPLEMENTED_PARTIALLY_VERIFIED | W1 schema2 read/write plus incompatible/future guard | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/profile_save_store.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_wallet_store.gd) | Codec and guarded store retained; strong single-process handling does not qualify interprocess safety. **SAVE-001** |
| W1-04 · IMPLEMENTED_PARTIALLY_VERIFIED | W1 starter Sword/Wand, typed target and action mode | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w1_battle_content.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_locked_weapon_content.gd) | W2 retains typed actions; superseded historical starter item IDs are not new W2 items. |
| W1-05 · IMPLEMENTED_PARTIALLY_VERIFIED | W1 world, wave, death and retry use fixed ticks | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/waves/conquest/conquest_run.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/scenarios/F07/test_canonical_conquest.gd) | Reused by W2; fresh 4.8 seeded W30 and controlled product W16 with two genuine retry transitions. |
| W1-06 · IMPLEMENTED_PARTIALLY_VERIFIED | Mid-attack weapon request, bounded release and cooldown | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_loadout_transaction.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_projectile_trace.gd) | Committed swap observed; old accepted-action ownership survives new held family. |
| W1-07 · IMPLEMENTED_PARTIALLY_VERIFIED | Two HP per active second; Return saves rewards only | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/conquest/conquest_director.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_cadence_matrix.gd) | Typed HP changes in sim, no dead revival, no saved battle pose/projectiles; independent fail-closed quit source. |
| W1-08 · IMPLEMENTED_PARTIALLY_VERIFIED | Scope-safe presentation and bounded event retention | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/projection/combat_visual_projection.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_projectile_trace.gd) | Projection consumes authoritative events; stale generation ignored; real pixels and native sound not tested. |


### W2 requirements


| ID / status | Required / owner-approved scope | Implementation / relevant test | Current behavior / difference and finding |
|---|---|---|---|
| W2-01 · IMPLEMENTED_AND_VERIFIED | No args, explicit alias, reject retired/malformed selectors | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_w2_playtest_policy.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_product_entry_route.gd) | Fresh/cold no-args W2; exact CI covers alias/reject; no old menu route. |
| W2-02 · IMPLEMENTED_PARTIALLY_VERIFIED | Sword full kit | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w1_battle_content.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_locked_weapon_content.gd) | 30-unit 100% Physical normal; 180% active 3s; +5 Phys. Active bank not reset by swap. Visual separate. |
| W2-03 · IMPLEMENTED_PARTIALLY_VERIFIED | Wand full kit | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w1_battle_content.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_projectile_trace.gd) | 300 units, 100% Magic normal; 185% 2.5s active; +5 Magic and original target homing. |
| W2-04 · IMPLEMENTED_PARTIALLY_VERIFIED | Slingshot full kit | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w2_base_weapon_content.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_projectile_trace.gd) | 280 units, 85%/36; 3×110% straight, earliest eligible, CD3s; +5% AS. No held R01 acceptance. |
| W2-05 · IMPLEMENTED_PARTIALLY_VERIFIED | Gloves full kit | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w2_base_weapon_content.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_pre_defense_action_math.gd) | 30 range,110%/33;120% +20%STR, CD4s; +5%VIT/+3%STR, fresh points not spendable. **PROG-001** |
| W2-06 · IMPLEMENTED_PARTIALLY_VERIFIED | Dagger full kit | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_w2_playtest_policy.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_locked_melee_sequence.gd) | 35 range,80%/24;160%+10%AGI total /3 same victim, CD4s; +5%AGI. Fresh point path missing. **PROG-001** |
| W2-07 · IMPLEMENTED_AND_VERIFIED | Five real kit info panels, one equipped grant | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w2_base_weapon_content.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_weapon_skill_panel.gd) | Fresh raw GUT matched active/normal/passive and timing; reference rows are not five attacks. |
| W2-08 · IMPLEMENTED_PARTIALLY_VERIFIED | Two stages, first ordinary Bronze exception, boss only Gold | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/rewards/loot/v101_w2_equipment_rewards.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_first_ordinary_loot.gd) | Independent RNG and ID admission; conditional normalized 5/55 boss Gold not unconditional 5%. |
| W2-09 · IMPLEMENTED_PARTIALLY_VERIFIED | Private independent wallet model and claims | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/rewards/loot/v101_currency_roll.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_currency_awards.gd) | Genuine accepted kill scoped once, no Pack slot; Gold and cog independent. Fresh controlled journey early payouts not every seed. |
| W2-10 · IMPLEMENTED_PARTIALLY_VERIFIED | Fresh quality ranges and old-instance retention | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w2_trial_reward_content.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_item_quality_contract.gd) | Bronze20–22/0, Silver23–25/1, Gold26–28/2; old eligible rolls preserved on load. |
| W2-11 · IMPLEMENTED_PARTIALLY_VERIFIED | Full Pack and shared Stash capacity | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/v101_profile_items.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_inventory_acceptance.gd) | Full Pack deliberately loses new item, no allocated ID, retains XP and wallet. Stash is separate 24. |
| W2-12 · PARTIALLY_IMPLEMENTED | Confirmed, atomic and viable salvage | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/v101_profile_items.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_pack_salvage_ui.gd) | 1/1,2/2,3/3 payouts; confirmation and rollback on failure; last accessible weapon can strand Base. **INV-001** |
| W2-13 · IMPLEMENTED_PARTIALLY_VERIFIED | Accepted-action mastery, cap and Lv5/Lv8 | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_w2_mastery_reward_credit.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_mastery_lv8_splash.gd) | Original family held at accepted lethal for XP; matching wear needed for live bonuses, nonrecursive secondary own DEF. |
| W2-14 · IMPLEMENTED_PARTIALLY_VERIFIED | Real menu, live attack/swap, 1–4 speed and Return | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/mvp_game.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_cadence_matrix.gd) | True buttons and controlled visible-clock journey through W16; not organic wall time or exact Win64. |
| W2-15 · PARTIALLY_IMPLEMENTED | Recoverable saves and independent writers | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/profile_save_store.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_pack_recovery.gd) | Good single-process guarded temp/backup; normal multi-instance writes can retire newer progress. **SAVE-001** |
| W2-16 · PARTIALLY_IMPLEMENTED | Keyboard-accessible Pack, equip and Return | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/mvp/mvp_main.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/unit/V06/test_menu_flow.gd) | Actual viewport Enter executes actions but keyboard focus disappears on subsequent screen. **UI-001** |
| W2-17 · IMPLEMENTED_PARTIALLY_VERIFIED | 1080p default and five-family art | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/v101_w2_weapon_visuals.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_v101_w2_visible_weapon_kit.gd) | 1920×1080 declared; static links and raw rig tests not rendered/native five-family fit; Slingshot R01 review-only. |
| W2-18 · IMPLEMENTED_PARTIALLY_VERIFIED | Rank I one-confirm and read-only after advancement | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_profile_runtime.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/integration/V101_W2_BASE/test_w2_reward_rank1_transaction.gd) | Cancel no writes; binding to character/gear/durable prior; no W2 Rank I combat or reserve release claim. |
| W2-19 · IMPLEMENTED_NOT_VERIFIED | W10, organic W30, Lv30 and Lv80 target elapsed time | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/progression/exp_fixture_data.gd) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/scenarios/F07/test_canonical_conquest.gd) | W10 directly crossed on controlled real product. Organic elapsed times and Lv30/Lv80 milestones independent NOT RUN. |
| W2-20 · PARTIALLY_IMPLEMENTED | Owner Godot 4.8 qualification | [source](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tools/bootstrap/check.py) · [test](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/tests/unit/F00/test_bootstrap.gd) | Raw Linux 4.8 import/compile/play works, canonical tool rejects, no Win64 native/export qualification. **TOOL-001** |


<a id="coverage"></a>

## Appendix B. Semantic file ledger and full tracked-inventory reconciliation


Every game/theme GDScript was read for responsibility, input/output, coupling or relevant failure behavior. Below, **P** = conservative main-linked source (not every branch actually on by default), **A** = source outside the static main closure (authoring, lab, fixture, preview or legacy according to its note). Each linked script was also parsed/loaded in the 4.8 resource probe. That is separate from per-feature execution; see the 84-case rollup and actual product journey. Layer comes from the group/path, dependencies from semantic notes and the architecture graph summary. Explicit hashes and file links refer to the 1,978-file audited tree.


<details><summary>assets/ui · 1 first-party scripts</summary>


| Script / reach | Physical lines | File-specific semantic observation | Findings |
|---|---|---|---|
| [theme/void_tokens.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/assets/ui/theme/void_tokens.gd) · P | 76 | Shared palette and UI metrics: named tokens prevent every control independently choosing semantic colors/contrast and item sizing; no state mutation, commands or battle authority. | — |


</details>


<details><summary>game/application · 32 first-party scripts</summary>


| Script / reach | Physical lines | File-specific semantic observation | Findings |
|---|---|---|---|
| [composition/combat_session.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/combat_session.gd) · P | 200 | Binds clock, host, spawner, intents and snapshots into a single session; forwards commands, preserving host ownership. Does not make selection or save decisions. | — |
| [composition/mvp_game.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/mvp_game.gd) · P | 1573 | Entry facade overlays W2 on historical sessions; commands, checkpoints, selected profile, deferred swap and model publication. Start and focus/quit write paths cross process-local boundaries. | SAVE-001;INV-001;ARCH-001;PERF-001 |
| [composition/v101_conquest_rewards.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_conquest_rewards.gd) · P | 331 | Stages entitled scoped lethal receipts, XP/reserve/mastery and independent currency/loot, using ownership and pending graph before durable publication; rejects mismatched victim or scope. | PROG-001;ARCH-001 |
| [composition/v101_loadout_context.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_loadout_context.gd) · P | 58 | Builds an isolated typed eligibility/stats context for the selected character, item family/slot, and menu or running actor without equipping directly. | — |
| [composition/v101_loadout_transaction.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_loadout_transaction.gd) · P | 354 | Validates exact revision/location, stages equip/unequip/transfer, rederives stat snapshot and persists before publication. Live swap retains actor HP and accepted-action order. | SAVE-001;INV-001 |
| [composition/v101_profile_bootstrap.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_profile_bootstrap.gd) · P | 77 | On new W2 only, creates default Base and admits starter copies via catalogue. Existing/recovery graphs never get fresh starter items; empty pack is not rebootstrap. | INV-001 |
| [composition/v101_profile_runtime.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_profile_runtime.gd) · P | 1287 | Owns selected W2 memory/durable graph, revisions, staged awards, store coordination and Rank I confirmation. Enforces reversible in-process staging, not an interprocess write lease. | SAVE-001;INV-001;PROG-001;ARCH-001 |
| [composition/v101_w2_mastery_reward_credit.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_w2_mastery_reward_credit.gd) · P | 88 | Admits credit from authenticated lethal accepted-action provenance matching selected actor and scope; delayed hits retain original family, prevents blanket all-family grants. | — |
| [composition/v101_w2_playtest_policy.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_w2_playtest_policy.gd) · P | 282 | Classifies real no-argument/F5 alias, rejects retired/malformed selectors before store creation, supplies fixed rewarded W2 namespace, identities and five starter definitions. | — |
| [composition/v101_w2_reward_composer.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/composition/v101_w2_reward_composer.gd) · P | 65 | Composes the normal rewarded catalogue/root from shared definitions, loot and scoped producer. Does not introduce another combat engine or the schema-1 trial. | — |
| [conquest/conquest_director.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/conquest/conquest_director.gd) · P | 354 | Wires pre-spawn, placed, failed and wave transitions to session/run; filters by attempt/generation; purges retired-wave identities, handles regen/wave heal, enrage adds and boss death. Reads full host snapshot each tick to count live and gate player first. | PERF-001 |
| [farm/farm_entry_policy.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/farm/farm_entry_policy.gd) · P | 21 | Menu farm gate takes caller-supplied playability and conquered flags; only can_start_from_menu is used by the service. validate_active_run is unused and its farm && !conquered check cannot fail because run.conquered includes farm. No current bypass demonstrated. | — |
| [projection/combat_visual_projection.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/projection/combat_visual_projection.gd) · P | 173 | Projects resolved, scoped SimEvents and authoritative projectile movement to detached visual events including launch/impact/contact or misses; uses cached retirement anchors and family action plans for dagger timings. Does not authorize damage, rewards or target choice. | — |
| [simulation/actor_spawn.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/actor_spawn.gd) · P | 66 | Actor admission DTO supports legacy fixture or typed contributions/actions, effective-primary and W2 mastery; checks finite geometry, positive cadence and player/matching family before host registration. Host assigns ActorRef generation/ID. | — |
| [simulation/combatant_snapshot.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/combatant_snapshot.gd) · P | 26 | Detached live projection combines ActorSnapshot identity/position/HP/movement and team/radius/attack range/interval/cooldown/copied target. No live HP writer, projectile-flight object or damage authority. | — |
| [simulation/controller_target_query.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/controller_target_query.gd) · P | 21 | Step-bounded callback facade restricts intent source to target acquisition; closing the query invalidates it when host processing ends. No direct access to combat mutation. | — |
| [simulation/fixed_step_accumulator.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/fixed_step_accumulator.gd) · P | 57 | Caps input delta at 0.25 s and steps at 5×speed per frame; drops whole excess ticks and keeps remainder. Equal-tick determinism is distinct from wall-clock pacing under load. | — |
| [simulation/intent_batch.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/intent_batch.gd) · P | 6 | Per-source collection of move and attack intents; pushes command descriptions only; host independently validates then orders them. | — |
| [simulation/intent_source.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/intent_source.gd) · P | 10 | Controller interface has no-op produce returning a new empty batch. Test/idle/manual controllers can replace policies without owning simulation ticks or health. | — |
| [simulation/retired_w2_player_step.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/retired_w2_player_step.gd) · P | 69 | Carries snapshot of player identity/death for one finished host step when simultaneous deaths retire actor; typed guard and bounded scope prevent stale dead-player reward reuse. | — |
| [simulation/sim_event.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/sim_event.gd) · P | 63 | Typed step event carrying copied actor references/positions, action, delivery, impact and W2 origin metadata with optional scope; allows projection and progression to consume outcomes without recomputing hit resolution. | — |
| [simulation/simulation_clock_adapter.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/simulation_clock_adapter.gd) · P | 157 | Sole ordinary _process clock for host, scaled 1–4x for W2; ordinary focus loss requests checkpoint without pause; minimize clears debt, restore skips first delta. Measures synchronous host work but not hardware FPS. | — |
| [simulation/simulation_host.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/simulation_host.gd) · P | 1072 | Owns fixed-phase live actor registry, generation, sequence admission, start/movement, scheduler impacts, real-HP death and staged observer callbacks; stable actor/sequence sort; identity+tick seal lethal proof, supports actual straight-projectile contact. Full snapshot allocates/sorts copies. | PERF-001 |
| [simulation/simulation_snapshot.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/simulation_snapshot.gd) · P | 18 | Step-local generation/tick/actor array plus optional guided projectile projections; find by full generation-scoped ActorRef scans rows linearly. No mutable live combatant refs. | — |
| [simulation/stat_change_command.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/stat_change_command.gd) · P | 11 | Small phase-0 queue record: actor ref, level, stock/typed contributions and optional typed normal action. Host populates, validates and applies; no persistence or current HP field. | — |
| [simulation/step_result.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/step_result.gd) · P | 14 | Per-step event and rejection arrays + generation/tick metadata; consumers receive ordinary arrays so scope/proof is established by host identity, not merely possession of event-shaped data. | — |
| [simulation/w2_lethal_origin_step.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/simulation/w2_lethal_origin_step.gd) · P | 62 | Seals start-time source family/item/action to the actual accepted lethal contact, then joins it to the matching same-step death for one hostile; detaches invalid/absent cases rather than crediting currently equipped family. | — |
| [spawning/spawn_accounting.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/spawning/spawn_accounting.gd) · P | 24 | Tracks accepted, pending, placed, failed, cancelled, live/deferred; consistency reconciles terminal counts, pending and accepted. Live is observational, not number of accepted requests. | — |
| [spawning/spawn_request.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/spawning/spawn_request.gd) · P | 38 | Generation-scoped request with stable w{wave}c{cycle}s{index} ID (not a separate persisted attempt), profile, level, edge/t override and cap bypass for enrage adds; -1 means draw from spawn stream. | — |
| [spawning/spawn_result.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/spawning/spawn_result.gd) · P | 38 | Accepted with empty actor means queued; accepted with scoped actor means placed. Deferred stays pending at cap; rejected and cancelled distinguish reason. Placement is not inferred just from acknowledgement. | — |
| [spawning/spawn_service.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/spawning/spawn_service.gd) · P | 403 | Owns dedicated seeded stream and FIFO/cadence/normal-live cap; enrage adds have special placement. Scope retirement bounds dedup/maps across farm cycles, accounting survives cancellation; true live count is a full host snapshot scan for process. | — |
| [world/world_selection_service.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/application/world/world_selection_service.gd) · P | 117 | Maps ordered catalog/unlock state to selectable and playable area, binds active attempt on start or farm, rejects stale/duplicate completion and unlocks next; still separates displayed next area from playable content. | — |


</details>


<details><summary>game/content · 21 first-party scripts</summary>


| Script / reach | Physical lines | File-specific semantic observation | Findings |
|---|---|---|---|
| [areas/arena_definition.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/areas/arena_definition.gd) · P | 70 | 600×330 half-extents, origin player-start, 20-tick spawn cadence and cap10; validates finite positive extents/cadence/cap and maps [0,1) t to four edges. It tests disc containment; it does not police actor HP or target choice. | — |
| [classes/mage/mage_class_content.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/classes/mage/mage_class_content.gd) · P | 34 | Stock Mage Resource (class_id mage, 30-unit center tolerance) validates/copies home-position policy data; not W2 Wand timing/range source. | — |
| [classes/v1_roster.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/classes/v1_roster.gd) · P | 23 | Immutable stock Warrior/Mage ↔ player_warrior/player_mage identity map and matching predicate; not a W2 character creation/selection rule. | — |
| [classes/warrior/warrior_controller_params.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/classes/warrior/warrior_controller_params.gd) · P | 49 | Data-only legacy Warrior home/engage/leash parameters validated independently; controller consumes them when generating intents rather than mutating actors. | — |
| [definitions/actor_definition.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/actor_definition.gd) · A | 50 | Legacy ActorDefinition Resource validates authored definition_id, optional Warrior/Mage class, positive max_hp and finite nonnegative move speed. It has no action/skill graph and is not W2 runtime HP authority. | — |
| [definitions/definition_catalog.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/definition_catalog.gd) · A | 121 | Validates the full ordered ActorDefinition batch and uniqueness before try_replace; stores and returns deep Resource copies and can build validated ActorSnapshot from approved actor metadata. No action/loot binding here. | — |
| [definitions/v101_w1_battle_content.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w1_battle_content.gd) · P | 196 | Legacy two starters separate from live rewarded catalog. Shared Base stat profile (zero growth), Sword 30 / 100→180%, Wand 300 / 100→185%, guided 61 ticks, passive +5 own attack, Base regen 2/s; Warden phase modifiers use explicit data. | — |
| [definitions/v101_w2_base_weapon_content.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w2_base_weapon_content.gd) · P | 337 | Sources weapon definitions, sealed passive group and typed effective-primary binding. Sling straight 280/420/3r/81 TTL; Gloves 30/STR; Dagger 35/AGI split; inherit validated Sword/Wand rather than duplicating them. | — |
| [definitions/v101_w2_owner_playtest_starters.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w2_owner_playtest_starters.gd) · P | 42 | Separate flat +20 Bronze-only mechanical catalog for retired/reference lane. Not evidence that rewarded production drops are restricted to +20. | — |
| [definitions/v101_w2_trial_reward_content.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w2_trial_reward_content.gd) · P | 61 | Live reward catalog emits five equal-weight trial families, +20–22/+23–25/+26–28 attack, 0/1/2 secondary with explicit defence/HP rolls; canonical starter still validates. | — |
| [definitions/v101_w2_trial_weapon_definitions.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/definitions/v101_w2_trial_weapon_definitions.gd) · P | 153 | Five canonical W2 schema-2 template IDs and families (only added three constructed here); validates weapon slot/family, typed actions/lanes, excludes W1 starter or schema-1 trial aliases; gloves are weapon not armor. | — |
| [items/item_catalog.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/items/item_catalog.gd) · P | 62 | Legacy three-slot fixed-tier fixture, lookup and null/duplicate-template validation; ItemTemplate refs are legacy authored Resources, not W2 instance rolls or catalog authority. | — |
| [items/item_modifier.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/items/item_modifier.gd) · P | 23 | Legacy Resource DTO records positive HP/ATK/DEF flat or percent modifier; validation is by ItemTemplate, not this constructor. | — |
| [items/item_roll_rule.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/items/item_roll_rule.gd) · P | 37 | Quality, affix, stat, kind, inclusive min/max; matches all fields and validates typed range endpoints/inversion before accepting saved rolled values. | — |
| [items/item_template.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/items/item_template.gd) · P | 51 | Legacy three slots and tiers 1..3; requires positive registered legacy modifiers. Distinct from eight-slot W2 definitions, not used to reroll W2 equipped rows. | — |
| [items/loot_content.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/items/loot_content.gd) · P | 70 | Legacy ordered tier tables, wave boundary thresholds and per-enemy chances; validates parallel known IDs/weights. These fixed 12/6/30% rates must not be substituted for W2 rewarded loot. | — |
| [items/v101_item_template.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/items/v101_item_template.gd) · P | 173 | Eight canonical slots, family/class/level/rank eligibility and schema-specific affix count; reserved trial prefix disambiguation, strong roll-bounds/quality validation; duplicates nested definitions for private catalog. | — |
| [progression/exp_fixture_data.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/progression/exp_fixture_data.gd) · P | 48 | W2 reuses x100 thresholds and 100/150/400 xp cents vs stock per-wave scaling; W1 10% ratio retained separately, not W2 mastery rate. | — |
| [waves/wave_fixture.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/waves/wave_fixture.gd) · P | 26 | 30-wave Foundation, wave20 farming, 120/180 intermissions; counts formula and boss escort/enrage values explicitly temporary, not proof of organic pacing. | — |
| [world/area_definition.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/world/area_definition.gd) · P | 28 | Authored display name, ID, order, playable bit with validation; setting unlocked state is deliberately outside this definition. | — |
| [world/world_catalog.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/content/world/world_catalog.gd) · P | 68 | Validates unique area IDs/orders, indexes IDs and finds first higher ordered area. Current fixture: playable Hollow Reach, visible but unavailable second area; new playable area needs authored content. | — |


</details>


<details><summary>game/controllers · 4 first-party scripts</summary>


| Script / reach | Physical lines | File-specific semantic observation | Findings |
|---|---|---|---|
| [enemies/enemy_chase_source.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/controllers/enemies/enemy_chase_source.gd) · P | 28 | AI queries a live target, emits sequenced chase and attack requests based on authoritative snapshot/range/cadence; never changes hit points. | — |
| [idle/idle_player_source_factory.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/controllers/idle/idle_player_source_factory.gd) · P | 15 | Dispatches stock Warrior/Mage and typed wand policy. Typed wand maps to WarriorController hold-at-reach rather than stock center-only Mage; authored reach comes from equipped actor capability, not the class label. | — |
| [idle/mage/mage_controller.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/controllers/idle/mage/mage_controller.gd) · P | 55 | Stock caster checks home anchor and returns if displaced; selects suitable in-range enemy and emits spell intent when ready. Separate from W2 typed ranged approach logic. | — |
| [idle/warrior/warrior_controller.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/controllers/idle/warrior/warrior_controller.gd) · P | 111 | Uses home/patrol/leash data; typed reach binding can stop at equipped range (including far ranged target) instead of walking into melee. Emits ordered movement/attack intents only. | — |


</details>


<details><summary>game/domain · 79 first-party scripts</summary>


| Script / reach | Physical lines | File-specific semantic observation | Findings |
|---|---|---|---|
| [combat/actions/action_damage_math.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/action_damage_math.gd) · P | 56 | Validates paired primary/weapon and bounded coefficients; sums attack and fixed-point secondary term then floors once. Integer quotient and earliest-remainder per Dagger child. | — |
| [combat/actions/action_def.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/action_def.gd) · P | 214 | Closed category/delivery/typed math validator, explicit eligible projectile modes, 1–3 impacts, speed/cancel windows; authored mutable definition is duplicated before runtime admission. | — |
| [combat/actions/action_delivery.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/action_delivery.gd) · P | 406 | Trusted post-move releases and existing flights, stable sequence/child ordering before HP; nearest first body by fraction and lower ID, no piercing. Distinct 48u one-time splash, own DEF, no retarget/recursion; flight capacity capped 4096. | — |
| [combat/actions/action_flight.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/action_flight.gd) · P | 113 | Stores finite speed, start/expiry and straight/guided independent trajectories. Relative sweep computes first contact; guided advances toward the same current target and never extends expiration. | — |
| [combat/actions/action_impact.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/action_impact.gd) · P | 21 | Detached outcome carries aim separate from contact victim, swept point and secondary marker; no reward or damage authorization in DTO. | — |
| [combat/actions/action_instance.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/action_instance.gd) · P | 97 | Detached accepted timing, refs, frozen stat/family and heading snapshot; delivery identity uses full sequence plus child ordinal separately from target. Never recomputes stats during flight. | — |
| [combat/actions/action_scheduler.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/action_scheduler.gd) · P | 407 | One pending and one foreground per actor, start snapshots speed/ATK/mastery, validates resources then spends; shared cooldown lanes retained on rebind. Due children use fixed tick/ordinal, strict Dagger loss vs frozen Sling continuation. Dynamic speed vs normal cooldown cap noted. | — |
| [combat/actions/action_timing.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/action_timing.gd) · P | 30 | Independent ceil-div speed duration and CDR cooldown with bounded integer operands; zero authored duration remains zero. Shared with clock/range tests. | — |
| [combat/actions/attack_hit.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/attack_hit.gd) · P | 15 | Legacy one-hit record keyed generation/attacker/tick; assumes at most one normal per tick, not reused for W2 multi-child hit identity. | — |
| [combat/actions/attack_intent.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/attack_intent.gd) · P | 17 | Typed caller header plus optional action ID; empty ID delegates normal lookup to host. Target is a scoped ref rather than a UI node. | — |
| [combat/actions/attack_phase.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/attack_phase.gd) · P | 82 | Legacy-only two-phase freeze of liveness and source attack followed by stable damage; immediate validation of range/cooldown. Host excludes this path when typed scheduler is active. | — |
| [combat/actions/attack_phase_result.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/attack_phase_result.gd) · P | 5 | Legacy result separates accepted hits from explicit rejected intent objects; not a second authority. | — |
| [combat/actions/class_action_state.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/class_action_state.gd) · P | 75 | Pre-authorized Rank I resource primitive with at most two eligible IDs; pre-start debit only, bounded clocked regen. No playable class actives registered in W2 Base. | — |
| [combat/actions/combat_constants.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/combat_constants.gd) · P | 8 | 60 Hz and 0.001 inclusive reach tolerance shared by movement/targeting/timeline; no independent clock. | — |
| [combat/actions/combatant.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/combatant.gd) · P | 41 | Owns team/position/range/target refs at host; forwards HP/derived stat authority to ActorCombatState, while V1 radius-inclusive and W2 center reach are selected explicitly. | — |
| [combat/actions/fixture_combat_tables.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/fixture_combat_tables.gd) · P | 49 | Stock D08 speed, radius, interval and legacy regeneration; W2 composes existing enemy fixtures but gets its own Base 2 HP per 60 wave ticks instead of stock Warrior/Mage healing. | — |
| [combat/actions/intent_rejection.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/actions/intent_rejection.gd) · P | 35 | Stable rejection codes + detached actor and diagnostics; negative outcomes have no HP or cooldown mutation here. | — |
| [combat/health/actor_combat_state.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/health/actor_combat_state.gd) · P | 365 | Single HP owner: current-channel defence, cap damage to remaining HP, one death transition, phase-sorted event; rebind/full stat replacement previews/commits delta without revive. Uses paired primary/mastery snapshots. | — |
| [combat/health/damage_formula.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/health/damage_formula.gd) · P | 15 | Integer floor scaling before current DEF, min 1; typed precomputed amounts bypass a second coefficient application. Does not clamp to HP (state does). | — |
| [combat/health/damage_request.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/health/damage_request.gd) · P | 80 | Snapshots one attack channel + coefficient/pre-DEF, validates source/target generation and safe numeric bounds; legacy requests cannot introduce magic or supplemental amounts. | — |
| [combat/health/damage_result.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/health/damage_result.gd) · P | 15 | Separates formula vs actual HP loss and first lethal transition. Same-tick extra damage after pending death can be accepted with zero applied, no second kill. | — |
| [combat/health/death_event.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/health/death_event.gd) · P | 21 | Detaches actor and generation, tick, sequential event_id; transient host generation not the persisted per-character attempt. | — |
| [combat/health/stat_change_result.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/health/stat_change_result.gd) · P | 11 | Result reports HP before/after and max-HP delta; rejects remain non-mutating. Used by both preview and committed swap path. | — |
| [combat/movement/move_intent.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/movement/move_intent.gd) · P | 59 | Target or point request, validation checks finite point/stop/clamp; negative clamp sentinel disables boundary. Caller/schema enforces internal enum modes, no external input authority. | — |
| [combat/movement/movement_phase.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/movement/movement_phase.gd) · P | 52 | Freezes liveness and positions, resolves against prior centers, moves once along stable command order; actor generation and same-attempt target checked. | — |
| [combat/movement/movement_rules.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/movement/movement_rules.gd) · P | 24 | One 60 Hz speed-limited step to stop distance; clamps optional radial arena limit. Does not read frame delta or HP. | — |
| [combat/targeting/target_candidate.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/targeting/target_candidate.gd) · P | 17 | Detached alive/ref/center/radius query view; no live actor references or authority to damage. | — |
| [combat/targeting/target_policy.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/targeting/target_policy.gd) · P | 33 | Modes any/leash/reach; optional typed reach exception permits ranged targets past a melee actor's patrol leash without granting global reach. | — |
| [combat/targeting/target_selector.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/combat/targeting/target_selector.gd) · P | 77 | Sticky target kept only if live/eligible; otherwise nearest 2D squared distance, lower actor ID tie. Typed center-distance differs deliberately from legacy radius-inclusive reach. | — |
| [contracts/actor_ref.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/contracts/actor_ref.gd) · P | 64 | Generation + positive actor ID, reserved zero/zero none; clones prevent stale mutable aliases; validation separates required vs optional ref. | — |
| [contracts/actor_snapshot.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/contracts/actor_snapshot.gd) · P | 100 | Copies identity/position/current and max HP/move speed; validates finite movement/HP bounds. Consumers cannot mutate combat through a snapshot. | — |
| [contracts/character_identity.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/contracts/character_identity.gd) · A | 73 | Legacy roster enforces known Warrior/Mage and unique character IDs; does not validate W2 saved Base/Rank-I IDs. | — |
| [contracts/intent_header.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/contracts/intent_header.gd) · P | 59 | Copies actor/target and sequence, validates reserved kind, optional target and nonnegative sequence; host supplies 1 move/attack ordering constraints. | — |
| [contracts/step_envelope.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/contracts/step_envelope.gd) · A | 96 | Historical typed step DTO: validates finite positive delta, nonnegative epoch/step and strictly increasing requested sequences. Not the production timer. | — |
| [contracts/validation_issue.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/contracts/validation_issue.gd) · P | 24 | Structured code/source/field/message and formatting; no mutation of domain state. | — |
| [contracts/validation_result.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/contracts/validation_result.gd) · P | 51 | Aggregates typed diagnostics; valid iff empty, field/code queries. Merge appends issue objects by reference (consumers treat diagnostics as immutable). | — |
| [inventory/equipment/equipment.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/equipment/equipment.gd) · P | 231 | Legacy three-slot swap replaces incoming pack position even if full and rolls back actor-facing mutations on stat-reconcile rejection; invalid entries can be dropped-on-restore in legacy branch only, not active W2 graph recovery. | — |
| [inventory/equipment/equipment_restore_result.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/equipment/equipment_restore_result.gd) · P | 9 | Legacy restore distinguishes invalid whole container from surviving valid slots with diagnosed dropped slots. Not evidence of silent partial W2 save migration. | — |
| [inventory/equipment/equipment_result.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/equipment/equipment_result.gd) · P | 24 | Legacy transaction result distinguishes no-op/rejections, replaced instance, changed slot, optional actor StatChangeResult; stat-write outcome is not assumed just from gear selection. | — |
| [inventory/storage/inventory.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/inventory.gd) · P | 161 | Legacy per-character 24-slot graph + character#n counter, monotonic on successful admit only; protected discard queries equipment; restore stages unique in-cap known entries before publishing. Not W2 Pack/Stash structure. | — |
| [inventory/storage/inventory_admit_result.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/inventory_admit_result.gd) · P | 20 | Legacy admission distinguishes accepted, invalid, full; only full carries loot_rejected notice; item ID empty unless admitted. | — |
| [inventory/storage/inventory_discard_result.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/inventory_discard_result.gd) · P | 13 | Legacy discriminator lists equipped/unknown/missing query; successful discard returns exact item/template, not W2 salvage/economy. | — |
| [inventory/storage/item_rolled_value.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/item_rolled_value.gd) · P | 26 | One detached flat/percentage stat row, converted to a typed contribution tagged by instance ID. Equality/bounds are enforced by template/instance caller, not this DTO. | — |
| [inventory/storage/v101_item_instance.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/v101_item_instance.gd) · P | 109 | Checks roll schema, quality, exact main/affix counts, unique identities and inclusive per-rule ranges before copying. Accessors return new roll values, not mutable catalog resources. | — |
| [inventory/storage/v101_profile_items.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/v101_profile_items.gd) · P | 372 | Detached, monotonic item owner, checks all copies referenced exactly once, 30 Pack vs 24 Stash; swap reuses Pack slot, transfer preserves instance/rolls. Salvage can erase last usable weapon (INV-001). | INV-001 |
| [inventory/storage/v101_salvage_payouts.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/inventory/storage/v101_salvage_payouts.gd) · P | 12 | Quality-only immutable table, Bronze 1/1 Silver 2/2 Gold 3/3, unrecognized quality pays zero; no ownership or wallet write. | — |
| [progression/attributes/attribute_allocation.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/attribute_allocation.gd) · P | 114 | Four spent balances checked against earned 5 Base / 7 Rank I per gained level; independent reversible advancement refund. allocate() has no production caller for newly earned points (PROG-001). | PROG-001 |
| [progression/attributes/v101_first_advancement.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/attributes/v101_first_advancement.gd) · P | 234 | Stages, never commits: selected Base Lv30 + durable completion for same char/revision, no stale plan on changed primary; optional capped reserve consumption subtracts only actually applied points, not reward-bearing XP. Actual W2 preview binds no reserve-release policy. | — |
| [progression/leveling/exp_award_result.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/leveling/exp_award_result.gd) · P | 16 | Separates entitlement amount, applied, discarded and duplicate; downstream W2 counts original amount, not applied plus amount, for mastery/reserve. | — |
| [progression/leveling/exp_ledger.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/leveling/exp_ledger.gd) · P | 28 | Attempt-local XP claim set built from character, attempt, spawn; no implicit persistent ledger. Distinct W2 durable receipts must gate cross-reopen. | — |
| [progression/leveling/level_hud_model.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/leveling/level_hud_model.gd) · A | 24 | Projects capped record to 100%, otherwise integer floor of current EXP/threshold; never performs leveling or grants XP. | — |
| [progression/leveling/leveling_service.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/leveling/leveling_service.gd) · P | 119 | Checks record before spending an entitlement, bounded threshold loop carries remaining points; cap reports discarded to caller, where W2 rebanks it. Separate stat reconciliation does not revive dead player. | — |
| [progression/leveling/leveling_table.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/leveling/leveling_table.gd) · P | 88 | Authored integer polynomial and separate boss/ordinary award maps; validates monotone positive thresholds and rejects overlapping enemy IDs for legal max levels. Does not own cap reserve. | — |
| [progression/leveling/progression_record.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/leveling/progression_record.gd) · P | 60 | Two-field mutable XP progress value: creation/copy/store and per-table below-threshold/cap validation. Looser from_dict approximate float gate is guarded by strict V2 wire normalization in product. | — |
| [progression/mastery/v101_weapon_mastery_rules.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/mastery/v101_weapon_mastery_rules.gd) · P | 224 | Pure x100 cumulative quadratic bank projection via capped binary search; kill origin + accepted award + character/attempt policy, original amount including reserve, one family only. Levels 5 and 8 confer separate qualified effects. Overflows fail closed. | — |
| [progression/mastery/w2_mastery_combat_stamp.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/mastery/w2_mastery_combat_stamp.gd) · P | 43 | Detached accepted family/level marker checked against same actor primary and current level; qualifies only single normal actions, not active children or secondary recursion. | — |
| [progression/world/world_progression_state.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/progression/world/world_progression_state.gd) · P | 58 | Per-character unlock-ID list validates catalog, uniqueness and area_01, restores only after successful verification; store saves IDs, not selection behavior. | — |
| [rewards/loot/loot_delivery.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/rewards/loot/loot_delivery.gd) · P | 72 | Legacy ledger checks before roll, settles key only after valid result and handles inventory rejection; not authoritative W2 payout producer. | — |
| [rewards/loot/loot_roll_result.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/rewards/loot/loot_roll_result.gd) · P | 28 | Distinct no-drop, starter, boss and invalid reasons; draw count/tickets retained for deterministic diagnosis rather than persistence. | — |
| [rewards/loot/loot_roller.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/rewards/loot/loot_roller.gd) · P | 101 | Legacy sequential RNG and wave tiers; same small integer cumulative-weight selection helper reused by W2. Multi-step invalid data must be excluded at content binding. | — |
| [rewards/loot/reward_entitlement_key.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/rewards/loot/reward_entitlement_key.gd) · P | 23 | Tuple character/attempt/spawn serialized with a delimiter; product callers add canonical ID checks, not an authorization token by itself. | — |
| [rewards/loot/reward_entitlement_ledger.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/rewards/loot/reward_entitlement_ledger.gd) · P | 30 | In-memory grant-once set, no disk or rollover; not W2's durable frontier/claim validation. | — |
| [rewards/loot/v101_currency_roll.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/rewards/loot/v101_currency_roll.gd) · P | 102 | Independent gold/cog claim-keyed gate and amount streams, bounded rejection of incomplete modulo buckets. Per group 30/10, 40/20, boss guaranteed; no global RNG or wallet writes here. | — |
| [rewards/loot/v101_equipment_quality_roll.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/rewards/loot/v101_equipment_quality_roll.gd) · P | 62 | Separate opt-in template+weighted-quality primitive with caller RNG, validates total and prevents repeated qualities; not the live W2 earned claim lane. | — |
| [rewards/loot/v101_w2_equipment_rewards.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/rewards/loot/v101_w2_equipment_rewards.gd) · P | 252 | Deterministic claim/key-specific equipment stream; one outer gate then weighted quality, family, main and affixes without replacement. Tutorial replaces ordinary gate, boss doesn't consume it. Eligibility independent of wallet/full Pack. | — |
| [stats/base/class_stat_profile.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/stats/base/class_stat_profile.gd) · P | 36 | Copies base and growth stat blocks, validates id, nonnegative legacy components and positive base HP. New integer and movement bounds applied by typed StatCalculator. | — |
| [stats/base/fixture_stat_tables.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/stats/base/fixture_stat_tables.gd) · P | 51 | Stock actor profile rows and legacy +4% HP/+3% ATK per wave. W2 typed builder calls its separate authored content; these six legacy numbers are not evidence for W2 damage/pacing. | — |
| [stats/base/stat_block.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/stats/base/stat_block.gd) · P | 104 | Single detached value stores canonical physical fields via old attack/defense aliases and separate magic/timing/movement; duplicate/equals cover both, registry mediates integer fields. | — |
| [stats/base/stat_calculator.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/stats/base/stat_calculator.gd) · P | 166 | One typed stat calculation bounds level1..80 and contributions <=4096, accumulates flats/pct additive then integer-clamps once per stat; legacy and wave helpers separate, movement only flat. No current HP stored. | — |
| [stats/base/stat_contribution.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/stats/base/stat_contribution.gd) · P | 27 | Legacy source+flat/pct triples; duplicates values and validates legacy nonnegativity. Typed W2 source rows are a separate type with tighter bounds. | — |
| [stats/base/stat_registry.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/stats/base/stat_registry.gd) · P | 56 | Single registry IDs, units (10000 bps), allowed percent fields, caps for attack/cast/projectile and CDR; disallows percentages directly on movement/timing stats. | — |
| [stats/modifiers/attribute_scaling_rule.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/stats/modifiers/attribute_scaling_rule.gd) · P | 90 | Maps allocated integer/effective fixed-point primaries via authored stat/kind/per-point rules; rejects duplicate triples, bad IDs and oversized arrays; a valid but empty set contributes nothing. | — |
| [stats/modifiers/effective_primary_snapshot.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/stats/modifiers/effective_primary_snapshot.gd) · P | 96 | Makes detached family-bound four-stat fixed-point snapshot only from actually allocated points and matching percentage terms; zero allocation stays zero for every family. Supports PROG-001. | PROG-001 |
| [stats/modifiers/modifier_contribution.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/stats/modifiers/modifier_contribution.gd) · P | 19 | Legacy ItemModifier adapter folds item-instance HP/ATK/DEF into three flat/percentage aggregates consistently, never selects W2 profile or grants XP. | — |
| [stats/modifiers/typed_stat_contribution.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/stats/modifiers/typed_stat_contribution.gd) · P | 45 | Validated typed source-ID/stat/kind/value including bounded signed flat/percent; percent only for permitted rates; duplicate returns detached W2 DTO. | — |
| [waves/conquest/conquest_event.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/waves/conquest/conquest_event.gd) · P | 26 | Run outcomes stamped by director with generation/character as well as persisted attempt; event ID/identity alone cannot authenticate rewards. | — |
| [waves/conquest/conquest_run.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/waves/conquest/conquest_run.gd) · P | 152 | State machine prioritizes player death, then ordinary clear (pending=live=0) or boss death; intermission before Wave20 endless farm, one conquest completion, retry requires increasing attempt. | — |
| [waves/conquest/wave_entry.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/waves/conquest/wave_entry.gd) · P | 19 | Scheduled authoritative spawn ID, scale, pinned position and optional cap bypass (enrage adds); default geometry drawn only by spawner. | — |
| [waves/conquest/wave_schedule.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/domain/waves/conquest/wave_schedule.gd) · P | 55 | Builds shuffled ordinary schedule from injected RNG and post-shuffle stable IDs; pins boss first, escort scale29, distinct add IDs; no per-frame spawning. | — |


</details>


<details><summary>game/persistence · 8 first-party scripts</summary>


| Script / reach | Physical lines | File-specific semantic observation | Findings |
|---|---|---|---|
| [profile_save_codec.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/profile_save_codec.gd) · P | 237 | Isolated V1 adapter checks known classes/three slots, full/level/identity bounds and drops inconsistent equipped rows with a notice; not called to migrate current W2. | — |
| [profile_save_store.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/profile_save_store.gd) · P | 437 | Per-directory serialized snapshot bridge reads/classifies both files, validates temp bytes before rotation, quarantines future/incompatible cases separately. Optional verified-primary fence only for specific writers; ordinary writes and shared temp have no interprocess lease (SAVE-001). | SAVE-001 |
| [save_load_result.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/save_load_result.gd) · P | 16 | Separates loaded, backup, new and failed; actual setters publish a snapshot with successful status, while has_profile checks payload presence rather than diagnostics (recovered backup can carry earlier notices). | — |
| [save_result.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/save_result.gd) · P | 12 | New result defaults to invalid; success is explicit status OK. Caller must not infer success from empty diagnostics. | — |
| [save_snapshot.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/save_snapshot.gd) · P | 16 | Deep copies whole JSON graph both at creation and readback; protects callers but cost scales with profile size and nested arrays. | — |
| [save_wire_numbers.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/save_wire_numbers.gd) · P | 29 | Accepts finite whole numbers only inside ±2^53−1, recursively converts safe float leaves to integers while preserving array/dictionary order; wallets separately store decimal strings. | — |
| [v101_item_wire_codec.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/v101_item_wire_codec.gd) · P | 197 | Matches instance ID and schema to the authenticated catalog, validates rolls, assembles unique graph and per-character equipment eligibility, exposes no reroll. Writes equipment in canonical slot order. | — |
| [v101_profile_save_codec.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/persistence/v101_profile_save_codec.gd) · P | 475 | Closed V2 root with independently versioned x100 denomination, first-loot policy, wallet marker; known legacy shape normalized only in memory. Four-attribute conservation, world/claims gates; wallet duplicate-key scan selectively guards monetary path; ordinary serializer not canonical by key order. | — |


</details>


<details><summary>game/platform · 1 first-party scripts</summary>


| Script / reach | Physical lines | File-specific semantic observation | Findings |
|---|---|---|---|
| [input/desktop_input_adapter.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/platform/input/desktop_input_adapter.gd) · P | 10 | Non-echo Escape key press only; neither release nor arbitrary input becomes Cancel; touch/gamepad adapters are not implemented here. | — |


</details>


<details><summary>game/presentation · 115 first-party scripts</summary>


| Script / reach | Physical lines | File-specific semantic observation | Findings |
|---|---|---|---|
| [arena/arena_view.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/arena/arena_view.gd) · P | 513 | Renders fixed-tick snapshots, actor rig and enemy projections; submits typed rows and separates interpolation from authoritative positions; tick-by-tick render work is a 4x CPU multiplier. | — |
| [arena/debug_arena.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/arena/debug_arena.gd) · A | 55 | Discrete fixed-step stationary Warrior dummy with dedicated scenario startup and cleanup; not the default W2 entry. | — |
| [arena/stickman_rig.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/arena/stickman_rig.gd) · P | 6 | Compatibility shim extending the live adapter, not a second simulation or a separate damage implementation. | — |
| [arena/stickman_rig_preview.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/arena/stickman_rig_preview.gd) · A | 179 | Motion/portrait/gear sample boards reuse the shared rig; selectable boards and simulated movements are not observed product combat. | — |
| [audio/audio_director.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/audio/audio_director.gd) · P | 636 | Bounded playing voices/dedup and scoped combat/reward sound; ambient music nodes stop at teardown. A 4.8 cold dummy-driver startup reported one WAV + one playback orphan, not a proved long-run leak. | — |
| [audio/audio_render.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/audio/audio_render.gd) · A | 22 | Offline SceneTree writes each procedural WAV and prints its save_error, then unconditionally exits 0; not a player-facing path. | TOOL-002 |
| [audio/audio_synth.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/audio/audio_synth.gd) · P | 420 | Procedural PCM16 sounds and lazily memoized streams; sample-time generation rather than downloaded clips; cannot determine audible quality from dummy audio. | — |
| [bridge/combat_presentation_bridge.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/bridge/combat_presentation_bridge.gd) · P | 38 | Checks character/generation/attempt and typedness, routes matching events to ArenaView; observes each authoritative snapshot, has no game-mutation calls. | — |
| [characters/animation/rig_key.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/animation/rig_key.gd) · A | 43 | Clamped/eased interpolation between ordered action key poses; samples copies outside range rather than returning mutable key pose. | — |
| [characters/animation/rig_pose.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/animation/rig_pose.gd) · A | 56 | Float channel vector, duplicate/derive/mix and finite checks; interpolation clamps weight instead of changing simulation movement. | — |
| [characters/animation/rig_pose_solver.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/animation/rig_pose_solver.gd) · A | 272 | Pure authored player sequences and stride/foot placement; chooses mage/cast vs melee; recovery, death and mirrored weapon geometry are visual state only. | — |
| [characters/gear/gear_display.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/gear_display.gd) · P | 167 | Closed display catalogue and defensive default for unknown gear; maps three legacy visual slots; typed eight slots are supplied by inventory read model instead. | — |
| [characters/gear/rig_armor_glyph.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/rig_armor_glyph.gd) · P | 120 | Draw dispatch body/shoulder/bracer/greave using tier/look palette; does not grant armor or combat stats. | — |
| [characters/gear/rig_cape_glyph.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/rig_cape_glyph.gd) · P | 34 | Cloth hem shifts with speed/sway and outlined fill; evaluated as visual, not cloth/physics simulation. | — |
| [characters/gear/rig_foot_glyph.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/rig_foot_glyph.gd) · P | 31 | Draws boot sole, trim and tier accents relative to ankle; independent of grounded state. | — |
| [characters/gear/rig_fx_glyph.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/rig_fx_glyph.gd) · P | 23 | Draws sword arc and cast burst from supplied shape/alpha values; cannot confirm a HIT. | — |
| [characters/gear/rig_glyph.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/rig_glyph.gd) · P | 47 | Shared plate/capsule primitive drawing and outline/rim palette; redraw/geometry, not actor authority. | — |
| [characters/gear/rig_head_glyph.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/rig_head_glyph.gd) · P | 12 | Paints round outlined head and eye strokes at local coordinates; no actor geometry writeback. | — |
| [characters/gear/rig_helmet_glyph.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/rig_helmet_glyph.gd) · P | 50 | Helmet/hood branches tint crest and hair; trailing displacement depends on presentation inputs. | — |
| [characters/gear/rig_limb_glyph.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/rig_limb_glyph.gd) · P | 16 | Limb capsules use differing near/far color; no standalone collision node. | — |
| [characters/gear/rig_torso_glyph.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/rig_torso_glyph.gd) · P | 7 | Torso draws palette-filled body shape via shared glyph helper; cannot author combat hit boxes. | — |
| [characters/gear/rig_trinket_glyph.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/rig_trinket_glyph.gd) · P | 49 | Branches by visual icon key (bone/ember/shard) and composes local geometry; no inventory writes. | — |
| [characters/gear/rig_weapon_glyph.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/rig_weapon_glyph.gd) · P | 121 | Separate sword/staff glyphs with tier-specific length/aura; presentation tip geometry does not set weapon range. | — |
| [characters/gear/v101_w2_weapon_visuals.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/v101_w2_weapon_visuals.gd) · P | 132 | Checks exact slot/family/template and asset dimensions. Sword/Wand sealed, Dagger/Gloves exact R01 registered; Slingshot accepted identity with no registered held/icon look. | — |
| [characters/gear/w1_weapon_looks.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/gear/w1_weapon_looks.gd) · P | 37 | Closed immutable mapping of sealed Sunedge/Emberwood R02 atlas, icon, pivot and scale; W2 expressly maps only those two historical visual IDs. | — |
| [characters/live/dagger_contact_cue.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/live/dagger_contact_cue.gd) · P | 115 | Tracks frozen action plus scoped primary contact; clears stale generation/action and does not schedule combat effects. | — |
| [characters/live/dagger_motion_track.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/live/dagger_motion_track.gd) · P | 33 | Splits display clip/phase by ordinal, shorter crossing for first strike; cosmetic pose retiming, not actual damage division. | — |
| [characters/live/gloves_motion_track.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/live/gloves_motion_track.gd) · P | 41 | Loads fists-ready/punch from locked motion, release anticipates, authoritative primary HIT permits contact; not a new damage timer. | — |
| [characters/live/live_atlas_body.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/live/live_atlas_body.gd) · P | 56 | Opt-in body draws pre-baked parts attached to solved joints; zero physical/display proof from headless resource load. | — |
| [characters/live/live_equipment_rig.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/live/live_equipment_rig.gd) · P | 358 | Applies registered region/pivot/scale only to committed look, anatomical paired gloves and separate held dagger; clears old visual/fallback on unsupported slingshot. | — |
| [characters/live/live_motion_sampler.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/live/live_motion_sampler.gd) · P | 72 | Blends gait and attack/hit/death controls before IK; preserves guard arms for running gloves without changing movement or target selection. | — |
| [characters/live/live_player_rig.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/live/live_player_rig.gd) · P | 647 | Adapts scoped typed events and family; stores frozen slingshot facing at START, glove/dagger contact only on matching rows; headless test does not verify silhouettes or occlusion. | — |
| [characters/production_lab/character_lab.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/character_lab.gd) · A | 194 | Standalone pose UI, speed/facing/zoom controls, and close-up preview camera; not a player screen. | — |
| [characters/production_lab/core_rig.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/core_rig.gd) · A | 329 | Asset/rig manifest, actual bone/glyph hierarchy and attachment positions; enforces data presence and computes grounded bounds in lab. | — |
| [characters/production_lab/equipment_v08/base_lock_smoke.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/equipment_v08/base_lock_smoke.gd) · A | 114 | Lab assertions check palette, rate channels, hand/head clearance/floor contact across clips; not executed by the 4.8 diagnostic set. | — |
| [characters/production_lab/equipment_v08/equipment_lab.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/equipment_v08/equipment_lab.gd) · A | 249 | Standalone comparison drives shared sample time, loadout, mirrored pose and seek; cannot prove live W2 weapon delivery. | — |
| [characters/production_lab/equipment_v08/equipment_library.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/equipment_v08/equipment_library.gd) · A | 98 | Frozen legacy clips overlaid by narrowly validated trial gear clips; preview loadout/pose resolution is separate from product registry. | — |
| [characters/production_lab/equipment_v08/equipment_smoke.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/equipment_v08/equipment_smoke.gd) · A | 182 | Lab checks frozen default motion, actual bow/string grip, visibility, playback rate and input; not scored as native device acceptance. | — |
| [characters/production_lab/equipment_v08/motion_rate.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/equipment_v08/motion_rate.gd) · A | 51 | Maps visual action IDs to separate attack/cast/move rates; negative/nonfinite durations rejected, loops normalized, no combat clocks. | — |
| [characters/production_lab/motion_v05/motion_lab.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/motion_v05/motion_lab.gd) · A | 239 | Compares multiple independent visual rigs using a shared audition time/phase, toggling joints/weapon/belt; not an actual game run. | — |
| [characters/production_lab/motion_v05/smoke_test.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/motion_v05/smoke_test.gd) · A | 134 | Verifies actual wrist mount, ankle trajectory, facing, reversion to unarmed run and pose transitions in V0.5 test harness. | — |
| [characters/production_lab/motion_v07/cast_smoke.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/motion_v07/cast_smoke.gd) · A | 127 | Checks contact/foot anchors, free-wrist clearance, staff and frozen pose terminal frame; verifies proxies not artistic judgment. | — |
| [characters/production_lab/motion_v07/heroic_smoke.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/motion_v07/heroic_smoke.gd) · A | 100 | Checks authored ground anchors, open upper-body silhouette proxies, mirrored grip and props; no product combat path. | — |
| [characters/production_lab/motion_v07/original_lab.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/motion_v07/original_lab.gd) · A | 234 | Original motion audition selects clips, equipment, pause/facing/belt, seek/step, without combat side effects. | — |
| [characters/production_lab/motion_v07/polish_lab.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/motion_v07/polish_lab.gd) · A | 244 | Matched rig/scale/time A/B presentation and controllable body/gear/speed, not a combat acceptance scene. | — |
| [characters/production_lab/motion_v07/polish_smoke.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/motion_v07/polish_smoke.gd) · A | 126 | Asserts character floor/weapon/head proxy and matching staff, close/game scale comparison exists; visual approval still unavailable. | — |
| [characters/production_lab/motion_v07/smoke_test.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/motion_v07/smoke_test.gd) · A | 138 | Original clip start/end parity, close/game variants, gear visibility and replay; different from v05/v04 smokes. | — |
| [characters/production_lab/run_sprite_lab.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/run_sprite_lab.gd) · A | 157 | A/B full-body sprite vs locked skeleton with common playback phase and optional preview weapon; not default product rendering. | — |
| [characters/production_lab/smoke_test.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/smoke_test.gd) · A | 143 | Checks feet/grip imported textures, body bounds, live GUI input and running poses in initial lab; not W2 gameplay. | — |
| [characters/production_lab/sprite_run.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/sprite_run.gd) · A | 114 | Dedicated 12-frame render path selects phase/flip and per-frame grip; cannot move or damage authoritative actors. | — |
| [characters/production_lab/sprite_run_smoke.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/sprite_run_smoke.gd) · A | 42 | Checks mirroring, expected last/repeated frame, default weapon hidden; standalone lab test. | — |
| [characters/production_lab/weapon_silhouette/gauntlet_v2/gauntlet_art.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2/gauntlet_art.gd) · A | 66 | Single-hand vector plates/ink/heat detail in wrist-local coordinates; lab variant, not the R01 registered production atlas. | — |
| [characters/production_lab/weapon_silhouette/gauntlet_v2/gauntlet_lab.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2/gauntlet_lab.gd) · A | 145 | Multi-scale gauntlet visual audition and explicit capture UI; excluded from release staging. | — |
| [characters/production_lab/weapon_silhouette/gauntlet_v2/gauntlet_rig.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2/gauntlet_rig.gd) · A | 16 | Replaces only glove art beneath inherited wrist transforms; cannot alter authoritative weapon family or range. | — |
| [characters/production_lab/weapon_silhouette/weapon_lab.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/weapon_silhouette/weapon_lab.gd) · A | 121 | Keyboard-driven weapon silhouette/mirroring/capture board with different scales; non-product tooling. | — |
| [characters/production_lab/weapon_silhouette/weapon_rig.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/production_lab/weapon_silhouette/weapon_rig.gd) · A | 85 | Procedural trial shapes glove/bow/scythe built over existing hand mounts; historic bow must not stand in for Basic Slingshot. | — |
| [characters/rig/player_rig.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/rig/player_rig.gd) · P | 666 | Samples baked animation manually; snapshots own movement; bounded later action, damage/death overrides, anchor bindings validated. Invoked via live subclass/wrapper. | — |
| [characters/rig/rig_builder.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/rig/rig_builder.gd) · A | 97 | Constructs named joint/glyph/overlay hierarchy for offline baker. Normal product uses saved rig scenes, not builder’s new tree each frame. | — |
| [characters/rig/rig_ik.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/rig/rig_ik.gd) · A | 52 | Two-bone leg solve clamps reach and trig domain; bakes joint values rather than moving actors. | — |
| [characters/rig/rig_nodes.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/rig/rig_nodes.gd) · P | 111 | Binds baked scene handles by node names and fixed property paths; path/schema stability matters when changing the source rigs. | — |
| [characters/rig/rig_spec.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/rig/rig_spec.gd) · P | 57 | Geometry/length/anchor constants shared by baked rig and solver; changing them needs rebuild/review of generated scenes. | — |
| [characters/runtime/motion/locked_motion.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/runtime/motion/locked_motion.gd) · P | 28 | Validates baseline/overlay libraries then overlays allowed IDs; runtime JSON must ship in exported PCK. | — |
| [characters/runtime/motion/motion.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/runtime/motion/motion.gd) · P | 138 | Control space walk/run/sequence blended then IK solved; no gameplay root motion, no hit callbacks. | — |
| [characters/runtime/motion/motion_library.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/runtime/motion/motion_library.gd) · P | 281 | Validates clip ordering, numeric controls, loop endpoints, gear, drill references/total times before loading; samples author controls, not an authority timer. | — |
| [characters/runtime/rig/equipment_rig.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/runtime/rig/equipment_rig.gd) · P | 217 | Attaches eight-slot visuals on existing bone mounts; selects loadout visibility, mirrors gear and exposes wrist/nock sockets without changing stats. | — |
| [characters/runtime/rig/original_rig.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/runtime/rig/original_rig.gd) · P | 52 | Extends shared bones/sockets with staff shape and tip; switches visual grip/visibility rather than changing reach definitions. | — |
| [characters/runtime/rig/stickman.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/characters/runtime/rig/stickman.gd) · P | 196 | Articulated Skeleton2D and attach markers with original rounded body; samples solved poses then draws; authoritative position lives elsewhere. | — |
| [debug/first_combat/first_combat.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/debug/first_combat/first_combat.gd) · A | 97 | Standalone legacy Warrior/Mage debug entry with speed, retry and keys; export staging excludes it. | — |
| [debug/first_combat/first_combat_run.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/debug/first_combat/first_combat_run.gd) · A | 143 | Debug scenario wraps conquest/bot and retries; not a normal W2 save path or pacing benchmark. | — |
| [enemies/enemy_layer.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/enemies/enemy_layer.gd) · P | 324 | Generation/actor id map, limbo/death collection and clear/free; caps dying views at 24 and released reduced at 8, not proof of unbounded general horde performance. | — |
| [enemies/enemy_view.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/enemies/enemy_view.gd) · P | 410 | One committed actor: snapshot position/velocity and locomotion, blends hurt/enrage/death and interpolates; actual per-camera effects require render. | — |
| [enemies/rig/def_brute.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/enemies/rig/def_brute.gd) · A | 155 | Offline bakes heavy brute build/stance, idle/walk/attack/hurt/death clips and leg placement. | — |
| [enemies/rig/def_grunt.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/enemies/rig/def_grunt.gd) · A | 143 | Offline bakes cleaver grunt with distinct stance/gait, hit/death clips; class itself is not the authority for stats. | — |
| [enemies/rig/def_swarmer.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/enemies/rig/def_swarmer.gd) · A | 155 | Offline winged imp build, wing/jaw/leg gait and attack/hurt/death clips; no collision rule. | — |
| [enemies/rig/def_warden.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/enemies/rig/def_warden.gd) · A | 387 | Bakes Hollow Warden cape/core/weapon and enrage animation into persistent boss scene; enrage visual is not source of boss damage. | — |
| [enemies/rig/enemy_animator.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/enemies/rig/enemy_animator.gd) · P | 146 | Maps AnimationPlayer tracks to properties; samples and blends clips explicitly rather than free-running engine animation. | — |
| [enemies/rig/enemy_def.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/enemies/rig/enemy_def.gd) · P | 270 | Common authoring builders, two-bone IK and deterministic track paths/references consumed by bake tool; not a second enemy AI. | — |
| [enemies/rig/enemy_part.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/enemies/rig/enemy_part.gd) · P | 335 | Per-joint vector drawing including atlas shortcut, silhouette bounds, flame/glow and color flash; visual draw work scales with part count. | — |
| [enemies/rig/enemy_rig.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/enemies/rig/enemy_rig.gd) · P | 113 | Caches part collection and applies view-only light, signed silhouette, foot handles; skips enrage-only/no-shape parts in silhouette. | — |
| [enemies/rig/grunt_part_atlas.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/enemies/rig/grunt_part_atlas.gd) · P | 41 | Optional pilot draws a shared texture by palette/side/pivot region, eligibility cached; fallback remains vector. | — |
| [enemies/rig/grunt_part_atlas_manifest.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/enemies/rig/grunt_part_atlas_manifest.gd) · P | 7 | Baked atlas rectangles and per-part offsets for opt-in grunt render. Resource parse is not pixel fit evidence. | — |
| [environment/arena_environment.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/environment/arena_environment.gd) · P | 385 | Generates cached and direct layers, invalidates on bounds/quality/seed and controls enrage; cache intentionally off under headless. | — |
| [environment/arena_floor_art.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/environment/arena_floor_art.gd) · P | 4 | Narrow host adapter extending ArenaEnvironment so ArenaView can set bounds; no duplicate floor rules. | — |
| [environment/environment_canvas.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/environment/environment_canvas.gd) · P | 10 | Calls injected drawing callback only if valid; disposable presentation layer, not environmental hazard authority. | — |
| [environment/environment_depth.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/environment/environment_depth.gd) · P | 36 | Clamps foot-Y z order, stable prop comparison breaks Y ties with X and seed; draw ordering does not affect hit priority. | — |
| [environment/environment_layout.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/environment/environment_layout.gd) · P | 505 | Seed/bounds/quality produce primitive placements/empty and playfield checks; draw-op estimate is not GPU timing. | — |
| [environment/environment_painter.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/environment/environment_painter.gd) · P | 300 | Paints ground ring, chips/stains and prop types via CanvasItem primitives, geometry comes from layout; no gameplay effects. | — |
| [environment/environment_textures.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/environment/environment_textures.gd) · P | 51 | Lazy shared gradient texture cache for glow/vignette/edge; avoids recreating on every generated layout. | — |
| [environment/preview/environment_preview.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/environment/preview/environment_preview.gd) · A | 69 | Standalone empty/hosted/abstract actor/reduced/enraged display modes; no W2 save or official performance sample. | — |
| [fx/fx_effect.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/fx/fx_effect.gd) · P | 87 | Pooled record has normalized progress, reset and typed-flight bookkeeping; effect is never an authoritative projectile. | — |
| [fx/fx_layer.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/fx/fx_layer.gd) · P | 1010 | Fixed 96-effect pool, 48 at 4x; up to 32 vs 12 cosmetic rows per batch and 1024 dedup keys; scopes and purges on change. Missed decoration under pressure must not be read as lost damage. | — |
| [fx/fx_painter.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/fx/fx_painter.gd) · P | 436 | Two passes (glow/shapes) draw values from effect records incl bolt/hit/death/number/chest; no second hit calculation. | — |
| [fx/fx_preview.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/fx/fx_preview.gd) · A | 162 | Standalone stages synthetic attacks/hits/rewards over real ArenaView; never qualifying evidence for product HIT or loot. | — |
| [hud/combat_hud.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/hud/combat_hud.gd) · P | 383 | Formats reported profile values, wave, speed and inventory; hp/exp fractions presentation only. Uses scoped commands and no stat writes. | — |
| [hud/progress_track.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/hud/progress_track.gd) · P | 45 | Segmented wave progress redraws on changed values instead of reconstructing children. Wave count comes from caller. | — |
| [mvp/mvp_main.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/mvp/mvp_main.gd) · P | 1326 | Normal W2-only profile binding, facade signals, menus and gear/rank/salvage, shutdown/save. Whole-shell rebuild leaves keyboard focus null on multiple observed transitions; no attribute allocation action. | UI-001;SAVE-001 |
| [mvp/rank_progression/v101_rank_profession_confirmation.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/mvp/rank_progression/v101_rank_profession_confirmation.gd) · P | 137 | Confirmation token is supplied by caller; cancel-first focus/focus trap and once-only callback, no independent write. | — |
| [mvp/rank_progression/v101_rank_progression_menu.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/mvp/rank_progression/v101_rank_progression_menu.gd) · P | 202 | Detached class-choice preview/read-only state. Revalidates current character, generation, revision and reason against quote before requesting anything. | — |
| [mvp/rank_progression/v101_rank_progression_status.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/mvp/rank_progression/v101_rank_progression_status.gd) · P | 30 | Renders detached status with no mutation, timer or independent eligibility; separate from interactive picker. | — |
| [mvp/rank_progression/v101_rank_progression_status_model.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/mvp/rank_progression/v101_rank_progression_status_model.gd) · P | 174 | Safely formats eligibility/foundation/reason incl Vietnamese status and reserve EXP; never grants advancement. | — |
| [mvp/skills/v101_live_weapon_skill_projection.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/mvp/skills/v101_live_weapon_skill_projection.gd) · P | 203 | Captures a fresh source read with character/attempt/equip revision and rejects mismatched scope; UI cannot execute a skill. | — |
| [mvp/skills/v101_weapon_skill_panel.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/mvp/skills/v101_weapon_skill_panel.gd) · P | 172 | Builds passive/current/all-family two-column skill reference; disposable/detached snapshots, no combat actions. | — |
| [mvp/skills/v101_weapon_skill_panel_model.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/mvp/skills/v101_weapon_skill_panel_model.gd) · P | 191 | Checks current source/scope and returns rows/copy/cooldown seconds incl unavailable data; focused GUT exercised actual presentation. | — |
| [screens/classes/class_picker.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/screens/classes/class_picker.gd) · P | 136 | Enumerates ready Base entries and class art/role; preview mapping is visual, advanced character gated. | — |
| [screens/inventory/inventory_screen.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/screens/inventory/inventory_screen.gd) · P | 558 | Uses typed instance IDs, eight slot readout, PP/MP stats, Pack/Stash full notices; view/compare/salvage/queued-swap delegates. Uses vertical row cards rather than literal 30x30 item tiles. | — |
| [screens/menu/menu_backdrop.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/screens/menu/menu_backdrop.gd) · P | 167 | Layered CanvasItem sky, pillars, crystals, vignette switch visibility by mode; does not alter area state. | — |
| [screens/menu/menu_screen.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/screens/menu/menu_screen.gd) · P | 265 | Read-only rank or playable Base menu, bounded scrolling Pack column, menu start disabled unless selected/eligible. Initial no-equipped fresh product disabled Start cannot be default focus. | — |
| [screens/preview/class_preview.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/screens/preview/class_preview.gd) · P | 135 | Menu SubViewport uses live rig only on a usable renderer; headless uses fallback portrait. Runtime shell success is not a visual test of the real hero. | — |
| [screens/world/area_art.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/screens/world/area_art.gd) · P | 45 | Decorative world thumbnail uses local drawing primitives; not navigation or spawn geometry. | — |
| [screens/world/area_picker.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/screens/world/area_picker.gd) · P | 86 | Separates unlocked/selectable/playable flags from facade model, disabled cards cannot issue select; no derived progress grant. | — |
| [telemetry/playtest_performance_sampler.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/telemetry/playtest_performance_sampler.gd) · P | 96 | 10 s / 20,000-sample bounded observations. Resets across scope/window changes, emits frame percentiles and draw/pipeline counts; values are not GPU time. | — |
| [telemetry/playtest_projectile_trace.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/telemetry/playtest_projectile_trace.gd) · P | 172 | Bounded editor observer ties launch and terminal events to original scope/action/target; intentionally not source of collision outcomes. | — |
| [ui/inventory/gear_icon.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/ui/inventory/gear_icon.gd) · P | 237 | Maps exact registered look to icon and nonregistered Basic Slingshot to explicit SLG placeholder; does not substitute Bow/Sword. | — |
| [ui/shared/ui_glow.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/ui/shared/ui_glow.gd) · P | 58 | Shared gradient cache keyed by geometry/color for menu/hero light; visual memory depends on key diversity not game progress. | — |
| [ui/shared/ui_widgets.gd](https://github.com/rua-den/void-rebirth/blob/c5d607a93b5107b9cbc57f68806433d3d6399726/game/presentation/ui/shared/ui_widgets.gd) · P | 241 | Shared style factory, enabled/selected state and 1080p sizing; displays capacity/progression from read model, names controls for keyboard tests. | — |


</details>


<details><summary>Static dependency adjacency for 261 reviewed scripts</summary>

Each left-hand path is repository-root relative. On the right, slugs use basenames for brevity. An arrow records an explicit existing resource-path reference or a named GDScript class found in the source; no arrow is evidence of a specific executed branch. An empty row means no such tracked dependency was detected, not an assertion of no Godot API/runtime inputs. Dynamically assembled gear and optional atlas paths were examined separately.

- `assets/ui/theme/void_tokens.gd` → none recorded.
- `game/application/composition/combat_session.gd` → `actor_spawn.gd`, `intent_source.gd`, `simulation_clock_adapter.gd`, `simulation_host.gd`, `simulation_snapshot.gd`, `step_result.gd`, `w2_lethal_origin_step.gd`, `spawn_request.gd`, `spawn_result.gd`, `spawn_service.gd`, `arena_definition.gd`, `enemy_chase_source.gd`, `intent_rejection.gd`, `actor_ref.gd`, `validation_result.gd`.
- `game/application/composition/mvp_game.gd` → `combat_session.gd`, `v101_loadout_transaction.gd`, `v101_profile_bootstrap.gd`, `v101_profile_runtime.gd`, `v101_w2_playtest_policy.gd`, `conquest_director.gd`, `combat_visual_projection.gd`, `actor_spawn.gd`, `combatant_snapshot.gd`, `fixed_step_accumulator.gd`, `intent_source.gd`, `sim_event.gd`, `simulation_clock_adapter.gd`, `simulation_host.gd`, `simulation_snapshot.gd`, `step_result.gd`, `world_selection_service.gd`, `arena_definition.gd`, `v1_roster.gd`, `v101_w1_battle_content.gd`, `item_catalog.gd`, `item_template.gd`, `loot_content.gd`, `exp_fixture_data.gd`, `wave_fixture.gd`, `area_definition.gd`, `world_catalog.gd`, `idle_player_source_factory.gd`, `warrior_controller.gd`, `action_def.gd`, `combatant.gd`, `fixture_combat_tables.gd`, `actor_combat_state.gd`, `actor_ref.gd`, `validation_issue.gd`, `validation_result.gd`, `equipment.gd`, `equipment_restore_result.gd`, `equipment_result.gd`, `inventory.gd`, `inventory_discard_result.gd`, `v101_salvage_payouts.gd`, `exp_award_result.gd`, `exp_ledger.gd`, `leveling_service.gd`, `leveling_table.gd`, `progression_record.gd`, `world_progression_state.gd`, `loot_delivery.gd`, `loot_roller.gd`, `reward_entitlement_key.gd`, `reward_entitlement_ledger.gd`, `class_stat_profile.gd`, `fixture_stat_tables.gd`, `stat_block.gd`, `stat_calculator.gd`, `typed_stat_contribution.gd`, `conquest_event.gd`, `conquest_run.gd`, `profile_save_codec.gd`, `profile_save_store.gd`, `save_load_result.gd`, `save_result.gd`, `save_snapshot.gd`.
- `game/application/composition/v101_conquest_rewards.gd` → `conquest_director.gd`, `sim_event.gd`, `step_result.gd`, `v101_w1_battle_content.gd`, `loot_content.gd`, `v101_item_template.gd`, `exp_fixture_data.gd`, `wave_fixture.gd`, `actor_ref.gd`, `validation_result.gd`, `v101_profile_items.gd`, `attribute_allocation.gd`, `exp_award_result.gd`, `leveling_service.gd`, `leveling_table.gd`, `progression_record.gd`, `loot_delivery.gd`, `loot_roller.gd`, `reward_entitlement_key.gd`, `v101_currency_roll.gd`, `v101_w2_equipment_rewards.gd`, `stat_registry.gd`, `save_wire_numbers.gd`, `v101_item_wire_codec.gd`, `v101_profile_save_codec.gd`.
- `game/application/composition/v101_loadout_context.gd` → `v101_w2_playtest_policy.gd`, `actor_ref.gd`, `attribute_allocation.gd`, `v101_weapon_mastery_rules.gd`, `attribute_scaling_rule.gd`.
- `game/application/composition/v101_loadout_transaction.gd` → `v101_loadout_context.gd`, `v101_w2_playtest_policy.gd`, `v101_item_template.gd`, `actor_combat_state.gd`, `validation_result.gd`, `v101_profile_items.gd`, `attribute_allocation.gd`, `v101_weapon_mastery_rules.gd`, `w2_mastery_combat_stamp.gd`, `class_stat_profile.gd`, `stat_calculator.gd`, `stat_registry.gd`, `attribute_scaling_rule.gd`, `effective_primary_snapshot.gd`, `typed_stat_contribution.gd`, `profile_save_store.gd`, `save_snapshot.gd`, `v101_item_wire_codec.gd`, `v101_profile_save_codec.gd`.
- `game/application/composition/v101_profile_bootstrap.gd` → `v101_w2_playtest_policy.gd`, `v101_w1_battle_content.gd`, `validation_result.gd`, `v101_profile_items.gd`, `profile_save_store.gd`, `save_load_result.gd`, `save_snapshot.gd`, `save_wire_numbers.gd`, `v101_item_wire_codec.gd`, `v101_profile_save_codec.gd`.
- `game/application/composition/v101_profile_runtime.gd` → `combat_session.gd`, `v101_conquest_rewards.gd`, `v101_loadout_context.gd`, `v101_loadout_transaction.gd`, `v101_profile_bootstrap.gd`, `v101_w2_mastery_reward_credit.gd`, `v101_w2_playtest_policy.gd`, `conquest_director.gd`, `combatant_snapshot.gd`, `simulation_host.gd`, `step_result.gd`, `spawn_service.gd`, `v101_w1_battle_content.gd`, `v101_w2_trial_weapon_definitions.gd`, `v101_item_template.gd`, `exp_fixture_data.gd`, `wave_fixture.gd`, `combatant.gd`, `actor_combat_state.gd`, `stat_change_result.gd`, `actor_ref.gd`, `validation_result.gd`, `item_rolled_value.gd`, `v101_item_instance.gd`, `v101_profile_items.gd`, `v101_salvage_payouts.gd`, `attribute_allocation.gd`, `v101_first_advancement.gd`, `leveling_table.gd`, `progression_record.gd`, `v101_weapon_mastery_rules.gd`, `w2_mastery_combat_stamp.gd`, `loot_delivery.gd`, `reward_entitlement_key.gd`, `v101_currency_roll.gd`, `stat_block.gd`, `stat_calculator.gd`, `typed_stat_contribution.gd`, `conquest_event.gd`, `conquest_run.gd`, `profile_save_store.gd`, `save_load_result.gd`, `save_result.gd`, `save_snapshot.gd`, `save_wire_numbers.gd`, `v101_item_wire_codec.gd`, `v101_profile_save_codec.gd`.
- `game/application/composition/v101_w2_mastery_reward_credit.gd` → `combat_session.gd`, `v101_conquest_rewards.gd`, `step_result.gd`, `actor_ref.gd`, `validation_result.gd`, `attribute_allocation.gd`, `leveling_service.gd`, `leveling_table.gd`, `v101_weapon_mastery_rules.gd`, `save_wire_numbers.gd`.
- `game/application/composition/v101_w2_playtest_policy.gd` → `actor_spawn.gd`, `v101_w1_battle_content.gd`, `v101_w2_base_weapon_content.gd`, `v101_w2_owner_playtest_starters.gd`, `v101_w2_trial_reward_content.gd`, `v101_w2_trial_weapon_definitions.gd`, `v101_item_template.gd`, `action_def.gd`, `combatant.gd`, `fixture_combat_tables.gd`, `validation_result.gd`, `item_rolled_value.gd`, `v101_item_instance.gd`, `v101_profile_items.gd`, `attribute_allocation.gd`, `w2_mastery_combat_stamp.gd`, `stat_block.gd`, `stat_calculator.gd`, `attribute_scaling_rule.gd`, `effective_primary_snapshot.gd`, `typed_stat_contribution.gd`, `profile_save_store.gd`.
- `game/application/composition/v101_w2_reward_composer.gd` → `v101_conquest_rewards.gd`, `v101_profile_runtime.gd`, `v101_w2_playtest_policy.gd`, `v101_w2_trial_reward_content.gd`, `v101_item_template.gd`, `validation_result.gd`, `v101_profile_items.gd`, `leveling_table.gd`.
- `game/application/conquest/conquest_director.gd` → `combat_session.gd`, `combatant_snapshot.gd`, `simulation_snapshot.gd`, `step_result.gd`, `spawn_request.gd`, `spawn_result.gd`, `spawn_service.gd`, `v101_w1_battle_content.gd`, `wave_fixture.gd`, `combatant.gd`, `fixture_combat_tables.gd`, `actor_ref.gd`, `validation_result.gd`, `class_stat_profile.gd`, `fixture_stat_tables.gd`, `stat_block.gd`, `stat_calculator.gd`, `stat_contribution.gd`, `conquest_event.gd`, `conquest_run.gd`, `wave_entry.gd`, `wave_schedule.gd`.
- `game/application/farm/farm_entry_policy.gd` → `conquest_run.gd`.
- `game/application/projection/combat_visual_projection.gd` → `combatant_snapshot.gd`, `sim_event.gd`, `simulation_snapshot.gd`, `step_result.gd`, `action_def.gd`.
- `game/application/simulation/actor_spawn.gd` → `action_def.gd`, `combatant.gd`, `fixture_combat_tables.gd`, `actor_snapshot.gd`, `validation_result.gd`, `w2_mastery_combat_stamp.gd`, `class_stat_profile.gd`, `fixture_stat_tables.gd`, `stat_contribution.gd`, `effective_primary_snapshot.gd`, `typed_stat_contribution.gd`.
- `game/application/simulation/combatant_snapshot.gd` → `combatant.gd`, `actor_ref.gd`, `actor_snapshot.gd`.
- `game/application/simulation/controller_target_query.gd` → `target_policy.gd`, `actor_ref.gd`.
- `game/application/simulation/fixed_step_accumulator.gd` → `combat_constants.gd`.
- `game/application/simulation/intent_batch.gd` → `attack_intent.gd`, `move_intent.gd`.
- `game/application/simulation/intent_source.gd` → `controller_target_query.gd`, `intent_batch.gd`, `simulation_snapshot.gd`.
- `game/application/simulation/retired_w2_player_step.gd` → `sim_event.gd`, `step_result.gd`, `actor_ref.gd`.
- `game/application/simulation/sim_event.gd` → `actor_ref.gd`.
- `game/application/simulation/simulation_clock_adapter.gd` → `fixed_step_accumulator.gd`, `simulation_host.gd`, `combat_constants.gd`.
- `game/application/simulation/simulation_host.gd` → `actor_spawn.gd`, `combatant_snapshot.gd`, `controller_target_query.gd`, `intent_batch.gd`, `intent_source.gd`, `retired_w2_player_step.gd`, `sim_event.gd`, `simulation_snapshot.gd`, `stat_change_command.gd`, `step_result.gd`, `w2_lethal_origin_step.gd`, `v101_item_template.gd`, `action_def.gd`, `action_delivery.gd`, `action_impact.gd`, `action_instance.gd`, `action_scheduler.gd`, `attack_hit.gd`, `attack_intent.gd`, `attack_phase.gd`, `attack_phase_result.gd`, `combatant.gd`, `intent_rejection.gd`, `actor_combat_state.gd`, `death_event.gd`, `stat_change_result.gd`, `move_intent.gd`, `movement_phase.gd`, `target_candidate.gd`, `target_policy.gd`, `target_selector.gd`, `actor_ref.gd`, `intent_header.gd`, `validation_result.gd`, `attribute_allocation.gd`, `v101_weapon_mastery_rules.gd`, `w2_mastery_combat_stamp.gd`, `stat_block.gd`, `stat_contribution.gd`, `effective_primary_snapshot.gd`, `typed_stat_contribution.gd`.
- `game/application/simulation/simulation_snapshot.gd` → `combatant_snapshot.gd`, `actor_ref.gd`.
- `game/application/simulation/stat_change_command.gd` → `action_def.gd`, `actor_ref.gd`, `stat_contribution.gd`, `typed_stat_contribution.gd`.
- `game/application/simulation/step_result.gd` → `sim_event.gd`, `intent_rejection.gd`.
- `game/application/simulation/w2_lethal_origin_step.gd` → `step_result.gd`, `action_impact.gd`, `death_event.gd`, `actor_ref.gd`.
- `game/application/spawning/spawn_accounting.gd` → none recorded.
- `game/application/spawning/spawn_request.gd` → none recorded.
- `game/application/spawning/spawn_result.gd` → `actor_ref.gd`, `validation_result.gd`.
- `game/application/spawning/spawn_service.gd` → `actor_spawn.gd`, `combatant_snapshot.gd`, `simulation_host.gd`, `simulation_snapshot.gd`, `spawn_accounting.gd`, `spawn_request.gd`, `spawn_result.gd`, `arena_definition.gd`, `combatant.gd`, `fixture_combat_tables.gd`, `intent_rejection.gd`, `actor_ref.gd`, `validation_result.gd`, `fixture_stat_tables.gd`.
- `game/application/world/world_selection_service.gd` → `farm_entry_policy.gd`, `wave_fixture.gd`, `area_definition.gd`, `world_catalog.gd`, `world_progression_state.gd`, `conquest_event.gd`.
- `game/content/areas/arena_definition.gd` → `validation_result.gd`.
- `game/content/classes/mage/mage_class_content.gd` → `validation_result.gd`.
- `game/content/classes/v1_roster.gd` → none recorded.
- `game/content/classes/warrior/warrior_controller_params.gd` → `validation_result.gd`.
- `game/content/definitions/actor_definition.gd` → `character_identity.gd`, `validation_result.gd`.
- `game/content/definitions/definition_catalog.gd` → `actor_definition.gd`, `actor_ref.gd`, `actor_snapshot.gd`, `validation_issue.gd`, `validation_result.gd`.
- `game/content/definitions/v101_w1_battle_content.gd` → `actor_spawn.gd`, `item_roll_rule.gd`, `loot_content.gd`, `v101_item_template.gd`, `wave_fixture.gd`, `action_def.gd`, `combatant.gd`, `fixture_combat_tables.gd`, `damage_request.gd`, `validation_result.gd`, `item_rolled_value.gd`, `class_stat_profile.gd`, `fixture_stat_tables.gd`, `stat_block.gd`, `stat_calculator.gd`, `stat_registry.gd`, `typed_stat_contribution.gd`.
- `game/content/definitions/v101_w2_base_weapon_content.gd` → `v101_w1_battle_content.gd`, `v101_w2_trial_weapon_definitions.gd`, `v101_item_template.gd`, `action_def.gd`, `damage_request.gd`, `validation_result.gd`, `attribute_allocation.gd`, `stat_calculator.gd`, `stat_registry.gd`, `effective_primary_snapshot.gd`, `typed_stat_contribution.gd`.
- `game/content/definitions/v101_w2_owner_playtest_starters.gd` → `v101_w2_trial_weapon_definitions.gd`, `item_roll_rule.gd`, `v101_item_template.gd`, `validation_result.gd`, `item_rolled_value.gd`.
- `game/content/definitions/v101_w2_trial_reward_content.gd` → `v101_w2_trial_weapon_definitions.gd`, `item_roll_rule.gd`, `v101_item_template.gd`, `validation_result.gd`, `item_rolled_value.gd`, `v101_w2_equipment_rewards.gd`, `stat_registry.gd`.
- `game/content/definitions/v101_w2_trial_weapon_definitions.gd` → `item_roll_rule.gd`, `v101_item_template.gd`, `action_def.gd`, `validation_result.gd`, `item_rolled_value.gd`, `stat_registry.gd`, `typed_stat_contribution.gd`.
- `game/content/items/item_catalog.gd` → `item_modifier.gd`, `item_template.gd`, `validation_issue.gd`, `validation_result.gd`.
- `game/content/items/item_modifier.gd` → none recorded.
- `game/content/items/item_roll_rule.gd` → `validation_result.gd`, `item_rolled_value.gd`, `typed_stat_contribution.gd`.
- `game/content/items/item_template.gd` → `item_modifier.gd`, `validation_result.gd`.
- `game/content/items/loot_content.gd` → `item_catalog.gd`, `validation_result.gd`.
- `game/content/items/v101_item_template.gd` → `item_roll_rule.gd`, `validation_result.gd`.
- `game/content/progression/exp_fixture_data.gd` → `leveling_table.gd`, `progression_record.gd`.
- `game/content/waves/wave_fixture.gd` → none recorded.
- `game/content/world/area_definition.gd` → `validation_result.gd`.
- `game/content/world/world_catalog.gd` → `area_definition.gd`, `validation_result.gd`.
- `game/controllers/enemies/enemy_chase_source.gd` → `combatant_snapshot.gd`, `controller_target_query.gd`, `intent_batch.gd`, `intent_source.gd`, `simulation_snapshot.gd`, `attack_intent.gd`, `combatant.gd`, `move_intent.gd`, `target_policy.gd`, `actor_ref.gd`.
- `game/controllers/idle/idle_player_source_factory.gd` → `intent_source.gd`, `mage_controller.gd`, `warrior_controller.gd`, `actor_ref.gd`, `validation_result.gd`.
- `game/controllers/idle/mage/mage_controller.gd` → `combatant_snapshot.gd`, `controller_target_query.gd`, `intent_batch.gd`, `intent_source.gd`, `simulation_snapshot.gd`, `mage_class_content.gd`, `attack_intent.gd`, `combat_constants.gd`, `move_intent.gd`, `target_policy.gd`, `actor_ref.gd`, `validation_result.gd`.
- `game/controllers/idle/warrior/warrior_controller.gd` → `combatant_snapshot.gd`, `controller_target_query.gd`, `intent_batch.gd`, `intent_source.gd`, `simulation_snapshot.gd`, `warrior_controller_params.gd`, `attack_intent.gd`, `combat_constants.gd`, `move_intent.gd`, `target_policy.gd`, `target_selector.gd`, `actor_ref.gd`, `validation_result.gd`.
- `game/domain/combat/actions/action_damage_math.gd` → `action_def.gd`, `damage_request.gd`, `stat_block.gd`, `stat_registry.gd`, `effective_primary_snapshot.gd`.
- `game/domain/combat/actions/action_def.gd` → `action_timing.gd`, `damage_request.gd`, `validation_result.gd`, `attribute_allocation.gd`, `stat_registry.gd`.
- `game/domain/combat/actions/action_delivery.gd` → `action_damage_math.gd`, `action_def.gd`, `action_flight.gd`, `action_impact.gd`, `action_instance.gd`, `action_scheduler.gd`, `combat_constants.gd`, `combatant.gd`, `intent_rejection.gd`, `damage_formula.gd`, `damage_request.gd`, `target_selector.gd`, `actor_ref.gd`, `validation_result.gd`, `v101_weapon_mastery_rules.gd`, `stat_registry.gd`.
- `game/domain/combat/actions/action_flight.gd` → `action_def.gd`, `action_instance.gd`, `action_scheduler.gd`, `combat_constants.gd`, `combatant.gd`, `stat_registry.gd`.
- `game/domain/combat/actions/action_impact.gd` → `action_instance.gd`, `damage_result.gd`, `actor_ref.gd`.
- `game/domain/combat/actions/action_instance.gd` → `action_damage_math.gd`, `action_def.gd`, `action_timing.gd`, `actor_ref.gd`, `w2_mastery_combat_stamp.gd`, `stat_block.gd`, `effective_primary_snapshot.gd`.
- `game/domain/combat/actions/action_scheduler.gd` → `action_damage_math.gd`, `action_def.gd`, `action_impact.gd`, `action_instance.gd`, `action_timing.gd`, `class_action_state.gd`, `combatant.gd`, `intent_rejection.gd`, `target_selector.gd`, `actor_ref.gd`, `validation_result.gd`, `effective_primary_snapshot.gd`.
- `game/domain/combat/actions/action_timing.gd` → `stat_registry.gd`.
- `game/domain/combat/actions/attack_hit.gd` → `actor_ref.gd`.
- `game/domain/combat/actions/attack_intent.gd` → `actor_ref.gd`, `intent_header.gd`.
- `game/domain/combat/actions/attack_phase.gd` → `attack_hit.gd`, `attack_intent.gd`, `attack_phase_result.gd`, `combatant.gd`, `intent_rejection.gd`, `damage_request.gd`, `damage_result.gd`, `actor_ref.gd`.
- `game/domain/combat/actions/attack_phase_result.gd` → `attack_hit.gd`, `intent_rejection.gd`.
- `game/domain/combat/actions/class_action_state.gd` → `action_def.gd`, `action_timing.gd`, `intent_rejection.gd`, `stat_registry.gd`.
- `game/domain/combat/actions/combat_constants.gd` → none recorded.
- `game/domain/combat/actions/combatant.gd` → `actor_combat_state.gd`, `target_selector.gd`, `actor_ref.gd`, `actor_snapshot.gd`.
- `game/domain/combat/actions/fixture_combat_tables.gd` → none recorded.
- `game/domain/combat/actions/intent_rejection.gd` → `actor_ref.gd`, `validation_result.gd`.
- `game/domain/combat/health/actor_combat_state.gd` → `damage_formula.gd`, `damage_request.gd`, `damage_result.gd`, `death_event.gd`, `stat_change_result.gd`, `actor_ref.gd`, `actor_snapshot.gd`, `validation_result.gd`, `w2_mastery_combat_stamp.gd`, `class_stat_profile.gd`, `stat_block.gd`, `stat_calculator.gd`, `stat_contribution.gd`, `effective_primary_snapshot.gd`, `typed_stat_contribution.gd`.
- `game/domain/combat/health/damage_formula.gd` → `stat_registry.gd`.
- `game/domain/combat/health/damage_request.gd` → `actor_ref.gd`, `validation_result.gd`, `stat_block.gd`, `stat_registry.gd`.
- `game/domain/combat/health/damage_result.gd` → `actor_ref.gd`, `validation_result.gd`.
- `game/domain/combat/health/death_event.gd` → `actor_ref.gd`.
- `game/domain/combat/health/stat_change_result.gd` → `validation_result.gd`.
- `game/domain/combat/movement/move_intent.gd` → `actor_ref.gd`, `intent_header.gd`, `validation_result.gd`.
- `game/domain/combat/movement/movement_phase.gd` → `combatant.gd`, `intent_rejection.gd`, `move_intent.gd`, `movement_rules.gd`, `actor_ref.gd`.
- `game/domain/combat/movement/movement_rules.gd` → `combat_constants.gd`.
- `game/domain/combat/targeting/target_candidate.gd` → `actor_ref.gd`.
- `game/domain/combat/targeting/target_policy.gd` → none recorded.
- `game/domain/combat/targeting/target_selector.gd` → `combat_constants.gd`, `target_candidate.gd`, `actor_ref.gd`.
- `game/domain/contracts/actor_ref.gd` → `validation_result.gd`.
- `game/domain/contracts/actor_snapshot.gd` → `actor_ref.gd`, `validation_result.gd`.
- `game/domain/contracts/character_identity.gd` → `validation_issue.gd`, `validation_result.gd`.
- `game/domain/contracts/intent_header.gd` → `actor_ref.gd`, `validation_result.gd`.
- `game/domain/contracts/step_envelope.gd` → `intent_header.gd`, `validation_result.gd`.
- `game/domain/contracts/validation_issue.gd` → none recorded.
- `game/domain/contracts/validation_result.gd` → `validation_issue.gd`.
- `game/domain/inventory/equipment/equipment.gd` → `item_catalog.gd`, `item_template.gd`, `actor_combat_state.gd`, `stat_change_result.gd`, `validation_result.gd`, `equipment_restore_result.gd`, `equipment_result.gd`, `inventory.gd`, `stat_contribution.gd`, `modifier_contribution.gd`.
- `game/domain/inventory/equipment/equipment_restore_result.gd` → `validation_result.gd`.
- `game/domain/inventory/equipment/equipment_result.gd` → `stat_change_result.gd`.
- `game/domain/inventory/storage/inventory.gd` → `item_catalog.gd`, `validation_result.gd`, `inventory_admit_result.gd`, `inventory_discard_result.gd`.
- `game/domain/inventory/storage/inventory_admit_result.gd` → none recorded.
- `game/domain/inventory/storage/inventory_discard_result.gd` → none recorded.
- `game/domain/inventory/storage/item_rolled_value.gd` → `typed_stat_contribution.gd`.
- `game/domain/inventory/storage/v101_item_instance.gd` → `item_roll_rule.gd`, `v101_item_template.gd`, `validation_result.gd`, `item_rolled_value.gd`, `typed_stat_contribution.gd`.
- `game/domain/inventory/storage/v101_profile_items.gd` → `v101_item_template.gd`, `validation_result.gd`, `inventory.gd`, `item_rolled_value.gd`, `v101_item_instance.gd`, `attribute_allocation.gd`, `typed_stat_contribution.gd`.
- `game/domain/inventory/storage/v101_salvage_payouts.gd` → none recorded.
- `game/domain/progression/attributes/attribute_allocation.gd` → `validation_result.gd`.
- `game/domain/progression/attributes/v101_first_advancement.gd` → `v101_item_template.gd`, `wave_fixture.gd`, `validation_result.gd`, `attribute_allocation.gd`, `leveling_service.gd`, `leveling_table.gd`, `progression_record.gd`.
- `game/domain/progression/leveling/exp_award_result.gd` → `validation_result.gd`.
- `game/domain/progression/leveling/exp_ledger.gd` → none recorded.
- `game/domain/progression/leveling/level_hud_model.gd` → `leveling_table.gd`, `progression_record.gd`.
- `game/domain/progression/leveling/leveling_service.gd` → `actor_combat_state.gd`, `stat_change_result.gd`, `validation_result.gd`, `exp_award_result.gd`, `exp_ledger.gd`, `leveling_table.gd`, `progression_record.gd`, `stat_contribution.gd`.
- `game/domain/progression/leveling/leveling_table.gd` → `validation_result.gd`.
- `game/domain/progression/leveling/progression_record.gd` → `validation_result.gd`, `leveling_table.gd`.
- `game/domain/progression/mastery/v101_weapon_mastery_rules.gd` → `v101_item_template.gd`, `action_def.gd`, `validation_result.gd`, `attribute_allocation.gd`, `exp_award_result.gd`, `progression_record.gd`, `reward_entitlement_key.gd`.
- `game/domain/progression/mastery/w2_mastery_combat_stamp.gd` → `v101_item_template.gd`, `action_def.gd`, `v101_weapon_mastery_rules.gd`, `effective_primary_snapshot.gd`.
- `game/domain/progression/world/world_progression_state.gd` → `area_definition.gd`, `world_catalog.gd`, `validation_result.gd`.
- `game/domain/rewards/loot/loot_delivery.gd` → `inventory.gd`, `inventory_admit_result.gd`, `loot_roll_result.gd`, `loot_roller.gd`, `reward_entitlement_key.gd`, `reward_entitlement_ledger.gd`.
- `game/domain/rewards/loot/loot_roll_result.gd` → none recorded.
- `game/domain/rewards/loot/loot_roller.gd` → `loot_content.gd`, `loot_roll_result.gd`.
- `game/domain/rewards/loot/reward_entitlement_key.gd` → none recorded.
- `game/domain/rewards/loot/reward_entitlement_ledger.gd` → `reward_entitlement_key.gd`.
- `game/domain/rewards/loot/v101_currency_roll.gd` → `reward_entitlement_key.gd`.
- `game/domain/rewards/loot/v101_equipment_quality_roll.gd` → `v101_item_template.gd`, `loot_roller.gd`, `stat_registry.gd`.
- `game/domain/rewards/loot/v101_w2_equipment_rewards.gd` → `v101_w2_trial_weapon_definitions.gd`, `item_roll_rule.gd`, `v101_item_template.gd`, `wave_fixture.gd`, `validation_result.gd`, `item_rolled_value.gd`, `loot_roller.gd`, `reward_entitlement_key.gd`, `v101_equipment_quality_roll.gd`, `stat_calculator.gd`, `stat_registry.gd`.
- `game/domain/stats/base/class_stat_profile.gd` → `validation_result.gd`, `stat_block.gd`.
- `game/domain/stats/base/fixture_stat_tables.gd` → `class_stat_profile.gd`, `stat_block.gd`.
- `game/domain/stats/base/stat_block.gd` → `validation_result.gd`, `stat_registry.gd`.
- `game/domain/stats/base/stat_calculator.gd` → `validation_result.gd`, `class_stat_profile.gd`, `stat_block.gd`, `stat_contribution.gd`, `stat_registry.gd`, `typed_stat_contribution.gd`.
- `game/domain/stats/base/stat_contribution.gd` → `validation_result.gd`, `stat_block.gd`.
- `game/domain/stats/base/stat_registry.gd` → none recorded.
- `game/domain/stats/modifiers/attribute_scaling_rule.gd` → `validation_result.gd`, `attribute_allocation.gd`, `stat_calculator.gd`, `effective_primary_snapshot.gd`, `typed_stat_contribution.gd`.
- `game/domain/stats/modifiers/effective_primary_snapshot.gd` → `validation_result.gd`, `attribute_allocation.gd`, `stat_registry.gd`.
- `game/domain/stats/modifiers/modifier_contribution.gd` → `item_modifier.gd`, `item_template.gd`, `stat_block.gd`, `stat_contribution.gd`.
- `game/domain/stats/modifiers/typed_stat_contribution.gd` → `validation_result.gd`, `stat_registry.gd`.
- `game/domain/waves/conquest/conquest_event.gd` → none recorded.
- `game/domain/waves/conquest/conquest_run.gd` → `wave_fixture.gd`, `conquest_event.gd`.
- `game/domain/waves/conquest/wave_entry.gd` → none recorded.
- `game/domain/waves/conquest/wave_schedule.gd` → `spawn_request.gd`, `wave_fixture.gd`, `wave_entry.gd`.
- `game/persistence/profile_save_codec.gd` → `validation_result.gd`, `save_snapshot.gd`, `save_wire_numbers.gd`.
- `game/persistence/profile_save_store.gd` → `validation_result.gd`, `v101_profile_items.gd`, `profile_save_codec.gd`, `save_load_result.gd`, `save_result.gd`, `save_snapshot.gd`, `save_wire_numbers.gd`, `v101_item_wire_codec.gd`, `v101_profile_save_codec.gd`.
- `game/persistence/save_load_result.gd` → `validation_result.gd`, `save_snapshot.gd`.
- `game/persistence/save_result.gd` → `validation_result.gd`.
- `game/persistence/save_snapshot.gd` → none recorded.
- `game/persistence/save_wire_numbers.gd` → none recorded.
- `game/persistence/v101_item_wire_codec.gd` → `v101_item_template.gd`, `validation_result.gd`, `item_rolled_value.gd`, `v101_item_instance.gd`, `v101_profile_items.gd`, `save_wire_numbers.gd`.
- `game/persistence/v101_profile_save_codec.gd` → `v101_item_template.gd`, `validation_result.gd`, `v101_profile_items.gd`, `attribute_allocation.gd`, `progression_record.gd`, `reward_entitlement_key.gd`, `save_wire_numbers.gd`, `v101_item_wire_codec.gd`.
- `game/platform/input/desktop_input_adapter.gd` → none recorded.
- `game/presentation/arena/arena_view.gd` → `combatant_snapshot.gd`, `sim_event.gd`, `simulation_snapshot.gd`, `arena_definition.gd`, `action_def.gd`, `combatant.gd`, `actor_ref.gd`, `stickman_rig.gd`, `audio_director.gd`, `live_player_rig.gd`, `enemy_layer.gd`, `arena_floor_art.gd`, `fx_layer.gd`.
- `game/presentation/arena/debug_arena.gd` → `combat_session.gd`, `actor_spawn.gd`, `simulation_snapshot.gd`, `step_result.gd`, `spawn_accounting.gd`, `spawn_request.gd`, `combatant.gd`, `validation_result.gd`, `arena_view.gd`.
- `game/presentation/arena/stickman_rig.gd` → `player_rig.gd`.
- `game/presentation/arena/stickman_rig_preview.gd` → `void_tokens.gd`, `actor_ref.gd`, `actor_snapshot.gd`, `player_rig.gd`.
- `game/presentation/audio/audio_director.gd` → `sim_event.gd`, `audio_synth.gd`.
- `game/presentation/audio/audio_render.gd` → `audio_synth.gd`.
- `game/presentation/audio/audio_synth.gd` → none recorded.
- `game/presentation/bridge/combat_presentation_bridge.gd` → `simulation_snapshot.gd`, `arena_view.gd`.
- `game/presentation/characters/animation/rig_key.gd` → `rig_pose.gd`.
- `game/presentation/characters/animation/rig_pose.gd` → none recorded.
- `game/presentation/characters/animation/rig_pose_solver.gd` → `rig_key.gd`, `rig_pose.gd`, `rig_spec.gd`.
- `game/presentation/characters/gear/gear_display.gd` → none recorded.
- `game/presentation/characters/gear/rig_armor_glyph.gd` → `void_tokens.gd`, `gear_display.gd`, `rig_glyph.gd`.
- `game/presentation/characters/gear/rig_cape_glyph.gd` → `void_tokens.gd`, `rig_glyph.gd`.
- `game/presentation/characters/gear/rig_foot_glyph.gd` → `void_tokens.gd`, `gear_display.gd`, `rig_glyph.gd`.
- `game/presentation/characters/gear/rig_fx_glyph.gd` → `rig_glyph.gd`.
- `game/presentation/characters/gear/rig_glyph.gd` → `void_tokens.gd`.
- `game/presentation/characters/gear/rig_head_glyph.gd` → `void_tokens.gd`, `rig_glyph.gd`, `rig_spec.gd`.
- `game/presentation/characters/gear/rig_helmet_glyph.gd` → `void_tokens.gd`, `rig_glyph.gd`.
- `game/presentation/characters/gear/rig_limb_glyph.gd` → `rig_glyph.gd`.
- `game/presentation/characters/gear/rig_torso_glyph.gd` → `rig_glyph.gd`, `rig_spec.gd`.
- `game/presentation/characters/gear/rig_trinket_glyph.gd` → `void_tokens.gd`, `gear_display.gd`, `rig_glyph.gd`.
- `game/presentation/characters/gear/rig_weapon_glyph.gd` → `void_tokens.gd`, `gear_display.gd`, `rig_glyph.gd`.
- `game/presentation/characters/gear/v101_w2_weapon_visuals.gd` → `emberguard_gauntlets_atlas.png`, `emberguard_gauntlets_icon.png`, `shadow_dagger_atlas.png`, `shadow_dagger_icon.png`, `w1_weapon_looks.gd`.
- `game/presentation/characters/gear/w1_weapon_looks.gd` → `emberwood_atlas.png`, `emberwood_icon.png`, `sunedge_atlas.png`, `sunedge_icon.png`.
- `game/presentation/characters/live/dagger_contact_cue.gd` → `sim_event.gd`, `v101_w2_trial_weapon_definitions.gd`, `action_def.gd`, `actor_ref.gd`, `v101_w2_weapon_visuals.gd`.
- `game/presentation/characters/live/dagger_motion_track.gd` → none recorded.
- `game/presentation/characters/live/gloves_motion_track.gd` → `emberguard_fists.json`, `motion_library.gd`.
- `game/presentation/characters/live/live_atlas_body.gd` → `fill_and_rim.png`, `manifest.json`, `live_equipment_rig.gd`.
- `game/presentation/characters/live/live_equipment_rig.gd` → `void_tokens.gd`, `gear_display.gd`, `v101_w2_weapon_visuals.gd`, `w1_weapon_looks.gd`, `equipment_rig.gd`.
- `game/presentation/characters/live/live_motion_sampler.gd` → `locked_motion.gd`, `motion_library.gd`.
- `game/presentation/characters/live/live_player_rig.gd` → `sim_event.gd`, `v101_w2_trial_weapon_definitions.gd`, `action_def.gd`, `actor_ref.gd`, `actor_snapshot.gd`, `stickman_rig.gd`, `gear_display.gd`, `v101_w2_weapon_visuals.gd`, `dagger_contact_cue.gd`, `dagger_motion_track.gd`, `gloves_motion_track.gd`, `live_atlas_body.gd`, `live_equipment_rig.gd`, `live_motion_sampler.gd`, `motion_library.gd`.
- `game/presentation/characters/production_lab/character_lab.gd` → `core_rig.gd`, `core_rig.tscn`.
- `game/presentation/characters/production_lab/core_rig.gd` → `core_atlas.webp`, `profile_head.webp`.
- `game/presentation/characters/production_lab/equipment_v08/base_lock_smoke.gd` → `character_lock.json`, `equipment_library.gd`, `motion_rate.gd`, `equipment_rig.gd`.
- `game/presentation/characters/production_lab/equipment_v08/equipment_lab.gd` → `equipment_library.gd`, `equipment_rig.gd`.
- `game/presentation/characters/production_lab/equipment_v08/equipment_library.gd` → `equipment_clips.json`, `motion_rate.gd`, `locked_motion.gd`, `motion_library.gd`.
- `game/presentation/characters/production_lab/equipment_v08/equipment_smoke.gd` → `equipment_lab.tscn`, `equipment_library.gd`, `motion_library.gd`, `equipment_rig.gd`.
- `game/presentation/characters/production_lab/equipment_v08/motion_rate.gd` → none recorded.
- `game/presentation/characters/production_lab/motion_v05/motion_lab.gd` → `core_rig.gd`, `core_rig.tscn`, `motion.gd`, `stickman.gd`.
- `game/presentation/characters/production_lab/motion_v05/smoke_test.gd` → `motion_lab.tscn`, `motion.gd`, `stickman.gd`.
- `game/presentation/characters/production_lab/motion_v07/cast_smoke.gd` → `cast_baseline.json`, `polish_lab.tscn`, `motion_library.gd`, `original_rig.gd`.
- `game/presentation/characters/production_lab/motion_v07/heroic_smoke.gd` → `cast_baseline.json`, `heroic_baseline.json`, `polish_lab.tscn`, `motion_library.gd`, `original_rig.gd`.
- `game/presentation/characters/production_lab/motion_v07/original_lab.gd` → `equipment.gd`, `motion_library.gd`, `original_rig.gd`.
- `game/presentation/characters/production_lab/motion_v07/polish_lab.gd` → `cast_baseline.json`, `motion_library.gd`, `original_rig.gd`.
- `game/presentation/characters/production_lab/motion_v07/polish_smoke.gd` → `polish_baseline.json`, `polish_lab.tscn`, `motion_library.gd`, `original_rig.gd`.
- `game/presentation/characters/production_lab/motion_v07/smoke_test.gd` → `original_lab.tscn`, `motion.gd`, `motion_library.gd`, `original_rig.gd`.
- `game/presentation/characters/production_lab/run_sprite_lab.gd` → `core_rig.gd`, `core_rig.tscn`, `sprite_run.gd`.
- `game/presentation/characters/production_lab/smoke_test.gd` → `character_lab.tscn`, `core_rig.gd`.
- `game/presentation/characters/production_lab/sprite_run.gd` → `weapon_preview.svg`.
- `game/presentation/characters/production_lab/sprite_run_smoke.gd` → `sprite_run.gd`.
- `game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2/gauntlet_art.gd` → none recorded.
- `game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2/gauntlet_lab.gd` → `equipment_library.gd`, `gauntlet_art.gd`, `gauntlet_rig.gd`, `weapon_rig.gd`.
- `game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2/gauntlet_rig.gd` → `gauntlet_art.gd`, `weapon_rig.gd`.
- `game/presentation/characters/production_lab/weapon_silhouette/weapon_lab.gd` → `equipment_library.gd`, `weapon_rig.gd`.
- `game/presentation/characters/production_lab/weapon_silhouette/weapon_rig.gd` → `equipment_rig.gd`.
- `game/presentation/characters/rig/player_rig.gd` → `actor_ref.gd`, `actor_snapshot.gd`, `gear_display.gd`, `rig_armor_glyph.gd`, `rig_cape_glyph.gd`, `rig_foot_glyph.gd`, `rig_fx_glyph.gd`, `rig_helmet_glyph.gd`, `rig_trinket_glyph.gd`, `rig_weapon_glyph.gd`, `mage_rig.tscn`, `rig_nodes.gd`, `rig_spec.gd`, `warrior_rig.tscn`.
- `game/presentation/characters/rig/rig_builder.gd` → `rig_armor_glyph.gd`, `rig_cape_glyph.gd`, `rig_foot_glyph.gd`, `rig_fx_glyph.gd`, `rig_glyph.gd`, `rig_head_glyph.gd`, `rig_helmet_glyph.gd`, `rig_limb_glyph.gd`, `rig_torso_glyph.gd`, `rig_trinket_glyph.gd`, `rig_weapon_glyph.gd`, `player_rig.gd`, `rig_spec.gd`.
- `game/presentation/characters/rig/rig_ik.gd` → `rig_pose.gd`, `rig_nodes.gd`, `rig_spec.gd`.
- `game/presentation/characters/rig/rig_nodes.gd` → `rig_armor_glyph.gd`, `rig_cape_glyph.gd`, `rig_foot_glyph.gd`, `rig_fx_glyph.gd`, `rig_helmet_glyph.gd`, `rig_trinket_glyph.gd`, `rig_weapon_glyph.gd`.
- `game/presentation/characters/rig/rig_spec.gd` → none recorded.
- `game/presentation/characters/runtime/motion/locked_motion.gd` → `lock_overrides.json`, `motion_library.gd`.
- `game/presentation/characters/runtime/motion/motion.gd` → none recorded.
- `game/presentation/characters/runtime/motion/motion_library.gd` → `library.json`, `motion.gd`.
- `game/presentation/characters/runtime/rig/equipment_rig.gd` → `original_rig.gd`.
- `game/presentation/characters/runtime/rig/original_rig.gd` → `stickman.gd`.
- `game/presentation/characters/runtime/rig/stickman.gd` → `motion.gd`.
- `game/presentation/debug/first_combat/first_combat.gd` → `sim_event.gd`, `simulation_clock_adapter.gd`, `step_result.gd`, `arena_view.gd`, `first_combat_run.gd`.
- `game/presentation/debug/first_combat/first_combat_run.gd` → `combat_session.gd`, `conquest_director.gd`, `actor_spawn.gd`, `combatant_snapshot.gd`, `intent_source.gd`, `sim_event.gd`, `simulation_snapshot.gd`, `step_result.gd`, `wave_fixture.gd`, `mage_controller.gd`, `warrior_controller.gd`, `combatant.gd`, `actor_ref.gd`, `validation_result.gd`, `conquest_event.gd`.
- `game/presentation/enemies/enemy_layer.gd` → `void_tokens.gd`, `combatant_snapshot.gd`, `sim_event.gd`, `simulation_snapshot.gd`, `combatant.gd`, `actor_ref.gd`, `enemy_view.gd`.
- `game/presentation/enemies/enemy_view.gd` → `void_tokens.gd`, `actor_ref.gd`, `actor_snapshot.gd`, `enemy_animator.gd`, `enemy_rig.gd`, `brute.tscn`, `grunt.tscn`, `swarmer.tscn`, `warden.tscn`.
- `game/presentation/enemies/rig/def_brute.gd` → `enemy_def.gd`, `enemy_part.gd`, `enemy_rig.gd`.
- `game/presentation/enemies/rig/def_grunt.gd` → `void_tokens.gd`, `enemy_def.gd`, `enemy_part.gd`, `enemy_rig.gd`.
- `game/presentation/enemies/rig/def_swarmer.gd` → `enemy_def.gd`, `enemy_part.gd`, `enemy_rig.gd`.
- `game/presentation/enemies/rig/def_warden.gd` → `void_tokens.gd`, `enemy_def.gd`, `enemy_part.gd`, `enemy_rig.gd`.
- `game/presentation/enemies/rig/enemy_animator.gd` → `enemy_def.gd`, `enemy_rig.gd`.
- `game/presentation/enemies/rig/enemy_def.gd` → `void_tokens.gd`, `enemy_part.gd`, `enemy_rig.gd`.
- `game/presentation/enemies/rig/enemy_part.gd` → `void_tokens.gd`, `enemy_rig.gd`, `grunt_part_atlas.gd`.
- `game/presentation/enemies/rig/enemy_rig.gd` → `enemy_part.gd`.
- `game/presentation/enemies/rig/grunt_part_atlas.gd` → `grunt_part_atlas_manifest.gd`.
- `game/presentation/enemies/rig/grunt_part_atlas_manifest.gd` → none recorded.
- `game/presentation/environment/arena_environment.gd` → `void_tokens.gd`, `environment_canvas.gd`, `environment_layout.gd`, `environment_painter.gd`, `environment_textures.gd`.
- `game/presentation/environment/arena_floor_art.gd` → `arena_environment.gd`.
- `game/presentation/environment/environment_canvas.gd` → none recorded.
- `game/presentation/environment/environment_depth.gd` → `environment_layout.gd`.
- `game/presentation/environment/environment_layout.gd` → `void_tokens.gd`, `environment_depth.gd`.
- `game/presentation/environment/environment_painter.gd` → `void_tokens.gd`, `environment_layout.gd`.
- `game/presentation/environment/environment_textures.gd` → `void_tokens.gd`.
- `game/presentation/environment/preview/environment_preview.gd` → `void_tokens.gd`, `arena_view.gd`, `arena_environment.gd`.
- `game/presentation/fx/fx_effect.gd` → none recorded.
- `game/presentation/fx/fx_layer.gd` → `void_tokens.gd`, `sim_event.gd`, `action_def.gd`, `combat_constants.gd`, `actor_ref.gd`, `player_rig.gd`, `enemy_layer.gd`, `enemy_view.gd`, `fx_effect.gd`, `fx_painter.gd`, `ui_widgets.gd`.
- `game/presentation/fx/fx_painter.gd` → `void_tokens.gd`, `fx_effect.gd`.
- `game/presentation/fx/fx_preview.gd` → `combatant_snapshot.gd`, `sim_event.gd`, `simulation_snapshot.gd`, `combatant.gd`, `actor_ref.gd`, `actor_snapshot.gd`, `arena_view.gd`, `fx_layer.gd`.
- `game/presentation/hud/combat_hud.gd` → `void_tokens.gd`, `progress_track.gd`, `class_picker.gd`, `class_preview.gd`, `ui_widgets.gd`.
- `game/presentation/hud/progress_track.gd` → `void_tokens.gd`.
- `game/presentation/mvp/mvp_main.gd` → `void_theme.tres`, `void_tokens.gd`, `mvp_game.gd`, `v101_loadout_transaction.gd`, `v101_profile_runtime.gd`, `v101_w2_playtest_policy.gd`, `v101_w2_reward_composer.gd`, `sim_event.gd`, `simulation_snapshot.gd`, `arena_definition.gd`, `validation_result.gd`, `equipment.gd`, `v101_profile_items.gd`, `profile_save_store.gd`, `save_load_result.gd`, `save_result.gd`, `v101_profile_save_codec.gd`, `desktop_input_adapter.gd`, `arena_view.gd`, `audio_director.gd`, `combat_presentation_bridge.gd`, `combat_hud.gd`, `v101_rank_profession_confirmation.gd`, `v101_rank_progression_menu.gd`, `v101_live_weapon_skill_projection.gd`, `v101_weapon_skill_panel.gd`, `v101_weapon_skill_panel.tscn`, `v101_weapon_skill_panel_model.gd`, `inventory_screen.gd`, `menu_backdrop.gd`, `menu_screen.gd`, `playtest_performance_sampler.gd`, `playtest_projectile_trace.gd`, `ui_widgets.gd`.
- `game/presentation/mvp/rank_progression/v101_rank_profession_confirmation.gd` → `v101_item_template.gd`, `v101_rank_progression_menu.gd`, `ui_widgets.gd`.
- `game/presentation/mvp/rank_progression/v101_rank_progression_menu.gd` → `v101_item_template.gd`, `validation_result.gd`, `v101_rank_progression_status.tscn`, `v101_rank_progression_status_model.gd`, `ui_widgets.gd`.
- `game/presentation/mvp/rank_progression/v101_rank_progression_status.gd` → `v101_rank_progression_status_model.gd`.
- `game/presentation/mvp/rank_progression/v101_rank_progression_status_model.gd` → `v101_item_template.gd`, `validation_result.gd`, `attribute_allocation.gd`, `progression_record.gd`.
- `game/presentation/mvp/skills/v101_live_weapon_skill_projection.gd` → `v101_w2_playtest_policy.gd`, `v101_w2_base_weapon_content.gd`, `v101_item_template.gd`, `validation_result.gd`, `attribute_allocation.gd`, `stat_registry.gd`, `save_wire_numbers.gd`, `v101_weapon_skill_panel_model.gd`.
- `game/presentation/mvp/skills/v101_weapon_skill_panel.gd` → `v101_weapon_skill_panel_model.gd`.
- `game/presentation/mvp/skills/v101_weapon_skill_panel_model.gd` → `v101_item_template.gd`, `action_timing.gd`, `validation_result.gd`.
- `game/presentation/screens/classes/class_picker.gd` → `void_tokens.gd`, `v101_item_template.gd`, `gear_display.gd`, `v101_w2_weapon_visuals.gd`, `class_preview.gd`, `ui_widgets.gd`.
- `game/presentation/screens/inventory/inventory_screen.gd` → `void_tokens.gd`, `v101_profile_items.gd`, `stat_registry.gd`, `gear_display.gd`, `gear_icon.gd`, `ui_widgets.gd`.
- `game/presentation/screens/menu/menu_backdrop.gd` → `void_tokens.gd`, `ui_glow.gd`.
- `game/presentation/screens/menu/menu_screen.gd` → `void_tokens.gd`, `v101_rank_progression_menu.gd`, `class_picker.gd`, `area_picker.gd`, `ui_glow.gd`, `ui_widgets.gd`.
- `game/presentation/screens/preview/class_preview.gd` → `actor_ref.gd`, `live_player_rig.gd`, `player_rig.gd`.
- `game/presentation/screens/world/area_art.gd` → `void_tokens.gd`, `ui_glow.gd`.
- `game/presentation/screens/world/area_picker.gd` → `void_tokens.gd`, `area_art.gd`, `ui_widgets.gd`.
- `game/presentation/telemetry/playtest_performance_sampler.gd` → `simulation_clock_adapter.gd`, `arena_view.gd`.
- `game/presentation/telemetry/playtest_projectile_trace.gd` → `sim_event.gd`, `action_def.gd`, `action_delivery.gd`.
- `game/presentation/ui/inventory/gear_icon.gd` → `v101_w2_trial_weapon_definitions.gd`, `v101_item_template.gd`, `gear_display.gd`, `v101_w2_weapon_visuals.gd`, `w1_weapon_looks.gd`.
- `game/presentation/ui/shared/ui_glow.gd` → none recorded.
- `game/presentation/ui/shared/ui_widgets.gd` → `void_tokens.gd`, `inventory.gd`, `v101_profile_items.gd`, `progression_record.gd`.

</details>

### The remaining 1,717 tracked paths

These are **not** represented as individual semantic production-script reviews. Categories below are mutually exclusive. Named scenes loaded, scope-controlled evidence and verified JUnit tests have stronger evidence than simple enumeration. UID/import sidecars, media and archived logs are not gameplay scripts. The Godot dependency is external rather than 259 extra tracked production files.


| Category | Count | Depth / outstanding limit |
|---|---|---|
| reference/history/evidence | 851 | References selected by audited feature and revision; all inventory only except named reviewed source documents/receipts. No mass re-view of historical video. |
| testing code or fixture | 202 | Off-manifest test/fixture/UID/metadata or helper inventory. No whole-suite fresh reach implied. |
| generated import/UID metadata | 161 | Import or UID metadata; clean import sidecars compared in scratch. |
| testing code | 140 | Manifest registration, individual case identity and actual existing exact JUnit matched; selected cases semantically/re-executed and listed above. |
| development/editor tooling | 111 | Entrypoints inventory plus focused reading of audit-relevant tool interfaces. Not every helper script was personally executed. |
| generated metadata | 110 | UID identity recorded; not first-party behavior. |
| production resource | 95 | Resource identity, literal reach or registration checked; scenes/native resources loaded. No claim of rendered pixels for all assets. |
| config/specification/toolchain | 31 | Selected contract/config/tooling review; manifests and pins checked against evidence. |
| historical/editor material | 13 | Document scope/ignore markers; no gameplay execution. |
| configuration or repository metadata | 3 | Tracked root metadata inspected for scope. |


The full reproducible source-of-truth is the [immutable tree](https://github.com/rua-den/void-rebirth/tree/c5d607a93b5107b9cbc57f68806433d3d6399726). Reach and line counting used its exact tracking list: git ls-files -z, not filesystem globs. For a **complete per-path index** of non-script entries, grouped by directory and handling depth, expand the following. Basenames are literal tracked names; no file contents or historical raw logs have been included.


<details><summary>1,717 non-game-script inventory entries (directory → tracked basenames)</summary>


**.** · config/specification/toolchain (4): `AGENTS.md`, `README.md`, `export_presets.cfg`, `project.godot`.


**.** · configuration or repository metadata (3): `.gitattributes`, `.gitignore`, `CLAUDE.md`.


**.agents** · development/editor tooling (1): `.gdignore`.


**.agents/skills/develop** · development/editor tooling (1): `SKILL.md`.


**.agents/skills/orchestrate** · development/editor tooling (1): `SKILL.md`.


**.agents/skills/review** · development/editor tooling (1): `SKILL.md`.


**.agents/skills/verify** · development/editor tooling (1): `SKILL.md`.


**.agents/skills/void-production-art** · development/editor tooling (1): `SKILL.md`.


**.claude** · development/editor tooling (1): `.gdignore`.


**.claude/agents** · development/editor tooling (5): `advisor.md`, `artist.md`, `developer.md`, `reviewer.md`, `tester.md`.


**.claude/skills/develop** · development/editor tooling (1): `SKILL.md`.


**.claude/skills/develop/agents** · development/editor tooling (1): `openai.yaml`.


**.claude/skills/develop/references** · development/editor tooling (1): `workflow.md`.


**.claude/skills/draw-asset** · development/editor tooling (1): `SKILL.md`.


**.claude/skills/draw-asset/references** · development/editor tooling (1): `style-guide.md`.


**.claude/skills/draw-asset/scripts** · development/editor tooling (1): `render_preview.gd`.


**.claude/skills/orchestrate** · development/editor tooling (1): `SKILL.md`.


**.claude/skills/orchestrate/agents** · development/editor tooling (1): `openai.yaml`.


**.claude/skills/orchestrate/references** · development/editor tooling (4): `assignment-template.md`, `integration-checklist.md`, `workflow.md`, `worktrees.md`.


**.claude/skills/orchestrate/scripts** · development/editor tooling (1): `worktree.py`.


**.claude/skills/review** · development/editor tooling (1): `SKILL.md`.


**.claude/skills/review/agents** · development/editor tooling (1): `openai.yaml`.


**.claude/skills/review/references** · development/editor tooling (1): `workflow.md`.


**.claude/skills/verify** · development/editor tooling (1): `SKILL.md`.


**.claude/skills/verify/agents** · development/editor tooling (1): `openai.yaml`.


**.claude/skills/verify/references** · development/editor tooling (1): `workflow.md`.


**.claude/skills/void-production-art** · development/editor tooling (1): `SKILL.md`.


**.claude/skills/void-production-art/agents** · development/editor tooling (1): `openai.yaml`.


**.claude/skills/void-production-art/assets** · development/editor tooling (1): `icon.svg`.


**.claude/skills/void-production-art/references** · development/editor tooling (7): `acceptance.md`, `asset-contract.md`, `delivery.md`, `handoff.example.json`, `registration.example.json`, `visual-style.md`, `weapon-registration.md`.


**.claude/skills/void-production-art/scripts** · development/editor tooling (6): `check_weapon_lock.py`, `pack_asset.py`, `test_handoff.py`, `validate_handoff.py`, `validate_layout.py`, `zip_handoff.py`.


**.github/workflows** · config/specification/toolchain (1): `bootstrap.yml`.


**assets/audio** · production resource (2): `ASSET.md`, `analyze_wavs.py`.


**assets/branding** · generated import/UID metadata (1): `kane.png.import`.


**assets/branding** · production resource (2): `kane.ico`, `kane.png`.


**assets/characters/equipment/w1_r02** · generated import/UID metadata (4): `emberwood_atlas.png.import`, `emberwood_icon.png.import`, `sunedge_atlas.png.import`, `sunedge_icon.png.import`.


**assets/characters/equipment/w1_r02** · production resource (4): `emberwood_atlas.png`, `emberwood_icon.png`, `sunedge_atlas.png`, `sunedge_icon.png`.


**assets/characters/equipment/w2_r01** · production resource (4): `emberguard_gauntlets_atlas.png`, `emberguard_gauntlets_icon.png`, `shadow_dagger_atlas.png`, `shadow_dagger_icon.png`.


**assets/characters/grunt_part_atlas** · generated import/UID metadata (1): `grunt_parts.png.import`.


**assets/characters/grunt_part_atlas** · production resource (2): `grunt_parts.png`, `manifest.tres`.


**assets/characters/mage** · generated import/UID metadata (7): `mage_cast_00.svg.import`, `mage_cast_01.svg.import`, `mage_cast_02.svg.import`, `mage_death_00.svg.import`, `mage_hurt_00.svg.import`, `mage_idle_00.svg.import`, `mage_idle_01.svg.import`.


**assets/characters/mage** · production resource (8): `ASSET.md`, `mage_cast_00.svg`, `mage_cast_01.svg`, `mage_cast_02.svg`, `mage_death_00.svg`, `mage_hurt_00.svg`, `mage_idle_00.svg`, `mage_idle_01.svg`.


**assets/characters/production_core** · generated import/UID metadata (2): `core_atlas.webp.import`, `profile_head.webp.import`.


**assets/characters/production_core** · production resource (5): `ASSET.md`, `core_atlas.webp`, `core_layout.json`, `core_motion.json`, `profile_head.webp`.


**assets/characters/production_core/run_v04** · generated import/UID metadata (1): `weapon_preview.svg.import`.


**assets/characters/production_core/run_v04** · production resource (3): `README.md`, `run_manifest.json`, `weapon_preview.svg`.


**assets/characters/rig** · generated import/UID metadata (2): `mage.png.import`, `warrior.png.import`.


**assets/characters/rig** · production resource (3): `ASSET.md`, `mage.png`, `warrior.png`.


**assets/characters/warrior** · generated import/UID metadata (7): `warrior_attack_00.svg.import`, `warrior_attack_01.svg.import`, `warrior_attack_02.svg.import`, `warrior_death_00.svg.import`, `warrior_hurt_00.svg.import`, `warrior_idle_00.svg.import`, `warrior_idle_01.svg.import`.


**assets/characters/warrior** · production resource (8): `ASSET.md`, `warrior_attack_00.svg`, `warrior_attack_01.svg`, `warrior_attack_02.svg`, `warrior_death_00.svg`, `warrior_hurt_00.svg`, `warrior_idle_00.svg`, `warrior_idle_01.svg`.


**assets/characters/warrior_body_atlas** · generated import/UID metadata (1): `fill_and_rim.png.import`.


**assets/characters/warrior_body_atlas** · production resource (2): `fill_and_rim.png`, `manifest.json`.


**assets/fx** · generated import/UID metadata (3): `hit_flash.svg.import`, `level_up.svg.import`, `loot_drop.svg.import`.


**assets/fx** · production resource (4): `ASSET.md`, `hit_flash.svg`, `level_up.svg`, `loot_drop.svg`.


**assets/tiles/environment** · production resource (1): `ASSET.md`.


**assets/ui/icons** · generated import/UID metadata (14): `icon_bag.svg.import`, `icon_chest.svg.import`, `icon_discard.svg.import`, `icon_equip.svg.import`, `icon_exp.svg.import`, `icon_hp.svg.import`, `icon_leave.svg.import`, `icon_lock.svg.import`, `icon_pause.svg.import`, `icon_play.svg.import`, `icon_retry.svg.import`, `icon_speed.svg.import`, `icon_staff.svg.import`, `icon_sword.svg.import`.


**assets/ui/icons** · production resource (15): `ASSET.md`, `icon_bag.svg`, `icon_chest.svg`, `icon_discard.svg`, `icon_equip.svg`, `icon_exp.svg`, `icon_hp.svg`, `icon_leave.svg`, `icon_lock.svg`, `icon_pause.svg`, `icon_play.svg`, `icon_retry.svg`, `icon_speed.svg`, `icon_staff.svg`, `icon_sword.svg`.


**assets/ui/theme** · generated import/UID metadata (1): `void_tokens.gd.uid`.


**assets/ui/theme** · production resource (1): `void_theme.tres`.


**docs** · config/specification/toolchain (4): `ARCHITECTURE.md`, `MVP_ACCEPTANCE.md`, `REVIEW_HANDOFF.md`, `ROADMAP.md`.


**docs** · reference/history/evidence (8): `.gdignore`, `DECISIONS.md`, `FEATURE_BREAKDOWN.md`, `GAME_DESIGN.md`, `INDEPENDENT_REVIEW.md`, `PHASE00_EXECUTION.md`, `REVIEW_REPORT.md`, `VISUAL_UX_OVERHAUL.md`.


**docs/architecture** · reference/history/evidence (2): `V1_FOUNDATION_REVIEW.md`, `V1_MERGE_HANDOFF.md`.


**docs/contracts** · reference/history/evidence (1): `F01-core-v0.md`.


**docs/decisions** · reference/history/evidence (1): `DELEGATED-2026-12-13.md`.


**docs/features** · config/specification/toolchain (1): `INDEX.md`.


**docs/features** · reference/history/evidence (17): `F00-bootstrap.md`, `F01-content-contracts.md`, `F02-combat-health.md`, `F03-targeting-movement.md`, `F04-arena-spawn.md`, `F05-warrior-idle.md`, `F06-mage-idle.md`, `F07-conquest-waves.md`, `F08-world-selection.md`, `F09-endless-farm.md`, `F10-loot-inventory.md`, `F11-equipment.md`, `F12-exp-leveling.md`, `F13-persistence.md`, `F14-hud-selection.md`, `F15-vertical-slice.md`, `F16-balance-performance.md`.


**docs/maintenance** · config/specification/toolchain (7): `BRANCH_AUDIT.md`, `BRANCH_INVENTORY.csv`, `CLEANUP_LOG.md`, `FINAL_STATUS.md`, `INTEGRATION_MATRIX.md`, `RECOVERY_GUIDE.md`, `VALIDATION_REPORT.md`.


**docs/playtests** · reference/history/evidence (4): `.gitignore`, `README.md`, `Recording 2026-12-16 215625.mp4`, `latest.log`.


**docs/v1.0.1** · config/specification/toolchain (7): `ASSET_ANIMATION_LOCK.md`, `DATA_CONTRACT_LOCK.md`, `DECISIONS.md`, `MASTER_SPEC.md`, `REUSE_ARCHITECTURE_LOCK.md`, `W1_PACKET.md`, `W2_ORGANIC_XP_PACING.md`.


**docs/v1.0.1** · reference/history/evidence (7): `EQUIPMENT_PLAN.md`, `IMPLEMENTATION_PLAN.md`, `REVIEW.md`, `SKILL_HANDOFF.md`, `VISUAL_PIPELINE.md`, `W0_REVIEW.md`, `W1_EXECUTION.md`.


**docs/v1.0.1/contracts** · reference/history/evidence (2): `LOCK_V1.json`, `W1_FIXTURE.json`.


**docs/v1.0.1/reviews** · reference/history/evidence (3): `PR2_FIX_F01_F03.md`, `PR2_REVIEW_811af363.md`, `PR2_REVIEW_e1235ccb.md`.


**docs/v1.0.1/reviews/e1235ccb** · reference/history/evidence (1): `void_w1_regression_probe.gd`.


**docs/verification** · reference/history/evidence (7): `D08-candidate-tuning.md`, `DEMO1-F12.md`, `F00-bootstrap.md`, `F00-evidence.json`, `F01-content-contracts.md`, `F02-F03-first-combat-core.md`, `F04-F06-arena-controllers.md`.


**docs/verification/F00-windows** · reference/history/evidence (3): `engine-version.log`, `rendered-smoke.log`, `result.json`.


**docs/visual** · reference/history/evidence (12): `CHARACTER_BASE_LOCK.md`, `EXECUTION_PLAN.md`, `MILO_HANDOFF.md`, `MOTION_SPEED_CONTRACT.md`, `PRESENTATION_BRIDGE.md`, `PRODUCTION_ART_V2_ROADMAP.md`, `PRODUCTION_CHARACTER_LAB.md`, `REFACTOR_PLAN.md`, `REFACTOR_SELF_REVIEW.md`, `REVIEW_REPORT.md`, `SCALABLE_2D_ART_PIPELINE.md`, `SOL_V1_HANDOFF.md`.


**docs/visual/art-bible** · reference/history/evidence (1): `ART_BIBLE.md`.


**docs/visual/art_candidates/archer_t1_bronze_bow_woodcrest/r01** · reference/history/evidence (13): `PROVENANCE.md`, `README.md`, `SHA256SUMS.txt`, `VALIDATION_REPORT.md`, `atlas.png`, `handoff.json`, `icon.png`, `manifest.json`, `preview.png`, `prompt.md`, `registration.json`, `source_registration.json`, `validation.json`.


**docs/visual/art_candidates/archer_t1_bronze_bow_woodcrest/r01/sprites** · reference/history/evidence (1): `bow.png`.


**docs/visual/art_candidates/archer_t1_bronze_bow_woodcrest/r02** · reference/history/evidence (13): `PROVENANCE.md`, `README.md`, `SHA256SUMS.txt`, `VALIDATION_REPORT.md`, `atlas.png`, `handoff.json`, `icon.png`, `manifest.json`, `preview.png`, `prompt.md`, `registration.json`, `source_registration.json`, `validation.json`.


**docs/visual/art_candidates/archer_t1_bronze_bow_woodcrest/r02/sprites** · reference/history/evidence (1): `bow.png`.


**docs/visual/art_candidates/assassin_t1_bronze_shadow_dagger/r01** · reference/history/evidence (13): `PROVENANCE.md`, `README.md`, `SHA256SUMS.txt`, `VALIDATION_REPORT.md`, `atlas.png`, `handoff.json`, `icon.png`, `manifest.json`, `preview.png`, `prompt.md`, `registration.json`, `source_registration.json`, `validation.json`.


**docs/visual/art_candidates/assassin_t1_bronze_shadow_dagger/r01/sprites** · reference/history/evidence (1): `dagger.png`.


**docs/visual/art_candidates/assassin_t1_bronze_shadow_dagger/r02** · reference/history/evidence (13): `PROVENANCE.md`, `README.md`, `SHA256SUMS.txt`, `VALIDATION_REPORT.md`, `atlas.png`, `handoff.json`, `icon.png`, `manifest.json`, `preview.png`, `prompt.md`, `registration.json`, `source_registration.json`, `validation.json`.


**docs/visual/art_candidates/assassin_t1_bronze_shadow_dagger/r02/sprites** · reference/history/evidence (1): `dagger.png`.


**docs/visual/art_candidates/brawler_t1_bronze_gauntlets_emberguard/r01** · reference/history/evidence (13): `PROVENANCE.md`, `README.md`, `SHA256SUMS.txt`, `VALIDATION_REPORT.md`, `atlas.png`, `handoff.json`, `icon.png`, `manifest.json`, `preview.png`, `prompt.md`, `registration.json`, `source_registration.json`, `validation.json`.


**docs/visual/art_candidates/brawler_t1_bronze_gauntlets_emberguard/r01/sprites** · reference/history/evidence (2): `glove_l.png`, `glove_r.png`.


**docs/visual/art_candidates/brawler_t1_bronze_gauntlets_emberguard/r02** · reference/history/evidence (13): `PROVENANCE.md`, `README.md`, `SHA256SUMS.txt`, `VALIDATION_REPORT.md`, `atlas.png`, `handoff.json`, `icon.png`, `manifest.json`, `preview.png`, `prompt.md`, `registration.json`, `source_registration.json`, `validation.json`.


**docs/visual/art_candidates/brawler_t1_bronze_gauntlets_emberguard/r02/sprites** · reference/history/evidence (2): `glove_l.png`, `glove_r.png`.


**docs/visual/art_candidates/warrior_t1_bronze_sword_sunedge/r01** · reference/history/evidence (13): `PROVENANCE.md`, `README.md`, `SHA256SUMS.txt`, `VALIDATION_REPORT.md`, `atlas.png`, `handoff.json`, `icon.png`, `manifest.json`, `preview.png`, `prompt.md`, `registration.json`, `source_registration.json`, `validation.json`.


**docs/visual/art_candidates/warrior_t1_bronze_sword_sunedge/r01/sprites** · reference/history/evidence (1): `sword.png`.


**docs/visual/art_candidates/warrior_t1_bronze_sword_sunedge/r02** · reference/history/evidence (13): `PROVENANCE.md`, `README.md`, `SHA256SUMS.txt`, `VALIDATION_REPORT.md`, `atlas.png`, `handoff.json`, `icon.png`, `manifest.json`, `preview.png`, `prompt.md`, `registration.json`, `source_registration.json`, `validation.json`.


**docs/visual/art_candidates/warrior_t1_bronze_sword_sunedge/r02/sprites** · reference/history/evidence (1): `sword.png`.


**docs/visual/art_candidates/wizard_t1_wand_emberwood/r01** · reference/history/evidence (13): `PROVENANCE.md`, `README.md`, `SHA256SUMS.txt`, `VALIDATION_REPORT.md`, `atlas.png`, `handoff.json`, `icon.png`, `manifest.json`, `preview.png`, `prompt.md`, `registration.json`, `source_registration.json`, `validation.json`.


**docs/visual/art_candidates/wizard_t1_wand_emberwood/r01/sprites** · reference/history/evidence (1): `wand.png`.


**docs/visual/art_candidates/wizard_t1_wand_emberwood/r02** · reference/history/evidence (13): `PROVENANCE.md`, `README.md`, `SHA256SUMS.txt`, `VALIDATION_REPORT.md`, `atlas.png`, `handoff.json`, `icon.png`, `manifest.json`, `preview.png`, `prompt.md`, `registration.json`, `source_registration.json`, `validation.json`.


**docs/visual/art_candidates/wizard_t1_wand_emberwood/r02/sprites** · reference/history/evidence (1): `wand.png`.


**docs/visual/concept-v1** · reference/history/evidence (5): `MVP_ART_SPEC.md`, `README.md`, `SHA256SUMS`, `import_references.py`, `manifest.json`.


**docs/visual/core-reference-v1** · reference/history/evidence (7): `.gdignore`, `README.md`, `SHA256SUMS`, `action-poses.webp`, `concept-overview.webp`, `front.webp`, `manifest.json`.


**docs/visual/evolution** · reference/history/evidence (1): `EVOLUTION_DESIGN.md`.


**docs/visual/features** · reference/history/evidence (16): `V00-art-direction.md`, `V01-player-rig.md`, `V02-gear-layers.md`, `V03-player-animation.md`, `V04-enemy-visuals.md`, `V05-arena-environment.md`, `V06-main-menu.md`, `V07-class-selection.md`, `V08-combat-hud.md`, `V09-combat-feedback.md`, `V10-inventory-equipment.md`, `V11-world-map.md`, `V12-smith-design.md`, `V13-evolution-design.md`, `V14-audio-game-feel.md`, `V15-integration.md`.


**docs/visual/references** · reference/history/evidence (1): `README.md`.


**docs/visual/reviews/atlas-runtime-rc** · reference/history/evidence (4): `CHARACTER_RENDERING_DECISION.md`, `README.md`, `REVIEW.md`, `farm-metrics.json`.


**docs/visual/reviews/character-lab-4433509** · reference/history/evidence (5): `REVIEW.md`, `VOID-Core-Lab-4433509-frames.jpg`, `VOID-Core-Lab-4433509.mp4`, `critical-inspection.jpg`, `execution.txt`.


**docs/visual/reviews/character-lab-v02** · reference/history/evidence (13): `CANDIDATE.md`, `DEFECTS.md`, `REVIEW.md`, `TEST_RESULTS.md`, `V01-vs-V02.jpg`, `V02-full.mp4`, `V02-joint-closeups.jpg`, `V02-keyframes.jpg`, `V02-slow.mp4`, `V03_RECOMMENDATION.md`, `execution.txt`, `graphical_audit.gd.txt`, `independent_geometry.py.txt`.


**docs/visual/reviews/equipment-v08** · reference/history/evidence (9): `CANDIDATE.md`, `EXECUTION.txt`, `INDEPENDENT_REVIEW.md`, `LOADOUT_PREVIEW.md`, `OFFLINE_EQUIPMENT_GEOMETRY.json`, `OFFLINE_TRIAL_GEOMETRY.json`, `OWNER_REVIEW.md`, `index.html`, `manifest.json`.


**docs/visual/reviews/equipment-v08/loadouts** · reference/history/evidence (5): `brawler.mp4`, `guardian.mp4`, `mage.mp4`, `ranger.mp4`, `warrior.mp4`.


**docs/visual/reviews/equipment-v08/sheets** · reference/history/evidence (48): `block.jpg`, `bow_ready.jpg`, `bow_shot.jpg`, `cast.jpg`, `cast_release.jpg`, `channel.jpg`, `combat_idle.jpg`, `combo_3.jpg`, `crouch.jpg`, `dash.jpg`, `dead_hold.jpg`, `death.jpg`, `dodge.jpg`, `fall.jpg`, `fist_punch.jpg`, `fists_ready.jpg`, `get_up.jpg`, `group-action-drills.jpg`, `group-equipment-trials.jpg`, `group-lifecycle.jpg`, `group-locomotion.jpg`, `group-mage.jpg`, `group-reaction.jpg`, `group-warrior.jpg`, `guard.jpg`, `heavy_slash.jpg`, `hit.jpg`, `idle.jpg`, `jump.jpg`, `knockdown.jpg`, `land.jpg`, `mage_drill.jpg`, `mage_idle.jpg`, `run.jpg`, `run_start.jpg`, `run_stop.jpg`, `shield_bash.jpg`, `shield_ready.jpg`, `slash_1.jpg`, `slash_2.jpg`, `slash_3.jpg`, `spawn.jpg`, `sprint.jpg`, `stagger.jpg`, `thrust.jpg`, `victory.jpg`, `walk.jpg`, `warrior_drill.jpg`.


**docs/visual/reviews/equipment-v08/sheets/diagnostic** · reference/history/evidence (9): `bow_shot.jpg`, `cast_release.jpg`, `combo_3.jpg`, `fist_punch.jpg`, `heavy_slash.jpg`, `mage_drill.jpg`, `shield_bash.jpg`, `slash_3.jpg`, `warrior_drill.jpg`.


**docs/visual/reviews/equipment-v08/sheets/loadouts** · reference/history/evidence (5): `brawler.jpg`, `guardian.jpg`, `mage.jpg`, `ranger.jpg`, `warrior.jpg`.


**docs/visual/reviews/equipment-v08/sheets/matrix** · reference/history/evidence (11): `armor-same-phase.jpg`, `auto-1.jpg`, `auto-2.jpg`, `auto-3.jpg`, `bow.jpg`, `gauntlets.jpg`, `none.jpg`, `staff.jpg`, `sword.jpg`, `sword_shield.jpg`, `targeted-native.jpg`.


**docs/visual/reviews/equipment-v08/videos** · reference/history/evidence (41): `block.mp4`, `bow_ready.mp4`, `bow_shot.mp4`, `cast.mp4`, `cast_release.mp4`, `channel.mp4`, `combat_idle.mp4`, `combo_3.mp4`, `crouch.mp4`, `dash.mp4`, `dead_hold.mp4`, `death.mp4`, `dodge.mp4`, `fall.mp4`, `fist_punch.mp4`, `fists_ready.mp4`, `get_up.mp4`, `guard.mp4`, `heavy_slash.mp4`, `hit.mp4`, `idle.mp4`, `jump.mp4`, `knockdown.mp4`, `land.mp4`, `mage_drill.mp4`, `mage_idle.mp4`, `run.mp4`, `run_start.mp4`, `run_stop.mp4`, `shield_bash.mp4`, `shield_ready.mp4`, `slash_1.mp4`, `slash_2.mp4`, `slash_3.mp4`, `spawn.mp4`, `sprint.mp4`, `stagger.mp4`, `thrust.mp4`, `victory.mp4`, `walk.mp4`, `warrior_drill.mp4`.


**docs/visual/reviews/equipment-v081** · reference/history/evidence (8): `CANDIDATE.md`, `EXECUTION.txt`, `INDEPENDENT_REVIEW.md`, `OFFLINE_LOCK_MATRIX.json`, `OFFLINE_MOTION.json`, `OWNER_REVIEW.md`, `index.html`, `manifest.json`.


**docs/visual/reviews/equipment-v081/comparisons** · reference/history/evidence (5): `cast_release-AB.mp4`, `combo_3-AB.mp4`, `heavy_slash-AB.mp4`, `mage_drill-AB.mp4`, `warrior_drill-AB.mp4`.


**docs/visual/reviews/equipment-v081/loadouts** · reference/history/evidence (5): `brawler.mp4`, `guardian.mp4`, `mage.mp4`, `ranger.mp4`, `warrior.mp4`.


**docs/visual/reviews/equipment-v081/merged-weapons** · reference/history/evidence (5): `EXECUTION.txt`, `INDEPENDENT_REVIEW.md`, `MANIFEST.json`, `RECAPTURE.md`, `RECAPTURE_SHA256.json`.


**docs/visual/reviews/equipment-v081/merged-weapons/evidence** · reference/history/evidence (15): `base-to-merged.txt`, `bootstrap-summary.json`, `bow_draw_R.png`, `gauntlet-trace.json`, `gauntlet_body_L.png`, `gauntlet_windup_dark_R.png`, `keyframes.jpg`, `merged-to-branch.txt`, `native-probe-alternate.gd.txt`, `native-probe.gd.txt`, `overview.jpg`, `palette-count.json`, `scythe_pommel_R.png`, `weapon-trace.json`, `weapon_body_L.png`.


**docs/visual/reviews/equipment-v081/merged-weapons/video** · reference/history/evidence (8): `gauntlet_L_025x.mp4`, `gauntlet_L_1x.mp4`, `gauntlet_R_025x.mp4`, `gauntlet_R_1x.mp4`, `weapon_motion_L_025x.mp4`, `weapon_motion_L_1x.mp4`, `weapon_motion_R_025x.mp4`, `weapon_motion_R_1x.mp4`.


**docs/visual/reviews/equipment-v081/sheets** · reference/history/evidence (54): `block.jpg`, `bow_ready.jpg`, `bow_shot.jpg`, `cast.jpg`, `cast_release.jpg`, `channel.jpg`, `combat_idle.jpg`, `combo_3.jpg`, `crouch.jpg`, `dash.jpg`, `dead_hold.jpg`, `death.jpg`, `dodge.jpg`, `fall.jpg`, `fist_punch.jpg`, `fists_ready.jpg`, `foot-contact-native.jpg`, `get_up.jpg`, `group-action-drills.jpg`, `group-equipment-trials.jpg`, `group-lifecycle.jpg`, `group-locomotion.jpg`, `group-mage.jpg`, `group-reaction.jpg`, `group-warrior.jpg`, `guard.jpg`, `heavy_slash.jpg`, `hit.jpg`, `idle-left-bare-0.000.png`, `idle-right-armor-0.000.png`, `idle-right-bare-0.000.png`, `idle.jpg`, `jump.jpg`, `knockdown.jpg`, `land.jpg`, `mage_drill.jpg`, `mage_idle.jpg`, `palette-and-bare-feet.jpg`, `run-loop-native.jpg`, `run.jpg`, `run_start.jpg`, `run_stop.jpg`, `shield_bash.jpg`, `shield_ready.jpg`, `slash_1.jpg`, `slash_2.jpg`, `slash_3.jpg`, `spawn.jpg`, `sprint.jpg`, `stagger.jpg`, `thrust.jpg`, `victory.jpg`, `walk.jpg`, `warrior_drill.jpg`.


**docs/visual/reviews/equipment-v081/sheets/diagnostic** · reference/history/evidence (9): `bow_shot.jpg`, `cast_release.jpg`, `combo_3.jpg`, `fist_punch.jpg`, `heavy_slash.jpg`, `mage_drill.jpg`, `shield_bash.jpg`, `slash_3.jpg`, `warrior_drill.jpg`.


**docs/visual/reviews/equipment-v081/sheets/loadouts** · reference/history/evidence (5): `brawler.jpg`, `guardian.jpg`, `mage.jpg`, `ranger.jpg`, `warrior.jpg`.


**docs/visual/reviews/equipment-v081/sheets/matrix** · reference/history/evidence (12): `armor-same-phase.jpg`, `auto-1.jpg`, `auto-2.jpg`, `auto-3.jpg`, `bow.jpg`, `combo-third-sweep-native.jpg`, `gauntlets.jpg`, `none.jpg`, `prior-current-key-poses.jpg`, `staff.jpg`, `sword.jpg`, `sword_shield.jpg`.


**docs/visual/reviews/equipment-v081/videos** · reference/history/evidence (41): `block.mp4`, `bow_ready.mp4`, `bow_shot.mp4`, `cast.mp4`, `cast_release.mp4`, `channel.mp4`, `combat_idle.mp4`, `combo_3.mp4`, `crouch.mp4`, `dash.mp4`, `dead_hold.mp4`, `death.mp4`, `dodge.mp4`, `fall.mp4`, `fist_punch.mp4`, `fists_ready.mp4`, `get_up.mp4`, `guard.mp4`, `heavy_slash.mp4`, `hit.mp4`, `idle.mp4`, `jump.mp4`, `knockdown.mp4`, `land.mp4`, `mage_drill.mp4`, `mage_idle.mp4`, `run.mp4`, `run_start.mp4`, `run_stop.mp4`, `shield_bash.mp4`, `shield_ready.mp4`, `slash_1.mp4`, `slash_2.mp4`, `slash_3.mp4`, `spawn.mp4`, `sprint.mp4`, `stagger.mp4`, `thrust.mp4`, `victory.mp4`, `walk.mp4`, `warrior_drill.mp4`.


**docs/visual/reviews/external-motion-v06** · reference/history/evidence (4): `CANDIDATE.md`, `OFFLINE_RESULTS.json`, `REVIEW.md`, `execution.txt`.


**docs/visual/reviews/external-motion-v061** · reference/history/evidence (1): `CANDIDATE.md`.


**docs/visual/reviews/gauntlet-v2** · reference/history/evidence (18): `REVIEW.md`, `SHA256SUMS.txt`, `body_only_left_dark.png`, `gauntlet_v2_025x.mp4`, `gauntlet_v2_1x.mp4`, `gauntlet_v2_dark_left.png`, `gauntlet_v2_dark_right.png`, `gauntlet_v2_punch_left.png`, `gauntlet_v2_punch_right.png`, `gauntlet_v2_ready_left.png`, `gauntlet_v2_ready_right.png`, `index.html`, `occlusion_peak_right.png`, `punch_left_dark_heat_off.png`, `punch_left_light_heat_off.png`, `punch_right_dark_heat_off.png`, `punch_right_light_heat_off.png`, `test-evidence.txt`.


**docs/visual/reviews/gauntlet-v2/evidence** · reference/history/evidence (7): `bootstrap-summary.json`, `capture_driver.gd.txt`, `gauntlet-probe.gd.txt`, `gauntlet-probe.json`, `probe-method.txt`, `scope.txt`, `technical-smokes.txt`.


**docs/visual/reviews/grunt-atlas-pilot** · reference/history/evidence (5): `Grunt-Vector-vs-Atlas-Contact.png`, `Grunt-Vector-vs-Atlas-Godot.mp4`, `README.md`, `REVIEW.md`, `bench-intervals.json`.


**docs/visual/reviews/integration-v09** · reference/history/evidence (2): `CANDIDATE.md`, `INDEPENDENT_REVIEW.md`.


**docs/visual/reviews/integration-v09-character** · reference/history/evidence (3): `CANDIDATE.md`, `INDEPENDENT_REVIEW.md`, `OFFLINE_BLEND_MATRIX.json`.


**docs/visual/reviews/integration-v09-character/evidence** · reference/history/evidence (7): `VOID-V09-Live-Character-Godot.mp4`, `committed-gear.jpg`, `evidence-logs-and-traces.zip`, `mage-natural-wave8.jpg`, `normal-class-menu.jpg`, `queued-action-turn.jpg`, `verification.json`.


**docs/visual/reviews/integration-v09/evidence** · reference/history/evidence (4): `VOID-V09-Godot-Gameplay.mp4`, `verification-logs-and-traces.zip`, `verification.json`, `warden-hud-main-vs-v09.jpg`.


**docs/visual/reviews/integration-v091** · reference/history/evidence (2): `CANDIDATE.md`, `INDEPENDENT_REVIEW.md`.


**docs/visual/reviews/integration-v091/evidence** · reference/history/evidence (8): `SHA256SUMS.txt`, `VOID-V091-Native-Godot.mp4`, `execution.zip`, `hud-portraits.jpg`, `mage-natural-wave8.jpg`, `normal-entry.jpg`, `queue-facing.jpg`, `warden-enrage-farm.jpg`.


**docs/visual/reviews/integration-v092** · reference/history/evidence (2): `CANDIDATE.md`, `INDEPENDENT_REVIEW.md`.


**docs/visual/reviews/integration-v092/evidence** · reference/history/evidence (12): `SHA256SUMS.txt`, `VOID-V092-Native-Godot.mp4`, `arena-ab-1080.png`, `arena-ab-720.png`, `earned-transition.jpg`, `execution.zip`, `hud-ab.jpg`, `menu-ab-1080.jpg`, `menu-ab-720.jpg`, `rim-pixels.json`, `warden-fit-baseline-720.png`, `warden-fit-candidate-720.png`.


**docs/visual/reviews/integration-v093** · reference/history/evidence (2): `CANDIDATE.md`, `INDEPENDENT_REVIEW.md`.


**docs/visual/reviews/integration-v093/evidence** · reference/history/evidence (18): `SHA256SUMS.txt`, `VOID-V093-Godot-AB.mp4`, `arena-warrior-1080-v092.png`, `arena-warrior-1080-v093.png`, `arena-warrior-720-v092.png`, `arena-warrior-720-v093.png`, `earned-transition.jpg`, `execution.zip`, `floor-crops-1080.png`, `floor-crops-720.png`, `floor-full-ab-720.jpg`, `floor-pixels.json`, `menu-ab-1080.jpg`, `menu-ab-720.jpg`, `warden-mage-1080-v092.png`, `warden-mage-1080-v093.png`, `warden-mage-720-v092.png`, `warden-mage-720-v093.png`.


**docs/visual/reviews/integration-v094** · reference/history/evidence (7): `CANDIDATE.md`, `INDEPENDENT_REVIEW.md`, `RC_FIX_REVIEW.md`, `RC_INDEPENDENT_REVIEW.md`, `RC_PACKAGED_PLAYTEST.md`, `RELEASE_HANDOFF.md`, `WINDOWS_RC.md`.


**docs/visual/reviews/integration-v094/evidence** · reference/history/evidence (20): `1080p-warden-mage-v092.png`, `1080p-warden-mage-v094.png`, `1080p-warrior-v092.png`, `1080p-warrior-v094.png`, `720p-warden-mage-v092.png`, `720p-warden-mage-v094.png`, `720p-warrior-v092.png`, `720p-warrior-v094.png`, `SHA256SUMS.txt`, `VOID-V094-Godot-AB.mp4`, `ab-crops-1080.png`, `ab-crops-720.png`, `arena-ab-1080.jpg`, `arena-ab-720.jpg`, `earned-transition.jpg`, `execution.zip`, `lab-ab.jpg`, `live-fit-crops.png`, `menu-ab.jpg`, `visual-pixels.json`.


**docs/visual/reviews/integration-v094/rc-evidence** · reference/history/evidence (2): `diagnostic-pck-reloaded-720p.jpg`, `execution.zip`.


**docs/visual/reviews/integration-v094/rc-fix-evidence** · reference/history/evidence (4): `execution.zip`, `rc-pck-reloaded-720p.jpg`, `receipt.json`, `summary.json`.


**docs/visual/reviews/integration-v094/rc-play-evidence** · reference/history/evidence (4): `SHA256SUMS.txt`, `VOID-REBIRTH-RC-0675827-Playtest.mp4`, `playtest-stills.jpg`, `proof.zip`.


**docs/visual/reviews/integration-v094/windows-evidence** · reference/history/evidence (2): `LOCAL_SMOKE.md`, `godot.log`.


**docs/visual/reviews/integration-v095** · reference/history/evidence (1): `CANDIDATE.md`.


**docs/visual/reviews/integration-v095/windows** · reference/history/evidence (1): `godot.log`.


**docs/visual/reviews/integration-v096** · reference/history/evidence (7): `CANDIDATE.md`, `INDEPENDENT_FINAL_GATE.md`, `OWNER_PLAYTEST.md`, `V08_FINAL_EXECUTION.json`, `V08_FINAL_VERIFICATION.md`, `V08_FIX.md`, `V08_INDEPENDENT_RECHECK.md`.


**docs/visual/reviews/integration-v096/evidence** · reference/history/evidence (6): `cache-1080-ab.jpg`, `cache-statistics.json`, `contact-key-1080.jpg`, `contact-statistics.json`, `execution.txt`, `windows-summary.json`.


**docs/visual/reviews/integration-v097** · reference/history/evidence (1): `CANDIDATE.md`.


**docs/visual/reviews/integration-v098** · reference/history/evidence (7): `CANDIDATE.md`, `EXECUTION_SUMMARY.json`, `INDEPENDENT_REVIEW.md`, `godot-1080p-motion-ab.mp4`, `godot-1080p-native-ab.png`, `godot-1080p-warden-ab.png`, `native-ab-metrics.json`.


**docs/visual/reviews/integration-v098/windows-rc** · reference/history/evidence (14): `EXECUTION_SUMMARY.json`, `HANDOFF_EVIDENCE_RECHECK.md`, `INDEPENDENT_WINDOWS_REVIEW.md`, `PERFORMANCE_ROOT_CAUSE.md`, `WINDOWS_ARENA_QA.md`, `WINDOWS_SOFTWARE_FARM_4X.md`, `WINDOWS_VM_SMOKE.md`, `root-cause-vm-profiler-metrics.json`, `software-farm-mage-frames.csv`, `software-farm-summary-full.json`, `software-farm-warrior-frames.csv`, `windows-arena-runtime-evidence.json`, `windows-vm-actions.log`, `windows-vm-runtime-evidence.json`.


**docs/visual/reviews/motion-first-v05** · reference/history/evidence (22): `ACTION_ANALYSIS.md`, `ARCHITECTURE_REVIEW.md`, `Action-Contact-Sheet.jpg`, `Action-and-Mirror.mp4`, `CANDIDATE.md`, `Fresh-Clone-Godot.jpg`, `MOTION_ANALYSIS.md`, `NEXT_ITERATION.md`, `REVIEW.md`, `Run-1x.mp4`, `Run-Contact-Sheet.jpg`, `Run-Godot-Comparison.jpg`, `Run-Godot-Skeleton.jpg`, `Run-quarter.mp4`, `Sword-Occlusion.jpg`, `TEST_RESULTS.md`, `controls_probe.gd.txt`, `execution.txt`, `geometry-results.txt`, `graphical_capture.gd.txt`, `independent_geometry.gd.txt`, `sockets_probe.gd.txt`.


**docs/visual/reviews/original-motion-v07** · reference/history/evidence (2): `CANDIDATE.md`, `OFFLINE_GEOMETRY.json`.


**docs/visual/reviews/original-motion-v071** · reference/history/evidence (11): `CANDIDATE.md`, `EXECUTION.txt`, `FULL_OFFLINE_GEOMETRY.json`, `Godot-native-gameplay-scale.jpg`, `HEROIC_POSE_HANDOFF.md`, `INDEPENDENT_REVIEW.md`, `POLISH_METRICS.json`, `VOID-V071-Godot-AB.mp4`, `cast-contact.jpg`, `run-contact.jpg`, `slash-contact.jpg`.


**docs/visual/reviews/original-motion-v072** · reference/history/evidence (10): `CANDIDATE.md`, `EXECUTION.txt`, `FULL_OFFLINE_GEOMETRY.json`, `INDEPENDENT_REVIEW.md`, `OFFLINE_SLASH.json`, `POSE_BLOCKING.svg`, `Slash-keyframes.jpg`, `Slash-native-left.png`, `Slash-native-right.png`, `VOID-V072-Heroic-Slash-Godot.mp4`.


**docs/visual/reviews/original-motion-v073** · reference/history/evidence (11): `CANDIDATE.md`, `EXECUTION.txt`, `FULL_OFFLINE_GEOMETRY.json`, `Godot-Cast-left-poses.jpg`, `Godot-Cast-left-release-native.png`, `Godot-Cast-right-body-native.png`, `Godot-Cast-right-poses.jpg`, `Godot-Cast-right-release-native.png`, `Godot-V073-Cast-AB.mp4`, `INDEPENDENT_REVIEW.md`, `OFFLINE_CAST.json`.


**docs/visual/reviews/run-loop-v03** · reference/history/evidence (13): `CANDIDATE.md`, `MOTION_ANALYSIS.md`, `NEXT_ITERATION.md`, `REVIEW.md`, `Run-V02-vs-V03.mp4`, `Run-V03-98px.png`, `Run-V03-contact.jpg`, `Run-V03-native.mp4`, `Run-V03-quarter-skeleton.mp4`, `Run-V03-static-floor.mp4`, `TEST_RESULTS.md`, `execution.txt`, `graphical_capture.gd.txt`.


**docs/visual/reviews/run-sprite-v04** · reference/history/evidence (14): `AB-12f.jpg`, `AB-1x.mp4`, `AB-quarter.mp4`, `CANDIDATE.md`, `Candidate-unmodified.png`, `Diagnostic-armed-F05.png`, `Diagnostic-unarmed-F04.png`, `Frame-audit.csv`, `REVIEW.md`, `Sword-grip-12f.jpg`, `Sword-quarter-mirror.mp4`, `execution.txt`, `graphical_capture.gd.txt`, `review-only-rect.patch.txt`.


**docs/visual/reviews/v1-foundation-vm-farm** · reference/history/evidence (1): `REVIEW.md`.


**docs/visual/reviews/v1-foundation-vm-farm/evidence** · reference/history/evidence (11): `common_ticks.py`, `execution.log`, `farm-off.log`, `farm-on.log`, `farm.gd`, `frames-off.csv`, `frames-on.csv`, `meta-off.json`, `meta-on.json`, `summary.json`, `summary.py`.


**docs/visual/reviews/w1-live-swap-windows** · config/specification/toolchain (1): `FINAL_W2_PLAN.md`.


**docs/visual/reviews/w2-integrated-playtest** · reference/history/evidence (1): `INTEGRATION_STATUS.md`.


**docs/visual/reviews/weapon-silhouette** · reference/history/evidence (9): `REVIEW.md`, `weapon_action_left.png`, `weapon_action_right.png`, `weapon_body_only_left.png`, `weapon_motion_live_right.png`, `weapon_ready_left.png`, `weapon_ready_right.png`, `weapon_restored_left.png`, `weapon_scythe_walk_overlap_right.png`.


**docs/visual/smith** · reference/history/evidence (1): `SMITH_DESIGN.md`.


**docs/wiki** · reference/history/evidence (7): `README.md`, `characters.md`, `development-log.md`, `enemies.md`, `loot-and-equipment.md`, `progression-and-saves.md`, `void-rebirth-w2-wiki.html`.


**docs/wiki/media** · reference/history/evidence (1): `.gdignore`.


**docs/wiki/media/46b33bf** · reference/history/evidence (4): `arena-enemies.png`, `hollow-warden.png`, `mage.png`, `warrior.png`.


**docs/wiki/media/e272450** · reference/history/evidence (4): `arena-enemies.png`, `hollow-warden.png`, `mage.png`, `warrior.png`.


**game/application/composition** · generated import/UID metadata (7): `combat_session.gd.uid`, `mvp_game.gd.uid`, `v101_conquest_rewards.gd.uid`, `v101_profile_runtime.gd.uid`, `v101_w2_mastery_reward_credit.gd.uid`, `v101_w2_playtest_policy.gd.uid`, `v101_w2_reward_composer.gd.uid`.


**game/application/conquest** · generated import/UID metadata (1): `conquest_director.gd.uid`.


**game/application/farm** · generated import/UID metadata (1): `farm_entry_policy.gd.uid`.


**game/application/simulation** · generated import/UID metadata (13): `actor_spawn.gd.uid`, `combatant_snapshot.gd.uid`, `fixed_step_accumulator.gd.uid`, `intent_batch.gd.uid`, `intent_source.gd.uid`, `retired_w2_player_step.gd.uid`, `sim_event.gd.uid`, `simulation_clock_adapter.gd.uid`, `simulation_host.gd.uid`, `simulation_snapshot.gd.uid`, `stat_change_command.gd.uid`, `step_result.gd.uid`, `w2_lethal_origin_step.gd.uid`.


**game/application/spawning** · generated import/UID metadata (4): `spawn_accounting.gd.uid`, `spawn_request.gd.uid`, `spawn_result.gd.uid`, `spawn_service.gd.uid`.


**game/application/world** · generated import/UID metadata (1): `world_selection_service.gd.uid`.


**game/content/areas** · generated import/UID metadata (1): `arena_definition.gd.uid`.


**game/content/classes/mage** · generated import/UID metadata (1): `mage_class_content.gd.uid`.


**game/content/classes/warrior** · generated import/UID metadata (1): `warrior_controller_params.gd.uid`.


**game/content/definitions** · generated import/UID metadata (7): `actor_definition.gd.uid`, `definition_catalog.gd.uid`, `v101_w1_battle_content.gd.uid`, `v101_w2_base_weapon_content.gd.uid`, `v101_w2_owner_playtest_starters.gd.uid`, `v101_w2_trial_reward_content.gd.uid`, `v101_w2_trial_weapon_definitions.gd.uid`.


**game/content/items** · generated import/UID metadata (4): `item_catalog.gd.uid`, `item_modifier.gd.uid`, `item_template.gd.uid`, `loot_content.gd.uid`.


**game/content/progression** · generated import/UID metadata (1): `exp_fixture_data.gd.uid`.


**game/content/waves** · generated import/UID metadata (1): `wave_fixture.gd.uid`.


**game/content/world** · generated import/UID metadata (2): `area_definition.gd.uid`, `world_catalog.gd.uid`.


**game/controllers/enemies** · generated import/UID metadata (1): `enemy_chase_source.gd.uid`.


**game/controllers/idle/mage** · generated import/UID metadata (1): `mage_controller.gd.uid`.


**game/controllers/idle/warrior** · generated import/UID metadata (1): `warrior_controller.gd.uid`.


**game/domain/combat/actions** · generated import/UID metadata (9): `action_damage_math.gd.uid`, `attack_hit.gd.uid`, `attack_intent.gd.uid`, `attack_phase.gd.uid`, `attack_phase_result.gd.uid`, `combat_constants.gd.uid`, `combatant.gd.uid`, `fixture_combat_tables.gd.uid`, `intent_rejection.gd.uid`.


**game/domain/combat/health** · generated import/UID metadata (6): `actor_combat_state.gd.uid`, `damage_formula.gd.uid`, `damage_request.gd.uid`, `damage_result.gd.uid`, `death_event.gd.uid`, `stat_change_result.gd.uid`.


**game/domain/combat/movement** · generated import/UID metadata (3): `move_intent.gd.uid`, `movement_phase.gd.uid`, `movement_rules.gd.uid`.


**game/domain/combat/targeting** · generated import/UID metadata (3): `target_candidate.gd.uid`, `target_policy.gd.uid`, `target_selector.gd.uid`.


**game/domain/contracts** · generated import/UID metadata (7): `actor_ref.gd.uid`, `actor_snapshot.gd.uid`, `character_identity.gd.uid`, `intent_header.gd.uid`, `step_envelope.gd.uid`, `validation_issue.gd.uid`, `validation_result.gd.uid`.


**game/domain/inventory/equipment** · generated import/UID metadata (3): `equipment.gd.uid`, `equipment_restore_result.gd.uid`, `equipment_result.gd.uid`.


**game/domain/inventory/storage** · generated import/UID metadata (4): `inventory.gd.uid`, `inventory_admit_result.gd.uid`, `inventory_discard_result.gd.uid`, `v101_salvage_payouts.gd.uid`.


**game/domain/progression/attributes** · generated import/UID metadata (1): `v101_first_advancement.gd.uid`.


**game/domain/progression/leveling** · generated import/UID metadata (6): `exp_award_result.gd.uid`, `exp_ledger.gd.uid`, `level_hud_model.gd.uid`, `leveling_service.gd.uid`, `leveling_table.gd.uid`, `progression_record.gd.uid`.


**game/domain/progression/mastery** · generated import/UID metadata (2): `v101_weapon_mastery_rules.gd.uid`, `w2_mastery_combat_stamp.gd.uid`.


**game/domain/progression/world** · generated import/UID metadata (1): `world_progression_state.gd.uid`.


**game/domain/rewards/loot** · generated import/UID metadata (8): `loot_delivery.gd.uid`, `loot_roll_result.gd.uid`, `loot_roller.gd.uid`, `reward_entitlement_key.gd.uid`, `reward_entitlement_ledger.gd.uid`, `v101_currency_roll.gd.uid`, `v101_equipment_quality_roll.gd.uid`, `v101_w2_equipment_rewards.gd.uid`.


**game/domain/stats/base** · generated import/UID metadata (5): `class_stat_profile.gd.uid`, `fixture_stat_tables.gd.uid`, `stat_block.gd.uid`, `stat_calculator.gd.uid`, `stat_contribution.gd.uid`.


**game/domain/stats/modifiers** · generated import/UID metadata (2): `effective_primary_snapshot.gd.uid`, `modifier_contribution.gd.uid`.


**game/domain/waves/conquest** · generated import/UID metadata (4): `conquest_event.gd.uid`, `conquest_run.gd.uid`, `wave_entry.gd.uid`, `wave_schedule.gd.uid`.


**game/persistence** · generated import/UID metadata (5): `profile_save_codec.gd.uid`, `profile_save_store.gd.uid`, `save_load_result.gd.uid`, `save_result.gd.uid`, `save_snapshot.gd.uid`.


**game/presentation/arena** · generated metadata (4): `arena_view.gd.uid`, `debug_arena.gd.uid`, `stickman_rig.gd.uid`, `stickman_rig_preview.gd.uid`.


**game/presentation/arena** · production resource (2): `debug_arena.tscn`, `stickman_rig_preview.tscn`.


**game/presentation/audio** · generated metadata (3): `audio_director.gd.uid`, `audio_render.gd.uid`, `audio_synth.gd.uid`.


**game/presentation/characters/animation** · generated metadata (3): `rig_key.gd.uid`, `rig_pose.gd.uid`, `rig_pose_solver.gd.uid`.


**game/presentation/characters/gear** · generated metadata (14): `gear_display.gd.uid`, `rig_armor_glyph.gd.uid`, `rig_cape_glyph.gd.uid`, `rig_foot_glyph.gd.uid`, `rig_fx_glyph.gd.uid`, `rig_glyph.gd.uid`, `rig_head_glyph.gd.uid`, `rig_helmet_glyph.gd.uid`, `rig_limb_glyph.gd.uid`, `rig_torso_glyph.gd.uid`, `rig_trinket_glyph.gd.uid`, `rig_weapon_glyph.gd.uid`, `v101_w2_weapon_visuals.gd.uid`, `w1_weapon_looks.gd.uid`.


**game/presentation/characters/live** · generated metadata (4): `live_atlas_body.gd.uid`, `live_equipment_rig.gd.uid`, `live_motion_sampler.gd.uid`, `live_player_rig.gd.uid`.


**game/presentation/characters/live** · historical/editor material (1): `README.md`.


**game/presentation/characters/production_lab** · generated metadata (6): `character_lab.gd.uid`, `core_rig.gd.uid`, `run_sprite_lab.gd.uid`, `smoke_test.gd.uid`, `sprite_run.gd.uid`, `sprite_run_smoke.gd.uid`.


**game/presentation/characters/production_lab** · historical/editor material (1): `README.md`.


**game/presentation/characters/production_lab** · production resource (3): `character_lab.tscn`, `core_rig.tscn`, `run_sprite_lab.tscn`.


**game/presentation/characters/production_lab/equipment_v08** · generated metadata (5): `base_lock_smoke.gd.uid`, `equipment_lab.gd.uid`, `equipment_library.gd.uid`, `equipment_smoke.gd.uid`, `motion_rate.gd.uid`.


**game/presentation/characters/production_lab/equipment_v08** · historical/editor material (1): `README.md`.


**game/presentation/characters/production_lab/equipment_v08** · production resource (3): `character_lock.json`, `equipment_clips.json`, `equipment_lab.tscn`.


**game/presentation/characters/production_lab/motion_v05** · generated metadata (2): `motion_lab.gd.uid`, `smoke_test.gd.uid`.


**game/presentation/characters/production_lab/motion_v05** · historical/editor material (1): `README.md`.


**game/presentation/characters/production_lab/motion_v05** · production resource (1): `motion_lab.tscn`.


**game/presentation/characters/production_lab/motion_v06** · historical/editor material (1): `README.md`.


**game/presentation/characters/production_lab/motion_v06/local** · historical/editor material (2): `.gdignore`, `.gitignore`.


**game/presentation/characters/production_lab/motion_v07** · generated metadata (6): `cast_smoke.gd.uid`, `heroic_smoke.gd.uid`, `original_lab.gd.uid`, `polish_lab.gd.uid`, `polish_smoke.gd.uid`, `smoke_test.gd.uid`.


**game/presentation/characters/production_lab/motion_v07** · historical/editor material (1): `README.md`.


**game/presentation/characters/production_lab/motion_v07** · production resource (5): `cast_baseline.json`, `heroic_baseline.json`, `original_lab.tscn`, `polish_baseline.json`, `polish_lab.tscn`.


**game/presentation/characters/production_lab/weapon_silhouette** · generated metadata (2): `weapon_lab.gd.uid`, `weapon_rig.gd.uid`.


**game/presentation/characters/production_lab/weapon_silhouette** · historical/editor material (1): `MILO_HANDOFF.md`.


**game/presentation/characters/production_lab/weapon_silhouette** · production resource (1): `weapon_lab.tscn`.


**game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2** · generated metadata (3): `gauntlet_art.gd.uid`, `gauntlet_lab.gd.uid`, `gauntlet_rig.gd.uid`.


**game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2** · historical/editor material (1): `MILO_HANDOFF.md`.


**game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2** · production resource (1): `gauntlet_lab.tscn`.


**game/presentation/characters/rig** · generated metadata (5): `player_rig.gd.uid`, `rig_builder.gd.uid`, `rig_ik.gd.uid`, `rig_nodes.gd.uid`, `rig_spec.gd.uid`.


**game/presentation/characters/rig** · historical/editor material (1): `README.md`.


**game/presentation/characters/rig** · production resource (2): `mage_rig.tscn`, `warrior_rig.tscn`.


**game/presentation/characters/runtime** · historical/editor material (1): `README.md`.


**game/presentation/characters/runtime/data** · production resource (3): `emberguard_fists.json`, `library.json`, `lock_overrides.json`.


**game/presentation/characters/runtime/motion** · generated metadata (3): `locked_motion.gd.uid`, `motion.gd.uid`, `motion_library.gd.uid`.


**game/presentation/characters/runtime/rig** · generated metadata (3): `equipment_rig.gd.uid`, `original_rig.gd.uid`, `stickman.gd.uid`.


**game/presentation/debug/first_combat** · generated metadata (2): `first_combat.gd.uid`, `first_combat_run.gd.uid`.


**game/presentation/debug/first_combat** · production resource (1): `first_combat.tscn`.


**game/presentation/enemies** · generated metadata (2): `enemy_layer.gd.uid`, `enemy_view.gd.uid`.


**game/presentation/enemies** · historical/editor material (1): `README.md`.


**game/presentation/enemies/rig** · generated metadata (10): `def_brute.gd.uid`, `def_grunt.gd.uid`, `def_swarmer.gd.uid`, `def_warden.gd.uid`, `enemy_animator.gd.uid`, `enemy_def.gd.uid`, `enemy_part.gd.uid`, `enemy_rig.gd.uid`, `grunt_part_atlas.gd.uid`, `grunt_part_atlas_manifest.gd.uid`.


**game/presentation/enemies/scenes** · production resource (4): `brute.tscn`, `grunt.tscn`, `swarmer.tscn`, `warden.tscn`.


**game/presentation/environment** · generated metadata (7): `arena_environment.gd.uid`, `arena_floor_art.gd.uid`, `environment_canvas.gd.uid`, `environment_depth.gd.uid`, `environment_layout.gd.uid`, `environment_painter.gd.uid`, `environment_textures.gd.uid`.


**game/presentation/environment/preview** · generated metadata (1): `environment_preview.gd.uid`.


**game/presentation/environment/preview** · production resource (1): `environment_preview.tscn`.


**game/presentation/fx** · generated metadata (4): `fx_effect.gd.uid`, `fx_layer.gd.uid`, `fx_painter.gd.uid`, `fx_preview.gd.uid`.


**game/presentation/fx** · production resource (1): `fx_preview.tscn`.


**game/presentation/hud** · generated metadata (2): `combat_hud.gd.uid`, `progress_track.gd.uid`.


**game/presentation/mvp** · generated metadata (1): `mvp_main.gd.uid`.


**game/presentation/mvp** · production resource (1): `mvp_main.tscn`.


**game/presentation/mvp/rank_progression** · generated metadata (4): `v101_rank_profession_confirmation.gd.uid`, `v101_rank_progression_menu.gd.uid`, `v101_rank_progression_status.gd.uid`, `v101_rank_progression_status_model.gd.uid`.


**game/presentation/mvp/rank_progression** · production resource (1): `v101_rank_progression_status.tscn`.


**game/presentation/mvp/skills** · generated metadata (3): `v101_live_weapon_skill_projection.gd.uid`, `v101_weapon_skill_panel.gd.uid`, `v101_weapon_skill_panel_model.gd.uid`.


**game/presentation/mvp/skills** · production resource (1): `v101_weapon_skill_panel.tscn`.


**game/presentation/screens/classes** · generated metadata (1): `class_picker.gd.uid`.


**game/presentation/screens/inventory** · generated metadata (1): `inventory_screen.gd.uid`.


**game/presentation/screens/menu** · generated metadata (2): `menu_backdrop.gd.uid`, `menu_screen.gd.uid`.


**game/presentation/screens/preview** · generated metadata (1): `class_preview.gd.uid`.


**game/presentation/screens/world** · generated metadata (2): `area_art.gd.uid`, `area_picker.gd.uid`.


**game/presentation/telemetry** · generated metadata (1): `playtest_projectile_trace.gd.uid`.


**game/presentation/ui/inventory** · generated metadata (1): `gear_icon.gd.uid`.


**game/presentation/ui/shared** · generated metadata (2): `ui_glow.gd.uid`, `ui_widgets.gd.uid`.


**tests/integration/F01** · testing code (1): `test_content_boundary.gd`.


**tests/integration/F01** · testing code or fixture (1): `test_content_boundary.gd.uid`.


**tests/integration/F01/fixtures** · testing code or fixture (7): `external_part.tres`, `fixture_holder.gd`, `fixture_holder.gd.uid`, `fixture_part.gd`, `fixture_part.gd.uid`, `holder_with_external.tres`, `valid_definition.tres`.


**tests/integration/F03** · testing code (2): `test_clock_adapter.gd`, `test_simulation_host.gd`.


**tests/integration/F03** · testing code or fixture (2): `test_clock_adapter.gd.uid`, `test_simulation_host.gd.uid`.


**tests/integration/F03/support** · testing code or fixture (2): `f03_scenario_controller.gd`, `f03_scenario_controller.gd.uid`.


**tests/integration/F04** · testing code (2): `test_combat_session.gd`, `test_session_seams.gd`.


**tests/integration/F04** · testing code or fixture (2): `test_combat_session.gd.uid`, `test_session_seams.gd.uid`.


**tests/integration/F05** · testing code (1): `test_warrior_transitions.gd`.


**tests/integration/F05** · testing code or fixture (1): `test_warrior_transitions.gd.uid`.


**tests/integration/F05/support** · testing code or fixture (8): `f05_aggressor_source.gd`, `f05_aggressor_source.gd.uid`, `f05_remover_source.gd`, `f05_remover_source.gd.uid`, `f05_rig.gd`, `f05_rig.gd.uid`, `f05_walker_source.gd`, `f05_walker_source.gd.uid`.


**tests/integration/F06** · testing code (1): `test_mage_combat_behavior.gd`.


**tests/integration/F06** · testing code or fixture (1): `test_mage_combat_behavior.gd.uid`.


**tests/integration/F06/support** · testing code or fixture (2): `f06_harness.gd`, `f06_harness.gd.uid`.


**tests/integration/F07** · testing code (1): `test_conquest_director.gd`.


**tests/integration/F07** · testing code or fixture (3): `conquest_harness.gd`, `conquest_harness.gd.uid`, `test_conquest_director.gd.uid`.


**tests/integration/F10** · testing code (1): `test_loot_delivery.gd`.


**tests/integration/F10** · testing code or fixture (1): `test_loot_delivery.gd.uid`.


**tests/integration/F11** · testing code (1): `test_equipment_stat_hp.gd`.


**tests/integration/F11** · testing code or fixture (1): `test_equipment_stat_hp.gd.uid`.


**tests/integration/F12** · testing code (1): `test_level_payoff.gd`.


**tests/integration/F12** · testing code or fixture (1): `test_level_payoff.gd.uid`.


**tests/integration/F13** · testing code (1): `test_profile_save_store.gd`.


**tests/integration/F13** · testing code or fixture (1): `test_profile_save_store.gd.uid`.


**tests/integration/F15** · testing code (3): `test_foundation_lifecycle.gd`, `test_foundation_parity.gd`, `test_mvp_game_facade.gd`.


**tests/integration/F15** · testing code or fixture (1): `test_mvp_game_facade.gd.uid`.


**tests/integration/V101_W1_ACTIONS** · testing code (4): `test_typed_simulation_host.gd`, `test_v101_base_entry.gd`, `test_v101_conquest_rewards.gd`, `test_v101_conquest_scaling.gd`.


**tests/integration/V101_W1_ACTIONS** · testing code or fixture (3): `test_v101_base_entry.gd.uid`, `test_v101_conquest_rewards.gd.uid`, `test_v101_conquest_scaling.gd.uid`.


**tests/integration/V101_W1_PERSISTENCE** · testing code (1): `test_profile_v2_store.gd`.


**tests/integration/V101_W2_BASE** · testing code (38): `test_effective_primary_snapshot.gd`, `test_locked_melee_sequence.gd`, `test_pre_defense_action_math.gd`, `test_projectile_trace.gd`, `test_trial_roll_schema_identity.gd`, `test_v101_currency_awards.gd`, `test_v101_first_ordinary_loot.gd`, `test_v101_item_quality_contract.gd`, `test_v101_live_weapon_skill_projection.gd`, `test_v101_locked_weapon_content.gd`, `test_v101_pack_inspect.gd`, `test_v101_pack_recovery.gd`, `test_v101_pack_salvage.gd`, `test_v101_pack_salvage_ui.gd`, `test_v101_rank_progression_menu.gd`, `test_v101_rank_progression_status.gd`, `test_v101_w2_equipment_rewards.gd`, `test_v101_w2_mastery_lv5_loadout.gd`, `test_v101_w2_trial_reward_content.gd`, `test_v101_w2_visible_weapon_kit.gd`, `test_v101_wallet_store.gd`, `test_v101_weapon_skill_panel.gd`, `test_w2_bound_equipped_passive.gd`, `test_w2_cadence_matrix.gd`, `test_w2_inventory_acceptance.gd`, `test_w2_lethal_origin_step.gd`, `test_w2_mastery_credit_gamepath.gd`, `test_w2_mastery_loadout_binding.gd`, `test_w2_mastery_lv8_splash.gd`, `test_w2_memory_reward_bridge.gd`, `test_w2_ordinary_rewards_pipeline.gd`, `test_w2_playtest_composition.gd`, `test_w2_playtest_host_guards.gd`, `test_w2_playtest_policy.gd`, `test_w2_product_entry_route.gd`, `test_w2_reward_playtest.gd`, `test_w2_reward_rank1_f5.gd`, `test_w2_reward_rank1_transaction.gd`.


**tests/integration/V101_W2_BASE** · testing code or fixture (37): `test_effective_primary_snapshot.gd.uid`, `test_locked_melee_sequence.gd.uid`, `test_pre_defense_action_math.gd.uid`, `test_projectile_trace.gd.uid`, `test_trial_roll_schema_identity.gd.uid`, `test_v101_currency_awards.gd.uid`, `test_v101_first_ordinary_loot.gd.uid`, `test_v101_item_quality_contract.gd.uid`, `test_v101_live_weapon_skill_projection.gd.uid`, `test_v101_locked_weapon_content.gd.uid`, `test_v101_pack_inspect.gd.uid`, `test_v101_pack_recovery.gd.uid`, `test_v101_pack_salvage.gd.uid`, `test_v101_pack_salvage_ui.gd.uid`, `test_v101_rank_progression_menu.gd.uid`, `test_v101_rank_progression_status.gd.uid`, `test_v101_w2_equipment_rewards.gd.uid`, `test_v101_w2_mastery_lv5_loadout.gd.uid`, `test_v101_w2_trial_reward_content.gd.uid`, `test_v101_w2_visible_weapon_kit.gd.uid`, `test_v101_wallet_store.gd.uid`, `test_v101_weapon_skill_panel.gd.uid`, `test_w2_bound_equipped_passive.gd.uid`, `test_w2_cadence_matrix.gd.uid`, `test_w2_inventory_acceptance.gd.uid`, `test_w2_lethal_origin_step.gd.uid`, `test_w2_mastery_credit_gamepath.gd.uid`, `test_w2_mastery_loadout_binding.gd.uid`, `test_w2_mastery_lv8_splash.gd.uid`, `test_w2_memory_reward_bridge.gd.uid`, `test_w2_ordinary_rewards_pipeline.gd.uid`, `test_w2_playtest_composition.gd.uid`, `test_w2_playtest_host_guards.gd.uid`, `test_w2_playtest_policy.gd.uid`, `test_w2_reward_playtest.gd.uid`, `test_w2_reward_rank1_f5.gd.uid`, `test_w2_reward_rank1_transaction.gd.uid`.


**tests/integration/V101_W2_BASE/visible_kit** · testing code or fixture (3): `w2_weapon_visible_test_kit.gd`, `w2_weapon_visible_test_kit.gd.uid`, `w2_weapon_visible_test_kit.tscn`.


**tests/integration/V101_W2_BASE/weapon_definitions** · testing code (1): `test_trial_weapon_host_binding.gd`.


**tests/integration/V101_W2_BASE/weapon_definitions** · testing code or fixture (1): `test_trial_weapon_host_binding.gd.uid`.


**tests/runner/negative** · testing code or fixture (2): `test_expected_failure.gd`, `test_expected_failure.gd.uid`.


**tests/runner/suites** · testing code or fixture (4): `fail.json`, `inner.json`, `mismatch.json`, `pass.json`.


**tests/runner/suites/fail** · testing code or fixture (2): `test_demo_fail.gd`, `test_demo_fail.gd.uid`.


**tests/runner/suites/inner** · testing code or fixture (2): `test_demo_inner.gd`, `test_demo_inner.gd.uid`.


**tests/runner/suites/pass** · testing code or fixture (2): `test_demo_pass.gd`, `test_demo_pass.gd.uid`.


**tests/runner/timeout** · testing code or fixture (2): `hang.gd`, `hang.gd.uid`.


**tests/runner/zero** · testing code or fixture (2): `no_tests.gd`, `no_tests.gd.uid`.


**tests/scenarios/DEMO1** · testing code (1): `test_first_combat_run.gd`.


**tests/scenarios/DEMO1** · testing code or fixture (1): `test_first_combat_run.gd.uid`.


**tests/scenarios/F00** · testing code or fixture (3): `bootstrap_smoke.gd`, `bootstrap_smoke.gd.uid`, `bootstrap_smoke.tscn`.


**tests/scenarios/F04** · testing code (1): `test_first_combat_scenario.gd`.


**tests/scenarios/F04** · testing code or fixture (1): `test_first_combat_scenario.gd.uid`.


**tests/scenarios/F05** · testing code (1): `test_warrior_debug_fixtures.gd`.


**tests/scenarios/F05** · testing code or fixture (1): `test_warrior_debug_fixtures.gd.uid`.


**tests/scenarios/F06** · testing code (1): `test_warrior_vs_mage_distinction.gd`.


**tests/scenarios/F06** · testing code or fixture (1): `test_warrior_vs_mage_distinction.gd.uid`.


**tests/scenarios/F07** · testing code (1): `test_canonical_conquest.gd`.


**tests/scenarios/F07** · testing code or fixture (1): `test_canonical_conquest.gd.uid`.


**tests/scenarios/F14** · testing code or fixture (3): `mvp_launch_smoke.gd`, `mvp_launch_smoke.gd.uid`, `mvp_launch_smoke.tscn`.


**tests/scenarios/F15** · testing code or fixture (2): `test_canonical_bot.gd`, `test_canonical_bot.gd.uid`.


**tests/scenarios/V01** · testing code (1): `test_rig_in_scene_tree.gd`.


**tests/scenarios/V01** · testing code or fixture (1): `test_rig_in_scene_tree.gd.uid`.


**tests/scenarios/V02** · testing code (1): `test_equipment_read_model_to_rig.gd`.


**tests/scenarios/V02** · testing code or fixture (1): `test_equipment_read_model_to_rig.gd.uid`.


**tests/scenarios/V03** · testing code (1): `test_arena_view_integration.gd`.


**tests/scenarios/V03** · testing code or fixture (1): `test_arena_view_integration.gd.uid`.


**tests/scenarios/V04** · testing code (1): `test_preview_smoke.gd`.


**tests/scenarios/V04** · testing code or fixture (4): `enemy_preview.gd`, `enemy_preview.gd.uid`, `enemy_preview.tscn`, `test_preview_smoke.gd.uid`.


**tests/scenarios/V05** · testing code (1): `test_environment_hosted.gd`.


**tests/scenarios/V05** · testing code or fixture (1): `test_environment_hosted.gd.uid`.


**tests/scenarios/V06** · testing code or fixture (3): `screen_harness.gd`, `screen_harness.gd.uid`, `screen_harness.tscn`.


**tests/scenarios/V07** · testing code or fixture (2): `preview_board.gd`, `preview_board.gd.uid`.


**tests/scenarios/V09** · testing code (1): `test_fx_projection.gd`.


**tests/scenarios/V09** · testing code or fixture (1): `test_fx_projection.gd.uid`.


**tests/scenarios/V10** · testing code or fixture (3): `screen_harness.gd`, `screen_harness.gd.uid`, `screen_harness.tscn`.


**tests/scenarios/V14** · testing code (1): `test_audio_scenarios.gd`.


**tests/scenarios/V14** · testing code or fixture (1): `test_audio_scenarios.gd.uid`.


**tests/support** · testing code or fixture (3): `run_w2_owner_literal_args.gd`, `run_w2_owner_literal_args.gd.uid`, `v101_mvp_scene_fixture.gd`.


**tests/unit/F00** · testing code or fixture (2): `test_bootstrap.gd`, `test_bootstrap.gd.uid`.


**tests/unit/F01** · testing code (3): `test_actor_snapshot.gd`, `test_identity_and_ownership.gd`, `test_step_envelope.gd`.


**tests/unit/F01** · testing code or fixture (3): `test_actor_snapshot.gd.uid`, `test_identity_and_ownership.gd.uid`, `test_step_envelope.gd.uid`.


**tests/unit/F02** · testing code (3): `test_damage_and_death.gd`, `test_hp_reconciliation.gd`, `test_stat_calculator.gd`.


**tests/unit/F02** · testing code or fixture (3): `test_damage_and_death.gd.uid`, `test_hp_reconciliation.gd.uid`, `test_stat_calculator.gd.uid`.


**tests/unit/F03** · testing code (4): `test_attack_phase.gd`, `test_fixed_step_accumulator.gd`, `test_movement_rules.gd`, `test_target_selection.gd`.


**tests/unit/F03** · testing code or fixture (4): `test_attack_phase.gd.uid`, `test_fixed_step_accumulator.gd.uid`, `test_movement_rules.gd.uid`, `test_target_selection.gd.uid`.


**tests/unit/F03/support** · testing code or fixture (2): `f03_fixtures.gd`, `f03_fixtures.gd.uid`.


**tests/unit/F04** · testing code (2): `test_arena_and_spawning.gd`, `test_spawn_contract.gd`.


**tests/unit/F04** · testing code or fixture (2): `test_arena_and_spawning.gd.uid`, `test_spawn_contract.gd.uid`.


**tests/unit/F05** · testing code (1): `test_warrior_params_and_factory.gd`.


**tests/unit/F05** · testing code or fixture (1): `test_warrior_params_and_factory.gd.uid`.


**tests/unit/F06** · testing code (1): `test_mage_content_and_create.gd`.


**tests/unit/F06** · testing code or fixture (1): `test_mage_content_and_create.gd.uid`.


**tests/unit/F07** · testing code (2): `test_conquest_run.gd`, `test_wave_schedule.gd`.


**tests/unit/F07** · testing code or fixture (2): `test_conquest_run.gd.uid`, `test_wave_schedule.gd.uid`.


**tests/unit/F08** · testing code (1): `test_world_selection.gd`.


**tests/unit/F08** · testing code or fixture (1): `test_world_selection.gd.uid`.


**tests/unit/F09** · testing code (1): `test_farm_entry_policy.gd`.


**tests/unit/F09** · testing code or fixture (1): `test_farm_entry_policy.gd.uid`.


**tests/unit/F10** · testing code (4): `test_entitlement_ledger.gd`, `test_inventory.gd`, `test_item_catalog.gd`, `test_loot_roller.gd`.


**tests/unit/F10** · testing code or fixture (4): `test_entitlement_ledger.gd.uid`, `test_inventory.gd.uid`, `test_item_catalog.gd.uid`, `test_loot_roller.gd.uid`.


**tests/unit/F11** · testing code (2): `test_equipment_transactions.gd`, `test_modifier_contributions.gd`.


**tests/unit/F11** · testing code or fixture (2): `test_equipment_transactions.gd.uid`, `test_modifier_contributions.gd.uid`.


**tests/unit/F12** · testing code (1): `test_thresholds_and_awards.gd`.


**tests/unit/F12** · testing code or fixture (1): `test_thresholds_and_awards.gd.uid`.


**tests/unit/F13** · testing code (1): `test_profile_save_codec.gd`.


**tests/unit/F13** · testing code or fixture (1): `test_profile_save_codec.gd.uid`.


**tests/unit/F14** · testing code (3): `test_launch_configuration.gd`, `test_presentation_boundaries.gd`, `test_ui_action_feedback.gd`.


**tests/unit/F14** · testing code or fixture (3): `test_launch_configuration.gd.uid`, `test_presentation_boundaries.gd.uid`, `test_ui_action_feedback.gd.uid`.


**tests/unit/V01** · testing code (3): `test_rig_polish.gd`, `test_rig_scenes.gd`, `test_rig_structure.gd`.


**tests/unit/V01** · testing code or fixture (5): `rig_support.gd`, `rig_support.gd.uid`, `test_rig_polish.gd.uid`, `test_rig_scenes.gd.uid`, `test_rig_structure.gd.uid`.


**tests/unit/V02** · testing code (1): `test_gear_display.gd`.


**tests/unit/V02** · testing code or fixture (1): `test_gear_display.gd.uid`.


**tests/unit/V03** · testing code (2): `test_actions.gd`, `test_locomotion.gd`.


**tests/unit/V03** · testing code or fixture (2): `test_actions.gd.uid`, `test_locomotion.gd.uid`.


**tests/unit/V04** · testing code (3): `test_enemy_layer.gd`, `test_enemy_scenes.gd`, `test_enemy_view.gd`.


**tests/unit/V04** · testing code or fixture (5): `enemy_test_support.gd`, `enemy_test_support.gd.uid`, `test_enemy_layer.gd.uid`, `test_enemy_scenes.gd.uid`, `test_enemy_view.gd.uid`.


**tests/unit/V05** · testing code (2): `test_arena_environment.gd`, `test_environment_layout.gd`.


**tests/unit/V05** · testing code or fixture (2): `test_arena_environment.gd.uid`, `test_environment_layout.gd.uid`.


**tests/unit/V06** · testing code (3): `test_menu_flow.gd`, `test_menu_screen.gd`, `test_visual_tokens.gd`.


**tests/unit/V06** · testing code or fixture (5): `test_menu_flow.gd.uid`, `test_menu_screen.gd.uid`, `test_visual_tokens.gd.uid`, `ui_fixtures.gd`, `ui_fixtures.gd.uid`.


**tests/unit/V07** · testing code (1): `test_class_preview.gd`.


**tests/unit/V07** · testing code or fixture (1): `test_class_preview.gd.uid`.


**tests/unit/V08** · testing code (2): `test_combat_hud.gd`, `test_hud_layout.gd`.


**tests/unit/V08** · testing code or fixture (2): `test_combat_hud.gd.uid`, `test_hud_layout.gd.uid`.


**tests/unit/V09** · testing code (2): `test_fx_layer.gd`, `test_fx_polish.gd`.


**tests/unit/V09** · testing code or fixture (4): `fx_rows.gd`, `fx_rows.gd.uid`, `test_fx_layer.gd.uid`, `test_fx_polish.gd.uid`.


**tests/unit/V10** · testing code (1): `test_inventory_screen.gd`.


**tests/unit/V10** · testing code or fixture (1): `test_inventory_screen.gd.uid`.


**tests/unit/V101_W1_ACTIONS** · testing code (4): `test_action_delivery.gd`, `test_action_scheduler.gd`, `test_class_action_resource.gd`, `test_damage_and_timing.gd`.


**tests/unit/V101_W1_ITEMS** · testing code (3): `test_item_roll_contract.gd`, `test_loadout_transaction.gd`, `test_profile_items.gd`.


**tests/unit/V101_W1_PERSISTENCE** · testing code (1): `test_item_wire_codec.gd`.


**tests/unit/V101_W1_STATS** · testing code (3): `test_attribute_allocation.gd`, `test_typed_hp_reconciliation.gd`, `test_typed_stats.gd`.


**tests/unit/V101_W2_BASE** · testing code (3): `test_v101_first_advancement.gd`, `test_v101_wallet_wire.gd`, `test_v101_weapon_mastery_rules.gd`.


**tests/unit/V101_W2_BASE** · testing code or fixture (3): `test_v101_first_advancement.gd.uid`, `test_v101_wallet_wire.gd.uid`, `test_v101_weapon_mastery_rules.gd.uid`.


**tests/unit/V101_W2_BASE/weapon_definitions** · testing code (1): `test_trial_weapon_definitions.gd`.


**tests/unit/V101_W2_BASE/weapon_definitions** · testing code or fixture (3): `test_trial_weapon_definitions.gd.uid`, `trial_weapon_fixture.gd`, `trial_weapon_fixture.gd.uid`.


**tests/unit/V101_W2_LOOT** · testing code (2): `test_equipment_quality_roll.gd`, `test_v101_currency_roll.gd`.


**tests/unit/V101_W2_LOOT** · testing code or fixture (2): `test_equipment_quality_roll.gd.uid`, `test_v101_currency_roll.gd.uid`.


**tests/unit/V11** · testing code (1): `test_world_cards.gd`.


**tests/unit/V11** · testing code or fixture (1): `test_world_cards.gd.uid`.


**tests/unit/V14** · testing code (2): `test_audio_director.gd`, `test_audio_synth.gd`.


**tests/unit/V14** · testing code or fixture (4): `audio_rows.gd`, `audio_rows.gd.uid`, `test_audio_director.gd.uid`, `test_audio_synth.gd.uid`.


**tools/art** · development/editor tooling (1): `prepare_run_v04.py`.


**tools/art/original_motion** · development/editor tooling (3): `verify.mjs`, `verify_live.mjs`, `verify_lock.mjs`.


**tools/bootstrap** · config/specification/toolchain (4): `check.py`, `dependencies.py`, `suites.json`, `toolchain.json`.


**tools/bootstrap** · development/editor tooling (1): `setup.py`.


**tools/release** · config/specification/toolchain (2): `build_windows.py`, `windows_templates.json`.


**tools/release** · development/editor tooling (2): `check_foundation.py`, `test_build_windows.py`.


**tools/visual** · development/editor tooling (14): `bake_enemy_scenes.gd`, `bake_enemy_scenes.gd.uid`, `bake_grunt_part_atlas.gd`, `bake_grunt_part_atlas.gd.uid`, `bake_rig_scene.gd`, `bake_rig_scene.gd.uid`, `bake_rig_textures.gd`, `bake_rig_textures.gd.uid`, `bench_grunt_part_atlas.gd`, `bench_grunt_part_atlas.gd.uid`, `bench_live_atlas_rc.gd`, `bench_live_atlas_rc.gd.uid`, `build_theme.gd`, `build_theme.gd.uid`.


**tools/visual/warrior_atlas_pilot** · development/editor tooling (27): `README.md`, `VIEWER.md`, `atlas_rig.gd`, `atlas_rig.gd.uid`, `bake_gear.py`, `bake_masks.py`, `capture.gd`, `capture.gd.uid`, `capture_gear.gd`, `capture_gear.gd.uid`, `gear_atlas_rig.gd`, `gear_atlas_rig.gd.uid`, `gear_edge_candidate.png`, `gear_edge_candidate.png.import`, `new_gear.json`, `new_gear.png`, `new_gear.png.import`, `stickman_parts.json`, `stickman_parts.png`, `stickman_parts.png.import`, `viewer.gd`, `viewer.gd.uid`, `viewer.tscn`, `warrior_fill_and_rim.png`, `warrior_fill_and_rim.png.import`, `warrior_rim_before.png`, `warrior_rim_before.png.import`.


**tools/visual/warrior_atlas_pilot/lock** · development/editor tooling (8): `Atlas-Lock-Guide.png`, `Atlas-Lock-Guide.png.import`, `README.md`, `TIER_UP_PROMPT.md`, `gear_lock.json`, `make_lock.py`, `sword_edge.py`, `validate_and_pack.py`.


**tools/visual/warrior_atlas_pilot/lock/templates** · development/editor tooling (8): `bow.png`, `bow.png.import`, `glove_l.png`, `glove_l.png.import`, `glove_r.png`, `glove_r.png.import`, `sword.png`, `sword.png.import`.


</details>


**Read-only audit attestation.** Final git HEAD/tree and clean status rechecked after diagnostics. All execution used fresh/disposable projects and synthetic user roots. The review team made no remote writes, no implementation, no owner-profile writes, no new engine installs and no W3 work. The owner separately requested that the coordinator publish only this report after review; that documentation-only action is distinct from the source revision audited. Stop and await further owner approval.

