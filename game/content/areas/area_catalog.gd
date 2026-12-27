class_name AreaCatalog
extends WorldCatalog
## Frozen V101 area metadata and normalized enemy rows. Content only.

const AREA_IDS: Array[StringName] = [&"area_01", &"area_02", &"area_03", &"area_04",
		&"area_05", &"area_06", &"area_07", &"area_08"]
const _AREA_NAMES: Array[String] = ["Ashen Outskirts", "Hollow Marsh", "Bone Quarry", "Cinder Steppe", "Drowned Abbey", "Rust Labyrinth", "Pale Canopy", "Void Threshold"]
const _BOSSES: Array[StringName] = [&"hollow_warden", &"mire_matron", &"quarry_colossus", &"ember_khan", &"abbess_of_tides", &"gearwright", &"weeping_stag", &"herald_of_the_void"]
const _BOSS_NAMES: Array[String] = ["Hollow Warden", "Mire Matron", "Quarry Colossus", "Ember Khan", "Abbess of Tides", "Gearwright", "Weeping Stag", "Herald of the Void"]
const _ROSTERS: Array[Array] = [
	[&"grunt", &"swarmer", &"brute"], [&"grunt", &"swarmer", &"brute", &"spitter"],
	[&"grunt", &"swarmer", &"brute", &"shieldbearer", &"spitter"],
	[&"grunt", &"swarmer", &"brute", &"shieldbearer", &"splitter", &"cinder_bomber", &"ash_caller"],
	[&"grunt", &"swarmer", &"brute", &"totem", &"splitter", &"bell_ringer", &"undertow"],
	[&"grunt", &"swarmer", &"brute", &"charger", &"totem", &"riveter", &"vent_keeper", &"turret"],
	[&"grunt", &"swarmer", &"brute", &"caster", &"charger"],
	[&"grunt", &"swarmer", &"brute", &"phaser", &"caster"]]
const _NEW: Array[StringName] = [&"", &"spitter", &"shieldbearer", &"splitter", &"totem", &"charger", &"caster", &"phaser"]
const _PREV: Array[StringName] = [&"", &"", &"spitter", &"shieldbearer", &"splitter", &"totem", &"charger", &"caster"]
const _HP: Array[int] = [10000, 22000, 30000, 65000, 95000, 130000, 170000, 220000] # Area 03: owner approved 2026-12-23
const _ATK: Array[int] = [10000, 18000, 20000, 40000, 53000, 68000, 84000, 102000] # Area 03: owner approved 2026-12-23
const _DEF: Array[int] = [0, 2, 5, 8, 12, 16, 21, 26]
const _XP: Array[int] = [10000, 12000, 18000, 30000, 36000, 42000, 48000, 54000] # P1-WP13 retune for V101-D39
const _CURRENCY: Array[int] = [10000, 16000, 25000, 35000, 45000, 60000, 75000, 90000]
const _CAP: Array[int] = [10, 12, 12, 14, 14, 14, 14, 14]
const _BASE_AREA_COUNT: int = 3
const _CINDER_AREA: StringName = &"area_04"
const _ABBEY_AREA: StringName = &"area_05"
const _RUST_AREA: StringName = &"area_06"
const _MINIBOSSES := {&"area_04": &"coal_warden", &"area_05": &"drowned_prior", &"area_06": &"iron_bailiff", &"area_07": &"briar_hart", &"area_08": &"rift_keeper"}
const _MINIBOSS_NAMES := {&"coal_warden": "Coal Warden", &"drowned_prior": "Drowned Prior", &"iron_bailiff": "Iron Bailiff", &"briar_hart": "Briar Hart", &"rift_keeper": "Rift Keeper"}
const _MINIBOSS_WAVE: int = 10
const _ARENA_SHELL_ID: StringName = &"arena_default"
## First boss clear currency (WORLD_AND_LOOT 3.2/3.3): x gold, y cogs. The Warden has none.
const _FIRST_CLEAR: Array[Vector2i] = [Vector2i(0, 0), Vector2i(300, 60), Vector2i(600, 120), Vector2i(1500, 300), Vector2i(2000, 400), Vector2i(3000, 600), Vector2i(4000, 800), Vector2i(6000, 1200)]
static var _shared: AreaCatalog

