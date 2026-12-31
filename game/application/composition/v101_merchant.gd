extends RefCounted
## Each character holds one rotation. Prices derive from the saved rolls, never from the UI.

const REFRESH := 50
const TOKEN := 25
const CAP := 3
const CYCLES := 10
const BRONZE := [60, 150, 180]
const SILVER := [200, 500, 600]


static func initial() -> Dictionary:
	return {"serial": 0, "cycles": 0, "tokens": 0, "offers": []}


static func valid(data: Variant, catalog: Dictionary) -> bool:
	if not data is Dictionary or data.size() != 4 or not data.get("offers") is Array:
		return false
	for key: String in ["serial", "cycles", "tokens"]:
		if not SaveWireNumbers.is_safe_integer(data.get(key)) or data[key] < 0:
			return false
	if data.serial == 0:
		return data.offers.is_empty() and data.cycles == 0 and data.tokens == 0
	if data.offers.size() != 4 or data.cycles >= CYCLES or data.tokens > CAP:
		return false
	var seen := {}
	var tier := 0
	for slot: int in 4:
		var offer: Variant = data.offers[slot]
		if not offer is Dictionary:
			return false
		if slot == 2:
			if offer.size() != 1 or not offer.get("sold") is bool:
				return false
			continue
		if offer.is_empty():
			continue
		if offer.size() != 5 or not offer.get("sold") is bool or not offer.get("template_id") is String \
				or not offer.get("main") is Array or not offer.get("affixes") is Array \
				or offer.get("quality") not in ["bronze", "silver"] or (slot != 0 and offer.quality != "bronze"):
			return false
		var template: V101ItemTemplate = catalog.get(StringName(offer.template_id))
		if template == null or template.roll_schema_version != 2 or seen.has(offer.template_id) \
				or (slot == 3 and template.slot_id == &"weapon") or (tier != 0 and tier != template.tier):
			return false
		tier = template.tier
		seen[offer.template_id] = true
		var diag := ValidationResult.new()
		var main := V101ItemWireCodec._decode_rows(offer.main, false, diag)
		var affixes := V101ItemWireCodec._decode_rows(offer.affixes, true, diag)
		if not diag.is_valid() or V101ItemInstance.create(&"preview", template, StringName(offer.quality),
				template.roll_schema_version, main, affixes, diag) == null:
			return false
	return true


static func ensure(row: Dictionary, character: StringName, catalog: Dictionary) -> void:
	if row.world_progress.areas.get("area_02", {}).get("cleared", false) and row.economy.merchant.serial == 0:
		_rotate(row, character, catalog)


static func cycle(row: Dictionary, character: StringName, catalog: Dictionary) -> void:
	var stock: Dictionary = row.economy.merchant
	if stock.serial == 0 or stock.serial == SaveWireNumbers.MAX_SAFE_INTEGER:
		return
	stock.cycles += 1
	if stock.cycles >= CYCLES:
		_rotate(row, character, catalog)


static func _rotate(row: Dictionary, character: StringName, catalog: Dictionary) -> void:
	var stock: Dictionary = row.economy.merchant
	stock.serial += 1
	stock.cycles = 0
	stock.offers = []
	var area := &"area_02"
	for id: StringName in AreaCatalog.AREA_IDS:
		if String(id) in row.world_progress.area_unlocks:
			area = id
	var diag := ValidationResult.new()
	var policy: V101W2EquipmentRewards.Policy
	if area in [&"area_01", &"area_02", &"area_03"]:
		policy = V101W2EquipmentRewards.create_policy(V101W2TrialRewardContent.family_weights(),
			catalog, diag, V101W2WearableContent.slot_weights())
	else:
		var definition := AreaCatalog.shared().find(area)
		policy = V101W2EquipmentRewards.create_frontier_policy(area, catalog, diag,
			definition.item_tier_at_wave(definition.boss_wave))
	var profession := StringName(row.class_id) if RankRules.order(StringName(row.rank_id)) >= 1 else &""
	var seen := {}
	for slot: int in 4:
		if slot == 2:
			stock.offers.append({"sold": false})
			continue
		var prefix := "merchant|1|%s|%d|%d|%d" % [character, int(row.run_seed), int(stock.serial), slot]
		var quality := &"silver" if slot == 0 and V101W2EquipmentRewards._uniform(prefix, "quality", 1, 4) == 1 else &"bronze"
		var payload := {}
		if policy != null:
			for attempt: int in 64:
				var offer := policy.offer_of_quality(quality, "%s|%d" % [prefix, attempt], profession)
				if not offer.dropped() or seen.has(offer.template_id) or (slot == 3 and offer.slot_id == &"weapon"):
					continue
				seen[offer.template_id] = true
				payload = {"template_id": String(offer.template_id), "quality": String(quality), "sold": false,
					"main": V101ItemWireCodec._encode_rows(offer.main, false),
					"affixes": V101ItemWireCodec._encode_rows(offer.affixes, true)}
				break
		stock.offers.append(payload)


static func board(row: Dictionary, catalog: Dictionary, full: bool) -> Dictionary:
	var stock: Dictionary = row.economy.merchant
	var result := {"tokens": int(stock.tokens), "remaining": CYCLES - int(stock.cycles),
		"refresh": REFRESH, "serial": int(stock.serial), "offers": []}
	for slot: int in stock.offers.size():
		var offer: Dictionary = stock.offers[slot].duplicate(true)
		result.offers.append(offer)
		if offer.is_empty():
			offer.reason = "No eligible stock"
			continue
		if slot == 2:
			offer.price = TOKEN
			offer.reason = "Token cap" if stock.tokens >= CAP else ""
		else:
			var item: V101ItemTemplate = catalog[StringName(offer.template_id)]
			offer.tier = item.tier
			offer.name = String(item.weapon_family_id if item.slot_id == &"weapon" else item.slot_id)
			offer.price = (BRONZE if offer.quality == "bronze" else SILVER)[item.tier - 1]
			offer.reason = "Pack full" if full else ""
		if offer.sold:
			offer.reason = "Sold"
		elif offer.reason == "" and int(row.wallet.gold) < offer.price:
			offer.reason = "Need %d gold" % (offer.price - int(row.wallet.gold))
	return result


## Operates only on the detached candidate. Slot -1 is the confirmed rotation.
static func transact(row: Dictionary, character: StringName, catalog: Dictionary, items: V101ProfileItems,
		id: String, diag: ValidationResult) -> V101ProfileItems:
	var stock: Dictionary = row.economy.merchant
	if stock.serial == 0 or not row.world_progress.areas.get("area_02", {}).get("cleared", false):
		return null
	var serial := str(int(stock.serial))
	var gold := int(row.wallet.gold)
	if id == serial + ":-1":
		if gold < REFRESH or stock.serial >= SaveWireNumbers.MAX_SAFE_INTEGER:
			return null
		row.wallet.gold = str(gold - REFRESH)
		_rotate(row, character, catalog)
		return items
	var model := board(row, catalog, items.inventory(character).size() >= V101ProfileItems.PACK_CAPACITY)
	for slot: int in 4:
		var offer: Dictionary = model.offers[slot]
		if id != "%s:%d" % [serial, slot] or offer.reason != "":
			continue
		if slot == 2:
			stock.tokens += 1
		else:
			items = items.stage_admit(character, StringName(offer.template_id), StringName(offer.quality),
				V101ItemWireCodec._decode_rows(offer.main, false, diag),
				V101ItemWireCodec._decode_rows(offer.affixes, true, diag), diag)
			if items == null:
				return null
		row.wallet.gold = str(gold - offer.price)
		stock.offers[slot].sold = true
		return items
	return null
