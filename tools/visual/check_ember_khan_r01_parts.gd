extends SceneTree
## Isolated stock-rig bind probe. Does not install or select production art.

const HOST := preload("res://game/presentation/enemies/scenes/colossus.tscn")
const RANK_ART := preload("res://game/presentation/enemies/rank_enemy_art.gd")
const PART_ATLAS := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const ROOT := "res://assets/characters/ember_khan_part_atlas/"
const PARTS := [
	"BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"Hips", "Torso", "ShoulderRock", "Head", "BackArm", "BackFore", "BackFist",
	"NearArm", "NearFore", "NearFist",
]
const STOCK_DETAILS := [
	"ChestBlock", "CrackA", "CrackB", "Brow", "Jaw", "Eye", "EyeB", "ShoulderShard",
	"BackSeam0", "BackSeam1", "BackSeam2", "NearSeam0", "NearSeam1", "NearSeam2",
	"KhanCrown", "KhanCrownCore", "KhanBackFin", "KhanBackFinCore", "KhanNearFin", "KhanNearFinCore",
]

var _checks := 0


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var stock := _rig()
	var painted := _rig()
	var scaffold := painted.find_child("Scaffold", true, false) as EnemyPart
	if not _expect(not scaffold.visible and not scaffold.has_part_atlas(), "Khan's scaffold must remain hidden"):
		return
	for part: Node in scaffold.get_children():
		if not _expect(not (part as EnemyPart).in_silhouette, "hidden scaffold beam entered stock bounds"):
			return
	var atlas := PART_ATLAS.new(&"ember_khan", HOST.resource_path,
		ROOT + "ember_khan_parts.png", ROOT + "manifest.tres", PARTS, STOCK_DETAILS)
	if not _expect(atlas.set_enabled(painted, true), "exact profile must accept the 16-part atlas"):
		return
	var glow := painted.find_child("CoreGlow", true, false) as EnemyPart
	if not _expect(glow.shape == EnemyPart.Shape.GLOW and not glow.has_part_atlas()
			and glow.tone_exempt and not glow.in_silhouette, "CoreGlow must remain stock"):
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
	_pose(painted, &"windup", 0.83)
	if not _expect(glow.scale.x > 1.5, "stock windup must still animate CoreGlow"):
		return
	if not _expect(not atlas.set_enabled(painted, false), "disable must restore stock painters"):
		return
	for part: EnemyPart in painted.parts():
		if not _expect(not part.has_part_atlas(), "fallback painter not restored: " + part.name):
			return

	print("EMBER_KHAN_STOCK_TRANSFORM_PASS poses=%d checks=%d parts=%d" % [pose_count, _checks, PARTS.size()])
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
	RANK_ART.dress(rig, &"ember_khan")
	# Stable names are assigned only on these lab instances. The stock
	# attachment shapes, transforms and sibling order are untouched.
	_name_attachment(head.get_child(head_count), "KhanCrown")
	_name_attachment(torso.get_child(torso_count), "KhanBackFin")
	_name_attachment(torso.get_child(torso_count + 1), "KhanNearFin")
	root.add_child(rig)
	return rig


func _name_attachment(part: Node, label: String) -> void:
	part.name = label
	part.get_child(0).name = label + "Core"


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
	root.content_scale_size = Vector2i(1280, 900)
	root.size = Vector2i(1280, 900)
	var backdrop := ColorRect.new()
	backdrop.color = Color("222028")
	backdrop.size = Vector2(1280, 900)
	root.add_child(backdrop)
	for column in 4:
		var label := Label.new()
		label.text = ["Stock right", "Candidate right", "Stock left", "Candidate left"][column]
		label.position = Vector2(165 + column * 280, 12)
		root.add_child(label)
	for row in 3:
		var ground: float = [270.0, 575.0, 840.0][row]
		var label := Label.new()
		label.text = ["Idle", "Windup", "Attack"][row]
		label.position = Vector2(30, ground - 18)
		root.add_child(label)
		for column in 4:
			var rig := _rig()
			rig.position = Vector2(210 + column * 280, ground)
			rig.scale.x = 1.0 if column < 2 else -1.0
			if column % 2 == 1 and not _expect(atlas.set_enabled(rig, true), "render lab candidate bind"):
				return
			_pose(rig, [&"idle", &"windup", &"attack"][row], [0.2, 0.8, 0.22][row])
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	if not _expect(capture != null and capture.save_png(path) == OK, "render lab capture"):
		return
	print("EMBER_KHAN_ISOLATED_FRAMEBUFFER ", capture.get_size(), " ", path)
	quit()
