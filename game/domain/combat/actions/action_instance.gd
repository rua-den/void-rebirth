class_name ActionInstance
extends RefCounted
## Pending request and accepted action timeline value. Only scheduler writes
## live instances; released copies are detached inputs to the future delivery phase.
var sequence: int = 0
var attempt_id: int = -1
var source: ActorRef
var target: ActorRef
var definition: ActionDef
var start_tick: int = -1
var release_tick: int = -1
var end_tick: int = -1
var speed_bps: int = 0
var source_stats: StatBlock
## Exactly the committed primary at accepted start for a supplemental action.
var source_effective_primary: EffectivePrimarySnapshot
## Qualified normal action only, detached before cooldown/flight.
var source_mastery: W2MasteryCombatStamp
## Detached learned passives let a released shot keep its source's build even
## if the actor retires before contact. Target criteria remain live.
var source_damage_effects: Array[ConditionalSkillEffect] = []
## Detached integer captured before spending resources/cooldown on accepted start.
var pre_defense_total: int = ActionDamageMath.INVALID_TOTAL
## On the scheduled parent, true when no release remains owed.
var released: bool = false
var impact_ticks: Array[int] = []
var next_impact_index: int = 0
var visited_targets: Array[int] = []
## Detached child ordinal; zero is also the historical single impact.
var impact_index: int = 0
var projectile_fan_index: int = 0
var leg_start_tick := -1
var leg_blocked := false
var lunge_origin: Vector2 = Vector2.ZERO
var lunge_endpoint: Vector2 = Vector2.ZERO
var lunge_duration_ticks: int = 0
var release_origin: Vector2 = Vector2.ZERO
var release_target: Vector2 = Vector2.ZERO
## On an opted-in parent, the first valid aim direction; also copied to its children.
var frozen_heading: Vector2 = Vector2.ZERO
## A child emitted after that initial aim sample, with no new target lookup.
var carries_frozen_heading: bool = false
## Detached area schedule created at accepted start; never re-read from ActionDef.
var area_telegraph: TelegraphedImpact
var area_zone: GroundZone
var area_max_targets: int = 0
var area_zone_coefficient_bps: int = 0
## Scheduled without a live source; delivery never looks the source up to land it.
var detached: bool = false


static func pending(p_source: ActorRef, p_target: ActorRef, def: ActionDef) -> ActionInstance:
	var item := ActionInstance.new()
	item.source = p_source.duplicate_ref()
	item.target = p_target.duplicate_ref()
	item.definition = def.duplicate_def()
	return item


func duplicate_instance() -> ActionInstance:
	var copy := ActionInstance.pending(source, target, definition)
	copy.sequence = sequence
	copy.attempt_id = attempt_id
	copy.start_tick = start_tick
	copy.release_tick = release_tick
	copy.end_tick = end_tick
	copy.speed_bps = speed_bps
	copy.source_stats = source_stats.duplicate_block() if source_stats != null else null
	if source_effective_primary != null:
		copy.source_effective_primary = source_effective_primary.duplicate_snapshot()
	if source_mastery != null:
		copy.source_mastery = source_mastery.duplicate_stamp()
	for effect: ConditionalSkillEffect in source_damage_effects:
		copy.source_damage_effects.append(effect.duplicate_effect())
	copy.pre_defense_total = pre_defense_total
	copy.released = released
	if not impact_ticks.is_empty():
		copy.impact_ticks = impact_ticks.duplicate()
		copy.impact_ticks.make_read_only()
	copy.next_impact_index = next_impact_index
	copy.visited_targets = visited_targets.duplicate()
	copy.impact_index = impact_index
	copy.projectile_fan_index = projectile_fan_index
	copy.leg_start_tick = leg_start_tick
	copy.leg_blocked = leg_blocked
	copy.lunge_origin = lunge_origin
	copy.lunge_endpoint = lunge_endpoint
	copy.lunge_duration_ticks = lunge_duration_ticks
	copy.release_origin = release_origin
	copy.release_target = release_target
	copy.frozen_heading = frozen_heading
	copy.carries_frozen_heading = carries_frozen_heading
	copy.area_telegraph = area_telegraph.duplicate_impact() if area_telegraph != null else null
	copy.area_zone = area_zone.duplicate_zone() if area_zone != null else null
	copy.area_max_targets = area_max_targets
	copy.area_zone_coefficient_bps = area_zone_coefficient_bps
	copy.detached = detached
	return copy


func next_release_tick() -> int:
	if released:
		return -1
	return release_tick if impact_ticks.is_empty() else impact_ticks[next_impact_index]


func matches_planned_release() -> bool:
	if definition.impact_offsets.is_empty():
		return impact_index == 0 and impact_ticks.is_empty()
	return (impact_index >= 0 and impact_index < impact_ticks.size()
		and impact_ticks.size() == definition.impact_offsets.size()
		and impact_ticks[impact_index] == release_tick
		and ActionTiming.duration_ticks(definition.impact_offsets[impact_index], speed_bps) == release_tick - start_tick)


## A guided pair shares its cast identity. The second flight needs its own sampled segment.
static func guided_key(sequence_id: int, index: int) -> int:
	return -sequence_id if index == 1 else sequence_id


func is_chain_hop() -> bool:
	return impact_index > 0 and definition.chain_radius > 0.0


func release_reach() -> float:
	return definition.chain_radius if is_chain_hop() else definition.contact_reach_units()


## Attempt-local delivery key. Aim/victim is not identity; the first child
## retains the existing int key, and siblings do not narrow the cast to 32 bits.
func delivery_key() -> Variant:
	return sequence if impact_index == 0 else "%d/%d" % [sequence, impact_index]


## A fan shares one accepted cast and one damage grant per victim, but each
## projectile has an independent visual lifetime and terminal event.
func presentation_sequence(fan_index: int = -1) -> int:
	var ordinal := projectile_fan_index if fan_index < 0 else fan_index
	if ordinal == 0:
		return sequence
	return ActionScheduler.MAX_TICK + sequence * ImpactShape.MAX_OFFSETS + ordinal


static func before(a: ActionInstance, b: ActionInstance) -> bool:
	if a.sequence != b.sequence:
		return a.sequence < b.sequence
	if a.impact_index != b.impact_index:
		return a.impact_index < b.impact_index
	return a.projectile_fan_index < b.projectile_fan_index


## Scoped diagnostic label (includes aim), not an authorization or delivery key.
func impact_key() -> String:
	return "%d/%d/%d/%d/%s" % [source.generation, attempt_id, sequence, impact_index, target.label()]
