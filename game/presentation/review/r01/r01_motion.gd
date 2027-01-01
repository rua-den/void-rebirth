extends RefCounted
## Discrete pose keys driven by the existing enemy presentation clocks.

enum Mode { COMMAND_LINE, STOCK, STILL, MOTION }

const ROOT := "res://assets/review/r01/motion/"
const IDS: Array[StringName] = [
	&"grunt", &"swarmer", &"brute", &"spitter", &"shieldbearer",
	&"hollow_warden", &"mire_matron", &"quarry_colossus",
]
const LIVING_HEAD_TOP := {
	&"swarmer": 55.0, &"grunt": 86.0, &"brute": 169.0, &"spitter": 94.0,
	&"shieldbearer": 112.0, &"hollow_warden": 197.0, &"mire_matron": 143.0,
	&"quarry_colossus": 253.0,
}
const CONTACT_END := 0.55
# Body pages pack four square cells per row. Match gear keys to the cells even
# when an exported resource assigns a different internal subresource ID.
const CELL_KEYS: Array[String] = [
	"idle_a", "idle_b", "walk_a", "walk_b", "walk_c", "walk_d", "attack_load",
	"attack_contact", "attack_settle", "hurt", "death_a", "death_b",
]
const CELL_WIDTH := {
	&"swarmer": 256, &"grunt": 256, &"brute": 384, &"spitter": 256,
	&"shieldbearer": 384, &"hollow_warden": 512, &"mire_matron": 384,
	&"quarry_colossus": 512,
}
const BODY_CLIPS := {&"idle": 2, &"walk": 4, &"attack": 3, &"hurt": 3, &"death": 3}
# New poses occupy unused actor-specific cells; index 12 remains the authored
# windup/enrage for the actors that have one.
const IDLE_MID_CELLS := {&"grunt": 12, &"quarry_colossus": 13}
const WINDUP_IDS := [&"spitter", &"shieldbearer", &"mire_matron", &"quarry_colossus"]
const PROP_IDS := {
	&"grunt": ["grunt-cleaver"],
	&"hollow_warden": ["hollow_warden-sword"],
	&"shieldbearer": ["shieldbearer-shield", "shieldbearer-pole"],
}
const PROP_DRIVER := ROOT + "r01_attached_props.gd"

static var _scenes: Dictionary[StringName, PackedScene] = {}
static var _gear: Dictionary = {}
static var _failed: Dictionary = {}


static func mode_for(args: PackedStringArray) -> Mode:
	if args.has("--stock-actor-art"):
		return Mode.STOCK
	if args.has("--r01-enemy-motion"):
		return Mode.MOTION
	if args.has("--r01-actor-art"):
		return Mode.STILL
	return Mode.STOCK


static func create(id: StringName) -> AnimatedSprite2D:
	if _failed.has(id):
		return null
	if id not in IDS:
		_fail(id, "no motion registration")
		return null
	var scene: PackedScene = _scenes.get(id)
	var first_bind := scene == null
	var folder := ROOT.path_join(String(id))
	if first_bind:
		var path := folder.path_join("candidate.tscn")
		if not ResourceLoader.exists(path, "PackedScene"):
			_fail(id, "candidate scene unavailable")
			return null
		scene = ResourceLoader.load(path, "PackedScene") as PackedScene
		if scene == null or not scene.can_instantiate():
			_fail(id, "candidate scene failed to load")
			return null
	var node := scene.instantiate()
	if node == null:
		_fail(id, "candidate scene could not instantiate")
		return null
	var sprite := node as AnimatedSprite2D
	if first_bind:
		var error := _validate(id, folder, sprite)
		if not error.is_empty():
			node.free()
			_fail(id, error)
			return null
		_scenes[id] = scene
	if _gear.has(id):
		sprite.call("set_attachments", _gear[id])
	sprite.name = "R01Art"
	sprite.stop()
	return sprite


