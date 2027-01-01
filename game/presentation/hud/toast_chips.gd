extends RefCounted
## Calm reward feedback model. Rapid reward events coalesce into one short-lived set of chips
## (EXP, gold, cogs, up to two item chips plus an overflow count, and one notice) instead of a
## text line that changes three times a second. It is pure data: the strip decides how to draw it,
## and the plain-text form is kept as the accessibility and tooltip fallback.

const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")

## Events closer together than this merge into one chip set.
const WINDOW_MSEC: int = 1800
## One chip set never accumulates for longer than this, so totals stay a recent summary.
const MAX_SPAN_MSEC: int = 5000
## How long the chips stay readable after the last event.
const HOLD_MSEC: int = 3600
const MAX_ITEMS: int = 2
## Fixed slot order; each slot owns a fixed screen position so a chip appearing never moves another.
const SLOTS: PackedStringArray = ["exp", "gold", "cogs", "item0", "item1", "more", "warn"]

const WARN_FULL: StringName = &"full"
## The Pack is full and the drop is waiting on the arena floor: not lost.
const WARN_FLOOR: StringName = &"floor"
const WARN_NOT_STORED: StringName = &"not_stored"
const WARN_WALLET: StringName = &"wallet_limit"

var _exp_raw: int = 0
var _exp_scale: int = 1
var _gold: int = 0
var _cogs: int = 0
var _items: Array[Dictionary] = []
var _overflow: int = 0
var _warn: StringName = &""
## The wallet limit is its own fact: a lost drop never replaces it.
var _wallet_max: bool = false
## The newest found item the card may show; a loss retires every earlier one.
var _card_item: Dictionary = {}
## The last item a Pack refused or could not store, when the caller names it.
var _lost: Dictionary = {}
## Drops refused since the Pack last had room. It outlives the chip window on purpose.
var _full_count: int = 0
## Whether those refusals are waiting on the floor (else they are gone).
var _floor_kept: bool = false
var _floor_count: int = 0
## Floor drops a full floor pushed out since it was last empty: those are lost.
var _pushed_out: int = 0
var _full_item: Dictionary = {}
var _full_msec: int = 0
## The first loss has not been named on a card yet, and a notice kept that card off the screen.
var _full_unnamed: bool = false
var _full_held: bool = false
var _first_msec: int = 0
var _last_msec: int = -1
var _revision: int = 0


## `item` is `{}` or `{id, family, name}`, plus optional `icon` (Texture2D), `quality` and `worn`. `warn` is one of the WARN_* ids or empty.
## `wallet_capped` reports the wallet limit beside a loss warning.
func push_reward(now_msec: int, exp_raw: int, exp_scale: int, item: Dictionary, gold: int, cogs: int,
		warn: StringName = &"", wallet_capped: bool = false) -> void:
	if _last_msec < 0 or now_msec - _last_msec > WINDOW_MSEC or now_msec - _first_msec > MAX_SPAN_MSEC:
		_reset()
		_first_msec = now_msec
	_last_msec = now_msec
	_revision += 1
	if exp_raw > 0:
		_exp_raw += exp_raw
		_exp_scale = maxi(1, exp_scale)
	_gold += maxi(0, gold)
	_cogs += maxi(0, cogs)
	var full := warn == WARN_FULL or warn == WARN_FLOOR
	if full:
		_floor_kept = warn == WARN_FLOOR
		_full_count += 1
		if _full_count == 1:
			_full_item = item
			_full_msec = now_msec
			_full_unnamed = true
	if full or warn == WARN_NOT_STORED:
		_card_item = {}
	if not item.is_empty() and warn == WARN_NOT_STORED:
		_lost = item
	elif not item.is_empty() and not full:
		var id := String(item.get("id", ""))
		if id.is_empty() or not _items.any(func(known: Dictionary) -> bool: return String(known.get("id", "")) == id):
			_items.append(item)
			_card_item = item
		while _items.size() > MAX_ITEMS:
			_items.pop_front()
			_overflow += 1
	if warn == WARN_NOT_STORED:
		_warn = warn
	_wallet_max = _wallet_max or wallet_capped or warn == WARN_WALLET


