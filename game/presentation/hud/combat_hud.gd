extends RefCounted
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")

const _CELL_GAP: int = 36

## Read-only combat status controls. No knowledge of MvpGame or simulation commands.
## Layout: one horizontal status card for the top bar; the arena keeps the full width below it.
static func build_status(content: HBoxContainer, model: Dictionary, profile_ready: bool, inventory_open: bool, widgets: Widgets, toggle_inventory: Callable) -> Dictionary:
	var exp_label: Label
	var exp_bar: ProgressBar
	var player_hp_label: Label
	var player_hp_bar: ProgressBar
	var boss_hp_label: Label
	var boss_hp_bar: ProgressBar
	var hostiles_label: Label
	var inventory_toggle_button: Button
	var combat_panel := widgets._panel()
	combat_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(combat_panel)
	var cells := HBoxContainer.new()
	cells.add_theme_constant_override("separation", _CELL_GAP)
	combat_panel.add_child(cells)

	# Progress through the run.
	var run_cell := _cell(cells, 300.0)
	var mode: String = String(model.get("run_mode", "CONQUEST"))
	var wave: int = int(model.get("wave", 1))
	var total: int = maxi(1, int(model.get("wave_total", 30)))
	run_cell.add_child(widgets._label("FARM  ·  CYCLE %d" % int(model.get("farm_cycle", 0)) if mode == "FARM" else "CONQUEST  ·  WAVE %02d / %02d" % [wave, total], 15, Widgets._ACCENT))
	var progress: float = 1.0 if mode == "FARM" else float(wave - 1) / float(total)
	run_cell.add_child(widgets._bar(progress, Widgets._ACCENT, 10.0))
	run_cell.add_child(widgets._label("INTERMISSION  ·  NEXT WAVE PREPARING" if String(model.get("run_phase", "")) == "INTERMISSION" else "", 12, Widgets._MUTED))

	# Level and experience.
	var level_cell := _cell(cells, 260.0)
	exp_label = widgets._label(_exp_text(model), 15, Widgets._INK)
	level_cell.add_child(exp_label)
	exp_bar = widgets._bar(_exp_fraction(model), Color("6a9ad8"), 10.0)
	level_cell.add_child(exp_bar)
	hostiles_label = widgets._label("%d HOSTILES" % model.get("enemies", []).size(), 12, Widgets._MUTED)
	level_cell.add_child(hostiles_label)

	# Player health.
	var hp_cell := _cell(cells, 320.0)
	hp_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var player: Dictionary = model.get("player", {})
	if not player.is_empty():
		player_hp_label = widgets._label(_hp_text(model, player), 15, Widgets._INK)
		hp_cell.add_child(player_hp_label)
		player_hp_bar = widgets._bar(float(player.get("hp", 0)) / maxf(1.0, float(player.get("max_hp", 1))), Widgets._GOOD, 14.0)
		hp_cell.add_child(player_hp_bar)
	var boss: Dictionary = model.get("boss", {})
	if bool(boss.get("present", false)):
		boss_hp_label = widgets._label("HOLLOW WARDEN%s" % ("  ·  ENRAGED" if bool(boss.get("enraged", false)) else ""), 14, Widgets._DANGER)
		hp_cell.add_child(boss_hp_label)
		boss_hp_bar = widgets._bar(float(boss.get("hp", 0)) / maxf(1.0, float(boss.get("max_hp", 1))), Color("d77750"), 12.0)
		hp_cell.add_child(boss_hp_bar)

	inventory_toggle_button = widgets._button("%s INVENTORY  ·  %d / 24" % ["CLOSE" if inventory_open else "OPEN", model.get("inventory", []).size()], toggle_inventory)
	inventory_toggle_button.name = "CombatInventory"
	inventory_toggle_button.disabled = not profile_ready or String(model.get("app_state", "")) == "FAILED"
	inventory_toggle_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cells.add_child(inventory_toggle_button)
	return {"exp_label": exp_label, "exp_bar": exp_bar, "player_hp_label": player_hp_label, "player_hp_bar": player_hp_bar, "boss_hp_label": boss_hp_label, "boss_hp_bar": boss_hp_bar, "hostiles_label": hostiles_label, "inventory_toggle_button": inventory_toggle_button}


