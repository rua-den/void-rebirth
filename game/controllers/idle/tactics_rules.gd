extends RefCounted
## The same finite vocabulary drives the editor and validation.
## Each clause has a type and the exact named arguments below.

const PRESETS := ["aggressive", "balanced", "defensive"]
## V101-D97: class slots in cast order; a rank fills as many as it has, the rest stay empty.
const CLASS_SLOTS := ["class_1", "class_2", "class_3", "class_4"]
const SLOTS := ["class_1", "class_2", "class_3", "class_4", "weapon"]
const IDS := ["r1", "r2", "r3", "r4", "r5", "r6"]
const CONDITIONS := {
	"self_hp_below": ["pct"], "self_hp_above": ["pct"], "resource_at_least": ["n"],
	"enemies_within": ["radius", "count"], "target_is": ["kind"],
	"target_hp_below": ["pct"], "target_hp_above": ["pct"], "slot_ready": ["slot"],
	"status_missing": ["status_id"],
}
const ACTIONS := {"cast": ["slot"], "hold": ["slot"], "retarget": ["mode"], "stance": ["move"]}
const LIMITS := {"pct": [5, 95, 5], "radius": [30, 200, 10], "count": [1, 10, 1], "n": [0, 100, 1]}
const OPTIONS := {"slot": SLOTS, "kind": ["elite", "boss", "ranged", "any"],
	"mode": ["nearest", "lowest_hp", "highest_hp", "elite_first", "boss_first"],
	"move": ["close_in", "kite"], "status_id": StatusDef.IDS}


static func valid(draft: Variant, ranked: bool) -> bool:
	if not draft is Dictionary or draft.size() != 3 or not draft.get("auto") is bool \
			or not draft.get("preference") is String or draft.preference not in PRESETS \
			or not draft.get("custom_rules") is Array or draft.custom_rules.size() > IDS.size():
		return false
	var seen := {}
	for row: Variant in draft.custom_rules:
		if not row is Dictionary or row.size() != 4 or not row.get("id") is String \
				or row.id not in IDS or seen.has(row.id) or not row.get("enabled") is bool \
				or not row.get("when") is Array or row.when.is_empty() or row.when.size() > 3 \
				or not _valid_clause(row.get("then"), ACTIONS, ranked):
			return false
		seen[row.id] = true
		for condition: Variant in row.when:
			if not _valid_clause(condition, CONDITIONS, ranked):
				return false
	return true


static func _valid_clause(clause: Variant, schema: Dictionary, ranked: bool) -> bool:
	if not clause is Dictionary or not clause.get("type") is String or not schema.has(clause.type):
		return false
	if not ranked and clause.type == "resource_at_least":
		return false
	var fields: Array = schema[clause.type]
	if clause.size() != fields.size() + 1:
		return false
	for field: String in fields:
		var value: Variant = clause.get(field)
		if LIMITS.has(field):
			var bounds: Array = LIMITS[field]
			if not value is int or value < bounds[0] or value > bounds[1] or value % bounds[2] != 0:
				return false
		elif not value is String or value not in OPTIONS[field]:
			return false
	return true


static func clause(kind: String, value: Variant = null, count: int = 1) -> Dictionary:
	var fields: Array = CONDITIONS.get(kind, ACTIONS.get(kind))
	var field: String = fields[0]
	if value == null:
		value = LIMITS[field][0] if LIMITS.has(field) else String(OPTIONS[field][0])
	var out := {"type": kind}
	out[field] = value
	if fields.size() == 2:
		out["count"] = count
	return out


static func defaults(profession: String) -> Array:
	var rows: Array
	match profession:
		"warrior":
			rows = [[clause("self_hp_below", 40), clause("slot_ready", "class_2"), clause("cast", "class_2")],
				[clause("enemies_within", 90, 3), clause("cast", "class_1")],
				[clause("target_is", "elite"), clause("cast", "weapon")]]
		"archer":
			rows = [[clause("enemies_within", 60), clause("self_hp_below", 60), clause("stance", "kite")],
				[clause("enemies_within", 120, 3), clause("cast", "class_1")],
				[clause("target_is", "boss"), clause("cast", "class_2")]]
		"wizard":
			rows = [[clause("resource_at_least", 40), clause("enemies_within", 80, 3), clause("cast", "class_1")],
				[clause("enemies_within", 50, 2), clause("cast", "class_2")],
				[clause("target_is", "boss"), clause("retarget", "boss_first")]]
		"brawler":
			rows = [[clause("resource_at_least", 60), clause("cast", "class_1")],
				[clause("self_hp_below", 45), clause("cast", "class_2")],
				[clause("target_hp_below", 20), clause("retarget", "lowest_hp")]]
		"assassin":
			rows = [[clause("target_is", "elite"), clause("cast", "class_1")],
				[clause("target_hp_below", 30), clause("cast", "class_2")],
				[clause("enemies_within", 40, 3), clause("self_hp_below", 50), clause("stance", "kite")]]
		_:
			rows = [[clause("target_is", "boss"), clause("retarget", "boss_first")]]
	for i in rows.size():
		var action: Dictionary = rows[i].pop_back()
		rows[i] = {"id": IDS[i], "enabled": true, "when": rows[i], "then": action}
	return rows
