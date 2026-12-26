class_name MilestoneCatalog
extends RefCounted
## EXT-72 milestone catalog (LOOP_SYSTEMS 5.2). Pure data: stable id, reward and whether the
## current build can reach it. Codex, enhancement and Rift rows wait for their features; elites
## exist since P1-WP08 but no elite milestone has been added.
## ms.bounty.* and ms.mastery.* are reached through the rules.

## M(area) of LOOP_SYSTEMS 4.4 in basis points, area_01 first (EXT-04).
const AREA_MULT_BPS: Array[int] = [10000, 18000, 30000, 30000, 36000, 42000, 48000, 54000]
## Existing first-kill visibility cutoff. Area-clear visibility comes from the live area catalog.
const LIVE_AREAS: int = 3
## Enemy id -> home area number, in first-appearance order (18 rows).
const ENEMIES: Dictionary = {
	"grunt": 1, "swarmer": 1, "brute": 1, "hollow_warden": 1, "spitter": 2, "mire_matron": 2,
	"shieldbearer": 3, "quarry_colossus": 3, "splitter": 4, "ember_khan": 4, "totem": 5,
	"abbess_of_tides": 5, "charger": 6, "gearwright": 6, "caster": 7, "weeping_stag": 7,
	"phaser": 8, "herald_of_the_void": 8}
const LEVELS: Array[int] = [10, 20, 30, 40, 50, 60, 70, 80]
const MASTERY: Dictionary = {8: 10, 15: 25, 25: 50} # mastery level -> cogs
const BOUNTY_TOTALS: Dictionary = {10: 100, 50: 400, 100: 800, 250: 1500} # claims -> gold

static var _rows: Array[Dictionary] = []
static var _by_id: Dictionary = {}


## Ordered rows: {id, label, gold, cogs, sp, title, available}. Treat as read-only.
static func rows() -> Array[Dictionary]:
	if _rows.is_empty():
		_build()
	return _rows


static func find(id: String) -> Dictionary:
	rows()
	return _by_id.get(id, {})


static func area_gold(base: int, area_number: int) -> int:
	@warning_ignore("integer_division")
	return base * AREA_MULT_BPS[area_number - 1] / 10000


static func _add(id: String, label: String, gold: int, cogs: int, available: bool,
		title: String = "", sp: int = 0) -> void:
	var row := {"id": id, "label": label, "gold": gold, "cogs": cogs, "sp": sp,
		"title": title, "available": available}
	row.make_read_only()
	_rows.append(row)
	_by_id[id] = row


static func _build() -> void:
	for enemy: String in ENEMIES:
		var area: int = ENEMIES[enemy]
		_add("ms.first_kill." + enemy, "First kill: " + enemy.capitalize(), area_gold(20, area), 0,
			area <= LIVE_AREAS)
	# Match the authoritative authored area names and population. Keep all eight
	# stable IDs for save compatibility and the existing reward multipliers.
	for definition: AreaDefinition in AreaCatalog.shared().areas:
		var area := definition.order + 1
		_add("ms.area_clear." + String(definition.id), "First clear: " + definition.display_name,
			area_gold(150, area), area_gold(30, area), definition.populated,
			"Cleared: " + definition.display_name, 1 if area >= 4 else 0)
	for level: int in LEVELS:
		@warning_ignore("integer_division")
		var cogs := level / 2
		_add("ms.level.%d" % level, "Reach level %d" % level, 50 * level, cogs, level <= 30,
			"Foundation" if level == 30 else ("Threshold" if level == 80 else ""))
	_add("ms.foundation", "Ready for Rank I", 0, 50, true, "Ready to Rank")
	_add("ms.rank1", "Commit a Rank I profession", 500, 0, true)
	for family: StringName in V101ItemTemplate.weapon_families():
		for level: int in MASTERY:
			_add("ms.mastery.%s.%d" % [family, level], "%s mastery %d" % [String(family).capitalize(), level],
				0, MASTERY[level], level <= AttributeAllocation.BASE_CAP)
	_add("ms.first_silver", "First Silver item", 0, 10, true)
	_add("ms.first_gold", "First Gold item", 0, 50, true)
	_add("ms.first_salvage", "First salvage", 20, 0, true)
	for total: int in BOUNTY_TOTALS:
		_add("ms.bounty.%d" % total, "Claim %d bounties" % total, BOUNTY_TOTALS[total], 0, true,
			"Hunter" if total == 100 else "")
