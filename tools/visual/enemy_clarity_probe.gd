extends SceneTree
## Presentation-only native regression. No profile, arena or simulation writes.
## Godot --resolution 1920x1080 --fixed-fps 30 --script tools/visual/enemy_clarity_probe.gd -- OUT [--enemy-clarity] [--clip]
## After capturing both, run python tools/visual/compare_enemy_clarity.py STOCK_OUT CLARITY_OUT.

const PRIMARY: Array[StringName] = [&"grunt", &"swarmer", &"brute"]
# All registered IDs are now targets. Near-miss IDs must still use plain Grunt fallback.
const CONTROLS: Array[StringName] = [&"splitter_extra", &"lesson_rift_extra", &"unknown"]
var profiles: Array[StringName] = PRIMARY
var row_floors: Array = [294,535,1010]
var row_edges: Array = [100,374,664,1080]
var large_scale := 1.8
var custom_page := false
var require_part_atlas := false
var stride := 1
const RATE := 30
# Frame 105 starts death. Allow 2 s for the longest clip (Colossus, 1.8 s).
const COUNT := 165
const SAMPLES := [0, 25, 46, 60, 65, 70, 84, 88, 104, 105, 112, 118, 134, 149, 158, 164]
const CAMERA := 0.664601743221283
const SIZE := Vector2i(1920, 1080)
const XS := [425, 925, 1315, 1695]
const YS := [294, 535, 1010]
const HEIGHTS := [100, 374, 664, 1080]
const EDGES := [230, 675, 1120, 1505, 1920]
var views: Array[EnemyView] = []
var trace: FileAccess
var hashes: FileAccess
var phase: Label
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error("CLARITY_PROBE " + why)


