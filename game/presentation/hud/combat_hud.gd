extends RefCounted
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")

## Read-only combat status controls. No knowledge of MvpGame or simulation commands.
static func build_status(content: HBoxContainer, model: Dictionary, profile_ready: bool, inventory_open: bool, widgets: Widgets, toggle_inventory: Callable) -> Dictionary:
	var exp_label: Label
	var player_hp_label: Label
	var player_hp_bar: ProgressBar
	var boss_hp_label: Label
	var boss_hp_bar: ProgressBar
	var hostiles_label: Label
	var inventory_toggle_button: Button
	var combat_panel := widgets._panel()
	combat_panel.custom_minimum_size.x = 300
	content.add_child(combat_panel)
	var mode: String = String(model.get("run_mode", "CONQUEST"))
	var wave: int = int(model.get("wave", 1))
	var total: int = int(model.get("wave_total", 30))
	combat_panel.add_child(widgets._label("FARM  ·  CYCLE %d" % int(model.get("farm_cycle", 0)) if mode == "FARM" else "CONQUEST  ·  WAVE %02d / %02d" % [wave, total], 14, Widgets._ACCENT))
	exp_label = widgets._label("LEVEL %02d    EXP %d / %d" % [int(model.get("level", 1)), int(model.get("exp", 0)), int(model.get("exp_to_next", 24))], 14, Widgets._INK)
	combat_panel.add_child(exp_label)
	if String(model.get("run_phase", "")) == "INTERMISSION":
		combat_panel.add_child(widgets._label("INTERMISSION  ·  NEXT WAVE PREPARING", 12, Widgets._MUTED))
	var player: Dictionary = model.get("player", {})
	if not player.is_empty():
		player_hp_label = widgets._label("VANGUARD   %d / %d HP" % [int(player.get("hp", 0)), int(player.get("max_hp", 1))], 13, Widgets._INK)
		combat_panel.add_child(player_hp_label)
		player_hp_bar = widgets._bar(float(player.get("hp", 0)) / maxf(1.0, float(player.get("max_hp", 1))), Color("65b982"))
		combat_panel.add_child(player_hp_bar)
	var boss: Dictionary = model.get("boss", {})
	if bool(boss.get("present", false)):
		boss_hp_label = widgets._label("HOLLOW WARDEN%s" % ("  ·  ENRAGED" if bool(boss.get("enraged", false)) else ""), 14, Color("e28d67"))
		combat_panel.add_child(boss_hp_label)
		boss_hp_bar = widgets._bar(float(boss.get("hp", 0)) / maxf(1.0, float(boss.get("max_hp", 1))), Color("d77750"))
		combat_panel.add_child(boss_hp_bar)
	hostiles_label = widgets._label("%d HOSTILES" % model.get("enemies", []).size(), 12, Widgets._MUTED)
	combat_panel.add_child(hostiles_label)
	inventory_toggle_button = widgets._button("%s INVENTORY  ·  %d / 24" % ["CLOSE" if inventory_open else "OPEN", model.get("inventory", []).size()], toggle_inventory)
	inventory_toggle_button.name = "CombatInventory"
	inventory_toggle_button.disabled = not profile_ready or String(model.get("app_state", "")) == "FAILED"
	combat_panel.add_child(inventory_toggle_button)
	return {"exp_label": exp_label, "player_hp_label": player_hp_label, "player_hp_bar": player_hp_bar, "boss_hp_label": boss_hp_label, "boss_hp_bar": boss_hp_bar, "hostiles_label": hostiles_label, "inventory_toggle_button": inventory_toggle_button}


static func build_controls(content: HBoxContainer, model: Dictionary, widgets: Widgets, commands: Dictionary) -> void:
	var pause: Callable = commands["pause"]
	var speed: Callable = commands["speed"]
	var rail_spacer := Control.new()
	rail_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(rail_spacer)
	var actions := widgets._panel()
	actions.custom_minimum_size.x = 190
	content.add_child(actions)
	actions.add_child(widgets._label("RUN CONTROL", 13, Widgets._ACCENT))
	var paused: bool = String(model.get("app_state", "")) == "PAUSED"
	actions.add_child(widgets._button("RESUME" if paused else "PAUSE", func(): pause.call(not paused)))
	var scale: int = int(model.get("time_scale", 1))
	var next_scale: int = 2 if scale == 1 else (4 if scale == 2 else 1)
	actions.add_child(widgets._button("SPEED  ×%d" % scale, func(): speed.call(next_scale)))
	if String(model.get("app_state", "")) == "FAILED":
		actions.add_child(widgets._button("RETRY WAVE", commands["retry"]))
		actions.add_child(widgets._button("LEAVE RUN", commands["leave"]))
	else:
		actions.add_child(widgets._button("STOP  ·  SAVE & MENU", commands["stop"]))


static func update(model: Dictionary, controls: Dictionary, menu_inventory_button: Button, inventory_open: bool, menu_inventory_open: bool) -> void:
	var exp_label: Label = controls.get("exp_label")
	var player_hp_label: Label = controls.get("player_hp_label")
	var player_hp_bar: ProgressBar = controls.get("player_hp_bar")
	var boss_hp_label: Label = controls.get("boss_hp_label")
	var boss_hp_bar: ProgressBar = controls.get("boss_hp_bar")
	var hostiles_label: Label = controls.get("hostiles_label")
	var inventory_toggle_button: Button = controls.get("inventory_toggle_button")
	if exp_label != null:
		exp_label.text = "LEVEL %02d    EXP %d / %d" % [int(model.get("level", 1)), int(model.get("exp", 0)), int(model.get("exp_to_next", 24))]
	var player: Dictionary = model.get("player", {})
	if player_hp_label != null:
		if player.is_empty():
			player_hp_label.text = "VANGUARD  ·  DEFEATED"
			if player_hp_bar != null: player_hp_bar.value = 0.0
		else:
			player_hp_label.text = "VANGUARD   %d / %d HP" % [int(player.get("hp", 0)), int(player.get("max_hp", 1))]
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
