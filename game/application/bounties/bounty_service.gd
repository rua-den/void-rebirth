class_name BountyService
extends RefCounted
## Turns one staged profile row into board transactions and read models. It mutates only the
## detached row (and returns a staged item owner for a chest); V101ProfileRuntime publishes.


static func facts(row: Dictionary, held_family: StringName, refinable: bool = false) -> Dictionary:
	var world: Dictionary = row["world_progress"]
	var catalog := AreaCatalog.shared()
	var areas: Array[Dictionary] = []
	for id: String in world["area_unlocks"]:
		var area := catalog.find(StringName(id))
		if area == null or not area.populated:
			continue
		var record: Dictionary = world["areas"].get(id, {})
		areas.append({"id": id, "band": BountyBoard.band_of(id), "xp_mult_bps": area.xp_mult_bps,
			"cleared": bool(record.get("cleared", false)),
			"next_wave": int(record.get("next_wave", 1)), "final_wave": area.final_wave,
			"roster": area.roster.map(func(entry: StringName) -> String: return String(entry)),
			"newest": String(area.new_archetype_id), "highest": false})
	if not areas.is_empty():
		areas.back()["highest"] = true
	return {"refinable": refinable, "run_seed": int(row["run_seed"]), "level": int(row["level"]),
		"rank_id": String(row.get("rank_id", "base")),
		"held_family": String(held_family), "mastery": row.get("mastery_by_family", {}), "areas": areas}


## Progress of one accepted reward batch. `before` is the row before the batch and `row` the
## staged one; `claims` and `receipts` are index aligned; `lethal` maps a claim index to the
## proof values of the hit that killed it.
static func rewards(row: Dictionary, before: Dictionary, claims: Array[Dictionary],
		receipts: Array[Dictionary], lethal: Dictionary, tick: int) -> void:
	var block: Dictionary = row["loop"]["bounties"]
	if block["active"].is_empty():
		return
	for index: int in claims.size():
		var claim := claims[index]
		var proof: Dictionary = lethal.get(index, {})
		BountyBoard.apply(block, {"type": "kill", "enemy": String(claim.get("profile_id", "")),
			"area": String(claim.get("area_id", "area_01")), "family": String(claim.get("origin_family", "")),
			"active": proof.get("action_category", &"") == ActionDef.WEAPON_ACTIVE,
			"splash": bool(proof.get("secondary_impact", false)),
			"tick": tick, "attempt": int(claim.get("attempt_id", 0))})
		BountyBoard.apply(block, {"type": "xp", "amount": int(receipts[index].get("exp", 0))})
		BountyBoard.apply(block, {"type": "gold",
			"amount": int(receipts[index].get("wallet_credit", {}).get("gold", 0))})
	var old_bank: Dictionary = before.get("mastery_by_family", {})
	for family: String in row.get("mastery_by_family", {}):
		var gained := int(row["mastery_by_family"][family]) - int(old_bank.get(family, 0))
		if gained > 0:
			BountyBoard.apply(block, {"type": "mastery", "family": family, "amount": gained})


## Claims a finished bounty into `row`: wallet, replacement card, chest and claim milestones.
## Returns the loop events, or empty without mutation when it cannot be claimed.
static func claim(row: Dictionary, bounty_id: String, held_family: StringName, refinable: bool = false) -> Array[Dictionary]:
	var block: Dictionary = row["loop"]["bounties"]
	var total := int(block["claimed_total"])
	var label := ""
	for entry: Dictionary in block["active"]:
		if entry["bounty_id"] == bounty_id:
			label = description(entry)
	var claimed := BountyBoard.claim(block, bounty_id, facts(row, held_family, refinable), draws_cards(row))
	var events: Array[Dictionary] = []
	if claimed.is_empty():
		return events
	var wallet: Dictionary = row["wallet"]
	for coin: String in ["gold", "cogs"]:
		wallet[coin] = str(mini(SaveWireNumbers.MAX_SAFE_INTEGER, int(wallet[coin]) + int(claimed["reward"][coin])))
	events.append({"type": "bounty_claimed", "id": bounty_id, "label": label, "reward": claimed["reward"].duplicate()})
	events.append_array(MilestoneRules.grant(row, MilestoneRules.bounty_total(total, int(block["claimed_total"]))))
	return events


## Every known rank draws new cards (V101-D54/D89).
static func draws_cards(row: Dictionary) -> bool:
	return RankRules.has(StringName(row.get("rank_id", "")))


