class_name V101RankProgressionMenu
extends VBoxContainer
## Detached view. An application-supplied read is scoped to the current character,
## revision, generation and attempt. The owner alone may request/validate a quote.

const Model = preload("res://game/presentation/mvp/rank_progression/v101_rank_progression_status_model.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const STATUS = preload("res://game/presentation/mvp/rank_progression/v101_rank_progression_status.tscn")
const _LABELS := {&"base": "Base", &"warrior": "Warrior", &"archer": "Archer",
	&"wizard": "Wizard", &"brawler": "Brawler", &"assassin": "Assassin"}
const _REASONS := {&"unavailable": Model.Reason.UNAVAILABLE, &"pending": Model.Reason.PENDING,
	&"level_insufficient": Model.Reason.LEVEL_INSUFFICIENT,
	&"equipment_incompatible": Model.Reason.EQUIPMENT_INCOMPATIBLE, &"eligible": Model.Reason.ELIGIBLE,
	&"already_specialized": Model.Reason.ALREADY_SPECIALIZED, &"recovery_only": Model.Reason.RECOVERY_ONLY}
const _FOUNDATION := {&"unknown": Model.Foundation.UNKNOWN, &"not_cleared": Model.Foundation.NOT_CLEARED,
	&"pending_save": Model.Foundation.PENDING_SAVE, &"durable_clear": Model.Foundation.DURABLE_CLEAR}
const _STAMP_NUMBERS: Array[String] = ["profile_revision", "generation", "attempt"]

var _scope: Dictionary
var _read: Dictionary
var _choice: StringName
var _status: Control
var _begin: Button
var _buttons: Dictionary = {}
var _on_pick: Callable
var _on_request: Callable
var _read_only: bool
var _projection_ok: bool


static func profession_label(profession: StringName) -> String:
	return _LABELS.get(profession, "Unknown class")


## "Rank II" for a ranked id (V101-D89), empty for Base and unknown ids.
static func rank_label(rank_id: StringName) -> String:
	var order := RankRules.order(rank_id)
	return "Rank " + "I".repeat(order) if order >= 1 else ""


static func matches_scope(a: Dictionary, b: Dictionary) -> bool:
	var character := _identifier(a.get("character_id"))
	if not V101ItemTemplate.valid_id(character) or character != _identifier(b.get("character_id")):
		return false
	for field: String in _STAMP_NUMBERS:
		var first: Variant = a.get(field)
		var second: Variant = b.get(field)
		if not _safe_int(first) or not _safe_int(second) or first != second:
			return false
	return true


## `safe_read` is produced by the application, never by a UI or public player input.
## The application sets verified_primary after checking the actual primary; a
## positive durable revision or an apparently eligible level never substitutes.
## Only request(profession, opener_rect, detached_stamp) may ask for an offer.
static func create(scope: Dictionary, safe_read: Dictionary, selected_profession: StringName,
		allow_picker: bool, picked: Callable, request: Callable) -> V101RankProgressionMenu:
	var out := V101RankProgressionMenu.new()
	out.name = "FirstAdvancementMenu"
	out.add_theme_constant_override("separation", 7)
	out._scope = scope.duplicate(true)
	out._read = safe_read.duplicate(true) if matches_scope(scope, safe_read) else {}
	out._on_pick = picked
	out._on_request = request
	out._read_only = (not allow_picker or RankRules.order(_identifier(out._read.get("rank_id"))) >= 1
		or _identifier(out._read.get("reason")) == &"recovery_only")
	if not out._read_only and _is_profession(selected_profession):
		out._choice = selected_profession
	out._status = STATUS.instantiate() as Control
	out._status.theme = Theme.new() # Keep the reviewed standalone metrics.
	out.add_child(out._status)
	if not out._read_only:
		out._build_choices()
	out._refresh()
	return out


func is_read_only() -> bool:
	return _read_only


func read_only_profession() -> String:
	if (not _projection_ok or not _has_verified_primary() or RankRules.order(_identifier(_read.get("rank_id"))) < 1
			or _identifier(_read.get("reason")) == &"recovery_only"):
		return "Unknown class"
	return profession_label(_identifier(_read.get("class_id")))


func _build_choices() -> void:
	var widgets := Widgets.new()
	var hint := widgets.styled_label("Pick a class to see its requirements. Nothing changes yet.", &"MutedLabel")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	var grid := GridContainer.new()
	grid.name = "FirstAdvancementProfessions"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	add_child(grid)
	for profession: StringName in V101ItemTemplate.CLASSES:
		if not _is_profession(profession):
			continue
		var button := widgets._button(profession_label(profession), _pick.bind(profession))
		button.name = "FirstAdvancement_%s" % profession
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 42
		button.add_theme_font_size_override("font_size", 17)
		grid.add_child(button)
		_buttons[profession] = button
	_begin = widgets._button("Continue", _request)
	_begin.name = "OpenFirstAdvancementConfirmation"
	add_child(_begin)


func _pick(profession: StringName) -> void:
	var button: Button = _buttons.get(profession)
	if button == null or button.disabled or _read_only:
		return
	_choice = profession
	_refresh()
	if _on_pick.is_valid():
		_on_pick.call(profession)


func _request() -> void:
	if (_begin == null or _begin.disabled or not _projection_ok or not _on_request.is_valid()
			or not _is_profession(_choice) or _effective_reason() != &"eligible"):
		return
	_on_request.call(_choice, _begin.get_global_rect(), _scope.duplicate(true))


func _effective_reason() -> StringName:
	var overall := _identifier(_read.get("reason"))
	if not _has_verified_primary():
		return overall if overall in [&"unavailable", &"pending", &"recovery_only"] else &"unavailable"
	if _choice == &"":
		# A global reason is never a per-profession authorization.
		return overall if overall != &"eligible" and overall != &"equipment_incompatible" else &"unavailable"
	if overall not in [&"pending", &"eligible", &"equipment_incompatible"]:
		return overall
	var per_profession: Variant = _read.get("professions")
	if per_profession is Dictionary and per_profession.has(_choice):
		var explicit := _identifier(per_profession[_choice])
		return explicit if _REASONS.has(explicit) else &"unavailable"
	return &"pending" if overall == &"pending" else &"unavailable"


func _validated_source() -> Model.Read:
	if _read.is_empty():
		return null
	var source := Model.Read.new()
	source.character_id = _identifier(_read.get("character_id"))
	source.profile_revision = int(_read["profile_revision"])
	source.reason = _REASONS.get(_effective_reason(), Model.Reason.UNAVAILABLE)
	if source.reason == Model.Reason.RECOVERY_ONLY:
		return source
	for field: String in ["level", "reserve_x100"]:
		if not _safe_int(_read.get(field)):
			return null
	source.class_id = _identifier(_read.get("class_id"))
	source.rank_id = _identifier(_read.get("rank_id"))
	source.level = int(_read["level"])
	source.reserve_x100 = int(_read["reserve_x100"])
	var state := _identifier(_read.get("foundation"))
	if _FOUNDATION.has(state) and _safe_int(_read.get("durable_revision")):
		source.foundation = Model.FoundationRead.new()
		source.foundation.character_id = source.character_id
		source.foundation.state = _FOUNDATION[state]
		source.foundation.durable_revision = int(_read["durable_revision"])
		if state == &"durable_clear" and not _has_verified_primary():
			source.foundation = null
	# This slice never supplies a numeric Reserve release projection.
	return source


func _refresh() -> void:
	var input := _validated_source()
	var diag := ValidationResult.new()
	var expected_revision := int(_scope["profile_revision"]) if _safe_int(_scope.get("profile_revision")) else -1
	var checked := Model.create(_identifier(_scope.get("character_id")), expected_revision, input, diag)
	_projection_ok = input != null and diag.is_valid()
	_status.call("show_snapshot", checked if _projection_ok else null)
	for profession: StringName in _buttons:
		var button: Button = _buttons[profession]
		button.text = profession_label(profession)
		button.icon = Widgets.icon("equip") if profession == _choice else null
		button.add_theme_constant_override("icon_max_width", 20)
		Widgets.set_disabled(button, not _projection_ok)
	if _begin != null:
		Widgets.set_disabled(_begin, (not _projection_ok or not _on_request.is_valid()
			or checked.reason() != Model.Reason.ELIGIBLE or not _is_profession(_choice)))


func _has_verified_primary() -> bool:
	var verified: Variant = _read.get("verified_primary")
	return verified is bool and verified


static func _safe_int(value: Variant) -> bool:
	return value is int and value >= 0 and value <= Model.MAX_X100


static func _identifier(value: Variant) -> StringName:
	return StringName(value) if value is String or value is StringName else &""


static func _is_profession(profession: StringName) -> bool:
	return profession != &"base" and _LABELS.has(profession) and V101ItemTemplate.CLASSES.has(profession)
