# Continuous Loop — Loop Systems Specification

Status: **planning specification**, 2026-12-19, owner delegation of the same day. It expands sections 4.1, 4.2, 4.7–4.12 of [CONTINUOUS_LOOP_PLAN.md](../CONTINUOUS_LOOP_PLAN.md) into implementable detail. Base `develop/v1.0.1` at `e3b6a22563342d90e61cc6dd326be8fd396ffb24`. New delegated defaults use **EXT-60–EXT-79**. Earlier IDs (EXT-01…EXT-18) keep their meaning. Numbers are tuning starting points. Measurement gates decide whether they stay.

Precedence: [V101-D01–D39](../DECISIONS.md) → [data contract C01–C16](../DATA_CONTRACT_LOCK.md) → [reuse lock R01–R08](../REUSE_ARCHITECTURE_LOCK.md) → [final W2 plan decisions](../../visual/reviews/w1-live-swap-windows/FINAL_W2_PLAN.md) → this file. If this file conflicts with any of those, the lock wins and this file is the defect.

Global rules that apply to every system below:

- **One authority.** Simulation (`game/application/simulation/simulation_host.gd`) owns combat. The reward/progression transaction (`game/application/composition/v101_conquest_rewards.gd`, `v101_profile_runtime.gd`) owns XP, wallet, items, claims. The checkpoint (`ProfileSaveStore.save_snapshot` via `MvpGame._checkpoint`) owns durability. None of the loop systems below adds a second one.
- **Controllers only propose.** Anything that "acts" in battle emits intents through `IntentSource.produce(query, snapshot)` (`game/application/simulation/intent_source.gd`). It never mutates actors, cooldowns or HP directly.
- **Menu commands use the existing scoped pattern:** `quote → request(expected_character, expected_revision) → confirm(action_id)`, as `quote_pack_salvage / request_pack_salvage / confirm_pack_salvage` in `game/application/composition/mvp_game.gd` do today. A stale revision, wrong character or double confirm is rejected with no mutation.
- **No real-time dependence inside the simulation.** All timers are simulation ticks (60 per simulated second, `FixedStepAccumulator`). HUD speed 1–4× changes delivered steps, never rules. One exception, owner approved 2026-12-23: the retry countdown (§1.6) runs in real seconds at every HUD speed; it has no effect on rules. Wall-clock time is used only by offline rewards (§8), outside the simulation.
- **Presentation is read-only.** HUD/menu code (`game/presentation/hud/*`, `game/presentation/screens/menu/menu_screen.gd`) renders read-model fields and calls commands. It never computes rewards, progress or eligibility.

---

## 0. Shared persistence plan

Today `game/persistence/v101_profile_save_codec.gd` has `SAVE_VERSION = 2` and a **closed envelope**: `ROOT_FIELDS` and `CHARACTER_FIELDS` are exact key sets, and unknown keys are rejected. Every new field therefore requires a version bump. Following the parent plan ("one versioned bump per phase"):

| Version | Phase | Adds |
|---|---|---|
| 3 | P0 | `character.loop.auto_skill` (EXT-02) |
| 4 | P1 | `character.loop` (director, bounties, chest queue, tutorial), `character.collection` (milestones, codex counters, titles), multi-area `world_progress.areas`, `settings.loop_schema = "loop_v1"` |
| 5 | P2 | class, skill ranks and slots, tactics grammar (see SKILLS_AND_WEAPONS.md and EXECUTION.md P2-WP11) |
| 6 | P3 | item instance `enhance_level`, `enhance_cogs_spent`, `locked`; `character.loop.merchant`; `character.loop.auto_salvage` |
| 7 | P4 | `character.loop.rift`, `character.loop.offline`, root `clock` (`last_seen_utc`, `max_seen_utc`) |

Version numbers follow the canonical roadmap in [EXECUTION.md](EXECUTION.md) §4 (one bump per phase, v3 in P0 through v7 in P4).

**Upgrade rule (EXT-60).** Decode accepts exactly the previous known version and normalizes it in memory. This mirrors how the codec already upgrades a known V2 record without `wallet_schema` (`decode`, codec line ~83). The upgraded profile is written only by the next successful checkpoint. Missing new fields get the documented defaults below; nothing is re-rolled, truncated or re-derived from history. V1 files remain ignored (D37). An unknown future version, or a partially present new block, fails validation with a recoverable diagnostic; it is never silently repaired. Every bump must keep the backup/quarantine behavior of `game/persistence/profile_save_store.gd` (`profile.json.tmp` → verify → promote, backup fallback).

**`world_progress` v3 → v4.** v2 and v3 have `{next_wave ≤ 30, conquest_complete, area_unlocks ⊆ {area_01, area_02}}`. v4 becomes:

```text
world_progress = {
  area_unlocks: ["area_01", ...],               # ordered, ⊆ area_01..area_08
  areas: { "<area_id>": { next_wave: int>=1, cleared: bool, boss_clears: int>=0 } },
  foundation_complete: bool                    # EXT-05: earned by the Area 03 boss, or kept from an older Warden clear
}
upgrade(v3): areas.area_01 = {next_wave: v3.next_wave, cleared: v3.conquest_complete,
                              boss_clears: 1 if v3.conquest_complete else 0}
             foundation_complete = v3.conquest_complete   # a durable Warden clear keeps its credit
```

**RNG streams (EXT-61).** Combat and loot keep their streams. `_loot_rng` is seeded `hash("%d|%d|loot" % [run_seed, attempt_id])` in `MvpGame._start_attempt`. Each new system gets its own stream so it cannot move an existing draw:

| Stream | Seed | Owner |
|---|---|---|
| elite | `hash("%d\|%d\|elite" % [run_seed, attempt_id])` | spawn-time elite promotion |
| bounty | `hash("%d\|%d\|bounty" % [run_seed, bounty_serial])` | bounty draw/reroll (menu side) |
| chest | `hash("%d\|%d\|chest" % [run_seed, chest_serial])` | Milestone Chest contents |
| merchant | `hash("%d\|%d\|merchant" % [run_seed, merchant_serial])` | offer generation |
| rift | `hash("%d\|%d\|rift\|%d" % [run_seed, attempt_id, floor])` | Rift affix choice, boss rotation offset |

Serial counters are persisted. A stream is created fresh from its seed for each use, never shared or advanced by another system.

---

## 1. Loop Director (EXT-01)

### 1.1 Player-facing behavior

Once the player presses **CONTINUE / START**, the game never sits still waiting for input. Wave clear → next wave. Boss clear → next area (or Farm). Death → countdown and retry. Repeated death → step back to a farmable area with a hint. The player can stop at any time with **RETURN TO MENU** (existing), which checkpoints as it does today.

Normal launch still lands on the Base menu (W2 DoD gate 1). The Director never starts a run by itself after the application launches. **Resume on launch** is a setting, default **OFF** (EXT-62).

### 1.2 Settings (per character, in `character.loop.director`)

| Setting | Default | Range |
|---|---|---|
| `auto_advance` | true | bool — move to the next area after a boss clear when the level gate is met |
| `auto_retry` | true | bool |
| `retry_limit` | 2 | 0–5 retries of the same Conquest wave before fallback |
| `retry_delay_ticks` | 180 (3 real seconds at every HUD speed, owner approved 2026-12-23) | fixed |
| `fallback_mode` | `best_farm` | `best_farm` \| `stay_menu` |
| `banner_ticks` | 600 (10 s) | fixed |

### 1.3 States