## Fills an empty board, redraws the spent places a read-only Rank I left behind and, for free, the
## unfinished cards a Rank I character can never finish (V101-D59). Every other card, claimable ones
## and chests stay as they are. The redraw is not a reroll: no price and no `last_rerolled_id`.
static func refill(row: Dictionary, held_family: StringName, refinable: bool = false) -> bool:
	var block: Dictionary = row["loop"]["bounties"]
	var known := facts(row, held_family, refinable)
	var rank := StringName(row.get("rank_id", ""))
	var ranked := RankRules.order(rank) >= 1
	var profession := StringName(row.get("class_id", ""))
	if ranked and not V101ItemTemplate.is_weapon_family_eligible(held_family, profession, rank):
		known["held_family"] = String(V101W2MasteryRewardCredit.career_family(profession))
	if block["active"].is_empty():
		if row.get("rank_id") == String(AttributeAllocation.BASE):
			return BountyBoard.ensure(block, known)
		if known["areas"].is_empty():
			return false
		# No forced first card: the Base opener needs three weapon families.
		for slot: int in V101LoopSaveBlocks.ACTIVE_BOUNTIES:
			block["active"].append(BountyBoard.draw(block, known))
		return true
	var changed := false
	for index: int in block["active"].size():
		var entry: Dictionary = block["active"][index]
		if entry["template"] == BountyBoard.SPENT or (ranked and _never_finishes(entry, profession, rank)):
			block["active"][index] = BountyBoard.draw(block, known)
			changed = true
	return changed


## A ranked character redraws legacy Armory Trials and drills for families outside its profession.
static func _never_finishes(entry: Dictionary, profession: StringName, rank: StringName) -> bool:
	if entry["state"] != "active":
		return false
	return entry["template"] == "armory_trial" \
			or (entry["template"] == "mastery_drill" and not V101ItemTemplate.is_weapon_family_eligible(
				StringName(entry["params"]["family"]), profession, rank))


static func claimable(row: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for entry: Dictionary in row["loop"]["bounties"]["active"]:
		if entry["state"] == "complete":
			ids.append(String(entry["bounty_id"]))
	return ids


## Rolls the item of the selected chest with its own stream and admits it to the Pack of
## `items`. Returns {items, item_id, chest}; empty with `diag` when the chest has to wait.
static func open_chest(row: Dictionary, items: V101ProfileItems, character: StringName,
		catalog: Dictionary, chest_id: String, diag: ValidationResult) -> Dictionary:
	var block: Dictionary = row["loop"]["bounties"]
	var at := -1
	for index: int in block["chest_queue"].size():
		if block["chest_queue"][index]["chest_id"] == chest_id:
			at = index
	if at < 0:
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "bounty_service", "chest", "That chest is not waiting.")
		return {}
	if items.inventory(character).size() >= V101ProfileItems.PACK_CAPACITY:
		diag.add(V101ProfileItems.CODE_FULL, "bounty_service", "chest", "Pack full. The chest stays queued.")
		return {}
	var policy: V101W2EquipmentRewards.Policy
	var clear_area := chest_id.trim_prefix(BountyBoard.FIRST_CLEAR_CHEST)
	if chest_id.begins_with(BountyBoard.FIRST_CLEAR_CHEST) and clear_area in ["area_04", "area_05", "area_06", "area_07", "area_08"]:
		if not bool(row["world_progress"]["areas"].get(clear_area, {}).get("cleared", false)):
			diag.add(ValidationResult.CODE_OUT_OF_RANGE, "bounty_service", "chest", _area_name(clear_area) + " clear required.")
			return {}
		var definition := AreaCatalog.shared().find(StringName(clear_area))
		if definition == null or not definition.populated:
			diag.add(ValidationResult.CODE_OUT_OF_RANGE, "bounty_service", "chest", "Area is not yet playable.")
			return {}
		var tier := definition.item_tier_at_wave(definition.boss_wave)
		policy = V101W2EquipmentRewards.create_frontier_policy(StringName(clear_area), catalog, diag, tier)
	else:
		policy = V101W2EquipmentRewards.create_policy(V101W2TrialRewardContent.family_weights(),
			catalog, diag, V101W2WearableContent.slot_weights())
	if policy == null:
		return {}
	var herald := chest_id == BountyBoard.FIRST_CLEAR_CHEST + "area_08"
	var profession := &""
	if chest_id.begins_with(BountyBoard.FIRST_CLEAR_CHEST) and clear_area != "area_01" \
			and RankRules.order(StringName(row.get("rank_id", ""))) >= 1:
		profession = StringName(row["class_id"])
	var offer := policy.offer_of_quality(V101W2EquipmentRewards.GOLD if herald else V101W2EquipmentRewards.SILVER,
		"void_rebirth|chest|1|%d|%s" % [int(row["run_seed"]), chest_id], profession)
	if not offer.dropped():
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "bounty_service", "chest", "The chest roll failed.")
		return {}
	var staged := items.stage_admit(character, offer.template_id, offer.quality_id, offer.main, offer.affixes, diag)
	if staged == null:
		return {}
	var chest: Dictionary = block["chest_queue"].pop_at(at)
	BountyBoard.drain(block, int(chest["band"]))
	return {"items": staged, "item_id": String(staged.inventory(character).back()), "chest": chest}


