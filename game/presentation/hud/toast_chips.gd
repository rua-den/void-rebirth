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
const WARN_NOT_STORED: StringName = &"not_stored"
const WARN_WALLET: StringName = &"wallet_limit"

var _exp_raw: int = 0
var _exp_scale: int = 1
var _gold: int = 0
var _cogs: int = 0
var _items: Array[Dictionary] = []
var _overflow: int = 0
var _warn: StringName = &""
var _first_msec: int = 0
var _last_msec: int = -1
var _revision: int = 0


## `item` is `{}` or `{id, family, name}`, plus optional `icon` (Texture2D), `quality` and `worn`. `warn` is one of the WARN_* ids or empty.
func push_reward(now_msec: int, exp_raw: int, exp_scale: int, item: Dictionary, gold: int, cogs: int,
		warn: StringName = &"") -> void:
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
	if not item.is_empty() and warn != WARN_FULL and warn != WARN_NOT_STORED:
		var id := String(item.get("id", ""))
		if id.is_empty() or not _items.any(func(known: Dictionary) -> bool: return String(known.get("id", "")) == id):
			_items.append(item)
		while _items.size() > MAX_ITEMS:
			_items.pop_front()
			_overflow += 1
	if warn != &"":
		_warn = warn


func active(now_msec: int) -> bool:
	return _last_msec >= 0 and now_msec - _last_msec <= HOLD_MSEC


func revision() -> int:
	return _revision


func clear() -> void:
	_reset()
	_last_msec = -1
	_revision += 1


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
	if _warn != &"":
		out["warn"] = {"icon_id": "warning", "text": _warn_text(_warn), "tint": VoidTokens.DANGER}
	return out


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
	_overflow = 0
	_warn = &""
