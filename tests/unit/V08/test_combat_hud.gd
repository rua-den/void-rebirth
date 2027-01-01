extends GutTest
## V08: HUD values come from the read model, update in place and never rebuild per tick.

const Fx = preload("res://tests/unit/V06/ui_fixtures.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Hud = preload("res://game/presentation/hud/combat_hud.gd")
const UI_SCRIPT: Script = preload("res://game/presentation/mvp/mvp_main.gd")

var _log: Array[String] = []


func _build(model: Dictionary, with_controls: bool = true) -> Dictionary:
	_log.clear()
	var host: Control = Fx.host()
	add_child_autofree(host)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 56)
	host.get_node("Margin/Column").add_child(top)
	var bottom := HBoxContainer.new()
	host.get_node("Margin/Column").add_child(bottom)
	var widgets := Widgets.new()
	var controls: Dictionary = Hud.build_status(top, model, true, false, widgets, func(): _log.append("inventory"))
	if with_controls:
		Hud.build_controls(bottom, model, widgets, Fx.commands(_log), controls)
	await wait_process_frames(2)
	return {"host": host, "top": top, "bottom": bottom, "controls": controls}


func _node_ids(root: Node, into: Array[int] = []) -> Array[int]:
	into.append(root.get_instance_id())
	for child: Node in root.get_children():
		_node_ids(child, into)
	return into


func test_values_come_only_from_the_read_model() -> void:
	var built: Dictionary = await _build(Fx.combat_model({"player": {"hp": 7, "max_hp": 9}, "level": 5, "exp": 11, "exp_to_next": 40, "wave": 3, "wave_total": 30}))
	var controls: Dictionary = built["controls"]
	assert_eq((controls["player_hp_label"] as Label).text, "7 / 9")
	assert_almost_eq((controls["player_hp_bar"] as ProgressBar).value, 7.0 / 9.0, 0.01)
	assert_eq((controls["exp_label"] as Label).text, "11 / 40")
	assert_almost_eq((controls["exp_bar"] as ProgressBar).value, 11.0 / 40.0, 0.01)
	assert_eq(((controls["level_chip"] as PanelContainer).get_child(0) as Label).text, "LV 05")
	assert_eq((controls["wave_label"] as Label).text, "WAVE 03 / 30")
	assert_eq((controls["wave_track"] as Control).call("segment_state"), {"total": 30, "wave": 3, "farm": false})
	assert_eq((controls["hostiles_label"] as Label).text, "3")


func test_update_keeps_every_node_and_child_count() -> void:
	var model: Dictionary = Fx.combat_model()
	var built: Dictionary = await _build(model)
	var host: Control = built["host"]
	var before: Array[int] = _node_ids(host)
	var bar_before: ProgressBar = built["controls"]["player_hp_bar"]
	for tick: int in range(40):
		model["player"]["hp"] = 200 - tick * 4
		model["wave"] = 12 + tick / 10
		model["exp"] = tick % 24
		model["run_phase"] = "INTERMISSION" if tick % 7 == 0 else "WAVE"
		model["time_scale"] = [1, 2, 4][tick % 3]
		model["boss"] = {"present": tick > 20, "hp": 600 - tick * 5, "max_hp": 600, "enraged": tick > 30}
		model["enemies"] = [{}, {}]
		Hud.update(model, built["controls"], null, false, false)
	assert_eq(_node_ids(host), before, "no node was created, freed or replaced by 40 updates")
	assert_same(built["controls"]["player_hp_bar"], bar_before)
	assert_almost_eq(bar_before.value, (200.0 - 39 * 4) / 200.0, 0.001)


func test_update_does_not_move_keyboard_focus() -> void:
	var model: Dictionary = Fx.combat_model()
	var built: Dictionary = await _build(model)
	var inventory: Button = built["controls"]["inventory_toggle_button"]
	inventory.grab_focus()
	assert_true(inventory.has_focus())
	for tick: int in range(10):
		model["player"]["hp"] -= 5
		Hud.update(model, built["controls"], null, false, false)
	assert_true(inventory.has_focus(), "in-place updates leave focus alone")


