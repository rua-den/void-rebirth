class_name StickmanRig
extends Node2D
## Shared, articulated player drawing. Each limb is a transform-driven rounded link;
## class identity is separate helmet/body/weapon gear attached to stable anchors.

enum Pose { IDLE, RUN, ATTACK, DASH, CAST }

const _INK := Color("101218")
const _SLATE := Color("8d929d")
const _BONE := Color("e8e4dc")
const _WARRIOR := Color("d9a441")
const _MAGE := Color("5fa8ff")
const _ICE := Color("b8ddff")


class StickLink extends Node2D:
	var length: float = 12.0
	var thickness: float = 7.0

	func _draw() -> void:
		var end := Vector2(length, 0.0)
		draw_line(Vector2.ZERO, end, Color("080a0f"), thickness + 2.0, true)
		draw_line(Vector2.ZERO, end, _INK, thickness, true)
		draw_line(Vector2(0.0, -1.5), Vector2(length, -1.5), _SLATE, 1.0, true)
		for point: Vector2 in [Vector2.ZERO, end]:
			draw_circle(point, thickness * 0.5 + 1.0, Color("080a0f"))
			draw_circle(point, thickness * 0.5, _INK)
			draw_circle(point + Vector2(-0.8, -1.0), 0.55, _SLATE)


class GearGlyph extends Node2D:
	var class_id: StringName = &"warrior"
	var slot: StringName = &"helmet"

	func _draw() -> void:
		if slot == &"helmet":
			_draw_head_gear()
		elif slot == &"body":
			_draw_body_gear()

	func _closed(points: PackedVector2Array) -> PackedVector2Array:
		var result := points.duplicate()
		if not result.is_empty():
			result.append(result[0])
		return result

	func _draw_head_gear() -> void:
		if class_id == &"warrior":
			var cap := PackedVector2Array([
				Vector2(-8.0, -3.0), Vector2(-7.0, -10.0), Vector2(-2.0, -13.0),
				Vector2(5.0, -12.0), Vector2(9.0, -7.0), Vector2(8.0, -1.0),
				Vector2(3.0, -4.0), Vector2(-2.0, -3.0)
			])
			draw_colored_polygon(cap, _WARRIOR)
			draw_polyline(_closed(cap), _INK, 2.2, true)
			draw_line(Vector2(-6.0, -2.0), Vector2(8.0, -2.0), _INK, 2.0, true)
			draw_line(Vector2(1.0, -10.0), Vector2(5.0, -9.0), Color("f4c766"), 1.1, true)
		else:
			var hood := PackedVector2Array([
				Vector2(-8.0, 1.0), Vector2(-9.0, -5.0), Vector2(-5.0, -11.0),
				Vector2(1.0, -14.0), Vector2(8.0, -10.0), Vector2(11.0, -4.0),
				Vector2(7.0, 3.0), Vector2(5.0, -2.0), Vector2(-2.0, -4.0)
			])
			draw_colored_polygon(hood, _INK)
			draw_polyline(_closed(hood), _MAGE, 1.8, true)
			draw_line(Vector2(-7.0, -4.0), Vector2(-4.0, -9.0), _ICE, 1.0, true)

	func _draw_body_gear() -> void:
		if class_id == &"warrior":
			var pauldron := PackedVector2Array([
				Vector2(2.0, -4.0), Vector2(7.0, -7.0), Vector2(13.0, -4.0),
				Vector2(14.0, 1.0), Vector2(10.0, 5.0), Vector2(4.0, 3.0)
			])
			draw_colored_polygon(pauldron, _WARRIOR)
			draw_polyline(_closed(pauldron), _INK, 2.0, true)
			draw_line(Vector2(7.0, -3.0), Vector2(11.0, -2.0), Color("f4c766"), 1.1, true)
			draw_line(Vector2(-3.0, 3.0), Vector2(4.0, 10.0), _WARRIOR, 1.4, true)
		else:
			var mantle := PackedVector2Array([
				Vector2(-6.0, -4.0), Vector2(-1.0, -7.0), Vector2(5.0, -5.0),
				Vector2(9.0, 1.0), Vector2(5.0, 8.0), Vector2(-5.0, 7.0),
				Vector2(-9.0, 2.0)
			])
			draw_colored_polygon(mantle, _INK)
			draw_polyline(_closed(mantle), _MAGE, 1.8, true)
			draw_line(Vector2(-2.0, -3.0), Vector2(2.0, 4.0), _ICE, 1.0, true)


