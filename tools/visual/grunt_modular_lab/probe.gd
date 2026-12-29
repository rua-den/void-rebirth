extends SceneTree
## REVIEW ONLY. Native A/B of the existing stock vector painter versus the
## existing opt-in stock part atlas, plus exact supplied candidate D (lab only).
const Mounted := preload("res://tools/visual/grunt_modular_lab/r01_mounted_body.gd")
const Atlas := preload("res://game/presentation/enemies/rig/grunt_part_atlas.gd")
const Motion := preload("res://game/presentation/review/r01/r01_motion.gd")
const ActorScene := preload("res://game/presentation/enemies/scenes/grunt.tscn")
const R01_PROP := preload("res://assets/review/r01/motion/equipment/grunt-cleaver.png")
const PROP_GRIP := Vector2(110,166)
const PROP_ANGLE := 108.0 # fixed visual registration: source axis -18 degrees to stock +Y
const RATE := 30
const DURATION := 4.5
const ZOOMS := [2.2, 1.0, 0.72]
const STAGES := [[0.0,"IDLE"],[0.5,"WALK"],[2.0,"ATTACK"],[2.8,"HURT"],[3.5,"DEATH"]]
var out := ""
var use_atlas := false
var partial_prop := false
var full_candidate := false
var bodies: Array[Mounted] = []
var mounted_trace: Array = []
var bar_oracle: LabBars
var prop_scale := 0.0
var props: Array[Sprite2D] = []
var actors: Array[EnemyView] = []
var origins: Array[Vector2] = []
var stage: Node2D
var phase_label: Label
var failed := false

## Lab-only nominal health bar at the actual stock local anchor, scaled with
## the displayed rig. Mirrors published stock colors/size; not an arena HUD.
class LabBars extends Node2D:
	var views: Array[EnemyView] = []
	func _draw() -> void:
		for a: EnemyView in views:
			if a.is_dying():
				continue
			var zoom: float=a.scale.x
			var hp:=a.to_global(a.hp_bar_local_anchor())
			var w:=a.bar_width()*zoom
			var h:=EnemyLayer.BAR_HEIGHT*zoom
			var r:=Rect2(hp-Vector2(w*0.5,h),Vector2(w,h))
			draw_rect(r.grow(1.5*zoom),VoidTokens.OUTLINE)
			draw_rect(r,Color(0.09,0.07,0.13,0.95))
			if a.hp_fraction>0.0:
				draw_rect(Rect2(r.position,Vector2(w*a.hp_fraction,h)),VoidTokens.HP_GOOD if a.hp_fraction>0.5 else VoidTokens.HP_LOW)

func _initialize() -> void:
	call_deferred("run")

func need(ok: bool, message: String) -> bool:
	if not ok:
		failed = true
		push_error("MODULAR_GRUNT_FAIL " + message)
	return ok

func dump(name: String, payload: Variant) -> void:
	var f := FileAccess.open(out.path_join(name), FileAccess.WRITE)
	if need(f != null, "write " + name):
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()

func xy(v: Vector2) -> Array:
	return [v.x, v.y]

func xf(t: Transform2D) -> Array:
	return xy(t.x) + xy(t.y) + xy(t.origin)