func test_hp_bar_colour_follows_thresholds_with_a_numeric_label() -> void:
	assert_eq(Hud.hp_color(0.9), VoidTokens.HP_GOOD)
	assert_eq(Hud.hp_color(0.5), VoidTokens.HP_LOW)
	assert_eq(Hud.hp_color(0.26), VoidTokens.HP_LOW)
	assert_eq(Hud.hp_color(0.25), VoidTokens.HP_CRITICAL)
	assert_eq(Hud.hp_color(0.0), VoidTokens.HP_CRITICAL)
	var model: Dictionary = Fx.combat_model({"player": {"hp": 20, "max_hp": 200}})
	var built: Dictionary = await _build(model)
	var fill := (built["controls"]["player_hp_bar"] as ProgressBar).get_theme_stylebox("fill") as StyleBoxFlat
	assert_eq(fill.bg_color, VoidTokens.HP_CRITICAL, "the first build already shows the right colour")
	model["player"]["hp"] = 190
	Hud.update(model, built["controls"], null, false, false)
	fill = (built["controls"]["player_hp_bar"] as ProgressBar).get_theme_stylebox("fill") as StyleBoxFlat
	assert_eq(fill.bg_color, VoidTokens.HP_GOOD)
	model["player"]["hp"] = 20
	Hud.update(model, built["controls"], null, false, false)
	fill = (built["controls"]["player_hp_bar"] as ProgressBar).get_theme_stylebox("fill") as StyleBoxFlat
	assert_eq(fill.bg_color, VoidTokens.HP_CRITICAL)
	assert_eq((built["controls"]["player_hp_label"] as Label).text, "20 / 200", "colour never carries meaning alone")


func test_boss_and_enrage_appear_in_place() -> void:
	var model: Dictionary = Fx.combat_model()
	var built: Dictionary = await _build(model)
	var controls: Dictionary = built["controls"]
	Hud.update(model, controls, null, false, false)
	assert_false((controls["boss_box"] as Control).visible, "no boss, no boss bar")
	assert_true((controls["hostiles_label"] as Control).visible)
	model["boss"] = {"present": true, "hp": 300, "max_hp": 600, "enraged": false}
	Hud.update(model, controls, null, false, false)
	assert_true((controls["boss_box"] as Control).visible)
	assert_false((controls["hostiles_label"] as Control).visible)
	assert_eq((controls["boss_hp_label"] as Label).text, "HOLLOW WARDEN")
	assert_almost_eq((controls["boss_hp_bar"] as ProgressBar).value, 0.5, 0.001)
	model["boss"]["enraged"] = true
	Hud.update(model, controls, null, false, false)
	assert_eq((controls["boss_hp_label"] as Label).text, "HOLLOW WARDEN")
	assert_eq((controls["boss_warning_label"] as Label).text, "ENRAGED")
	assert_eq(((controls["boss_hp_bar"] as ProgressBar).get_theme_stylebox("fill") as StyleBoxFlat).bg_color, VoidTokens.ENEMY_ENRAGED)
	model["boss"] = {"present": false}
	Hud.update(model, controls, null, false, false)
	assert_false((controls["boss_box"] as Control).visible)