| State | Meaning | Simulation running |
|---|---|---|
| `IDLE_MENU` | In menu; Director inactive | no |
| `CONQUEST(a, w)` | Conquest of area `a`, wave `w < final` (includes existing intermissions) | yes |
| `BOSS(a)` | Final wave from the area catalog (wave 30 in Area 01 and wave 21 in Areas 02–03) | yes |
| `RETRY_COUNTDOWN(a, w, n)` | Player died; `n` = consecutive deaths on this wave; countdown visible | no (frozen death screen) |
| `FARM(a, c)` | Infinite Farm cycle `c` of area `a` | yes |
| `BOSS_REMATCH(a)` | Re-entering the final wave of a cleared area (bounties B04; EXT-63) | yes |
| `ADVANCE_BANNER(a→b)` | Overlay over `FARM(a, c)`; the farm keeps running | yes |
| `RIFT(f)` | Void Rift floor `f` (P4, §8.2) | yes |

### 1.4 Transition table

Inputs are events the existing code already publishes. `ConquestEvent.WAVE_COMPLETED` and `CONQUEST_COMPLETED` are handled in `MvpGame._on_phase5_pre_spawn`. Player death sets `app_state == AppState.FAILED`. Farm cycle completion comes from `ConquestRun`. Menu commands call `start_run / retry / return_to_menu`.

| # | From | Input | Guard | To | Side effects |
|---|---|---|---|---|---|
| T1 | IDLE_MENU | START pressed | area selectable (§1.5) | CONQUEST(a, next_wave(a)), or FARM(a, 1) if `a` is cleared and player chose Farm | existing `start_run` |
| T2 | CONQUEST(a, w) | WAVE_COMPLETED | w+1 < final(a) | CONQUEST(a, w+1) | existing checkpoint; reset `death_streak = 0` |
| T3 | CONQUEST(a, w) | WAVE_COMPLETED | w+1 == final(a) | BOSS(a) | checkpoint |
| T4 | BOSS(a) | CONQUEST_COMPLETED | — | FARM(a, 1) + ADVANCE_BANNER if gate(a+1) met | mark `areas[a].cleared`, `boss_clears += 1`, unlock a+1, milestone `ms.area_clear.a`; checkpoint |
| T5 | ADVANCE_BANNER(a→b) | banner timer ends | `auto_advance` and gate(b) | CONQUEST(b, next_wave(b)) | leave the farm at the current cycle boundary (never mid-cycle); checkpoint |
| T6 | ADVANCE_BANNER(a→b) | banner timer ends | not `auto_advance` | FARM(a, c) | banner closes; the "Go to Area b" button stays on the HUD goal chip |
| T7 | ADVANCE_BANNER(a→b) | "Go" pressed | gate(b) | CONQUEST(b, …) | as T5, at the next cycle boundary |
| T8 | CONQUEST/BOSS(a, w) | player died | `auto_retry` and n < retry_limit | RETRY_COUNTDOWN(a, w, n+1) | existing failed state; countdown chip with **Cancel** |
| T9 | RETRY_COUNTDOWN | countdown ends | — | CONQUEST/BOSS(a, w) | existing `retry()` (new attempt; no rewind) |
| T10 | CONQUEST/BOSS(a, w) | player died | n ≥ retry_limit or not `auto_retry` | FARM(best_farm(), 1) if `fallback_mode = best_farm`, else IDLE_MENU (death screen) | "Get stronger" hint (§3 goal list); `death_streak` kept for the hint |
| T11 | FARM(a, c) | cycle completed | — | FARM(a, c+1) | every 10 cycles: auto-claim completed bounties (§4.6), merchant counter += 1 (§7.3) |
| T12 | FARM(a, c) | player died | farm deaths in a row < 3 | FARM(a, c) restarts after countdown | — |
| T13 | FARM(a, c) | player died 3× in a row | a > area_01 | FARM(a−1, 1) | hint |
| T14 | any running | RETURN TO MENU | — | IDLE_MENU | existing checkpoint; Director state saved |
| T15 | FARM / IDLE_MENU | "Boss rematch" | `areas[a].cleared` | BOSS_REMATCH(a) | `ConquestDirector.begin(start_wave = final(a))`; rewards are normal boss rewards |
| T16 | BOSS_REMATCH(a) | CONQUEST_COMPLETED or death | — | FARM(a, 1) | no retry loop on rematch |

`best_farm()` is the highest cleared area whose band start ≤ level + 2. If none qualifies, it is the highest cleared area.

The owner confirmed two boundary cases on 21 December 2026. At T10, if no area has been cleared when retries run out, show the existing defeat screen with the Director inactive. At T13, a third consecutive death in Area 01 starts the usual countdown and retries Farm in Area 01.

### 1.5 Gates

`gate(b)` = `areas[b−1].cleared` **and** `level ≥ band_start(b)` (parent plan §4.3). The Director never bypasses it; it reads the same eligibility as the area selector (`game/application/world/world_selection_service.gd`).

### 1.6 Execution model

```text
# game/application/loop/loop_director.gd (new, RefCounted, application layer)
func on_step_events(events, app_state) -> void:
    # called from MvpGame after the step's reward staging, before the checkpoint
    _pending = _transition(_state, events)        # pure table lookup, no commands here
func on_frame_boundary() -> void:
    # called by MvpGame after _pending_checkpoint is processed
    if _pending and not _game.presentation_paused():
        _game._run_lifecycle_command(_pending.command)   # existing re-entrancy guard
        _pending = null
```

The Director never issues a command inside the event that produced it. This respects the existing `_run_lifecycle_command` rule that commands do not re-enter inside a rejecting event. The retry countdown is held in ticks, but the simulation is frozen at death, so while the death screen shows the Director counts **presentation frames in real seconds, 60 ticks per second at every HUD speed** (owner approved 2026-12-23). A 3 s countdown, including the farm one, lasts 3 s at 1× and at 4×, so **Cancel** stays reachable. It freezes while paused, and one long frame counts at most 0.25 s. The advance banner counts simulation ticks. The countdown has no effect on rules.

### 1.7 Events published (`event_published`)

`{type: "loop_transition", from, to, reason}`, `{type: "loop_retry_countdown", ticks_left, death_streak}`, `{type: "loop_fallback", from_area, to_area, hint_id}`, `{type: "loop_advance_banner", from_area, to_area, ticks_left}`.

### 1.8 Save (v4, `character.loop.director`)

```text
{ settings: {auto_advance, auto_retry, retry_limit, fallback_mode, resume_on_launch},
  last_state: "IDLE_MENU"|"CONQUEST"|"FARM"|"BOSS_REMATCH", last_area: "area_0x",
  death_streak: int 0..99 }
default-on-missing: settings as §1.2, last_state "IDLE_MENU", last_area = highest unlocked, death_streak 0
```

On reopen, CONTINUE resumes `last_state/last_area`. Conquest resumes from the persisted `next_wave`. That is existing behavior; the Director does not store wave progress of its own.

### 1.8a Edge cases

- **Death during the banner:** T12 applies to the farm. The banner is cancelled, and the area unlock stays committed.
- **Death in the same step as the boss kill:** the existing rule is "Kill the Warden and survive that step". If the player dies in that step, T4 does not fire, T8 applies, and the boss reward follows today's rules.
- **RETURN TO MENU during the countdown:** goes to IDLE_MENU and keeps `death_streak`.
- **Pause:** all Director timers freeze, because they are tick-based.
- **Speed change:** no rule effect.
- **Double "Go":** the second press finds `_pending` already set and is ignored.
- **Checkpoint failure on T4/T5:** the Director stays in FARM(a) and does not advance. The existing failed-checkpoint notice shows; nothing is lost.
- **Full Pack:** no effect on the Director. The drop stays on the arena floor (owner decision 2026-12-23): at most 20, oldest pushed out first, picked up by click or pick-up-all, kept across retry and Farm cycles in the same area, cleared on return to menu, area change and quit. Never saved.

### 1.9 Test oracles