static func _fail(id: StringName, reason: String) -> void:
	_failed[id] = true
	push_warning("R01 enemy motion for %s is unavailable: %s" % [id, reason])


static func _validate(id: StringName, folder: String, sprite: AnimatedSprite2D) -> String:
	if sprite == null or sprite.centered or not sprite.offset.is_finite() or sprite.get_child_count() != 0:
		return "invalid candidate scene root or feet pivot"
	if sprite.animation != &"idle" or sprite.frame != 0 or not sprite.autoplay.is_empty():
		return "invalid initial candidate pose"
	var frames := sprite.sprite_frames
	var expected := BODY_CLIPS.duplicate()
	expected[&"idle"] = _expected_keys(&"idle", id).size()
	if id in WINDUP_IDS:
		expected[&"windup"] = 2
	if id == &"hollow_warden":
		expected[&"enrage"] = 2
	if frames == null or frames.get_animation_names().size() != expected.size():
		return "missing or unexpected body animations"
	var body_keys: Dictionary = {}
	for clip: StringName in expected:
		if not frames.has_animation(clip) or frames.get_frame_count(clip) != expected[clip]:
			return "invalid body animation %s" % clip
		var keys: Array[String] = []
		for i in frames.get_frame_count(clip):
			var cell := frames.get_frame_texture(clip, i) as AtlasTexture
			if cell == null or cell.atlas == null or cell.atlas.resource_path != folder.path_join("atlas.png"):
				return "missing body atlas cell for %s/%d" % [clip, i]
			var rect := Rect2(Vector2.ZERO, cell.atlas.get_size())
			if not cell.region.has_area() or not rect.encloses(cell.region):
				return "out-of-bounds atlas cell for %s/%d" % [clip, i]
			var key := _body_key(id, cell.region)
			if key.is_empty():
				return "invalid body key for %s/%d" % [clip, i]
			keys.append(key)
		if keys != _expected_keys(clip, id):
			return "unexpected body key order for %s" % clip
		body_keys[String(clip)] = keys
	var driver: Script = sprite.get_script()
	if id not in PROP_IDS:
		return "" if driver == null else "unexpected attachment driver"
	if driver == null or driver.resource_path != PROP_DRIVER or not sprite.has_method("set_attachments"):
		return "missing attachment driver"
	var gear_path := folder.path_join("gear.json")
	if not FileAccess.file_exists(gear_path):
		return "attachment grip map unavailable"
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(gear_path))
	var gear := _validated_gear(id, raw, body_keys)
	if gear.is_empty():
		return "missing or invalid attachment or grip registration"
	_gear[id] = gear
	return ""


static func _body_key(id: StringName, region: Rect2) -> String:
	var width: int = CELL_WIDTH[id]
	var cell := region.position / float(width)
	if region.size != Vector2(width, width) or cell != cell.floor() or cell.x >= 4.0:
		return ""
	var index := int(cell.y) * 4 + int(cell.x)
	if index >= 0 and index < CELL_KEYS.size():
		return CELL_KEYS[index]
	if IDLE_MID_CELLS.has(id) and index == IDLE_MID_CELLS[id]:
		return "idle_mid"
	if index == CELL_KEYS.size():
		if id == &"hollow_warden":
			return "enrage"
		if id in WINDUP_IDS:
			return "windup"
	return ""


static func _expected_keys(clip: StringName, id: StringName = &"") -> Array:
	match clip:
		&"idle":
			if IDLE_MID_CELLS.has(id):
				return ["idle_a", "idle_mid", "idle_b", "idle_mid"]
			return CELL_KEYS.slice(0, 2)
		&"walk": return CELL_KEYS.slice(2, 6)
		&"attack": return CELL_KEYS.slice(6, 9)
		&"hurt": return ["idle_a", "hurt", "idle_a"]
		&"death": return ["idle_a", "death_a", "death_b"]
		&"windup", &"enrage": return ["idle_a", String(clip)]
	return []