func test_farm_cycle_intermission_paused_and_failed_states() -> void:
	var model: Dictionary = Fx.combat_model()
	var built: Dictionary = await _build(model)
	var controls: Dictionary = built["controls"]
	var chip: PanelContainer = controls["state_chip"]
	Hud.update(model, controls, null, false, false)
	assert_false(chip.visible, "plain combat shows no state chip")
	model["run_phase"] = "INTERMISSION"
	Hud.update(model, controls, null, false, false)
	assert_true(chip.visible)
	assert_eq((chip.get_child(0) as Label).text, "INTERMISSION")
	assert_eq((controls["hostiles_label"] as Label).text, "NEXT WAVE")
	model["run_mode"] = "FARM"
	model["farm_cycle"] = 3
	Hud.update(model, controls, null, false, false)
	assert_eq((controls["wave_label"] as Label).text, "AUTO FARM  ·  3")
	assert_true((controls["wave_track"] as Control).call("segment_state")["farm"])
	model["app_state"] = "PAUSED"
	Hud.update(model, controls, null, false, false)
	assert_eq((chip.get_child(0) as Label).text, "PAUSED")
	model["app_state"] = "FAILED"
	model["player"] = {}
	Hud.update(model, controls, null, false, false)
	assert_eq((chip.get_child(0) as Label).text, "DEFEATED")
	assert_eq(chip.theme_type_variation, &"ChipDanger")
	assert_eq((controls["player_hp_label"] as Label).text, "DEFEATED")
	assert_eq((controls["player_hp_bar"] as ProgressBar).value, 0.0)
	model["app_state"] = "RUNNING"
	model["run_phase"] = "WAVE"
	model["presentation_paused"] = true
	Hud.update(model, controls, null, false, false)
	assert_eq((chip.get_child(0) as Label).text, "AUTO-PAUSED", "minimize pause is shown distinct from manual pause")


func test_running_controls_route_only_real_commands() -> void:
	var built: Dictionary = await _build(Fx.combat_model())
	var bottom: Control = built["bottom"]
	for button_name: String in ["PauseResume", "CycleSpeed", "StopRun"]:
		assert_not_null(bottom.find_child(button_name, true, false), button_name)
	assert_null(bottom.find_child("RetryWave", true, false), "retry is a failure-only affordance")
	(bottom.find_child("PauseResume", true, false) as Button).pressed.emit()
	(bottom.find_child("CycleSpeed", true, false) as Button).pressed.emit()
	(bottom.find_child("StopRun", true, false) as Button).pressed.emit()
	(built["controls"]["inventory_toggle_button"] as Button).pressed.emit()
	assert_eq(_log, ["pause:true", "speed:2", "stop", "inventory"])


func test_paused_controls_resume_and_pause_command_tracks_state_in_place() -> void:
	var model: Dictionary = Fx.combat_model({"app_state": "PAUSED"})
	var built: Dictionary = await _build(model)
	var pause := (built["bottom"] as Control).find_child("PauseResume", true, false) as Button
	assert_eq(pause.text, "RESUME")
	pause.pressed.emit()
	assert_eq(_log, ["pause:false"])
	model["app_state"] = "RUNNING"
	Hud.update(model, built["controls"], null, false, false)
	assert_eq(pause.text, "PAUSE")
	pause.pressed.emit()
	assert_eq(_log, ["pause:false", "pause:true"], "the same button now pauses; no stale closure")


func test_speed_cycles_only_supported_rates_and_tracks_external_changes() -> void:
	var model: Dictionary = Fx.combat_model({"time_scale": 2})
	var built: Dictionary = await _build(model)
	var button: Button = built["controls"]["speed_button"]
	assert_eq(button.text, "2×")
	button.pressed.emit()
	assert_eq(button.text, "2×", "a request alone cannot change the displayed speed")
	for scale: int in [4, 1, 2]:
		model["time_scale"] = scale
		Hud.update(model, built["controls"], null, false, false)
		assert_eq(button.text, "%d×" % scale)
		button.pressed.emit()
	assert_eq(_log, ["speed:4", "speed:1", "speed:2", "speed:4"])


func test_failed_controls_offer_only_retry_and_leave() -> void:
	var built: Dictionary = await _build(Fx.combat_model({"app_state": "FAILED", "player": {}}))
	var bottom: Control = built["bottom"]
	assert_not_null(bottom.find_child("RetryWave", true, false))
	assert_not_null(bottom.find_child("LeaveRun", true, false))
	assert_null(bottom.find_child("PauseResume", true, false), "no pause on a defeated run")
	assert_null(bottom.find_child("CycleSpeed", true, false))
	assert_true((built["controls"]["inventory_toggle_button"] as Button).disabled, "pack is closed while defeated")
	(bottom.find_child("RetryWave", true, false) as Button).pressed.emit()
	(bottom.find_child("LeaveRun", true, false) as Button).pressed.emit()
	assert_eq(_log, ["retry", "leave"])