func label(title: String, at: Vector2, font_size: int = 18) -> Label:
	var item := Label.new()
	item.text = title
	item.position = at
	item.add_theme_font_size_override("font_size", font_size)
	stage.add_child(item)
	return item

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Usage: -- output [verify|clip|bench] [--grunt-part-atlas] [--slow]")
		quit(2)
		return
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	use_atlas = args.has("--grunt-part-atlas")
	partial_prop = args.has("--r01-prop-only")
	full_candidate = args.has("--r01-clarity") or args.has("--r01-mounted") or args.has("--require-r01")
	if not need(int(use_atlas)+int(partial_prop)+int(full_candidate)<=1, "choose exactly one comparison renderer"):
		quit(2)
		return
	if full_candidate and not Mounted.load_candidate():
		print("MODULAR_GRUNT_HOLD: ",Mounted._error,"; no stock fallback")
		quit(4)
		return
	need(Atlas.try_load() == use_atlas, "opt-in not actually applied")
	if partial_prop:
		var img := R01_PROP.get_image()
		var max_radius := 0.0
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x,y).a >= 0.5:
					max_radius = maxf(max_radius,Vector2(x,y).distance_to(PROP_GRIP))
		need(max_radius > 0.0, "existing prop has no opaque art")
		prop_scale = 28.0/maxf(max_radius,1.0)
		dump("partial-prop.json",{"source":"res://assets/review/r01/motion/equipment/grunt-cleaver.png",
			"grip":xy(PROP_GRIP),"maximum_opaque_radius_source":max_radius,"uniform_scale":prop_scale,
			"fixed_rotation_deg":PROP_ANGLE,"status":"actual existing R01 prop on stock body ONLY; no full R01 conversion"})
	inspect_atlas()
	stage = Node2D.new()
	root.add_child(stage)
	if args[1] != "verify" and not need(DisplayServer.get_name() != "headless", "render/capture requires native display"):
		quit(2)
		return
	RenderingServer.set_default_clear_color(Color("#17151f"))
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var mode: String = args[1]
	if mode == "bench":
		await benchmark()
	elif mode == "clip" or mode == "verify":
		await sequence(4 if args.has("--slow") else 1, mode == "clip")
	else:
		need(false, "unknown lab mode")
	print("MODULAR_GRUNT_RESULT ", "FAIL" if failed else "PASS", " atlas=", use_atlas, " mode=", mode)
	quit(2 if failed else 0)

func inspect_atlas() -> void:
	var manifest: Atlas.Manifest = load(Atlas.ROOT + "manifest.tres")
	var texture := load(Atlas.ROOT + "grunt_parts.png") as Texture2D
	if not need(manifest != null and texture != null, "stock atlas unavailable"):
		return
	var authored := ActorScene.instantiate() as EnemyRig
	var expected := {}
	var part_count := 0
	var part_specs := []
	for part: EnemyPart in authored.parts():
		var path := String(authored.get_path_to(part))
		var parent := String(authored.get_path_to(part.get_parent()))
		var info := {"path":path,"parent":parent,"shape":int(part.shape),"local_transform":xf(part.transform),
			"world_rest_transform":xf(authored.rig_transform(part)),"tree_index":part.get_index(),
			"behind_parent":part.show_behind_parent,"in_silhouette":part.in_silhouette,
			"bounds":Array(part.bounds_points()).map(xy), "length":part.length}
		part_specs.append(info)
		if part.shape == EnemyPart.Shape.NONE or not part.visible or part.enrage_only:
			continue
		part_count += 1
		var sides := [-1,1] if part.shape == EnemyPart.Shape.LIMB and part.rim.a > 0.0 else [0]
		for tone: float in EnemyView._TONES:
			for hue: float in EnemyView._HUES:
				for side: int in sides:
					var key := Atlas.key(path, tone, hue, side)
					expected[key] = true
					if not need(manifest.parts.has(key), "missing entry " + key):
						continue
					var a: Array = manifest.parts[key]
					need(a.size() == 8, "registration format " + key)
					if a.size() != 8:
						continue
					var rect := Rect2(a[0],a[1],a[2],a[3])
					need(Rect2(Vector2.ZERO, Vector2(texture.get_size())).encloses(rect), "atlas region bounds " + key)
					need(rect.size == Vector2(a[6],a[7]) * manifest.bake_scale, "uniform scale " + key)
	need(expected.size() == manifest.parts.size(), "unexpected baked entries")
	need(Vector2i(texture.get_size()) == manifest.atlas_size, "atlas dimension")
	dump("registration-stock.json", {"status":"stock control only", "scene":manifest.source_scene,
		"texture":manifest.atlas_size, "scale":manifest.bake_scale, "entries":expected.size(),
		"drawable_parts":part_count, "cycle_length":authored.cycle_length, "duty":authored.duty,
		"lift":authored.lift, "feet":authored.foot_nodes, "parts":part_specs})
	authored.free()

func clear_actors() -> void:
	for actor: EnemyView in actors:
		stage.remove_child(actor)
		actor.queue_free()
	actors.clear()
	origins.clear()
	props.clear()
	bodies.clear()

