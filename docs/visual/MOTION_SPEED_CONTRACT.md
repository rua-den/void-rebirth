# Motion speed contract — proposed for later item integration

**Current status:** Locked motion sampling is integrated in V1 Foundation. Promoted runtime [motion_library.gd](../../game/presentation/characters/runtime/motion/motion_library.gd) and [library.json](../../game/presentation/characters/runtime/data/library.json) replace production-lab runtime dependencies. Legacy lab paths below are authoring history. Gameplay item attack/cast/move speed modifiers remain NOT IMPLEMENTED/proposed. Do not alter combat timing or item rules to match visual clips; new speed stats, stacking and saves require separate approval.

Status: presentation seam implemented in V0.8.1 lock candidate; gameplay item modifiers and balance NOT implemented. Owner asked whether items can later change animation speed. This note preserves the intended seam without changing approved simulation, item rules, or authored clip timing.

## Existing implementation

- `motion_v07/motion_library.gd` samples authored poses at clip-local time; clip durations and loop semantics are independent of the rig. Both labs already advance a preview clock with a playback multiplier (0.25x–4x). These are presentation/test controls only, not an item stat system.
- `game/content/items/item_modifier.gd`, `game/domain/stats/base/stat_block.gd` and `stat_calculator.gd` currently support max_hp, attack, defense only. The calculator explicitly excludes speed/range.
- `game/domain/combat/actions/attack_phase.gd` validates attack cooldown and sets `cooldown_ticks = attack_interval_ticks` when a valid attack resolves. Existing damage delivery happens in the authoritative attack phase. Do not relocate it to animation keyframes.

## Proposed extension (requires owner/design approval)

1. Separate attack_speed, cast_speed and move_speed. Cooldown reduction, channel duration, recovery, dodge, hit reaction, spawn/death, and UI preview speed are distinct concepts; do not implicitly scale all of them.
2. Resolve allowed modifiers centrally using the equipment/stat calculation contract. The combat/domain clock owns legal action start, damage/release, completion and cooldown. Use positive bounded multipliers; precise caps, stacking and tick rounding remain design decisions. Snapshot the resolved action timing at start (unless an explicitly approved mid-action rule exists).
3. Renderer consumes the authoritative action phase or an explicit timing snapshot. For a uniform action interval, `phase = clamp(elapsed / effective_duration, 0, 1)`, then `authored_time = phase * authored_duration`. For multiple phases, map authoritative windup/release/recovery segments to authored phase ranges separately. A visual clip must not create attacks or delay/duplicate authoritative damage. A cooldown is not necessarily the duration of a displayed clip.
4. Illustrative uniform scaling only: Slash I 0.52 s / 1.25 = 0.416 s; Cast 0.72 s / 1.30 = 0.554 s. These are not approved combat durations. Future integration must preserve actual tick-based event order and approved timing policy.
5. Locomotion is driven by authoritative movement velocity, not attack/cast rate. Select/retime gait by actual traveled distance and stride, preserving the planted-foot path; clamp or blend at gait limits rather than silently scaling a treadmill independently of the actor. No simulated movement is granted by animation.
6. Reuse the same original rig, gear sockets and motion tracks. The modifier/timing resolver, presentation adapter and equipment art remain separate. The preview multiplier remains test-only and cannot affect a running simulation.

## Future acceptance

Test no-item parity; increased/decreased rates; fixed-tick rounding; item swap at legal boundaries; independent attack/cast/move rates; cooldown versus action duration; hit/release event uniqueness; cancellations/death; combo transition and foot-contact quality at allowed extrema; deterministic replay; migration of existing equipment/stat data. Preserve F02/F03/F05/F06/F11 and canonical regressions. Confirm owner-approved balance and mechanics before implementation.

V0.7.3 implements only Cast pose polish. This proposal changes no game code or item behavior.

## V0.8.1 owner-authorized presentation contract

See `game/presentation/characters/production_lab/equipment_v08/character_lock.json`, `motion_rate.gd` and `equipment_library.gd`. Every stable clip ID has authored duration, loop flag, neutral rate 1.0, gear and channel. Attacks (including combo, shield bash, bow shot, punch) use attack_speed; cast and charged release use cast_speed; only walk/run/sprint use move_speed and expose reference stride. All ready/idle/guard/channel/reaction/lifecycle, jump/dash/dodge/transitions and composite drills stay fixed by default; any later channel/recovery/phase-specific policy requires gameplay design. `sample_phase` consumes normalized authoritative phase, `phase_from_elapsed` and `phase_from_distance` validate timing input, and `preview_duration` models independent rates only. Actual attack_interval_ticks, StatBlock, ItemModifier, hitboxes, saves and class rules remain unchanged. No cap/stacking/tick rounding or damage timing policy has been approved here.