1. Table test: every row T1–T16, including the "not taken" guard path.
2. Determinism: the same seed and settings give an identical transition log at 1× and 4× and across render cadences. Reuse the cadence-matrix harness.
3. Retry: deaths 1, 2 and 3 on wave 12 give retry, retry, fallback. With `retry_limit = 0` the first death falls back immediately.
4. Banner: `auto_advance` off/on, gate unmet (level too low) keeps FARM, "Go" during cycle executes at the cycle boundary.
5. Reopen in each persisted `last_state` resumes the correct area/mode. A v2 or v3 profile upgrades through the chain with defaults.
6. Checkpoint fault injection on T4 does not double-unlock and does not double-grant the milestone.
7. No command is issued re-entrantly. Assert `_run_lifecycle_command` is never on the stack during `on_step_events`.

---

## 2. Smart auto-skill (EXT-02) and Tactics (EXT-09)

### 2.1 Player-facing behavior

- **P0 (Base):** a HUD toggle **AUTO** next to the weapon skill button (`game/presentation/hud/skill_button.gd`). It is on by default for new characters. The weapon active then fires by itself. Q/click still works and is never blocked by AUTO.
- **P2 (Rank I):** the same toggle drives both class-active slots. The menu gets a **Tactics** screen with a preset choice and up to six custom rules.

### 2.2 One action-request seam

Today the manual active goes through `MvpGame.request_playtest_weapon_active(expected_scope)`. P0 routes manual and auto through **one** validation function, so neither can do something the other cannot. Auto emits a `weapon_active` intent from the player's `IntentSource`. The manual button enqueues the same intent kind for the next step. Simulation validates ownership, cooldown, state and queue/cancel legality (D29) and rejects it otherwise. Rejections are silent for auto and shown as a chip for manual.

### 2.3 Decision tick

Rules are evaluated every **6 simulation steps (10 Hz) (EXT-64)**, at steps where `tick % 6 == actor_slot % 6`, which spreads the work. Movement and normal attacks keep their per-step controller logic (`warrior_controller.gd`-style: sticky target, approach, attack when `cooldown_ticks == 0`). The rule pass only adds cast and retarget intents. Because the cadence is counted in ticks, 4× speed evaluates four times as often in wall time with an identical outcome.

### 2.4 Rule grammar

```text
rule      := { id: "r1".."r6", enabled: bool, when: [cond]{1..3}, then: action }
cond      := self_hp_below(pct 5..95 step 5)
           | self_hp_above(pct)
           | resource_at_least(n 0..100)                  # Rank I only
           | enemies_within(radius 30..200 step 10, count 1..10)
           | target_is(kind: "elite"|"boss"|"ranged"|"any")
           | target_hp_below(pct)
           | target_hp_above(pct)
           | slot_ready(slot: "weapon"|"class_1"|"class_2")
           | status_missing(self, status_id)              # only statuses that exist (R03)
action    := cast(slot)
           | retarget(mode: "nearest"|"lowest_hp"|"highest_hp"|"elite_first"|"boss_first")
           | hold(slot)                                   # suppress default auto-cast for this tick
           | stance(move: "close_in"|"kite")              # one decision tick of movement intent
```

All conditions in one rule are ANDed; OR is expressed with two rules. Numbers are integers so they compare deterministically on the integer snapshot.

### 2.5 Evaluation order

```text
every decision tick:
  snap = start-of-tick snapshot
  # pass 1: targeting
  for r in rules where enabled and r.then is retarget:  if all(r.when): set sticky target; break
  # pass 2: one cast or hold per slot
  used = {}
  for r in rules where enabled and r.then in (cast, hold, stance):
      if r.then.slot in used: continue
      if all(r.when) and legal(r.then, snap): emit(r.then); used.add(r.then.slot); if cast: break
  # pass 3: default auto-skill (if AUTO on) for slots not used/held
  for slot in [class_1, class_2, weapon]: if not used/held and default_rule(slot, snap): emit cast; break
```

At most **one cast intent per decision tick** (EXT-65). This avoids same-tick double casts that D29 queue rules would reject anyway. `legal()` is a read-only pre-check on the snapshot (ready, resource, target in authored reach). The simulation still decides.

### 2.6 Default auto rule (no custom rules)

Cast when the slot is ready **and** a valid target is inside the action's authored reach, with the per-family refinements from the parent plan:

| Family / slot | Default condition |
|---|---|
| Sword | target within reach |
| Wand | `boss_first` targeting; cast when target valid |
| Slingshot, Dagger | target HP above one normal hit (`target_hp_above(normal_dmg)` computed from the committed stat snapshot) |
| Gloves | target within 30-unit contact reach |
| Class AoE actives (data flag `aoe`) | `enemies_within(aoe_radius, 3)` or target is boss/elite |
| Class buffs (data flag `buff`) | `status_missing(self, buff)` and an enemy within 150 |
| Class defensives (data flag `defensive`) | `self_hp_below(50)` |

### 2.7 Presets (D26, EXT-66)

Ranged reach `R` is the authored normal reach (Slingshot 280, Wand per definition). For melee, reach is the contact range.

| Preset | Stand-off distance | Kite trigger | Kite move | Retarget default |
|---|---|---|---|---|
| Aggressive | ranged 0.6·R; melee contact | never | — | nearest |
| Balanced (default) | ranged 0.85·R; melee contact | HP < 35% **and** a melee enemy within 50 | back off 60 units, then resume | elite_first, else nearest |
| Defensive | ranged 1.0·R − 10; melee contact, step back 20 after each normal while HP < 60% | HP < 60% **and** any enemy within 70 | back off 90 units | lowest_hp within R |

Kiting is bounded by the arena bounds and the existing leash. If no legal retreat point exists, kiting is skipped that tick. The movement intent is still validated by the host. These presets are stored in the existing `tactical_rules.preference` (`aggressive|balanced|defensive`), a field that is already in the v2 schema.

### 2.8 Default custom rules per class (P2; "Reset to class default")

Slot names are generic. The class skill catalog binds which skill sits in `class_1/class_2`.

| Class | Rules |
|---|---|
| Base | r1: `target_is(boss)` → retarget boss_first |
| Warrior | r1: `self_hp_below(40)` ∧ `slot_ready(class_2)` → cast class_2 · r2: `enemies_within(90,3)` → cast class_1 · r3: `target_is(elite)` → cast weapon |
| Archer | r1: `enemies_within(60,1)` ∧ `self_hp_below(60)` → stance kite · r2: `enemies_within(120,3)` → cast class_1 · r3: `target_is(boss)` → cast class_2 |
| Wizard | r1: `resource_at_least(40)` ∧ `enemies_within(80,3)` → cast class_1 · r2: `enemies_within(50,2)` → cast class_2 · r3: `target_is(boss)` → retarget boss_first |
| Brawler | r1: `resource_at_least(60)` → cast class_1 · r2: `self_hp_below(45)` → cast class_2 · r3: `target_hp_below(20)` → retarget lowest_hp |
| Assassin | r1: `target_is(elite)` → cast class_1 · r2: `target_hp_below(30)` → cast class_2 · r3: `enemies_within(40,3)` ∧ `self_hp_below(50)` → stance kite |

### 2.9 UI — Tactics screen (menu only; EXT-67)

- **Layout.** Top: preset segmented control. Middle: six rule rows, each `[toggle] [cond chip][cond chip][cond chip] → [action dropdown] [↑][↓][🗑]`. Bottom: **Reset to class default** and **Save**.
- **Chip editor.** Clicking a chip opens a two-step picker: condition type, then value via a stepper with the ranges from §2.4. Invalid combinations are greyed out, for example `resource_at_least` on Base.
- **Feedback.** Each row shows "matched N× last run", read from a telemetry counter in the read model. It is not saved.
- **In battle.** Only the preset can change, through a HUD cycle button. The new preset applies at the next decision tick and is written to the trace as a timed input. Full rule editing is menu-only in P2.
- **Commit.** Save uses the scoped command `set_tactics(rules, expected_character, expected_revision)`. Validation happens in the codec (`_validate_tactics`, extended for v5 rule dictionaries: max 6 rules, max 3 conditions, value ranges).

