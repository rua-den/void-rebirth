extends SceneTree

func _initialize() -> void:
	call_deferred("_go")

func must(ok: bool, label: String) -> bool:
	if not ok:
		push_error("FARM_QA: " + label)
		quit(21)
	return ok

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var cls := StringName(args[0])
	var variant := args[1]
	var out := args[2]
	var secs := float(args[3]) if args.size() > 3 else 60.0
	var warm_secs := 5.0
	if not must(DisplayServer.get_name() != "headless", "render is required, not a headless benchmark"): return
	if not must(change_scene_to_file("res://game/presentation/mvp/mvp_main.tscn") == OK, "main scene"): return
	for i in range(4):
		await process_frame
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	Engine.max_fps = 60
	var g: MvpGame = current_scene.get("_game")
	var v: ArenaView = current_scene.get("_arena_view")
	if not must(g.select_character(cls).accepted, "select class"): return
	var row: Dictionary = g._new_character(cls)
	row["level"] = 23
	row["run_seed"] = 1
	row["conquest_complete"] = true
	row["area_unlocks"] = ["area_01", "area_02"]
	row["next_wave"] = 30
	g._profile["characters"][String(g._character_id(cls))] = row
	g._select_character_runtime(cls)
	for template: StringName in [&"iron_falchion", &"ironbound_mail", &"ember_sigil"]:
		var admit: InventoryAdmitResult = g._inventory.admit(template)
		if not must(g.equip(admit.item_instance_id).accepted, "equip " + String(template)): return
	if not must(g.set_time_scale(4).accepted, "set 4x"): return
	if not must(g.start_run().accepted and g.director.run.farm, "seeded Farm start"): return
	print("FARM_QA_WARM class=", cls, " variant=", variant, " tick=", g.session.host().tick())
	var warm_at := Time.get_ticks_usec()
	while Time.get_ticks_usec() < warm_at + int(warm_secs * 1000000.0) or g.session.host().tick() < 600:
		await process_frame
		if not must(Time.get_ticks_usec() < warm_at + 60_000_000 and g.app_state == MvpGame.AppState.RUNNING, "Farm did not survive warmup"): return
	current_scene.call("_flush_performance")
	var columns := "elapsed_us,frame_us,tick,cycle,enemies,draw_calls,nodes,contact_queue,contact_fallbacks,pipeline_us,focused,window_x,window_y"
	var lines := PackedStringArray([columns])
	var begin := Time.get_ticks_usec()
	var last := begin
	var begin_tick: int = g.session.host().tick()
	var fallback_begin: int = v.live_contact_fallbacks()
	var captures := 0
	var end_reason := "duration"
	print("FARM_QA_BEGIN class=", cls, " variant=", variant, " tick=", begin_tick, " screen=", DisplayServer.screen_get_size(), " client=", DisplayServer.window_get_size(), " viewport=", root.get_visible_rect().size, " cap=", Engine.max_fps, " vsync=", DisplayServer.window_get_vsync_mode(), " adapter=", RenderingServer.get_video_adapter_name())
	while last < begin + int(secs * 1000000.0):
		await process_frame
		var now := Time.get_ticks_usec()
		var w := DisplayServer.window_get_size()
		lines.append("%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d" % [
			now-begin, now-last, g.session.host().tick(), g.director.run.cycle,
			v.enemy_layer().live_count(), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), v.live_contact_count(), v.live_contact_fallbacks(),
			g.clock().last_frame_work_us(), int(root.has_focus()), w.x, w.y])
		last = now
		if g.app_state != MvpGame.AppState.RUNNING or not g.director.run.farm:
			end_reason = "farm_ended"
			break
		if g.presentation_paused():
			end_reason = "paused"
			break
	var meta := {
		"class": String(cls), "variant": variant, "requested_seconds": secs, "warmup_seconds": warm_secs,
		"reason": end_reason, "first_tick": begin_tick, "end_tick": g.session.host().tick(),
		"fallback_begin": fallback_begin, "fallback_end": v.live_contact_fallbacks(),
		"screen": str(DisplayServer.screen_get_size()), "window": str(DisplayServer.window_get_size()),
		"logical_viewport": str(root.get_visible_rect().size), "fps_cap": Engine.max_fps,
		"vsync": DisplayServer.window_get_vsync_mode(), "adapter": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "cache_active": v.static_environment_cache_active()}
	var f := FileAccess.open(out + "/frames-" + variant + ".csv", FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	f = FileAccess.open(out + "/meta-" + variant + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, "  "))
	f.close()
	current_scene.call("_flush_performance")
	print("FARM_QA_END ", JSON.stringify(meta))
	if end_reason == "duration":
		g.set_paused(true)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img != null and not img.is_empty():
			print("FARM_QA_SCREENSHOT ", img.get_size(), " status=", img.save_png(out + "/farm-" + variant + ".png"))
	g.leave_run()
	quit(0)
