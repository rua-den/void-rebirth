class_name ActorCombatState
extends RefCounted
## Authoritative per-actor HP state and final stats (single authority, F02-AC04). Pure domain:
## no time, scene tree or RNG. All mutators validate first and never partially mutate.
## Final stats are computed only through StatCalculator from (profile, level, contributions).

const CODE_TARGET_DEAD: StringName = &"target_dead"
const CODE_TARGET_MISMATCH: StringName = &"target_mismatch"
const CODE_ACTOR_DEAD: StringName = &"actor_dead"
const CODE_STAT_CONTRACT_MISMATCH: StringName = &"stat_contract_mismatch"

var _actor: ActorRef
var _profile: ClassStatProfile
var _level: int
var _contributions: Array[StatContribution]
var _final_stats: StatBlock
# Presence is selected only at trusted typed spawn and cannot change in an attempt.
var _effective_primary: EffectivePrimarySnapshot
# Selected once at the trusted spawn, then replaced only with a complete stat pair.
var _w2_mastery: W2MasteryCombatStamp
var _hp: int
var _death_emitted: bool = false
# Chosen once at spawn; callers cannot accidentally switch stat contracts mid-attempt.
var _uses_v101_stats: bool = false
# V101-D53: typed inputs are retained so status rows can be summed with them. `_final_stats`
# stays status-free; `_status_stats` is null while no status row is set.
var _typed_rows: Array[TypedStatContribution]
var _status_rows: Array[TypedStatContribution]
var _status_stats: StatBlock
var _frontal_reduction_bps: int = 0
var _frontal_arc_degrees: float = 0.0
var _frontal_arc_inclusive: bool = true


## Spawns an actor at full HP. Returns null with diagnostics on invalid input.
static func create(
	actor: ActorRef,
	profile: ClassStatProfile,
	level: int,
	contributions: Array[StatContribution],
	diagnostics: ValidationResult
) -> ActorCombatState:
	if not _validate_actor(actor, diagnostics):
		return null
	var stats: StatBlock = StatCalculator.calculate(profile, level, contributions, diagnostics)
	if stats == null:
		return null
	var state := _spawn_calculated(actor, profile, level, stats)
	state._contributions = _copy_contributions(contributions)
	return state


## Typed pilot spawn. This is the same HP owner, not a parallel combat state.
## Inputs are detached by the calculator/profile copy. No live references to rows retained.
static func create_v101(
	actor: ActorRef, profile: ClassStatProfile, level: int,
	contributions: Array[TypedStatContribution], diagnostics: ValidationResult,
	effective_primary: EffectivePrimarySnapshot = null, w2_mastery: W2MasteryCombatStamp = null
) -> ActorCombatState:
	if not _validate_actor(actor, diagnostics):
		return null
	if effective_primary != null:
		var check := effective_primary.validate()
		if not check.is_valid():
			diagnostics.merge(check)
			return null
	if not _check_mastery_pair(w2_mastery, effective_primary, level, diagnostics):
		return null
	var stats := StatCalculator.calculate_v101(profile, level, contributions, diagnostics)
	if stats == null:
		return null
	var state := _spawn_calculated(actor, profile, level, stats)
	state._uses_v101_stats = true
	state._typed_rows = _copy_typed(contributions)
	if effective_primary != null:
		state._effective_primary = effective_primary.duplicate_snapshot()
	if w2_mastery != null:
		state._w2_mastery = w2_mastery.duplicate_stamp()
	return state

func configure_frontal_reduction(reduction_bps: int, arc_degrees: float, inclusive: bool,
		diagnostics: ValidationResult) -> bool:
	var check := FrontalDamageReduction.validate(reduction_bps, arc_degrees, inclusive)
	if not check.is_valid():
		diagnostics.merge(check)
		return false
	_frontal_reduction_bps = reduction_bps
	_frontal_arc_degrees = arc_degrees
	_frontal_arc_inclusive = inclusive
	return true


static func _validate_actor(actor: ActorRef, diagnostics: ValidationResult) -> bool:
	if actor == null:
		diagnostics.add(ValidationResult.CODE_NULL_VALUE, "actor_state", "actor", "Actor must not be null.")
		return false
	var actor_check := actor.validate("actor_state", "actor")
	diagnostics.merge(actor_check)
	return actor_check.is_valid()