func active(now_msec: int) -> bool:
	return _last_msec >= 0 and now_msec - _last_msec <= HOLD_MSEC


func revision() -> int:
	return _revision


func clear() -> void:
	_reset()
	note_room()
	_last_msec = -1
	_revision += 1


## Refusals of the current full Pack, on the floor or lost.
func lost_count() -> int:
	return _full_count


func pushed_out_count() -> int:
	return _pushed_out


## The committed floor size, and how many drops the floor cap just removed.
func note_floor(count: int, pushed_out: int) -> void:
	# An emptied floor (menu, area change, last pick-up) ends its note even while the Pack stays full.
	if count == 0 and _floor_count > 0:
		note_room()
	_floor_count = count
	_pushed_out = 0 if count == 0 else _pushed_out + pushed_out


## The Pack has room again: the next refusal is announced in full once more.
func note_room() -> void:
	if _full_count > 0:
		_full_count = 0
		_full_item = {}
		_full_unnamed = false
		_full_held = false
		_revision += 1


## A save notice owns the toast slot, so a first loss that is still unnamed waits for it to end.
func hold_loss() -> void:
	_full_held = _full_unnamed


## The notice ended: give a waiting first loss its card and its hold time, once. True when it did.
func release_loss(now_msec: int) -> bool:
	if not _full_held:
		return false
	_full_held = false
	if not active(now_msec):
		_reset()
	_first_msec = now_msec
	_last_msec = now_msec
	_full_msec = now_msec
	_revision += 1
	return true


## The steady note, only for what is gone. A drop waiting on the floor is not written out
## (V101-D112): the red Pack button carries "full" and the floor count.
func pack_loss_text() -> String:
	if _full_count == 0:
		return ""
	if not _floor_kept:
		return "Pack full  ·  %d %s lost" % [_full_count, "item" if _full_count == 1 else "items"]
	return "" if _pushed_out == 0 else "%s  ·  %d oldest lost" % ["Pack full", _pushed_out]


## Attach the committed quality of already announced items, read from Pack rows.
## A new revision is produced only when something was learned.
func resolve_qualities(rows: Array) -> void:
	for item: Dictionary in _items:
		if item.has("quality"):
			continue
		for row: Variant in rows:
			if row is Dictionary and String(row.get("item_instance_id", "")) == String(item.get("id", "")):
				# A legacy row without quality teaches nothing and must not restart the toast.
				var quality := String(row.get("quality_id", ""))
				if not quality.is_empty():
					item["quality"] = quality
					_revision += 1
				break


## Visible chips by slot id: `{slot: {icon_id, text, tint}}`. Empty when expired or nothing earned.
func view(now_msec: int) -> Dictionary:
	var out := {}
	if not active(now_msec):
		return out
	if _exp_raw > 0:
		out["exp"] = {"icon_id": "exp", "text": "+" + Widgets.progression_points(_exp_raw, _exp_scale), "tint": VoidTokens.EXP_BLUE}
	if _gold > 0:
		out["gold"] = {"icon_id": "currency_gold", "text": "+%d" % _gold, "tint": VoidTokens.GOLD_BRIGHT}
	if _cogs > 0:
		out["cogs"] = {"icon_id": "currency_cogs", "text": "+%d" % _cogs, "tint": VoidTokens.INK}
	for index: int in _items.size():
		var item: Dictionary = _items[index]
		var family := String(item.get("family", ""))
		var chip := {"icon_id": Registry.weapon_id(StringName(family)) if not family.is_empty() else "item",
			"text": "", "tint": VoidTokens.HP_GOOD}
		if item.get("icon") is Texture2D:
			chip["texture"] = item["icon"]
		var quality := String(item.get("quality", ""))
		if GearIcon.QUALITY_TINTS.has(quality):
			chip["frame"] = GearIcon.QUALITY_TINTS[quality]
		out["item%d" % index] = chip
	if _overflow > 0:
		out["more"] = {"icon_id": "", "text": "+%d" % _overflow, "tint": VoidTokens.INK_MUTED}
	# One warning slot: a drop that was not stored is also on the card, the wallet limit is not.
	var shown_warn := WARN_WALLET if _wallet_max else _warn
	if shown_warn != &"":
		out["warn"] = {"icon_id": "warning", "text": _warn_text(shown_warn), "tint": VoidTokens.DANGER}
	var card := _card(now_msec)
	if not card.is_empty():
		out["card"] = card
		if card["warned"] and _full_count > 0 and now_msec - _full_msec <= HOLD_MSEC:
			_full_unnamed = false
			_full_held = false
	return out