func _caption(value: String, x: int, y: int, size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.position = Vector2(x, y)
	label.add_theme_font_size_override("font_size", size)
	root.add_child(label)
	return label


func _stage(clarity: bool) -> void:
	RenderingServer.set_default_clear_color(Color("#252533"))
	_caption("CLARITY" if clarity else "STOCK", 50, 36, 25)
	_caption("%.1fx   /   RIGHT" % large_scale, 385, 36, 22)
	_caption("%.1fx   /   LEFT" % large_scale, 827, 36, 22)
	_caption("0.6646x   /   RIGHT", 1225, 36, 22)
	_caption("0.6646x   /   LEFT", 1585, 36, 22)
	phase = _caption("", 50, 78, 18)
	for row in profiles.size():
		_caption(String(profiles[row]).to_upper(), 50, row_floors[row] - 76, 23)
		for col in XS.size():
			var stage := Node2D.new()
			stage.position = Vector2(XS[col], row_floors[row])
			stage.scale = Vector2.ONE * (large_scale if col < 2 else CAMERA)
			root.add_child(stage)
			var view := EnemyView.new()
			stage.add_child(view)
			# Same actor tone and gait on both sides, independently instantiated.
			view.configure(ActorRef.create(1, 5 + 16 * views.size()), profiles[row])
			if require_part_atlas:
				var atlas_bound := view.rig().parts().any(func(part: EnemyPart) -> bool:
					return part.has_part_atlas())
				if view.profile_id == &"grunt":
					atlas_bound = view.has_node("GruntClarity") and not view.rig().visible
				_check(atlas_bound == clarity, "part atlas choice for " + String(profiles[row]))
			view.set_process(false)
			view.facing = 1.0 if col % 2 == 0 else -1.0
			views.append(view)


func _pose(i: int, frame: int) -> void:
	var view := views[i]
	var direction := 1.0 if i % 2 == 0 else -1.0
	var time_tick := float(frame) / float(stride)
	var pos := Vector2(direction * clampf(time_tick - 15.0, 0.0, 45.0), 0.0)
	var hp := 100 if time_tick < 84 else (70 if time_tick < 105 else 0)
	var snap := ActorSnapshot.create(view.actor_ref, view.profile_id, &"", pos, hp, 100, 30.0)
	var copy := snap.duplicate_snapshot()
	if custom_page and view.is_guarded_kind():
		view.observe_facing(Vector2(direction,0),frame)
	_check(view.observe_snapshot(snap, 1, frame) and snap.equals(copy), "snapshot")
	if frame == 60 * stride:
		_check(view.play_attack(view.actor_ref), "attack")
	elif frame == 84 * stride:
		_check(view.play_hurt(view.actor_ref), "hurt")
	elif frame == 105 * stride:
		_check(view.play_death(view.actor_ref), "death")
	if custom_page and view.profile_id==&"hollow_warden" and frame==74*stride:
		view.set_enraged(true)
	view.advance(1.0 / (RATE * stride))
	var rig := view.rig()
	_check(view.position == pos and view.facing == direction and rig.scale.x == direction, "root or facing")
	var expected_id := &"grunt" if view.profile_id in CONTROLS else view.profile_id
	_check(rig.enemy_id == expected_id, "wrong rig")
	_check(frame != COUNT * stride - 1 or view.modulate.a == 0.0, "death fade")
	var feet := []
	for foot in view.foot_positions().size():
		var p := view.foot_positions()[foot]
		feet.append([p.x, p.y, view.foot_is_planted(foot)])
	var parts := []
	for part: EnemyPart in rig.parts():
		var t := part.global_transform
		parts.append([String(rig.get_path_to(part)), t.x.x, t.x.y, t.y.x, t.y.y, t.origin.x, t.origin.y])
	var bar := view.hp_bar_anchor()
	var row := [frame, i, view.profile_id, pos.x, view.facing, view.walk_distance(),
		view.clock_time(), view.hp_fraction, bar.x, bar.y, view.is_attacking(), view.hurt_amount(),
		view.is_dying(), rig.flash, view.modulate.a, feet, parts]
	if custom_page:
		row.append([view.is_guarded_kind(), view.guard_visible(), view.guard_angle() if view.is_guarded_kind() else null])
		if view.profile_id==&"hollow_warden":
			row.append([view.enraged,view.enrage_amount()])
	trace.store_line(JSON.stringify(row, "", true, true))


func _record(image: Image, frame: int) -> void:
	var regions := []
	for row in profiles.size():
		for col in XS.size():
			var rect := Rect2i(EDGES[col], row_edges[row], EDGES[col+1]-EDGES[col], row_edges[row+1]-row_edges[row])
			var digest := HashingContext.new()
			digest.start(HashingContext.HASH_SHA256)
			digest.update(image.get_region(rect).get_data())
			regions.append(digest.finish().hex_encode())
	hashes.store_line(JSON.stringify([frame, regions]))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Native display and output directory required")
		quit(2)
		return
	var out := args[0]
	require_part_atlas = args.has("--must-bind-part-atlas")
	DirAccess.make_dir_recursive_absolute(out)
	trace = FileAccess.open(out.path_join("motion.jsonl"), FileAccess.WRITE)
	hashes = FileAccess.open(out.path_join("regions.jsonl"), FileAccess.WRITE)
	if not trace or not hashes:
		push_error("Cannot write evidence")
		quit(2)
		return
	profiles = CONTROLS if args.has("--brute-controls") else PRIMARY
	for arg in args:
		if not arg.begins_with("--profiles="):
			continue
		custom_page = true
		profiles = []
		for id in arg.trim_prefix("--profiles=").split(",",false):
			profiles.append(StringName(id))
		# 1–2 rows only for new pages so neighboring closeups never touch.
		if profiles.size()<1 or profiles.size()>2:
			push_error("Custom page requires one or two exact IDs")
			quit(2)
			return
		row_floors = [440,950] if profiles.size()==2 else [780]
		row_edges = [100,555,1080] if profiles.size()==2 else [100,1080]
		large_scale = 1.2 if profiles.size()==1 and profiles[0] in [&"quarry_colossus", &"ember_khan"] else 1.4
	stride = 4 if args.has("--quarter") else 1
	_stage(args.has("--enemy-clarity"))
	for frame in COUNT * stride:
		var tick := float(frame) / float(stride)
		phase.text = "%03d   %s" % [frame, "IDLE" if tick < 15 else "WALK" if tick < 60 else "ATTACK" if tick < 84 else "HURT" if tick < 105 else "DEATH"]
		for i in views.size():
			_pose(i, frame)
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_check(DisplayServer.window_get_size() == SIZE and image.get_size() == SIZE, "expected native 1080p")
		if failed:
			break
		_record(image, frame)
		if args.has("--clip") or frame in [COUNT * stride - 1] or (frame % stride == 0 and int(frame / stride) in SAMPLES):
			_check(image.save_png(out.path_join("%05d.png" % frame)) == OK, "frame write")
	trace.close()
	hashes.close()
	print("ENEMY_CLARITY_NATIVE ", "FAIL" if failed else "PASS", " clarity=", args.has("--enemy-clarity"))
	quit(2 if failed else 0)