static func _spawn_calculated(
	actor: ActorRef, profile: ClassStatProfile, level: int, stats: StatBlock
) -> ActorCombatState:
	var state := ActorCombatState.new()
	state._actor = actor.duplicate_ref()
	state._profile = profile.duplicate_profile()
	state._level = level
	state._final_stats = stats
	state._hp = stats.max_hp
	return state


func actor() -> ActorRef:
	return _actor.duplicate_ref()


func level() -> int:
	return _level


func hp() -> int:
	return _hp


func max_hp() -> int:
	return _final_stats.max_hp


## Read-only spawn contract query for typed action eligibility.
func uses_typed_stats() -> bool:
	return _uses_v101_stats


func final_stats() -> StatBlock:
	return _final_stats.duplicate_block()


## Final stats with the active status rows; combat timing and defense read these.
func combat_stats(action_rows: Array[TypedStatContribution] = []) -> StatBlock:
	if not action_rows.is_empty():
		return StatCalculator.calculate_v101(_profile, _level,
			_typed_rows + _status_rows + action_rows, ValidationResult.new())
	return (_final_stats if _status_stats == null else _status_stats).duplicate_block()


## Host-only (V101-D53): replaces the status rows. HP and the status-free stats are unchanged.
func set_status_rows(rows: Array[TypedStatContribution]) -> void:
	if not _uses_v101_stats:
		return
	_status_rows = _copy_typed(rows)
	_refresh_status_stats()


func _refresh_status_stats() -> void:
	_status_stats = null if _status_rows.is_empty() else StatCalculator.calculate_v101(
		_profile, _level, _typed_rows + _status_rows, ValidationResult.new())


## Detached effective primary snapshot; null means this actor did not opt in.
func effective_primary_snapshot() -> EffectivePrimarySnapshot:
	return _effective_primary.duplicate_snapshot() if _effective_primary != null else null


func mastery_combat_stamp() -> W2MasteryCombatStamp:
	return _w2_mastery.duplicate_stamp() if _w2_mastery != null else null


func wears_mastery_family(family: StringName) -> bool:
	return (_w2_mastery != null and _effective_primary != null
		and _w2_mastery.family_id() == family and _effective_primary.family_id() == family)


func is_alive() -> bool:
	return _hp > 0


## Applies a nonnegative heal, clamped to max HP. Returns the actual HP restored.
func heal(amount: int) -> int:
	if amount <= 0 or not is_alive():
		return 0
	var before: int = _hp
	_hp = mini(_final_stats.max_hp, _hp + amount)
	return _hp - before


## True when HP reached 0 but the one-time death event has not been consumed yet.
func is_death_pending() -> bool:
	return _hp <= 0 and not _death_emitted


func has_death_emitted() -> bool:
	return _death_emitted


## Resolves one damage request (D15-b), flooring HP at 0. Damage to an actor already at 0 HP
## whose death is still pending (same-tick simultaneous hits) is accepted with applied == 0.
## Once the death event is consumed the actor is dead and further damage is rejected.
func apply_damage(request: DamageRequest) -> DamageResult:
	var result := DamageResult.new()
	result.hp_before = _hp
	result.hp_after = _hp
	if request == null:
		result.diagnostics.add(
			ValidationResult.CODE_NULL_VALUE, "damage", "request", "Request must not be null."
		)
		return result
	if request.target != null:
		result.target = request.target.duplicate_ref()
	result.diagnostics.merge(request.validate())
	if not result.diagnostics.is_valid():
		return result
	if not request.target.equals(_actor):
		result.diagnostics.add(
			CODE_TARGET_MISMATCH, _actor.label(), "target", "Request target is not this actor/generation."
		)
		return result
	if _death_emitted:
		result.diagnostics.add(CODE_TARGET_DEAD, _actor.label(), "target", "Actor is already dead.")
		return result
	if request.typed != _uses_v101_stats:
		result.diagnostics.add(CODE_STAT_CONTRACT_MISMATCH, _actor.label(), "damage", "Damage request contract must match actor spawn contract.")
		return result
	result.accepted = true
	var stats := _final_stats if _status_stats == null else _status_stats
	var defense: int = stats.magic_def if request.damage_channel == DamageRequest.MAGIC else stats.physical_def
	var front := _frontal_reduction_bps > 0 and FrontalDamageReduction.applies(request.victim_facing,
		request.source_position, request.victim_position, _frontal_arc_degrees,
		_frontal_arc_inclusive, request.incoming_travel_direction)
	if request.max_hp_fraction_bps > 0:
		@warning_ignore("integer_division")
		result.damage = maxi(1, max_hp() * request.max_hp_fraction_bps / StatRegistry.BPS)
	elif request.pre_defense_amount >= 0:
		# Prepared integer is already rounded; never scale it a second time.
		result.damage = DamageFormula.compute(request.pre_defense_amount, defense, StatRegistry.BPS,
			_frontal_reduction_bps, front)
	else:
		result.damage = DamageFormula.compute(request.attack, defense, request.coefficient_bps,
			_frontal_reduction_bps, front)
	result.applied = mini(result.damage, _hp)
	var was_alive: bool = _hp > 0
	_hp -= result.applied
	result.hp_after = _hp
	result.killed = was_alive and _hp == 0
	return result