### 2.10 Save

`tactical_rules = {preference, custom_rules: [rule…]}` already exists. v5 (P2) tightens its validation to the grammar above. The AUTO toggle is stored as `character.loop.auto_skill: bool`, default `true` for new characters, and `true` when upgrading to v3 in P0 (EXT-02 default ON).

### 2.11 Edge cases

- **Live weapon swap:** the auto rule reads the committed family at the decision tick. A swap pending at the action boundary is not anticipated.
- **Target dies between decision and execution:** the intent is rejected by the simulation. The next decision tick retries.
- **Manual press on the same tick as auto:** both enqueue the same intent kind; the queue de-duplicates by slot, and one action starts.
- **Stun of the player:** not in scope (no player stun primitive). Rules see `can_act = false` and emit nothing.

### 2.12 Test oracles

1. Grammar validation: limits, ranges, unknown condition or status rejected, v2 `custom_rules: []` accepted.
2. Evaluation order: retarget-before-cast, first-match-wins, one cast per tick, `hold` suppresses the default.
3. Auto and manual equivalence: the same intent sequence gives the same trace.
4. Cadence matrix: identical cast ticks at 1×–4× and 30/60/144 render.
5. Presets: kite trigger thresholds at boundary HP values (34/35/36%); bounded retreat at the arena edge.
6. Class defaults load per class. Reset restores them.
7. Rejected illegal intents cause no state change.

---

## 3. Next-goal HUD

### 3.1 Behavior

A single **goal chip** in the combat HUD status row (`combat_hud.gd build_status`) and on the menu's right column. It shows one line, for example "Lv.12 in ~3 min", "Bounty: 18/40 Spitters", "Area 03 unlocks at Lv.20 (2 levels)", or "2 attribute points to spend". Hovering or focusing it lists the top three goals. Clicking an actionable goal opens the relevant screen (attributes, bounty board, chest queue, area select).

### 3.2 Candidates and priority (EXT-68)

Priority classes are sorted first by class, then by ETA, then by a fixed tie order:

| Class | Candidates | ETA |
|---|---|---|
| A — actionable now | unspent attribute points; unspent skill points (Rank I); claimable bounty; unopened chest; area unlocked but not entered; promotion available (Lv.30 + Foundation) | 0 |
| B — imminent | any B/C/D goal with ETA ≤ 120 s | computed |
| C — session | best bounty by completion fraction; next mastery milestone (8/15/25…) for the held family | computed |
| D — long | next level; next area gate; next codex title | computed |

In combat, Class A goals that need the menu show as a small badge, not as the main line. The main line then uses B–D, because the player cannot act on A without leaving the fight.

```text
rate_kills  = kills in the last 600 simulated ticks window, per tick  (rolling, presentation-side read model)
rate_xp     = xp_x100 earned in the same window, per tick
eta(level)  = (xp_to_next_x100) / max(rate_xp, ε) / 60 / time_scale      # seconds of wall time at current speed
eta(bounty) = remaining / max(rate_of_matching_events, ε)
eta(gate)   = Σ xp to band_start / rate_xp
```

ETAs are presentation-side estimates from the existing read model (`mvp_combat_read_model.gd`). They are labelled "~" and never feed rules. Recompute at most once per second of wall time, and when the read-model revision changes. Never recompute per step (the W2 lesson: no per-tick UI rebuild).

### 3.3 Events, save and tests

- No save: the goal chip is derived.
- Event: `{type: "next_goal_changed", goal_id}` for telemetry only.
- Tests: ordering across classes A–D; combat hides A as a badge; ETA is "∞/—" when the rate is 0; no rebuild more than 1 Hz (count via the `[PERF_WORK] ui_rebuilds` counter).

---

## 4. Bounty Board (EXT-15)

### 4.1 Behavior

The menu has a **Bounties** button with a badge for claimable bounties. It opens a panel with three cards, each showing template text, progress bar, reward and **Claim** / **Reroll (25 gold)**, plus a chest queue strip with up to 5 chests and an **Open** button. During combat a compact progress line shows in the goal chip (§3).

### 4.2 Template catalog (EXT-69)

`band` = area index 1–8 of the bounty's target area. `T` = the template's reward minutes, used in §4.4. Base characters only draw Base-eligible templates (✓B). Rank I templates (✓R) unlock after promotion. Phase-gated templates appear only once the feature exists.

| ID | Text | Parameters | Progress source | T (min) | Avail. |
|---|---|---|---|---|---|
| B01 hunt_archetype | Kill N {archetype} in {area} | N = 30 + 10·band | lethal kill receipts with matching definition and area | 6 | ✓B ✓R |
| B02 hunt_area | Kill N enemies in {area} | N = 100 + 25·band | kill receipts in area | 7 | ✓B ✓R |
| B03 elite_hunter | Defeat N elites | N = 2 + ⌊band/3⌋ | receipts flagged elite | 8 | ✓B ✓R (P1) |
| B04 boss_slayer | Defeat {area boss} | 1 | boss CONQUEST_COMPLETED or rematch | 6 | ✓B ✓R, area cleared |
| B05 unbroken | Clear N waves in a row without dying | N = 5 | WAVE_COMPLETED without intervening death | 5 | ✓B ✓R |
| B06 swift_cycle | Finish a Farm cycle in {area} within S sim-seconds | S = 50 | cycle start→end ticks ≤ S·60 | 5 | ✓B ✓R |
| B07 farm_cycles | Complete N Farm cycles in {area} | N = 5 | cycle completion | 6 | ✓B ✓R |
| B08 salvager | Salvage N items | N = 3 + ⌊band/2⌋ | committed salvage transactions | 4 | ✓B ✓R |
| B09 mastery_drill | Earn M Mastery XP with {held family} | M = 50% of that family's next mastery threshold gap | mastery grants (original battle XP only) | 7 | ✓B ✓R |
| B10 experience | Earn X character XP | X = XP of 6 min at the current measured rate, min 50 × M(area) | XP grants (not offline, not reserve release) | 6 | ✓B ✓R |
| B11 prospector | Collect G gold from enemies | G = 6 min of measured gold, min 30 × M(area) | wallet credits from kill receipts | 6 | ✓B ✓R |
| B12 armory_trial | Get 20 kills each with K different families | K = 3 | receipts attributed to family (accepted action) | 8 | ✓B only |
| B13 skill_finisher | Kill N enemies with a weapon active hit | N = 20 + 5·band | lethal receipts whose origin action is an active | 6 | ✓B ✓R |
| B14 splash_master | Kill N enemies with the mastery Lv.8 secondary hit | N = 10 | lethal receipts from the secondary hit | 6 | ✓B ✓R, mastery ≥ 8 |
| B15 class_rhythm | Cast class actives N times | N = 40 | accepted class action starts | 5 | ✓R |
| B16 multi_kill | Kill 3+ enemies within 30 ticks, N times | N = 5 | receipts grouped by tick window | 7 | ✓B ✓R |
| B17 frontier | Reach wave W in {uncleared area} | W = next_wave + 5 (cap at final) | WAVE_COMPLETED | 8 | ✓B ✓R, area uncleared |
| B18 newcomer | Kill N of the newest archetype in the highest unlocked area | N = 25 | receipts | 5 | ✓B ✓R, band ≥ 2 |
| B19 refiner | Enhance items N times | N = 2 | committed enhancement | 4 | P3 |
| B20 riftwalker | Reach Rift floor F | F = best_floor + 3 | floor clears | 10 | P4 |

### 4.3 Draw algorithm

```text
draw(character, slot_index):
  rng = stream("bounty", bounty_serial++)
  area = weighted_pick(unlocked areas, weight = 3 for highest unlocked, 2 for second, 1 for others)
  pool = templates where available(character, area) and id not in active_ids and id != last_rerolled_id
  t    = weighted_pick(pool, weight = template.weight)  # default weight 10; B04/B17 = 15 when eligible; B12 = 20 for Base Lv<15
  params = t.params(area, character)                   # integers; measured-rate params use the ledger's rate at draw time
  return {bounty_id: "bty_%d" % bounty_serial, template: t.id, area, params, progress: 0,
          target: N, state: "active", reward: reward(t, area)}
```

