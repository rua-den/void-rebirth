extends RefCounted
## Short toasts for paid milestones and claimed bounties. Like the reward chips it is pure data:
## events of one kind that arrive together merge into one toast, and toasts show one at a time.
## It only repeats what the published event says was paid.

const HOLD_MSEC: int = 4000
## A shown toast still takes in more of its kind for this long, and restarts its hold.
const MERGE_MSEC: int = 1800
const KINDS: Array[String] = ["bounty_claimed", "milestone_unlocked"]

var _queue: Array[Dictionary] = []
var _revision: int = 0


## True when the event was a claim or a milestone.
func push(event: Dictionary, now_msec: int) -> bool:
	var kind := String(event.get("type", ""))
	if not KINDS.has(kind):
		return false
	var reward: Dictionary = event.get("reward", {})
	var target := {}
	for entry: Dictionary in _queue:
		if entry["kind"] == kind and (entry["shown"] < 0 or now_msec - int(entry["shown"]) < MERGE_MSEC):
			target = entry
	if target.is_empty():
		target = {"kind": kind, "count": 0, "labels": PackedStringArray(), "gold": 0, "cogs": 0, "sp": 0,
			"titles": PackedStringArray(), "shown": -1}
		_queue.append(target)
	elif target["shown"] >= 0:
		target["shown"] = now_msec
	target["count"] += 1
	var labels: PackedStringArray = target["labels"]
	labels.append(String(event.get("label", "")))
	target["labels"] = labels
	for key: String in ["gold", "cogs", "sp"]:
		target[key] += int(reward.get(key, 0))
	if not String(reward.get("title", "")).is_empty():
		var titles: PackedStringArray = target["titles"]
		titles.append(String(reward["title"]))
		target["titles"] = titles
	_revision += 1
	return true


func revision() -> int:
	return _revision


func clear() -> void:
	if not _queue.is_empty():
		_queue.clear()
		_revision += 1


## The toast on screen: `{title, gold, cogs, icon_id, plain}`, or empty. Asking starts the next one.
func current(now_msec: int) -> Dictionary:
	while not _queue.is_empty():
		var entry: Dictionary = _queue.front()
		if entry["shown"] < 0:
			entry["shown"] = now_msec
			_revision += 1
		if now_msec - int(entry["shown"]) < HOLD_MSEC:
			return _describe(entry)
		_queue.pop_front()
		_revision += 1
	return {}


static func _describe(entry: Dictionary) -> Dictionary:
	var bounty: bool = entry["kind"] == "bounty_claimed"
	var count: int = entry["count"]
	var labels: PackedStringArray = entry["labels"]
	var title := ""
	if bounty:
		title = "Bounty claimed" if count == 1 else "%d bounties claimed" % count
	else:
		title = labels[0] if count == 1 else "%d milestones" % count
	var plain := PackedStringArray()
	plain.append(("Bounty claimed: " if bounty else "Milestone: ") + ", ".join(labels))
	if int(entry["gold"]) > 0:
		plain.append("+%d gold" % int(entry["gold"]))
	if int(entry["cogs"]) > 0:
		plain.append("+%d cogs" % int(entry["cogs"]))
	if int(entry["sp"]) > 0:
		plain.append("+%d SP" % int(entry["sp"]))
	for earned: String in entry["titles"]:
		plain.append("Title: " + earned)
	return {"title": title, "gold": entry["gold"], "cogs": entry["cogs"],
		"icon_id": "chest" if bounty else "points", "plain": "  ·  ".join(plain)}
