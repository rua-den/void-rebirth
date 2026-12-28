class_name BountyBoard
extends RefCounted
## Pure rules over one detached `character.loop.bounties` block (LOOP_SYSTEMS 4.3, 4.5-4.9):
## draw, progress, claim, reroll and the chest queue. Callers own the transaction.
## `facts`: {run_seed, level, held_family, mastery, areas: [unlocked area facts, in order]}.

const REROLL_GOLD: int = 25
const CLAIMS_PER_CHEST: int = 5
## Holds the place of a card claimed by a character that draws no more (Rank I). The closed v4
## block keeps three cards and forbids a claimed id among them.
const SPENT: String = "spent"
## Areas whose boss owes one item (Silver through Area 07, Gold in Area 08) on its first clear (WORLD_AND_LOOT 3.2, 3.3). It waits
## in the shared chest queue (5.8, 5.9).
const FIRST_CLEAR_AREAS: Array[String] = ["area_02", "area_03", "area_04", "area_05", "area_06", "area_07", "area_08"]
const FIRST_CLEAR_CHEST: String = "first_clear_"
## Recorded in `collection.milestones` with the chest, so it is queued exactly once. It is not a
## catalog milestone: it pays nothing and is never listed.
const FIRST_CLEAR_MARKER: String = "ms.first_clear_item."


## Fills an empty board. The very first card of a character is always armory_trial (§10).
static func ensure(block: Dictionary, facts: Dictionary) -> bool:
	if not block["active"].is_empty() or facts["areas"].is_empty():
		return false
	var first: bool = int(block["serial"]) == 0
	for slot: int in V101LoopSaveBlocks.ACTIVE_BOUNTIES:
		block["active"].append(draw(block, facts, "armory_trial" if first and slot == 0 else ""))
	return true