class HeadGlyph extends Node2D:
	var class_id: StringName = &"warrior"

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 8.2, Color("080a0f"))
		draw_circle(Vector2.ZERO, 7.1, _INK)
		var face := PackedVector2Array([
			Vector2(-3.0, -4.0), Vector2(3.0, -4.0), Vector2(6.0, -1.0),
			Vector2(5.0, 4.0), Vector2(1.0, 6.0), Vector2(-4.0, 3.0)
		])
		draw_colored_polygon(face, _BONE)
		draw_circle(Vector2(3.2, -0.5), 0.8, _INK)


class WeaponGlyph extends Node2D:
	var class_id: StringName = &"warrior"

	func _closed(points: PackedVector2Array) -> PackedVector2Array:
		var result := points.duplicate()
		if not result.is_empty():
			result.append(result[0])
		return result

	func _draw() -> void:
		if class_id == &"warrior":
			var blade := PackedVector2Array([
				Vector2(-2.0, -2.0), Vector2(4.0, -26.0), Vector2(8.0, -32.0),
				Vector2(8.0, -24.0), Vector2(2.0, 1.0)
			])
			draw_colored_polygon(blade, _WARRIOR)
			draw_polyline(_closed(blade), _INK, 1.8, true)
			draw_line(Vector2(-4.0, -1.0), Vector2(5.0, 2.0), _INK, 3.2, true)
			draw_line(Vector2(1.0, 1.0), Vector2(-3.0, 7.0), _INK, 3.5, true)
			draw_line(Vector2(1.0, 1.0), Vector2(-2.0, 6.0), _WARRIOR, 1.1, true)
		else:
			draw_line(Vector2(0.0, 0.0), Vector2(3.0, -14.0), Color("080a0f"), 5.0, true)
			var crystal := PackedVector2Array([
				Vector2(3.0, -20.0), Vector2(7.0, -16.0), Vector2(4.0, -10.0),
				Vector2(0.0, -13.0), Vector2(0.0, -18.0)
			])
			draw_line(Vector2(0.0, 0.0), Vector2(3.0, -14.0), _MAGE, 2.1, true)
			draw_colored_polygon(crystal, _MAGE)
			draw_polyline(_closed(crystal), _INK, 1.6, true)
			draw_line(Vector2(2.0, -19.0), Vector2(4.0, -15.0), _ICE, 1.2, true)


var actor_ref: ActorRef = ActorRef.none()
var class_id: StringName = &"warrior"
var current_pose: int = Pose.IDLE
var display_scale: float = 1.0
var _facing: float = 1.0

var _body_anchor: Node2D
var _head_anchor: Node2D
var _weapon_anchor: Node2D
var _ankle_anchors: Array[Node2D] = []
var _links: Dictionary = {}
var _base_angles: Dictionary = {}
var _last_position: Vector2 = Vector2.ZERO
var _has_last_position: bool = false
var _last_tick: int = -1
var _move_hold: float = 0.0
var _pose_elapsed: float = 0.0
var _pose_duration: float = 0.0
var _clock: float = 0.0
var _preview_mode: bool = false


func configure(p_actor_ref: ActorRef, p_class_id: StringName) -> void:
	actor_ref = p_actor_ref.duplicate_ref()
	class_id = p_class_id
	_build_rig()
	_reset_pose()
	_apply_facing()


func set_display_scale(factor: float) -> void:
	display_scale = maxf(0.01, factor)
	_apply_facing()


func visual_height() -> float:
	if _head_anchor == null or _ankle_anchors.size() < 2:
		return body_height()
	var top_y: float = to_local(_head_anchor.global_position).y - 14.0
	var weapon_top_offset: float = -20.0 if class_id == &"mage" else -32.0
	if _weapon_anchor != null:
		top_y = minf(top_y, to_local(_weapon_anchor.global_position).y + weapon_top_offset)
	return (_feet_bottom_y() - top_y) * display_scale


