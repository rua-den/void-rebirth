extends Node2D
# Isolated visual projection only. Reuses the shipped scenes and canonical comparison rig.
const IDS = ["swarmer","grunt","brute","spitter","shieldbearer","hollow_warden","mire_matron","quarry_colossus"]
const LABELS = ["Swarmer","Grunt","Brute","Spitter","Shieldbearer","Hollow Warden","Mire Matron","Quarry Colossus"]
const STOCK = ["swarmer","grunt","brute","spitter","shieldbearer","warden","matron","colossus"]
const KANE = preload("res://game/presentation/characters/live/live_equipment_rig.gd")
const MOTION = preload("res://game/presentation/characters/runtime/motion/motion.gd")
var stage := Node2D.new()
var destination := ""
var scenes: Array[PackedScene] = []
var data: Dictionary
var result := {}
var rids := {}
var failed := false

func _ready() -> void:
	add_child(stage)
	var args := OS.get_cmdline_user_args()
	destination = OS.get_environment("VOID_STUDIO_EVIDENCE")
	data = JSON.parse_string(FileAccess.get_file_as_string("res://pack/manifest.json"))
	for id: String in IDS:
		var s := load("res://pack/" + id + ".tscn") as PackedScene
		if not s:
			push_error("Cannot instance " + id)
			get_tree().quit(2)
			return
		scenes.append(s)
	if args.size() == 2 and args[0] == "stress":
		await bench(int(args[1]))
	elif destination.is_empty():
		battle()
	else:
		for face: int in [1,-1]:
			await matrix(face)
		battle()
		await capture("battle")
		reset()
		comparison()
		await capture("comparison")
		save_result("native")
		get_tree().quit(2 if failed else 0)

func text_at(content: String, x: int, y: int, size_px: int, ink: Color = Color("d8dbe4")) -> void:
	var l := Label.new()
	l.text = content
	l.position = Vector2(x,y)
	l.add_theme_font_size_override("font_size",size_px)
	l.add_theme_color_override("font_color",ink)
	stage.add_child(l)

func rect(x: float,y: float,w: float,h: float,c: Color) -> void:
	var q := ColorRect.new()
	q.position=Vector2(x,y)
	q.size=Vector2(w,h)
	q.color=c
	stage.add_child(q)

func reset() -> void:
	for n: Node in stage.get_children():
		n.free()

func spawn(i: int, at: Vector2, cell_px: float, face: int) -> Node2D:
	var n := scenes[i].instantiate() as Node2D
	var art: Sprite2D = n.get_node("Art")
	var d: Dictionary = data.sprites[i]
	var p: Array = d.pivot_px
	var r: Array = d.rect
	if art.centered or not art.region_enabled or not art.region_filter_clip_enabled or art.offset != -Vector2(p[0],p[1]) or art.region_rect != Rect2(r[0],r[1],r[2],r[3]):
		failed = true
		push_error("Scene registration mismatch: " + IDS[i])
	rids[art.texture.get_rid()] = true
	n.position=at
	n.scale=Vector2(face,1)*cell_px/float(data.cell)
	stage.add_child(n)
	return n

func matrix(face: int) -> void:
	reset()
	var left := face < 0
	var ink := Color("252a37") if left else Color("d8dbe4")
	if left:
		rect(0,0,1280,720,Color("dce0e7"))
	text_at("R01   /   " + ("MIRRORED LEFT" if left else "NATIVE RIGHT"),24,8,23,ink)
	text_at("Columns: 48, 64, 96, 128 px atlas-cell display width. Cross: declared foot pivot.",24,41,15,ink)
	for i in range(8):
		var x := 35 + (i%2)*630
		var y := 85 + floori(i/2.0)*157
		text_at(LABELS[i],x,y,16,ink)
		for j in range(4):
			var px: int = [48,64,96,128][j]
			var col := x + 100 + j*141
			var base := y+128
			rect(col-59,base,118,1,Color("778395"))
			rect(col-1,base-2,2,6,Color("d89a43"))
			spawn(i,Vector2(col,base),px,face)
	await capture("matrix_" + ("left" if left else "right"))