static func populated_area_count() -> int:
	return _AREA_NAMES.size()

## Boss identity shared by rewards and targeting; every authored area boss.
static func is_boss_id(id: StringName) -> bool:
	return _BOSSES.has(id)

## Display name of an authored boss; empty for any other enemy.
static func boss_display_name(id: StringName) -> String:
	var index := _BOSSES.find(id)
	return "" if index < 0 else _BOSS_NAMES[index]

## A named ordinary-wave opponent is not a final boss or an elite.
static func miniboss_display_name(id: StringName) -> String:
	return _MINIBOSS_NAMES.get(id, "")

## One read-only instance for lookups on the reward and spawn paths. Never mutate its rows;
## live() and production() return private copies.
static func shared() -> AreaCatalog:
	if _shared == null:
		_shared = production()
	return _shared

static func first_clear_currency(area_id: StringName) -> Vector2i:
	var index := AREA_IDS.find(area_id)
	return _FIRST_CLEAR[index] if index >= 0 and index < _FIRST_CLEAR.size() else Vector2i.ZERO

## The catalog the live composition plays: every populated area is playable.
static func live() -> AreaCatalog:
	var catalog := production()
	if catalog != null:
		for area: AreaDefinition in catalog.areas:
			area.playable = area.populated
	return catalog

static func production() -> AreaCatalog:
	var catalog := AreaCatalog.new()
	catalog.areas = _area_definitions()
	if not catalog.configure():
		return null
	return catalog

func validate() -> ValidationResult:
	var result := ValidationResult.new()
	result.merge(super.validate())
	if areas.size() != AREA_IDS.size():
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "area_catalog", "areas", "Exactly eight reserved areas are required.")
	for index: int in areas.size():
		var area: AreaDefinition = areas[index]
		if index >= AREA_IDS.size() or area == null or area.id != AREA_IDS[index] or area.order != index:
			result.add(ValidationResult.CODE_OUT_OF_ORDER_SEQUENCE, "area_catalog", "areas", "Area ids and order must remain stable.")
			continue
		if index >= _AREA_NAMES.size():
			if area.populated:
				result.add(ValidationResult.CODE_OUT_OF_RANGE, "area_catalog", "areas", "Reserved area cannot be populated.")
			continue
		if not area.populated:
			result.add(ValidationResult.CODE_NULL_VALUE, "area_catalog", "areas", "Authored area must be populated.")
			continue
		if area.rank_gate != _rank_gate(index) or area.unlock_min_level != _min_level(index):
			result.add(ValidationResult.CODE_OUT_OF_ORDER_SEQUENCE, "area_catalog", "entry_gate", "Area rank or level gate does not match its authored row.")
		if area.miniboss_id != _MINIBOSSES.get(area.id, &"") or area.miniboss_wave != (_MINIBOSS_WAVE if _MINIBOSSES.has(area.id) else 0):
			result.add(ValidationResult.CODE_OUT_OF_ORDER_SEQUENCE, "area_catalog", "miniboss", "Area miniboss does not match its authored row.")
		if area.boss_id != _BOSSES[index] or area.unlock_requires_area_id != (StringName("") if index == 0 else AREA_IDS[index - 1]):
			result.add(ValidationResult.CODE_OUT_OF_ORDER_SEQUENCE, "area_catalog", "area_content", "Area boss or predecessor id does not match its authored row.")
		if area.roster != _ROSTERS[index]:
			result.add(ValidationResult.CODE_OUT_OF_ORDER_SEQUENCE, "area_catalog", "roster", "Area roster does not match its authored row.")
		if area.new_archetype_id != _NEW[index] or area.previous_archetype_id != _PREV[index]:
			result.add(ValidationResult.CODE_OUT_OF_ORDER_SEQUENCE, "area_catalog", "archetypes", "Area archetype ids do not match their authored row.")
		var expected_rule := &"area_01_stock" if index == 0 else StringName("area_%02d_formula" % (index + 1))
		if area.arena_shell_id != _ARENA_SHELL_ID or area.composition_rule_id != expected_rule or area.item_tier_rule != _tier_rule(index):
			result.add(ValidationResult.CODE_OUT_OF_ORDER_SEQUENCE, "area_catalog", "references", "Area content references do not match the authored row.")
		if area.boss_id == &"" or not _BOSSES.has(area.boss_id) or area.roster.is_empty() or (area.id != &"area_01" and not area.roster.has(area.new_archetype_id)):
			result.add(ValidationResult.CODE_EMPTY_ID, "area_catalog", "area_content", "Populated area requires boss and roster ids.")
		if area.previous_archetype_id != &"" and not area.roster.has(area.previous_archetype_id):
			result.add(ValidationResult.CODE_EMPTY_ID, "area_catalog", "area_content", "Previous archetype must be in roster.")
		var roster_ids: Dictionary = {}
		for archetype_id: StringName in area.roster:
			if roster_ids.has(archetype_id):
				result.add(ValidationResult.CODE_DUPLICATE_ID, "area_catalog", "roster", "Duplicate archetype id.")
			roster_ids[archetype_id] = true
	return result
