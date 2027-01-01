class_name ClassSkillCompiler
extends RefCounted
## W3-09: turns {class, skill id, rank, equipped family} into a validated ActionDef or into
## passive contributions. Pure: it reads the two skill catalogs and returns fresh values. It
## branches on the data of a row, never on a class or skill id.

const OK: StringName = &""
const UNKNOWN_SKILL: StringName = &"unknown_skill"
const WRONG_CLASS: StringName = &"wrong_class"
const NO_COMBAT_DEFINITION: StringName = &"no_combat_definition"
const WRONG_RANK: StringName = &"wrong_rank"
const WRONG_FAMILY: StringName = &"wrong_family"
const UNSUPPORTED_DELIVERY: StringName = &"unsupported_delivery"
const INVALID_DEFINITION: StringName = &"invalid_definition"
## Keys an area action row needs besides `type` and `delivery`.
const AREA_KEYS: Array[String] = ["speed_channel", "channel", "coefficient_bps", "shape",
	"center_source", "max_targets", "impacts", "end_tick", "statuses"]
const ZONE_KEYS: Array[String] = ["duration", "interval", "coefficient_bps", "statuses"]
## Optional class-action keys; passive rows cannot silently consume them.
const ACTION_OPTION_KEYS: Array[String] = ["offsets", "final_statuses", "chain",
	"blink_offset", "blink_behind", "traverse_line", "auto_reserve"]
const AREA_OPTION_KEYS: Array[String] = ["offsets", "blink_offset", "blink_behind", "traverse_line"]
const STATUS_KEYS: Array[String] = ["id", "magnitude_bps", "duration_ticks"]
## Keys a self-cast row needs besides `type` and `delivery` (V101-D62).
const SELF_KEYS: Array[String] = ["speed_channel", "impacts", "end_tick", "statuses"]
## The numbers each shape kind needs.
const SHAPE_KEYS: Dictionary = {
	ImpactShape.Kind.CIRCLE: ["radius"],
	ImpactShape.Kind.CONE: ["range_units", "angle_degrees"],
	ImpactShape.Kind.LINE: ["range_units", "width"],
	ImpactShape.Kind.RING: ["inner_radius", "radius"],
}


class Compiled extends RefCounted:
	var reason: StringName = &""
	var accepted: bool:
		get:
			return reason == &""
	## Set for an accepted active; null otherwise.
	var action: ActionDef
	## Unconditional stat contributions.
	var rows: Array[TypedStatContribution] = []
	## Contributions evaluated from live combat state.
	var conditions: Array[ConditionalSkillEffect] = []
	var timed_regen_bps: int = 0


## V101-D61: pure query for the learn and rank-up gate.
static func has_live_definition(skill_id: StringName) -> bool:
	return V101SkillCombatCatalog.has_definition(skill_id)


static func compile(class_id: StringName, skill_id: StringName, rank: int,
		equipped_family: StringName, learned: Dictionary = {}) -> Compiled:
	return compile_definition(V101SkillCatalog.find(skill_id),
		V101SkillCombatCatalog.definition(skill_id), class_id, rank, equipped_family, learned)


## The same for an explicit tree node and combat row, so a data-only variant needs no code.
## A null node is an unknown skill and an empty row has no combat definition. Only an
## active needs a family of its class: a learned passive applies with any weapon or none
## (V101-D22), and synergy never touches it (V101-D65).
static func compile_definition(node: SkillNodeDef, definition: Dictionary, class_id: StringName,
		rank: int, equipped_family: StringName, learned: Dictionary = {}) -> Compiled:
	if node == null:
		return _rejected(UNKNOWN_SKILL)
	if node.class_id != class_id:
		return _rejected(WRONG_CLASS)
	if definition.is_empty():
		return _rejected(NO_COMBAT_DEFINITION)
	if rank < 1 or rank > node.max_rank:
		return _rejected(WRONG_RANK)
	var type: Variant = definition.get("type")
	if not type is StringName:
		return _rejected(INVALID_DEFINITION)
	if type == V101SkillCombatCatalog.PASSIVE and node.kind == SkillNodeDef.PASSIVE:
		if ACTION_OPTION_KEYS.any(func(key: String) -> bool: return definition.has(key)):
			return _rejected(INVALID_DEFINITION)
		return _passive(node, definition, rank)
	if type != V101SkillCombatCatalog.ACTION or node.kind != SkillNodeDef.ACTIVE:
		return _rejected(INVALID_DEFINITION)
	if V101ItemTemplate.FAMILY_CLASSES.get(equipped_family, &"") != node.class_id:
		return _rejected(WRONG_FAMILY)
	var delivery: Variant = definition.get("delivery")
	if not delivery is StringName or not _valid_action_options(definition, node.max_rank):
		return _rejected(INVALID_DEFINITION)
	if definition.has("chain"):
		return _chain_action(node, definition, rank, equipped_family)
	if delivery == ActionDef.UTILITY or (delivery == ActionDef.MELEE and definition.get("traverse_targets") == true):
		return _target_action(node, definition, rank, equipped_family, learned)
	if delivery == ActionDef.SELF:
		return _self_action(node, definition, rank, equipped_family, learned)
	if delivery == ActionDef.MELEE and definition.has("lunge_ticks"):
		return _lunge_action(node, definition, rank, equipped_family)
	if delivery != ActionDef.INSTANT:
		return _rejected(UNSUPPORTED_DELIVERY)
	return _area_action(node, definition, rank, equipped_family, learned)