func body_height() -> float:
	if _head_anchor == null or _ankle_anchors.size() < 2:
		return 0.0
	var head_top: float = to_local(_head_anchor.global_position).y - 14.0
	return (_feet_bottom_y() - head_top) * display_scale


func _feet_bottom_y() -> float:
	var ankle_y: float = -INF
	for ankle: Node2D in _ankle_anchors:
		ankle_y = maxf(ankle_y, to_local(ankle.global_position).y)
	# The foot stroke is 7px wide and its toe sits 2px below the ankle anchor.
	return ankle_y + 5.5


func observe_snapshot(actor: ActorSnapshot, generation: int, tick: int) -> void:
	if actor == null or actor_ref.is_none() or not actor.actor.equals(actor_ref):
		return
	if generation != actor_ref.generation:
		return
	position = actor.position
	if _has_last_position and tick != _last_tick:
		var displacement: Vector2 = actor.position - _last_position
		if displacement.length_squared() > 0.0025:
			_move_hold = 0.16
			if current_pose == Pose.IDLE or current_pose == Pose.RUN:
				current_pose = Pose.RUN
			if absf(displacement.x) > 0.01:
				_facing = -1.0 if displacement.x < 0.0 else 1.0
				_apply_facing()
	_last_position = actor.position
	_last_tick = tick
	_has_last_position = true


func play_combat_action(p_actor_ref: ActorRef) -> bool:
	if actor_ref.is_none() or not actor_ref.equals(p_actor_ref):
		return false
	_preview_mode = false
	_set_pose(Pose.CAST if class_id == &"mage" else Pose.ATTACK)
	return true


## QA hook for a visual preview only. DASH here does not move or alter the simulation.
func preview_pose(pose_name: StringName) -> bool:
	var poses: Dictionary = {
		&"idle": Pose.IDLE, &"run": Pose.RUN, &"attack": Pose.ATTACK,
		&"dash": Pose.DASH, &"cast": Pose.CAST
	}
	if not poses.has(pose_name):
		return false
	_preview_mode = true
	_set_pose(int(poses[pose_name]))
	return true


func _process(delta: float) -> void:
	_clock += delta
	if not _preview_mode:
		_move_hold = maxf(0.0, _move_hold - delta)
	if current_pose == Pose.RUN and _move_hold <= 0.0 and not _preview_mode:
		current_pose = Pose.IDLE
	if current_pose == Pose.ATTACK or current_pose == Pose.CAST or current_pose == Pose.DASH:
		_pose_elapsed += delta
		if _preview_mode and _pose_duration > 0.0:
			_pose_elapsed = fposmod(_pose_elapsed, _pose_duration)
		elif _pose_elapsed >= _pose_duration:
			current_pose = Pose.RUN if _move_hold > 0.0 else Pose.IDLE
	_apply_pose()


func _set_pose(pose: int) -> void:
	current_pose = pose
	_pose_elapsed = 0.0
	_pose_duration = 0.52 if pose == Pose.CAST else 0.4
	_apply_pose()


func _reset_pose() -> void:
	current_pose = Pose.IDLE
	_pose_elapsed = 0.0
	_pose_duration = 0.0
	_move_hold = 0.0
	_preview_mode = false
	_clock = 0.0
	_has_last_position = false
	_last_tick = -1
	_last_position = Vector2.ZERO
	_facing = 1.0
	_apply_facing()
	_apply_pose()


