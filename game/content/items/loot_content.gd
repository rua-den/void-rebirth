class_name LootContent
extends Resource
## Authored loot tables and per-enemy-type drop chances (D08, fixture-v1-delegated-2026-12-13:
## temporary balance). Entries are ordered; the weighted pick walks them in order (D08).

const FIXTURE_LABEL: StringName = &"fixture-v1-delegated-2026-12-13"
const TABLE_TIER1: StringName = &"tier1"
const TABLE_TIER2: StringName = &"tier2"
const TABLE_TIER3: StringName = &"tier3"
const TABLE_BOSS: StringName = &"boss"

## table_id -> {"ids": Array[StringName], "weights": Array[int]} (parallel, ordered).
@export var tables: Dictionary = {}
## enemy type id -> drop chance in percent (1..100). Boss is not listed: guaranteed.
@export var drop_pct_by_enemy: Dictionary = {}
## Conquest waves 1..tier1_max_wave use tier1; up to tier2_max_wave tier2; above (and farm) tier3.
@export var tier1_max_wave: int = 10
@export var tier2_max_wave: int = 20


static func fixture() -> LootContent:
	var content := LootContent.new()
	content.tables = {
		TABLE_TIER1: _table([&"rusted_blade", &"patched_hide", &"bone_charm", &"iron_falchion"], [3, 3, 2, 1]),
		TABLE_TIER2: _table([&"iron_falchion", &"ironbound_mail", &"ember_sigil", &"rusted_blade", &"patched_hide"], [2, 2, 2, 1, 1]),
		TABLE_TIER3: _table([&"warden_edge", &"hollow_plate", &"void_shard", &"iron_falchion", &"ironbound_mail", &"ember_sigil"], [2, 2, 2, 1, 1, 1]),
		TABLE_BOSS: _table([&"warden_edge", &"hollow_plate", &"void_shard"], [1, 1, 1]),
	}
	content.drop_pct_by_enemy = {&"grunt": 12, &"swarmer": 6, &"brute": 30}
	return content


static func _table(ids: Array[StringName], weights: Array[int]) -> Dictionary:
	return {"ids": ids, "weights": weights}


func table_total(table_id: StringName) -> int:
	if not tables.has(table_id):
		return 0
	var total: int = 0
	for weight: int in tables[table_id]["weights"]:
		total += weight
	return total


func validate(catalog: ItemCatalog) -> ValidationResult:
	var result := ValidationResult.new()
	for table_id: StringName in [TABLE_TIER1, TABLE_TIER2, TABLE_TIER3, TABLE_BOSS]:
		if not tables.has(table_id):
			result.add(ValidationResult.CODE_NULL_VALUE, String(table_id), "tables", "Required table missing.")
	for table_id: Variant in tables.keys():
		var source: String = String(table_id)
		var table: Dictionary = tables[table_id]
		var ids: Array = table.get("ids", [])
		var weights: Array = table.get("weights", [])
		if ids.is_empty() or ids.size() != weights.size():
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "entries", "ids/weights must be nonempty and parallel.")
			continue
		for index: int in ids.size():
			if catalog != null and not catalog.has_template(ids[index]):
				result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "ids[%d]" % index, "Unknown template id.")
			if weights[index] <= 0:
				result.add(ValidationResult.CODE_NOT_POSITIVE, source, "weights[%d]" % index, "Weight must be positive.")
	for enemy: Variant in drop_pct_by_enemy.keys():
		var pct: int = drop_pct_by_enemy[enemy]
		if pct < 1 or pct > 100:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, String(enemy), "drop_pct", "Drop percent must be 1..100.")
	if tier1_max_wave < 1 or tier2_max_wave <= tier1_max_wave:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "loot_content", "tier_waves", "Need 1 <= tier1_max_wave < tier2_max_wave.")
	return result
