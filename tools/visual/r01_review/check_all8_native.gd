extends SceneTree
## DRAFT NOT_RUN: proof-only native framebuffer; stage is not legal gameplay.
const Rig := preload("res://tests/integration/V101_LOOP_AREA_RUNTIME/area_rig.gd")
const Support := preload("res://tests/unit/V04/enemy_test_support.gd")
const Motion := preload("res://game/presentation/review/r01/r01_motion.gd")
const Contract := "res://tools/visual/r01_review/native-phase-contract.json"
const FPS := 30
const REPLAY_TICK_LIMIT := 8000
var dims := Vector2i(1920,1080)
var out: String
var arm: String
var expected: Dictionary
var both: Dictionary
var failed := false
var checks := 0
var scale_at_camera := 0.664601743
var capture_log: FileAccess
var is_screen := false
var screen_fixture_miss := false


func _initialize() -> void:
	call_deferred("_run")


func require(value: bool, message: String) -> bool:
	checks += 1
	if not value:
		failed = true
		push_error("R01_ALL8_NATIVE: " + message)
	return value


func xy(v: Vector2) -> Array:
	return [v.x,v.y]


func vec(v: Array) -> Vector2:
	return Vector2(float(v[0]), float(v[1]))


func ref_row(ref: ActorRef) -> Array:
	return [ref.generation,ref.actor_id]


func write_json(name: String, value: Variant) -> void:
	var f := FileAccess.open(out.path_join(name), FileAccess.WRITE)
	if require(f != null, "write " + name):
		f.store_string(JSON.stringify(value, "", true, true) + "\n")


func image_hash(im: Image) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(im.get_data())
	return context.finish().hex_encode()


func capture(name: String, representative: bool = false, center: Vector2 = Vector2.INF,
		metadata: Dictionary = {}) -> void:
	# Actual native framebuffer, not a sprite or synthetic canvas. Hash full
	# RGBA8 pixels before extracting a stored lossless unscaled viewport region.
	await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	if not require(im != null and im.get_size() == dims, "actual framebuffer " + name):
		return
	im.convert(Image.FORMAT_RGBA8)
	var digest := image_hash(im)
	var box := Rect2i(Vector2i.ZERO, dims)
	if center.is_finite():
		var factor := float(dims.x) / 1920.0
		# Even dimensions make H264 encoding independent of runner scaling.
		var size := Vector2i(ceili(320.0*factor)*2, ceili(250.0*factor)*2)
		var pos := Vector2i(roundi(center.x)-(size.x>>1), roundi(center.y)-(size.y>>1))
		pos.x = clampi(pos.x, 0, dims.x-size.x)
		pos.y = clampi(pos.y, 0, dims.y-size.y)
		box = Rect2i(pos,size)
	var region := im.get_region(box)
	var filename := name + ".png"
	require(region.save_png(out.path_join(filename)) == OK, "write crop/whole " + filename)
	var full_file := ""
	var full_file_sha := ""
	if representative and box.size != dims:
		full_file = name + "-full.png"
		require(im.save_png(out.path_join(full_file)) == OK, "representative full native image")
		full_file_sha = FileAccess.get_sha256(out.path_join(full_file))
	var receipt := {"name":filename, "framebuffer_dimensions":[dims.x,dims.y], "full_rgba_sha256":digest,
		"crop_rect":[box.position.x,box.position.y,box.size.x,box.size.y], "crop_rgba_sha256":image_hash(region),
		"saved_png_sha256":FileAccess.get_sha256(out.path_join(filename)), "representative_full":full_file,
		"representative_full_png_sha256":full_file_sha, "metadata":metadata}
	capture_log.store_line(JSON.stringify(receipt,"",true,true))


func shot(name: String) -> void:
	await capture(name.trim_suffix(".png"))


