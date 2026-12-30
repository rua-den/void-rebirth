extends SceneTree
## Isolated stock-rig bind probe. Does not install or select production art.

const HOST := preload("res://game/presentation/enemies/scenes/grunt.tscn")
const RANK_ART := preload("res://game/presentation/enemies/rank_enemy_art.gd")
const PART_ATLAS := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const ROOT := "res://assets/characters/bell_ringer_part_atlas/"
const PARTS := [
	"Torso", "Head", "Pelvis", "BellRingerBell", "BackArm", "BackFore", "BackFist",
	"FrontArm", "FrontFore", "BackThigh", "BackCalf", "BackFoot",
	"FrontThigh", "FrontCalf", "FrontFoot",
]
const STOCK_DETAILS := [
	"Spike0", "Spike1", "Spike2", "Jaw", "Tooth", "Horn", "Eye", "Brow", "Ribs",
	"BellRingerHood", "BellRingerClapper",
]
const CLEAVER_PATH := NodePath("Body/Pelvis/Torso/Shoulders/FrontArm/FrontFore/Cleaver")

var _checks := 0


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var stock := _rig()
	var painted := _rig()
	var bell := painted.find_child("BellRingerBell", true, false) as EnemyPart
	var cleaver := painted.get_node_or_null(CLEAVER_PATH) as EnemyPart
	if not _expect(bell != null and bell.get_parent().name == &"Torso"
			and bell.position.is_equal_approx(Vector2(8, 3))
			and bell.scale.is_equal_approx(Vector2.ONE * 0.83), "original torso bell mount"):
		return
	var atlas := PART_ATLAS.new(&"bell_ringer", HOST.resource_path,
		ROOT + "bell_ringer_parts.png", ROOT + "manifest.tres", PARTS, STOCK_DETAILS)
	if not _expect(atlas.set_enabled(painted, true), "exact profile must accept the 15-part atlas"):
		return
	if not _expect(cleaver != null and not cleaver.has_part_atlas(), "keep original cleaver joint"):
		return
	for name: StringName in [&"Handle", &"Blade", &"Edge"]:
		var detail := cleaver.get_node_or_null(NodePath(name)) as EnemyPart
		if not _expect(detail != null and not detail.has_part_atlas(), "keep original cleaver " + name):
			return
	for name: String in PARTS + STOCK_DETAILS:
		var part := painted.find_child(name, true, false) as EnemyPart
		if not _expect(part != null and part.has_part_atlas(), "missing bind or painter replacement: " + name):
			return

	var stock_animation := stock.get_node("AnimationPlayer") as AnimationPlayer
	var pose_count := 0
	for facing: float in [1.0, -1.0]:
		stock.scale.x = facing
		painted.scale.x = facing
		for clip: StringName in [&"idle", &"walk", &"attack", &"hurt", &"death"]:
			var length := stock_animation.get_animation(clip).length
			for sample in 13:
				var time := length * sample / 12.0
				_pose(stock, clip, time)
				_pose(painted, clip, time)
				pose_count += 1
				for painted_part: EnemyPart in painted.parts():
					var stock_part := stock.get_node_or_null(painted.get_path_to(painted_part)) as EnemyPart
					if not _expect(stock_part != null and stock_part.global_transform.is_equal_approx(painted_part.global_transform),
							"joint moved in %s at %f: %s" % [clip, time, painted_part.name]):
						return
				if not _expect(stock.silhouette().is_equal_approx(painted.silhouette()),
						"stock silhouette bounds changed"):
					return
	_pose(painted, &"idle", 0.0)
	var rest_blade := cleaver.global_transform
	_pose(painted, &"attack", 0.17)
	if not _expect(not rest_blade.is_equal_approx(cleaver.global_transform), "attack moves the original cleaver"):
		return
	if not _expect(not atlas.set_enabled(painted, false), "disable must restore stock painters"):
		return
	for part: EnemyPart in painted.parts():
		if not _expect(not part.has_part_atlas(), "fallback painter not restored: " + part.name):
			return

	print("BELL_RINGER_STOCK_TRANSFORM_PASS poses=%d checks=%d parts=%d" % [pose_count, _checks, PARTS.size()])
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		stock.queue_free()
		painted.queue_free()
		await _render(atlas, args[0])
		return
	quit()


func _rig() -> EnemyRig:
	var rig := HOST.instantiate() as EnemyRig
	var head := rig.find_child("Head", true, false)
	var torso := rig.find_child("Torso", true, false)
	var head_count := head.get_child_count()
	var torso_count := torso.get_child_count()
	RANK_ART.dress(rig, &"bell_ringer")
	# Stable labels for the lab copies of RankEnemyArt's existing painters.
	head.get_child(head_count).name = "BellRingerHood"
	var bell := torso.get_child(torso_count)
	bell.name = "BellRingerBell"
	bell.get_child(0).name = "BellRingerClapper"
	root.add_child(rig)
	return rig


func _pose(rig: EnemyRig, clip: StringName, time: float) -> void:
	var animation := rig.get_node("AnimationPlayer") as AnimationPlayer
	animation.play(clip)
	animation.seek(time, true)
	animation.pause()


func _expect(ok: bool, message: String) -> bool:
	_checks += 1
	if not ok:
		push_error(message)
		quit(1)
	return ok


func _render(atlas: RefCounted, path: String) -> void:
	root.content_scale_size = Vector2i(1280, 720)
	root.size = Vector2i(1280, 720)
	var backdrop := ColorRect.new()
	backdrop.color = Color("222028")
	backdrop.size = Vector2(1280, 720)
	root.add_child(backdrop)
	for column in 4:
		var label := Label.new()
		label.text = ["Stock right", "Candidate right", "Stock left", "Candidate left"][column]
		label.position = Vector2(165 + column * 280, 35)
		root.add_child(label)
	for row in 3:
		var label := Label.new()
		label.text = ["Idle", "Walk", "Attack"][row]
		label.position = Vector2(40, 190 + row * 200)
		root.add_child(label)
		for column in 4:
			var rig := _rig()
			rig.position = Vector2(210 + column * 280, 228 + row * 200)
			rig.scale.x = 1.0 if column < 2 else -1.0
			if column % 2 == 1 and not _expect(atlas.set_enabled(rig, true), "render lab candidate bind"):
				return
			_pose(rig, [&"idle", &"walk", &"attack"][row], [0.2, 0.43, 0.17][row])
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	if not _expect(capture != null and capture.save_png(path) == OK, "render lab capture"):
		return
	print("BELL_RINGER_ISOLATED_FRAMEBUFFER ", capture.get_size(), " ", path)
	quit()
