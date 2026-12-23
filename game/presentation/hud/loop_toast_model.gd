extends RefCounted
## Short toasts for paid milestones and claimed bounties. Like the reward chips it is pure data:
## claims that arrive together merge into one toast, each milestone has its own, and toasts show
## one at a time. A milestone that also grants SP or a title is followed by a toast that says so,
## because the player cannot point at the toast to read it. It only repeats what was paid.

const HOLD_MSEC: int = 4000
## A shown claim toast still takes in more claims for this long, and restarts its hold.
const MERGE_MSEC: int = 1800
const KINDS: Array[String] = ["bounty_claimed", "milestone_unlocked"]

var _queue: Array[Dictionary] = []
var _revision: int = 0
var _held: bool = false
var _view: Dictionary = {}
var _described: int = -1


## True when the event was a claim or a milestone.
func push(event: Dictionary, now_msec: int) -> bool:
	var kind := String(event.get("type", ""))
	if not KINDS.has(kind):
		return false
	var reward: Dictionary = event.get("reward", {})
	var target := {}
	for entry: Dictionary in _queue:
		if kind == "bounty_claimed" and entry["kind"] == kind and (entry["shown"] < 0 or now_msec - int(entry["shown"]) < MERGE_MSEC):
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
	if kind == "milestone_unlocked":
		_queue_honour(target, reward)
	_revision += 1
	return true


## The second toast of a milestone: its SP and title, which have no chip of their own.
func _queue_honour(milestone: Dictionary, reward: Dictionary) -> void:
	var parts := PackedStringArray()
	if int(reward.get("sp", 0)) > 0:
		parts.append("+%d SP" % int(reward["sp"]))
	if not String(reward.get("title", "")).is_empty():
		parts.append("New title: " + String(reward["title"]))
	if parts.is_empty():
		return
	var follow := milestone.duplicate()
	follow.merge({"kind": "honour", "honour": "  ·  ".join(parts), "shown": -1}, true)
	_queue.append(follow)


## While held nothing is on screen and nothing expires: toasts queue, and the one that was up
## starts its hold again afterwards.
func set_held(held: bool) -> void:
	if held == _held:
		return
	_held = held
	if held:
		for entry: Dictionary in _queue:
			entry["shown"] = -1
	_revision += 1


func revision() -> int:
	return _revision


func clear() -> void:
	if not _queue.is_empty():
		_queue.clear()
		_revision += 1


## The toast on screen: `{title, gold, cogs, icon_id, plain, wide}`, or empty. `wide` gives the
## title the whole toast. Asking starts the next one.
func current(now_msec: int) -> Dictionary:
	if _held:
		return {}
	while not _queue.is_empty():
		var entry: Dictionary = _queue.front()
		if entry["shown"] < 0:
			entry["shown"] = now_msec
			_revision += 1
		if now_msec - int(entry["shown"]) < HOLD_MSEC:
			if _described != _revision: # Asked every frame; built only after a change.
				_described = _revision
				_view = _describe(entry)
			return _view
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
		title = entry.get("honour", labels[0])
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
	var wide := entry.has("honour")
	return {"title": title, "gold": 0 if wide else entry["gold"], "cogs": 0 if wide else entry["cogs"],
		"icon_id": "chest" if bounty else "points", "plain": "  ·  ".join(plain), "wide": wide}
