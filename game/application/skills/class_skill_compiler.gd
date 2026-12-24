class_name ClassSkillCompiler
extends RefCounted
## W3-09: turns {class, skill id, rank, equipped family} into a validated ActionDef or into
## passive stat rows. Pure: it reads the two skill catalogs and returns fresh values. It
## branches on the data of a row, never on a class or skill id.

const OK: StringName = &""
const UNKNOWN_SKILL: StringName = &"unknown_skill"
const WRONG_CLASS: StringName = &"wrong_class"
const NO_COMBAT_DEFINITION: StringName = &"no_combat_definition"
const WRONG_RANK: StringName = &"wrong_rank"
const WRONG_FAMILY: StringName = &"wrong_family"
const UNSUPPORTED_DELIVERY: StringName = &"unsupported_delivery"
const INVALID_DEFINITION: StringName = &"invalid_definition"


class Compiled extends RefCounted:
	var reason: StringName = &""
	var accepted: bool:
		get:
			return reason == &""
	## Set for an accepted active; null otherwise.
	var action: ActionDef
	## Filled for an accepted passive; empty otherwise.
	var rows: Array[TypedStatContribution] = []


## V101-D61: pure query for the learn and rank-up gate. It can be true while `compile`
## still answers UNSUPPORTED_DELIVERY.
static func has_live_definition(skill_id: StringName) -> bool:
	return V101SkillCombatCatalog.has_definition(skill_id)


static func compile(class_id: StringName, skill_id: StringName, rank: int,
		equipped_family: StringName) -> Compiled:
	return compile_definition(V101SkillCatalog.find(skill_id),
		V101SkillCombatCatalog.definition(skill_id), class_id, rank, equipped_family)


## The same for an explicit tree node and combat row, so a data-only variant needs no code.
## A null node is an unknown skill and an empty row has no combat definition.
static func compile_definition(node: SkillNodeDef, definition: Dictionary, class_id: StringName,
		rank: int, equipped_family: StringName) -> Compiled:
	if node == null:
		return _rejected(UNKNOWN_SKILL)
	if node.class_id != class_id:
		return _rejected(WRONG_CLASS)
	if definition.is_empty():
		return _rejected(NO_COMBAT_DEFINITION)
	if rank < 1 or rank > node.max_rank:
		return _rejected(WRONG_RANK)
	if V101ItemTemplate.FAMILY_CLASSES.get(equipped_family, &"") != node.class_id:
		return _rejected(WRONG_FAMILY)
	var type: StringName = definition.get("type", &"")
	if type == V101SkillCombatCatalog.PASSIVE and node.kind == SkillNodeDef.PASSIVE:
		return _passive(node, definition, rank)
	if type != V101SkillCombatCatalog.ACTION or node.kind != SkillNodeDef.ACTIVE:
		return _rejected(INVALID_DEFINITION)
	if definition.get("delivery", &"") != ActionDef.INSTANT:
		return _rejected(UNSUPPORTED_DELIVERY)
	return _area_action(node, definition, rank, equipped_family)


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
	var values: Array = definition["values"]
	if values.size() != node.max_rank:
		return _rejected(INVALID_DEFINITION)
	var out := Compiled.new()
	for stat: Array in definition["stats"]:
		var row := TypedStatContribution.create(node.skill_id, stat[0], stat[1], values[rank - 1])
		if not row.validate("stats").is_valid():
			return _rejected(INVALID_DEFINITION)
		out.rows.append(row)
	return out


static func _area_action(node: SkillNodeDef, definition: Dictionary, rank: int,
		equipped_family: StringName) -> Compiled:
	var coefficients: Array = definition["coefficient_bps"]
	var impacts: Array = definition["impacts"]
	var shape := _shape(definition["shape"])
	if coefficients.size() != node.max_rank or impacts.is_empty() or shape == null:
		return _rejected(INVALID_DEFINITION)
	var action := ActionDef.new()
	action.action_id = node.skill_id
	action.origin_family_id = equipped_family
	action.category = ActionDef.CLASS_ACTIVE
	action.delivery_kind = ActionDef.INSTANT
	action.damage_channel = definition["channel"]
	action.coefficient_bps = synergy_value(node, coefficients, rank, equipped_family)
	action.speed_channel = definition["speed_channel"]
	action.windup_ticks = impacts[0]
	action.recovery_ticks = int(definition["end_tick"]) - action.windup_ticks
	if impacts.size() > 1:
		action.impact_offsets.assign(impacts)
	# One lane per skill, so a recompiled action keeps its running cooldown.
	action.cooldown_group = node.skill_id
	action.cooldown_ticks = node.cooldown_ticks
	action.resource_id = node.resource_id
	action.resource_cost = node.resource_cost
	action.area_shape = shape
	action.area_center_source = definition["center_source"]
	action.area_max_targets = definition["max_targets"]
	if action.area_center_source:
		action.range_units = action.area_reach_units()
	for status: Dictionary in definition["statuses"]:
		var magnitude: Variant = status["magnitude_bps"]
		if magnitude is Array:
			if (magnitude as Array).size() != node.max_rank:
				return _rejected(INVALID_DEFINITION)
			magnitude = magnitude[rank - 1]
		action.statuses.append(StatusDef.create(status["id"], magnitude, status["duration_ticks"]))
	if not action.validate().is_valid():
		return _rejected(INVALID_DEFINITION)
	var out := Compiled.new()
	out.action = action
	return out


## The host places and aims the shape at the accepted start; null for a bad row.
static func _shape(row: Dictionary) -> ImpactShape:
	match row["kind"]:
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