## Emits the single death event for this actor generation: non-null exactly once, and only
## after HP reached 0. Later calls return null.
func consume_death(tick: int, event_id: int) -> DeathEvent:
	if not is_death_pending():
		return null
	_death_emitted = true
	return DeathEvent.create(_actor, tick, event_id)


## D11-b phase 4: every pending death produces one event, in ascending actor id (then
## generation); event ids are first_event_id, first_event_id + 1, ... in that order.
static func resolve_deaths(
	states: Array[ActorCombatState], tick: int, first_event_id: int
) -> Array[DeathEvent]:
	var pending: Array[ActorCombatState] = []
	for state: ActorCombatState in states:
		if state != null and state.is_death_pending():
			pending.append(state)
	pending.sort_custom(_before)
	var events: Array[DeathEvent] = []
	var next_id: int = first_event_id
	for state: ActorCombatState in pending:
		var event: DeathEvent = state.consume_death(tick, next_id)
		if event != null:
			events.append(event)
			next_id += 1
	return events


## Replaces the stat inputs (level and/or equipment contributions) atomically, then reconciles
## HP once per D15-h addendum from the max-HP delta: hp = clamp(hp + delta, 1, new_max), so missing
## HP is preserved both ways (equip/unequip roundtrips are neutral). Re-applying identical inputs changes nothing. A dead
## actor (hp 0) is rejected. Callers invoke this only in D11-b phase 0 or 5(c).
func change_stat_inputs(new_level: int, new_contributions: Array[StatContribution]) -> StatChangeResult:
	var result := _new_stat_change()
	if _uses_v101_stats:
		_reject_contract(result)
		return result
	var stats := StatCalculator.calculate(_profile, new_level, new_contributions, result.diagnostics)
	_commit_stat_change(new_level, stats, result)
	if result.accepted:
		_contributions = _copy_contributions(new_contributions)
	return result


## Full replacement of typed contributions, not incremental mutation. Caller owns safe
## boundary checks and commits staged equipment/attribute changes only on acceptance.
## Profile changes at advancement remain W2; this method updates level and source rows.
func change_stat_inputs_v101(
	new_level: int, new_contributions: Array[TypedStatContribution],
	replacement_primary: EffectivePrimarySnapshot = null,
	replacement_mastery: W2MasteryCombatStamp = null,
	preserve_current_hp: bool = false
) -> StatChangeResult:
	var result := _new_stat_change()
	if not _validate_typed_replacement(replacement_primary, replacement_mastery, new_level, result):
		return result
	var stats := StatCalculator.calculate_v101(_profile, new_level, new_contributions, result.diagnostics)
	_commit_stat_change(new_level, stats, result, replacement_primary, replacement_mastery, preserve_current_hp)
	if result.accepted:
		_typed_rows = _copy_typed(new_contributions)
		_refresh_status_stats()
	return result


## Preflight for a serialized application checkpoint. Uses the same calculator
## and HP floor as the actual commit, without touching authoritative actor state.
## Caller must prevent intervening simulation steps/mutations before committing.
func preview_stat_inputs_v101(new_level: int, new_contributions: Array[TypedStatContribution],
		replacement_primary: EffectivePrimarySnapshot = null,
		replacement_mastery: W2MasteryCombatStamp = null,
		preserve_current_hp: bool = false) -> StatChangeResult:
	var result := _new_stat_change()
	if not _validate_typed_replacement(replacement_primary, replacement_mastery, new_level, result):
		return result
	var stats := StatCalculator.calculate_v101(_profile, new_level, new_contributions, result.diagnostics)
	_preview_stat_change(stats, result, preserve_current_hp)
	return result