func test_no_currencies_skills_quests_or_joystick_in_the_hud() -> void:
	var built: Dictionary = await _build(Fx.combat_model())
	var banned := RegEx.create_from_string("\\b(GOLD|GEMS?|SKILLS?|QUESTS?|POTIONS?|JOYSTICK|REBIRTH|SHOP)\\b")
	for control: Control in Fx.all_controls(built["host"]):
		var text: String = ""
		if control is Label: text = (control as Label).text
		elif control is Button: text = (control as Button).text
		assert_null(banned.search(text.to_upper()), "unapproved element in '%s'" % text)


func test_layout_signature_ignores_ticking_values_but_not_structure() -> void:
	var ui: Control = UI_SCRIPT.new() as Control
	var base: Dictionary = Fx.combat_model()
	var signature: String = ui.call("_make_layout_signature", base)
	var ticking: Dictionary = base.duplicate(true)
	ticking["player"]["hp"] = 1
	ticking["wave"] = 29
	ticking["run_phase"] = "INTERMISSION"
	ticking["time_scale"] = 4
	ticking["farm_cycle"] = 9
	ticking["boss"] = {"present": true, "hp": 1, "max_hp": 600, "enraged": true}
	ticking["exp"] = 20
	assert_eq(ui.call("_make_layout_signature", ticking), signature, "values the HUD pushes in place never force a rebuild")
	var paused: Dictionary = base.duplicate(true)
	paused["app_state"] = "PAUSED"
	assert_ne(ui.call("_make_layout_signature", paused), signature, "a state change swaps the control set")
	var mage: Dictionary = base.duplicate(true)
	mage["class_id"] = "mage"
	assert_ne(ui.call("_make_layout_signature", mage), signature)
	var loot: Dictionary = base.duplicate(true)
	loot["inventory"] = []
	assert_eq(ui.call("_make_layout_signature", loot), signature, "closed pack contents update the HUD count without rebuilding the tree")
	ui.set("_inventory_open", true)
	var open_signature: String = ui.call("_make_layout_signature", base)
	assert_ne(open_signature, signature, "opening the pack is a structural change")
	assert_ne(ui.call("_make_layout_signature", loot), open_signature, "open pack contents still rebuild the visible pack panel")
	ui.free()


func test_feedback_ids_are_humanized() -> void:
	assert_eq(Widgets.humanize("bone_charm"), "Bone Charm")
	assert_eq(Widgets.humanize("hollow_warden"), "Hollow Warden")
	assert_eq(Widgets.humanize_message("Equipped rusted_blade in weapon slot"), "Equipped Rusted Blade in weapon slot")
	var ui: Control = UI_SCRIPT.new() as Control
	var status := Label.new()
	ui.set("_status", status)
	ui.set("_last_model", {"app_state": "RUNNING", "generation": 4, "attempt_id": 8, "selected_character_id": "player_warrior"})
	ui.call("_on_event", {"type": "enemy_reward", "session_generation": 4, "attempt_id": 8, "character_id": "player_warrior", "exp": 6, "loot_status": "admitted", "loot_template_id": "bone_charm"})
	assert_true(String(ui.get("_feedback")).contains("BONE CHARM"), String(ui.get("_feedback")))
	assert_false(String(ui.get("_feedback")).contains("bone_charm"))
	ui.call("_on_event", {"type": "enemy_reward", "session_generation": 4, "attempt_id": 8, "character_id": "player_warrior", "exp": 2, "loot_status": "rejected", "loot_template_id": "patched_hide"})
	assert_true(String(ui.get("_feedback")).contains("INVENTORY FULL") and String(ui.get("_feedback")).contains("PATCHED HIDE"))
	var feedback_before_stale: String = String(ui.get("_feedback"))
	ui.call("_on_event", {"type": "enemy_reward", "session_generation": 3, "attempt_id": 7, "character_id": "player_warrior", "exp": 99, "loot_status": "admitted", "loot_template_id": "void_shard"})
	assert_eq(String(ui.get("_feedback")), feedback_before_stale, "stale reward cannot replace active feedback")
	ui.free()
	status.free()


