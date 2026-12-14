extends "res://tools/visual/warrior_atlas_pilot/atlas_rig.gd"
## Visual-only re-skin of the existing sword, bow and gauntlet sockets.
const GEAR := preload("res://tools/visual/warrior_atlas_pilot/new_gear.png")
const GEAR_MAP := "res://tools/visual/warrior_atlas_pilot/new_gear.json"
var gear_texture: Texture2D = GEAR
var _gear_sprites: Dictionary = {}
var _gear_data: Dictionary
var _string_top: Vector2
var _string_bottom: Vector2

func _ready() -> void:
	super._ready()
	_gear_data = JSON.parse_string(FileAccess.get_file_as_string(GEAR_MAP))
	_mount_sprite("sword", _weapon)
	_mount_sprite("bow", _bow)
	_mount_sprite("glove_r", _gloves[0])
	_mount_sprite("glove_l", _gloves[1])
	_gear_sprites["sword"].z_index = -1
	_gear_sprites["bow"].z_index = -1
	var ends: Array = _gear_data["bow"]["string_tip_offsets"]
	_string_top = Vector2(ends[0][0],ends[0][1])
	_string_bottom = Vector2(ends[1][0],ends[1][1])
	_string.default_color = Color("#9b7eb5")
	_string.width = 2.5
	_string.antialiased = true
	for child: Node in _bow.get_children():
		if child is CanvasItem and child != _string and child != _gear_sprites["bow"]:
			child.hide()
	for glove: Node2D in _gloves:
		for child: Node in glove.get_children():
			if child is Polygon2D:
				child.hide()

func _mount_sprite(key: String, host: Node2D) -> void:
	var data: Dictionary = _gear_data[key]
	var rect: Array = data["rect"]
	var grip: Array = data["grip"]
	var factor: Array = data["scale"]
	var tex := AtlasTexture.new()
	tex.atlas = gear_texture
	tex.region = Rect2(rect[0], rect[1], rect[2], rect[3])
	tex.filter_clip = true
	var piece := Sprite2D.new()
	piece.name = key
	piece.texture = tex
	piece.centered = false
	piece.offset = -Vector2(grip[0],grip[1])
	piece.rotation_degrees = float(data["rotation"])
	piece.scale = Vector2(factor[0],factor[1])
	host.add_child(piece)
	_gear_sprites[key] = piece

func sample_equipment(pose: Dictionary, gear: String, draw_weight: float = 0.0) -> void:
	super.sample_equipment(pose,gear,draw_weight)
	if _gear_sprites.is_empty():
		return
	var sword_show := gear in ["sword","sword_shield"]
	_gear_sprites["sword"].visible = sword_show
	for i: int in mini(4,_sword_parts.size()):
		_sword_parts[i].hide()
	if gear=="bow":
		var rest := (_string_top+_string_bottom)*0.5
		var draw_hand := _bow.to_local(_mounts["main_hand"].global_position)
		_string.points = PackedVector2Array([_string_top,rest.lerp(draw_hand,clampf(draw_weight,0.0,1.0)),_string_bottom])

func atlas_grip_delta(key: String) -> float:
	var sprite: Sprite2D = _gear_sprites[key]
	# The sprite's declared painted grip lies at -offset in its texture rect.
	var drawn_grip := sprite.offset + (-sprite.offset)
	return sprite.to_global(drawn_grip).distance_to((sprite.get_parent() as Node2D).global_position)