func _apply_pose() -> void:
	if _links.is_empty():
		return
	var run_wave: float = sin(_clock * 17.0) if current_pose == Pose.RUN else 0.0
	var attack_wave: float = sin(PI * clampf(_pose_elapsed / maxf(0.001, _pose_duration), 0.0, 1.0))
	var dash_wave: float = sin(PI * clampf(_pose_elapsed / maxf(0.001, _pose_duration), 0.0, 1.0))
	var idle_wave: float = sin(_clock * 3.5)
	var attack: bool = current_pose == Pose.ATTACK
	var casting: bool = current_pose == Pose.CAST
	var dashing: bool = current_pose == Pose.DASH
	var running: bool = current_pose == Pose.RUN
	_links["torso"].rotation = _base_angles["torso"] - 0.10 * idle_wave + (-0.18 * attack_wave if attack else 0.0) + (-0.44 * dash_wave if dashing else 0.0)
	_links["arm_back"].rotation = _base_angles["arm_back"] + (run_wave * 0.48 if running else 0.0) + (0.65 * attack_wave if attack else 0.0) + (-0.75 * attack_wave if casting else 0.0)
	_links["forearm_back"].rotation = _base_angles["forearm_back"] + (run_wave * 0.6 if running else 0.0) + (-0.55 * attack_wave if attack else 0.0) + (0.35 * attack_wave if casting else 0.0)
	_links["arm_front"].rotation = _base_angles["arm_front"] + (-run_wave * 0.5 if running else 0.0) + (-1.3 * attack_wave if attack else 0.0) + (-0.85 * attack_wave if casting else 0.0) + (0.22 * dash_wave if dashing else 0.0)
	_links["forearm_front"].rotation = _base_angles["forearm_front"] + (-run_wave * 0.55 if running else 0.0) + (1.75 * attack_wave if attack else 0.0) + (0.75 * attack_wave if casting else 0.0)
	_links["thigh_back"].rotation = _base_angles["thigh_back"] + (run_wave * 0.75 if running else 0.0) + (0.35 * dash_wave if dashing else 0.0)
	_links["calf_back"].rotation = _base_angles["calf_back"] + (maxf(0.0, -run_wave) * 0.75 if running else 0.0) + (-0.85 * dash_wave if dashing else 0.0)
	_links["thigh_front"].rotation = _base_angles["thigh_front"] + (-run_wave * 0.75 if running else 0.0) + (-0.5 * dash_wave if dashing else 0.0)
	_links["calf_front"].rotation = _base_angles["calf_front"] + (maxf(0.0, run_wave) * 0.75 if running else 0.0) + (0.9 * dash_wave if dashing else 0.0)
	_body_anchor.position.y = -41.0 + idle_wave * 0.7 + (dash_wave * 1.8 if dashing else 0.0)
	queue_redraw()


func _build_rig() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.free()
	_links.clear()
	_base_angles.clear()
	_named_anchors.clear()
	_head_anchor = null
	_weapon_anchor = null
	_ankle_anchors.clear()

	# Body and hip provide stable joint anchors; all limbs are hierarchical local transforms.
	_body_anchor = Node2D.new()
	_body_anchor.name = "BodyAnchor"
	_body_anchor.position = Vector2(0.0, -41.0)
	add_child(_body_anchor)
	var torso := _create_link(_body_anchor, "Torso", Vector2.ZERO, 18.0, 8.0, PI * 0.5)
	_links["torso"] = torso.link
	_base_angles["torso"] = PI * 0.5
	var hip: Node2D = torso.tip
	hip.name = "HipAnchor"

	# Two articulated legs, each with a named knee and ankle anchor.
	_build_leg(hip, "Back", 0.43, -0.6, 10.5, 10.0, -1)
	_build_leg(hip, "Front", -0.57, 0.35, 10.5, 10.0, 1)

	# Arms with shoulder, elbow and hand anchors. Weapon is a separate hand-mounted glyph.
	_build_arm(_body_anchor, "Back", Vector2(-4.0, 4.0), -2.75, 1.45, 11.5, 11.0)
	var front_arm: Dictionary = _build_arm(_body_anchor, "Front", Vector2(4.0, 4.0), -0.65, 1.35, 12.0, 11.5)
	_weapon_anchor = front_arm.hand
	if class_id == &"mage":
		_weapon_anchor = _get_anchor("BackHand")
	var weapon := WeaponGlyph.new()
	weapon.name = "WeaponGear"
	weapon.class_id = class_id
	_weapon_anchor.add_child(weapon)
	weapon.queue_redraw()

	# Torso and head gear are attached at independent named anchors.
	var body_gear := GearGlyph.new()
	body_gear.name = "BodyGear"
	body_gear.slot = &"body"
	body_gear.class_id = class_id
	_body_anchor.add_child(body_gear)
	_head_anchor = Node2D.new()
	_head_anchor.name = "HeadAnchor"
	_head_anchor.position = Vector2(0.0, -12.0)
	_body_anchor.add_child(_head_anchor)
	var head := HeadGlyph.new()
	head.name = "Head"
	head.class_id = class_id
	_head_anchor.add_child(head)
	var helmet := GearGlyph.new()
	helmet.name = "HelmetGear"
	helmet.slot = &"helmet"
	helmet.class_id = class_id
	_head_anchor.add_child(helmet)
	for node: Node in [body_gear, head, helmet]:
		node.queue_redraw()