Measured-rate parameters (B10/B11) read the last persisted best farm rate (§8.1). If none exists yet, they use `max(50 XP, 30 gold) × M(area)` of the target area (§4.4): 50 / 90 / 150 XP and 30 / 54 / 90 gold in Areas 01–03 (owner balance decision 2026-12-23). Rewards are unchanged, and a card already saved keeps the target it was drawn with.

### 4.4 Reward formula (EXT-70)

```text
M(area)      = area reward multiplier (1.0, 1.8, 3.0, 3.0, 3.6, 4.2, 4.8, 5.4)   # EXT-04
gold(T,area) = round(T × 25 × M(area))
cogs(T,area) = round(T × 5  × M(area))
```

M(area) started as the parent plan's area XP multiplier. P1-WP13 retuned the kill XP multipliers of Areas 02 and 03 to 1.2 and 1.8; M(area), used by bounties and milestones, did not change. XP-counting bounties in those areas therefore take about 1.5 to 1.7 times as many kills as before.

The rates come from the locked W2 currency tables (EXT-60 derivation): small gold 30% × avg 2 = 0.6 per kill, cog 10% × 1 = 0.1; large gold 40% × 3.5 = 1.4, cog 20% × 2 = 0.4. A Wave-20 Farm cycle (22 small + 3 large) pays about 17.4 gold and 3.4 cogs per cycle. At 0.6 kills/s that is about 25 gold/min and 5 cogs/min in Area 01. So T minutes of farming pays about the same as a bounty of T. Areas 02–08 scale enemy currency by `M(area)` (EXT-71). This extends the W2 per-enemy currency tables to new areas only; Area 01 values are unchanged.

**Milestone Chest:** every 5th claimed bounty (`claimed_total % 5 == 0`) pushes one chest.

### 4.5 Chest queue

- Capacity 5 (parent plan). A chest is `{chest_id, band, source: "bounty"|"milestone"}`.
- If the queue is full, `pending_chests` increments. Pending chests enter the queue as slots free up. Nothing is lost (parent plan fix).
- **Open** is a menu command that needs one free Pack slot, otherwise it is rejected with a "Pack full" reason. Opening rolls one **Silver** item from the band's area pool with the `chest` stream. Affix count follows the W2 new-item lock (Silver = 1). It is never Gold, because Gold is boss-only (W2 lock). From P3 it also adds 1 Skill Book fragment.
- The roll happens at **open** time, inside the open transaction (roll once, D08).

### 4.6 Claim transaction

```text
claim(bounty_id, expected_character, expected_revision):
  reject if revision stale | character mismatch | bounty.state != "complete" | bounty_id in claimed_ids
  stage on a profile copy (same pattern as V101ProfileRuntime._commit_menu_update):
     wallet += reward (bounded u53, as _salvage_wallet_credit does)
     claimed_ids.append(bounty_id); claimed_total += 1
     if claimed_total % 5 == 0: chest_queue push or pending_chests += 1
     replace slot with draw()
  validate → commit → checkpoint
```

**Auto-claim.** The Director does this every 10 Farm cycles and on RETURN TO MENU. It uses the same function with the current revision, so it is not a separate path. `claimed_ids` is pruned to the last 64 entries. Bounty ids are monotonic and the replacement always uses a new serial, so a pruned id can never come back as active.

### 4.7 Progress accounting

Progress is credited **only from the same staged reward transaction** that pays XP for a kill (`V101ConquestRewards.stage`), keyed by the receipt's claim id. One lethal receipt therefore advances a bounty at most once, and it is durable exactly when the XP is durable (same checkpoint). Salvage and enhancement are credited inside their own transaction: the menu commit, or for in-run salvage the in-memory run publication (durable at the next checkpoint).

### 4.8 Reroll

25 gold, menu-only, only for `state == "active"`. Uses the same stage/commit pattern. The new draw excludes the rerolled template (`last_rerolled_id`).

### 4.9 Save (v4, `character.loop.bounties`)

```text
{ serial: int, active: [bounty]{3}, claimed_ids: [str]{≤64}, claimed_total: int,
  chest_serial: int, chest_queue: [chest]{≤5}, pending_chests: int, last_rerolled_id: str }
default-on-missing (v3 → v4 upgrade): serial 0, active = 3 fresh draws performed at first menu
open after upgrade (not during decode — decode never draws), others zero/empty
```

### 4.10 Edge cases

- Double Claim: the second request finds the bounty already claimed and is rejected.
- A claim from a stale panel (revision changed by an auto-claim) is rejected, and the panel refreshes.
- A crash after the kill but before the checkpoint loses both the XP and the bounty progress together. That is consistent.
- An area becomes unavailable: impossible, since areas never relock.
- The B12 family check uses the accepted-action family (W2 mastery attribution rule), never the weapon held at impact.

### 4.11 Test oracles

Draw determinism by serial; no duplicate templates among the active three; the reward formula per area; the claim/double-claim/stale revision; the 5th-claim chest; chest queue overflow → pending → drains; Open with a full Pack rejected and the queue unchanged; progress once per receipt under replay; fault injection between stage and commit; v2 upgrade does not draw during decode.

---

## 5. Milestones (EXT-16)

### 5.1 Rules

- Every milestone has a stable id and is granted **once per character**. Granted ids are stored in `character.collection.milestones` (a sorted set).
- Grants happen in the transaction that satisfies the condition. That is the reward stage for kills, levels, mastery and area clears, the salvage transaction (menu commit or in-run publication), or the menu commit for enhancement.
- **Skill-point total stays 55 by Lv.80.** Level SP is +1 per level from Lv.31, which is 50 by Lv.80. Milestones give exactly **5 SP**: one per first Rank I area boss clear (Areas 04–08). That gives 55. No other milestone grants SP. The level SP themselves are part of level-up, not milestones.
- Rank I SP milestones only pay SP when the character is Rank I at grant time. Rank I areas require Rank I, so this always holds. The check exists to protect against corrupt data.

### 5.2 Catalog (EXT-72)

`M(a)` is the area multiplier. Gold and cog values are integers.

| ID pattern | Condition | Reward |
|---|---|---|
| `ms.first_kill.<enemy_id>` (18: grunt, swarmer, brute, hollow_warden, spitter, mire_matron, shieldbearer, quarry_colossus, splitter, ember_khan, totem, abbess_of_tides, charger, gearwright, caster, weeping_stag, phaser, herald_of_the_void) | first authoritative kill | gold 20·M(area), codex page "seen" |
| `ms.area_clear.area_01` … `area_03` | first boss clear | gold 150·M, cogs 30·M, title "Cleared: {area}" |
| `ms.area_clear.area_04` … `area_08` | first boss clear (Rank I) | gold 150·M, cogs 30·M, **+1 SP**, title |
| `ms.level.10/20/30/40/50/60/70/80` | reach level | gold 50·L, cogs L/2; Lv.30: title "Foundation"; Lv.80: title "Threshold" |
| `ms.foundation` | Lv.30 + Foundation clear (promotion eligible) | cogs 50, title "Ready to Rank" |
| `ms.rank1` | promotion committed | gold 500, title = profession name |
| `ms.mastery.<family>.8/15/25` | mastery level reached in that family | cogs 10/25/50 |
| `ms.first_silver`, `ms.first_gold` | first Silver / Gold item admitted to the Pack | cogs 10 / 50 |
| `ms.first_salvage` | first salvage committed | gold 20 |
| `ms.enhance.5/8/10` (P3) | first item reaching +5/+8/+10 | cogs 20/40/80 |
| `ms.bounty.10/50/100/250` | claimed_total reaches | gold 100/400/800/1500; 100: title "Hunter" |
| `ms.elite.10/100` | elite kills | cogs 20/100 |
| `ms.rift.10/25/50/100` (P4) | best floor | cogs 50/120/250/500; 50: title "Riftborn" |
| `ms.codex.area_<n>` (P3) | all area pages at "studied" | title "{area} Scholar" |

