extends SceneTree
## Isolated stock-rig bind probe. Does not install or select production art.

const HOST := preload("res://game/presentation/enemies/scenes/spitter.tscn")
const RANK_ART := preload("res://game/presentation/enemies/rank_enemy_art.gd")
const PART_ATLAS := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const ROOT := "res://assets/characters/ash_caller_part_atlas/"
const PARTS := [
	"BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"Torso", "Gland", "NeckSeg", "Head", "FrontArm", "FrontFore",
]
const STOCK_DETAILS := [
	"GlandSpotA", "GlandSpotB", "GlandSpotC", "Quill0", "Quill1", "Quill2",
	"Belly", "Snout", "Mouth", "Frill", "Eye",
	"AshCowl", "AshVent0", "AshVent1", "AshVent2",
]

var _checks := 0


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var stock := _rig()
	var painted := _rig()
	if not _expect(painted.find_child("AshCowl", true, false) != null
			and painted.find_child("AshVent2", true, false) != null, "expected stock cowl and three vents"):
		return
	var atlas := PART_ATLAS.new(&"ash_caller", HOST.resource_path,
		ROOT + "ash_caller_parts.png", ROOT + "manifest.tres", PARTS, STOCK_DETAILS)
	if not _expect(atlas.set_enabled(painted, true), "exact profile must accept the 12-part atlas"):
		return
	var glow := painted.find_child("MouthGlow", true, false) as EnemyPart
	if not _expect(glow.shape == EnemyPart.Shape.GLOW and not glow.has_part_atlas(), "MouthGlow must remain stock"):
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
		for clip: StringName in [&"idle", &"walk", &"windup", &"attack", &"hurt", &"death"]:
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
	_pose(painted, &"windup", 0.43)
	if not _expect(glow.scale.x > 0.40, "stock windup must still animate MouthGlow"):
		return
	if not _expect(not atlas.set_enabled(painted, false), "disable must restore stock painters"):
		return
	for part: EnemyPart in painted.parts():
		if not _expect(not part.has_part_atlas(), "fallback painter not restored: " + part.name):
			return

	print("ASH_CALLER_STOCK_TRANSFORM_PASS poses=%d checks=%d parts=%d" % [pose_count, _checks, PARTS.size()])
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
	var stock_children := head.get_child_count()
	RANK_ART.dress(rig, &"ash_caller")
	# Stable names belong only to the lab rigs on this fit base. Their
	# transforms, shapes and insertion order still come from RankEnemyArt.
	for index in range(stock_children, head.get_child_count()):
		var number := index - stock_children
		head.get_child(index).name = "AshCowl" if number == 0 else "AshVent%d" % (number - 1)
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
		label.text = ["Idle", "Windup", "Attack"][row]
		label.position = Vector2(40, 190 + row * 200)
		root.add_child(label)
		for column in 4:
			var rig := _rig()
			rig.position = Vector2(210 + column * 280, 228 + row * 200)
			rig.scale.x = 1.0 if column < 2 else -1.0
			if column % 2 == 1 and not _expect(atlas.set_enabled(rig, true), "render lab candidate bind"):
				return
			_pose(rig, [&"idle", &"windup", &"attack"][row], [0.2, 0.43, 0.18][row])
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	if not _expect(capture != null and capture.save_png(path) == OK, "render lab capture"):
		return
	print("ASH_CALLER_ISOLATED_FRAMEBUFFER ", capture.get_size(), " ", path)
	quit()