## V101-D111: the fight shows what is watched. Attack and defence are read in the Pack.
func test_the_player_plate_carries_no_stat_chips() -> void:
	var model := Fx.combat_model({
		"v101": true, "w2_playtest": true,
		"stats": {"physical_atk": 33, "magic_atk": 12, "physical_def": 19, "magic_def": 8},
	})
	var built: Dictionary = await _build(model, false)
	var host: Control = built["host"]
	assert_null(host.find_child("CombatStats", true, false))
	assert_null(host.find_child("ToggleCombatStats", true, false))
	assert_false((built["controls"] as Dictionary).has("stat_values"))


func _farm_model(overrides: Dictionary) -> Dictionary:
	var loop := {"mode": "FARM", "retry_farm": false, "retry_ticks_left": 0, "death_streak": 0,
		"banner_ticks_left": 0, "go_requested": false, "go_available": false, "target_name": "Hollow Marsh",
		"hint_id": "", "settings": {"retry_limit": 2, "auto_advance": true}}
	loop.merge(overrides, true)
	return Fx.combat_model({"run_mode": "FARM", "farm_cycle": 2, "loop": loop})


## V101-D119: the centre plate holds the area, the farm's advice and its way onward. "Auto farm" is
## said by the wave title alone, and no state changes the plate's size.
func test_the_centre_plate_carries_the_farm_and_keeps_its_size() -> void:
	var model := _farm_model({})
	var built: Dictionary = await _build(model)
	var controls: Dictionary = built["controls"]
	var plate: Control = controls["wave_plate"]
	var area: Label = controls["area_label"]
	var go: Button = controls["go_button"]
	var slot: Control = controls["track_slot"]
	var plain := plate.size
	assert_eq([area.visible, area.text, go.visible, slot.visible], [true, "THE HOLLOW REACH", false, true])
	Hud.update(_farm_model({"go_available": true}), controls, null, false, false)
	await wait_process_frames(2)
	assert_eq([area.visible, go.visible, go.text, slot.visible], [true, true, "GO TO HOLLOW MARSH", false])
	assert_true((controls["identity"] as BoxContainer).vertical, "area over wave beside the button")
	assert_lte(plate.size.x, 520.0, "the plate keeps its width")
	assert_gte(go.size.y, 44.0, "a full-size target")
	assert_eq(plate.size, plain, "offering the next area never grows the plate")
	Hud.update(_farm_model({"hint_id": "get_stronger"}), controls, null, false, false)
	assert_eq([area.visible, area.text, go.visible], [true, "Get stronger, then push on", false])
	Hud.update(_farm_model({"go_requested": true}), controls, null, false, false)
	assert_eq([area.text, go.visible, slot.visible], ["Advancing to Hollow Marsh after this farm cycle", false, true])
	for label: Node in plate.find_children("*", "Label", true, false):
		assert_false((label as Label).text.contains("Auto farm"), "said once, by the wave title")
	var boss := _farm_model({})
	boss["boss"] = {"present": true, "hp": 300, "max_hp": 600, "enraged": true}
	Hud.update(model, controls, null, false, false)
	await wait_process_frames(2)
	Hud.update(boss, controls, null, false, false)
	await wait_process_frames(2)
	assert_eq([area.visible, (controls["boss_warning_label"] as Label).visible], [false, true], "the cue takes the area's place")
	assert_eq(plate.size.y, plain.y, "the boss arriving never grows the plate")


