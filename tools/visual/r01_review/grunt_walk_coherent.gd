extends SceneTree
## REVIEW-ONLY projected Grunt EnemyViews, not live combat. No runtime switch.
const Motion := preload("res://game/presentation/review/r01/r01_motion.gd")
const FOLDER := "res://assets/review/r01/motion/grunt/"
const INPUT := "res://docs/visual/reviews/grunt-walk-8key/inputs/"
const MID := ["walk_ab", "walk_bc", "walk_cd", "walk_da"]
const ORIGINAL := ["walk_a", "walk_b", "walk_c", "walk_d"]
const CYCLE := 30.0 # must equal the approved rig
const SPEED := 60.0 # controlled horizontal projected world units per second
const FPS := 60
var checks := 0
var output := ""
var candidate := false
var art: AnimatedSprite2D
var variants: Array[AnimatedSprite2D] = []
var views: Array[EnemyView] = []
var layer: EnemyLayer
var stage: Node2D
var readout: Label
var keys := {}
const NEW := "res://docs/visual/reviews/grunt-walk-coherent/inputs/"
var new_tex := {}
var grips := {}
var trace: FileAccess
var mid_textures := {}
var mid_poses := {}

func _initialize() -> void:
	call_deferred("_run")

func require(pass_: bool, why: String) -> void:
	checks += 1
	if not pass_:
		push_error("GRUNT_WALK_FAIL "+why)
		quit(2)
		assert(pass_, why)

func load_inputs() -> String:
	var path := INPUT.path_join("grips.json")
	if not FileAccess.file_exists(path):
		return "missing grips.json (actual art + hand anchor required)"
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.size() != 4:
		return "expected exactly four registered mid-poses"
	var raw_source := Image.load_from_file(FOLDER+"atlas.png")
	var hashes := {}
	for i: int in 4:
		var old_cell: Image = raw_source.get_region(Rect2i([Vector2i(512,0),Vector2i(768,0),Vector2i(0,256),Vector2i(256,256)][i],Vector2i(256,256)))
		old_cell.convert(Image.FORMAT_RGBA8)
		hashes[old_cell.get_data().hex_encode().sha256_text()] = true
	for key: String in MID:
		var pose: Variant = data.get(key)
		if not pose is Dictionary or not Motion._valid_pair(pose.get("position")) or not Motion._valid_number(pose.get("angle_deg")):
			return "invalid feet-local grip/angle for "+key
		var image_path := INPUT.path_join(key+".png")
		if not FileAccess.file_exists(image_path):
			return "missing actual image "+key
		var img := Image.load_from_file(image_path)
		if img == null or img.is_empty() or img.get_size()!=Vector2i(256,256):
			return "expected 256x256 RGBA pose "+key
		img.convert(Image.FORMAT_RGBA8)
		var digest := img.get_data().hex_encode().sha256_text()
		if hashes.has(digest):
			return "duplicate pose "+key
		hashes[digest] = true
		var grip := Vector2(pose.position[0],pose.position[1])+Vector2(128,202)
		var bounds := img.get_used_rect()
		if not bounds.has_area() or bounds.position.x<=0 or bounds.position.y<=0 or bounds.end.x>=256 or bounds.end.y>=256 or not Rect2(bounds).has_point(grip):
			return "bad transparent bounds/pivot/grip "+key
		var lowest := -1
		var grip_ink := false
		for y: int in 256:
			for x: int in 256:
				if img.get_pixel(x,y).a>=0.5:
					lowest=maxi(lowest,y)
					if Vector2(x,y).distance_to(grip)<=3.0:
						grip_ink=true
		if absi(lowest-201)>2 or not grip_ink:
			return "ground/contact anchor out of registration "+key
		mid_textures[key] = ImageTexture.create_from_image(img)
		mid_poses[key] = pose
	grips=JSON.parse_string(FileAccess.get_file_as_string(NEW+"grips.json"))
	for i in 8:
		var key="walk_%d"%i
		var img=Image.load_from_file(NEW+key+".png")
		require(img.get_size()==Vector2i(256,256) and img.get_format()==Image.FORMAT_RGBA8,"RGBA cell")
		var digest=img.get_data().hex_encode().sha256_text()
		require(not hashes.has(digest),"distinct new key")
		hashes[digest]=true
		var g=grips[key].position
		require(img.get_pixel(128+int(g[0]),202+int(g[1])).a>=0.5,"glove")
		var rect=img.get_used_rect()
		require(rect.position.x>0 and rect.position.y>0 and rect.end.x<256 and absi(rect.end.y-202)<=2,"bounds")
		new_tex[key]=ImageTexture.create_from_image(img)
	return ""

