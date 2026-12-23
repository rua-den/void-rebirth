extends SceneTree
## Bakes the editable enemy scenes (swarmer.tscn, grunt.tscn, brute.tscn, warden.tscn): the full
## node hierarchy with every node owned by the scene root plus an AnimationPlayer whose clips are
## keyed from the authoring defs (game/presentation/enemies/rig/def_*.gd). Run again after
## changing a def or the part geometry; this OVERWRITES hand edits made in the editor:
##   godot --headless --path . --import
##   godot --headless --path . -s tools/visual/bake_enemy_scenes.gd

const DIRECTORY := "res://game/presentation/enemies/scenes"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIRECTORY))
	var defs: Array[EnemyDef] = [EnemyDefSwarmer.new(), EnemyDefGrunt.new(), EnemyDefBrute.new(), EnemyDefWarden.new(),
		EnemyDefSpitter.new(), EnemyDefShieldbearer.new(), EnemyDefMatron.new(), EnemyDefColossus.new()]
	# Optional "-- id ..." bakes only those, so existing scenes are not rewritten.
	var only := OS.get_cmdline_user_args()
	var failed: bool = false
	for def: EnemyDef in defs:
		if (only.is_empty() or String(def.id()) in only) and not _bake(def):
			failed = true
	quit(1 if failed else 0)


func _bake(def: EnemyDef) -> bool:
	var root: EnemyRig = def.build()
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	root.add_child(player)
	var library := AnimationLibrary.new()
	for clip: Dictionary in def.clips():
		library.add_animation(clip["name"], _animation(def, clip))
	player.add_animation_library(&"", library)
	# Leave the saved scene in the neutral idle pose so the editor shows a standing enemy.
	def.pose(&"idle", 0.0)
	_set_owner(root, root)
	var packed := PackedScene.new()
	if packed.pack(root) != OK:
		printerr("pack failed for ", def.id())
		return false
	var path: String = "%s/%s.tscn" % [DIRECTORY, def.scene_file()]
	var status: int = ResourceSaver.save(packed, path)
	print("baked ", path, " -> ", status)
	root.free()
	return status == OK


func _animation(def: EnemyDef, clip: Dictionary) -> Animation:
	var looped: bool = clip["loop"]
	var length: float = clip["length"]
	var keys: int = clip["keys"]
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
	var tracks: Array[int] = []
	for entry: Array in def.entries:
		var track: int = anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(track, def.track_path(entry))
		anim.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC if clip["name"] == &"idle" else Animation.INTERPOLATION_LINEAR)
		anim.value_track_set_update_mode(track, Animation.UPDATE_CONTINUOUS)
		anim.track_set_interpolation_loop_wrap(track, looped)
		tracks.append(track)
	var nodes: Array[Node2D] = def.animated_nodes()
	var count: int = keys if looped else keys + 1
	for k: int in count:
		var t: float = minf(length, length * float(k) / float(keys))
		def.pose(clip["name"], t)
		for i: int in def.entries.size():
			anim.track_insert_key(tracks[i], t, nodes[i].get(def.entries[i][1]))
	return anim


func _set_owner(node: Node, root: Node) -> void:
	for child: Node in node.get_children():
		child.owner = root
		_set_owner(child, root)
