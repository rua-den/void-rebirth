extends SceneTree
## Draw-cost ladder and fixed 30 Hz native render sequence. Flags come after --.
## No gameplay state changes: the harness drives the normal EnemyView presentation API.

const Atlas := preload("res://game/presentation/enemies/rig/grunt_part_atlas.gd")
var actors: Array[EnemyView] = []
var stage: Node2D
var out: String

func _initialize() -> void:
	call_deferred("run")

func require(ok: bool, tag: String) -> bool:
	if not ok:
		push_error("GRUNT_QA " + tag)
		quit(2)
	return ok

func run() -> void:
	var user := OS.get_cmdline_user_args()
	if not require(user.size() >= 2 and DisplayServer.get_name() != "headless","need output, mode and renderer"): return
	out = user[0]
	DirAccess.make_dir_recursive_absolute(out)
	var want_atlas := user.has("--grunt-part-atlas")
	if not require(Atlas.try_load()==want_atlas,"atlas opt-in unexpectedly absent or active"): return
	RenderingServer.set_default_clear_color(Color("#191426"))
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	stage = Node2D.new()
	root.add_child(stage)
	var label := Label.new()
	label.text = "VOID REBIRTH  /  GRUNT PRESENTATION LAB"
	label.position = Vector2(24,22)
	label.add_theme_font_size_override("font_size",20)
	stage.add_child(label)
	print("GRUNT_QA_DEVICE ",DisplayServer.get_name()," client=",DisplayServer.window_get_size()," viewport=",root.get_visible_rect().size," adapter=",RenderingServer.get_video_adapter_name()," atlas=",want_atlas)
	if user[1]=="clip":
		await clip()
	else:
		await benchmark()
	print("GRUNT_QA_OK")
	quit()

func setup(n: int, zoom: float) -> void:
	for a: EnemyView in actors:
		stage.remove_child(a)
		a.queue_free()
	actors.clear()
	for i in n:
		var a := EnemyView.new()
		stage.add_child(a)
		a.configure(ActorRef.create(1,i+1),&"grunt")
		a.set_process(false)
		a.scale = Vector2.ONE*zoom
		var p := (Vector2(200 + (i%5)*215, 160 + (i/5)*142) if n > 2 else Vector2(405+i*420,460))
		a._show(p)
		a.facing = -1.0 if i%2 else 1.0
		a.advance(float(i)*.037)
		actors.append(a)

func benchmark() -> void:
	var final := {}
	for n in [0,1,5,10,20,10]:
		setup(n,1.0)
		var warm_until := Time.get_ticks_usec()+650000
		while Time.get_ticks_usec() < warm_until: await process_frame
		var now := Time.get_ticks_usec()
		var begin := now
		var times: Array[float] = []
		var draws: int = 0
		while now-begin < 2350000:
			await process_frame
			var next := Time.get_ticks_usec()
			times.append(float(next-now)/1000.0)
			now=next
			draws += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		times.sort()
		var index := "%d-%d" % [n,final.size()]
		final[index]={"enemies":n,"frames":times.size(),"fps":times.size()*1000000.0/(now-begin),"p50_ms":times[ceili(times.size()*0.50)-1],"p95_ms":times[ceili(times.size()*0.95)-1],"mean_draw":float(draws)/times.size(),"intervals_ms":times}
		print("GRUNT_BENCH ",index," ",JSON.stringify(final[index].duplicate().merged({"intervals_ms":[]})))
	var f := FileAccess.open(out+"/bench.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(final,"  "))
	f.close()

func clip() -> void:
	setup(2,2.2)
	var trace: Array = []
	for i in range(150):
		for k in actors.size():
			var a: EnemyView=actors[k]
			if i>24 and i<61:
				a._show(a.position+Vector2(1.45 if k==0 else -1.45,0))
			if i==61: a.play_attack(a.actor_ref)
			if i==88: a.play_hurt(a.actor_ref)
			if i==108: a.play_death(a.actor_ref)
			a.advance(1.0/30.0)
			var parts: Array=[]
			for joint: EnemyPart in a.rig().parts():
				parts.append([String(a.rig().get_path_to(joint)),str(joint.global_transform),joint.visible])
			trace.append([i,k,str(a.hp_bar_anchor()),str(a.foot_positions()),a.is_attacking(),a.hurt_amount(),a.is_dying(),parts])
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if not require(image.save_png("%s/%04d.png" % [out,i])==OK,"capture"): return
	var f := FileAccess.open(out+"/trace.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(trace))
	f.close()
