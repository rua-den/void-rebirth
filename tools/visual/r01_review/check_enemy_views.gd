extends SceneTree
## This separate visual fixture does NOT change the Wave 1 spawn table.
const IDS := [&"swarmer",&"grunt",&"brute",&"spitter",&"shieldbearer",&"hollow_warden",&"mire_matron",&"quarry_colossus"]
const HEIGHTS := [58,78,132,85,112,175,135,210]
const LABELS := ["Swarmer","Grunt","Brute","Spitter","Shieldbearer","Hollow Warden","Mire Matron","Quarry Colossus"]
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, subject: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(subject)

func label_on(stage: Node, value: String, at: Vector2, size: int, color: Color) -> void:
	var l := Label.new()
	l.position = at
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.modulate = color
	stage.add_child(l)

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	var stage := Node2D.new()
	root.content_scale_size = Vector2i(1280,720)
	root.add_child(stage)
	var bg := ColorRect.new()
	bg.size = Vector2(1280,720)
	bg.color = Color("#1c202d")
	stage.add_child(bg)
	label_on(stage, "VOID REBIRTH   /   R01", Vector2(35,18), 26, Color("#d3b7ff"))
	label_on(stage, "Eight real EnemyView bindings   ·   separate renderer check, not a Wave 1 encounter", Vector2(35,59), 19, Color("#d4d2de"))
	for y in [317,624]:
		var line := Line2D.new()
		line.add_point(Vector2(24,y))
		line.add_point(Vector2(1256,y))
		line.width = 1
		line.default_color = Color("#656573")
		stage.add_child(line)
	var texture_ids := {}
	for i in IDS.size():
		var v := EnemyView.new()
		stage.add_child(v)
		v.position = Vector2(110+(i % 4)*310, 317 if i < 4 else 624)
		v.configure(ActorRef.create(1,i+1), IDS[i])
		var s := v.get_node_or_null("R01Art") as Sprite2D
		check(s != null and s.is_visible_in_tree(),str(IDS[i])+": visible")
		if s == null:
			continue
		check(s.region_rect == Rect2(i%4*384.0, floori(i/4.0)*384.0,384,384), "cell")
		check(is_equal_approx(v.silhouette_bounds().size.y, float(HEIGHTS[i])), "height")
		check(not v.rig().visible, "no duplicate stock pixels")
		texture_ids[s.texture.get_rid()] = true
		var prior_pivot := s.offset
		v.facing = -1
		v._apply_pose()
		check(s.scale.x < 0.0 and s.offset == prior_pivot, "mirrored about same pivot")
		v.facing = 1
		v._apply_pose()
		label_on(stage, LABELS[i]+"   /   "+str(HEIGHTS[i])+" px", Vector2(36+(i%4)*310,v.position.y+14), 19, Color("#dcdce3"))
	check(texture_ids.size()==1,"single atlas texture")
	var unknown := EnemyView.new()
	stage.add_child(unknown)
	unknown.configure(ActorRef.create(1,42),&"unknown_review_fixture")
	check(unknown.get_node_or_null("R01Art") == null and unknown.rig().visible, "unknown key stock fallback")
	unknown.hide()
	await process_frame
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("VOID_R01_SHEET")
	check(not path.is_empty() and root.get_texture().get_image().save_png(path)==OK, "PNG export")
	print("R01_VIEW_CHECKS ", checks-failures, "/", checks, " registered=", IDS.size(), " atlas=", texture_ids.size())
	quit(0 if failures == 0 else 2)