func _validate_typed_replacement(replacement_primary: EffectivePrimarySnapshot,
		replacement_mastery: W2MasteryCombatStamp, new_level: int, result: StatChangeResult) -> bool:
	if not _uses_v101_stats:
		_reject_contract(result)
		return false
	if (_effective_primary != null) != (replacement_primary != null):
		result.diagnostics.add(CODE_STAT_CONTRACT_MISMATCH, _actor.label(), "effective_primary",
			"Effective-primary mode must match trusted spawn; supply a complete replacement when opted in.")
		return false
	if replacement_primary != null:
		result.diagnostics.merge(replacement_primary.validate())
	if (_w2_mastery != null) != (replacement_mastery != null):
		result.diagnostics.add(CODE_STAT_CONTRACT_MISMATCH, _actor.label(), "w2_mastery",
			"Mastery mode must match trusted spawn; submit the whole paired loadout.")
		return false
	return _check_mastery_pair(replacement_mastery, replacement_primary, new_level, result.diagnostics) \
		and result.diagnostics.is_valid()


static func _check_mastery_pair(stamp: W2MasteryCombatStamp, primary: EffectivePrimarySnapshot,
		level: int, diag: ValidationResult) -> bool:
	if stamp == null or stamp.valid_for(primary, level):
		return true
	diag.add(CODE_STAT_CONTRACT_MISMATCH, "actor_state", "w2_mastery",
		"Mastery must match the effective-primary family and character level.")
	return false


func _new_stat_change() -> StatChangeResult:
	var result := StatChangeResult.new()
	result.old_max_hp = _final_stats.max_hp
	result.new_max_hp = _final_stats.max_hp
	result.hp_before = _hp
	result.hp_after = _hp
	return result


func _reject_contract(result: StatChangeResult) -> void:
	result.diagnostics.add(
		CODE_STAT_CONTRACT_MISMATCH, _actor.label(), "contributions",
		"Stat input contract must match actor spawn contract."
	)


## One commit point for legacy and typed calculation results. Retains D15-h floor
## behavior when a reduction would put a living actor below one HP.
func _preview_stat_change(stats: StatBlock, result: StatChangeResult, preserve_current_hp: bool) -> void:
	if stats == null:
		return
	if _hp <= 0:
		result.diagnostics.add(CODE_ACTOR_DEAD, _actor.label(), "hp", "Dead actors cannot change stats.")
		return
	# Live gear only clamps current HP. Adding the max-HP delta on re-equip
	# would otherwise heal a wounded actor after the one-HP floor took effect.
	var delta: int = 0 if preserve_current_hp else stats.max_hp - _final_stats.max_hp
	result.accepted = true
	result.new_max_hp = stats.max_hp
	result.hp_after = clampi(_hp + delta, 1, stats.max_hp)


func _commit_stat_change(new_level: int, stats: StatBlock, result: StatChangeResult,
		replacement_primary: EffectivePrimarySnapshot = null,
		replacement_mastery: W2MasteryCombatStamp = null,
		preserve_current_hp: bool = false) -> void:
	_preview_stat_change(stats, result, preserve_current_hp)
	if not result.accepted:
		return
	_level = new_level
	_final_stats = stats
	if replacement_primary != null:
		_effective_primary = replacement_primary.duplicate_snapshot()
	if replacement_mastery != null:
		_w2_mastery = replacement_mastery.duplicate_stamp()
	_hp = result.hp_after


## Independent value snapshot for presentation/tests; mutating it never affects this state.
func to_snapshot(
	definition_id: StringName, character_id: StringName, position: Vector2, move_speed: float
) -> ActorSnapshot:
	return ActorSnapshot.create(
		_actor, definition_id, character_id, position, _hp, _final_stats.max_hp, move_speed
	)


static func _before(a: ActorCombatState, b: ActorCombatState) -> bool:
	if a._actor.actor_id != b._actor.actor_id:
		return a._actor.actor_id < b._actor.actor_id
	return a._actor.generation < b._actor.generation


static func _copy_typed(source: Array[TypedStatContribution]) -> Array[TypedStatContribution]:
	var copy: Array[TypedStatContribution] = []
	for contribution: TypedStatContribution in source:
		copy.append(contribution.duplicate_contribution())
	return copy


static func _copy_contributions(source: Array[StatContribution]) -> Array[StatContribution]:
	var copy: Array[StatContribution] = []
	for contribution: StatContribution in source:
		copy.append(contribution.duplicate_contribution())
	return copy