### 5.3 Events and UI

`{type: "milestone_unlocked", id, reward}` shows a toast chip (`toast_strip.gd`) with a 4 s banner. The menu gets a **Milestones** tab listing done and next items, with progress where it is countable.

### 5.4 Save, tests

- Save (v4): `collection.milestones: [id]`. Default-on-missing: derive **only** facts that v2/v3 already record durably, namely `ms.area_clear.area_01` if `conquest_complete`, and `ms.level.10/20/30` from the level. These are inserted **without paying rewards**, because v2 characters never earned them and the grant would be retroactive. Codex first-kills cannot be derived, so they start unseen.
- Tests: the sum of SP over a full simulated Lv.1→80 run is exactly 55; each id is granted once under a duplicated-receipt replay; upgrade inserts derived ids with zero payout; area clear and SP happen in the same transaction as the boss clear.

---

## 6. Codex

### 6.1 Pages

- **Enemy pages:** 18 (the list in §5.2). Stages:
  - **Seen** on the first kill: name, art, base stats.
  - **Studied** at 50 kills: abilities, wave range, currency group.
  - **Mastered** at 500 kills (bosses: 1/5/20 kills): the full drop table for that area/enemy, including quality weights.
- **Item pages:** one per item template, unlocked on first admission to Pack or Stash. Shows observed roll ranges (min/max seen) and enhancement caps. They are read-only views of the authored template, never invented numbers.
- **Area pages:** 8. Waves, archetypes, boss, the "Drops here" list (target farming, D35) and the player's best Farm rate there.

### 6.2 Titles

Cosmetic only (parent plan: no stat power from the codex). They come from milestones (§5.2) and from completing an area's pages at Studied. The player selects one active title in the menu header. Titles carry no stat, loot or XP effect, and validation rejects any content that tries to attach one (R-lock: no hidden stat path).

### 6.3 Save and tests

- Save: `collection.codex = {kills: {enemy_id: int ≤ 1e9}, items_seen: [template_id], titles: [id], active_title: id|""}`. In v4 this holds the kill counters only. `items_seen` and titles arrive with the v6 Codex UI.
- Counters are credited in the same reward stage as the kill, keyed by receipt.
- Tests: thresholds at 49/50/499/500; boss thresholds; titles have no effect on the StatCalculator output (property test over random profiles); replay safety.

---

## 7. Enhancement, salvage, Void Merchant, auto-salvage, Gear Score

### 7.1 Enhancement (EXT-12)

- **Where:** the Pack popup, on a selected item (equipped or unequipped), shows an **Enhance** button. It is menu-only, outside an active battle. That follows the EQUIPMENT_PLAN rule of gear changes only at a safe committed boundary.
- **Caps:** Bronze +5, Silver +8, Gold +10.
- **Effect:** each level adds +4% of the item's rolled **main** stats, floored once per stat. The value is `main × (100 + 4·lvl) / 100` with one integer floor. Affixes are unchanged. Stats recompute once at commit (EQUIPMENT_PLAN step 4).
- **Cost** to go from level n−1 to n: gold `20·n²·Fg`, cogs `12·n·Fc`, with tier factors T1 1/1, T2 2.5/3, T3 3/7 (canonical: [WORLD_AND_LOOT.md](WORLD_AND_LOOT.md) EXT-59, which balances the economy). A T1 item +0→+10 costs 7,700 gold and 660 cogs.
- **Outcome:** deterministic. It never fails, never downgrades and never destroys.

```text
quote_enhance(id, char, rev)  -> {from, to, cost_gold, cost_cogs, stat_preview}   # read-only
request_enhance(id, char, rev) -> action_id      # scoped, like request_pack_salvage
confirm_enhance(action_id):
  re-validate scope and revision; reject if cap reached or wallet short
  stage: wallet -= cost; item.enhance_level += 1; item.enhance_cogs_spent += cost_cogs
  if equipped: recompute committed stats once; publish gear cue after commit
  commit → checkpoint; milestone ms.enhance.* and bounty B19 in the same stage
```

**Salvage interaction** (owner confirm, as in the parent plan): payout = the locked table (Bronze 1+1, Silver 2+2, Gold 3+3) **plus** `floor(enhance_cogs_spent / 2)` cogs. Salvage takes an unequipped Pack item, in the menu or during a run (owner decision 2026-12-23): Bronze on one click, Silver and Gold with confirmation; equipping stays locked in combat. Its transactions are the existing `menu_salvage_pack` and `run_salvage_pack` with the extra term added.

**Save (v6):** item instance `enhance_level: 0..cap`, `enhance_cogs_spent: 0..1e6`, `locked: bool`. Default-on-missing is `0, 0, false`. Existing rolls and bytes of pre-policy items are preserved (W2 lock "do not reroll, truncate or rewrite"). The item wire codec `game/persistence/v101_item_wire_codec.gd` gets the fields under the v6 envelope.

### 7.2 Gear Score (EXT-73; D30 hook)

```text
item_power(i) = PATK_i + MATK_i + PDEF_i + MDEF_i + floor(HP_i / 10)
   where X_i = the item's own committed contribution (main after enhancement + affixes),
   taken from the same TypedStatContribution list the StatCalculator consumes
   (V101ProfileRuntime.contributions) — no second formula
gear_score    = Σ item_power over the 8 equipped slots
```

Gear Score is display only in this plan. It is shown in the menu header and in Pack compare (Δ GS). It feeds the auto-salvage filter, and later the Rank II gate (D30, future).

### 7.3 Void Merchant (EXT-13)

- **Unlock:** Area 02 first clear.
- **Refresh:** every 10 completed Farm cycles (counter in the Director, T11), or manually for 50 gold. A refresh increments `merchant_serial` and regenerates all 4 offers.

