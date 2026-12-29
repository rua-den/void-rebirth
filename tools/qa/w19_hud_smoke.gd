extends SceneTree
## After import, run Godot 4.8 debug --headless -s tools/qa/w19_hud_smoke.gd
const Hud = preload("res://game/presentation/hud/combat_hud.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Strip = preload("res://game/presentation/hud/class_skill_strip.gd")
var calls: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()
	create_timer(8.0).timeout.connect(func() -> void: quit(1))


func _run() -> void:
	var footer := HBoxContainer.new()
	root.add_child(footer)
	var toast := Control.new()
	toast.custom_minimum_size.x = 724
	footer.add_child(toast)
	var model := {"v101": true, "app_state": "RUNNING", "inventory": [], "time_scale_options": [1, 2, 4]}
	var actions := {
		"speed": func(value: int) -> void: calls.append(value),
		"return_to_menu": func() -> void: calls.append(-1),
	}
	var controls := Hud.build_controls(footer, model, Widgets.new(), actions)
	var back := footer.find_child("ReturnToMenu", true, false) as Button
	var speed: Button = controls.speed_button
	assert(footer.get_child(-1).name == "RunControls")
	var pack := Button.new()
	root.add_child(pack)
	controls.inventory_toggle_button = pack
	var capacity := Widgets.pack_capacity(model)
	for free in [4, 3, 1, 0, 5]:
		model.inventory.resize(capacity - free)
		Hud.update(model, controls, null, false, false)
		assert(pack.has_theme_color_override("font_color") == (free <= 3))
	for rate in [1, 2, 4]:
		model.time_scale = rate
		Hud.update(model, controls, null, false, false)
		speed.pressed.emit()
	assert(calls == [2, 4, 1])
	back.pressed.emit()
	assert(calls == [2, 4, 1, -1])
	var strip := Strip.new()
	root.add_child(strip)
	strip.show_state({"id": "focus", "amount_x100": 4200, "capacity_x100": 10000}, [
		{"skill_id": "archer_trap", "cost_x100": 3500, "ready": true},
		{"skill_id": "archer_volley", "cost_x100": 5000}])
	assert(strip.tiles[0].view.state == Strip.READY and strip.tiles[1].view.state == Strip.NO_RESOURCE)
	assert(strip.find_child("AutoMode", true, false) != null)
	await process_frame
	await process_frame
	assert(speed.get_global_rect().position.x - back.get_global_rect().end.x >= toast.size.x)
	for child: Node in footer.get_children():
		if child != toast:
			child.queue_free()
	Hud.build_controls(footer, model, Widgets.new(), actions)
	await process_frame
	var rebuilt := footer.find_child("ReturnToMenu", true, false) as Button
	assert(rebuilt != null)
	rebuilt.pressed.emit()
	assert(calls == [2, 4, 1, -1, -1])
	print("W19_HUD_SMOKE PASS")
	quit(0)
