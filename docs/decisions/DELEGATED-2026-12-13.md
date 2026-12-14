# Delegated decisions — 2026-12-13

Status: **DELEGATED (owner-review pending).** Decided by the Orchestrator's Advisor role under the [owner delegation of 2026-12-13](../DECISIONS.md#owner-delegation--2026-12-13). Binding for implementation until the owner revises them; a revision is a normal contract change with dependent retest. These records do not mark any feature VERIFIED and do not approve anything listed under [Out of delegated scope](#out-of-delegated-scope).

Fixture version label: `fixture-v1-delegated-2026-12-13`. Every number under "Fixture values" is **temporary balance**, not production tuning; rules (the "Decision" paragraphs) are the contract. Fixture numbers live in data (authored Resources/tables), never hard-coded in rules, so a tuning agent can change them without a rule change (see [D08 tuning clause](#d08--temporary-fixture-balance)).

Related: [decision register](../DECISIONS.md), [F01 core plan](../contracts/F01-core-v0.md), [feature index](../features/INDEX.md).

## Conventions used by all records

- **Tick**: the only simulation time unit. `TICK_RATE = 60`, `dt = 1/60 s`. All durations in rules and fixtures are **integer ticks** (60 ticks = 1 s). Cooldowns, intervals, intermissions and regen cadence are integer tick counters, so no float drift.
- **Numbers**: HP, max HP, attack, defense, damage, EXP, level, item stats and percentages are **`int`**. Positions/speeds/radii are `float` (world units, +X right, +Y down, arena center `(0,0)`). Percent modifiers are whole-number percent points.
- **Range epsilon**: `EPS = 0.001` world units.
- **Fixture authoring**: enemy/class/item/wave/loot data are authored Resources (or `.tres`/dictionary tables loaded by the content adapter) validated by the F01 catalog. Rules read data; they never embed numbers.

---

## D11 — simulation technical slices

### D11-a Fixed timestep

- **Decision**: The simulation advances only in whole fixed steps of `dt = 1/60 s` through one explicit `step()` call (F03 host). Domain code never reads wall-clock time or `delta` from the engine. The host (Godot `_process` accumulator, D16) decides how many `step()` calls to make; headless tests call `step()` directly as fast as they like.
- **Fixture values**: `TICK_RATE = 60`. F01's `1.0/60.0` envelope value becomes the live value.
- **Rationale**: Deterministic, testable, matches F01 fixture; integer tick counters avoid float drift.
- **Consumers**: F03, F04, F05, F06, F07, F09, F13, F15.
- **Owner-review note**: Changing the rate requires re-expressing all tick-denominated fixtures; rules are unaffected.

### D11-b Step ordering within a tick

- **Decision**: Each `step()` runs these phases in this exact order. Within a phase, actors are processed in **ascending actor ID** (spawn order; the player is actor 1).
  0. **Commands**: queued player commands (equip, unequip, discard, selection-independent HUD commands that mutate progression) are applied immediately, in arrival order. Stats may change here.
  1. **Cooldown tick + intents**: every living actor's `cooldown_ticks` decrements by 1 (floor 0); each controller (Warrior, Mage, enemy AI, boss) reads the **start-of-tick snapshot** and emits intents (Move target / Attack target / Idle). Intents are not executed here.
  2. **Movement**: all Move intents are applied (using positions from phase start for target direction; each actor moves independently). Warrior patrol clamp and Mage recovery are applied here.
  3. **Attacks**: each Attack intent is validated against **post-movement positions** and phase-start liveness (target alive at start of this phase, `distance <= reach + EPS`, own `cooldown_ticks == 0`). Valid attacks compute damage from stats at phase start, set the attacker's `cooldown_ticks = attack_interval_ticks`, and **queue** damage. After all attacks are validated, all queued damage is applied to current HP (HP floors at 0). Attacks therefore resolve simultaneously within a tick; two actors can kill each other in the same tick.
  4. **Deaths**: every actor with `hp <= 0` produces exactly one `actor_died` event (ascending ID) and is removed from the simulation at the end of this phase. Boss enrage threshold check happens here for a boss that survived (see D15-j).
  5. **Wave/reward events** (in this sub-order): (a) periodic regen for the living player, if `wave_tick % 60 == 0`; (b) rewards for this tick's enemy deaths (EXP, then loot roll, per enemy in ascending ID); (c) level-ups resulting from (b) with HP reconciliation (D15-h); (d) run-state evaluation: player death (D02/D03) first, then wave completion (D01), then conquest completion (D03/D04); (e) scheduled spawns for the next tick (D01/D04, enemy cap); (f) checkpoint requests emitted (D07).
- **Stat mutation rule**: derived stats change only in phase 0 (equip/unequip) and phase 5(c) (level-up), never during phases 1–4.
- **Fixture values**: none.
- **Rationale**: One total order makes every outcome reproducible and unambiguous at same-tick conflicts; simultaneous attack resolution avoids first-mover advantage by actor ID.
- **Consumers**: F02, F03, F04, F05, F06, F07, F09, F10, F11, F12, F13, F15.
- **Owner-review note**: Core rule; changing it invalidates all combat fixtures.

### D11-c Event identity

- **Decision**: Domain events are immutable records. `event_id` starts at 1 per attempt and increments in emission order. Combat actor references use F01's generation and actor ID pair within the producing session. The generation identifies a live simulation scope. The persisted `attempt_id` identifies an attempt for one character and can differ from the generation after reload or class selection. The application checks the producing session, generation, character and attempt before accepting an event that can change progression. Presentation, HUD and logs only consume events and snapshots.
- **Spawn identity**: every enemy has a deterministic `spawn_id: StringName`: `"w{wave}c{cycle}s{index}"` where `index` is the 0-based position in that wave's final (post-shuffle) schedule; boss is `"w30c0boss"`, boss adds `"w30c0add{i}"`. Conquest uses `cycle = 0`; farm uses `cycle = 1,2,3...`.
- **Reward entitlement key**: `(character_id, attempt_id, spawn_id)`. A key may be granted at most once; a second `actor_died` for the same key is ignored (duplicate). A new attempt (retry, new run start) has a new `attempt_id`, hence legitimately new keys.
- **`attempt_id`**: per-character monotonic int, incremented at every run start, every retry, and every farm-cycle restart after death; **not** incremented between waves/cycles of one uninterrupted run. Persisted counter (D07) so it never repeats.
- **Item identity**: `item_instance_id = "{character_id}#{n}"`, `n` from a persisted per-character monotonic `item_counter` (starts 1). Template ID is separate.
- **Fixture values**: none.
- **Rationale**: Satisfies the D02/D06 requirement to distinguish a duplicate event from a legitimate new attempt with minimal state.
- **Consumers**: F04, F07, F09, F10, F12, F13.
- **Owner-review note**: Unspent ledger is in-memory per attempt, not persisted (attempts never span a save/load).
- **2026-12-13 integration clarification (DELEGATED)**: Session generation and persistent attempt identity are distinct in the executable contract. Warrior attempt 1 and Mage attempt 1 have separate reward keys, and switching characters retires the previous character's live event source. This preserves F01/F04 stale-reference checks and the existing per-character save format.

### D11-d Seed streams

- **Decision**: Two `RandomNumberGenerator` instances per attempt, created at attempt start and held by the run (no global RNG, no `randi()`/`randf()` globals in gameplay):
  - `spawn_rng`: wave schedule shuffle, spawn edge, position along edge.
  - `loot_rng`: drop roll and item pick.
  - Seed: `rng.seed = hash("%d|%d|%s" % [run_seed, attempt_id, stream_name])` with `stream_name` `"spawn"` / `"loot"`. `run_seed` is an int generated once at character creation (from system randomness), persisted, and supplied explicitly by tests/fixtures. No combat RNG exists (no crits/misses) in the MVP.
  - Draw order is fixed: schedule shuffle draws once at wave start (Fisher-Yates, `i` from `n-1` down to 1, `j = randi_range(0, i)`); each spawn draws `edge = randi_range(0,3)` then `t = randf()`; each enemy kill draws `randi_range(1,100)` for the drop check **only if the enemy has a drop chance and is not a guaranteed drop**, then `randi_range(1, total_weight)` for the item pick **only if dropped**. Kills are processed in ascending actor ID (D11-b phase 5b).
- **Fixture values**: none.
- **Rationale**: Reproducible runs for tests with a fixed `run_seed`; retries differ naturally because `attempt_id` changes.
- **Consumers**: F04, F07, F09, F10, F15, F16.
- **Owner-review note**: Determinism is guaranteed on the pinned Godot/OS only, as in F01.

### D11-e Numeric conventions

- **Decision**: HP, damage, EXP, level, stats, modifiers are `int`. Rounding is **floor** (integer division on non-negative values) everywhere; no float rounding in gameplay math. The F01 fixture fields `max_hp: float` / snapshot HP are retyped to `int` under the F02 assignment (narrow contract change with F01 dependent retest); fixture values remain whole numbers so existing synthetic tests only need type updates. Positions/speeds stay `float`.
- **Rationale**: Exact, comparison-safe, trivially testable.
- **Consumers**: F01 (retype), F02, F10, F11, F12.
- **Owner-review note**: Reversible; costs one narrow F01 retype.

---

## D15 — first-combat semantics

### D15-a Attack delivery and damage moment

- **Decision**: All attacks are **instant** (no travelling projectile object in the simulation). Damage resolves in phase 3 of the same tick in which the attack is validated (no wind-up, no delay). Warrior melee and Mage cast both: validate-at-resolution, damage applied that tick. Mage "projectile/bolt" visuals are presentation only and carry no gameplay state.
- **Rationale**: Removes projectile lifecycle, invalid-target-during-flight and cancellation cases.
- **Consumers**: F02, F03, F05, F06, F15.
- **Owner-review note**: Travelling projectiles are a later addition.

### D15-b Damage formula

- **Decision**: `damage = max(1, attacker.attack - defender.defense)`, all ints, using derived stats at phase 3 start. No crits, misses, variance, element types.
- **Consumers**: F02, F11, F12.

### D15-c Cooldowns

- **Decision**: Each actor has `cooldown_ticks` (int, starts 0 on spawn). Phase 1 decrements it (floor 0). An attack is allowed only when `cooldown_ticks == 0`; executing an attack sets `cooldown_ticks = attack_interval_ticks`. Hence an actor attacks at most once every `attack_interval_ticks` ticks (first attack on its first tick in reach). A failed validation (out of reach/dead target) does **not** consume the cooldown.
- **Consumers**: F02, F03, F05, F06.

### D15-d Range, collision and position authority

- **Decision**: Every actor has a circle `radius`. **Reach** against a target = `attack_range + target.radius`; in-range iff `distance(centers) <= reach + EPS` (**inclusive**). There is **no physics, no body collision, no pushing, no separation**: actors may overlap freely; overlap only matters for range tests. Movers stop moving when `distance <= reach + EPS` and never overshoot: `step = min(speed/60, max(0, distance - reach))` toward the target. The simulation (F03 host) is the **sole authority for positions**; scene nodes mirror snapshots and are never read back. Arena bounds are not enforced for enemies (they spawn on the edge and move inward); only the Warrior patrol disc (D15-e) and Mage center tolerance (D15-f) constrain player positions.
- **Fixture values**: radii in D08 tables.
- **Consumers**: F03, F04, F05, F06.

### D15-e Target selection, ties, Warrior pursuit vs patrol bound

- **Decision (selection, all controllers)**: candidates are living enemies; choose the **nearest by center distance**; ties broken by **lowest actor ID**. Targets are **sticky**: keep the current target while it is alive and still eligible; re-select only when it becomes invalid (dead/ineligible). Re-selection happens the next phase 1, so a Warrior chains to the next target without returning to center.
- **Warrior**: eligible target = living enemy with `|target.pos - center| <= patrol_radius + leash_margin`. The Warrior moves toward its target but its position is **clamped to the disc `|pos| <= patrol_radius`** after each move (clamp = scale vector to the radius). A target outside reach but inside the leash simply gets approached up to the boundary; the Warrior attacks only if `distance <= reach + EPS` at resolution. With no eligible target it moves toward center and stops at `|pos| <= 10`, with no attack.
- **Fixture values**: `patrol_radius = 220`, `leash_margin = 60`, home idle radius `10`.
- **Consumers**: F03, F05.

### D15-f Mage hold-center, tolerance, targeting

- **Decision**: Mage targets the nearest living enemy whose `distance <= reach + EPS` (reach = Mage range + target radius); no eligible target means no attack. The Mage **never pursues or kites**: it holds center. Center tolerance: if `|pos| > center_tolerance` it moves toward center at its move speed (recovery) in phase 2; within tolerance it does not move. Recovery is only exercised by injected displacement in the MVP (nothing displaces actors). Single-target damage; **no AoE**.
- **Fixture values**: `center_tolerance = 30`.
- **Consumers**: F03, F06.

### D15-g Enemy chase/attack

- **Decision**: Every normal enemy targets the player actor (the only player-side actor), moving toward it every tick until in reach, attacking whenever the cooldown is 0 and in reach. No dodging, pathing, formations or ranged enemy types in the MVP.
- **Consumers**: F04, F07.

### D15-h Stat contribution and current-HP reconciliation

- **Decision**: Derived stat per stat `S` in `{max_hp, attack, defense}`:
  `base = class_base_S + per_level_S * (level - 1)`; `flat = sum of equipped flat_S`; `pct = sum of equipped pct_S` (int percent points, additive among items); `final_S = ((base + flat) * (100 + pct)) / 100` (integer floor division). Clamps: `max_hp >= 1`, `attack >= 1`, `defense >= 0`. Move speed and ranges are not modified by equipment or level.
  **HP reconciliation** on any max-HP change (equip, unequip, level-up): `delta = new_max - old_max`. If `delta > 0`: `hp = hp + delta` (missing HP unchanged; no full heal). If `delta < 0`: `hp = min(hp, new_max)`, and `hp >= 1` (an equip change can never kill). Changes only occur in D11-b phases 0 and 5(c).
- **Consumers**: F02, F11, F12, F13, F14.

### D15-i Same-step mutation order

- **Decision**: See D11-b. Specifically: an equip command in phase 0 affects that tick's attack damage; a level-up caused in phase 5 affects the next tick's damage; damage queued in phase 3 uses stats frozen at phase 3 start; player death in phase 4 beats any phase-5 reward consequence except that rewards for enemies killed in the same tick are still granted (D03).

### D15-j Boss minimal behavior and readability fixture

- **Decision**: The wave-30 boss ("Hollow Warden", `boss_id = hollow_warden`) is a big melee chaser with one scripted change: when `hp * 2 <= max_hp` (checked once, phase 4 after deaths) it **enrages exactly once**: `attack_interval_ticks` and `speed` switch to enraged values, a `boss_enraged` event is emitted, and 4 `swarmer` adds spawn (cap bypassed, spawn IDs `add0..add3`). Readability requirements (testable via events/snapshot): boss `radius = 40` (3x+ larger than any normal enemy), distinct tint, name + large HP bar in HUD, enrage changes the tint and emits the event for a HUD flash/message. No other attacks, telegraphs, phases or area damage.
- **Consumers**: F04, F07, F14, F15.

---

## D16 — session time and lifecycle

- **Decision**:
  - The host owns an accumulator: each rendered frame, `acc += min(frame_delta, 0.25) * time_scale`; run `while acc >= dt and steps < max_steps_per_frame: step(); acc -= dt`. After the loop, **discard** any remaining `acc >= dt` (set `acc = fmod(acc, dt)`); backlog is never banked. `max_steps_per_frame = 5 * time_scale` (5 at 1x). `time_scale` in `{1, 2, 4}` (HUD button; default 1).
  - **Pause** (manual Pause/Esc or OS minimized): no steps run; accumulator cleared; nothing advances (cooldowns, spawns, intermission, regen are all tick counters so nothing needs special handling). Ordinary Alt-Tab/window focus loss does not pause the idle simulation: it requests one checkpoint for that loss and the rig continues normally. Minimize restores automatically with no catch-up when the window is no longer minimized, regardless of which window currently has focus. A manual pause stays paused until the player unpauses. Rendering/menus continue while paused.
  - OS suspend/resume = one huge frame delta, clamped by the 0.25 s cap and step cap, so no catch-up. No offline progress of any kind.
  - Checkpoint (D07) is requested on focus loss and on app quit request.
  - Pause/menu is available only for the simulation; equip/discard commands are accepted while paused and are applied at the next step's phase 0 (or immediately if no run is active).
- **Fixture values**: tick 60 Hz, `frame_delta` cap 0.25 s, 5 steps/frame at 1x.
- **Rationale**: Simplest safe policy with bounded cost; satisfies "no unlimited catch-up, no offline rewards".
- **Consumers**: F03 (host), F05, F06, F07, F09, F13, F14, F15, F16.
- **Owner-review note**: Background-running is a reasonable alternative; reversible in the host only.

---

## D01 — wave completion

- **Decision**: A wave completes in D11-b phase 5(d) when `pending_spawns == 0` and `live_enemies == 0` and the player is alive. No timers, no wave advance while any live enemy or pending spawn remains. **Boss wave (30)**: completes the tick the boss dies (player alive); remaining adds/normal enemies are **removed without rewards**. After completion: `wave_completed` event, heal 30% of max HP (`hp = min(max, hp + max*30/100)`), checkpoint (D07), then an **intermission of 120 ticks** with no spawns, then next wave starts.
- **Spawning**: a wave has a deterministic schedule list (D08). One spawn is attempted every `spawn_interval_ticks` while `live_enemies < enemy_cap` (first at wave tick 0); a blocked spawn just waits; spawns are processed in D11-b phase 5(e).
- **Fixture values**: intermission 120 ticks, heal 30%, `spawn_interval_ticks = 20`, `enemy_cap = 10` (the boss counts; boss-wave adds bypass the cap).
- **Consumers**: F04, F07, F09.

## D02 — player death and retry

- **Decision**: When the player dies in phase 4: combat stops (the host stops stepping the run after the tick's phase 5 finishes); all enemies and pending spawns are cleared (transient entities removed); rewards **already granted** (including rewards for enemies killed in that same tick) are kept; run state becomes `FAILED`. There is **no automatic respawn**. Two explicit options: **Retry** (new `attempt_id`; restart the **same wave** from its first tick with full HP, cooldowns 0, fresh spawn schedule and RNG; wave counter unchanged, i.e. wave N, or wave 30 for the boss) or **Leave** (end run, go to the menu; the character's `next_wave` is unchanged and the next Start begins that wave). Each attempt has fresh reward entitlements (D11-c): replaying a wave re-earns its rewards (intentional, it equals farming; no abuse beyond the endless farm that is already allowed). No EXP loss, no item loss, no wave regression.
- **Recovery proof**: a character that fails wave N can retry indefinitely, earn EXP/loot from each retry attempt, level/equip, and eventually pass; this is a required F07/F15 scenario test.
- **Consumers**: F05, F06, F07, F09, F13, F14.

## D03 — boss retry and simultaneous death

- **Decision**: Retry after boss failure restarts **wave 30 only**, new `attempt_id`, boss at full HP. If the player and the boss die in the same tick, the outcome is **failure** (player death evaluated before wave/conquest completion in phase 5(d)): no conquest completion, no unlock; EXP/loot for enemies (including the boss) that died that tick are still granted under the attempt's entitlement keys.
- **Consumers**: F07, F08, F13.

## D04 — endless farm

- **Decision**: After conquest completes (boss killed, player alive) the run automatically continues as **farm** after a 180-tick intermission ("default stay"); the player may open the menu via Stop at any time. Farm repeats a **fixed farm cycle**: the wave-20 composition and scaling (D08), identical every cycle, with `cycle` index 1,2,3... in spawn IDs; no boss, no escalation, no new area. Between cycles: the standard 120-tick intermission and 30% heal. Death in farm → `FAILED` with Retry (restart the current cycle, new attempt) or Leave. Stop ends the run immediately: in-progress cycle progress is discarded, granted rewards stay. A character with `conquest_complete = true` starts Farm (not conquest) from the menu on area_01. Conquest/farm use the same enemy cap and spawn interval.
- **Consumers**: F09, F13.

## D05 — area selection boundaries

- **Decision**: Area and character selection are allowed only in the `MENU` state (app start, after Stop/Leave) — never mid-wave. Stop mid-run ends the run (a safe boundary) and returns to the menu. Areas: `area_01` playable; `area_02` locked until `conquest_complete`, after which it is shown **unlocked but "Coming soon"**: Start disabled. No auto-advance and no travel. Unlock is idempotent: the unlock list is a set, granted exactly once on conquest completion.
- **Consumers**: F08, F09, F14.

## D06 — loot delivery and overflow

- **Decision**: Loot is delivered **automatically** into the inventory when its entitlement key is first granted (D11-c), at phase 5(b). No ground drops, no auto-equip. Inventory capacity is bounded (fixture 24 slots; equipped items do not count). If full, the item is **rejected and lost**; a `loot_rejected` event (HUD message) is emitted; the loot RNG draws are still consumed, so determinism is unchanged; no retry, no mailbox, no duplication. EXP is awarded independent of item rejection. **First-ever kill of a character** (`item_counter == 0`) always drops one tier-1 item (starter drop; picked with the normal weighted pick from the tier-1 table, no drop roll) so the owner sees loot within the first minute. Boss kill always drops one tier-3 item from the boss table.
- **Fixture values**: capacity 24; loot table in D08.
- **Consumers**: F10, F11, F13, F14.

## D14 — item disposal

- **Decision**: The player may **discard** any inventory item (not equipped) permanently via a two-step UI (Discard then Confirm; cancellable); the domain command `discard(item_instance_id)` is atomic and fails with a typed error if the item is equipped or unknown. Equipped items are never discarded directly: swap/unequip first. Commands apply at D11-b phase 0 (also while paused). No selling, crafting, currency or auto-discard. Unequip moves the item to the inventory only if there is a free slot, otherwise it fails and nothing changes. Equip swap (occupied slot) is atomic: the old item takes the inventory slot of the new one, so it never needs extra capacity.
- **Consumers**: F10, F11, F13, F14, F15.

## D07 — persistence

- **Ownership (already approved)**: independent Warrior and Mage characters.
- **Format and location**: single local profile file `user://saves/profile.json`, UTF-8 JSON via `JSON.stringify`, top-level `{ "save_version": 1, "last_character_id": ..., "characters": { <character_id>: {...} } }`. Character record: `class_id`, `level`, `exp`, `next_wave` (1..30), `conquest_complete`, `area_unlocks` (array of area IDs), `inventory` (array of `{item_instance_id, template_id}`), `equipment` (`{slot: item_instance_id}`), `item_counter`, `attempt_counter`, `run_seed`. Persisted data contains **no PII**. The save directory is injectable so tests use `user://test_saves/`.
- **Checkpoint timing**: save after: wave completion (after rewards and heal, before intermission); conquest completion; player death (after the death tick's rewards); equip/unequip/discard; run Stop/Leave; window focus loss; quit request; character creation. Mid-wave state (enemies, positions, wave progress) is **never** saved; loading always lands in the menu, and Start resumes the character's `next_wave` from its first tick. A save always snapshots the character's current in-memory progression (so a clean quit keeps mid-wave rewards; a crash loses only progress since the last checkpoint).
- **Consistency**: the snapshot is built from the whole profile in one pass at a step boundary (never mid-step), so inventory, equipment, EXP/level, unlocks and counters are mutually consistent. Consumed-entitlement ledgers are not persisted (attempts never span a load); `attempt_counter`/`item_counter` are, so IDs never repeat.
- **Write protocol**: write `profile.json.tmp`; read it back and parse-verify; rename existing `profile.json` to `profile.json.bak`; rename `.tmp` to `profile.json`.
- **Failure/recovery**: write failure keeps the game running with in-memory state intact, shows a "Save failed" message, and retries at the next checkpoint. Load order: `profile.json`, else `profile.json.bak`; if both are missing, start a new profile; if a file is unparseable it is renamed `profile.corrupt.json` (overwriting any older one) and the next candidate is tried; if `save_version` is greater than supported the file is renamed `profile.unsupported.json`, never overwritten silently, and a notice is shown. Version 1 is the only supported version; no migration framework.
- **Consumers**: F13, F14, F15; F07/F08/F09/F10/F11/F12 for state shape.
- **Owner-review note**: Per-kill durability deliberately not provided.

## D09 — equipment slots and modifier math

- **Decision**: Three slots: `weapon`, `armor`, `trinket`; one item per slot. An item template has one slot and a list of modifiers `{stat, kind: flat|pct, value:int}` on `max_hp`, `attack`, `defense`. Formula, clamps and rounding as in D15-h (flat first, then additive percent, floor). No class restrictions in the MVP (both characters may equip anything). No set bonuses, affixes, durability, enhancement, requirements or levels. No auto-equip. Equip/unequip/swap rules per D14; HP reconciliation per D15-h.
- **Fixture values**: see D08 item table.
- **Consumers**: F11, F13, F14.

## D10 — EXP, leveling

- **Decision**: EXP is awarded per enemy kill in phase 5(b) (once per entitlement key). `exp_to_next(L) = 15 + 8*L + L*L` for level `L < max_level`. EXP overflow carries over across levels by looping (multiple level-ups in one award are possible). `max_level = 30`; at max level `exp` is held at 0 and further EXP is discarded (kills still reward loot). Level-up grants the stat growth in D15-h with HP reconciliation (no full heal). No EXP loss on death, no wave EXP bonus. Level benefit is observable: higher max HP and attack per level (D08 table) and the HUD shows level and EXP progress.
- **Fixture values**: thresholds from the formula (L1 24, L10 195, L19 528); `exp_scale_pct = 100 + 4*(wave-1)` applied to enemy base EXP (floor); boss EXP fixed.
- **Consumers**: F12, F13, F14.

## D12 — class identity (MVP)

- **Decision**: Behavioral difference only: **Warrior** = melee, patrols within a radius, pursues and chains targets, higher HP/defense, shorter attack interval; **Mage** = ranged single-target, holds center, never pursues, higher attack, lower HP, longer interval. No skills, AoE, evolution, class forms or class-restricted gear. Distinctness is verified by differing movement (Warrior leaves center, Mage stays within tolerance) and attack distance, not by damage totals.
- **Consumers**: F05, F06, F15.

---

## D08 — temporary fixture balance

All values are `fixture-v1-delegated-2026-12-13`. Durations are ticks. `reach = attack_range + target.radius`.

### Player classes (level 1 base; growth per level above 1)

| Field | Warrior | Mage |
|---|---|---|
| max_hp (base / per level) | 220 / +20 | 180 / +15 |
| attack (base / per level) | 18 / +3 | 34 / +5 |
| defense (base / per level) | 2 / +0 | 1 / +0 |
| move speed (units/s) | 150 | 120 (recovery only) |
| radius | 14 | 14 |
| attack range | 40 | 300 |
| attack_interval_ticks | 40 | 75 |
| regen (HP per 60 ticks) | 4 | 3 |
| controller | patrol_radius 220, leash_margin 60 | center_tolerance 30 |

### Enemies (base stats at wave 1)

| Type | max_hp | attack | defense | speed | radius | range | interval | base EXP | drop % |
|---|---|---|---|---|---|---|---|---|---|
| grunt | 40 | 8 | 0 | 60 | 12 | 24 | 60 | 6 | 12 |
| swarmer | 20 | 5 | 0 | 95 | 10 | 20 | 45 | 3 | 6 |
| brute | 140 | 20 | 2 | 45 | 18 | 30 | 90 | 20 | 30 |
| hollow_warden (boss) | 3000 | 38 | 4 | 50 (enraged 70) | 40 | 50 | 70 (enraged 50) | 500 | guaranteed |

Wave scaling for wave `w` (conquest 1..29, farm uses `w = 20`): enemy `max_hp = base*(100+4*(w-1))/100`, `attack = base*(100+3*(w-1))/100` (floor); defense unscaled; EXP per D10. Boss is not scaled.

### Wave composition (wave `w`, 1..29; integer division)

- `grunt_count = 3 + w/2`
- `swarmer_count = 0` if `w < 4` else `(w - 2)/2`
- `brute_count = 0` if `w < 8` else `1 + (w - 8)/5`
- Schedule = grunts + swarmers + brutes concatenated, then shuffled with `spawn_rng` (D11-d).
- Wave 30: `hollow_warden` at wave tick 0 (top-edge center `(0,-330)`) plus 6 grunts at scaling `w = 29`, normal spawn interval.
- Example totals: w1 = 3 enemies; w10 = 8 grunts + 4 swarmers + 1 brute; w29 = 17 + 13 + 5 = 35.
- Arena: logical half-extents `600 x 330`, player starts at `(0,0)`; spawn edges `0 top, 1 right, 2 bottom, 3 left`, position along the edge `t` in `[0,1)`.

### Items (no class restrictions, no random affixes; `flat` / `pct` are int)

| template_id | slot | tier | modifiers |
|---|---|---|---|
| rusted_blade | weapon | 1 | attack +5 |
| patched_hide | armor | 1 | max_hp +30, defense +1 |
| bone_charm | trinket | 1 | max_hp +5% |
| iron_falchion | weapon | 2 | attack +12 |
| ironbound_mail | armor | 2 | max_hp +70, defense +3 |
| ember_sigil | trinket | 2 | attack +8% |
| warden_edge | weapon | 3 | attack +22, attack +10% |
| hollow_plate | armor | 3 | max_hp +130, defense +6, max_hp +10% |
| void_shard | trinket | 3 | attack +12%, max_hp +8% |

### Loot tables (weights; item pick draws `randi_range(1,total)`, walking the list in order)

| Table | Used when | Entries |
|---|---|---|
| tier1 | waves 1-10 | rusted_blade 3, patched_hide 3, bone_charm 2, iron_falchion 1 |
| tier2 | waves 11-20 | iron_falchion 2, ironbound_mail 2, ember_sigil 2, rusted_blade 1, patched_hide 1 |
| tier3 | waves 21-29 and farm | warden_edge 2, hollow_plate 2, void_shard 2, iron_falchion 1, ironbound_mail 1, ember_sigil 1 |
| boss | boss kill (guaranteed) | warden_edge 1, hollow_plate 1, void_shard 1 |
| starter | first kill ever | the tier1 table |

### Other fixture numbers

- Inventory capacity 24; equipment slots 3; `max_level` 30; enemy cap 10; spawn interval 20; intermission 120; conquest-to-farm intermission 180; wave-complete heal 30%; time scale options {1,2,4}.
- Debug short run: optional config `conquest_wave_count` (default 30; boss on the last wave); **never** used as acceptance evidence for the canonical 30-wave conquest.

### Session target (fixture)

- First loot within about 60 s of first launch (starter drop). First level-up within about 2 minutes. Conquest of 30 waves targets about 15-25 minutes at 1x for a character that equips drops. At wave 30, a level >= 20 character with tier 2-3 gear should typically win within three attempts, while a level <= 10 gearless character should typically lose (so leveling/gear visibly matters).

### Tuning clause (important so agents do not stop)

Numbers above are first guesses and were **not simulated**. F15/F16 agents may change fixture **numbers** (not rules, formulas or table shapes) in the data files, bumping the fixture version label and recording the change, to satisfy these headless-simulation checks over seeds 1..5 using a deterministic bot (always equips the best tier item per slot, retries on death): (1) both classes conquer wave 30 within 5 total attempts per failed wave; (2) neither class stalls on waves 1..10 (zero deaths expected with starter gear is not required but a retry must succeed within 3 attempts); (3) a level-10, gearless character fails wave 30 in at least 4 of 5 seeds; (4) total simulated conquest time lies in 8-35 minutes. If a rule must change to satisfy these, that is out of the tuning clause and requires a new decision record.

- **Rationale**: Small closed-form tables, data-driven, trivially implementable and retunable.
- **Consumers**: F02, F04, F05, F06, F07, F10, F11, F12, F15, F16.
- **Owner-review note**: Not balance; production tuning is the owner's D08/F16 work.

---

## Addenda (F11 developer questions)

### D15-h-addendum — HP reconciliation on max-HP decrease (status DELEGATED)

- **Decision**: Replaces the `delta < 0` clause of D15-h; **this changes F02 behavior**. On any max-HP change (equip, unequip, swap, level-up) with `delta = new_max - old_max`: `hp = clamp(hp + delta, 1, new_max)`. Missing HP (`old_max - hp`) is therefore preserved on both increase and decrease (for `hp <= old_max` the upper clamp never binds), so an equip/unequip roundtrip is HP-neutral and cannot heal; the lower clamp of 1 means an equip change never kills. A swap is evaluated once as old-max to new-max (one delta). Repeated roundtrips grant no healing; the only loss case is unequipping while `hp + delta < 1` (hp becomes 1), which is a penalty, not an exploit. Equip commands while paused are therefore safe for idle play.
- **Fixture values (temporary)**: Warrior at 120/220 equips `hollow_plate` (+165 max HP): 285/385; unequips: delta -165, hp = 120, 120/220 (not healed). Injured edge: 100/385 with plate, unequip: 100-165 < 1 gives 1/220; re-equip gives 166/385. Full HP 385/385 unequip gives 220/220.
- **Rationale**: Simplest rule that is neutral by construction and satisfies the F11 acceptance row without an owner healing decision.
- **Consumers**: F02 (implements reconciliation, update its tests), F11 (roundtrip test), F12 (HUD/test expectations), F13 (no stored change), F14.
- **Owner-review note**: Fully reversible; any healing via equipment would be a new explicit decision.

### D07-addendum — equipment save shape (status DELEGATED)

- **Decision**: Replaces `equipment` as `{slot: item_instance_id}`. Saved shape: `equipment` is an object keyed by slot (`weapon`, `armor`, `trinket`), present keys only for occupied slots, each value `{ "item_instance_id": <id>, "template_id": <id> }`, the same record shape as an `inventory` entry, e.g. `"equipment": {"armor": {"item_instance_id": "i_0007", "template_id": "hollow_plate"}}`. Empty slot means key absent (empty object when nothing is equipped). Equipped items remain outside inventory and capacity (D06). Load validation: slot key must be a known slot and equal the template's slot, `template_id` must exist, and `item_instance_id` must be unique across `inventory` and `equipment`; an invalid equipment entry is dropped with a notice rather than failing the load. `save_version` stays 1 (no save exists yet).
- **Fixture values**: none.
- **Rationale**: Self-describing, reuses the inventory record, no second map to keep in sync.
- **Consumers**: F11 (equip/unequip/swap produce and consume this shape), F13 (serialization, validation, round-trip tests), F10/F12/F14 for state shape.
- **Owner-review note**: Reversible before any real save exists; afterwards a version bump is required.

---

## MVP playable definition (morning acceptance)

The owner can, in a normal launch of the project (main scene set; no editor tweaks):

1. Start the game and see a menu: pick **Warrior** or **Mage** (character created lazily on first pick), see level, and press Continue/Start; `area_01` is selectable.
2. Watch idle combat with no input. Warrior leaves center, runs, and swings at targets. Mage holds center and casts. Both classes use the larger [Godot Stickerman rig](../GAME_DESIGN.md#stickerman-rig-and-framing). Enemies enter from the edges and chase. HP bars and wave number `n/30` stay visible.
3. Progress through waves automatically with intermissions; gain EXP and level-ups; receive items automatically (first drop within the first minute) with inventory-full messages.
4. Open an inventory/equipment panel: equip, swap, unequip, discard (two-step confirm); stats visibly change.
5. Die and press Retry (same wave) or Leave; progress and loot kept.
6. Reach and fight the wave-30 boss (visibly large, enrage flash), conquer it, see the "Area conquered, area_02 unlocked (Coming soon)" notice, and continue into endless farm.
7. Pause, change speed (x1/x2/x4), Stop to menu, quit; relaunch and Continue with level, inventory, equipment and conquest state intact (restart at the saved wave).

Simple enemy and terrain art, a text-and-bar HUD, a list inventory, and minimal damage feedback are acceptable. The two player classes require the Godot rig and live animation described above. Play starts from normal launch, a missing save opens a new profile, and every run provides the appropriate Retry, Leave, or Stop action.

## Out of delegated scope

D13 entirely (monetization, rebirth, wings, offline progression/rewards, action mode, extra classes/maps, evolution, class switching/shared progression), area_02 playable content, AoE/skills, projectile physics, crafting/selling/currency/affixes/sets, multiple save slots, cloud save, audio/settings/localization, production balance sign-off and any claim of fun/retention (D08 validation stays owner/F16 work), performance budgets beyond "does not stall at the enemy cap of 10".

## Decision index

D01, D02, D03, D04, D05, D06, D07, D08, D09, D10, D11 (a-e), D12, D14, D15 (a-j) plus D15-h and D07 addenda, D16. D13 out of scope.