## A direct, target-selected INSTANT chain is not an area action. Each hop scales
## from the first (already synergy-adjusted) coefficient, not from the previous hop.
@warning_ignore("integer_division")
static func _chain_action(node: SkillNodeDef, row: Dictionary, rank: int, family: StringName) -> Compiled:
	if row["delivery"] != ActionDef.INSTANT:
		return _rejected(INVALID_DEFINITION)
	for key: String in AREA_OPTION_KEYS + ["shape", "center_source", "max_targets", "follow_caster",
			"zone", "traverse_targets", "lunge_ticks"]:
		if row.has(key):
			return _rejected(INVALID_DEFINITION)
	var impacts: Variant = row.get("impacts")
	var coefficients: Variant = row.get("coefficient_bps")
	var statuses: Variant = row.get("statuses")
	if (not row.get("speed_channel") is StringName or not row.get("channel") is StringName
			or not _is_cast_range(row.get("cast_range")) or not row.get("end_tick") is int
			or not impacts is Array or impacts.size() < 2 or not impacts.all(_is_int)
			or not _is_ranked(coefficients, node.max_rank)
			or not coefficients.all(func(bps: int) -> bool: return bps > 0 and bps <= DamageRequest.MAX_COEFFICIENT_BPS)
			or not statuses is Array or not statuses.all(_is_status.bind(node.max_rank))):
		return _rejected(INVALID_DEFINITION)
	var chain: Dictionary = row["chain"]
	var falloff: Variant = chain.get("falloff_bps")
	if not _is_cast_range(chain.get("radius")) or not falloff is Array or falloff.size() != impacts.size() - 1:
		return _rejected(INVALID_DEFINITION)
	if not falloff.all(func(bps: Variant) -> bool: return bps is int and bps > 0 and bps <= StatRegistry.BPS):
		return _rejected(INVALID_DEFINITION)
	var action := _class_action(node, row, ActionDef.INSTANT, family)
	action.range_units = row["cast_range"]
	action.damage_channel = row["channel"]
	action.coefficient_bps = synergy_value(node, coefficients, rank, family)
	action.statuses = _statuses(statuses, rank)
	action.impact_offsets.assign(impacts)
	action.chain_radius = chain["radius"]
	for bps: int in falloff:
		action.chain_coefficients.append(action.coefficient_bps * bps / StatRegistry.BPS)
	return _accepted(action, row, rank)