## V101-D112: a full Pack is said once, on the Pack button, with what waits on the floor.
func test_a_full_pack_button_carries_the_floor_count() -> void:
	var rows: Array = []
	for index: int in Widgets.pack_capacity({}):
		rows.append({"item_instance_id": "filler_%d" % index})
	var model := Fx.combat_model({"inventory": rows, "floor_loot": [{}, {}, {}]})
	var full := "PACK  %d / %d" % [rows.size(), rows.size()]
	assert_eq(Hud.pack_button_text(model), full + "  ·  +3 on floor")
	model["floor_loot"] = []
	assert_eq(Hud.pack_button_text(model), full)
	model["floor_loot"] = [{}]
	model["inventory"] = rows.slice(1)
	assert_eq(Hud.pack_button_text(model), "PACK  %d / %d" % [rows.size() - 1, rows.size()])


## UIB-04: the change-only update path still follows every model change (boss on, off, on; HP after
## a rebuild), so a cached value can never leave a label or bar stale.
func test_cached_update_follows_boss_toggle_and_hp_after_rebuild() -> void:
	var model: Dictionary = Fx.combat_model({"player": {"hp": 100, "max_hp": 200}})
	var built: Dictionary = await _build(model)
	var controls: Dictionary = built["controls"]
	var boss_box: Control = controls["boss_box"]
	var track: Control = controls["wave_track"]
	assert_false(boss_box.visible)
	assert_true(track.visible)
	for present: bool in [true, false, true]:
		model["boss"] = {"present": present, "hp": 30, "max_hp": 60, "enraged": false}
		Hud.update(model, controls, null, false, false)
		assert_eq(boss_box.visible, present)
		assert_eq(track.visible, not present)
		if present:
			assert_almost_eq((controls["boss_hp_bar"] as ProgressBar).value, 0.5, 0.001)
	model["boss"]["hp"] = 15
	Hud.update(model, controls, null, false, false)
	assert_almost_eq((controls["boss_hp_bar"] as ProgressBar).value, 0.25, 0.001)
	# A rebuilt HUD (new controls dict) starts from an empty cache and shows the current values.
	var rebuilt: Dictionary = await _build(Fx.combat_model({"player": {"hp": 150, "max_hp": 200}}))
	var fresh: Dictionary = rebuilt["controls"]
	assert_eq((fresh["player_hp_label"] as Label).text, "150 / 200")
	var next: Dictionary = Fx.combat_model({"player": {"hp": 50, "max_hp": 200}})
	Hud.update(next, fresh, null, false, false)
	assert_eq((fresh["player_hp_label"] as Label).text, "50 / 200")
	assert_almost_eq((fresh["player_hp_bar"] as ProgressBar).value, 0.25, 0.001)
	assert_eq(Hud.hp_color(0.25), VoidTokens.HP_CRITICAL)


func test_top_plates_are_tight_and_do_not_overlap() -> void:
	var model := Fx.combat_model({"v101": true, "w2_playtest": true, "wallet": {"gold": 537, "cogs": 122},
		"stats": {"physical_atk": 353, "magic_atk": 107, "physical_def": 70, "magic_def": 1},
		"level": 28, "exp": 7560, "exp_to_next": 102300, "exp_scale": 100,
		"player": {"hp": 1022, "max_hp": 1252}})
	var built: Dictionary = await _build(model, false)
	var host: Control = built["host"]
	# The shipped shell spaces the plates by 28, narrower than this fixture's default.
	(built["top"] as HBoxContainer).add_theme_constant_override("separation", 28)
	await wait_process_frames(2)
	var canvas := Rect2(Vector2.ZERO, host.size)
	var rects: Array[Rect2] = []
	for plate_name: String in ["PlayerPlate", "WavePlate", "InventoryPlate"]:
		var rect := (host.find_child(plate_name, true, false) as Control).get_global_rect()
		assert_lte(rect.size.y, 90.0, plate_name + " is tight")
		assert_true(canvas.encloses(rect), plate_name + " on screen")
		for other: Rect2 in rects:
			assert_false(rect.intersects(other), plate_name + " overlaps a neighbour")
		rects.append(rect)
	assert_almost_eq(rects[1].get_center().x, canvas.get_center().x, 2.0, "the wave plate stays centred")
	var hp := (built["controls"]["player_hp_bar"] as Control).get_global_rect()
	var exp := (built["controls"]["exp_bar"] as Control).get_global_rect()
	assert_lt(hp.position.y, exp.position.y, "HP comes first")
	assert_gt(hp.size.y, exp.size.y, "and is the heavier bar")
	assert_gte(exp.size.x, 350.0, "level progress is long enough to read")


