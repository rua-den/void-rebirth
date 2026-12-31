extends SceneTree
## Source-independent current host-space inventory. No atlas or source rect is invented.
## Run with pinned Godot: --headless --path . --script tools/visual/w24_rig_mount_inventory.gd -- output.json
const Profiles := [&"charger", &"caster", &"briar_hart", &"weeping_stag", &"phaser", &"rift_keeper", &"lesson_rift", &"herald_of_the_void", &"encounter_rift"]
const R01Motion := preload("res://game/presentation/review/r01/r01_motion.gd")

func _initialize() -> void:
	call_deferred("_run")

func _vec(v: Vector2) -> Array:
	return [snappedf(v.x, 0.00001), snappedf(v.y, 0.00001)]

func _transform(t: Transform2D) -> Array:
	return [_vec(t.x), _vec(t.y), _vec(t.origin)]

func _color(c: Color) -> Array:
	return [snappedf(c.r, 0.00001), snappedf(c.g, 0.00001), snappedf(c.b, 0.00001), snappedf(c.a, 0.00001)]

func _walk(rig: EnemyRig, node: Node, address: String, rows: Array) -> void:
	if node is Node2D and node != rig:
		var n := node as Node2D
		var row := {"address": address, "path": String(rig.get_path_to(n)), "name": String(n.name),
			"parent_path": String(rig.get_path_to(n.get_parent())), "dynamic": n.owner == null,
			"local_transform": _transform(n.transform), "host_transform": _transform(rig.rig_transform(n)),
			"visible": n.visible, "visible_in_tree": n.is_visible_in_tree(), "z_index": n.z_index}
		if n is EnemyPart:
			var p := n as EnemyPart
			var polygon: Array = []
			for point: Vector2 in p.points:
				polygon.append(_vec(point))
			var bounds: Array = []
			for point: Vector2 in p.bounds_points():
				bounds.append(_vec(point))
			row.merge({"paint": true, "shape": int(p.shape), "paintable": p.shape != EnemyPart.Shape.NONE,
				"in_silhouette": p.in_silhouette, "enrage_only": p.enrage_only, "tone_exempt": p.tone_exempt,
				"points": polygon, "bounds_points": bounds, "radius": p.radius, "width": p.width,
				"color": _color(p.color), "rim": _color(p.rim), "has_part_atlas": p.has_part_atlas()})
		else:
			row["paint"] = false
		rows.append(row)
	for i: int in node.get_child_count():
		_walk(rig, node.get_child(i), address + "/" + str(i), rows)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Expected output JSON path")
		quit(2)
		return
	var records := {}
	for profile: StringName in Profiles:
		var view := EnemyView.new()
		view.configure(ActorRef.create(1, 1), profile, R01Motion.Mode.STOCK, false)
		root.add_child(view)
		view.set_process(false)
		var rig := view.rig()
		var rows: Array = []
		_walk(rig, rig, "", rows)
		var feet: Array = []
		for foot: NodePath in rig.foot_nodes:
			feet.append(String(foot))
		records[String(profile)] = {"host_scene": rig.scene_file_path, "exact_profile": String(rig.enemy_id), "foot_nodes": feet,
			"nodes": rows}
		view.free()
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null:
		push_error("Could not open inventory output")
		quit(2)
		return
	file.store_string(JSON.stringify({"schema_version": 1, "coordinate_space": "existing Godot stock rig; no source atlas rectangles", "profiles": records}, "", true, true) + "\n")
	file.close()
	print("W24_RIG_MOUNT_INVENTORY PASS profiles=", Profiles.size())
	quit(0)
