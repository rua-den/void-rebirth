extends SceneTree
## Bakes the editable rig scenes warrior_rig.tscn and mage_rig.tscn: the full node hierarchy with
## every node owned by the scene root, plus an AnimationPlayer whose animations are keyed from the
## authoring solver (RigPoseSolver + RigIK). Run again after changing the solver, geometry or
## glyph layout (this overwrites hand edits):
##   godot --headless --path . -s tools/visual/bake_rig_scene.gd

const DIRECTORY := "res://game/presentation/characters/rig"
const STEP: float = 1.0 / 60.0
const IDLE_LENGTH: float = 5.2
const RUN_LENGTH: float = 0.75
const RUN_KEYS: int = 120


func _initialize() -> void:
	var failed: bool = false
	for class_id: StringName in [&"warrior", &"mage"]:
		if not _bake(class_id):
			failed = true
	quit(1 if failed else 0)


func _bake(class_id: StringName) -> bool:
	var root: PlayerRig = RigBuilder.new().build(class_id)
	var nodes: RigNodes = RigNodes.bind(root)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	root.add_child(player)
	var library := AnimationLibrary.new()
	var mage: bool = class_id == &"mage"
	library.add_animation(&"idle", _animation(nodes, true, IDLE_LENGTH, int(IDLE_LENGTH / 0.1), func(t: float) -> RigPose: return RigPoseSolver.idle(class_id, t)))
	library.add_animation(&"run", _animation(nodes, true, RUN_LENGTH, RUN_KEYS, func(t: float) -> RigPose: return RigPoseSolver.run(class_id, t / RUN_LENGTH)))
	var action_length: float = RigPoseSolver.action_duration(class_id)
	library.add_animation(&"cast" if mage else &"attack", _animation(nodes, false, action_length, roundi(action_length / STEP), func(t: float) -> RigPose: return RigPoseSolver.action(class_id, t)))
	library.add_animation(&"hurt", _animation(nodes, false, RigPoseSolver.HURT_DURATION, roundi(RigPoseSolver.HURT_DURATION / STEP), func(t: float) -> RigPose: return RigPoseSolver.hurt(class_id, t)))
	library.add_animation(&"death", _animation(nodes, false, RigPoseSolver.DEATH_DURATION, roundi(RigPoseSolver.DEATH_DURATION / STEP), func(t: float) -> RigPose: return RigPoseSolver.death(class_id, t)))
	library.add_animation(&"dash", _animation(nodes, true, RigPoseSolver.DASH_DURATION, 24, func(t: float) -> RigPose:
		var env: float = RigPoseSolver.envelope(t, RigPoseSolver.DASH_DURATION, 0.08, 0.1)
		return RigPose.mix(RigPoseSolver.idle(class_id, 0.0), RigPoseSolver.dash(class_id), env)))
	player.add_animation_library(&"", library)
	# Leave the saved scene in the neutral idle pose so the editor shows a standing rig.
	RigIK.apply(nodes, RigPoseSolver.idle(class_id, 0.0))
	_set_owner(root, root)
	var packed := PackedScene.new()
	if packed.pack(root) != OK:
		printerr("pack failed for ", class_id)
		return false
	var path: String = "%s/%s_rig.tscn" % [DIRECTORY, class_id]
	var status: int = ResourceSaver.save(packed, path)
	print("baked ", path, " -> ", status)
	root.free()
	return status == OK


func _animation(nodes: RigNodes, looped: bool, length: float, key_count: int, sampler: Callable) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
	var entries: Array[Array] = nodes.entries()
	var tracks: Array[int] = []
	for entry: Array in entries:
		var track: int = anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(track, nodes.track_path(entry))
		anim.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC if looped else Animation.INTERPOLATION_LINEAR)
		anim.value_track_set_update_mode(track, Animation.UPDATE_CONTINUOUS)
		anim.track_set_interpolation_loop_wrap(track, looped)
		tracks.append(track)
	var last: int = key_count if not looped else key_count - 1
	for k: int in range(key_count + 1 if not looped else key_count):
		var t: float = minf(length, length * float(k) / float(key_count))
		RigIK.apply(nodes, sampler.call(t))
		for i: int in entries.size():
			anim.track_insert_key(tracks[i], t, entries[i][0].get(entries[i][1]))
	if last < 0:
		return anim
	return anim


func _set_owner(node: Node, root: Node) -> void:
	for child: Node in node.get_children():
		child.owner = root
		_set_owner(child, root)