## Deterministic by (run_seed, serial). No template repeats on the board and the rerolled one
## is not offered straight back.
static func draw(block: Dictionary, facts: Dictionary, forced: String = "") -> Dictionary:
	block["serial"] = int(block["serial"]) + 1
	var serial: int = block["serial"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d|%d|bounty" % [int(facts["run_seed"]), serial])
	var areas: Array = facts["areas"]
	var weights: Array[int] = []
	for index: int in areas.size():
		var rank := areas.size() - 1 - index
		weights.append(3 if rank == 0 else (2 if rank == 1 else 1))
	var area: Dictionary = areas[_pick(weights, rng)]
	var taken: Array = block["active"].map(func(entry: Dictionary) -> String: return entry["template"])
	taken.append(block["last_rerolled_id"])
	var pool: Array[String] = []
	var offers: Array[Dictionary] = []
	var odds: Array[int] = []
	for template: String in BountyCatalog.TEMPLATES:
		if (forced != "" and template != forced) or (forced == "" and taken.has(template)):
			continue
		var offer := BountyCatalog.offer(template, area, facts, rng)
		if not offer.is_empty():
			pool.append(template)
			offers.append(offer)
			odds.append(BountyCatalog.weight(template, int(facts["level"])))
	var at := _pick(odds, rng)
	return {"bounty_id": "bty_%d" % serial, "template": pool[at], "area": area["id"],
		"params": offers[at]["params"], "progress": 0, "target": offers[at]["target"],
		"state": "active", "reward": BountyCatalog.reward(pool[at], int(area["band"]))}


## One authoritative fact advances every active bounty it matches, once.
## Events: {type:"kill", enemy, area, family, active, splash, tick, attempt}, {type:"xp"|"gold",
## amount}, {type:"mastery", family, amount}, {type:"wave", area, wave, farm},
## {type:"farm_cycle", area, ticks}, {type:"boss", area}, {type:"death"}, {type:"salvage"}.
static func apply(block: Dictionary, event: Dictionary) -> void:
	for entry: Dictionary in block["active"]:
		if entry["state"] != "active":
			continue
		var progress := _advance(entry, event)
		entry["progress"] = clampi(progress, 0, int(entry["target"]))
		if entry["progress"] == int(entry["target"]):
			entry["state"] = "complete"


static func _advance(entry: Dictionary, event: Dictionary) -> int:
	var progress: int = entry["progress"]
	var params: Dictionary = entry["params"]
	var here: bool = event.get("area", "") == entry["area"]
	match [entry["template"], event["type"]]:
		["hunt_archetype", "kill"], ["newcomer", "kill"]:
			return progress + int(here and event["enemy"] == params["archetype"])
		["hunt_area", "kill"]:
			return progress + int(here)
		["skill_finisher", "kill"]:
			return progress + int(event["active"])
		["splash_master", "kill"]:
			return progress + int(event["splash"])
		["armory_trial", "kill"]:
			return _armory(params, String(event["family"]), progress)
		["multi_kill", "kill"]:
			return progress + _multi_kill(params, int(event["attempt"]), int(event["tick"]))
		["experience", "xp"], ["prospector", "gold"]:
			return progress + int(event["amount"])
		["mastery_drill", "mastery"]:
			return progress + (int(event["amount"]) if event["family"] == params["family"] else 0)
		["unbroken", "wave"]:
			return progress + 1
		["unbroken", "death"]:
			return 0
		["frontier", "wave"]:
			if here and not event["farm"]:
				return maxi(progress, int(event["wave"]) - int(params["from"]) + 1)
		["boss_slayer", "boss"]:
			return progress + int(here)
		["farm_cycles", "farm_cycle"]:
			return progress + int(here)
		["swift_cycle", "farm_cycle"]:
			return progress + int(here and int(event["ticks"]) <= int(params["seconds"]) * 60)
		["refiner", "enhance"], ["salvager", "salvage"]:
			return progress + 1
	return progress


## K families with ARMORY_KILLS kills each: progress is the best K capped counts.
static func _armory(params: Dictionary, family: String, progress: int) -> int:
	if not V101ItemTemplate.TRIAL_FAMILIES.has(StringName(family)):
		return progress
	params["kills_" + family] = int(params.get("kills_" + family, 0)) + 1
	var counts: Array[int] = []
	for key: String in params:
		counts.append(mini(BountyCatalog.ARMORY_KILLS, int(params[key])))
	counts.sort()
	counts.reverse()
	var total := 0
	for index: int in mini(BountyCatalog.ARMORY_FAMILIES, counts.size()):
		total += counts[index]
	return total


## 1 when this kill completes a group of three inside the window.
static func _multi_kill(params: Dictionary, attempt: int, tick: int) -> int:
	if int(params.get("attempt", -1)) != attempt or tick - int(params.get("tick", 0)) > BountyCatalog.MULTI_KILL_TICKS:
		params["attempt"] = attempt
		params["tick"] = tick
		params["count"] = 0
	params["count"] = int(params["count"]) + 1
	return int(params["count"] == BountyCatalog.MULTI_KILL_SIZE)


## Returns {reward, band} and replaces the card, or {} without mutation when it cannot be claimed.
## Without `replace` nothing is drawn: the card's place is marked spent.
static func claim(block: Dictionary, bounty_id: String, facts: Dictionary, replace: bool = true) -> Dictionary:
	var slot := _slot(block, bounty_id)
	if slot < 0 or block["active"][slot]["state"] != "complete" or block["claimed_ids"].has(bounty_id):
		return {}
	var entry: Dictionary = block["active"][slot]
	var band := band_of(String(entry["area"]))
	block["claimed_ids"].append(bounty_id)
	while block["claimed_ids"].size() > V101LoopSaveBlocks.MAX_CLAIMED_IDS:
		block["claimed_ids"].pop_front()
	block["claimed_total"] = int(block["claimed_total"]) + 1
	if int(block["claimed_total"]) % CLAIMS_PER_CHEST == 0:
		block["pending_chests"] = int(block["pending_chests"]) + 1
		drain(block, band)
	block["active"][slot] = draw(block, facts) if replace else _spent(block, String(entry["area"]))
	return {"reward": entry["reward"], "band": band}


## Swaps an unfinished card. The caller charges REROLL_GOLD in the same transaction.
static func reroll(block: Dictionary, bounty_id: String, facts: Dictionary) -> bool:
	var slot := _slot(block, bounty_id)
	if slot < 0 or block["active"][slot]["state"] != "active" or block["active"][slot]["template"] == SPENT:
		return false
	block["last_rerolled_id"] = block["active"][slot]["template"]
	block["active"][slot] = draw(block, facts)
	return true


## Waiting chests take free queue places. Nothing is ever dropped (cap 5 in the queue).
static func drain(block: Dictionary, band: int) -> void:
	while int(block["pending_chests"]) > 0 and block["chest_queue"].size() < V101LoopSaveBlocks.MAX_CHEST_QUEUE:
		block["pending_chests"] = int(block["pending_chests"]) - 1
		block["chest_serial"] = int(block["chest_serial"]) + 1
		block["chest_queue"].append({"chest_id": "chest_%d" % int(block["chest_serial"]),
			"band": band, "source": "bounty"})


## Called after validating world, collection and queue shapes. An unmarked clear
## may still be waiting for space. A marked clear may already have been opened.
static func valid_first_clears(row: Dictionary) -> bool:
	var areas: Dictionary = row["world_progress"]["areas"]
	var marks: Array = row["collection"]["milestones"]
	for mark: String in marks:
		if mark.begins_with(FIRST_CLEAR_MARKER):
			var area := mark.trim_prefix(FIRST_CLEAR_MARKER)
			if area not in FIRST_CLEAR_AREAS or not areas.get(area, {}).get("cleared", false):
				return false
	for chest: Dictionary in row["loop"]["bounties"]["chest_queue"]:
		var id: String = chest["chest_id"]
		if id.begins_with(FIRST_CLEAR_CHEST):
			var area := id.trim_prefix(FIRST_CLEAR_CHEST)
			if not marks.has(FIRST_CLEAR_MARKER + area) or chest["source"] != "milestone" \
					or chest["band"] != band_of(area):
				return false
	return true


## Cleared areas whose item has not reached the queue yet, including clears of earlier builds.
static func first_clears_owed(row: Dictionary) -> Array[String]:
	var owed: Array[String] = []
	var marks: Array = row["collection"]["milestones"]
	for area: String in FIRST_CLEAR_AREAS:
		if bool(row["world_progress"]["areas"].get(area, {}).get("cleared", false)) \
				and not marks.has(FIRST_CLEAR_MARKER + area):
			owed.append(area)
	return owed


## Queues what is owed while places are free; chest and marker change in the same row. A full
## queue keeps the rest owed for the next safe transaction.
static func queue_first_clears(row: Dictionary) -> bool:
	var queue: Array = row["loop"]["bounties"]["chest_queue"]
	var marks: Array = row["collection"]["milestones"].duplicate()
	var queued := false
	for area: String in first_clears_owed(row):
		if queue.size() >= V101LoopSaveBlocks.MAX_CHEST_QUEUE:
			break
		queue.append({"chest_id": FIRST_CLEAR_CHEST + area, "band": band_of(area), "source": "milestone"})
		marks.append(FIRST_CLEAR_MARKER + area)
		queued = true
	if queued:
		marks.sort()
		row["collection"] = {"milestones": marks}
	return queued


static func band_of(area_id: String) -> int:
	return clampi(int(area_id.trim_prefix("area_")), 1, V101LoopSaveBlocks.MAX_BAND)


static func _spent(block: Dictionary, area: String) -> Dictionary:
	block["serial"] = int(block["serial"]) + 1
	return {"bounty_id": "bty_%d" % int(block["serial"]), "template": SPENT, "area": area, "params": {},
		"progress": 0, "target": 1, "state": "active", "reward": {"gold": 0, "cogs": 0}}


static func _slot(block: Dictionary, bounty_id: String) -> int:
	for index: int in block["active"].size():
		if block["active"][index]["bounty_id"] == bounty_id:
			return index
	return -1


static func _pick(weights: Array[int], rng: RandomNumberGenerator) -> int:
	var total := 0
	for value: int in weights:
		total += value
	var ticket := rng.randi_range(1, total)
	for index: int in weights.size():
		ticket -= weights[index]
		if ticket <= 0:
			return index
	return weights.size() - 1
