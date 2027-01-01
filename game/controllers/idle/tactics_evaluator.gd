extends RefCounted
## Pure two-pass decision for both the preview and the fixed-step host.
## Hostiles include observed facts and per-target slot blocks. No actor handles or RNG.

const Rules = preload("res://game/controllers/idle/tactics_rules.gd")


static func evaluate(draft: Dictionary, snap: Dictionary) -> Dictionary:
	var out := {"first": "", "target": 0, "stance": "", "cast": "", "held": [],
		"blocked": "", "fallback": false, "matched": []}
	if not draft.auto or snap.hp <= 0 or snap.foes.is_empty():
		out.blocked = "AUTO off" if not draft.auto else "No living target"
		return out
	var target := _pick(snap, "nearest")
	for foe: Dictionary in snap.foes:
		if foe.id == snap.current and foe.eligible:
			target = foe
	if target.is_empty():
		out.blocked = "Outside leash"
		return out
	var mode: String = {"aggressive": "nearest", "balanced": "elite_first",
		"defensive": "lowest_in_reach"}[draft.preference]
	for rule: Dictionary in draft.custom_rules:
		if rule.then.type == "retarget" and _matches(rule, snap, target, out):
			mode = rule.then.mode
			break
	target = _pick(snap, mode)
	if target.is_empty():
		target = _pick(snap, "nearest")
	out.target = target.id
	for rule: Dictionary in draft.custom_rules:
		var action: Dictionary = rule.then
		if action.type == "retarget" or action.get("slot") in out.held \
				or not _matches(rule, snap, target, out):
			continue
		if action.type == "stance":
			if out.stance == "":
				out.stance = action.move
			continue
		var slot: String = action.slot
		if not target.blocks.has(slot):
			_block(out, slot + " empty")
		elif action.type == "hold":
			out.held.append(slot)
			_block(out, slot + " held")
		elif target.blocks[slot] == "":
			out.cast = slot
			return out
		else:
			_block(out, slot + " " + target.blocks[slot])
	out.fallback = true
	var reserve := ""
	var reservable: Array = target.get("reserve_slots", [])
	for slot: String in Rules.SLOTS:
		if slot in out.held:
			continue
		if target.blocks.get(slot) == "":
			if reserve != "" and slot != "weapon":
				out["reserve_slot"] = reserve  # Only report a slot that really held a later cast.
				continue
			out.cast = slot
			break
		if reserve == "" and slot != "weapon" and slot in reservable:
			reserve = slot
	return out


static func _block(out: Dictionary, message: String) -> void:
	if out.blocked == "":
		out.blocked = message


static func _matches(rule: Dictionary, snap: Dictionary, target: Dictionary, out: Dictionary) -> bool:
	if not rule.enabled:
		return false
	for condition: Dictionary in rule.when:
		if not _condition(condition, snap, target):
			if condition.type == "slot_ready":
				_block(out, condition.slot + " " + target.blocks.get(condition.slot, "empty"))
			return false
	out.matched.append(rule.id)
	if out.first == "":
		out.first = rule.id
	return true


static func _condition(c: Dictionary, snap: Dictionary, target: Dictionary) -> bool:
	match c.type:
		"self_hp_below": return snap.hp * 100 < c.pct * snap.max_hp
		"self_hp_above": return snap.hp * 100 > c.pct * snap.max_hp
		"target_hp_below": return target.hp * 100 < c.pct * target.max_hp
		"target_hp_above": return target.hp * 100 > c.pct * target.max_hp
		"resource_at_least": return snap.resource >= c.n * 100
		"slot_ready": return target.blocks.get(c.slot) == ""
		"status_missing": return not snap.statuses.has(c.status_id)
		"target_is": return c.kind == "any" or target[c.kind]
		"enemies_within":
			var count := 0
			for foe: Dictionary in snap.foes:
				if foe.distance <= c.radius:
					count += 1
			return count >= c.count
	return false


static func _pick(snap: Dictionary, mode: String) -> Dictionary:
	var best := {}
	var score := INF
	for foe: Dictionary in snap.foes:
		if not foe.eligible or (mode == "lowest_in_reach" and foe.distance > snap.reach):
			continue
		var value: float = foe.distance
		match mode:
			"lowest_hp", "lowest_in_reach": value = foe.hp
			"highest_hp": value = -foe.hp
			"elite_first":
				if foe.elite:
					value = -1.0
			"boss_first":
				if foe.boss:
					value = -1.0
		if value < score or (value == score and foe.id < best.id):
			best = foe
			score = value
	return best