## "Hollow Marsh first clear" for a boss item, empty for a Bounty Board chest.
static func chest_label(chest_id: String) -> String:
	if not chest_id.begins_with(BountyBoard.FIRST_CLEAR_CHEST):
		return ""
	return _area_name(chest_id.trim_prefix(BountyBoard.FIRST_CLEAR_CHEST)) + " first clear"


static func _area_name(area_id: String) -> String:
	var area := AreaCatalog.shared().find(StringName(area_id))
	return area_id if area == null else area.display_name


static func description(entry: Dictionary) -> String:
	var area := AreaCatalog.shared().find(StringName(entry["area"]))
	var place: String = entry["area"] if area == null else area.display_name
	var params: Dictionary = entry["params"]
	var target: int = entry["target"]
	@warning_ignore("integer_division")
	var points := target / ProgressionRecord.POINTS_X100_SCALE
	match entry["template"]:
		"hunt_archetype":
			return "Kill %d %s in %s" % [target, _enemy(params["archetype"]), place]
		"newcomer":
			return "Kill %d %s in %s" % [target, _enemy(params["archetype"]), place]
		"hunt_area":
			return "Kill %d enemies in %s" % [target, place]
		"boss_slayer":
			return "Defeat %s" % ("the boss of " + place if area == null else area.boss_display_name)
		"unbroken":
			return "Clear %d waves in a row without dying" % target
		"swift_cycle":
			return "Finish a Farm cycle in %s within %d seconds" % [place, params["seconds"]]
		"farm_cycles":
			return "Complete %d Farm cycles in %s" % [target, place]
		"refiner":
			return "Enhance gear %d times" % target
		"salvager":
			return "Salvage %d items" % target
		"mastery_drill":
			return "Earn %d Mastery XP with %s" % [points, String(params["family"]).capitalize()]
		"experience":
			return "Earn %d XP" % points
		"prospector":
			return "Collect %d gold from enemies" % target
		"armory_trial":
			return "Get %d kills each with %d weapon families" % [BountyCatalog.ARMORY_KILLS, BountyCatalog.ARMORY_FAMILIES]
		"skill_finisher":
			return "Kill %d enemies with a weapon skill" % target
		"splash_master":
			return "Kill %d enemies with the mastery splash hit" % target
		"multi_kill":
			return "Kill 3 enemies within half a second, %d times" % target
		BountyBoard.SPENT:
			return "Claimed. A new bounty is drawn with your next run."
		"frontier":
			return "Reach wave %d in %s" % [params["wave"], place]
	return String(entry["template"]).capitalize()


## The goal chip's one line. The Bounty Board keeps the full `description`.
static func chip_text(entry: Dictionary) -> String:
	var area := AreaCatalog.shared().find(StringName(entry["area"]))
	var place: String = entry["area"] if area == null else area.display_name
	var params: Dictionary = entry["params"]
	var target: int = entry["target"]
	@warning_ignore("integer_division")
	var points := target / ProgressionRecord.POINTS_X100_SCALE
	match entry["template"]:
		"hunt_archetype", "newcomer":
			return "Kill %d %s · %s" % [target, _enemy(params["archetype"]), place]
		"hunt_area":
			return "Kill %d enemies · %s" % [target, place]
		"boss_slayer":
			if area != null:
				return "Defeat %s" % area.boss_display_name
		"unbroken":
			return "%d waves without dying" % target
		"swift_cycle":
			return "Farm cycle in %ds · %s" % [params["seconds"], place]
		"farm_cycles":
			return "%d Farm cycles · %s" % [target, place]
		"refiner":
			return "Enhance gear %d times" % target
		"salvager":
			return "Salvage %d items" % target
		"mastery_drill":
			return "%d %s Mastery XP" % [points, String(params["family"]).capitalize()]
		"experience":
			return "Earn %d XP" % points
		"prospector":
			return "Collect %d gold" % target
		"armory_trial":
			return "%d kills each, %d weapon types" % [BountyCatalog.ARMORY_KILLS, BountyCatalog.ARMORY_FAMILIES]
		"skill_finisher":
			return "%d weapon skill kills" % target
		"splash_master":
			return "%d mastery splash kills" % target
		"multi_kill":
			return "%d triple kills in 0.5s" % target
		"frontier":
			return "Reach wave %d · %s" % [params["wave"], place]
	return description(entry)


