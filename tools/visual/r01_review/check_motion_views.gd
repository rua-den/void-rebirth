extends SceneTree
const Motion=preload("res://game/presentation/review/r01/r01_motion.gd")
const IDS=Motion.IDS
const GEN=72
var stage:Node2D
var layer:EnemyLayer
var info:Label
var output:String
var checks:=0
var x_positions=[400,700,1010,1330,1660,600,1100,1630]
var floors=[520,520,520,520,520,955,955,955]
var profile_labels:Array[Label]=[]
var capture_size := Vector2i(1920, 1080)

func _initialize()->void:call_deferred("_run")
func text_at(t:String,p:Vector2,pt:int)->Label:
	var l=Label.new();l.text=t;l.position=p;l.add_theme_font_size_override("font_size",pt);stage.add_child(l);return l
func ensure(value:bool,why:String)->void:
	if not value:
		push_error(why);quit(2)
		assert(value,why)
	checks+=1

func snap(tick:int,move:float=0.0)->SimulationSnapshot:
	var s=SimulationSnapshot.new();s.generation=GEN;s.tick=tick;s.running=true
	for i in IDS.size():
		var row=CombatantSnapshot.new();row.team=Combatant.Team.ENEMY;row.radius=10
		row.actor=ActorSnapshot.create(ActorRef.create(GEN,i+1),IDS[i],&"",Vector2(x_positions[i]+move,floors[i]),50,100,0)
		row.facing=Vector2.RIGHT if move>=0 else Vector2.LEFT
		s.actors.append(row)
	return s

func cap(name:String)->void:
	info.text=name+"      (projected test events, not a live encounter)"
	for i in IDS.size():
		var v=layer.view_for(ActorRef.create(GEN,i+1))
		if v!=null:profile_labels[i].position.x=v.position.x-75
	await process_frame
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	ensure(im.get_size() == capture_size, "capture dimensions")
	ensure(im.save_png(output.path_join(name.replace(" ","_")+".png"))==OK,"capture")

func _run()->void:
	output=OS.get_environment("VOID_FIXTURE_DIR")
	if OS.get_cmdline_user_args().has("--720p"):
		capture_size = Vector2i(1280, 720)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=capture_size
	stage=Node2D.new();root.add_child(stage)
	stage.scale = Vector2(capture_size) / Vector2(1920, 1080)
	var backdrop=ColorRect.new();backdrop.color=Color("#252a35");backdrop.size=Vector2(1920,1080);stage.add_child(backdrop)
	for y in floors:
		var baseline=ColorRect.new();baseline.color=Color("#58596b");baseline.position=Vector2(15,y+2);baseline.size=Vector2(1890,2);stage.add_child(baseline)
	text_at("VOID / R01 - EnemyLayer projection fixture",Vector2(32,26),30)
	text_at("8 real EnemyViews, stock clocks, silhouettes, bars and guard arcs. Staged actors and projected events.",Vector2(32,70),20)
	info=text_at("",Vector2(32,108),24)
	for i in IDS.size():
		profile_labels.append(text_at(String(IDS[i]).replace("_"," ").to_upper(),Vector2(x_positions[i]-75,floors[i]+25),17))
	layer=EnemyLayer.new(Motion.Mode.MOTION);stage.add_child(layer);layer.set_process(false)
	layer.render(snap(1))
	var views:Array[EnemyView]=[]
	for i in IDS.size():
		var v=layer.view_for(ActorRef.create(GEN,i+1));v.set_process(false);views.append(v)
		var art=v.get_node_or_null("R01Art") as AnimatedSprite2D
		ensure(art!=null and not v.rig().visible,String(IDS[i])+" actual mounted")
	await cap("01 idle right")
	# Drive walking from successive observed positions and step over all source keys.
	var keys:Dictionary={}
	for i in IDS.size():keys[i]={}
	for tick in range(2,20):
		layer.render(snap(tick,-float(tick)*10.0))
		for i in views.size():
			var v=views[i];v.advance(.04)
			var art=v.get_node("R01Art") as AnimatedSprite2D
			ensure(art.animation==&"walk","walk")
			keys[i][art.frame]=true
	for i in keys:ensure(keys[i].size()>=3,"distance phases")
	await cap("02 travel left")
	# The real layer consumes start rows and release/hit rows rather than calling a SpriteFrames clock.
	for i in views.size():
		layer.apply_action_row({"type":SimEvent.ACTION_STARTED,"generation":GEN,"actor_id":i+1,"start_tick":0,"release_tick":18})
		views[i].advance(.1)
		var art=views[i].get_node("R01Art") as AnimatedSprite2D
		ensure(art.animation==(&"windup" if views[i].has_windup() else &"attack"),"prepare")
	await cap("03 action start")
	var hits:Array[Dictionary]=[]
	for i in views.size():
		if views[i].has_windup():layer.apply_action_row({"type":SimEvent.PROJECTILE_RELEASED,"generation":GEN,"actor_id":i+1})
		else:hits.append({"type":SimEvent.ATTACK_HIT,"generation":GEN,"actor_id":i+1,"target_id":999})
	layer.apply_events(hits)
	for v in views:
		v.advance(.01)
		var art=v.get_node("R01Art") as AnimatedSprite2D
		ensure(art.animation==&"attack" and art.frame==1,"strike contact")
	await cap("04 attack contact")
	for v in views:v.advance(1.0)
	layer.set_boss_enraged(true)
	for v in views:v.advance(.25)
	var warden=views[5].get_node("R01Art") as AnimatedSprite2D
	ensure(warden.animation==&"enrage","enrage from layer")
	await cap("05 enrage")
	for v in views:v.advance(1.0)
	var hurt_rows:Array[Dictionary]=[]
	for i in views.size():hurt_rows.append({"type":SimEvent.ATTACK_HIT,"generation":GEN,"actor_id":999,"target_id":i+1})
	layer.apply_events(hurt_rows)
	for v in views:
		v.advance(.05)
		var art=v.get_node("R01Art") as AnimatedSprite2D
		ensure(art.animation==&"hurt" and art.frame==1,"hurt")
	await cap("06 hurt")
	var deaths:Array[Dictionary]=[]
	for i in views.size():deaths.append({"type":SimEvent.ACTOR_DIED,"generation":GEN,"actor_id":i+1})
	layer.apply_events(deaths)
	for v in views:
		v.advance(v.clip_length(&"death")*.55)
		var art=v.get_node("R01Art") as AnimatedSprite2D
		ensure(art.animation==&"death" and art.frame==2,"collapse")
	await cap("07 death")
	print("R01_LAYER_FIXTURE PASS checks=",checks," views=",views.size()," snapshots=7",
		" window=", root.size, " client=", DisplayServer.window_get_size(), " renderer=", RenderingServer.get_video_adapter_name())
	quit()
