extends AnimatedSprite2D
## Review visual layer only: no actor motion/state/timing/simulation writes.
var config:Dictionary
var props:Dictionary
func _ready() -> void:
	var folder:=scene_file_path.get_base_dir()
	config=JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("gear.json")))
	for id in config.props:
		var desc:Dictionary=config.props[id]
		var s=Sprite2D.new()
		s.texture=load(folder.path_join(desc.sprite).simplify_path())
		s.centered=false
		s.offset=-Vector2(desc.source_grip[0],desc.source_grip[1])
		s.scale=Vector2.ONE*float(desc.native_scale)
		# Keep props on the body layer: negative global Z would hide behind the arena.
		s.show_behind_parent = int(desc.z_index) < 0
		add_child(s);props[id]=s
	frame_changed.connect(_sync)
	animation_changed.connect(_sync)
	_sync()
func _sync() -> void:
	if not config.has("clip_to_keys") or not config.clip_to_keys.has(String(animation)):
		return
	var seq:Array=config.clip_to_keys[String(animation)]
	if frame<0 or frame>=seq.size():return
	for id in props:
		var p:Dictionary=config.props[id].frames[seq[frame]]
		props[id].position=Vector2(p.position[0],p.position[1])
		props[id].rotation_degrees=float(p.angle_deg)
