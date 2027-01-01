extends RefCounted
## Character-specific observations only. Equipment rolls are the immutable, pre-upgrade values.
const Merchant = preload("res://game/application/composition/v101_merchant.gd")
const TITLES := {"hunter": 50, "veteran": 500, "voidwalker": 5000}


static func initial() -> Dictionary:
	return {"merchant": Merchant.initial(), "filter": false, "kills": {}, "gear": {}, "pin": "", "title": ""}


static func observe(economy: Dictionary, item: V101ItemInstance) -> void:
	var id := String(item.template_id())
	var record: Dictionary = economy.gear.get(id, {})
	for roll: ItemRolledValue in item.main_stats():
		var key := "%s/%s/%s" % [item.quality_id(), roll.stat_id, roll.kind]
		var span: Array = record.get(key, [roll.value, roll.value])
		record[key] = [mini(span[0], roll.value), maxi(span[1], roll.value)]
	economy.gear[id] = record


static func recover(row: Dictionary, items: V101ProfileItems) -> void:
	for id: Variant in row.inventory + row.equipment.values():
		var owned := items.item(StringName(id))
		if owned != null:
			observe(row.economy, owned)


static func earned(data: Dictionary, title: String) -> bool:
	if title.is_empty():
		return true
	if not TITLES.has(title):
		return false
	var total := 0
	for kills: int in data.kills.values():
		total += kills
		if total >= TITLES[title]:
			return true
	return false


static func valid(data: Variant, catalog: Dictionary) -> bool:
	if not data is Dictionary or data.size() != 6 or not data.get("filter") is bool \
			or not data.get("gear") is Dictionary or not data.get("kills") is Dictionary \
			or not data.get("pin") is String or not data.get("title") is String \
			or not Merchant.valid(data.get("merchant"), catalog):
		return false
	for id: Variant in data.kills:
		if not id is String or not V101ItemTemplate.valid_id(StringName(id)) \
				or not SaveWireNumbers.is_safe_integer(data.kills[id]) or data.kills[id] < 1:
			return false
	for id: Variant in data.gear:
		if not id is String or not data.gear[id] is Dictionary:
			return false
		var template: V101ItemTemplate = catalog.get(StringName(id))
		if template == null:
			return false
		var known := {}
		for rule: ItemRollRule in template.main_roll_rules:
			known["%s/%s/%s" % [rule.quality_id, rule.stat_id, rule.kind]] = rule
		for key: Variant in data.gear[id]:
			var span: Variant = data.gear[id][key]
			if not known.has(key) or not span is Array or span.size() != 2 \
					or not SaveWireNumbers.is_safe_integer(span[0]) or not SaveWireNumbers.is_safe_integer(span[1]) \
					or span[0] > span[1] or span[0] < known[key].minimum or span[1] > known[key].maximum:
				return false
	return earned(data, data.title) and (data.pin.is_empty() or data.gear.has(data.pin)
		or data.kills.has(data.pin) or StringName(data.pin) in AreaCatalog.AREA_IDS)


