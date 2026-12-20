@tool
class_name EnemyRig
extends Node2D
## Root of an enemy scene (swarmer.tscn, grunt.tscn, brute.tscn, warden.tscn). Holds the gait and
## UI contract as exported properties and the per-actor look (tone, hit flash, enrage) that every
## EnemyPart reads. The joints, art and AnimationPlayer clips live in the saved scene: open it in
## the Godot editor to edit them. EnemyView instances the scene and samples its clips.

@export var enemy_id: StringName = &"grunt"
## HP bar width above the head (px).
@export var bar_width: float = 38.0
@export var shadow_radius: Vector2 = Vector2(25.0, 6.5)
## Distance travelled per full walk cycle (two steps), in rig pixels.
@export var cycle_length: float = 30.0
## Fraction of a leg's cycle spent planted.
@export_range(0.3, 0.9) var duty: float = 0.6
## Peak foot lift of the swing leg (px); the walk clip is baked from these gait numbers.
@export var lift: float = 6.0
## Phase offset of every walking foot (one entry per leg).
@export var leg_phases: PackedFloat32Array = PackedFloat32Array([0.0, 0.5])
## Foot (ankle) joints in leg order; their rig-local positions drive the no-slide measurement.
@export var foot_nodes: Array[NodePath] = []
## Rest position of each ankle relative to the rig origin (stance centre), for the gait model.
@export var leg_rest_x: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])

var flash: float = 0.0
var enrage: float = 0.0
var tone: float = 0.0
## Level of detail set by the EnemyLayer from the crowd size: 0 full, 1 reduced, 2 minimal.
## Only the cosmetic extras change (feathered outlines, rim lights, glow rings); the silhouette,
## fill colours and pose are identical at every level.
var detail: int = 0
var hue: float = 0.0

var _parts: Array[EnemyPart] = []
var _limbs: Array[EnemyPart] = []
var _parts_ready: bool = false
var _light_tick: int = 0


func parts() -> Array[EnemyPart]:
	if not _parts_ready:
		_parts.clear()
		_limbs.clear()
		for node: Node in find_children("*", "EnemyPart", true, false):
			var part := node as EnemyPart
			_parts.append(part)
			if part.shape == EnemyPart.Shape.LIMB and part.rim.a > 0.0:
				_limbs.append(part)
		_parts_ready = true
	return _parts


func shade(c: Color) -> Color:
	var toned: Color = c.lightened(tone) if tone >= 0.0 else c.darkened(-tone)
	if hue != 0.0:
		toned = Color.from_hsv(fposmod(toned.h + hue, 1.0), toned.s, toned.v, toned.a)
	return toned.lerp(Color(1.0, 1.0, 1.0, c.a), flash * 0.85)


## Sets the runtime look; redraws the parts only when it actually changed.
func set_look(p_flash: float, p_enrage: float, p_tone: float, p_hue: float) -> void:
	if is_equal_approx(p_flash, flash) and is_equal_approx(p_enrage, enrage) and p_tone == tone and p_hue == hue:
		return
	flash = p_flash
	enrage = p_enrage
	tone = p_tone
	hue = p_hue
	for part: EnemyPart in parts():
		if part.shape != EnemyPart.Shape.NONE:
			part.queue_redraw()


func set_detail(level: int) -> void:
	level = clampi(level, 0, 2)
	if level == detail:
		return
	detail = level
	for part: EnemyPart in parts():
		if part.shape != EnemyPart.Shape.NONE:
			part.queue_redraw()


## Called after a pose was written to the joints: re-lights swinging limbs.
func refresh_light() -> void:
	_light_tick += 1
	if _light_tick % 3 != 1:
		return
	parts()
	for limb: EnemyPart in _limbs:
		limb.update_light(rig_transform(limb))


## Transform of `node` relative to this rig (works outside the scene tree, ignores the facing mirror).
func rig_transform(node: Node2D) -> Transform2D:
	var xf: Transform2D = Transform2D.IDENTITY
	var cursor: Node = node
	while cursor != null and cursor != self:
		if cursor is Node2D:
			xf = (cursor as Node2D).transform * xf
		cursor = cursor.get_parent()
	return xf


func foot_node(i: int) -> Node2D:
	if i < 0 or i >= foot_nodes.size():
		return null
	return get_node_or_null(foot_nodes[i]) as Node2D


## Idle-pose silhouette in rig-local (unmirrored) space. Parts marked enrage_only or
## in_silhouette=false are skipped.
func silhouette() -> Rect2:
	var box := Rect2()
	var have: bool = false
	for part: EnemyPart in parts():
		if part.shape == EnemyPart.Shape.NONE or part.enrage_only or not part.in_silhouette or not part.visible:
			continue
		var to_rig: Transform2D = rig_transform(part)
		for p: Vector2 in part.bounds_points():
			var q: Vector2 = to_rig * p
			if not have:
				box = Rect2(q, Vector2.ZERO)
				have = true
			else:
				box = box.expand(q)
	return box