static func _target_action(node: SkillNodeDef, row: Dictionary, rank: int, family: StringName,
		learned: Dictionary) -> Compiled:
	if not row.get("speed_channel") is StringName or not _is_cast_range(row.get("cast_range")) \
			or not row.get("impacts") is Array or row["impacts"].is_empty() or not row["impacts"].all(_is_int) \
			or not row.get("end_tick") is int:
		return _rejected(INVALID_DEFINITION)
	var action := _class_action(node, row, row["delivery"], family)
	action.range_units = row["cast_range"]
	var upgrade := V101SkillCombatCatalog.learned_upgrade(node.skill_id, learned)
	if action.delivery_kind == ActionDef.MELEE:
		if not row.get("channel") is StringName or not _is_ranked(row.get("coefficient_bps"), node.max_rank):
			return _rejected(INVALID_DEFINITION)
		action.damage_channel = row["channel"]
		action.coefficient_bps = synergy_value(node, row["coefficient_bps"], rank, family)
		action.traverse_targets = true
		action.impact_offsets.assign(upgrade.get("impacts", row["impacts"]))
		action.recovery_ticks = int(upgrade.get("end_tick", row["end_tick"])) - action.windup_ticks
	else:
		if row["impacts"].size() != 1 or not row.get("statuses") is Array \
				or not row["statuses"].all(_is_status.bind(node.max_rank)):
			return _rejected(INVALID_DEFINITION)
		action.coefficient_bps = 0
		action.statuses = _statuses(row["statuses"], rank)
		action.refund_group = upgrade.get("refund_group", &"")
		if row.has("charge_bps"):
			if not _is_ranked(row["charge_bps"], node.max_rank) or not row.get("charge_ticks") is int:
				return _rejected(INVALID_DEFINITION)
			action.charge_bps = row["charge_bps"][rank - 1]
			action.charge_ticks = row["charge_ticks"]
	return _accepted(action, row, rank)


static func _lunge_action(node: SkillNodeDef, row: Dictionary, rank: int, family: StringName) -> Compiled:
	if not row.get("speed_channel") is StringName or not row.get("channel") is StringName \
			or not _is_ranked(row.get("coefficient_bps"), node.max_rank) \
			or not row.get("impacts") is Array or row["impacts"].size() != 1 or not row["impacts"][0] is int \
			or not row.get("end_tick") is int or not row["lunge_ticks"] is int or row["lunge_ticks"] <= 0 \
			or not _is_cast_range(row.get("cast_range")) or not _is_cast_range(row.get("contact_range")) \
			or not row.get("statuses") is Array or not row["statuses"].all(_is_status.bind(node.max_rank)):
		return _rejected(INVALID_DEFINITION)
	var action := _class_action(node, row, ActionDef.MELEE, family)
	action.damage_channel = row["channel"]
	action.coefficient_bps = synergy_value(node, row["coefficient_bps"], rank, family)
	action.range_units = row["cast_range"]
	action.lunge_ticks = row["lunge_ticks"]
	action.lunge_contact_units = row["contact_range"]
	action.statuses = _statuses(row["statuses"], rank)
	return _accepted(action, row, rank)


## V101-D65: the rank's entry of `values`, raised while the branch family is equipped.
## It is for active damage coefficients and self-cast Haste magnitudes only.
@warning_ignore("integer_division")
static func synergy_value(node: SkillNodeDef, values: Array, rank: int,
		equipped_family: StringName) -> int:
	var value: int = values[rank - 1]
	if equipped_family != node.synergy_family_id:
		return value
	return value * V101SkillCombatCatalog.SYNERGY_BPS / StatRegistry.BPS


static func _passive(node: SkillNodeDef, definition: Dictionary, rank: int) -> Compiled:
	var values: Variant = definition.get("values")
	if not _is_ranked(values, node.max_rank):
		return _rejected(INVALID_DEFINITION)
	if definition.has("stun_ticks"):
		if definition.size() != 3 or not _is_ranked(definition["stun_ticks"], node.max_rank):
			return _rejected(INVALID_DEFINITION)
		var proc := ConditionalSkillEffect.new()
		proc.kind = ConditionalSkillEffect.Kind.NORMAL_STUN
		proc.source_id = node.skill_id
		proc.normal_count = values[rank - 1]
		proc.stun_ticks = definition["stun_ticks"][rank - 1]
		if not proc.validate().is_valid():
			return _rejected(INVALID_DEFINITION)
		var trigger := Compiled.new()
		trigger.conditions.append(proc)
		return trigger
	if definition.has("timed_regen"):
		if definition.size() != 3 or not definition["timed_regen"] is StringName \
				or definition["timed_regen"] != V101SkillCatalog.resource_id(node.class_id) \
				or not values.all(func(value: int) -> bool: return value > 0 and value <= StatRegistry.BPS):
			return _rejected(INVALID_DEFINITION)
		var regen := Compiled.new()
		regen.timed_regen_bps = values[rank - 1]
		return regen
	if definition.has("condition"):
		if definition.has("stats"):
			return _rejected(INVALID_DEFINITION)
		return _conditional_passive(node, definition["condition"], values[rank - 1])
	var stats: Variant = definition.get("stats")
	if not stats is Array or not (stats as Array).all(_is_stat):
		return _rejected(INVALID_DEFINITION)
	var out := Compiled.new()
	for stat: Array in stats:
		var row := TypedStatContribution.create(node.skill_id, stat[0], stat[1], stat[2] if stat.size() == 3 else values[rank - 1])
		if not row.validate("stats").is_valid():
			return _rejected(INVALID_DEFINITION)
		out.rows.append(row)
	return out


