extends SceneTree
## Director only: enters the unmodified project main scene, starts through its public button,
## then observes the real 1× run. No injected actors/inputs/edits to the simulation.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	if DisplayServer.get_name() == "headless" or change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene"))) != OK:
		quit(2)
		return
	await scene_changed
	for i in 15:
		await process_frame
	var main := current_scene
	if not await press(main, "MenuInventory") or not await press(main, "Item_*") or not await press(main, "Equip_*") or not await press(main, "PackClose"):
		quit(2)
		return
	var start := main.find_child("StartRun", true, false) as Button
	if start == null or not start.is_visible_in_tree() or start.disabled:
		push_error("Real Start Run unavailable")
		quit(2)
		return
	print("R01_START_FRAME ", Engine.get_frames_drawn())
	start.pressed.emit()
	var observed := {}
	var poses := {}
	var states := {}
	for i in 510:
		await process_frame
		var arena: ArenaView = main._arena_view
		var state: Dictionary = main._trace_context()
		var rig := arena.get_node_or_null("PlayerStickmanRig")
		if rig != null:
			if rig.body_renderer().get_script().resource_path.ends_with("r01_kane_body.gd"):
				poses[rig.rendered_motion_id()] = true
		for art in arena.enemy_layer().find_children("R01Art", "Sprite2D", true, false):
			if art.is_visible_in_tree():
				observed[art.get_parent().profile_id] = true
		if i % 30 == 0:
			print("R01_FRAME ", Engine.get_frames_drawn(), " clock=", i / 30.0, " tick=", arena._snapshot.tick, " ", state, " ids=", observed.keys(), " motions=", poses.keys())
		states[str(state.wave) + ":" + str(state.speed)] = true
	print("R01_RESULT states=", states.keys(), " ids=", observed.keys(), " motions=", poses.keys())
	quit(0 if not observed.is_empty() and not poses.is_empty() else 2)

func press(main: Node, pattern: String) -> bool:
	for control in main.find_children(pattern, "BaseButton", true, false):
		var button := control as BaseButton
		if button.is_visible_in_tree() and not button.disabled:
			print("R01_UI ", button.name, " ", button.tooltip_text)
			button.pressed.emit()
			for i in 3:
				await process_frame
			return true
	push_error("Missing real enabled control: " + pattern)
	return false