func _build_leg(hip: Node2D, side: String, thigh_angle: float, calf_local_angle: float, thigh_len: float, calf_len: float, foot_direction: float) -> void:
	var upper: Dictionary = _create_link(hip, side + "Thigh", Vector2.ZERO, thigh_len, 7.4, thigh_angle)
	var knee: Node2D = upper.tip
	knee.name = side + "KneeAnchor"
	var lower: Dictionary = _create_link(knee, side + "Calf", Vector2.ZERO, calf_len, 6.8, calf_local_angle)
	var ankle: Node2D = lower.tip
	ankle.name = side + "AnkleAnchor"
	_ankle_anchors.append(ankle)
	var foot := FootGlyph.new()
	foot.name = side + "Foot"
	foot.direction = foot_direction
	ankle.add_child(foot)
	foot.queue_redraw()
	_links["thigh_" + side.to_lower()] = upper.link
	_links["calf_" + side.to_lower()] = lower.link
	_base_angles["thigh_" + side.to_lower()] = thigh_angle
	_base_angles["calf_" + side.to_lower()] = calf_local_angle


class FootGlyph extends Node2D:
	var direction: float = 1.0

	func _draw() -> void:
		var heel := Vector2.ZERO
		var toe := Vector2(direction * 7.0, 2.0)
		draw_line(heel, toe, Color("080a0f"), 7.0, true)
		draw_line(heel, toe, _INK, 5.0, true)
		draw_line(heel + Vector2(0.0, -1.3), toe + Vector2(0.0, -1.3), _SLATE, 0.8, true)


func _build_arm(parent: Node2D, side: String, shoulder_pos: Vector2, upper_angle: float, forearm_angle: float, upper_len: float, forearm_len: float) -> Dictionary:
	var upper: Dictionary = _create_link(parent, side + "UpperArm", shoulder_pos, upper_len, 7.0, upper_angle)
	var elbow: Node2D = upper.tip
	elbow.name = side + "ElbowAnchor"
	var forearm: Dictionary = _create_link(elbow, side + "Forearm", Vector2.ZERO, forearm_len, 6.4, forearm_angle)
	var hand: Node2D = forearm.tip
	hand.name = side + "Hand"
	_links["arm_" + side.to_lower()] = upper.link
	_links["forearm_" + side.to_lower()] = forearm.link
	_base_angles["arm_" + side.to_lower()] = upper_angle
	_base_angles["forearm_" + side.to_lower()] = forearm_angle
	if side == "Back":
		_set_anchor_reference("BackHand", hand)
	return {"link": upper.link, "elbow": elbow, "forearm": forearm.link, "hand": hand}


var _named_anchors: Dictionary = {}


func _set_anchor_reference(anchor_name: String, anchor: Node2D) -> void:
	_named_anchors[anchor_name] = anchor


func _get_anchor(anchor_name: String) -> Node2D:
	return _named_anchors.get(anchor_name) as Node2D


func _apply_facing() -> void:
	scale = Vector2(_facing * display_scale, display_scale)


func _create_link(parent: Node2D, link_name: String, origin: Vector2, length: float, thickness: float, angle: float) -> Dictionary:
	var anchor := Node2D.new()
	anchor.name = link_name + "Anchor"
	anchor.position = origin
	parent.add_child(anchor)
	var link := StickLink.new()
	link.name = link_name
	link.length = length
	link.thickness = thickness
	anchor.add_child(link)
	link.rotation = angle
	var tip := Node2D.new()
	tip.name = link_name + "Tip"
	tip.position = Vector2(length, 0.0)
	link.add_child(tip)
	link.queue_redraw()
	return {"anchor": anchor, "link": link, "tip": tip}
