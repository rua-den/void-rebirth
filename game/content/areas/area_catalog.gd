class_name AreaCatalog
extends WorldCatalog
## Frozen V101 area metadata and normalized enemy rows. Content only.

const AREA_IDS: Array[StringName] = [&"area_01", &"area_02", &"area_03", &"area_04",
		&"area_05", &"area_06", &"area_07", &"area_08"]
const _AREA_NAMES: Array[String] = ["Ashen Outskirts", "Hollow Marsh", "Bone Quarry", "Cinder Steppe",
		"Drowned Abbey", "Rust Labyrinth", "Pale Canopy", "Void Threshold"]
const _BOSSES: Array[StringName] = [&"hollow_warden", &"mire_matron", &"quarry_colossus", &"ember_khan",
		&"abbess", &"gearwright", &"weeping_stag", &"herald"]
const _ROSTERS: Array[Array] = [
	[&"grunt", &"swarmer", &"brute"], [&"grunt", &"swarmer", &"brute", &"spitter"],
	[&"grunt", &"swarmer", &"brute", &"shieldbearer", &"spitter"],
	[&"grunt", &"swarmer", &"brute", &"splitter", &"shieldbearer"],
	[&"grunt", &"swarmer", &"brute", &"totem", &"splitter"],
	[&"grunt", &"swarmer", &"brute", &"charger", &"totem"],
	[&"grunt", &"swarmer", &"brute", &"caster", &"charger"],
	[&"grunt", &"swarmer", &"brute", &"phaser", &"caster"]]
const _NEW: Array[StringName] = [&"", &"spitter", &"shieldbearer", &"splitter", &"totem", &"charger", &"caster", &"phaser"]
const _PREV: Array[StringName] = [&"", &"", &"spitter", &"shieldbearer", &"splitter", &"totem", &"charger", &"caster"]
const _HP: Array[int] = [10000, 22000, 40000, 65000, 95000, 130000, 170000, 220000]
const _ATK: Array[int] = [10000, 18000, 28000, 40000, 53000, 68000, 84000, 102000]
const _DEF: Array[int] = [0, 2, 5, 8, 12, 16, 21, 26]
const _XP: Array[int] = [10000, 18000, 30000, 30000, 36000, 42000, 48000, 54000]
const _CURRENCY: Array[int] = [10000, 16000, 25000, 35000, 45000, 60000, 75000, 90000]
const _CAP: Array[int] = [10, 12, 12, 14, 14, 14, 14, 14]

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
	for index: int in AREA_IDS.size():
		if index >= areas.size() or areas[index] == null or areas[index].id != AREA_IDS[index]:
			result.add(ValidationResult.CODE_OUT_OF_ORDER_SEQUENCE, "area_catalog", "areas", "Area ids must remain ordered and stable.")
	for area: AreaDefinition in areas:
		if area != null:
			result.merge(area.validate())
	for index: int in 3:
		if index >= areas.size() or areas[index] == null or not areas[index].populated:
			result.add(ValidationResult.CODE_NULL_VALUE, "area_catalog", "areas", "Area %02d must be populated." % (index + 1))
	for area: AreaDefinition in areas:
		if area == null or not area.populated:
			continue
		if area.boss_id == &"" or area.roster.is_empty() or (area.id != &"area_01" and not area.roster.has(area.new_archetype_id)):
			result.add(ValidationResult.CODE_EMPTY_ID, "area_catalog", "area_content", "Populated area requires boss and roster ids.")
		if area.previous_archetype_id != &"" and not area.roster.has(area.previous_archetype_id):
			result.add(ValidationResult.CODE_EMPTY_ID, "area_catalog", "area_content", "Previous archetype must be in roster.")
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
	var new_cap := 5 if area.new_archetype_id == &"spitter" else 4
	return WaveFixture.area_counts(wave, area.new_archetype_id, area.previous_archetype_id, new_cap, 4)

func farm_counts(area_id: StringName) -> Dictionary:
	var area := find(area_id)
	if area == null or not area.populated:
		return {}
	return wave_counts(area_id, area.farm_wave)

static func _area_definitions() -> Array[AreaDefinition]:
	var result: Array[AreaDefinition] = []
	for index: int in AREA_IDS.size():
		var area := AreaDefinition.create(AREA_IDS[index], index, index == 0, _AREA_NAMES[index])
		if index >= 3:
			area.display_name = "Reserved Area %02d" % (index + 1)
			result.append(area)
			continue
		area.rank_gate = &"base" if index < 3 else &"rank1"
		area.level_min = 1 + index * 10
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
		area.hp_mult_bps = _HP[index]
		area.atk_mult_bps = _ATK[index]
		area.def_add = _DEF[index]
		area.xp_mult_bps = _XP[index]
		area.currency_mult_bps = _CURRENCY[index]
		area.enemy_cap = _CAP[index]
		area.boss_id = _BOSSES[index]
		area.populated = true
		result.append(area)
	return result