static func project(row: Dictionary, owner: V101ProfileItems, catalog: Dictionary, preview: String) -> Dictionary:
	var data: Dictionary = row.economy
	var pages: Array[Dictionary] = []
	var score := 0
	var examples := PackedStringArray()
	for slot: Variant in row.equipment:
		var power := owner.item(StringName(row.equipment[slot])).score()
		score += power
		examples.append("%s · salvage below %d, keep %d+" % [String(slot).capitalize(), power, power])
	if examples.is_empty():
		examples.append("Keep all · no slots equipped")
	preview = "Preview · eligible Bronze drops only\n" + "\n".join(examples) + "\n" + preview
	var sources := {}
	for area_id: StringName in AreaCatalog.AREA_IDS:
		if String(area_id) not in row.world_progress.area_unlocks:
			continue
		var area := AreaCatalog.shared().find(area_id)
		if area == null or not area.populated:
			continue
		# V101-D121: a recorded clear names the boss too. Read only: no kill count or enemy page.
		var boss := area.boss_display_name if (data.kills.has(String(area.boss_id))
			or row.world_progress.areas[String(area_id)].cleared) else "Undiscovered"
		var bands := PackedStringArray()
		var seen_tiers := {}
		for wave: int in range(1, area.final_wave + 1):
			var tier := V101W2EquipmentRewards.drop_tier(area_id, area.item_tier_at_wave(wave),
				StringName(row.get("rank_id", "")))
			if seen_tiers.has(tier):
				continue
			seen_tiers[tier] = true
			bands.append("Wave %d · Tier %d" % [wave, tier])
			for key: String in data.gear:
				var item: V101ItemTemplate = catalog.get(StringName(key))
				if item == null or tier != item.tier:
					continue
				var wearable := item.slot_id != &"weapon"
				var slot := item.slot_id if wearable else item.weapon_family_id
				if V101W2EquipmentRewards._template_id(area_id, slot, wearable, tier) == item.template_id:
					if not sources.has(key):
						sources[key] = []
					sources[key].append(area)
		var detail := "Level %d · %s\n%s\nBoss · %s" % [area.unlock_min_level,
			String(area.rank_gate).capitalize(), "   ".join(bands), boss]
		var found := PackedStringArray()
		for key: String in sources:
			if area in sources[key]:
				found.append(key.capitalize())
		if not found.is_empty():
			detail += "\nKnown drops · " + ", ".join(found)
		pages.append(_page(String(area_id), "area", area.display_name, detail))
	for key: String in data.kills:
		var enemy := StringName(key)
		var boss := AreaCatalog.is_boss_id(enemy)
		var mini_name := AreaCatalog.miniboss_display_name(enemy)
		var name := AreaCatalog.boss_display_name(enemy) if boss else mini_name if mini_name != "" else key.capitalize()
		var count := int(data.kills[key])
		var studied := 5 if boss else 50
		var mastered := 20 if boss else 500
		var rank := "Mastered" if count >= mastered else "Studied" if count >= studied else "Seen"
		var detail := "%s · %s" % ["Boss" if boss else "Miniboss" if mini_name != "" else "Enemy", rank]
		if count >= studied:
			detail += "\nCredited kills · %d" % count
		else:
			detail += "\nStudy after %d kills" % studied
		if count >= mastered:
			var group := V101W2EquipmentRewards.group_for_enemy(enemy)
			detail += "\nBase drop chance · %.2f%%   Frontier · %.2f%%" % [
				V101W2EquipmentRewards.drop_chance_bps(group) / 100.0,
				V101W2EquipmentRewards.drop_chance_bps(group, true) / 100.0]
		pages.append(_page(key, "enemy", name, detail))
	for key: String in data.gear:
		var item: V101ItemTemplate = catalog[StringName(key)]
		var places := PackedStringArray()
		var source_id := ""
		for area: AreaDefinition in sources.get(key, []):
			places.append(area.display_name)
			if source_id.is_empty():
				source_id = String(area.id)
		var lines := PackedStringArray(["Tier %d · %s" % [item.tier, String(item.slot_id).capitalize()]])
		lines.append("Eligible · " + ", ".join(item.class_eligibility).replace("_", " ").capitalize())
		lines.append("Source · " + (", ".join(places) if not places.is_empty() else "No known drop source"))
		for rule: ItemRollRule in item.main_roll_rules:
			var token := "%s/%s/%s" % [rule.quality_id, rule.stat_id, rule.kind]
			if not data.gear[key].has(token):
				continue
			var span: Array = data.gear[key][token]
			lines.append("%s %s · Range %d–%d · Seen %d–%d" % [String(rule.quality_id).capitalize(),
				String(rule.stat_id).capitalize(), rule.minimum, rule.maximum, span[0], span[1]])
		var page := _page(key, "gear", key.capitalize(), "\n".join(lines))
		page["area_id"] = source_id
		pages.append(page)
	for title: String in TITLES:
		if earned(data, title):
			pages.append(_page(title, "title", title.capitalize(), "Earned after %d credited kills. Cosmetic only." % TITLES[title]))
	return {"pages": pages, "score": score, "pin": data.pin, "title": data.title, "filter": data.filter, "preview": preview}


static func _page(id: String, kind: String, name: String, detail: String) -> Dictionary:
	return {"id": id, "kind": kind, "name": name, "detail": detail, "pinnable": kind != "title"}
