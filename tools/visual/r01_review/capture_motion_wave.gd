extends SceneTree
## Natural Area 01 from the real menu and an actual Pack equip. Run in isolated user data.
## Capture matched runs with --stock-actor-art and --r01-enemy-motion.
const Motion := preload("res://game/presentation/review/r01/r01_motion.gd")

var out_dir: String
var stock := false
var seen: Dictionary = {}
var motions: Dictionary = {}
var trace: Array = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	out_dir = OS.get_environment("VOID_CAPTURE_DIR")
	var mode := Motion.mode_for(OS.get_cmdline_user_args())
	if DisplayServer.get_name() == "headless" or mode == Motion.Mode.STILL:
		push_error("Run this fixture windowed, with stock or the motion-only flag.")
		quit(2)
		return
	stock = mode == Motion.Mode.STOCK
	if change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene"))) != OK:
		quit(2)
		return
	await scene_changed
	for i in 15: await process_frame
	var main := current_scene
	var seed_copy:=OS.get_environment("VOID_SEED_SAVE")
	if not seed_copy.is_empty():
		var original:=FileAccess.get_file_as_string("user://saves_v101/w2_reward_playtest/profile.json")
		assert(not original.is_empty())
		var seed_file:=FileAccess.open(seed_copy,FileAccess.WRITE)
		seed_file.store_string(original)
		seed_file.close()
	for name in ["MenuInventory", "Item_*", "Equip_*", "PackClose", "StartRun"]:
		if not await press(main, name):
			quit(3)
			return
	for i in int(OS.get_environment("VOID_CAPTURE_FRAMES")) if not OS.get_environment("VOID_CAPTURE_FRAMES").is_empty() else 450:
		await process_frame
		var arena: ArenaView = main._arena_view
		if arena == null or arena._snapshot == null:
			continue
		var snap: SimulationSnapshot = arena._snapshot
		var state: Dictionary = main._trace_context()
		var rig := arena.get_node_or_null("PlayerStickmanRig")
		var actor_rows := []
		if rig != null:
			assert(not rig.body_renderer().get_script().resource_path.ends_with("r01_kane_body.gd"))
		for e in snap.actors:
			var a = e.actor
			actor_rows.append([a.actor.actor_id, String(a.definition_id), a.hp, a.max_hp, a.position.x, a.position.y])
		for view in arena.enemy_layer().find_children("*", "Node2D", true, false):
			if not view is EnemyView or not view.visible: continue
			var art = view.get_node_or_null("R01Art")
			var key := String(view.profile_id)
			if stock: assert(art == null and view.rig().visible)
			elif art is AnimatedSprite2D:
				seen[key] = true
				var id := "%s/%s/%d"%[key, art.animation, art.frame]
				motions[id] = int(motions.get(id,0))+1
		trace.append([snap.tick, state.wave, state.speed, actor_rows])
		if not out_dir.is_empty():
			await RenderingServer.frame_post_draw
			if i % maxi(1, int(OS.get_environment("VOID_CAPTURE_STEP"))) == 0:
				var shot:=root.get_texture().get_image()
				var err:=shot.save_jpg(out_dir.path_join("%04d.jpg"%i),0.93)
				if err!=OK:
					push_error("capture write failed "+str(err));quit(5);return
		if i % 30 == 0:
			print("R01_NATURAL_FRAME ",i," tick=",snap.tick," wave=",state.wave," speed=",state.speed," observed=",seen.keys())
	var trace_path := OS.get_environment("VOID_TRACE")
	if not trace_path.is_empty():
		var log := FileAccess.open(trace_path, FileAccess.WRITE)
		if log == null:
			push_error("Unable to write trace: " + trace_path)
			quit(5)
			return
		log.store_string(JSON.stringify(trace))
	print("R01_NATURAL_RESULT seen=", seen, " motions=", motions, " stock=", stock)
	print("R01_NATURAL_SIZE window=", root.size, " client=", DisplayServer.window_get_size())
	var ok: bool = (stock and not trace.is_empty()) or (seen.has("grunt") and motions.keys().any(func(k): return String(k).begins_with("grunt/walk/")) and motions.keys().any(func(k): return String(k).begins_with("grunt/attack/1")))
	quit(0 if ok else 4)

func press(main: Node, pattern: String) -> bool:
	for control in main.find_children(pattern, "BaseButton", true, false):
		var button := control as BaseButton
		if button.is_visible_in_tree() and not button.disabled:
			print("R01_MENU ", button.name)
			button.pressed.emit()
			if pattern!="StartRun":
				for i in 3: await process_frame
			return true
	push_error("Missing real enabled control: " + pattern)
	return false
