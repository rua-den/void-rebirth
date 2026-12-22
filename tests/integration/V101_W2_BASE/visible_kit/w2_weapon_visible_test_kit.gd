class_name V101W2VisibleWeaponKit
extends Control
## Isolated editor/test audition. It owns one fixture body and no simulation,
## loadout transaction, timer, damage path, save, or production scene binding.

const Looks = preload("res://game/presentation/characters/gear/v101_w2_weapon_visuals.gd")
const Body = preload("res://game/presentation/characters/live/live_equipment_rig.gd")
const Sampler = preload("res://game/presentation/characters/live/live_motion_sampler.gd")
## Fixture-only toolbar entries; the production UI shows only the equipped weapon's skills.
const FAMILY_TITLES: Array = [[&"sword", "Kiếm"], [&"slingshot", "Ná"], [&"wand", "Đũa phép"], [&"gloves", "Găng tay"], [&"dagger", "Dao găm"]]

@onready var _toolbar: HBoxContainer = %Toolbar
@onready var _stage: Control = %ActorSpace
@onready var _icon: TextureRect = %InventoryIcon
@onready var _source_label: Label = %ArtSource
@onready var _name_label: Label = %FamilyName
@onready var _side_label: Label = %Side
@onready var _flip_button: Button = %Flip

var _body: Body
var _pose: Dictionary = {}
var _buttons: Dictionary = {}
var _candidate_sprites: Array[Sprite2D] = []
var _shown_sprites: Array[Sprite2D] = []
var _shown_parts: Array[String] = []
var _family: StringName = &""
var _left: bool = false
var _readiness: Looks.Readiness = Looks.Readiness.UNAVAILABLE
var _art_error: String = ""


func _ready() -> void:
	var group := ButtonGroup.new()
	for entry: Array in FAMILY_TITLES:
		var choice := Button.new()
		choice.text = String(entry[1])
		choice.toggle_mode = true
		choice.button_group = group
		choice.pressed.connect(select_family.bind(entry[0]))
		_toolbar.add_child(choice)
		_toolbar.move_child(choice, _toolbar.get_child_count() - 2)
		_buttons[entry[0]] = choice
	_flip_button.pressed.connect(flip_facing)
	var motion := Sampler.new()
	if not motion.load_library():
		_art_error = "Không tải được pose gốc; chưa thể xem vị trí cầm."
		_source_label.text = _art_error
		for button: Button in _buttons.values():
			button.disabled = true
		_flip_button.disabled = true
		return
	_pose = motion.sample("none", 0.0, 0.0, 0.0, "", 0.0)
	if _pose.is_empty():
		_art_error = "Pose gốc không khả dụng."
		_source_label.text = _art_error
		for button: Button in _buttons.values():
			button.disabled = true
		_flip_button.disabled = true
		return
	_body = Body.new()
	_body.name = "KaneFixtureBody"
	_stage.add_child(_body)
	_stage.resized.connect(_place_actor)
	_place_actor()
	select_family(&"sword")


func select_family(family: StringName) -> bool:
	var look := Looks.find_look(Looks.trial_template_id(family), family, &"weapon")
	if _body == null or look == null:
		return false
	_family = family
	_readiness = look.readiness
	_art_error = ""
	_clear_art()
	var button: Button = _buttons[family]
	button.set_pressed_no_signal(true)
	_name_label.text = button.text
	match look.readiness:
		Looks.Readiness.SEALED_W1:
			if _show_sealed(look):
				_source_label.text = "Art W1 đã duyệt\n" + look.art_name
			else:
				_fail_art("Không xác minh được art W1; không dùng art thay thế.")
		Looks.Readiness.RUNTIME_W2:
			if _show_runtime(look):
				_source_label.text = "Art W2 đang dùng\n" + look.art_name
			else:
				_fail_art("Không xác minh được art W2; không dùng art thay thế.")
		Looks.Readiness.REVIEW_ONLY:
			if _show_candidate(look):
				_source_label.text = "Mẫu xem thử, chưa duyệt lắp\n" + look.art_name
			else:
				_fail_art("Thiếu hoặc sai dữ liệu mẫu; không dùng art thay thế.")
		_:
			_fail_art("Chưa có art đúng dòng Ná; không dùng mẫu Cung.")
	return true


