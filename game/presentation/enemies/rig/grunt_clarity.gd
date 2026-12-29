extends Node2D
## Optional Grunt paint on the existing animation sockets. Registration comes
## from the reviewed R01 cutout sheet. Units are pixels at four per world unit.
const SHEET := "res://assets/enemies/clarity/grunt.png"
const BLADE := "res://assets/enemies/clarity/cleaver.png"
const SURFACE := preload("res://game/presentation/enemies/rig/grunt_clarity.gdshader")
const PROP_SCALE := 0.073783916840 # 28 world units to the furthest opaque pixel.
const PROP_INDEX := 15
# Socket, atlas cell, pivot. Back-to-front order with cleaver behind the fist.
const PARTS := [
	[^"Body/Pelvis/Torso", 3, Vector2(172, 120)], # cape_back
	[^"Body/Pelvis/BackThigh", 7, Vector2(128, 72)], # far_thigh
	[^"Body/Pelvis/BackThigh/BackCalf", 8, Vector2(128, 72)], # far_calf
	[^"Body/Pelvis/BackThigh/BackCalf/BackFoot", 9, Vector2(128, 100)], # far_foot
	[^"Body/Pelvis/Torso/Shoulders/BackArm", 4, Vector2(128, 72)], # far_upperarm
	[^"Body/Pelvis/Torso/Shoulders/BackArm/BackFore", 5, Vector2(128, 72)], # far_forearm
	[^"Body/Pelvis/Torso/Shoulders/BackArm/BackFore/BackFist", 6, Vector2(128, 128)], # far_fist
	[^"Body/Pelvis/FrontThigh", 13, Vector2(128, 72)], # near_thigh
	[^"Body/Pelvis/FrontThigh/FrontCalf", 14, Vector2(128, 72)], # near_calf
	[^"Body/Pelvis/FrontThigh/FrontCalf/FrontFoot", 15, Vector2(128, 100)], # near_foot
	[^"Body/Pelvis", 2, Vector2(128, 96)], # pelvis
	[^"Body/Pelvis/Torso", 1, Vector2(104, 192)], # torso
	[^"Body/Pelvis/Torso/Shoulders/Head", 0, Vector2(128, 128)], # hood_head
	[^"Body/Pelvis/Torso/Shoulders/FrontArm", 10, Vector2(128, 72)], # near_upperarm
	[^"Body/Pelvis/Torso/Shoulders/FrontArm/FrontFore", 11, Vector2(128, 72)], # near_forearm
	[^"Body/Pelvis/Torso/Shoulders/FrontArm/FrontFore/Cleaver", -1, Vector2(110, 166)],
	[^"Body/Pelvis/Torso/Shoulders/FrontArm/FrontFore/Cleaver", 12, Vector2(128, 128)], # near_fist
]

var _rig: EnemyRig
var _anchors: Array[Node2D] = []
var _sheet: Texture2D
var _blade: Texture2D
var _surface: ShaderMaterial
var _flash := -1.0


func bind(rig: EnemyRig) -> bool:
	# Load on demand. ResourceLoader shares both textures across the wave.
	_sheet = load(SHEET) as Texture2D
	_blade = load(BLADE) as Texture2D
	if _sheet == null or _blade == null or _sheet.get_size() != Vector2(1024, 1024) or _blade.get_size() != Vector2(480, 234):
		return false
	for part: Array in PARTS:
		var anchor := rig.get_node_or_null(part[0]) as Node2D
		if anchor == null:
			return false
		_anchors.append(anchor)
	_rig = rig
	name = "GruntClarity"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_surface = ShaderMaterial.new()
	_surface.shader = SURFACE
	material = _surface
	_surface.set_shader_parameter("tone", rig.tone)
	_surface.set_shader_parameter("hue_shift", rig.hue)
	sync_pose()
	return true


func sync_pose() -> void:
	if _flash != _rig.flash:
		_flash = _rig.flash
		_surface.set_shader_parameter("flash_amount", _flash)
	queue_redraw()


func _draw() -> void:
	for i in PARTS.size():
		var xf := _rig.transform * _rig.rig_transform(_anchors[i])
		var pivot: Vector2 = PARTS[i][2]
		if i == PROP_INDEX:
			draw_set_transform_matrix(xf * Transform2D(deg_to_rad(108.0), Vector2.ZERO))
			draw_texture_rect(_blade, Rect2(-pivot * PROP_SCALE, _blade.get_size() * PROP_SCALE), false)
			continue
		draw_set_transform_matrix(xf)
		var cell: int = PARTS[i][1]
		var region := Rect2(Vector2(cell % 4, floori(cell / 4.0)) * 256, Vector2(256, 256))
		var offset := Vector2(0, -8) if i == 0 else Vector2.ZERO
		var shade := 0.78 if i >= 1 and i <= 6 else 1.0
		draw_texture_rect_region(_sheet, Rect2(offset - pivot / 4, Vector2(64, 64)), region, Color(shade, shade, shade))
	draw_set_transform_matrix(Transform2D.IDENTITY)
