extends RefCounted
## V101-D102: throwaway saves at the Rank II and III doorsteps, built from a real new profile and
## written through the real codec. Mockup data only; never point it at a player's save.
## `lv79`/`lv149` still miss requirements; `lv80_ready`/`lv150_ready` can promote and hold one
## level of banked EXP, so the promotion itself shows Lv.81 or Lv.151.

const KINDS: Array[StringName] = [&"lv79", &"lv80_ready", &"lv149", &"lv150_ready"]
const HERO: StringName = &"char_1"
const _FACTS: Dictionary = {
	&"lv79": {"rank": &"rank_1", "level": 79, "fragments": 2, "floor": 0, "ready": false},
	&"lv80_ready": {"rank": &"rank_1", "level": 80, "fragments": 3, "floor": 0, "ready": true},
	&"lv149": {"rank": &"rank_2", "level": 149, "fragments": 9, "floor": 19, "ready": false},
	&"lv150_ready": {"rank": &"rank_2", "level": 150, "fragments": 10, "floor": 20, "ready": true},
}


## `game` is an initialized rewarded game whose first character is untouched.
static func write(game: MvpGame, kind: StringName, diag: ValidationResult) -> bool:
	var data := profile(game, kind, diag)
	if data.is_empty():
		return false
	var source := game.profile_store
	var store := ProfileSaveStore.create_v101(source._v101_catalog, diag, source.save_directory,
		source._v101_skill_catalog)
	if store == null:
		return false
	var saved := store.save_snapshot(SaveSnapshot.create(data))
	diag.merge(saved.diagnostics)
	return saved.succeeded()


static func profile(game: MvpGame, kind: StringName, diag: ValidationResult) -> Dictionary:
	if not KINDS.has(kind):
		diag.add(ValidationResult.CODE_UNKNOWN_KIND, "rank_fixture", "kind", "Unknown fixture kind.")
		return {}
	var facts: Dictionary = _FACTS[kind]
	var rank: StringName = facts.rank
	var level: int = facts.level
	# Rank II facts wear the gear their own rank allows: Tier IV meets G3.
	var spec := {"rank": rank, "level": level, "fragments": facts.fragments, "floor": facts.floor,
		"tier": RankRules.top_gear_tier(rank), "actives": 2}
	var data := build(game, spec, diag)
	if data.is_empty():
		return {}
	var row: Dictionary = data["characters"][String(HERO)]
	var table := ExpFixtureData.for_rank(ExpFixtureData.w1_table(), rank)
	row["exp"] = 0 if facts.ready else table.exp_to_next(level) - 1
	row["exp_reserve"] = table.exp_to_next(level - 1) if facts.ready else 0
	return data


## One character of any profession with Areas 01-08 cleared and eight minimum-roll Bronze
## pieces. `spec` needs rank, level and tier; optional: class, family, fragments, floor,
## placed (false leaves the attribute points unspent), actives (0 learns the whole tree and
## fills the rank's slots), quality and mastery (the weapon family's mastery level).
static func build(game: MvpGame, spec: Dictionary, diag: ValidationResult) -> Dictionary:
	var rank: StringName = spec.rank
	var level: int = spec.level
	var class_id: StringName = spec.get("class", &"warrior")
	var family: StringName = spec.get("family", V101ClassCatalog.families(class_id)[0])
	var fragments: int = spec.get("fragments", 1)
	var floor_id: int = spec.get("floor", 0)
	var data := game._v101.snapshot()
	var row: Dictionary = data["characters"][String(HERO)]
	var earned := AttributeAllocation.earned_for(level, rank)
	var placed: bool = spec.get("placed", true)
	row["class_id"] = String(class_id)
	row["rank_id"] = String(rank)
	row["level"] = level
	row["exp"] = 0
	row["exp_reserve"] = 0
	row["earned_attribute_points"] = earned
	row["unspent_attribute_points"] = 0 if placed else earned
	row["attribute_allocations"] = _allocations(earned if placed else 0,
		FixtureStatTables.FAMILY_SCALING[family][0])
	var world: Dictionary = row["world_progress"]
	var areas: Array = []
	for index: int in 8:
		var id := "area_%02d" % (index + 1)
		areas.append(id)
		world["areas"][id] = {"next_wave": 30 if id == "area_01" else 21, "cleared": true,
			"boss_clears": fragments if id == "area_08" else 1}
	world["area_unlocks"] = areas
	world["foundation_complete"] = true
	if floor_id > 0:
		row["rift"] = {"runs": 1, "start": 1, "best_floor": floor_id, "last_floor": floor_id, "pending": {}}
	if spec.get("mastery", 0) > 0:
		row["mastery_by_family"] = {String(family): V101WeaponMasteryRules.threshold_x100(spec.mastery)}
	_learn(row, class_id, family, spec.get("actives", 0), diag)
	_gear(game, data, class_id, family, spec, diag)
	return data if diag.is_valid() else {}