func flip_facing() -> void:
	if _body == null:
		return
	_left = not _left
	_body.set_facing_left(_left)
	_side_label.text = "Quay trái" if _left else "Quay phải"


func fixture_body() -> Body:
	return _body


func fixture_family() -> StringName:
	return _family


func fixture_readiness() -> Looks.Readiness:
	return _readiness


func shown_sprites() -> Array[Sprite2D]:
	return _shown_sprites.duplicate()


func shown_part_ids() -> Array[String]:
	return _shown_parts.duplicate()


func shown_icon() -> Texture2D:
	return _icon.texture


func art_error() -> String:
	return _art_error


func _place_actor() -> void:
	if _body == null:
		return
	var stage_scale := clampf(minf((_stage.size.x - 12.0) / 395.0,
		(_stage.size.y - 12.0) / 420.0), 0.18, 0.65)
	_body.scale = Vector2.ONE * stage_scale
	_body.position = Vector2(_stage.size.x * 0.5, _stage.size.y * 0.75)


func _clear_art() -> void:
	for sprite: Sprite2D in _candidate_sprites:
		sprite.hide()
		sprite.get_parent().remove_child(sprite)
		sprite.queue_free()
	_candidate_sprites.clear()
	_shown_sprites.clear()
	_shown_parts.clear()
	_icon.texture = null
	_body.apply_looks(GearDisplay.from_equipment({}))
	_body.sample_equipment(_pose, "none")


func _fail_art(detail: String) -> void:
	_clear_art()
	_readiness = Looks.Readiness.UNAVAILABLE
	_art_error = detail
	_source_label.text = detail


func _show_sealed(look: Looks.Look) -> bool:
	var native := Looks.W1_LOOKS.find_look(look.sealed_template_id)
	if native.is_empty():
		return false
	_body.apply_looks(GearDisplay.from_equipment({"weapon": {"template_id": String(look.sealed_template_id)}}))
	_body.sample_equipment(_pose, String(native["loadout"]))
	var sprite := _body.registered_weapon_sprite()
	if sprite == null or sprite.texture == null or not sprite.visible:
		return false
	_icon.texture = native["icon"]
	_shown_sprites.append(sprite)
	_shown_parts.append("sealed_" + String(look.family_id))
	return true


func _show_runtime(look: Looks.Look) -> bool:
	var registered := Looks.registered_trial(look)
	if registered.is_empty():
		return false
	_body.apply_looks(GearDisplay.from_equipment({"weapon": {"template_id": String(look.template_id),
		"weapon_family": String(look.family_id), "slot_id": "weapon"}}))
	_body.sample_equipment(_pose, String(registered.get("loadout", look.family_id)))
	match look.family_id:
		&"slingshot":
			_shown_sprites.append(_body.slingshot_fork())
			_shown_parts.append("fork")
		&"gloves":
			_shown_sprites.assign(_body.registered_glove_sprites())
			_shown_parts.assign(["glove_r", "glove_l"])
		_:
			_shown_sprites.append(_body.registered_weapon_sprite())
			_shown_parts.append(String(look.family_id))
	if _shown_sprites.is_empty():
		return false
	for sprite: Sprite2D in _shown_sprites:
		if sprite == null or sprite.texture == null or not sprite.visible:
			return false
	_icon.texture = registered["icon"]
	return _icon.texture != null