func test_milestones_flash_once_and_only_on_a_change() -> void:
	var model: Dictionary = Fx.combat_model({"level": 5})
	var built: Dictionary = await _build(model)
	var controls: Dictionary = built["controls"]
	var player_plate: Control = controls["player_plate"]
	var wave_plate: Control = controls["wave_plate"]
	Hud.update(model, controls, null, false, false)
	assert_eq(player_plate.call("pulse_strength"), 0.0, "a freshly built HUD never celebrates")
	assert_eq(wave_plate.call("pulse_strength"), 0.0)
	model["level"] = 6
	model["run_phase"] = "INTERMISSION"
	Hud.update(model, controls, null, false, false)
	assert_eq(player_plate.call("pulse_strength"), 1.0, "level up")
	assert_eq(wave_plate.call("pulse_strength"), 1.0, "wave clear")
	model["app_state"] = "PAUSED"
	Hud.update(model, controls, null, false, false)
	await wait_seconds(0.8)
	assert_eq(player_plate.call("pulse_strength"), 1.0, "a paused game holds the flash")
	model["app_state"] = "RUNNING"
	Hud.update(model, controls, null, false, false)
	await wait_seconds(0.8)
	assert_eq(player_plate.call("pulse_strength"), 0.0, "and it ends after resume")
	assert_eq(wave_plate.call("pulse_strength"), 0.0)


func test_a_rebuilt_hud_finishes_the_flash_once() -> void:
	var model: Dictionary = Fx.combat_model({"level": 5, "selected_character_id": "char_1"})
	var built: Dictionary = await _build(model)
	var top: HBoxContainer = built["top"]
	var carried: Dictionary = Hud.carry(built["controls"])
	model["level"] = 6
	var rebuild := func(carried: Dictionary) -> Dictionary:
		for child: Node in top.get_children():
			child.free()
		return Hud.build_status(top, model, true, false, Widgets.new(), func() -> void: pass, "", carried)
	var next: Dictionary = rebuild.call(carried)
	assert_eq(next["player_plate"].call("pulse_strength"), 1.0, "the change that caused the rebuild")
	await wait_seconds(0.3)
	carried = Hud.carry(next)
	next = rebuild.call(carried)
	assert_eq(next["player_plate"].call("pulse_strength"), 1.0, "still showing")
	await wait_seconds(0.35)
	assert_eq(next["player_plate"].call("pulse_strength"), 0.0, "only for what was left of it")
	carried = Hud.carry(next)
	next = rebuild.call(carried)
	assert_eq(next["player_plate"].call("pulse_strength"), 0.0, "never replayed")
	model["selected_character_id"] = "char_2"
	model["level"] = 9
	next = rebuild.call(carried)
	assert_eq(next["player_plate"].call("pulse_strength"), 0.0, "nothing crosses a character switch")


func test_critical_hp_marks_the_player_plate() -> void:
	var model: Dictionary = Fx.combat_model({"player": {"hp": 150, "max_hp": 200}})
	var built: Dictionary = await _build(model)
	var plate: Control = built["controls"]["player_plate"]
	assert_false(plate.call("is_alert"))
	for row: Array in [[50, true], [51, false], [10, true]]:
		model["player"]["hp"] = row[0]
		Hud.update(model, built["controls"], null, false, false)
		assert_eq(plate.call("is_alert"), row[1], str(row))
	model["app_state"] = "FAILED"
	model["player"] = {}
	Hud.update(model, built["controls"], null, false, false)
	assert_false(plate.call("is_alert"), "defeat has its own state")
