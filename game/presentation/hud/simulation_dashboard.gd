extends PanelContainer
## A bounded projection of the app's detached, volatile session facts. No
## simulation, profile, or reward authority belongs to this screen.

const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const _UNAVAILABLE := "—"
const ClassPicker = preload("res://game/presentation/screens/classes/class_picker.gd")
var _values: Dictionary = {}
var _captions: Dictionary = {}
var _speed: Button
var _normal: Button
var _resume: Button
var _retry: Button
var _menu: Button
var _status: Label
var _feedback: Label
var _mode: Label
var _phase: Label
var _xp_notice: Label
var _currency_notice: Label
var _session_notice: Label
var _save_notice: Label
var _explanation: Label


func setup(widgets: Widgets, commands: Dictionary) -> void:
	name = "SimulationDashboard"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 401
	var surface := StyleBoxFlat.new()
	surface.bg_color = VoidTokens.STONE_DEEP
	add_theme_stylebox_override("panel", surface)
	var margin := MarginContainer.new()
	for edge: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 40)
	add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 18)
	margin.add_child(content)
	var headline := HBoxContainer.new()
	content.add_child(headline)
	var title := widgets.styled_label("Simulation · low power", &"HeadingLabel")
	title.add_theme_font_size_override("font_size", 38)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	headline.add_child(title)
	_normal = widgets.hud_button("Return to Normal", "play", commands.normal)
	_normal.name = "SimulationReturnNormal"
	_normal.theme_type_variation = &"PrimaryButton"
	_normal.custom_minimum_size = Vector2(270, 66)
	_normal.add_theme_constant_override("icon_max_width", 28)
	headline.add_child(_normal)
	_status = widgets.styled_label("", &"HeadingLabel")
	_status.name = "SimulationRunStatus"
	var run_status := HBoxContainer.new()
	run_status.add_theme_constant_override("separation", 22)
	content.add_child(run_status)
	run_status.add_child(_status)
	_mode = widgets.styled_label("", &"HeadingLabel")
	run_status.add_child(_mode)
	_phase = widgets.styled_label("", &"MutedLabel")
	run_status.add_child(_phase)
	_explanation = widgets.styled_label("Arena visuals paused; combat continues.", &"BodyLabel")
	content.add_child(_explanation)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 18)
	content.add_child(columns)
	var progress := _card(columns, widgets, "Run", "Run")
	_row(progress, widgets, "character", "Character")
	_row(progress, widgets, "level", "Level")
	_row(progress, widgets, "class", "Class")
	_row(progress, widgets, "area", "Area")
	_row(progress, widgets, "wave", "Wave")
	_row(progress, widgets, "cycle", "Cycle")
	_row(progress, widgets, "hp", "HP")
	_row(progress, widgets, "resource", "Class resource")
	_row(progress, widgets, "sim", "Simulation time")
	_row(progress, widgets, "wall", "Wall time (includes pauses)")
	_row(progress, widgets, "kills", "Kills")
	_row(progress, widgets, "deaths", "Deaths")

	var earnings := _card(columns, widgets, "Session earnings", "Earnings")
	_row(earnings, widgets, "gross_xp", "Gross XP")
	_row(earnings, widgets, "xp_applied", "Applied XP")
	_row(earnings, widgets, "xp_reserve", "Reserved XP")
	_row(earnings, widgets, "xp_capped", "Capped XP")
	_row(earnings, widgets, "xp_unknown_gross", "Unclassified XP")
	_row(earnings, widgets, "direct_gold", "Direct Gold")
	_row(earnings, widgets, "direct_cogs", "Direct Cogs")
	_row(earnings, widgets, "clear", "First-clear bonus")
	_row(earnings, widgets, "filtered", "Filtered loot bonus")
	_row(earnings, widgets, "capped", "Wallet overflow")
	_row(earnings, widgets, "rift_cogs", "Rift Cogs")
	_row(earnings, widgets, "rift_silver", "Rift Silver")
	_row(earnings, widgets, "rift_pending", "Pending Silver")

	var items := _card(columns, widgets, "Current profile", "Profile")
	_row(items, widgets, "wallet", "Current wallet")
	var units := widgets.styled_label("Gold / Cogs", &"MutedLabel")
	items.add_child(units)
	_row(items, widgets, "pack", "Pack")
	_row(items, widgets, "save", "Checkpoint")
	_row(items, widgets, "admitted", "Items admitted")
	_row(items, widgets, "floor_pending", "Floor pending")
	_row(items, widgets, "floor_lost", "Floor lost")
	_row(items, widgets, "loot_rejected", "Loot rejected")
	_row(items, widgets, "filtered_count", "Items filtered")
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 16)
	content.add_child(controls)
	_speed = widgets.hud_button("", "speed", commands.speed)
	_speed.name = "SimulationCycleSpeed"
	_speed.custom_minimum_size = Vector2(120, 62)
	_speed.add_theme_constant_override("icon_max_width", 24)
	controls.add_child(_speed)
	_resume = widgets.hud_button("Resume", "play", commands.resume)
	_resume.name = "SimulationResume"
	_resume.add_theme_constant_override("icon_max_width", 28)
	controls.add_child(_resume)
	_retry = widgets.hud_button("RETRY", "retry", commands.retry)
	_retry.name = "SimulationRetryWave"
	_retry.add_theme_constant_override("icon_max_width", 28)
	controls.add_child(_retry)
	var spare := Control.new()
	spare.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(spare)
	_menu = widgets.hud_button("Return to menu", "leave", commands.menu)
	_menu.name = "SimulationReturnToMenu"
	_menu.custom_minimum_size = Vector2(210, 62)
	_menu.add_theme_constant_override("icon_max_width", 28)
	controls.add_child(_menu)
	var notices := HBoxContainer.new()
	notices.add_theme_constant_override("separation", 18)
	content.add_child(notices)
	_xp_notice = _notice(notices, widgets, "XP breakdown incomplete")
	_currency_notice = _notice(notices, widgets, "Currency breakdown incomplete")
	_session_notice = _notice(notices, widgets, "No active session")
	_save_notice = widgets.styled_label("", &"BodyLabel")
	_save_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_save_notice)
	_feedback = widgets.styled_label("", &"BodyLabel")
	_feedback.name = "SimulationFeedback"
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.custom_minimum_size.y = 64
	content.add_child(_feedback)