## Half the points in the weapon family's own attribute, half in VIT.
static func _allocations(spent: int, primary: StringName) -> Dictionary:
	var out := {}
	for id: StringName in AttributeAllocation.IDS:
		out[id] = 0
	out[primary] = spent - int(spent / 2.0)
	out[&"vit"] = int(spent / 2.0)
	return out


## `wanted` > 0 slots that many class actives and stops spending; 0 learns every node the
## points allow and slots the rank's count, the equipped family's branch first. Capstones
## are left out: the catalog gives them their own level and book cost.
static func _learn(row: Dictionary, class_id: StringName, family: StringName, wanted: int,
		diag: ValidationResult) -> void:
	var tree := V101SkillCatalog.for_class(class_id)
	var ordered := tree.filter(func(node: SkillNodeDef) -> bool: return node.synergy_family_id == family)
	ordered.append_array(tree.filter(func(node: SkillNodeDef) -> bool: return node.synergy_family_id != family))
	var cleared := V101ProfileSaveCodec.cleared_area_ids(row["world_progress"])
	var points := SkillPointLedger.earned_for(int(row["level"]), StringName(row["rank_id"]), cleared)
	var ledger := SkillPointLedger.restore(tree, class_id, StringName(row["rank_id"]), int(row["level"]),
		cleared, {}, points, diag)
	if ledger == null:
		return
	var slots := wanted if wanted > 0 else RankRules.class_slots(StringName(row["rank_id"]))
	var actives: Array = []
	var progressed := true
	while (wanted == 0 or actives.size() < slots) and progressed:
		progressed = false
		for node: SkillNodeDef in (tree if wanted > 0 else ordered):
			if (wanted == 0 or actives.size() < slots) and node.kind != SkillNodeDef.CAPSTONE \
					and ledger.learn(node.skill_id).accepted:
				progressed = true
				if node.kind == SkillNodeDef.ACTIVE and actives.size() < slots:
					actives.append(String(node.skill_id))
		if not progressed:
			for node: SkillNodeDef in tree:
				if ledger.rank_up(node.skill_id).accepted:
					progressed = true
					break
	row["learned_skills"] = ledger.learned()
	row["skill_points"] = ledger.unspent()
	row["skill_loadout"] = actives


## Eight pieces of `spec.tier` through the item owner, minimum rolls unless `spec.quality`
## names a higher one (then maximum rolls).
static func _gear(game: MvpGame, data: Dictionary, class_id: StringName, family: StringName,
		spec: Dictionary, diag: ValidationResult) -> void:
	var catalog: Dictionary = game.profile_store._v101_catalog
	var items := V101ItemWireCodec.decode(game._v101.snapshot(), catalog, diag)
	if items == null:
		return
	var quality: StringName = spec.get("quality", &"bronze")
	var best := quality != &"bronze"
	var tier: int = spec.tier
	var ids: Array[StringName] = [V101RustEquipmentContent.template_id(family, false, tier)]
	for slot: StringName in V101W2WearableContent.SLOTS:
		ids.append(V101RustEquipmentContent.template_id(slot, true, tier))
	for template_id: StringName in ids:
		var template: V101ItemTemplate = catalog.get(template_id)
		if template == null:
			diag.add(ValidationResult.CODE_NULL_VALUE, "rank_fixture", "template", String(template_id))
			return
		var instance := StringName("item_%d" % items.next_item_counter())
		items = items.stage_admit(HERO, template_id, quality, _rolls(template.main_roll_rules, quality, best, 99),
			_rolls(template.affix_rules, quality, best, template.required_affix_count(quality)), diag)
		if items == null or not diag.is_valid():
			return
		items = items.stage_equip(HERO, instance, class_id, spec.rank, spec.level, true, diag)
		if items == null or not diag.is_valid():
			return
	data.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	data["characters"][String(HERO)].merge(V101ItemWireCodec.encode_location(items, HERO), true)


static func _rolls(rules: Array[ItemRollRule], quality: StringName, best: bool,
		count: int) -> Array[ItemRolledValue]:
	var out: Array[ItemRolledValue] = []
	for rule: ItemRollRule in rules:
		if rule.quality_id == quality and out.size() < count:
			out.append(ItemRolledValue.create(rule.affix_id, rule.stat_id, rule.kind,
				rule.maximum if best else rule.minimum))
	return out