func create_candidate(fresh: bool) -> AnimatedSprite2D:
	var s := (load(FOLDER+"candidate.tscn") as PackedScene).instantiate() as AnimatedSprite2D
	var source := s.sprite_frames
	var frames := source.duplicate() as SpriteFrames
	frames.clear(&"walk")
	frames.set_animation_speed(&"walk", source.get_animation_speed(&"walk")*2.0)
	var body := {}
	for clip: StringName in Motion.BODY_CLIPS:
		body[String(clip)] = Motion._expected_keys(clip)
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(FOLDER+"gear.json"))
	var gear := Motion._validated_gear(&"grunt",raw,body)
	require(not gear.is_empty(),"approved original gear validation")
	var order: Array = []
	for i: int in 4:
		var old_tex := source.get_frame_texture(&"walk",i)
		frames.add_frame(&"walk",old_tex,source.get_frame_duration(&"walk",i))
		frames.add_frame(&"walk",mid_textures[MID[i]])
		require(frames.get_frame_texture(&"walk",2*i)==old_tex,"even frame exact original Texture2D")
		order.append(ORIGINAL[i])
		order.append(MID[i])
		gear.props["grunt-cleaver"].frames[MID[i]] = mid_poses[MID[i]]
	if fresh:
		frames.clear(&"walk")
		order.clear()
		for i in 8:
			var key="walk_%d"%i
			order.append(key)
			frames.add_frame(&"walk",new_tex[key])
			gear.props["grunt-cleaver"].frames[key]=grips[key]
	gear.clips.walk=order
	s.sprite_frames=frames
	s.call("set_attachments",gear)
	s.stop()
	return s

func snap(tick: int, distance: float, side: float) -> SimulationSnapshot:
	var s := SimulationSnapshot.new()
	s.generation=79
	s.tick=tick
	s.running=true
	for i: int in 2:
		var row := CombatantSnapshot.new()
		row.team=Combatant.Team.ENEMY
		row.radius=10
		row.actor=ActorSnapshot.create(ActorRef.create(79,i+1),&"grunt",&"",Vector2(480+960*i+side*distance,700),100,100,0)
		row.facing=Vector2.RIGHT if side>0 else Vector2.LEFT
		s.actors.append(row)
	return s

func label(t: String,p: Vector2,size_: int) -> Label:
	var n:=Label.new()
	n.text=t
	n.position=p
	n.add_theme_font_size_override("font_size",size_)
	stage.add_child(n)
	return n

func mount(side: float) -> void:
	if layer!=null:
		layer.free()
	views.clear()
	variants.clear()
	layer=EnemyLayer.new(Motion.Mode.MOTION)
	stage.add_child(layer)
	layer.set_process(false)
	layer.render(snap(0,0.0,side))
	for i: int in 2:
		var v:=layer.view_for(ActorRef.create(79,i+1))
		v.set_process(false)
		views.append(v)
		var official:=v.get_node("R01Art") as AnimatedSprite2D
		require(official!=null and not v.rig().visible,"approved R01 real EnemyView mount")
		require(v.rig().cycle_length==CYCLE,"actual grunt cycle length")
		require(official.offset==Vector2(-128,-202),"original feet pivot")
		if candidate:
			official.hide()
			var b:=create_candidate(i==1)
			b.name="LabWalk8"
			v.add_child(b)
			variants.append(b)

