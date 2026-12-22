class_name AreaDefinition
extends RefCounted
## Stable authored area entry. Order is authored and must not be inferred from the ID.

var id: StringName = &""
var order: int = -1
var playable: bool = false
var display_name: String = ""
var populated: bool = false

## V101 loop content fields; existing MVP fields remain compatible.
var rank_gate: StringName = &"base"
var level_min: int = 1
var level_max: int = 10
var unlock_requires_area_id: StringName = &""
var unlock_min_level: int = 1
var final_wave: int = 30
var boss_wave: int = 30
var farm_wave: int = 20
var intermission_ticks: int = 120
var farm_intermission_ticks: int = 180
var heal_pct: int = 30
var spawn_interval_ticks: int = 20
var enemy_cap: int = 10
var arena_shell_id: StringName = &"arena_default"
var roster: Array[StringName] = []
var new_archetype_id: StringName = &""
var previous_archetype_id: StringName = &""
var composition_rule_id: StringName = &"area_01_stock"
var hp_mult_bps: int = 10000
var atk_mult_bps: int = 10000
var def_add: int = 0
var xp_mult_bps: int = 10000
var currency_mult_bps: int = 10000
var item_tier_rule: Array[Dictionary] = []
var boss_id: StringName = &"hollow_warden"
var boss_display_name: String = "Hollow Warden"


static func create(p_id: StringName, p_order: int, p_playable: bool, p_display_name: String) -> AreaDefinition:
	var area := AreaDefinition.new()
	area.id = p_id
	area.order = p_order
	area.playable = p_playable
	area.display_name = p_display_name
	return area


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if id == &"":
		result.add(ValidationResult.CODE_EMPTY_ID, "area", "id", "Area id is required.")
	if order < 0:
		result.add(ValidationResult.CODE_NOT_POSITIVE, "area", "order", "Area order must be non-negative.")
	if display_name.strip_edges().is_empty():
		result.add(ValidationResult.CODE_EMPTY_ID, "area", "display_name", "Display name is required.")
	if level_min < 1 or level_max < level_min:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "area", "level_band", "Level band is invalid.")
	if final_wave < 1 or boss_wave < 1 or boss_wave > final_wave or farm_wave < 1 or farm_wave > final_wave:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "area", "waves", "Wave configuration is invalid.")
	if hp_mult_bps <= 0 or atk_mult_bps <= 0 or xp_mult_bps <= 0 or currency_mult_bps <= 0:
		result.add(ValidationResult.CODE_NOT_POSITIVE, "area", "multipliers", "Multipliers must be positive.")
	if spawn_interval_ticks < 1 or enemy_cap < 1:
		result.add(ValidationResult.CODE_NOT_POSITIVE, "area", "spawn", "Spawn values must be positive.")
	return result