## Ordinary composition or boss lookup. Empty means an unknown/unpopulated area
## or an invalid wave; no fallback content is silently substituted.
func wave_counts(area_id: StringName, wave: int) -> Dictionary:
	var area := find(area_id)
	if area == null or not area.populated or wave < 1 or wave > area.final_wave:
		return {}
	if wave == area.boss_wave:
		return {area.boss_id: 1, &"grunt": WaveFixture.BOSS_ESCORT_COUNT} if area.id == &"area_01" else {area.boss_id: 1}
	if area.id != &"area_01" and wave > 20:
		return {}
	if area.id == &"area_01":
		var stock := WaveFixture.counts(wave)
		return {&"grunt": stock.x, &"swarmer": stock.y, &"brute": stock.z}
	var new_cap := _archetype_cap(area.new_archetype_id)
	var previous_cap := _archetype_cap(area.previous_archetype_id)
	var counts := WaveFixture.area_counts(wave, area.new_archetype_id, area.previous_archetype_id, new_cap, previous_cap)
	if area.id == _CINDER_AREA:
		# Introduce one new threat at a time and preserve the existing spawn budget.
		if wave == area.miniboss_wave:
			_replace_one(counts, &"brute", area.miniboss_id)
		elif wave >= 8:
			_replace_one(counts, &"brute", &"cinder_bomber")
		if wave >= 12:
			_replace_one(counts, &"shieldbearer", &"ash_caller")
	elif area.id == _ABBEY_AREA:
		# Each additional large role replaces a scheduled large slot.
		if wave == area.miniboss_wave:
			_replace_one(counts, &"brute", area.miniboss_id)
		elif wave >= 8:
			_replace_one(counts, &"brute", &"bell_ringer")
		if wave >= 12:
			_replace_one(counts, &"splitter", &"undertow")
	elif area.id == _RUST_AREA:
		# New machine roles replace large slots, never increase the scheduled budget.
		if wave == area.miniboss_wave:
			_replace_one(counts, &"brute", area.miniboss_id)
		elif wave >= 8:
			_replace_one(counts, &"brute", &"riveter")
		if wave >= 12:
			_replace_one(counts, &"charger", &"vent_keeper")
		if wave >= 14:
			_replace_one(counts, &"totem", &"turret")
	elif area.miniboss_id != &"" and wave == area.miniboss_wave:
		_replace_one(counts, &"brute", area.miniboss_id)
	return counts

static func _archetype_cap(id: StringName) -> int:
	if id == &"spitter":
		return 5
	if id == &"totem":
		return 2
	if id == &"charger":
		return 3
	return 4