static func _conditional_passive(node: SkillNodeDef, condition: Variant, value_bps: int) -> Compiled:
	if not condition is Dictionary:
		return _rejected(INVALID_DEFINITION)
	var kind: Variant = condition.get("kind")
	var threshold: Variant = condition.get("threshold_bps", 0)
	var distance: Variant = condition.get("distance_units", 0.0)
	var statuses: Variant = condition.get("status_ids", [])
	if (not kind is int or not threshold is int or (not distance is int and not distance is float)
			or not statuses is Array or not (statuses as Array).all(func(id: Variant) -> bool: return id is StringName)):
		return _rejected(INVALID_DEFINITION)
	var effect := ConditionalSkillEffect.new()
	effect.source_id = node.skill_id
	effect.kind = kind as ConditionalSkillEffect.Kind
	effect.value_bps = value_bps
	effect.threshold_bps = threshold
	effect.distance_units = distance
	effect.status_ids.assign(statuses)
	if not effect.validate().is_valid():
		return _rejected(INVALID_DEFINITION)
	var out := Compiled.new()
	out.conditions.append(effect)
	return out

@warning_ignore("integer_division")
static func _area_action(node: SkillNodeDef, definition: Dictionary, rank: int,
		equipped_family: StringName, learned: Dictionary) -> Compiled:
	if not _is_area_row(definition, node.max_rank):
		return _rejected(INVALID_DEFINITION)
	var coefficients: Array = definition["coefficient_bps"]
	var impacts: Array = definition["impacts"]
	var shape := _shape(definition["shape"])
	if shape == null:
		return _rejected(INVALID_DEFINITION)
	var action := _class_action(node, definition, ActionDef.INSTANT, equipped_family)
	var upgrade := V101SkillCombatCatalog.learned_upgrade(node.skill_id, learned)
	if not upgrade.is_empty():
		impacts = upgrade["impacts"]
		action.echo_bps = upgrade.get("echo_bps", 0)
		if upgrade.has("radius"):
			shape.radius = upgrade["radius"]
		action.recovery_ticks = int(upgrade["end_tick"]) - action.windup_ticks
		action.cooldown_ticks += upgrade["cooldown_delta_ticks"]
		if upgrade.has("final_stun_ticks"):
			action.final_impact_statuses.append(StatusDef.create(StatusDef.STUN, 0, upgrade["final_stun_ticks"]))
	action.damage_channel = definition["channel"]
	action.coefficient_bps = synergy_value(node, coefficients, rank, equipped_family)
	if upgrade.has("splash_bps"):
		action.splash_radius = upgrade["splash_radius"]
		action.splash_limit = upgrade["splash_limit"]
		action.splash_coefficient_bps = action.coefficient_bps * int(upgrade["splash_bps"]) / StatRegistry.BPS
	if upgrade.has("coefficient_multiplier_bps"):
		action.coefficient_bps = action.coefficient_bps * int(upgrade["coefficient_multiplier_bps"]) / StatRegistry.BPS
	if impacts.size() > 1:
		action.impact_offsets.assign(impacts)
	action.area_shape = shape
	action.area_center_source = definition["center_source"]
	action.area_follows_caster = definition.get("follow_caster", false)
	action.area_max_targets = definition["max_targets"]
	action.range_units = action.area_reach_units() if action.area_center_source else definition["cast_range"]
	action.statuses = _statuses(definition["statuses"], rank)
	if definition.has("zone") or upgrade.has("after_zone"):
		var zone: Dictionary = upgrade.get("after_zone", definition.get("zone", {}))
		if not _is_zone(zone, node.max_rank):
			return _rejected(INVALID_DEFINITION)
		action.area_zone_duration_ticks = zone["duration"]
		action.area_zone_pulse_interval_ticks = zone["interval"]
		action.area_zone_coefficient_bps = synergy_value(node, zone["coefficient_bps"], rank, equipped_family)
		action.area_zone_statuses = _statuses(zone["statuses"], rank)
		action.area_zone_statuses.append_array(_statuses(upgrade.get("pulse_statuses", []), rank))
		action.first_pulse_statuses = _statuses(upgrade.get("first_pulse_statuses", []), rank)
	return _accepted(action, definition, rank)


