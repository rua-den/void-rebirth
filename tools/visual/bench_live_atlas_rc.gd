extends SceneTree
## Production scene + deterministic disposable Farm seed. No game script overrides.
## args: output class speed seconds bench|clip [--warrior-body-atlas] [--grunt-part-atlas]
const GruntAtlas := preload("res://game/presentation/enemies/rig/grunt_part_atlas.gd")
const WarriorPath := "res://game/presentation/characters/live/live_atlas_body.gd"
var g: MvpGame
var v: ArenaView

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error("LIVE_ATLAS: "+message)
		quit(3)
	return ok

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not check(args.size()>=5 and DisplayServer.get_name()!="headless","Expected a display and arguments"): return
	var out := args[0]
	var fighter := StringName(args[1])
	var speed := int(args[2])
	var duration := float(args[3])
	var clip := args[4]=="clip"
	DirAccess.make_dir_recursive_absolute(out)
	if not check(change_scene_to_file("res://game/presentation/mvp/mvp_main.tscn")==OK,"main scene"): return
	for i in 5:
		await process_frame
	g = current_scene.get("_game")
	v = current_scene.get("_arena_view")
	if not check(g.select_character(fighter).accepted,"select class"): return
	var row: Dictionary=g._new_character(fighter)
	row["level"]=23
	row["run_seed"]=1
	row["conquest_complete"]=true
	row["area_unlocks"]=["area_01","area_02"]
	row["next_wave"]=30
	g._profile["characters"][String(g._character_id(fighter))]=row
	g._select_character_runtime(fighter)
	for item: StringName in [&"iron_falchion",&"ironbound_mail",&"ember_sigil"]:
		var admit: InventoryAdmitResult=g._inventory.admit(item)
		if not check(g.equip(admit.item_instance_id).accepted,"equip "+String(item)): return
	if not check(g.set_time_scale(speed).accepted,"clock"): return
	Engine.max_fps=60
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if not check(g.start_run().accepted and g.director.run.farm,"Farm launch"): return
	for i in 4:
		await process_frame
	var body: Node = v._player_rig.body_renderer()
	var body_on: bool=body.get_script().resource_path==WarriorPath
	var grunt_on:=GruntAtlas.try_load()
	if not check(body_on==(fighter==&"warrior" and args.has("--warrior-body-atlas")) and grunt_on==args.has("--grunt-part-atlas"),"wrong rendering path"): return
	print("LIVE_ATLAS_READY ",fighter," ",speed,"x warrior_atlas=",body_on," grunt_atlas=",grunt_on," renderer=",RenderingServer.get_video_adapter_name()," client=",DisplayServer.window_get_size())
	if clip:
		for i in roundi(duration*30.0):
			await RenderingServer.frame_post_draw
			if not check(g.app_state==MvpGame.AppState.RUNNING,"ended during capture"): return
			if not check(root.get_texture().get_image().save_png(out+"/%04d.png" % i)==OK,"PNG"): return
		print("LIVE_ATLAS_CLIP_OK")
		quit()
		return
	var warm:=Time.get_ticks_usec()
	# Warm in the full arena before comparing; separate seed/state budgets per process.
	while Time.get_ticks_usec()-warm<3_000_000 or g.session.host().tick()<speed*120:
		await process_frame
		if not check(Time.get_ticks_usec()-warm<45_000_000 and g.app_state==MvpGame.AppState.RUNNING,"warmup"): return
	var start:=Time.get_ticks_usec()
	var first_tick: int=g.session.host().tick()
	var prev:=start
	var rows:=PackedStringArray(["us,tick,draws,enemies,pipeline_us"])
	while prev-start<roundi(duration*1_000_000.0):
		await process_frame
		if not check(g.app_state==MvpGame.AppState.RUNNING and not g.presentation_paused(),"ended or paused while measuring"): return
		var now:=Time.get_ticks_usec()
		rows.append("%d,%d,%d,%d,%d" % [now-prev,g.session.host().tick(),int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),v.enemy_layer().live_count(),g.clock().last_frame_work_us()])
		prev=now
	if not check(not body_on or int(body.get("_atlas_draw_count"))==26,"Warrior atlas stopped drawing"): return
	var f:=FileAccess.open(out+"/frames.csv",FileAccess.WRITE)
	f.store_string("\n".join(rows)+"\n")
	f.close()
	f=FileAccess.open(out+"/meta.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"fighter":fighter,"speed":speed,"warrior_atlas":body_on,"grunt_atlas":grunt_on,"first_tick":first_tick,"last_tick":g.session.host().tick(),"window":str(DisplayServer.window_get_size()),"renderer":RenderingServer.get_video_adapter_name(),"version":Engine.get_version_info().string,"cache":v.static_environment_cache_active(),"fps_cap":Engine.max_fps},"  "))
	f.close()
	print("LIVE_ATLAS_BENCH_OK ",rows.size()-1)
	quit()