## The row as the next board command would write it: owed first-clear chests take the free
## places. The panel and the goals read this, so showing them never changes the profile.
static func _with_owed_chests(row: Dictionary) -> Dictionary:
	var out := row.duplicate(true)
	BountyBoard.queue_first_clears(out)
	return out


## Detached values for the Bounty panel.
static func board(row: Dictionary, pack_size: int) -> Dictionary:
	row = _with_owed_chests(row)
	var block: Dictionary = row["loop"]["bounties"]
	var cards: Array[Dictionary] = []
	for entry: Dictionary in block["active"]:
		var scale := _display_scale(entry)
		var cleared: bool = row["world_progress"]["areas"].get(entry["area"], {}).get("cleared", false)
		@warning_ignore("integer_division")
		cards.append({"id": entry["bounty_id"], "text": description(entry), "area_id": entry["area"],
			"progress": int(entry["progress"]) / scale, "target": int(entry["target"]) / scale,
			"complete": entry["state"] == "complete", "gold": entry["reward"]["gold"],
			"cogs": entry["reward"]["cogs"], "spent": entry["template"] == BountyBoard.SPENT,
			"rematch": entry["template"] == "boss_slayer" and cleared and entry["state"] == "active"})
	var chests: Array = block["chest_queue"].duplicate(true)
	for chest: Dictionary in chests:
		chest["label"] = chest_label(String(chest["chest_id"]))
	return {"cards": cards, "chests": chests,
		"first_clear_waiting": BountyBoard.first_clears_owed(row).map(_area_name),
		"pending_chests": int(block["pending_chests"]), "claimed_total": int(block["claimed_total"]),
		"reroll_cost": BountyBoard.REROLL_GOLD, "can_reroll": draws_cards(row), "gold": int(row["wallet"]["gold"]),
		"cogs": int(row["wallet"]["cogs"]), "pack_full": pack_size >= V101ProfileItems.PACK_CAPACITY}


## Experience and mastery targets are stored in points_x100 and shown as points.
static func _display_scale(entry: Dictionary) -> int:
	return ProgressionRecord.POINTS_X100_SCALE if entry["template"] in ["experience", "mastery_drill"] else 1


## The next-goal facts of LOOP_SYSTEMS 3.2 that this package owns (consumed by P1-WP12).
static func goals(row: Dictionary) -> Dictionary:
	row = _with_owed_chests(row)
	var block: Dictionary = row["loop"]["bounties"]
	var claimable_bounty := {}
	var best := {}
	for entry: Dictionary in block["active"]:
		if entry["template"] == BountyBoard.SPENT:
			continue
		if entry["state"] == "complete":
			if claimable_bounty.is_empty():
				claimable_bounty = {"id": entry["bounty_id"], "text": chip_text(entry)}
			continue
		var fraction := float(entry["progress"]) / float(entry["target"])
		if best.is_empty() or fraction > float(best["fraction"]):
			var scale := _display_scale(entry)
			@warning_ignore("integer_division")
			best = {"id": entry["bounty_id"], "text": chip_text(entry), "fraction": fraction,
				"progress": int(entry["progress"]) / scale, "target": int(entry["target"]) / scale}
	var milestone := {}
	var ratio := -1.0
	for entry: Dictionary in MilestoneRules.board(row):
		if entry["done"] or entry["earlier"] or int(entry["target"]) <= 0:
			continue
		var fraction := float(entry["progress"]) / float(entry["target"])
		if fraction > ratio and fraction < 1.0:
			ratio = fraction
			milestone = {"id": entry["id"], "label": entry["label"], "progress": entry["progress"],
				"target": entry["target"]}
	var first_clears: Array[Dictionary] = []
	for chest: Dictionary in block["chest_queue"]:
		if String(chest["chest_id"]).begins_with(BountyBoard.FIRST_CLEAR_CHEST):
			first_clears.append({"area_id": String(chest["chest_id"]).trim_prefix(BountyBoard.FIRST_CLEAR_CHEST),
				"state": "queued"})
	var owed := BountyBoard.first_clears_owed(row)
	for area: String in owed:
		first_clears.append({"area_id": area, "state": "waiting"})
	return {"claimable_bounty": claimable_bounty, "best_bounty": best,
		"unopened_chests": block["chest_queue"].size() + int(block["pending_chests"]) + owed.size(),
		"first_clear_items": first_clears,
		"unspent_points": int(row.get("unspent_attribute_points", 0)) + int(row.get("skill_points", 0)),
		"next_milestone": milestone}


static func _enemy(id: String) -> String:
	return id.capitalize()
