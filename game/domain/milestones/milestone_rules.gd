class_name MilestoneRules
extends RefCounted
## Once-per-character grants (LOOP_SYSTEMS 5.1). Pure: the caller passes detached character rows
## of one staged transaction and publishes the result, so a grant is as durable as its cause.
## Grants follow transitions only: facts already true before the transaction never pay.


## Ids whose condition turned true between two rows of the same character.
static func transitions(before: Dictionary, after: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	var old_level := int(before.get("level", 1))
	var level := int(after.get("level", 1))
	for threshold: int in MilestoneCatalog.LEVELS:
		if old_level < threshold and level >= threshold:
			ids.append("ms.level.%d" % threshold)
	var old_bank: Dictionary = before.get("mastery_by_family", {})
	var bank: Dictionary = after.get("mastery_by_family", {})
	for family: String in bank:
		for threshold: int in MilestoneCatalog.MASTERY:
			var needed := V101WeaponMasteryRules.threshold_x100(threshold)
			if int(old_bank.get(family, 0)) < needed and int(bank[family]) >= needed:
				ids.append("ms.mastery.%s.%d" % [family, threshold])
	var old_world: Dictionary = before.get("world_progress", {})
	var world: Dictionary = after.get("world_progress", {})
	var old_areas: Dictionary = old_world.get("areas", {})
	var areas: Dictionary = world.get("areas", {})
	for area: String in areas:
		if areas[area].get("cleared", false) and not old_areas.get(area, {}).get("cleared", false):
			ids.append("ms.area_clear." + area)
	if _foundation_ready(after) and not _foundation_ready(before):
		ids.append("ms.foundation")
	if before.get("rank_id") == "base" and after.get("rank_id") == String(AttributeAllocation.RANK_1):
		ids.append("ms.rank1")
	return ids


## First authoritative kills of one reward batch. The id set makes repeats harmless.
static func kills(claims: Array[Dictionary]) -> Array[String]:
	var ids: Array[String] = []
	for claim: Dictionary in claims:
		var id := "ms.first_kill." + String(claim.get("profile_id", ""))
		if not ids.has(id):
			ids.append(id)
	return ids


## Quality of an item admitted to the Pack.
static func item(quality: String) -> Array[String]:
	var ids: Array[String] = []
	if quality == "silver" or quality == "gold":
		ids.append("ms.first_" + quality)
	return ids


static func bounty_total(before: int, after: int) -> Array[String]:
	var ids: Array[String] = []
	for total: int in MilestoneCatalog.BOUNTY_TOTALS:
		if before < total and after >= total:
			ids.append("ms.bounty.%d" % total)
	return ids


## Adds new catalog ids to `row.collection` and pays them into the same row. Returns one
## `milestone_unlocked` event per grant. Unknown or already granted ids change nothing.
static func grant(row: Dictionary, ids: Array[String]) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var owned: Array = row.get("collection", {}).get("milestones", []).duplicate()
	for id: String in ids:
		var entry := MilestoneCatalog.find(id)
		if entry.is_empty() or owned.has(id):
			continue
		owned.append(id)
		var wallet: Dictionary = row["wallet"]
		var paid := {}
		for coin: String in ["gold", "cogs"]:
			var balance := int(wallet[coin])
			paid[coin] = mini(int(entry[coin]), SaveWireNumbers.MAX_SAFE_INTEGER - balance)
			wallet[coin] = str(balance + paid[coin])
		var sp: int = entry["sp"] if row.get("rank_id") == String(AttributeAllocation.RANK_1) else 0
		row["skill_points"] = int(row.get("skill_points", 0)) + sp
		events.append({"type": "milestone_unlocked", "id": id, "label": entry["label"],
			"reward": {"gold": paid["gold"], "cogs": paid["cogs"], "sp": sp, "title": entry["title"]}})
	if not events.is_empty():
		owned.sort()
		row["collection"] = {"milestones": owned}
	return events


static func _foundation_ready(row: Dictionary) -> bool:
	return (int(row.get("level", 1)) >= AttributeAllocation.BASE_CAP
		and bool(row.get("world_progress", {}).get("foundation_complete", false)))


## Facts that only a transition pays: once true without their id, they can never pay. Kills,
## items and salvage happen again, so they stay open.
static func _held(row: Dictionary, parts: PackedStringArray) -> bool:
	match parts[1]:
		"level":
			return int(row.get("level", 1)) >= int(parts[2])
		"mastery":
			return int(row.get("mastery_by_family", {}).get(parts[2], 0)) \
				>= V101WeaponMasteryRules.threshold_x100(int(parts[3]))
		"area_clear":
			return bool(row.get("world_progress", {}).get("areas", {}).get(parts[2], {}).get("cleared", false))
		"foundation":
			return _foundation_ready(row)
		"rank1":
			return row.get("rank_id") == String(AttributeAllocation.RANK_1)
	return false


## Read model of the Milestones list: done rows and the reachable ones, with progress where it
## is countable (target 0 = a one-off event). `earlier`: the fact already held before milestones
## existed, so it never pays and is not an open goal.
static func board(row: Dictionary) -> Array[Dictionary]:
	var owned: Array = row.get("collection", {}).get("milestones", [])
	var mastery: Dictionary = row.get("mastery_by_family", {})
	var claimed := int(row.get("loop", {}).get("bounties", {}).get("claimed_total", 0))
	var out: Array[Dictionary] = []
	for entry: Dictionary in MilestoneCatalog.rows():
		var done := owned.has(entry["id"])
		if not done and not entry["available"]:
			continue
		var parts := String(entry["id"]).split(".")
		var progress := 0
		var target := 0
		match parts[1]:
			"level":
				target = int(parts[2])
				progress = int(row.get("level", 1))
			"mastery":
				@warning_ignore("integer_division")
				target = V101WeaponMasteryRules.threshold_x100(int(parts[3])) / ProgressionRecord.POINTS_X100_SCALE
				@warning_ignore("integer_division")
				progress = int(mastery.get(parts[2], 0)) / ProgressionRecord.POINTS_X100_SCALE
			"bounty":
				target = int(parts[2])
				progress = claimed
		out.append({"id": entry["id"], "label": entry["label"], "done": done,
			"earlier": not done and _held(row, parts), "title": entry["title"],
			"gold": entry["gold"], "cogs": entry["cogs"], "progress": mini(progress, target), "target": target})
	return out