## V101-D62: one release on the caster, no damage. V101-D65: synergy raises the magnitude.
static func _self_action(node: SkillNodeDef, definition: Dictionary, rank: int,
		equipped_family: StringName, learned: Dictionary) -> Compiled:
	if not _is_self_row(definition, node.max_rank):
		return _rejected(INVALID_DEFINITION)
	var action := _class_action(node, definition, ActionDef.SELF, equipped_family)
	action.coefficient_bps = 0
	action.statuses = _statuses(definition["statuses"], rank)
	var upgrade := V101SkillCombatCatalog.learned_upgrade(node.skill_id, learned)
	for status: StatusDef in action.statuses:
		status.haste_effect = upgrade.get("haste_effect", &"")
		status.magnitude_bps = synergy_value(node, [status.magnitude_bps], 1, equipped_family)
	return _accepted(action, definition, rank)


## The fields every class active takes from its tree node and row. The row is already checked.
static func _class_action(node: SkillNodeDef, definition: Dictionary, delivery: StringName,
		equipped_family: StringName) -> ActionDef:
	var action := ActionDef.new()
	action.action_id = node.skill_id
	action.origin_family_id = equipped_family
	action.category = ActionDef.CLASS_ACTIVE
	action.delivery_kind = delivery
	action.speed_channel = definition["speed_channel"]
	action.windup_ticks = definition["impacts"][0]
	action.recovery_ticks = definition["end_tick"] - action.windup_ticks
	# One lane per skill, so a recompiled action keeps its running cooldown.
	action.cooldown_group = node.skill_id
	action.cooldown_ticks = node.cooldown_ticks
	action.resource_id = node.resource_id
	action.resource_cost = node.resource_cost
	return action


## Validate the optional row syntax before any delivery route allocates an action.
static func _valid_action_options(row: Dictionary, max_rank: int) -> bool:
	for key: String in ["auto_reserve", "traverse_line", "blink_behind"]:
		if row.has(key) and not row[key] is bool:
			return false
	if row.has("blink_offset") and not _is_cast_range(row["blink_offset"]):
		return false
	if row.has("blink_behind") and not row.has("blink_offset"):
		return false
	if row.has("chain") and not row["chain"] is Dictionary:
		return false
	if row.has("offsets"):
		var offsets: Variant = row["offsets"]
		if not offsets is Array or offsets.is_empty() or offsets.size() > 8:
			return false
		if not offsets.all(func(value: Variant) -> bool: return value is Vector2 and value.is_finite()):
			return false
	if row.has("final_statuses"):
		var statuses: Variant = row["final_statuses"]
		if not statuses is Array or not statuses.all(_is_status.bind(max_rank)):
			return false
	return true


## Shared binding preserves the defaults of all existing rows and delegates placement,
## timing, duplicated status IDs and numerical bounds to the typed ActionDef oracle.
static func _accepted(action: ActionDef, row: Dictionary, rank: int) -> Compiled:
	action.auto_reserve = row.get("auto_reserve", false)
	if AREA_OPTION_KEYS.any(func(key: String) -> bool: return row.has(key)) and action.area_shape == null:
		return _rejected(INVALID_DEFINITION)
	if row.has("offsets"):
		action.area_shape = action.area_shape.repeated(PackedVector2Array(row["offsets"]))
		if action.area_shape == null:
			return _rejected(INVALID_DEFINITION)
		if action.area_center_source:
			action.range_units = action.area_reach_units()
	if row.has("blink_offset"):
		action.area_blink_offset = row["blink_offset"]
		action.area_blink_behind = row.get("blink_behind", false)
		action.area_locks_movement = true
	if row.get("traverse_line", false):
		action.traverse_line = true
		action.area_locks_movement = true
	if row.has("final_statuses"):
		if action.impact_offsets.size() < 2:
			return _rejected(INVALID_DEFINITION)
		action.final_impact_statuses.append_array(_statuses(row["final_statuses"], rank))
	if not action.validate().is_valid():
		return _rejected(INVALID_DEFINITION)
	var out := Compiled.new()
	out.action = action
	return out


static func _is_self_row(row: Dictionary, max_rank: int) -> bool:
	if not row.has_all(SELF_KEYS):
		return false
	var impacts: Variant = row["impacts"]
	var statuses: Variant = row["statuses"]
	return (row["speed_channel"] is StringName and row["end_tick"] is int
		and impacts is Array and (impacts as Array).size() == 1 and (impacts as Array).all(_is_int)
		and statuses is Array and not (statuses as Array).is_empty()
		and (statuses as Array).all(_is_status.bind(max_rank)))