func _show_candidate(look: Looks.Look) -> bool:
	var candidate := look.candidate
	var raw: Variant = _read_pinned_manifest(candidate)
	if raw == null:
		return false
	var atlas := _read_pinned_png(candidate["root"] + "atlas.png", candidate["atlas_sha"])
	var icon := _read_pinned_png(candidate["root"] + "icon.png", candidate["icon_sha"])
	if (atlas == null or icon == null or icon.get_size() != Vector2i(128, 128)
			or _pair(raw.get("atlas_size")) != Vector2(atlas.get_size())):
		return false
	var pieces := _verify_parts(raw["parts"], candidate["mounts"], atlas.get_size())
	if pieces.is_empty():
		return false
	var pixels := ImageTexture.create_from_image(atlas)
	_icon.texture = ImageTexture.create_from_image(icon)
	for part: Dictionary in pieces:
		var sprite := Sprite2D.new()
		sprite.name = String(part.id)
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var region := AtlasTexture.new()
		region.atlas = pixels
		region.region = part.region
		region.filter_clip = true
		sprite.texture = region
		sprite.offset = -Vector2(part.pivot)
		sprite.rotation_degrees = part.rotation
		sprite.scale = part.draw_scale
		sprite.z_index = 5 if part.layer == "weapon_front" else -1
		var mount := _body.mount_node(part.mount)
		mount.add_child(sprite)
		_candidate_sprites.append(sprite)
		_shown_sprites.append(sprite)
		_shown_parts.append(String(part.id))
	return true


func _read_pinned_manifest(candidate: Dictionary) -> Variant:
	var file: String = candidate["root"] + "manifest.json"
	if FileAccess.get_sha256(file) != candidate["manifest_sha"]:
		return null
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if (not raw is Dictionary or raw.get("asset_id") != candidate["asset_id"]
			or raw.get("registration_status") != "candidate" or not raw.get("parts") is Array
			or raw.get("atlas_sha256") != candidate["atlas_sha"]):
		return null
	return raw


func _verify_parts(source: Array, expected: Dictionary, atlas_size: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	for value: Variant in source:
		if not value is Dictionary:
			return []
		if value.get("role") == "icon":
			continue
		var id := String(value.get("part_id", ""))
		if value.get("role") != "gear" or not expected.has(id) or seen.has(id):
			return []
		seen[id] = true
		var mount := String(value.get("mount_id", ""))
		var layer := String(value.get("layer_role", ""))
		if ([mount, layer] != expected[id] or value.get("mirror_policy") != "rig_once"
				or _body.mount_node(mount) == null):
			return []
		var region := _rect(value.get("rect"))
		var pivot := _pair(value.get("pivot_px"))
		var scale_value := _pair(value.get("scale"))
		var rotation: Variant = value.get("rotation_deg")
		if (not region.has_area() or not Rect2(Vector2.ZERO, Vector2(atlas_size)).encloses(region)
				or not Rect2(Vector2.ZERO, region.size).has_point(pivot)
				or not scale_value.is_finite() or scale_value.x <= 0.0 or scale_value.y <= 0.0
				or not _number(rotation) or not is_finite(float(rotation))):
			return []
		out.append({"id": id, "mount": mount, "layer": layer, "region": region,
			"pivot": pivot, "draw_scale": scale_value, "rotation": float(rotation)})
	if out.size() != expected.size():
		return []
	return out


static func _read_pinned_png(path: String, sha: String) -> Image:
	if FileAccess.get_sha256(path) != sha:
		return null
	var image := Image.new()
	if image.load(path) != OK or image.is_empty() or image.get_format() != Image.FORMAT_RGBA8:
		return null
	return image


static func _number(value: Variant) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT]


static func _pair(value: Variant) -> Vector2:
	if not value is Array or value.size() != 2 or not _number(value[0]) or not _number(value[1]):
		return Vector2.INF
	return Vector2(float(value[0]), float(value[1]))


static func _rect(value: Variant) -> Rect2:
	if not value is Array or value.size() != 4:
		return Rect2()
	for n: Variant in value:
		if not _number(n) or not is_finite(float(n)) or not is_equal_approx(float(n), roundf(float(n))):
			return Rect2()
	return Rect2(float(value[0]), float(value[1]), float(value[2]), float(value[3]))