func make_actor(id: int, point: Vector2, zoom: float, face: float) -> void:
	var actor := EnemyView.new()
	stage.add_child(actor)
	actor.configure(ActorRef.create(1,id), &"grunt", Motion.Mode.STOCK)
	actor.set_process(false)
	actor.scale = Vector2.ONE * zoom
	actor._show(point)
	actor.facing = face
	actor.advance(0.0)
	need(actor.rig().visible and not is_instance_valid(actor.get("_r01")), "stock rig not sole art")
	actors.append(actor)
	origins.append(point)
	if partial_prop:
		var socket := actor.rig().find_child("Cleaver",true,false) as Node2D
		for child: String in ["Handle","Blade","Edge"]:
			(socket.get_node(child) as Node2D).hide()
		var spr := Sprite2D.new()
		spr.name = "ExistingR01PropLabOnly"
		spr.texture = R01_PROP
		spr.centered = false
		spr.offset = -PROP_GRIP
		spr.scale = Vector2.ONE * prop_scale
		spr.rotation_degrees = PROP_ANGLE
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		socket.add_child(spr)
		props.append(spr)
	if full_candidate:
		var body:=Mounted.new()
		if not need(body.bind(actor),"candidate atomic bind "+Mounted._error):
			body.free()
			return
		bodies.append(body)

func poses(time_sec: float, dt: float, tick: int, event_scale: int, trace: Array) -> void:
	var attack_tick := 60 * event_scale
	var hurt_tick := 84 * event_scale
	var death_tick := 105 * event_scale
	for k in actors.size():
		var actor := actors[k]
		var face := 1.0 if k % 2 == 0 else -1.0
		var distance := clampf(time_sec - 0.5, 0.0, 1.5) * 30.0
		var p := origins[k] + Vector2(face * distance, 0.0)
		var hp := 100 if tick < hurt_tick else (70 if tick < death_tick else 0)
		var snap := ActorSnapshot.create(actor.actor_ref, &"grunt", &"", p, hp, 100, 30.0)
		var copy := snap.duplicate_snapshot()
		need(actor.observe_snapshot(snap, 1, tick), "snapshot rejected")
		need(snap.equals(copy), "presentation mutated snapshot")
		if not actor.is_dying():
			need(actor.position == snap.position, "display moved authoritative origin")
		if tick == attack_tick:
			need(actor.play_attack(actor.actor_ref), "attack event")
		if tick == hurt_tick:
			need(actor.play_hurt(actor.actor_ref), "hurt event")
		if tick == death_tick:
			need(actor.play_death(actor.actor_ref), "death event")
		actor.advance(dt)
		var rig := actor.rig()
		if full_candidate:
			if not need(bodies.size()==actors.size(),"candidate mount incomplete"):
				return
			var body: Mounted=bodies[k]
			body.sync_pose()
			var probe:=body.inspect_pose()
			need(probe.parts==17 and probe.stock_hidden,"all candidate components, no stock art")
			need(probe.anchor_error<0.001,"candidate joint drift")
			need(is_equal_approx(probe.flash,rig.flash) and is_equal_approx(probe.alpha,actor.modulate.a),"candidate flash/death alpha changed")
			mounted_trace.append([tick,k,probe])
		var joints: Array = []
		for part: EnemyPart in rig.parts():
			joints.append([String(rig.get_path_to(part)),xf(part.global_transform),part.visible,part._lit_side])
		var cleaver := rig.find_child("Cleaver",true,false) as Node2D
		if partial_prop:
			var spr := props[k]
			need(spr.global_position.is_equal_approx(cleaver.global_position), "prop grip drift")
			need(spr.offset == -PROP_GRIP, "prop source grip drift")
			need(is_equal_approx(spr.rotation_degrees, PROP_ANGLE), "per-frame prop rotation changed")
		var flags: Array = []
		for leg in actor.foot_positions().size():
			flags.append(actor.foot_is_planted(leg))
		trace.append([tick,k,xy(actor.position),actor.facing,actor.hp_fraction,xy(actor.hp_bar_anchor()),
			Array(actor.foot_positions()).map(xy),flags,xf(cleaver.global_transform),actor.walk_distance(),
			actor.clock_time(),actor.is_attacking(),actor.hurt_amount(),actor.is_dying(),rig.flash,rig.modulate.a,joints])

