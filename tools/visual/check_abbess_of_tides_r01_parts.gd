extends SceneTree
## Isolated stock-rig bind probe. Does not install or select production art.

const HOST := preload("res://game/presentation/enemies/scenes/warden.tscn")
const RANK_ART := preload("res://game/presentation/enemies/rank_enemy_art.gd")
const ATLAS := preload("res://game/presentation/enemies/rig/abbess_of_tides_part_atlas.gd")
const BLADE_PATH := NodePath("Body/Pelvis/Torso/Shoulders/NearArm/NearFore/Blade")
const INDEPENDENT_DETAILS := [
	"Aura", "AuraCore", "BladeFire", "EnrageHornL", "EnrageHornR",
	"EyeBack", "EyeFront", "CoreGlow", "Core", "CoreSpark",
]

var _checks := 0


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var stock := _rig()
	var painted := _rig()
	var bell := painted.find_child("AbbessBell", true, false) as EnemyPart
	var blade := painted.get_node_or_null(BLADE_PATH) as EnemyPart
	if not _expect(bell != null and bell.get_parent().name == &"Torso"
			and bell.position.is_equal_approx(Vector2(5, -4))
			and bell.scale.is_equal_approx(Vector2.ONE * 0.62), "original torso bell mount"):
		return
	var back_veil := painted.find_child("AbbessBackVeil", true, false) as EnemyPart
	var front_veil := painted.find_child("AbbessFrontVeil", true, false) as EnemyPart
	if not _expect(back_veil != null and front_veil != null
			and back_veil.scale.x == -1.0 and front_veil.scale.x == 1.0, "original paired veil mirroring"):
		return
	if not _expect(ATLAS.set_enabled(painted, true), "exact profile must accept the 21-part atlas"):
		return
	if not _expect(blade != null and not blade.has_part_atlas(), "keep original Blade joint"):
		return
	for name: StringName in [&"Handle", &"Guard", &"Steel", &"Fuller", &"BladeFire"]:
		var detail := blade.get_node_or_null(NodePath(name)) as EnemyPart
		if not _expect(detail != null and not detail.has_part_atlas(), "keep original Blade " + name):
			return
	for name: String in INDEPENDENT_DETAILS:
		var detail := painted.find_child(name, true, false) as EnemyPart
		if not _expect(detail != null and not detail.has_part_atlas(), "keep independent live painter " + name):
			return
	for n in 11:
		var flame := painted.find_child("Flame%d" % n, true, false) as EnemyPart
		if not _expect(flame != null and flame.enrage_only and not flame.has_part_atlas(), "keep a flame painter"):
			return
	for name: String in ATLAS.REQUIRED + ATLAS.STOCK_PAINT:
		var part := painted.find_child(name, true, false) as EnemyPart
		if not _expect(part != null and part.has_part_atlas(), "missing bind or painter replacement: " + name):
			return

	var stock_animation := stock.get_node("AnimationPlayer") as AnimationPlayer
	var pose_count := 0
	for facing: float in [1.0, -1.0]:
		stock.scale.x = facing
		painted.scale.x = facing
		for clip: StringName in [&"idle", &"walk", &"attack", &"hurt", &"death", &"enrage"]:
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
	var rest_blade := blade.global_transform
	_pose(painted, &"attack", 0.28)
	if not _expect(not rest_blade.is_equal_approx(blade.global_transform), "attack moves original sword"):
		return
	if not _expect(not ATLAS.set_enabled(painted, false), "disable must restore stock painters"):
		return
	for part: EnemyPart in painted.parts():
		if not _expect(not part.has_part_atlas(), "fallback painter not restored: " + part.name):
			return

	print("ABBESS_OF_TIDES_STOCK_TRANSFORM_PASS poses=%d checks=%d parts=%d" % [pose_count, _checks, ATLAS.REQUIRED.size()])
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		stock.queue_free()
		painted.queue_free()
		await _render(args[0])
		return
	quit()


func _rig() -> EnemyRig:
	var rig := HOST.instantiate() as EnemyRig
	RANK_ART.dress(rig, &"abbess_of_tides")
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


func _render(path: String) -> void:
	root.content_scale_size = Vector2i(1280, 1080)
	root.size = Vector2i(1280, 1080)
	var backdrop := ColorRect.new()
	backdrop.color = Color("222028")
	backdrop.size = Vector2(1280, 1080)
	root.add_child(backdrop)
	for column in 4:
		var label := Label.new()
		label.text = ["Stock right", "Candidate right", "Stock left", "Candidate left"][column]
		label.position = Vector2(165 + column * 280, 12)
		root.add_child(label)
	for row in 3:
		var label := Label.new()
		label.text = ["Idle", "Walk", "Attack"][row]
		label.position = Vector2(28, 281 + row * 340)
		root.add_child(label)
		for column in 4:
			var rig := _rig()
			rig.position = Vector2(208 + column * 280, 310 + row * 340)
			rig.scale.x = 1.0 if column < 2 else -1.0
			if column % 2 == 1 and not _expect(ATLAS.set_enabled(rig, true), "render lab candidate bind"):
				return
			_pose(rig, [&"idle", &"walk", &"attack"][row], [0.2, 0.26, 0.28][row])
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	if not _expect(capture != null and capture.save_png(path) == OK, "render lab capture"):
		return
	print("ABBESS_OF_TIDES_ISOLATED_FRAMEBUFFER ", capture.get_size(), " ", path)
	quit()