func sample(tick: int,distance: float,dt: float,side: float) -> Array:
	layer.render(snap(tick,distance,side))
	var pose: Array = []
	for v: EnemyView in views:
		v.advance(dt)
		var original:=v.get_node("R01Art") as AnimatedSprite2D
		pose.append(original)
	require(is_equal_approx(views[0].walk_distance(),views[1].walk_distance()),"exact paired distance clock")
	require(is_equal_approx(views[0].position.x-480,views[1].position.x-1440),"paired world stride")
	require(is_equal_approx(views[0].walk_distance(),distance),"projected horizontal accumulated distance")
	var phase:=fposmod(views[0].walk_distance()/CYCLE,1.0)
	var a := pose[0] as AnimatedSprite2D
	var original_b := pose[1] as AnimatedSprite2D
	require(a.frame==original_b.frame and a.animation==original_b.animation,"same stock clock and pose")
	if a.animation==&"walk":
		var k:=mini(3,int(phase*4.0))
		require(a.frame==k,"stock distance phase")
		keys["a%d"%k]=true
		if candidate:
			var b:=variants[1]
			var pilot:=variants[0]
			var j:=mini(7,int(phase*8.0))
			pilot.animation=&"walk"
			pilot.set_frame_and_progress(j,0.0)
			pilot.call("sync_attachments")
			pilot.scale=a.scale
			pilot.modulate=a.modulate
			b.animation=&"walk"
			b.set_frame_and_progress(j,0.0)
			b.call("sync_attachments")
			b.scale=original_b.scale
			b.modulate=original_b.modulate
			keys["b%d"%j]=true
			require(j/2==k,"8 keys subdivide original phase, same cycle")
			require(pilot.frame==b.frame and b.scale==pilot.scale,"same phase and gameplay scale")
			require(b.sprite_frames.get_frame_texture(&"walk",j)==new_tex["walk_%d"%j],"new key")
			var prop:=b.get_node("grunt-cleaver") as Sprite2D
			var g=grips["walk_%d"%j]
			require(prop.position==Vector2(g.position[0],g.position[1]),"actual mount")
			if trace!=null and distance>=30.0:
				var foot:=b.to_global(Vector2(g.plant_x,-1))
				var n:=b.to_global(Vector2(g.near[0],g.near[1]))
				var f:=b.to_global(Vector2(g.far[0],g.far[1]))
				trace.store_csv_line(PackedStringArray([dt*FPS,side,distance,j,g.support,foot.x,foot.y,n.x,n.y,f.x,f.y,prop.global_position.x,prop.global_position.y]))
			if j%2==0:
				require(pilot.sprite_frames.get_frame_texture(&"walk",j)==a.sprite_frames.get_frame_texture(&"walk",k),"old texture at shared phase")
				var prop_a:=a.get_node("grunt-cleaver") as Sprite2D
				var prop_b:=pilot.get_node("grunt-cleaver") as Sprite2D
				require(prop_a.transform==prop_b.transform and prop_a.texture==prop_b.texture and prop_a.offset==prop_b.offset and prop_a.show_behind_parent==prop_b.show_behind_parent,"even-key attachment identical")
	return [phase, variants[0].frame, -1 if not candidate else variants[0].frame, a.animation]

func _run() -> void:
	output=OS.get_environment("VOID_FIXTURE_DIR")
	var issue:=load_inputs()
	candidate=issue.is_empty()
	if not candidate:
		push_error(issue)
		quit(3)
		return
	if not output.is_empty():
		trace=FileAccess.open(output.path_join("world.csv"),FileAccess.WRITE)
		trace.store_line("rate,side,distance,key,support,sole_x,sole_y,near_x,near_y,far_x,far_y,grip_x,grip_y")
	var render:=DisplayServer.get_name()!="headless" and not output.is_empty()
	if render:
		root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
		root.size=Vector2i(1920,1080)
	stage=Node2D.new()
	root.add_child(stage)
	var bg:=ColorRect.new()
	bg.color=Color("#252a35")
	bg.size=Vector2(1920,1080)
	stage.add_child(bg)
	var ground:=ColorRect.new()
	ground.position=Vector2(30,700)
	ground.size=Vector2(1860,2)
	ground.color=Color("#697284")
	stage.add_child(ground)
	label("GRUNT WALK / A/B    Isolated projected EnemyViews, original geometry and scale",Vector2(42,28),32)
	label("A   PILOT 7ec21660 / 8 keys",Vector2(90,180),30)
	label("B   NEW / 8 keys" if candidate else "B   HOLD / identical approved control",Vector2(1000,180),30)
	readout=label("",Vector2(42,105),26)
	for rate: float in [1.0,0.25]:
		for side: float in [1.0,-1.0]:
			mount(side)
			var label_name:="real" if rate==1.0 else "quarter"
			var direction:="right" if side>0 else "left"
			var warm:=int(30.0/(rate*SPEED/FPS))
			var frames:=int(60.0/(rate*SPEED/FPS))
			keys.clear()
			for i: int in range(1,warm+frames+1):
				var values:=sample(i,float(i)*rate*SPEED/FPS,rate/FPS,side)
				if i<=warm: continue
				require(values[3]==&"walk","settled walking after warmup")
				readout.text="%sx | %s | phase %.3f | A %s | B %s" % [rate,direction,values[0],values[1],values[2] if candidate else "HOLD"]
				if render:
					await process_frame
					await RenderingServer.frame_post_draw
					var png:=root.get_texture().get_image()
					require(png.get_size()==Vector2i(1920,1080),"actual framebuffer size")
					require(png.save_png(output.path_join("%s-%s-%04d.png"%[label_name,direction,i-warm-1]))==OK,"capture")
			require(keys.size()==(12 if candidate else 4),"all required phase keys visited")
			print("GRUNT_WALK_CASE ",rate," ",direction," keys=",keys.keys()," frames=",frames)
	if trace!=null: trace.close()
	print("GRUNT_WALK_RESULT ",("CANDIDATE_PRESENT" if candidate else "BASELINE_ONLY_HOLD"), " checks=",checks, " framebuffer=",render)
	quit()