static func _replace_one(counts: Dictionary, previous_id: StringName, replacement_id: StringName) -> void:
	counts[previous_id] -= 1
	counts[replacement_id] = 1

## Authored interleave order of the Area 02+ ordinary waves (EXT-44). Empty for Area 01,
## which keeps its stock shuffled schedule.
func wave_order(area_id: StringName) -> Array[StringName]:
	var order: Array[StringName] = []
	var area := find(area_id)
	if area == null or not area.populated or area.id == &"area_01":
		return order
	for id: StringName in [&"grunt", area.new_archetype_id, &"swarmer", area.previous_archetype_id, &"brute"]:
		if id != &"":
			order.append(id)
	if area.id == _CINDER_AREA:
		order.append_array([&"ash_caller", &"cinder_bomber", area.miniboss_id])
	elif area.id == _ABBEY_AREA:
		order.append_array([&"undertow", &"bell_ringer", area.miniboss_id])
	elif area.id == _RUST_AREA:
		order.append_array([&"turret", &"vent_keeper", &"riveter", area.miniboss_id])
	elif area.miniboss_id != &"":
		order.append(area.miniboss_id)
	return order

func farm_counts(area_id: StringName) -> Dictionary:
	var area := find(area_id)
	if area == null or not area.populated:
		return {}
	return wave_counts(area_id, area.farm_wave)

static func _area_definitions() -> Array[AreaDefinition]:
	var result: Array[AreaDefinition] = []
	for index: int in AREA_IDS.size():
		var area_name := _AREA_NAMES[index] if index < _AREA_NAMES.size() else "Reserved Area %02d" % (index + 1)
		var area := AreaDefinition.create(AREA_IDS[index], index, index == 0, area_name)
		if index >= _AREA_NAMES.size():
			result.append(area)
			continue
		area.rank_gate = _rank_gate(index)
		area.level_min = _min_level(index)
		area.level_max = 10 + index * 10
		area.unlock_requires_area_id = &"" if index == 0 else AREA_IDS[index - 1]
		area.unlock_min_level = area.level_min
		area.final_wave = 30 if index == 0 else 21
		area.boss_wave = area.final_wave
		area.farm_wave = 20 if index == 0 else 15
		for archetype_id: StringName in _ROSTERS[index]:
			area.roster.append(archetype_id)
		area.new_archetype_id = _NEW[index]
		area.previous_archetype_id = _PREV[index]
		area.composition_rule_id = &"area_01_stock" if index == 0 else StringName("area_%02d_formula" % (index + 1))
		area.item_tier_rule = _tier_rule(index)
		area.hp_mult_bps = _HP[index]
		area.atk_mult_bps = _ATK[index]
		area.def_add = _DEF[index]
		area.xp_mult_bps = _XP[index]
		area.currency_mult_bps = _CURRENCY[index]
		area.enemy_cap = _CAP[index]
		area.boss_id = _BOSSES[index]
		area.boss_display_name = _BOSS_NAMES[index]
		if _MINIBOSSES.has(area.id):
			area.miniboss_id = _MINIBOSSES[area.id]
			area.miniboss_wave = _MINIBOSS_WAVE
		area.populated = true
		result.append(area)
	return result

static func _rank_gate(index: int) -> StringName:
	return AttributeAllocation.BASE if index < _BASE_AREA_COUNT else AttributeAllocation.RANK_1

static func _min_level(index: int) -> int:
	return maxi(1, index * 10)

static func _tier_rule(index: int) -> Array[Dictionary]:
	if index > AREA_IDS.find(_RUST_AREA):
		return [{"from_wave": 1, "tier": 3}]
	if AREA_IDS[index] == _RUST_AREA:
		return [{"from_wave": 1, "tier": 2}, {"from_wave": 10, "tier": 3}]
	return [{"from_wave": 1, "tier": 1 if index < _BASE_AREA_COUNT else 2}]