## The large found-item card (not one of the SLOTS): the newest item, or the refused state.
## The first refusal of a full Pack owns the card for one hold time; later ones only count.
func _card(now_msec: int) -> Dictionary:
	var full := _full_count > 0 and now_msec - _full_msec <= HOLD_MSEC
	var warned := full or _warn == WARN_NOT_STORED
	if not warned and _card_item.is_empty():
		return {}
	var item: Dictionary = _full_item if full else (_lost if warned else _card_item)
	var quality := String(item.get("quality", ""))
	var tint: Color = GearIcon.QUALITY_TINTS.get(quality, VoidTokens.DANGER if warned else VoidTokens.INK)
	var line := "%s, lost" % _warn_text(WARN_FULL if full else _warn) if warned else "Found"
	if full and _floor_kept:
		line = "Pack full, on the floor"
	if not warned and not quality.is_empty():
		line += " · " + quality.capitalize()
	var art: Variant = item.get("icon")
	if not art is Texture2D:
		var family := StringName(item.get("family", ""))
		art = GearIcon.trial_family_icon(family) if not family.is_empty() else null
	if not art is Texture2D:
		art = Registry.texture("warning" if item.is_empty() else "item")
	return {"name": String(item.get("name", "Item drop")), "line": line, "tint": tint,
		"line_tint": VoidTokens.DANGER if warned else VoidTokens.INK_MUTED, "texture": art, "warned": warned}


## One short plain-text line, for accessibility and tooltips.
func plain_text() -> String:
	var parts := PackedStringArray()
	if _exp_raw > 0:
		parts.append("EXP +" + Widgets.progression_points(_exp_raw, _exp_scale))
	for item: Dictionary in _items:
		var found := "Found " + String(item.get("name", "item"))
		if item.get("worn", false) and not String(item.get("quality", "")).is_empty():
			found += " (%s)" % String(item["quality"]).capitalize()
		parts.append(found)
	if _overflow > 0:
		parts.append("+%d more items" % _overflow)
	if _gold > 0:
		parts.append("Gold +%d" % _gold)
	if _cogs > 0:
		parts.append("Cogs +%d" % _cogs)
	if _warn != &"":
		parts.append(_warn_text(_warn))
	if _wallet_max:
		parts.append(_warn_text(WARN_WALLET))
	if not pack_loss_text().is_empty():
		parts.append(pack_loss_text())
	return "  ·  ".join(parts)


static func _warn_text(warn: StringName) -> String:
	match warn:
		WARN_FULL:
			return "Pack full"
		WARN_NOT_STORED:
			return "Not stored"
		WARN_WALLET:
			return "Wallet max"
		_:
			return ""


func _reset() -> void:
	_exp_raw = 0
	_exp_scale = 1
	_gold = 0
	_cogs = 0
	_items.clear()
	_lost = {}
	_overflow = 0
	_warn = &""
	_wallet_max = false
	_card_item = {}
