extends AnimatedSprite2D
## Props use the validated body keys in the feet-local coordinate space.

var _clips: Dictionary
var _props: Dictionary


func set_attachments(gear: Dictionary) -> void:
	_clips = gear["clips"]
	for id: String in gear["props"]:
		var desc: Dictionary = gear["props"][id]
		var prop := Sprite2D.new()
		prop.name = id
		prop.texture = desc["texture"]
		prop.centered = false
		prop.offset = -desc["grip"]
		prop.scale = Vector2.ONE * desc["scale"]
		# An absolute negative Z would disappear behind the arena.
		prop.show_behind_parent = desc["behind"]
		add_child(prop)
		_props[prop] = desc["frames"]
	frame_changed.connect(_sync)
	animation_changed.connect(_sync)
	_sync()


func _sync() -> void:
	var sequence: Array = _clips[String(animation)]
	var key: String = sequence[frame]
	for prop: Sprite2D in _props:
		var pose: Dictionary = _props[prop][key]
		prop.position = Vector2(pose["position"][0], pose["position"][1])
		prop.rotation_degrees = float(pose["angle_deg"])