## Validate every map entry and preload its prop before mounting any part of the actor.
static func _validated_gear(id: StringName, raw: Variant, body_keys: Dictionary) -> Dictionary:
	if not raw is Dictionary or raw.get("actor") != String(id):
		return {}
	var clips: Variant = raw.get("clip_to_keys")
	var props: Variant = raw.get("props")
	var required: Array = PROP_IDS[id]
	if not clips is Dictionary or clips.size() != body_keys.size() or not props is Dictionary or props.size() != required.size():
		return {}
	var keys: Dictionary = {}
	for clip: String in body_keys:
		var sequence: Variant = clips.get(clip)
		if not sequence is Array or sequence != body_keys[clip]:
			return {}
		for key: String in sequence:
			keys[key] = true
	var props_with_textures: Dictionary = {}
	for prop_id: String in required:
		var desc: Variant = props.get(prop_id)
		var basename := prop_id + ".png"
		if not desc is Dictionary or desc.get("sprite") != "../equipment/" + basename:
			return {}
		var path := ROOT.path_join("equipment").path_join(basename)
		var texture: Texture2D
		if ResourceLoader.exists(path, "Texture2D"):
			texture = ResourceLoader.load(path, "Texture2D") as Texture2D
		var grip: Variant = desc.get("source_grip")
		if texture == null or not _valid_pair(grip) or not Rect2(Vector2.ZERO, texture.get_size()).has_point(Vector2(grip[0], grip[1])):
			return {}
		var scale: Variant = desc.get("native_scale")
		var layer: Variant = desc.get("z_index")
		var poses: Variant = desc.get("frames")
		if not _valid_number(scale) or scale <= 0 or not _valid_number(layer) or not poses is Dictionary or poses.size() != keys.size():
			return {}
		for key: String in keys:
			var pose: Variant = poses.get(key)
			if not pose is Dictionary or not _valid_pair(pose.get("position")) or not _valid_number(pose.get("angle_deg")):
				return {}
		props_with_textures[prop_id] = {
			"texture": texture, "grip": Vector2(grip[0], grip[1]), "scale": float(scale),
			"behind": layer < 0, "frames": poses,
		}
	return {"clips": clips, "props": props_with_textures}


static func _valid_pair(value: Variant) -> bool:
	return value is Array and value.size() == 2 and _valid_number(value[0]) and _valid_number(value[1])


static func _valid_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func apply(s: AnimatedSprite2D, idle_phase: float, stride_phase: float, moving: float, attack: float, hurt: float, burst: float, death: float, windup: float, preparing: bool) -> void:
	var clip: StringName = &"idle"
	var frame: int = int(fposmod(idle_phase, 1.0) * float(s.sprite_frames.get_frame_count(&"idle")))
	if death >= 0.0:
		clip = &"death"
		frame = 0 if death < 0.10 else (1 if death < 0.52 else 2)
	elif burst >= 0.0 and s.sprite_frames.has_animation(&"enrage"):
		clip = &"enrage"
		frame = 0 if burst < 0.10 else 1
	elif hurt >= 0.0:
		clip = &"hurt"
		frame = 1 if hurt < 0.72 else 2
	elif windup >= 0.0 and s.sprite_frames.has_animation(&"windup"):
		clip = &"windup"
		frame = 0 if windup < 0.15 else 1
	elif attack >= 0.0:
		# The existing hit or windup release starts the contact, not an independent
		# SpriteFrames timer. Legacy hit-only actors cannot show a pre-impact load.
		clip = &"attack"
		frame = 1 if attack < CONTACT_END else 2
	elif preparing:
		clip = &"attack"
		frame = 0
	elif moving > 0.15:
		clip = &"walk"
		frame = mini(3, int(fposmod(stride_phase, 1.0) * 4.0))
	if s.animation == clip and s.frame == frame:
		return
	s.animation = clip
	s.set_frame_and_progress(frame, 0.0)
	if s.has_method("sync_attachments"):
		s.call("sync_attachments")
