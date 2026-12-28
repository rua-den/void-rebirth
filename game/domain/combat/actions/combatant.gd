class_name Combatant
extends RefCounted
## Authoritative per-actor simulation state owned by the host (D15-d: the host is the sole
## position authority). HP and stats stay inside ActorCombatState (F02). Pure data, no engine.

enum Team { PLAYER, ENEMY }

var state: ActorCombatState
var team: Team = Team.ENEMY
var definition_id: StringName = &""
## Presentation tag of a promoted enemy; empty for everyone else.
## Share of dealt damage returned as HP while alive; zero for everyone but its owners.
var lifesteal_bps: int = 0
## Area action scheduled at this actor's corpse when it dies; usually null.
var death_action: ActionDef
var elite_affix: StringName = &""
var character_id: StringName = ActorSnapshot.NO_CHARACTER
var position: Vector2 = Vector2.ZERO
## Authoritative logical heading. Presentation may mirror from snapshots later, but never
## supplies or mutates this value.
var facing: Vector2 = ActorFacing.DEFAULT_HEADING
## Authored facing turn limit per tick; -1 is unlimited (the turn is immediate).
var turn_cap_radians: float = -1.0
## Last requested movement or attack heading and its caller cap, used only under a turn limit.
var heading_goal: Vector2 = ActorFacing.DEFAULT_HEADING
var _goal_cap_radians: float = -1.0
## Pre-defense damage multiplier for hits taken (a boss "Exposed" window); 10000 is neutral.
var damage_taken_bps: int = 10000
var critical_chance_bps: int = 0
var large_or_boss: bool = false
var equipped_condition: ConditionalSkillEffect
## A mark owns its own time and caster, independent of merged Armor Break.
var mark_source: ActorRef
var mark_until := -1
var mark_bps := 0
var mark_group: StringName
var refund_group: StringName
var refund_tick := -1
var charge_until := -1
var charge_bps := 0
var blink_tick := -1
var blink_from := Vector2.ZERO
var travel_tick := -1
var travel_from := Vector2.ZERO
var conditional_effects: Array[ConditionalSkillEffect] = []
var radius: float = 0.0
var summon_due_tick: int = -1
var passive_enemy: bool = false
var move_speed: float = 0.0
var attack_range: float = 0.0
var attack_interval_ticks: int = 1
## Starts 0 on spawn (D15-c).
var cooldown_ticks: int = 0
## Sticky target (D15-e); ActorRef.none() means no target.
var target: ActorRef = ActorRef.none()


# Attempt-local history. Equipment replacement changes the family but does
# not give the actor another recovery charge.
var _chain_family: StringName
var _chain_sequence := -1
var _stun_sequence := -1
var _stun_progress := 0
var _chain_tick := -61
var _chain_stacks := 0
var _recovery_ready := 0


func bind_chain_family(family: StringName) -> void:
	if _chain_family != family:
		_chain_family = family
		_chain_sequence = -1
		_stun_sequence = -1
		_stun_progress = 0
		_chain_tick = -61
		_chain_stacks = 0


func note_normal_contact(tick: int, sequence: int, family: StringName) -> void:
	if family != _chain_family or sequence <= _chain_sequence:
		return
	_chain_stacks = mini(5, _chain_stacks + 1) if tick - _chain_tick <= 60 else 0
	_chain_tick = tick
	_chain_sequence = sequence


func normal_stun(sequence: int, family: StringName) -> StatusDef:
	if family != _chain_family or sequence <= _stun_sequence:
		return null
	for effect: ConditionalSkillEffect in conditional_effects:
		if effect.kind == ConditionalSkillEffect.Kind.NORMAL_STUN:
			_stun_sequence = sequence
			_stun_progress += 1
			if _stun_progress >= effect.normal_count:
				_stun_progress = 0
				return StatusDef.create(StatusDef.STUN, 0, effect.stun_ticks)
	return null


func chain_stacks(tick: int) -> int:
	return _chain_stacks if tick - _chain_tick <= 60 else 0


@warning_ignore("integer_division")
func recover_after_damage(tick: int, effect: ConditionalSkillEffect) -> int:
	if tick < _recovery_ready or not is_alive() or state.hp() * StatRegistry.BPS >= state.max_hp() * effect.threshold_bps:
		return 0
	var actual := state.heal(state.max_hp() * effect.value_bps / StatRegistry.BPS)
	if actual > 0:
		_recovery_ready = tick + 1800
	return actual


func actor() -> ActorRef:
	return state.actor()


func actor_id() -> int:
	return state.actor().actor_id


func is_alive() -> bool:
	return state.is_alive()


## V1 radius-inclusive / W1 typed center-distance rule. Movement uses this stop distance.
func reach_against(other: Combatant) -> float:
	return TargetSelector.effective_reach(attack_range, other.radius, state.uses_typed_stats())


func in_reach_of(other: Combatant) -> bool:
	return TargetSelector.within_reach(position, other.position, reach_against(other))


## Unlimited actors turn now. Limited actors remember the request for advance_facing(),
## so several requests in one tick never add up to more than one tick of turning.
func update_facing(heading: Vector2, max_turn_radians: float = -1.0) -> void:
	if turn_cap_radians < 0.0:
		facing = ActorFacing.turn_toward(facing, heading, max_turn_radians)
		return
	heading_goal = ActorFacing.normalized_or(heading, heading_goal)
	_goal_cap_radians = max_turn_radians


## One tick of limited turning toward the goal; the smaller of both caps wins.
func advance_facing() -> void:
	if turn_cap_radians < 0.0:
		return
	var cap := turn_cap_radians if _goal_cap_radians < 0.0 else minf(turn_cap_radians, _goal_cap_radians)
	facing = ActorFacing.turn_toward(facing, heading_goal, cap)
