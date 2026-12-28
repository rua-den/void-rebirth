extends RefCounted
## Read-only facts for the next-goal HUD (P1-WP12): what a goal needs and the read model did not
## carry. It reads one profile row and authored tables and changes nothing. An empty block means
## that kind of goal does not exist for this character right now.


static func build(row: Dictionary, catalog: WorldCatalog, cleared: Callable, table: LevelingTable,
		family: StringName) -> Dictionary:
	var level := int(row.get("level", 1))
	var exp := int(row.get("exp", 0))
	var rank := StringName(row.get("rank_id", AttributeAllocation.BASE))
	return {"pin": row.get("economy", {}).get("pin", ""), "xp_total_x100": _xp_to_reach(table, 1, level) + exp,
		"level": _next_level(row, table), "mastery": _next_mastery(row, family),
		"area_gate": _next_gate(catalog, cleared, level, exp, rank, table),
		"attribute_points": int(row.get("unspent_attribute_points", 0)),
		"new_area": _new_area(row, catalog, cleared, level, rank),
		"promotion_ready": _promotion_ready(row, level)}


## The first open area beyond the first one that no wave has been cleared in yet.
static func _new_area(row: Dictionary, catalog: WorldCatalog, cleared: Callable, level: int,
		rank: StringName) -> Dictionary:
	var records: Dictionary = row.get("world_progress", {}).get("areas", {})
	for area: AreaDefinition in catalog.areas:
		if area.id == &"area_01" or not area.playable or (catalog is AreaCatalog and not area.populated):
			continue
		var required := area.unlock_requires_area_id
		if (required != &"" and not bool(cleared.call(required))) or level < area.unlock_min_level \
				or not area.meets_rank_gate(rank) or bool(cleared.call(area.id)) or int(records.get(String(area.id), {}).get("next_wave", 1)) != 1:
			continue
		return {"area_id": String(area.id), "display_name": area.display_name}
	return {}


static func _promotion_ready(row: Dictionary, level: int) -> bool:
	return (row.get("rank_id") == String(AttributeAllocation.BASE) and level >= AttributeAllocation.BASE_CAP
		and bool(row.get("world_progress", {}).get("foundation_complete", false)))


static func _next_level(row: Dictionary, table: LevelingTable) -> Dictionary:
	var level := int(row.get("level", 1))
	var cap := AttributeAllocation.RANK_1_CAP if row.get("rank_id") == String(AttributeAllocation.RANK_1) \
		else AttributeAllocation.BASE_CAP
	var needed := table.exp_to_next(level)
	if level >= cap or needed <= 0:
		return {}
	return {"level": level + 1, "remaining_x100": maxi(0, needed - int(row.get("exp", 0)))}


## The held family's first unpaid mastery milestone (MilestoneRules pays on the stored bank).
static func _next_mastery(row: Dictionary, family: StringName) -> Dictionary:
	if not V101ItemTemplate.supports_weapon_family(family):
		return {}
	var bank := int(row.get("mastery_by_family", {}).get(String(family), 0))
	var owned: Array = row.get("collection", {}).get("milestones", [])
	for milestone: int in MilestoneCatalog.MASTERY:
		var needed := V101WeaponMasteryRules.threshold_x100(milestone)
		if bank < needed and not owned.has("ms.mastery.%s.%d" % [family, milestone]):
			return {"family": String(family), "milestone": milestone, "points_x100": bank,
				"target_x100": needed}
	return {}


## The first populated area still locked by its predecessor boss, level or rank requirement.
static func _next_gate(catalog: WorldCatalog, cleared: Callable, level: int, exp: int,
		rank: StringName, table: LevelingTable) -> Dictionary:
	for area: AreaDefinition in catalog.areas:
		if not area.playable or (catalog is AreaCatalog and not area.populated):
			continue
		var required := area.unlock_requires_area_id
		var boss_left: bool = required != &"" and not bool(cleared.call(required))
		var levels_left := maxi(0, area.unlock_min_level - level)
		var rank_left := not area.meets_rank_gate(rank)
		if not boss_left and levels_left == 0 and not rank_left:
			continue
		return {"area_id": String(area.id), "display_name": area.display_name,
			"min_level": area.unlock_min_level, "levels_left": levels_left, "rank_left": rank_left,
			"boss_name": AreaCatalog.boss_display_name(catalog.find(required).boss_id) if boss_left else "",
			"xp_left_x100": maxi(0, _xp_to_reach(table, level, area.unlock_min_level) - exp) \
				if levels_left > 0 else 0}
	return {}


static func _xp_to_reach(table: LevelingTable, from: int, to: int) -> int:
	var total := 0
	for level: int in range(from, to):
		total += maxi(0, table.exp_to_next(level))
	return total