static func build_controls(content: HBoxContainer, model: Dictionary, widgets: Widgets, commands: Dictionary) -> void:
	var pause: Callable = commands["pause"]
	var speed: Callable = commands["speed"]
	var actions := widgets._panel()
	content.add_child(actions)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	actions.add_child(row)
	var failed: bool = String(model.get("app_state", "")) == "FAILED"
	if failed:
		row.add_child(widgets._button("RETRY WAVE", commands["retry"], true))
	var paused: bool = String(model.get("app_state", "")) == "PAUSED"
	row.add_child(widgets._button("RESUME" if paused else "PAUSE", func(): pause.call(not paused)))
	var scale: int = int(model.get("time_scale", 1))
	var next_scale: int = 2 if scale == 1 else (4 if scale == 2 else 1)
	row.add_child(widgets._button("SPEED  ×%d" % scale, func(): speed.call(next_scale)))
	if failed:
		row.add_child(widgets._button("LEAVE RUN", commands["leave"]))
	else:
		row.add_child(widgets._button("STOP  ·  SAVE & MENU", commands["stop"]))


static func update(model: Dictionary, controls: Dictionary, menu_inventory_button: Button, inventory_open: bool, menu_inventory_open: bool) -> void:
	var exp_label: Label = controls.get("exp_label")
	var exp_bar: ProgressBar = controls.get("exp_bar")
	var player_hp_label: Label = controls.get("player_hp_label")
	var player_hp_bar: ProgressBar = controls.get("player_hp_bar")
	var boss_hp_label: Label = controls.get("boss_hp_label")
	var boss_hp_bar: ProgressBar = controls.get("boss_hp_bar")
	var hostiles_label: Label = controls.get("hostiles_label")
	var inventory_toggle_button: Button = controls.get("inventory_toggle_button")
	if exp_label != null:
		exp_label.text = _exp_text(model)
	if exp_bar != null:
		exp_bar.value = _exp_fraction(model)
	var player: Dictionary = model.get("player", {})
	if player_hp_label != null:
		if player.is_empty():
			player_hp_label.text = "%s  ·  DEFEATED" % _class_name(model)
			if player_hp_bar != null: player_hp_bar.value = 0.0
		else:
			player_hp_label.text = _hp_text(model, player)
			if player_hp_bar != null: player_hp_bar.value = float(player.get("hp", 0)) / maxf(1.0, float(player.get("max_hp", 1)))
	var boss: Dictionary = model.get("boss", {})
	if boss_hp_label != null and bool(boss.get("present", false)):
		boss_hp_label.text = "HOLLOW WARDEN%s" % ("  ·  ENRAGED" if bool(boss.get("enraged", false)) else "")
		if boss_hp_bar != null: boss_hp_bar.value = float(boss.get("hp", 0)) / maxf(1.0, float(boss.get("max_hp", 1)))
	if hostiles_label != null:
		hostiles_label.text = "%d HOSTILES" % model.get("enemies", []).size()
	if inventory_toggle_button != null:
		inventory_toggle_button.text = "%s INVENTORY  ·  %d / 24" % ["CLOSE" if inventory_open else "OPEN", model.get("inventory", []).size()]
	if menu_inventory_button != null:
		menu_inventory_button.text = "%s PACK  ·  %d / 24" % ["CLOSE" if menu_inventory_open else "OPEN", model.get("inventory", []).size()]


static func _cell(parent: HBoxContainer, minimum_width: float) -> VBoxContainer:
	var cell := VBoxContainer.new()
	cell.custom_minimum_size.x = minimum_width
	cell.add_theme_constant_override("separation", 6)
	parent.add_child(cell)
	return cell


static func _exp_text(model: Dictionary) -> String:
	return "LEVEL %02d    EXP %d / %d" % [int(model.get("level", 1)), int(model.get("exp", 0)), int(model.get("exp_to_next", 24))]


static func _exp_fraction(model: Dictionary) -> float:
	return float(int(model.get("exp", 0))) / maxf(1.0, float(int(model.get("exp_to_next", 24))))


static func _class_name(model: Dictionary) -> String:
	var class_id: String = String(model.get("class_id", ""))
	return class_id.to_upper() if not class_id.is_empty() else "VANGUARD"


static func _hp_text(model: Dictionary, player: Dictionary) -> String:
	return "%s   %d / %d HP" % [_class_name(model), int(player.get("hp", 0)), int(player.get("max_hp", 1))]