## The rank's applications from rows that passed `_is_status`.
static func _statuses(rows: Array, rank: int) -> Array[StatusDef]:
	var out: Array[StatusDef] = []
	for row: Dictionary in rows:
		var magnitude: Variant = row["magnitude_bps"]
		if magnitude is Array:
			magnitude = magnitude[rank - 1]
		out.append(StatusDef.create(row["id"], magnitude, row["duration_ticks"], false,
			row.get("normal_gain_x100", 0)))
	return out


## Validate both placement forms and any optional ground zone before building an ActionDef.
static func _is_area_row(row: Dictionary, max_rank: int) -> bool:
	if not row.has_all(AREA_KEYS):
		return false
	var impacts: Variant = row["impacts"]
	var statuses: Variant = row["statuses"]
	var centred: Variant = row["center_source"]
	return (row["speed_channel"] is StringName and row["channel"] is StringName
		and _is_ranked(row["coefficient_bps"], max_rank)
		and centred is bool
		and row.get("follow_caster", false) is bool
		and (centred or (not row.get("follow_caster", false) and _is_cast_range(row.get("cast_range"))))
		and (not row.has("zone") or (not centred and _is_zone(row["zone"], max_rank)))
		and row["max_targets"] is int and row["end_tick"] is int
		and impacts is Array and not (impacts as Array).is_empty() and (impacts as Array).all(_is_int)
		and statuses is Array and (statuses as Array).all(_is_status.bind(max_rank)))


static func _is_cast_range(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value > 0.0


static func _is_zone(zone: Variant, max_rank: int) -> bool:
	if not zone is Dictionary or not (zone as Dictionary).has_all(ZONE_KEYS):
		return false
	var statuses: Variant = zone["statuses"]
	var coefficients: Variant = zone["coefficient_bps"]
	return (zone["duration"] is int and zone["duration"] > 0
		and zone["interval"] is int and zone["interval"] > 0
		and _is_ranked(coefficients, max_rank)
		and (coefficients as Array).all(func(value: int) -> bool: return value > 0)
		and statuses is Array and (statuses as Array).all(_is_status.bind(max_rank)))


static func _is_status(row: Variant, max_rank: int) -> bool:
	if not row is Dictionary or not (row as Dictionary).has_all(STATUS_KEYS):
		return false
	var magnitude: Variant = row["magnitude_bps"]
	return (row["id"] is StringName and row["duration_ticks"] is int
		and (magnitude is int or _is_ranked(magnitude, max_rank))
		and (row as Dictionary).get("normal_gain_x100", 0) is int)


static func _is_stat(row: Variant) -> bool:
	return (row is Array and (row as Array).size() in [2, 3] and row[0] is StringName
		and row[1] is StringName and (row.size() == 2 or row[2] is int))


## One integer per rank.
static func _is_ranked(values: Variant, max_rank: int) -> bool:
	return values is Array and (values as Array).size() == max_rank and (values as Array).all(_is_int)


static func _is_int(value: Variant) -> bool:
	return value is int


## The host places and aims the shape at the accepted start; null for a bad row.
static func _shape(value: Variant) -> ImpactShape:
	if not value is Dictionary:
		return null
	var row: Dictionary = value
	var kind: Variant = row.get("kind")
	if not kind is int or not SHAPE_KEYS.has(kind):
		return null
	for key: String in SHAPE_KEYS[kind]:
		var number: Variant = row.get(key)
		if not number is float and not number is int:
			return null
	match kind:
		ImpactShape.Kind.CIRCLE:
			return ImpactShape.circle(Vector2.ZERO, row["radius"])
		ImpactShape.Kind.CONE:
			return ImpactShape.cone(Vector2.ZERO, Vector2.RIGHT, row["range_units"], row["angle_degrees"])
		ImpactShape.Kind.LINE:
			return ImpactShape.line(Vector2.ZERO, Vector2.RIGHT, row["range_units"], row["width"])
		ImpactShape.Kind.RING:
			return ImpactShape.ring(Vector2.ZERO, row["inner_radius"], row["radius"])
	return null


static func _rejected(reason: StringName) -> Compiled:
	var out := Compiled.new()
	out.reason = reason
	return out