func kane(at: Vector2) -> void:
	var k := KANE.new()
	k.position = at
	k.scale = Vector2.ONE * 0.32
	stage.add_child(k)
	k.sample_equipment(MOTION.solve(MOTION.sequence(2.10)),"sword")

func battle() -> void:
	reset()
	text_at("ISOLATED ENCOUNTER   /   R01",30,19,25)
	text_at("Scale audition only. Kane + five foes + three bosses. No AI, hits, animation or rewards.",30,56,17)
	var pos := [Vector2(430,364),Vector2(545,398),Vector2(700,376),Vector2(835,343),Vector2(969,388),Vector2(392,595),Vector2(701,620),Vector2(984,581)]
	for i in range(8):
		var cp: int = [85,97,134,110,114,168,185,207][i]
		text_at(LABELS[i],int(pos[i].x)-48,int(pos[i].y)+8,15)
		spawn(i,pos[i],cp,-1)
	kane(Vector2(193,399))
	text_at("Kane   /   0.32×",129,407,15)

func comparison() -> void:
	reset()
	text_at("STOCK   /   R01",26,12,25)
	text_at("Each pair: stock scene (left), R01 (right). Shared floor; same scale across facings, not matched by bounding box.",26,48,15)
	for i in range(8):
		var x := 44+(i%4)*311
		var base := 305+floori(i/4.0)*266
		var s := (load("res://game/presentation/enemies/scenes/" + STOCK[i]+".tscn") as PackedScene).instantiate() as Node2D
		s.position=Vector2(x+45,base)
		stage.add_child(s)
		var ap := s.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if ap != null and ap.has_animation("walk"):
			ap.play("walk")
			ap.seek(0.0,true)
			ap.pause()
		rect(x-2,base,265,1,Color("667085"))
		spawn(i,Vector2(x+179,base),128,1)
		text_at(LABELS[i],x,base+12,17)
		text_at("stock 1×       R01 cell 128",x,base+38,13)

func capture(name_: String) -> void:
	for j in range(3):
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.save_png(destination.path_join(name_+".png")) != OK:
		failed=true
		push_error("Capture failed " + name_)

func save_result(name_: String) -> void:
	result["engine"]=Engine.get_version_info().string
	result["render_device"]=RenderingServer.get_video_adapter_name()
	result["display"]=DisplayServer.get_name()
	result["texture_rids"]=rids.size()
	result["scene_contract"]=not failed and rids.size()==1
	var f := FileAccess.open(destination.path_join(name_+".json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(result,"  ")+"\n")

func bench(count: int) -> void:
	if count not in [30,60,100,200]:
		get_tree().quit(2)
		return
	var columns := ceili(sqrt(count*16.0/9.0))
	var rows := ceili(count/float(columns))
	var actors: Array[Node2D] = []
	for i in range(count):
		var x := (i%columns+0.5)*1280.0/columns
		var y := (floori(i/float(columns))+0.9)*720.0/rows
		actors.append(spawn(i%8,Vector2(x,y),minf(72,720.0/rows),1 if i%2==0 else -1))
	var frame_ms: Array[float] = []
	var draws: Array[int] = []
	var prev := 0
	for j in range(181):
		for i in range(count):
			actors[i].position.x += 0.2 if j%32<16 else -0.2
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if j>60:
			frame_ms.append((now-prev)/1000.0)
			draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prev=now
	frame_ms.sort()
	draws.sort()
	result={"actors":count,"warmup":61,"samples":frame_ms.size(),"p50_ms":frame_ms[59],"p95_ms":frame_ms[113],
		"p99_ms":frame_ms[118],"draw_calls_p50":draws[59],"draw_calls_range":[draws.front(),draws.back()],
		"engine_static_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"renderer_texture_bytes":int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),
		"renderer_video_bytes":int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))}
	save_result("stress_%d" % count)
	get_tree().quit(2 if failed else 0)
