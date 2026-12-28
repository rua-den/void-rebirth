extends Node2D
## The ribbon a swung weapon or fist leaves in the air. It only watches the displayed rig: while a
## strike plays and the tip moves fast, the edge from hand to tip is remembered for a moment.
## A fixed ring of samples, no nodes; it empties itself when the rig dies, turns or goes away.

const Batch := preload("res://game/presentation/enemies/rig/enemy_shape_batch.gd")
const LiveRig := preload("res://game/presentation/characters/live/live_player_rig.gd")
const SAMPLES: int = 14
const LIFE: float = 0.13
## Tip speed in pixels per second below which a strike leaves no ribbon.
const MIN_SPEED: float = 420.0
const COLORS: Dictionary = {&"curved_sword": Color("c28cff"), &"saber": Color("7ee9e2"), &"hammer": Color("f3b55e"), &"claws": Color("ff885c"),
	&"knuckle_dusters": Color("ffd467"),
	&"sword": VoidTokens.LANTERN_AMBER, &"gloves": VoidTokens.LANTERN_AMBER, &"dagger": VoidTokens.ENEMY_EYE}
const _FIST_HALF: float = 7.0

var family: StringName = &""
var reduced: bool = false
var _rig: LiveRig
var _hands := PackedVector2Array()
var _tips := PackedVector2Array()
var _ages := PackedFloat32Array()
var _paused: bool = false
var _rate: float = 1.0
var _facing: float = 0.0


func _init() -> void:
	process_priority = 10 # After the rig has posed this frame.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive


func bind(rig: LiveRig) -> void:
	if rig != _rig:
		_rig = rig
		clear()


func set_clock(paused: bool, speed: int) -> void:
	_paused = paused
	_rate = 1.0 if speed <= 1 else 1.25 if speed == 2 else 1.75


func clear() -> void:
	_hands.clear()
	_tips.clear()
	_ages.clear()
	queue_redraw()


func sample_count() -> int:
	return _ages.size()


func _process(delta: float) -> void:
	if _paused:
		return
	for i: int in range(_ages.size() - 1, -1, -1):
		_ages[i] += delta * _rate
		if _ages[i] >= LIFE:
			_ages.remove_at(i)
			_hands.remove_at(i)
			_tips.remove_at(i)
			queue_redraw()
	if _rig == null or not is_instance_valid(_rig) or not COLORS.has(family) or _rig.is_dead():
		return
	if _rig.facing_direction() != _facing:
		_facing = _rig.facing_direction()
		clear()
	if _rig.resolved_action_pose_time() < 0.0:
		return
	var weapon := _rig.anchor(&"WeaponAnchor")
	if weapon == null:
		return
	var to_here := get_global_transform().affine_inverse()
	var hand: Vector2 = to_here * weapon.global_position
	var tip: Vector2 = hand
	if family not in V101W2WeaponVisuals.PAIRED_FAMILIES:
		tip = to_here * weapon.to_global(Vector2(118.0 if family in [&"sword", &"saber", &"curved_sword", &"hammer"] else 62.0, 0.0))
	var fast: bool = _tips.is_empty() or tip.distance_to(_tips[-1]) > MIN_SPEED * delta
	if not fast:
		return
	if _ages.size() >= SAMPLES:
		_ages.remove_at(0)
		_hands.remove_at(0)
		_tips.remove_at(0)
	_ages.append(0.0)
	_hands.append(hand)
	_tips.append(tip)
	queue_redraw()


func _draw() -> void:
	if _ages.size() < 3:
		return
	var color: Color = COLORS[family]
	var light: float = 0.45 if reduced else 1.0
	for i: int in _ages.size() - 1:
		var a0: float = (1.0 - _ages[i] / LIFE) * 0.75 * light
		var a1: float = (1.0 - _ages[i + 1] / LIFE) * 0.75 * light
		var inner0: Vector2 = _hands[i].lerp(_tips[i], 0.62)
		var inner1: Vector2 = _hands[i + 1].lerp(_tips[i + 1], 0.62)
		var outer0: Vector2 = _tips[i]
		var outer1: Vector2 = _tips[i + 1]
		if family in V101W2WeaponVisuals.PAIRED_FAMILIES:
			var across: Vector2 = (outer1 - outer0).normalized().orthogonal() * _FIST_HALF
			inner0 -= across * (1.0 - _ages[i] / LIFE)
			inner1 -= across * (1.0 - _ages[i + 1] / LIFE)
			outer0 += across * (1.0 - _ages[i] / LIFE)
			outer1 += across * (1.0 - _ages[i + 1] / LIFE)
			Batch.quad_shaded(self, inner0, inner1, outer1, outer0, Color(color, a0), Color(color, a1), Color(color, a1), Color(color, a0))
			continue
		Batch.quad_shaded(self, inner0, inner1, outer1, outer0, Color(color, 0.0), Color(color, 0.0), Color(color, a1), Color(color, a0))
		var rim0: Vector2 = outer0.lerp(inner0, 0.22)
		var rim1: Vector2 = outer1.lerp(inner1, 0.22)
		Batch.quad_shaded(self, rim0, rim1, outer1, outer0, Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, a1), Color(1, 1, 1, a0))
