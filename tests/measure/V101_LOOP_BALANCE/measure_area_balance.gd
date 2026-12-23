extends GutTest
## Balance measurement, not a regression test; it is registered in no suite and asserts only
## that the runs were set up. Each case is one whole conquest through the live services with a
## Tier I loadout: the family's weapon and all seven wearables at Bronze mid rolls, attributes
## split between the family's primary and VIT, and the mastery that kill EXP alone gives.
##
## One wrapper file per area and family, named case_<area number>_<family>.gd, holding only
## `extends "res://tests/measure/V101_LOOP_BALANCE/measure_area_balance.gd"`, run through the isolated runner:
##   gate_sharded.py ROOT OUT --scripts tests/measure/V101_LOOP_BALANCE/case_02_sword.gd --diagnostic-deadline 3600
## Every result is one "MEASURE|..." line in the suite log. VOID_MEASURE_LEVELS and
## VOID_MEASURE_SEEDS (comma separated) narrow one launch to part of the matrix.

const Rig = preload("res://tests/integration/V101_LOOP_AREA_RUNTIME/area_rig.gd")
const LEVELS: Dictionary = {"01": [1, 5], "02": [10, 12, 14], "03": [20, 22, 25]}
const SEEDS: Array[int] = [11, 23, 47]
const PRIMARY: Dictionary = {&"sword": &"str", &"slingshot": &"agi", &"wand": &"int",
	&"gloves": &"str", &"dagger": &"agi"}


class Outfitted extends Rig:
	static var family: StringName = &"sword"

	func _outfit(candidate: Dictionary, character: StringName) -> void:
		var diag := ValidationResult.new()
		var catalog := V101W2PlaytestPolicy.create_reward_kit(diag).catalog(diag)
		var items := V101ItemWireCodec.decode(candidate, catalog, diag)
		var templates: Array[StringName] = [V101W2TrialWeaponDefinitions.schema2_template_id(family)]
		for slot: StringName in V101W2WearableContent.SLOTS:
			templates.append(V101W2WearableContent.template_id(slot))
		var level: int = candidate["characters"][String(character)]["level"]
		for template_id: StringName in templates:
			var main: Array[ItemRolledValue] = []
			for rule: ItemRollRule in (catalog[template_id] as V101ItemTemplate).main_roll_rules:
				if rule.quality_id == &"bronze":
					@warning_ignore("integer_division")
					var middle: int = (rule.minimum + rule.maximum) / 2
					main.append(ItemRolledValue.create(&"", rule.stat_id, rule.kind, middle))
			var before := items.inventory(character)
			items = items.stage_admit(character, template_id, &"bronze", main, [], diag)
			for id: StringName in items.inventory(character):
				if not before.has(id):
					items = items.stage_equip(character, id, &"base", &"base", level, true, diag)
		candidate.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
		var row: Dictionary = candidate["characters"][String(character)]
		row.merge(V101ItemWireCodec.encode_location(items, character), true)
		var earned := 0
		for completed: int in range(1, level):
			earned += 15 + 8 * completed + completed * completed
		row["mastery_by_family"] = {String(family): earned * ProgressionRecord.POINTS_X100_SCALE}
		if not diag.is_valid():
			errors.append("outfit: " + diag.summary())


func test_measure() -> void:
	var parts: PackedStringArray = (get_script() as Script).resource_path.get_file().get_basename().split("_", true, 2)
	var area: String = parts[1]
	Outfitted.family = StringName(parts[2])
	if not Rig.guard(self):
		return
	for level: int in _numbers("VOID_MEASURE_LEVELS", LEVELS[area]):
		for seed_value: int in _numbers("VOID_MEASURE_SEEDS", SEEDS):
			var rig := Outfitted.new(StringName("area_" + area), level,
				{PRIMARY[Outfitted.family]: 50, &"vit": 50}, seed_value)
			var equipped: StringName = rig.runtime.weapon_family()
			rig.run(90000)
			var cleared: bool = rig.conquest_tick > 0
			var boss_ticks := -1
			if rig.boss_spawn_tick >= 0:
				boss_ticks = (rig.conquest_tick if cleared else rig.session.host().tick()) - rig.boss_spawn_tick
			print("MEASURE|%s|%s|%d|%d|%s|%d|%d|%d|%d|%s|%d" % [area, Outfitted.family, level, seed_value,
				"clear" if cleared else ("death" if rig.director.is_failed() else "timeout"),
				rig.director.run.wave, boss_ticks, rig.lowest_hp_pct, rig.session.host().tick(),
				equipped, rig.errors.size()])
			if not rig.errors.is_empty():
				print("MEASURE_ERROR ", rig.errors)
			assert_eq(equipped, Outfitted.family)
			assert_eq(rig.errors, PackedStringArray())
			rig.dispose()
			Rig.clean()


static func _numbers(variable: String, fallback: Array) -> Array:
	var text := OS.get_environment(variable)
	if text.is_empty():
		return fallback
	var out: Array = []
	for part: String in text.split(",", false):
		out.append(part.to_int())
	return out