func no_save_guard() -> bool:
	var name := str(ProjectSettings.get_setting("application/config/custom_user_dir_name",""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var target := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir",false)) and name.begins_with("void-rebirth-test-") and suffix.length() == 12 and suffix.is_valid_hex_number() and target.is_absolute_path() and actual == target and actual.get_file() == name
	return require(safe and (not DirAccess.dir_exists_absolute(Rig.DIRECTORY) or DirAccess.get_files_at(Rig.DIRECTORY).is_empty()),"fresh isolated save namespace")


func _run() -> void:
	AudioServer.set_bus_mute(0,true)
	out = OS.get_environment("VOID_R01_NATIVE_OUT")
	arm = OS.get_environment("VOID_R01_NATIVE_ARM")
	if OS.get_environment("VOID_R01_NATIVE_DIMS") == "1280x720": dims = Vector2i(1280,720)
	scale_at_camera *= float(dims.x)/1920.0
	var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(Contract))
	if not require(source is Dictionary and arm in ["baseline","candidate"],"explicit phase source/arm") or not require(DirAccess.dir_exists_absolute(out),"precreated output") or not require(DisplayServer.get_name() == "X11","real X11 display required"):
		quit(2)
		return
	both = source["arms"]
	expected = both[arm]
	if not require(expected.size()==8,"all eight registered actors"):
		quit(2)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = dims
	await process_frame
	await RenderingServer.frame_post_draw
	if not require(DisplayServer.window_get_size()==dims and root.get_texture().get_image().get_size()==dims,"native window and framebuffer exact dimensions"):
		quit(2)
		return
	var adapter := RenderingServer.get_video_adapter_name()
	var method := str(RenderingServer.get_current_rendering_method())
	var driver := str(RenderingServer.get_current_rendering_driver_name())
	var version := Engine.get_version_info()
	if not require(method=="gl_compatibility" and driver.to_lower()=="opengl3","native OpenGL Compatibility") or not require(adapter.to_lower().contains("llvmpipe") or adapter.to_lower().contains("softpipe"),"actual Mesa software adapter") or not require(str(version["hash"]).begins_with("6b1d9928d") and str(version["string"])=="4.8-stable (official)" and int(version["major"])==4 and int(version["minor"])==8 and str(version["status"])=="stable" and str(version["build"])=="official","exact locked Godot"):
		quit(2)
		return
	capture_log = FileAccess.open(out.path_join("captures.jsonl"),FileAccess.WRITE)
	if not require(capture_log != null,"capture receipts"):
		quit(2)
		return
	var mode := OS.get_environment("VOID_R01_NATIVE_MODE")
	var profile := OS.get_environment("VOID_R01_NATIVE_PROFILE")
	is_screen = mode=="screen-colossus"
	if mode=="stage":
		if require(expected.has(profile),"registered staged actor"):
			await stage_capture(profile)
	elif mode in ["grunt-route","colossus-route","screen-colossus"]:
		if no_save_guard(): await legal_route(mode!="grunt-route")
	else:
		require(false,"unknown proof mode")
	capture_log.close()
	write_json("result.json",{"mode":mode,"profile":profile,"arm":arm,"checks":checks,"passed":not failed and not screen_fixture_miss,"screen_fixture_miss":screen_fixture_miss,"dims":[dims.x,dims.y],"camera_scale":scale_at_camera,"display":DisplayServer.get_name(),"renderer":adapter,"renderer_vendor":RenderingServer.get_video_adapter_vendor(),"renderer_api_version":RenderingServer.get_video_adapter_api_version(),"render_method":method,"render_driver":driver,"engine":version["string"],"engine_hash":version["hash"],"engine_major":version["major"],"engine_minor":version["minor"],"engine_status":version["status"],"engine_build":version["build"],"contract_sha256":FileAccess.get_sha256(Contract),"unproven":["physical hardware","shipping Linux PCK","accelerated clocks","natural guard exposure","native malformed asset fallback"]})
	if not failed and not screen_fixture_miss: print("R01_ALL8_NATIVE PASS ",mode," ",profile," ",checks)
	if not failed and screen_fixture_miss: print("R01_SCREEN_CLEAN_FIXTURE_MISS")
	quit(3 if failed else (4 if screen_fixture_miss else 0))


func art_of(view: EnemyView) -> AnimatedSprite2D:
	return view.get_node_or_null("R01Art") as AnimatedSprite2D


func sprite_row(view: EnemyView) -> Dictionary:
	var art := art_of(view)
	if not require(art!=null,"mounted animated R01 "+str(view.profile_id)): return {}
	var texture := art.sprite_frames.get_frame_texture(art.animation,art.frame) as AtlasTexture
	if not require(texture!=null and texture.atlas!=null,"actual atlas"): return {}
	var props := {}
	for child: Node in art.get_children():
		var prop := child as Sprite2D
		if prop!=null:
			props[str(prop.name)]={"position":xy(prop.position),"offset":xy(prop.offset),"scale":xy(prop.scale),"angle":prop.rotation_degrees,"behind":prop.show_behind_parent,"texture":prop.texture.resource_path}
	return {"id":str(view.profile_id),"actor":ref_row(view.actor_ref),"clock":view.clock_time(),"walk_distance":view.walk_distance(),"animation":str(art.animation),"frame":art.frame,"page":texture.atlas.resource_path,"rect":[texture.region.position.x,texture.region.position.y,texture.region.size.x,texture.region.size.y],"position":xy(view.position),"scale":xy(art.scale),"offset":xy(art.offset),"props":props}


func index_at(starts: Array, phase: float, loop: bool) -> int:
	var t := fposmod(phase,1.0) if loop else clampf(phase,0.0,1.0)
	var idx := 0
	for i: int in starts.size():
		if t>=float(starts[i]): idx=i
	return idx


func expect_key(view: EnemyView, clip: String, index: int, facing: float) -> Dictionary:
	var id := str(view.profile_id)
	var rec: Dictionary = expected[id]
	var clips: Dictionary = rec["clips"]
	var keys: Array = clips[clip]["keys"]
	var row := sprite_row(view)
	if row.is_empty() or not require(index>=0 and index<keys.size(),"expected index range"): return row
	var key: String = keys[index]
	var wanted: Dictionary = rec["keys"][key]
	var rect: Array = wanted["rect"]
	var want := Rect2(float(rect[0]),float(rect[1]),float(rect[2]),float(rect[3]))
	var actual: Array = row["rect"]
	var observed := Rect2(float(actual[0]),float(actual[1]),float(actual[2]),float(actual[3]))
	require(row["animation"]==clip and row["frame"]==index and observed==want and row["page"]==Motion.ROOT.path_join(id).path_join(wanted["page"]),"%s %s %s exact page/rect/index actual=%s" % [id,clip,key,str(row)])
	require(vec(row["scale"])==Vector2(facing,1.0) and vec(row["offset"])==vec(rec["offset"]),"mirror once and original pivot")
	require(is_equal_approx(view.clip_length(StringName(clip)),float(clips[clip]["duration"])),"original presentation clip duration")
	var props: Dictionary = rec["props"]
	require(row["props"].size()==props.size(),"exact original prop count")
	for prop_id: String in props:
		if not require(row["props"].has(prop_id),"required attached prop "+prop_id): continue
		var gp: Dictionary = row["props"][prop_id]
		var desc: Dictionary = props[prop_id]
		var pose: Dictionary = desc["frames"][key]
		require(vec(gp["position"]).distance_to(vec(pose["position"]))<0.0001 and absf(float(gp["angle"])-float(pose["angle_deg"]))<0.001,"registered hand/rotation")
		require(vec(gp["offset"])==-vec(desc["source_grip"]) and vec(gp["scale"]).distance_to(Vector2.ONE*float(desc["native_scale"]))<0.0001 and gp["behind"]==desc["behind"] and str(gp["texture"]).ends_with("/equipment/"+prop_id+".png"),"original prop source/scale/grip/layer")
	row["expected_key"]=key
	return row


func select_phase(view: EnemyView, clip: String, phase: float) -> void:
	var art := art_of(view)
	if clip=="idle": Motion.apply(art,phase,0.0,0.0,-1.0,-1.0,-1.0,-1.0,-1.0,false)
	elif clip=="walk": Motion.apply(art,0.0,phase,1.0,-1.0,-1.0,-1.0,-1.0,-1.0,false)
	elif clip=="death": Motion.apply(art,0.0,0.0,0.0,-1.0,-1.0,-1.0,phase,-1.0,false)


func exact_cues(view: EnemyView, facing: float) -> Array:
	var art := art_of(view)
	var id := str(view.profile_id)
	var out_rows: Array = []
	# Exact selector at cue edges under competing priorities; actual view
	# playback cues are separately captured below, never authority claims.
	Motion.apply(art,0.17,0.77,1.0,-1.0,-1.0,-1.0,-1.0,-1.0,true)
	out_rows.append(expect_key(view,"attack",0,facing))
	for phase: float in [0.0,0.425,0.549999,0.55,0.775,0.999999]:
		Motion.apply(art,0.17,0.77,1.0,phase,-1.0,-1.0,-1.0,-1.0,false)
		out_rows.append(expect_key(view,"attack",1 if phase<0.55 else 2,facing))
	Motion.apply(art,0.17,0.77,1.0,0.0,0.1,-1.0,-1.0,0.5,true)
	out_rows.append(expect_key(view,"hurt",1,facing))
	Motion.apply(art,0.17,0.77,1.0,0.0,0.72,-1.0,-1.0,0.5,true)
	out_rows.append(expect_key(view,"hurt",2,facing))
	if art.sprite_frames.has_animation(&"windup"):
		for phase: float in [0.0,0.149999,0.15,0.999999]:
			Motion.apply(art,0.17,0.77,1.0,0.0,-1.0,-1.0,-1.0,phase,true)
			out_rows.append(expect_key(view,"windup",0 if phase<0.15 else 1,facing))
	if art.sprite_frames.has_animation(&"enrage"):
		for phase: float in [0.0,0.099999,0.10,0.999999]:
			Motion.apply(art,0.17,0.77,1.0,0.0,0.1,phase,-1.0,0.5,true)
			out_rows.append(expect_key(view,"enrage",0 if phase<0.10 else 1,facing))
	for phase: float in [0.0,0.099999,0.10,0.309999,0.31,0.519999,0.52,0.999999]:
		Motion.apply(art,0.17,0.77,1.0,0.0,0.1,0.5,phase,0.5,true)
		var starts: Array=expected[id]["clips"]["death"]["phase_starts"]
		out_rows.append(expect_key(view,"death",index_at(starts,phase,false),facing))
	return out_rows


func stage_snapshot(profile: String, actor_id: int, hp: int, tick: int, heading: Vector2, pos: Vector2) -> SimulationSnapshot:
	var a := Support.actor(actor_id,StringName(profile),pos,hp)
	a.facing=heading
	var actors: Array[CombatantSnapshot]=[a]
	return Support.snapshot(actors,tick)


func stage_capture(id: String) -> void:
	var bg := ColorRect.new()
	bg.color=Color("#252a35")
	bg.size=Vector2(dims)
	root.add_child(bg)
	var label := Label.new()
	label.text="STAGED R01 presentation (actual terrain + EnemyView); "+id+" "+arm
	label.position=Vector2(20,20)
	root.add_child(label)
	var boss := id in ["hollow_warden","mire_matron","quarry_colossus"]
	var area := "area_03" if id in ["quarry_colossus","shieldbearer"] else ("area_02" if id in ["mire_matron","spitter"] else "area_01")
	var row: Dictionary = expected[id]
	var comparison: Dictionary = both["candidate"][id]
	var cue_trace: Array = []
	var perf: Array = []
	for heading: Vector2 in [Vector2.RIGHT,Vector2.LEFT]:
		var side := "right" if heading.x>0 else "left"
		var arena := ArenaView.new()
		root.add_child(arena)
		arena.set_area(StringName(area))
		arena.scale=Vector2.ONE*scale_at_camera
		arena.position=Vector2(dims)/2.0
		arena.set_process(false)
		var layer := arena.enemy_layer()
		layer.set_process(false)
		layer.use_two_forms()
		layer.set_stage_wave(10)
		var pos := Vector2(0,40)
		arena.render(stage_snapshot(id,1,51,1,heading,pos))
		var v := layer.view_for(ActorRef.create(Support.GEN,1))
		if not require(v!=null and art_of(v)==null,"wave10 or boss51 painted stage"):
			arena.queue_free()
			return
		v.set_process(false)
		v.restore_current_facing(heading,1)
		await capture(side+"-painted",true,v.global_position,{"kind":"staged-painted"})
		layer.set_stage_wave(11)
		var actor_id := 1 if boss else 2
		arena.render(stage_snapshot(id,actor_id,50,2,heading,pos))
		v=layer.view_for(ActorRef.create(Support.GEN,actor_id))
		if not require(v!=null and art_of(v)!=null,"actual alternate form stage threshold"):
			arena.queue_free()
			return
		v.set_process(false)
		v.restore_current_facing(heading,2)
		await capture(side+"-threshold",true,v.global_position,{"kind":"staged-threshold"})
		var period := float(row["clips"]["idle"]["duration"])
		v.advance(period*2.0-v.clock_time()+0.000001)
		require(not v.burst_playing(),"settled presentation form")
		# Exact normalized selector samples recorded on actual mounted scene.
		# This is the actual production selector, not an independently played sprite
		# or assigned frame. Full 1x clock/stride clips separately below.
		for clip: String in ["idle","walk"]:
			var starts: Array=comparison["clips"][clip]["phase_starts"]
			var native_starts: Array=row["clips"][clip]["phase_starts"]
			for i: int in starts.size():
				var phase := float(starts[i])
				for q: float in [fposmod(phase-0.000001,1.0),phase]:
					select_phase(v,clip,q)
					expect_key(v,clip,index_at(native_starts,q,true),heading.x)
				var actual := expect_key(v,clip,index_at(native_starts,phase,true),heading.x)
				await capture("%s-%s-phase-%03d" % [side,clip,i],i==0,v.global_position,{"kind":"exact-selector","clip":clip,"index":i,"phase":phase,"observed":actual})
		cue_trace.append({"side":side,"rows":exact_cues(v,heading.x)})
		# Actual EnemyView presentation clock at 1x (no frame assignment).
		var idle_samples := roundi(period*FPS)
		v.advance(period-fposmod(v.clock_time(),period)+0.000001)
		for i: int in idle_samples:
			if i>0: v.advance(1.0/FPS)
			var phase := fposmod(v.clock_time()/period,1.0)
			var actual := expect_key(v,"idle",index_at(row["clips"]["idle"]["phase_starts"],phase,true),heading.x)
			await capture("%s-idle-play-%03d" % [side,i],false,v.global_position,{"kind":"native-idle-30hz","i":i,"phase":phase,"observed":actual})
		# Real distance-driven snapshots, not a separate SpriteFrames timer.
		# Warm one cycle from the stationary pose, then sample one full cycle
		# at 30Hz. Tracking crop translations recorded without pixel resizing.
		var cycle: float = v.rig().cycle_length
		for i: int in 60:
			pos+=heading*(cycle/FPS)
			arena.render(stage_snapshot(id,actor_id,50,3+i,heading,pos),false)
			v.restore_current_facing(heading,3+i)
			v.advance(1.0/FPS)
			if i>=30:
				var phase := fposmod(v.walk_distance()/cycle,1.0)
				var actual := expect_key(v,"walk",index_at(row["clips"]["walk"]["phase_starts"],phase,true),heading.x)
				await capture("%s-walk-play-%03d" % [side,i-30],false,v.global_position,{"kind":"native-distance-stride-30hz","i":i-30,"phase":phase,"cycle_length":cycle,"observed":actual})
		# Comparable software runner draw latency without PNG/hash work.
		for sample: int in 60:
			var started := Time.get_ticks_usec()
			v.advance(1.0/FPS)
			await process_frame
			await RenderingServer.frame_post_draw
			perf.append({"side":side,"sample":sample,"wall_us":Time.get_ticks_usec()-started})
		# Actual view cue calls plus exact immutable priority/time selector checks.
		if art_of(v).sprite_frames.has_animation(&"windup"):
			require(v.play_windup(0.6),"real staged windup")
			v.advance(0.2)
			expect_key(v,"windup",1,heading.x)
			await capture(side+"-windup",true,v.global_position,{"kind":"staged-existing-windup","observed":sprite_row(v)})
			v.release_windup()
		else: require(v.play_attack(v.actor_ref),"real staged attack")
		v.advance(0.0)
		expect_key(v,"attack",1,heading.x)
		await capture(side+"-attack",true,v.global_position,{"kind":"staged-existing-contact","observed":sprite_row(v)})
		v.advance(v.clip_length(&"attack")*0.57)
		expect_key(v,"attack",2,heading.x)
		v.play_hurt(v.actor_ref)
		v.advance(0.01)
		expect_key(v,"hurt",1,heading.x)
		await capture(side+"-hurt",false,v.global_position,{"kind":"staged-existing-hurt","observed":sprite_row(v)})
		v.advance(0.26)
		require(art_of(v).animation!=&"hurt","hurt releases on original clock")
		if id=="hollow_warden":
			v.set_enraged(true)
			v.advance(0.2)
			expect_key(v,"enrage",1,heading.x)
			await capture(side+"-enrage",false,v.global_position,{"kind":"staged-existing-enrage","observed":sprite_row(v)})
		require(v.play_death(v.actor_ref),"real staged death")
		v.advance(v.clip_length(&"death")*0.32)
		expect_key(v,"death",index_at(row["clips"]["death"]["phase_starts"],0.32,false),heading.x)
		await capture(side+"-death-transition",false,v.global_position,{"kind":"staged-death-transition","observed":sprite_row(v)})
		v.advance(v.clip_length(&"death")*0.21)
		expect_key(v,"death",row["clips"]["death"]["keys"].size()-1,heading.x)
		await capture(side+"-death-terminal",false,v.global_position,{"kind":"staged-existing-death-terminal","observed":sprite_row(v)})
		arena.queue_free()
		await process_frame
	write_json("cue-selector-trace.json",cue_trace)
	write_json("software-frame-latency.json",perf)
	bg.queue_free()
	label.queue_free()


func snap_row(snap: SimulationSnapshot) -> Array:
	var actors: Array = []
	for entry: CombatantSnapshot in snap.actors:
		var a := entry.actor
		actors.append([ref_row(a.actor), str(a.definition_id), str(a.character_id), xy(a.position), a.hp, a.max_hp, a.move_speed_units_per_second, int(entry.team), entry.radius, entry.attack_range, entry.attack_interval_ticks, entry.cooldown_ticks, ref_row(entry.target), xy(entry.facing), str(entry.elite_affix), entry.summon_due_tick, entry.mark_until, entry.charge_until, entry.refund_tick, entry.blink_tick, xy(entry.blink_from), entry.travel_tick, xy(entry.travel_from)])
	return [snap.generation, snap.tick, snap.running, actors]


func raw_trajectory(e: SimEvent) -> Dictionary:
	# Preserve the raw trajectory inputs needed to independently reproduce
	# the typed projection's trajectory gate; no projected-row decision.
	var path := e.trajectory
	var origin: Variant = path.get("origin")
	var endpoint: Variant = path.get("endpoint")
	var arrival: Variant = path.get("arrival_tick")
	var expiry: Variant = path.get("expiry_tick")
	var duration: Variant = path.get("travel_ticks_exact")
	return {"origin":xy(origin) if origin is Vector2 and origin.is_finite() else null,
		"endpoint":xy(endpoint) if endpoint is Vector2 and endpoint.is_finite() else null,
		"arrival_tick":arrival if typeof(arrival)==TYPE_INT else null,
		"expiry_tick":expiry if typeof(expiry)==TYPE_INT else null,
		"contact_policy":str(path.get("contact_policy","")),"travel_float":duration is float,
		"travel_ticks_exact":duration if duration is float and is_finite(duration) else null}


func event_row(e: SimEvent) -> Array:
	var area: Variant = null
	if e.area_shape != null:
		area = [e.area_warning_tick, e.area_impact_tick, e.area_shape.radius, e.area_shape.offsets.size()]
	return [e.attempt_id, str(e.character_id), e.event_id, e.tick, str(e.type), ref_row(e.actor), ref_row(e.other_actor), e.amount, e.applied_damage, e.killed, e.critical, xy(e.death_position), e.typed, e.action_sequence, e.impact_index, str(e.action_def_id), str(e.origin_family_id), str(e.action_category), str(e.delivery_kind), e.start_tick, e.release_tick, e.end_tick, e.planned_impact_ticks, str(e.miss_reason), e.mastery_secondary, e.rampage_extensions, e.frenzy_fork, e.projectile_continues, area, e.area_pulse_index, e.area_detached, e.area_follows_caster, raw_trajectory(e) if e.type==SimEvent.PROJECTILE_RELEASED else {}]


func cue_state(view: EnemyView) -> Dictionary:
	# Observational proof only: read real presentation timers; never assign one.
	var art := art_of(view)
	return {"attack_t":float(view.get("_attack_t")),"windup_t":float(view.get("_windup_t")),
		"hurt_t":float(view.get("_hurt_t")),"masked":bool(view.get("_r01_contact_masked")),
		"died":view.is_dying(),"has_windup":view.has_windup(),"clock":view.clock_time(),
		"animation":str(art.animation) if art!=null else "painted",
		"frame":art.frame if art!=null else -1}


func actor_key(ref: ActorRef) -> String:
	return "%d:%d" % [ref.generation,ref.actor_id]


func action_records(result: StepResult, projected: Array[Dictionary], actor: ActorRef) -> Array:
	var records: Array = []
	for row: Dictionary in projected:
		var kind: StringName = row.get("type", &"")
		if kind not in [SimEvent.ACTION_STARTED,SimEvent.ACTION_CANCELLED,SimEvent.ATTACK_HIT,SimEvent.PROJECTILE_RELEASED]:
			continue
		if row.get("generation",-1)!=actor.generation or row.get("actor_id",-1)!=actor.actor_id or row.get("tick",-1)!=result.tick:
			continue
		for e: SimEvent in result.events:
			if e.actor==null or not e.actor.equals(actor) or e.tick!=result.tick or e.event_id!=row.get("event_id",-1) or e.type!=kind:
				continue
			# Preserve every exact projected action event, including those unable
			# to own a cue (arrivals, secondaries, pulses, ignored/reset frames).
			var identity_ok: bool = e.typed and row.get("typed",false) and e.action_sequence>0 and int(row.get("action_instance_id",-1))==e.action_sequence and str(row.get("action_def_id",""))==str(e.action_def_id)
			records.append({"actor":ref_row(actor),"event_id":e.event_id,"kind":str(kind),"processed_tick":result.tick,"event_tick":e.tick,
				"action_sequence":e.action_sequence,"action_def_id":str(e.action_def_id),"action_category":str(e.action_category),"delivery_kind":str(e.delivery_kind),
				"target":ref_row(e.other_actor),"start_tick":e.start_tick,"release_tick":e.release_tick,"end_tick":e.end_tick,
				"impact_index":e.impact_index,"projected_impact_index":int(row.get("impact_index",-1)),"projected_action_instance_id":int(row.get("action_instance_id",-1)),
				"projected_action_def_id":str(row.get("action_def_id","")),"projected_delivery_kind":str(row.get("delivery_kind","")),
				"applied_damage":e.applied_damage,"projected_applied_damage":int(row.get("applied_damage",0)),
				"typed":e.typed,"projected_typed":bool(row.get("typed",false)),"identity_ok":identity_ok,"burn":row.get("burn_pulse",false) or e.delivery_kind==StatusDef.BURN,
				"mastery_secondary":e.mastery_secondary or row.get("mastery_secondary",false),"area_pulse_index":e.area_pulse_index,
				"projected_area_pulse_index":int(row.get("area_pulse_index",-1)),"frenzy_fork":e.frenzy_fork,"projectile_continues":e.projectile_continues,
				"row_index":projected.find(row)})
			break
	return records


func same_action(a: Dictionary,b: Dictionary) -> bool:
	return a.get("actor")==b.get("actor") and a.get("action_sequence")==b.get("action_sequence") and a.get("action_def_id")==b.get("action_def_id") and a.get("delivery_kind")==b.get("delivery_kind") and a.get("start_tick")==b.get("start_tick") and a.get("release_tick")==b.get("release_tick") and a.get("end_tick")==b.get("end_tick")


func busy(state: Dictionary) -> bool:
	return float(state["attack_t"])>=0.0 or float(state["windup_t"])>=0.0


func unmasked(state: Dictionary) -> bool:
	# The mask flag is meaningful only during an active attack; an expired
	# previous swing can leave a stale flag. New cue release resets it.
	return not state["died"] and float(state["hurt_t"])<=0.0 and (float(state["attack_t"])<0.0 or not state["masked"])


func actual_current_action(scope: Dictionary, actor: ActorRef, tick: int) -> Dictionary:
	if scope.get("status")!=&"ok" or int(scope.get("generation",-1))!=actor.generation or int(scope.get("resolved_tick",-1))!=tick:
		return {}
	var matches: Array = []
	for row: Dictionary in scope.get("actions",[]):
		if int(row.get("actor_id",-1))==actor.actor_id:
			matches.append({"actor":ref_row(actor),"action_sequence":int(row.get("sequence",-1)),
				"action_instance_id":int(row.get("action_instance_id",-1)),"action_def_id":str(row.get("action_def_id","")),
				"delivery_kind":str(row.get("delivery_kind","")),"start_tick":int(row.get("start_tick",-1)),
				"release_tick":int(row.get("release_tick",-1)),"end_tick":int(row.get("end_tick",-1)),
				"phase":str(row.get("phase","")),"next_release_tick":int(row.get("next_release_tick",-1)),
				"impact_index":int(row.get("impact_index",-1)),"tick":tick})
	return matches[0] if matches.size()==1 else {}


func scope_owns(current: Dictionary, event: Dictionary, phase: String) -> bool:
	return not current.is_empty() and same_action(current,event) and int(current.get("action_instance_id",-1))==int(event.get("action_sequence",-2)) and current.get("phase")==phase


func track_cue(result: StepResult, records: Array, owner: Dictionary, current: Dictionary,
		pre: Dictionary, applied: Dictionary, advanced: Dictionary,
		view: EnemyView, hp: int, max_hp: int, alternate: bool) -> Dictionary:
	var starts: Array = []
	var cancels: Array = []
	var releases: Array = []
	for r: Dictionary in records:
		match r["kind"]:
			"action_started": starts.append(r)
			"action_cancelled": cancels.append(r)
			"attack_hit","projectile_released": releases.append(r)
	var previous := owner.duplicate(true)
	if starts.size()==1:
		var started: Dictionary = starts[0]
		var overlap: bool = busy(pre) or (not previous.is_empty() and not previous.get("consumed",false) and int(previous["start"]["end_tick"])>result.tick)
		owner={"start":started.duplicate(true),"start_pre":pre.duplicate(true),"start_applied":applied.duplicate(true),
			"start_current":current.duplicate(true),"overlap":overlap,"cancelled":false,"consumed":false,"natural":{},"ambiguous":not started["identity_ok"] or not (scope_owns(current,started,"windup") or scope_owns(current,started,"recovery"))}
	elif starts.size()>1:
		owner={}
	for cancel: Dictionary in cancels:
		if not owner.is_empty() and same_action(owner["start"],cancel):
			owner["cancelled"]=true
	# Natural timer release may occur on the presentation advance immediately
	# before the committed action's release tick. It is owned only by a tracked
	# unambiguous start, with a measured winding->attack transition and no row
	# able to start/release/cancel another action on that actor this tick.
	var natural: Dictionary = {}
	if not owner.is_empty() and records.is_empty() and not owner["overlap"] and not owner["cancelled"] and not owner["consumed"] and not owner["ambiguous"] and result.tick==int(owner["start"]["release_tick"])-1 and scope_owns(current,owner["start"],"windup") and current["next_release_tick"]==owner["start"]["release_tick"]:
		if float(applied["windup_t"])>=0.0 and float(applied["attack_t"])<0.0 and float(advanced["windup_t"])<0.0 and float(advanced["attack_t"])>=0.0 and float(advanced["attack_t"])<Motion.CONTACT_END:
			natural={"tick":result.tick,"start":owner["start"].duplicate(true),"current":current.duplicate(true),"before":applied.duplicate(true),"after":advanced.duplicate(true),"no_competing_rows":true}
			owner["natural"]=natural
	var observations: Array = []
	for r: Dictionary in releases:
		var reason := ""
		var ownership := ""
		var owned: bool = not owner.is_empty() and same_action(owner["start"],r)
		var source_owner := owner.duplicate(true)
		# No first-match shortcut: every projected release retained, with precise
		# why if it was actually ignored, already consumed, or ambiguous.
		if not alternate or hp<=0: reason="not_live_alternate_form"
		elif not owned: reason="no_matching_tracked_action_started"
		elif not r["identity_ok"] or r["projected_delivery_kind"]!=r["delivery_kind"]: reason="projection_identity_mismatch"
		elif owner["overlap"] or owner["ambiguous"] or owner["cancelled"] or owner["consumed"]: reason="overlap_cancelled_ambiguous_or_already_consumed"
		elif starts.size()>1 or not cancels.is_empty() or releases.size()!=1: reason="competing_same_actor_events_this_tick"
		elif r["burn"] or r["mastery_secondary"] or r["frenzy_fork"] or r["projectile_continues"] or int(r["impact_index"])>0 or int(r["projected_impact_index"])>0 or int(r["area_pulse_index"])>=0 or int(r["projected_area_pulse_index"])>=0: reason="burn_secondary_pulse_or_followup"
		elif r["kind"]=="attack_hit" and (r["delivery_kind"]=="projectile" or int(r["applied_damage"])<=0 or int(r["projected_applied_damage"])<=0): reason="projectile_arrival_or_no_damage_feedback"
		elif r["kind"]=="projectile_released" and r["delivery_kind"]!="projectile": reason="invalid_projectile_release"
		elif int(r["release_tick"])!=result.tick: reason="not_first_authored_release_tick"
		elif not scope_owns(current,r,"recovery"): reason="current_domain_action_not_matching_release"
		elif not unmasked(pre) or not unmasked(applied) or not unmasked(advanced): reason="hurt_masked_or_dead"
		elif advanced["animation"]!="attack" or advanced["frame"]!=1: reason="not_visible_contact"
		else:
			# For same-tick/no-windup first melee/instant feedback, actual view
			# must go from idle to reset attack=0; no prior swing can qualify.
			if not busy(pre) and r["kind"]=="attack_hit" and float(applied["windup_t"])<0.0 and is_zero_approx(float(applied["attack_t"])):
				ownership="event_started_attack"
			# Exact tracked windup is released by the committed row; _STRIKE_AT
			# is the existing 0.14 presentation phase.
			elif float(pre["windup_t"])>=0.0 and float(pre["attack_t"])<0.0 and float(applied["windup_t"])<0.0 and is_equal_approx(float(applied["attack_t"]),0.14):
				ownership="event_released_owned_windup"
			# Actual previous advance released THIS tracked action's timer;
			# feedback correctly doesn't restart it; prove same action identity.
			elif not owner["natural"].is_empty() and owner["natural"]["tick"]==result.tick-1 and same_action(owner["natural"]["start"],r) and unmasked(owner["natural"]["before"]) and unmasked(owner["natural"]["after"]) and float(pre["windup_t"])<0.0 and is_equal_approx(float(pre["attack_t"]),float(owner["natural"]["after"]["attack_t"])) and is_equal_approx(float(applied["attack_t"]),float(pre["attack_t"])):
				ownership="owned_natural_timer_release"
			else:
				reason="no_measured_causal_cue_transition"
		if owned and int(r["release_tick"])==result.tick:
			owner["consumed"]=true
		var observed: Dictionary = sprite_row(view) if alternate else {}
		observations.append({"event":r,"owner":source_owner,"current":current.duplicate(true),"pre":pre.duplicate(true),"applied":applied.duplicate(true),"advanced":advanced.duplicate(true),
			"qualifying":reason.is_empty() and not ownership.is_empty(),"ownership":ownership,"reason":reason,"observed":observed,"hp":hp,"max_hp":max_hp,
			"records":records.duplicate(true)})
	return {"owner":owner,"observations":observations,"natural":natural,"records":records}


func legal_route(quarry: bool) -> void:
	var area: StringName = &"area_03" if quarry else &"area_01"
	var wave := 21 if quarry else 11
	var profile: StringName = &"quarry_colossus" if quarry else &"grunt"
	# Same legal seeded area rig as existing V101_LOOP_AREA_VIEW tests.
	# No state overrides, artificial HP changes, injected actor/damage or rewards.
	var spread_raw: Variant = JSON.parse_string(OS.get_environment("VOID_R01_SPREAD"))
	var seed := int(OS.get_environment("VOID_R01_SEED"))
	if not require(spread_raw is Dictionary and seed>0,"legal fixture explicitly pinned"):
		return
	var spread: Dictionary = {}
	var sum := 0
	for key: String in spread_raw:
		var val := int(spread_raw[key])
		if not require(key in ["str","agi","vit","int"] and val>=0 and val<=100,"legal earned stat spread"): return
		sum+=val
		spread[StringName(key)]=val
	if not require(sum==100,"exact 100 percent legal stat distribution"): return
	var rig := Rig.new(area, 29 if quarry else 10, spread, seed, wave)
	if not require(rig.errors.is_empty(), "valid rewarded area fixture " + str(rig.errors)):
		rig.dispose()
		return
	var arena := ArenaView.new()
	root.add_child(arena)
	arena.set_area(area)
	arena.scale = Vector2.ONE * scale_at_camera
	arena.position = Vector2(dims) / 2.0
	arena.set_process(false)
	arena.enemy_layer().set_process(false)
	arena.enemy_layer().use_two_forms()
	var projection := CombatVisualProjection.new()
	var trace := FileAccess.open(out.path_join("route-ticks.jsonl"), FileAccess.WRITE)
	var pictures := {}
	var event_observations: Array = []
	var action_owners: Dictionary = {}
	var known_targets: Dictionary = {}
	var action_trace := FileAccess.open(out.path_join("route-action-track.jsonl"),FileAccess.WRITE)
	var contact_start := -1
	var contact_witness := {}
	var contact_samples: Array = []
	var boss_started_painted := false
	var seen_form := false
	var seen_contact := false
	var completed := false
	for i: int in REPLAY_TICK_LIMIT:
		var result := rig.session.step()
		var snap := rig.session.host().snapshot(true)
		if not require(result != null and result.ran and result.tick == i and snap.tick == i + 1, "authoritative step processed tick N, snapshot N+1"):
			break
		var pending_shots: Array[String] = []
		arena.enemy_layer().set_stage_wave(rig.director.run.wave)
		arena.render(snap, true)
		var rows := projection.prepare(result, false, snap)
		# Actual restore-only scheduler projection, read without mutation after
		# committed tick. Require its action ownership at qualifying release.
		var current_scope := rig.session.host().snapshot_visual_state()
		var before_states: Dictionary = {}
		var post_states: Dictionary = {}
		for entry: CombatantSnapshot in snap.actors:
			if entry.actor.definition_id!=profile or entry.team!=Combatant.Team.ENEMY:
				continue
			known_targets[actor_key(entry.actor.actor)]=ref_row(entry.actor.actor)
			var target := arena.enemy_layer().view_for(entry.actor.actor)
			if target!=null:
				target.set_process(false)
				before_states[actor_key(entry.actor.actor)]=cue_state(target)
		arena.apply_typed_combat_events(rows)
		for entry: CombatantSnapshot in snap.actors:
			if entry.actor.definition_id!=profile or entry.team!=Combatant.Team.ENEMY:
				continue
			var target := arena.enemy_layer().view_for(entry.actor.actor)
			if target!=null:
				post_states[actor_key(entry.actor.actor)]=cue_state(target)
		arena.present_frame(1.0)
		var processed_targets: Dictionary = {}
		for entry: CombatantSnapshot in snap.actors:
			if entry.team != Combatant.Team.ENEMY:
				continue
			var view := arena.enemy_layer().view_for(entry.actor.actor)
			if view == null:
				continue
			view.set_process(false)
			view.advance(CombatConstants.DT)
			if entry.actor.definition_id != profile:
				continue
			var sprite := art_of(view)
			var key := actor_key(entry.actor.actor)
			processed_targets[key]=true
			if not require(before_states.has(key) and post_states.has(key),"target view observed before/after actual feedback"):
				break
			var records := action_records(result,rows,entry.actor.actor)
			var current := actual_current_action(current_scope,entry.actor.actor,result.tick)
			var tracked := track_cue(result,records,action_owners.get(key,{}),current,before_states[key],post_states[key],cue_state(view),view,entry.actor.hp,entry.actor.max_hp,sprite!=null)
			action_owners[key]=tracked["owner"]
			if not records.is_empty() or not tracked["natural"].is_empty():
				action_trace.store_line(JSON.stringify({"tick":result.tick,"actor":ref_row(entry.actor.actor),"records":records,"current":current,"natural":tracked["natural"],"pre":before_states[key],"applied":post_states[key],"advanced":cue_state(view)}, "", true, true))
			event_observations.append_array(tracked["observations"])
			if quarry and entry.actor.hp * 2 > entry.actor.max_hp:
				boss_started_painted = true
				require(sprite == null, "boss not transformed above 50%")
				if not pictures.has("painted"):
					pictures["painted"] = snap.tick
					pending_shots.append("route-painted.png")
			elif entry.actor.hp > 0 and (not quarry or entry.actor.hp * 2 <= entry.actor.max_hp):
				require(sprite != null and sprite.sprite_frames.get_frame_count(&"idle") == expected[str(profile)]["clips"]["idle"]["keys"].size(), "natural correct form")
				if sprite != null:
					seen_form = true
					if not pictures.has("motion"):
						pictures["motion"] = snap.tick
						pending_shots.append("route-motion.png")
					for observation: Dictionary in tracked["observations"]:
						if not observation["qualifying"]:
							continue
						var observed: Dictionary = observation["observed"]
						expect_key(view,"attack",1,float(observed["scale"][0]))
						seen_contact = true
						if not pictures.has("contact"):
							pictures["contact"] = snap.tick
							contact_start = snap.tick
							contact_witness = observation["event"].duplicate(true)
							contact_witness["snapshot_tick"] = snap.tick
							contact_witness["profile"] = str(profile)
							contact_witness["ownership"] = observation["ownership"]
							pending_shots.append("route-contact.png")
		# A lethal same-tick removal can project an incoming/outgoing action
		# even though no live target view remains. Retain exact ignored target
		# actor events too, never turn an absent view into a cue witness.
		for key: String in known_targets:
			if processed_targets.has(key):
				continue
			var ident: Array=known_targets[key]
			if int(ident[0])!=result.generation:
				continue
			var vanished := ActorRef.create(int(ident[0]),int(ident[1]))
			var ignored := action_records(result,rows,vanished)
			if ignored.is_empty():
				continue
			var current := actual_current_action(current_scope,vanished,result.tick)
			action_trace.store_line(JSON.stringify({"tick":result.tick,"actor":ident,"records":ignored,"current":current,"natural":{},"pre":{},"applied":{},"advanced":{}}, "", true, true))
			for r: Dictionary in ignored:
				if r["kind"] not in ["attack_hit","projectile_released"]:
					continue
				event_observations.append({"event":r,"owner":{},"current":current,"pre":{},"applied":{},"advanced":{},"qualifying":false,"ownership":"","reason":"actor_not_live_in_current_snapshot","observed":{},"hp":0,"max_hp":0,"records":ignored})
			action_owners.erase(key)
		# Capture after all observed enemies advanced this exact tick. The
		# clip samples every second committed tick (=30 samples/s at 1x).
		for name: String in pending_shots:
			if not is_screen: await shot(name)
		if contact_start >= 0 and snap.tick - contact_start < 60 and (snap.tick - contact_start) % 2 == 0:
			var target_views: Array = []
			for e: CombatantSnapshot in snap.actors:
				if e.actor.definition_id == profile:
					var target_view := arena.enemy_layer().view_for(e.actor.actor)
					if target_view != null and art_of(target_view) != null:
						target_views.append(sprite_row(target_view))
			contact_samples.append({"tick": snap.tick, "views": target_views})
			if not is_screen: await shot("route-clip-%03d.png" % (contact_samples.size() - 1))
		trace.store_line(JSON.stringify([result.tick, snap_row(snap), result.events.map(event_row), rig.director.run.wave, int(rig.director.run.phase), result.ran, result.attempt_id, str(result.character_id)], "", true, true))
		if i % 30 == 29:
			await process_frame
			await RenderingServer.frame_post_draw
		if (rig.director.run.wave > wave or (rig.director.run.wave == wave and rig.director.run.phase == ConquestRun.Phase.INTERMISSION)):
			completed = true
			break
		if rig.director.is_failed() or not rig.errors.is_empty() or failed:
			break
	trace.close()
	action_trace.close()
	var route_ok := seen_form and seen_contact and contact_samples.size() >= 8 and completed and (not quarry or boss_started_painted)
	# Only a clean legal fixture that fails to expose/complete the required
	# route may advance the screening matrix. All actual harness/rig/reward
	# errors retain the unexpected failure status (exit 3 or engine error).
	require(rig.errors.is_empty(),"legal route rig errors " + str(rig.errors))
	require(rig.duplicate_rewards == 0 and (not completed or rig.rewards.size() > 0),"actual reward receipts, no double claims")
	if is_screen and not failed and not route_ok:
		screen_fixture_miss=true
	else:
		require(route_ok,"legal route form/contact/completion proof")
		require(rig.rewards.size() > 0,"actual reward receipts")
	var selected := {}
	var row := rig.runtime.selected_row()
	for field: String in ["character_id", "class_id", "rank_id", "level", "exp", "wallet", "world_progress", "reward_claim_ids", "attribute_allocations", "earned_attribute_points", "unspent_attribute_points", "equipment", "inventory", "collection", "skill_points", "learned_skills", "skill_loadout"]:
		if row.has(field): selected[field] = row[field]
	write_json("route-final.json", {"selected": selected, "item_instances": rig.runtime.snapshot().get("item_instances", {}), "rewards": rig.rewards, "kills": rig.kills, "wave_clears": rig.wave_clear_ticks, "completed": completed, "tick": rig.session.host().tick(), "duplicate_rewards": rig.duplicate_rewards})
	write_json("route-contact-samples.json", contact_samples)
	write_json("route-events-observed.json",event_observations)
	write_json("route-visual.json", {"profile": str(profile), "pictures": pictures, "seen_form": seen_form, "seen_contact": seen_contact, "contact_witness": contact_witness, "painted_above_half": boss_started_painted, "start_wave": wave, "seed":seed,"spread":spread_raw,"fixture": "rewarded AreaRig natural combat at legal seeded wave; not a new-player full route"})
	rig.dispose()
	arena.queue_free()
	await process_frame