func _notice(parent: HBoxContainer, widgets: Widgets, caption: String) -> Label:
	var label := widgets.styled_label(caption, &"MutedLabel")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _card(parent: HBoxContainer, widgets: Widgets, caption: String, id: String) -> VBoxContainer:
	# SurfaceStack paints beyond its content rectangle. Reserve that actual
	# shared bleed in layout, rather than letting adjacent surfaces obscure
	# one another's right-aligned numeric values.
	var slot := MarginContainer.new()
	slot.name = "SimulationCardSlot" + id
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for edge: String in ["left", "right"]:
		slot.add_theme_constant_override("margin_" + edge, int(Widgets.PANEL_BLEED.x))
	for edge: String in ["top", "bottom"]:
		slot.add_theme_constant_override("margin_" + edge, int(Widgets.PANEL_BLEED.y))
	parent.add_child(slot)
	var card := widgets._panel()
	card.name = "SimulationCard" + id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_constant_override("separation", 7)
	slot.add_child(card)
	var title := widgets.styled_label(caption, &"HeadingLabel")
	title.add_theme_color_override("font_color", VoidTokens.GOLD_BRIGHT)
	card.add_child(title)
	return card


func _row(parent: VBoxContainer, widgets: Widgets, key: String, caption: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var label := widgets.styled_label(caption, &"MutedLabel")
	label.add_theme_font_size_override("font_size", 19)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 130
	row.add_child(label)
	_captions[key] = label
	var value := widgets.styled_label(_UNAVAILABLE, &"ValueLabel")
	value.name = "SimulationValue_" + key
	value.add_theme_font_size_override("font_size", 19)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# Bounded lane keeps ordinary digits fixed, wraps exceptionally large
	# wallet pairs, and preserves the exact amount in the hover tooltip.
	value.custom_minimum_size.x = 192
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(value)
	_values[key] = value


## The names the menu uses: the hero, or the roster number; never the stored id.
static func _character_name(id: String) -> String:
	if id.is_empty():
		return _UNAVAILABLE
	return "Kane" if id == "char_1" else "Character %s" % id.trim_prefix("char_")


func _put(key: String, value: String) -> void:
	var label := _values[key] as Label
	if label.text != value:
		label.text = value
		label.tooltip_text = value


static func _duration(seconds: int) -> String:
	@warning_ignore("integer_division")
	return "%02d:%02d:%02d" % [seconds / 3600, (seconds / 60) % 60, seconds % 60]


static func _pair(gold: int, cogs: int) -> String:
	return "%d / %d" % [gold, cogs]


func update_model(model: Dictionary, feedback: String, pending: bool, can_restore: bool) -> void:
	var state := String(model.get("app_state", ""))
	var live := bool(model.get("live_attempt_available", false))
	var terminal := bool(model.get("terminal_attempt_available", false))
	var facts: Dictionary = model.get("session", {})
	var known := bool(facts.get("available", false))
	var xp_scale := int(model.get("exp_scale", 100))
	var paused := bool(model.get("presentation_paused", false))
	_status.text = ("DEFEATED" if terminal else ("PAUSED" if paused else "RUNNING") if live
		else "MENU" if state == "MENU" else "Unknown")
	_mode.text = String(model.get("run_mode", "")) if live or terminal else ""
	var phase := String(model.get("run_phase", "")) if live or terminal else ""
	# The wave phase is named by its number; the bare word said nothing.
	_phase.text = "WAVE %02d / %02d" % [int(model.get("wave", 0)), int(model.get("wave_total", 0))] \
		if phase == "WAVE" else phase
	_speed.text = "%d×" % int(model.get("time_scale", 1))
	_speed.disabled = pending or not live
	_resume.visible = live and state == "PAUSED"
	_resume.disabled = pending or not can_restore
	_retry.visible = terminal
	_retry.disabled = pending
	_menu.disabled = pending or not (live or terminal)
	_normal.disabled = pending or not can_restore
	_normal.tooltip_text = "" if can_restore else "Visual restore is unavailable."
	_explanation.text = "Return to Normal to use other controls." if can_restore else "Visual restore is unavailable."
	if model.get("farm_pack_hold", false):
		_explanation.text = "Farm paused after a full Pack. Return to Normal to make room."
		if feedback == "Too many active threats to restore safely." and int(model.get("time_scale", 1)) == 4:
			_explanation.text = "Lower the speed, then return to Normal to make room in the Pack."
	elif live and model.get("run_mode") == "FARM" and int(model.get("pack_count", 0)) >= int(model.get("pack_limit", 1)):
		_explanation.text = "Pack full. Drops stay on the floor."
	_put("character", _character_name(String(model.get("selected_character_id", ""))))
	_put("level", str(model.get("level", _UNAVAILABLE)))
	var ranked := RankRules.order(StringName(String(model.get("rank_id", "")))) >= 1
	_put("class", ClassPicker.label_of(String(model.get("class_id", "")), String(model.get("rank_id", "")),
		String(model.get("profession", ""))) if ranked else String(model.get("class_id", _UNAVAILABLE)).capitalize())
	_put("area", String(model.get("area_name", _UNAVAILABLE)) if live or terminal else _UNAVAILABLE)
	_put("wave", "%d / %d" % [int(model.get("wave", 0)), int(model.get("wave_total", 0))] if live or terminal else _UNAVAILABLE)
	_put("cycle", str(model.get("farm_cycle", 0)) if live or terminal else _UNAVAILABLE)
	var player: Dictionary = model.get("player", {})
	_put("hp", "%d / %d" % [player.get("hp", 0), player.get("max_hp", 0)] if not player.is_empty() else _UNAVAILABLE)
	var resource: Dictionary = model.get("class_resource", {})
	(_captions["resource"] as Label).text = (String(resource.get("id", "")).capitalize()
		if not resource.is_empty() else "Class resource")
	_put("resource", "%s / %s" % [Widgets.progression_points(int(resource.get("amount_x100", 0)), 100),
		Widgets.progression_points(int(resource.get("capacity_x100", 0)), 100)] if not resource.is_empty() else _UNAVAILABLE)
	@warning_ignore("integer_division")
	_put("sim", _duration(int(facts.get("sim_ticks", 0)) / 60) if known else _UNAVAILABLE)
	@warning_ignore("integer_division")
	_put("wall", _duration(int(facts.get("wall_elapsed_ms", 0)) / 1000) if known else _UNAVAILABLE)
	var xp_complete := known and bool(facts.get("xp_breakdown_complete", false))
	var money_complete := known and bool(facts.get("currency_complete", false))
	for key: String in ["kills", "deaths", "rift_cogs", "rift_silver", "rift_pending",
		"admitted", "floor_pending", "floor_lost", "loot_rejected"]:
		_put(key, str(facts.get(key, 0)) if known else _UNAVAILABLE)
	for key: String in ["direct_gold", "direct_cogs"]:
		_put(key, str(facts.get(key, 0)) if money_complete else _UNAVAILABLE)
	_put("filtered_count", str(facts.get("filtered", 0)) if known else _UNAVAILABLE)
	for key: String in ["gross_xp", "xp_unknown_gross"]:
		_put(key, Widgets.progression_points(int(facts.get(key, 0)), xp_scale) if known else _UNAVAILABLE)
	# Unknown totals must not look exact just because a known subtotal exists.
	for key: String in ["xp_applied", "xp_reserve", "xp_capped"]:
		_put(key, Widgets.progression_points(int(facts.get(key, 0)), xp_scale) if xp_complete else _UNAVAILABLE)
	_put("clear", _pair(facts.get("first_clear_gold", 0), facts.get("first_clear_cogs", 0)) if known else _UNAVAILABLE)
	_put("filtered", _pair(facts.get("filtered_gold", 0), facts.get("filtered_cogs", 0)) if money_complete else _UNAVAILABLE)
	_put("capped", _pair(facts.get("capped_gold", 0), facts.get("capped_cogs", 0)) if money_complete else _UNAVAILABLE)
	var wallet: Dictionary = model.get("wallet", {})
	_put("wallet", _pair(wallet.get("gold", 0), wallet.get("cogs", 0)) if not wallet.is_empty() else _UNAVAILABLE)
	_put("pack", "%d / %d" % [model.get("pack_count", 0), model.get("pack_limit", 0)] if model.get("available", false) else _UNAVAILABLE)
	_put("save", ("Checkpoint pending" if model.get("checkpoint_pending", false)
		else "Unsaved progress" if model.get("checkpoint_dirty", false) else "Saved")
		if model.get("available", false) else _UNAVAILABLE)
	_xp_notice.visible = known and not facts.get("xp_breakdown_complete", false)
	_currency_notice.visible = known and not facts.get("currency_complete", false)
	_session_notice.visible = not known or facts.get("frozen", false)
	_session_notice.text = "Frozen session" if known else "No active session"
	_save_notice.text = String(model.get("save_notice", ""))
	_save_notice.visible = not _save_notice.text.is_empty()
	_feedback.text = feedback