| Slot | Offer | Price |
|---|---|---|
| 1 | One item from the highest unlocked area's pool, quality Bronze 75 / Silver 25 (never Gold), fully rolled at **offer creation** and shown exactly | Bronze 60·Fg, Silver 200·Fg gold (Fg = tier gold factor, WORLD_AND_LOOT.md EXT-59) |
| 2 | Skill Book fragment ×1 (Rank I only; Base sees Bronze item #2 instead) | 400 gold (WORLD_AND_LOOT.md §6) |
| 3 | Bounty reroll token (one free reroll; stack ≤ 3) | 25 gold |
| 4 | Wave-skip service: the next Conquest run of a chosen cleared area starts at wave 10 | 40·M gold |

- **Purchase:** scoped request/confirm. It needs a Pack slot for items, then stages a wallet debit and creates the instance from the stored roll payload. A new instance id is allocated at purchase. This is roll-once: the payload was rolled once and the id binds at creation into the profile (D08). The offer is then marked sold.
- **Save (v6):** `loop.merchant = {serial, cycles_since_refresh, offers: [offer]{4}, reroll_tokens, wave_skip: area_id|""}`.

### 7.4 Auto-salvage filter (EXT-14)

- **Setting:** off by default. "Auto-salvage new Bronze items whose item_power is lower than the equipped item in the same slot."
- **Applies at reward admission** (inside `V101ConquestRewards.stage`) to newly dropped Bronze items only. It never touches Silver or Gold, equipped items, items with `locked = true`, or items already in the Pack or Stash.
- **The item is created then salvaged in the same staged transaction:** an instance id is allocated, salvage is recorded, and the locked payout is credited. It is never in the Pack, so it cannot be lost to a race.
- **Full Pack:** with the filter on, a qualifying incoming Bronze is salvaged instead of lost. That is strictly better for the player and pays only the locked salvage values. Non-qualifying drops go to the arena floor like any other full-Pack drop (owner decision 2026-12-23).
- A log line "auto-salvaged N items (+g/+c)" appears per wave in the toast strip.

### 7.5 Test oracles

Enhancement cost and stat math at every level and cap; floor once; equipped recompute once; insufficient wallet, stale revision, double confirm; salvage refund term; pre-policy items unchanged byte-for-byte after a v4→v6 upgrade and reopen; Gear Score equals the sum of the StatCalculator item contributions; merchant offers deterministic by serial; purchase with a full Pack rejected; no Gold ever offered (property test); auto-salvage never touches Silver/Gold/locked/equipped; full Pack plus filter salvages instead of losing; no duplicate payout under replay.

---

## 8. Offline rewards (EXT-18) and Void Rift (EXT-17)

### 8.1 Offline rewards (P4)

**Rate source.** `loop.offline.best_rate` holds the median of the last 5 completed, uninterrupted Farm cycles in the area with the highest XP per tick farmed so far, stored as integers per 1,000 ticks:

```text
best_rate = {area_id, xp_x100_per_kt, gold_per_kt, cogs_per_kt, samples: [cycle rates]{≤5}}
cycle rate = cycle reward / cycle ticks × 1000          # ticks, so HUD speed does not inflate it
```

**Clock.** Profile root `clock = {last_seen_utc, max_seen_utc}` (unix seconds) is written by every checkpoint. The values are `now_utc` and `max(max_seen_utc, now_utc)`.

**Grant on reopen**, before the menu is interactive. It applies to the `last_character_id` character only.

```text
now     = Time.get_unix_time_from_system()
anchor  = max(last_seen_utc, max_seen_utc)
elapsed = now - anchor
if elapsed < 60 or now < max_seen_utc - 300: grant nothing (clock rolled back or too short)
elapsed = min(elapsed, 8 * 3600)
ticks   = elapsed * 60
grant.xp_x100 = floor(0.5 * best_rate.xp_x100_per_kt   * ticks / 1000)
grant.gold    = floor(0.5 * best_rate.gold_per_kt      * ticks / 1000)
grant.cogs    = floor(0.5 * best_rate.cogs_per_kt      * ticks / 1000)
grant_id = "offline|%d" % anchor      # once per anchor; stored in reward_claim_ids scope
```

The grant flows through the **normal progression path**. Level-ups and their attribute/skill points are granted normally. At a rank cap, XP goes to the bounded EXP Reserve (D32). It grants **no Mastery** (D32: mastery only from original battle XP), no items, no bounty or codex progress, and no loot rolls. Level milestones may fire, because they reward reaching a level, not the action. The grant is committed, then checkpointed. A "While you were away" panel shows elapsed time (capped), XP, gold, cogs, level-ups and the "50% of best Farm rate" note.

Clock-jump policy: rolling the clock forward is capped at 8 h. Rolling it back gives zero. Rolling forward, granting, then rolling back and forward again only counts time beyond `max_seen_utc`.

**Save (v7):** root `clock`; `loop.offline = {best_rate, last_grant_id}`. Default-on-missing: no rate, so the first reopen grants nothing; clock is set to now on first write.

**Tests:** fake clock injection (the clock is read through a small adapter so tests can feed it); cap at exactly 8 h; rollback; repeated reopen without play grants once; reserve at cap; no mastery delta; no grant without a rate; multi-character profile grants only to the last selected character.

### 8.2 Void Rift (EXT-17, P4)

- **Unlock:** Area 08 boss (Herald of the Void) first clear. Entered from the area select card **Void Rift** via the Director state `RIFT(f)`.
- **Floor content:** one wave built from the Area 08 Wave-20 composition. Scaling is HP × (1 + 0.06·(f−1)) and ATK × (1 + 0.04·(f−1)), additive per floor and applied once with integer rounding, on the Area 08 base rows.
- **Boss floors:** every 10th floor is a boss floor. The boss rotation is Warden, Matron, Colossus, Khan, Abbess, Gearwright, Stag, Herald, repeating, with the starting offset from the `rift` stream of floor 10. The boss gets the same floor scaling.
- **Affixes:** at floors 5, 10, 15 and 20, add one distinct elite affix (Hasted, Armored, Vampiric, Volatile; order drawn from the `rift` stream) to **all** non-boss enemies. From floor 25, every 5 floors one affix's intensity rises +25%, round-robin.
- **Between floors:** an intermission of 120 ticks with the existing 30% heal (`WaveFixture.HEAL_PCT`). A death ends the run. There is no retry inside the Rift; the Director goes back to FARM(area_08).
- **Checkpoints:** a run may start at any multiple of 10 + 1 that is ≤ `best_floor` + 1. The `best_floor` record is per character.

| Reward | Rule |
|---|---|
| XP | normal Area 08 enemy XP × 5.4 (to Reserve at cap); Mastery from battle XP as usual |
| Currency per floor clear | gold 20 + 5f, cogs 2 + ⌊f/2⌋ |
| Equipment | Area 08 enemy gates; boss floors: boss gate 100%, Bronze/Silver/Gold weights 30/20/5 from floor 10 (**owner confirm**, parent plan) |
| Class Fragment | 1 per boss floor ≥ 20 cleared (Rank II hook, D30; not consumable in V1.0.1) |

- **Save (v7):** `loop.rift = {best_floor, runs, fragments}`. Default: zeros.
- **Tests:** scaling math at f = 1/10/50; affix schedule determinism; boss rotation; start-floor validation; death ends the run; reward totals per floor; reserve at cap.

---

## 9. Performance work (P0)

### 9.1 Problem and measurement first

W2 shows 40–85 ms frame spikes on per-kill reward work and wave-boundary saves (wiki `w2-progress.md`). Before changing code, add two fields to the existing `[PERF_WORK]` line in `game/presentation/telemetry/playtest_performance_sampler.gd`: `reward_stage_peak_ms` and `checkpoint_peak_ms`. Then capture the baseline: Area 01 Wave 25–29, 4× speed, 10 minutes, same scene, RTX A1000 setup, exact SHA. The `[PERF]` line already reports `p95_ms`, `p99_ms`, `max_ms` and `hitches_over_33ms`.

### 9.2 Reward staging

Today each step's kills go through `V101ConquestRewards.stage(profile, items, claims, …)` on a profile copy. The likely cost is copying and validating the whole profile per staged reward. That must be confirmed by the new peak field before acting.

Design (EXT-74):

- **One stage per step.** All lethal receipts of a step are staged in one call (already the shape of `apply_conquest_rewards(result, …)`), with one copy and one validation per step, never per kill.
- **Delta staging.** Stage into a small `RewardDelta` (xp_x100, wallet, item admissions, claim ids, bounty/codex counters), validate the delta against the current read model, and apply it in place. A full-profile validation then runs only at checkpoint time, on the snapshot being written.
- **Authority and timing are unchanged.** Level-up still applies at the same step boundary as today. Determinism traces must be byte-identical before and after.

### 9.3 Asynchronous atomic save (EXT-75)

```text
main thread at the checkpoint boundary (unchanged trigger: _pending_checkpoint):
   snapshot = deep_copy(profile) ; revision = r            # O(profile) copy only
   if writer.busy: writer.next = (snapshot, r); return     # coalesce: latest wins
   writer.start(snapshot, r)
worker (WorkerThreadPool task):
   json = JSON.stringify(snapshot) ; ProfileSaveStore.save_snapshot(...)   # temp → verify → promote, backup
   post result to main via call_deferred
main on result:
   durable_revision = r if succeeded ; else show existing checkpoint-failed notice, keep dirty flag
   if writer.next: start it
```

- **Single writer.** At most one in flight. A newer request coalesces with the older one, never runs in parallel. That keeps the existing one-writer save lease intact.
- **Quit and focus checkpoints** (`request_quit_checkpoint`, `request_focus_checkpoint`) wait for the in-flight write, up to 2 s, then run synchronously. This keeps "Return/autosave" semantics.
- **Death/failed checkpoints and promotion or menu salvage transactions** stay synchronous (in-run salvage writes nothing itself), because the UI waits on their result (existing `_v101_death_checkpoint_failed` handling). Only wave and step boundary checkpoints go async.
- **Crash during write:** existing temp/backup recovery applies. Fault-injection tests kill the worker at each stage.

### 9.4 Gate

On the same scene and speed, `p99_ms ≤ 16.7` and `hitches_over_33ms == 0` over 10 minutes, `reward_stage_peak_ms ≤ 2`, `checkpoint_peak_ms` (main thread) ≤ 4. Determinism traces are identical. Cold reopen after a forced kill mid-write recovers the last durable revision. A physical iGPU result is reported separately, or NOT_RUN (Milo owns it).

---

## 10. Onboarding: the first 30 minutes

The timeline assumes 1× speed with the authored Area 01 schedule and XP table (1 / 1.5 / 4 XP). Level and wave numbers come from the W2 pacing arithmetic: Wave 1 = 3 XP, Lv.1→2 = 24 XP, Wave 29 clear = Lv.8 + 100 XP. Minutes are estimates to be checked in the P1 playthrough.

Tutorial prompts are one-shot hints stored in `character.loop.tutorial_seen` (v4, default `[]`). Each one is a small anchored callout with **Got it**. They never pause the simulation, except the two marked ⏸ (menu prompts, simulation not running). Skipping all is a setting.

| Time | What happens | Prompt (id) |
|---|---|---|
| 0:00 | Fresh profile → Base menu. The Pack holds five Lv.1 Bronze weapons (existing). | ⏸ `tut.open_pack`: "Open your Pack and equip a weapon." |
| 0:20 | Pack popup; the player equips one weapon. | ⏸ `tut.equip`: "Each weapon fights differently. You can swap any time." |
| 0:40 | START. Wave 1: 3 Grunts. Normal attacks are automatic. | `tut.auto_attack`: "Your character attacks on its own." |
| 0:50 | First kill: guaranteed Bronze drop (first-loot policy), chip "+1 XP". | `tut.first_drop`: "Drops go to your Pack." |
| 1:10 | Weapon active ready; AUTO is ON, so it fires. | `tut.auto_skill`: "Your weapon skill fires automatically. Tap AUTO to control it yourself." |
| ~2:30 | Wave 6: **Lv.2**, +5 attribute points. Goal chip shows "5 points to spend" (Class A, shown as a badge in combat). | `tut.level_up`: "Spend points in the menu between runs." |
| ~4:00 | Wave 8: first Brute (1.5 XP). Lv.3 at about wave 9. | — |
| ~5:00 | Wave 10: the Bounty Board unlocks. First draw is forced to B12 armory_trial (Base) plus two ordinary bounties. | `tut.bounties`: "Bounties give gold and cogs. Every 5th gives a chest." |
| ~6:00 | Wave 12: the **tutorial elite**. One Brute is promoted with the Armored affix, deterministic, once per character (`tut.elite_forced` flag, EXT-76). | `tut.elite`: "Elites are tougher and drop more." |
| ~8:00 | Death likely somewhere in waves 15–22 with no points spent. Director: 3 s countdown, retry. | `tut.retry`: "You retry automatically. Spend points or swap gear to get stronger." |
| ~10:00 | Mid-campaign Lv.5–6. First Silver is possible (Silver weight 15 for medium/large). | `tut.compare`: "Select an item to compare it with what you wear." |
| ~15:00 | Wave 25 onward: Pack fills. The first "Pack full" notice appears if the player never empties it. | `tut.salvage`: "Salvage unwanted items for gold and cogs." |
| ~18:00 | Wave 30: Hollow Warden. Enrage at half HP. | `tut.boss`: "Bosses enrage at half HP. Survive the adds." |
| ~20:00 | Warden down. `ms.area_clear.area_01` pays gold and cogs plus a title. Area 02 is unlocked but gated at Lv.10 (the player is about Lv.8). The Director goes to FARM(area_01). | `tut.farm`: "Farm repeats this area forever. Reach Lv.10 to enter Hollow Marsh." |
| 20–28 | Farm cycles (26.5 XP each, about 8 needed). Bounties complete. The first chest is about 5 claims away; the next-goal chip shows Lv.10 ETA. | `tut.goal_chip`: "This shows your next goal." |
| ~28:00 | **Lv.10** → gate met → ADVANCE_BANNER "Go to Area 02". With auto_advance on, the player enters Hollow Marsh. | `tut.advance`: "New area, new enemies. Old areas stay open." |
| ~30:00 | First Spitter (ranged). | — |

The P1 onboarding gate measures: the first level-up within 3 min; at least one new event (drop, level, bounty, elite) every 3 min in the first 30 min; Area 02 entered within 25–40 min. Each is measured on a fresh normal-launch run.

---

## 11. File and seam map

| System | New files (proposed) | Existing seams touched (one writer each) |
|---|---|---|
| Loop Director | `game/application/loop/loop_director.gd` | `mvp_game.gd` (`_on_phase5_pre_spawn`, `_on_stepped`, `_run_lifecycle_command`), `conquest_director.gd` (`begin(start_wave)`, `start_farm`), `farm_entry_policy.gd`, `world_selection_service.gd` |
| Auto-skill / Tactics | `game/controllers/idle/tactics_evaluator.gd`, `game/content/tactics/class_default_rules.gd` | `idle_player_source_factory.gd`, `intent_source.gd` contract, `skill_button.gd`, menu Tactics screen in `menu_screen.gd` |
| Next-goal HUD | `game/presentation/hud/goal_chip.gd` | `combat_hud.gd build_status`, `mvp_combat_read_model.gd` |
| Bounties / Chests | `game/domain/loop/bounty_catalog.gd`, `game/application/loop/bounty_service.gd` | `v101_conquest_rewards.gd stage`, `v101_profile_runtime.gd` (menu commit) |
| Milestones / Codex | `game/domain/loop/milestone_catalog.gd`, `game/application/loop/collection_service.gd` | same reward stage; `toast_strip.gd` |
| Enhancement / Merchant / Auto-salvage / GS | `game/domain/inventory/enhancement_rule.gd`, `game/application/loop/merchant_service.gd` | `v101_profile_runtime.gd menu_salvage_pack`, `v101_item_wire_codec.gd`, Pack popup |
| Offline / Rift | `game/application/loop/offline_reward_service.gd`, `game/content/rift/rift_rows.gd` | `profile_save_store.gd` clock write, `wave_fixture.gd` heal constant (read only) |
| Persistence | — | `v101_profile_save_codec.gd` (v3–v7 envelopes and upgrade chain) |
| Perf | `game/application/loop/checkpoint_writer.gd` | `mvp_game.gd _checkpoint`, `playtest_performance_sampler.gd` |

`mvp_game.gd`, the save codec and the reward stage are shared, serialized files. One integration writer owns them per phase (AGENTS.md: one writer per shared path).

## 12. New delegated defaults in this file

EXT-60 save upgrade rule and v3–v7 split (canonical in EXECUTION.md §4) · EXT-61 RNG streams · EXT-62 no auto-start on launch · EXT-63 boss rematch · EXT-64 10 Hz rule tick · EXT-65 one cast per decision tick · EXT-66 preset numbers · EXT-67 menu-only rule editing · EXT-68 next-goal priority · EXT-69 bounty catalog · EXT-70 bounty reward formula · EXT-71 area currency multiplier · EXT-72 milestone catalog · EXT-73 Gear Score formula · EXT-74 delta reward staging · EXT-75 async single-writer save · EXT-76 tutorial elite.