func sequence(slow: int, capture: bool) -> void:
	var native := OS.get_cmdline_user_args().has("--r01-1080")
	var client := Vector2i(1920,1080) if native else Vector2i(1280,720)
	var zooms := [2.2,1.0,0.664601743221283] if native else ZOOMS
	if capture:
		need(Vector2i(root.get_visible_rect().size) == Vector2i(1920,1080), "logical design canvas changed")
		need(DisplayServer.window_get_size() == client, "unexpected client dimensions")
		label("GRUNT MODULAR LAB  |  " + ("E CLARITY" if OS.get_cmdline_user_args().has("--r01-clarity") else "R01 SUPPLIED CUTOUTS — REVIEW ONLY" if full_candidate else ("STOCK + EXISTING R01 PROP ONLY" if partial_prop else ("STOCK BAKED ATLAS" if use_atlas else "STOCK VECTOR"))),Vector2(54,36),26)
		label("Matching stock snapshots, rig, events and nominal HP anchors.",Vector2(54,80),20)
		label("FACING RIGHT",Vector2(530,133),22)
		label("FACING LEFT",Vector2(1250,133),22)
		phase_label = label("",Vector2(54,1013),20)
	for row in ZOOMS.size():
		var baseline := 405.0 + float(row)*270.0
		if capture:
			label(["CLOSE 2.2x","WORLD 1.0x","GAME 0.6646x" if native else "GAME FIT 0.72x"][row], Vector2(54,baseline-55),20)
			var line := Line2D.new()
			line.points = PackedVector2Array([Vector2(305,baseline),Vector2(1705,baseline)])
			line.width = 1.0
			line.default_color = Color("#585263")
			stage.add_child(line)
		make_actor(5, Vector2(630,baseline), zooms[row], 1.0)
		make_actor(6, Vector2(1290,baseline), zooms[row], -1.0)
	# Upper pair ids differ by facing/tone; the 16-tone coverage is in atlas inspection.
	if capture:
		bar_oracle=LabBars.new()
		bar_oracle.views=actors
		stage.add_child(bar_oracle)
	var trace: Array = []
	var n := int(DURATION*RATE*slow)
	for i in n:
		var t := float(i) / (RATE*slow)
		poses(t, 1.0/(RATE*slow), i, slow, trace)
		if capture:
			var phase: String = "IDLE"
			for row: Array in STAGES:
				if t >= float(row[0]):
					phase = row[1]
			phase_label.text = "%s   %.2f s   %s playback" % [phase,t,"0.25x" if slow==4 else "1x"]
			bar_oracle.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			if full_candidate:
				for body: Mounted in bodies:
					need(body._draw_count==17,"actual candidate region draw count")
			var image := root.get_texture().get_image()
			if not need(image.get_size() == client, "actual framebuffer dimensions"):
				return
			if not need(image.save_png(out.path_join("%05d.png" % i)) == OK, "frame capture"):
				return
	dump("trace.json", trace)
	if full_candidate:
		dump("mounted-trace.json",mounted_trace)
	print("MODULAR_GRUNT_SEQUENCE ", "frames=",n," actors=",actors.size()," samples=",trace.size())
	clear_actors()

func benchmark() -> void:
	label("GRUNT STOCK DRAW-COST CONTROL",Vector2(54,22),24)
	var data := []
	for count in [0,1,10,20,10,0]:
		clear_actors()
		for i in count:
			var p := Vector2(250 + (i%5)*330, 250 + floori(float(i)/5.0)*210)
			make_actor(i+1,p,0.72,1.0 if i%2==0 else -1.0)
		# Fixed full-detail, moving pose workload; not EnemyLayer or game FPS.
		var samples := []
		for f in 180:
			var started := Time.get_ticks_usec()
			for k in actors.size():
				var actor := actors[k]
				var direction := 1.0 if k%2==0 else -1.0
				actor._show(origins[k]+Vector2(direction * float(f)*0.5,0.0))
				actor.advance(1.0/60.0)
				if full_candidate:
					bodies[k].sync_pose()
			var cpu := Time.get_ticks_usec()-started
			await process_frame
			await RenderingServer.frame_post_draw
			var elapsed := Time.get_ticks_usec()-started
			if f>=30:
				samples.append([cpu,elapsed,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
					int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
		data.append({"actors":count,"samples":samples})
		print("MODULAR_GRUNT_BENCH count=",count," samples=",samples.size())
	dump("bench.json", {"device":RenderingServer.get_video_adapter_name(),"driver":DisplayServer.get_name(),
		"client":DisplayServer.window_get_size(),"engine":Engine.get_version_info(),"atlas":use_atlas,"full_candidate":full_candidate,"runs":data})
	clear_actors()
