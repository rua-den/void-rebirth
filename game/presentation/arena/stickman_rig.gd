class_name StickmanRig
extends Node2D
## Shared, articulated player drawing. Each limb is a transform-driven rounded link;
## class identity is separate helmet/body/weapon gear attached to stable anchors.

enum Pose { IDLE, RUN, ATTACK, DASH, CAST }

const Parts = preload("res://game/presentation/characters/gear/stickman_parts.gd")

var actor_ref: ActorRef = ActorRef.none()
var class_id: StringName = &"warrior"
var current_pose: int = Pose.IDLE
var display_scale: float = 1.0
var _facing: float = 1.0

var _body_anchor: Node2D
var _head_anchor: Node2D
var _weapon_anchor: Node2D
var _mantle: Node2D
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
var _presentation_paused: bool = false
var _presentation_speed: int = 1


func configure(p_actor_ref: ActorRef, p_class_id: StringName, use_atlas: bool = true) -> void:
	actor_ref = p_actor_ref.duplicate_ref()
	class_id = p_class_id
	_build_rig()
	if use_atlas and ResourceLoader.exists(Parts.ATLAS_PATH) and ResourceLoader.exists(Parts.ATLAS_LAYOUT):
		var layout: Resource = load(Parts.ATLAS_LAYOUT)
		_apply_armor_atlas(load(Parts.ATLAS_PATH) as Texture2D, layout.get_meta(&"regions", []))
	_reset_pose()
	_apply_facing()


func set_display_scale(factor: float) -> void:
	display_scale = maxf(0.01, factor)
	_apply_facing()


func visual_height() -> float:
	if _head_anchor == null or _ankle_anchors.size() < 2:
		return body_height()
	var top_y: float = to_local(_head_anchor.global_position).y - 14.0
	if _weapon_anchor != null:
		var tip: Vector2 = Parts.WeaponGlyph.STAFF_TIP if class_id == &"mage" else Parts.WeaponGlyph.BLADE_TIP
		top_y = minf(top_y, to_local(_weapon_anchor.to_global(tip)).y)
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


func set_presentation_clock(paused: bool, speed: int) -> void:
	_presentation_paused = paused
	_presentation_speed = speed


func _process(frame_delta: float) -> void:
	if _presentation_paused:
		return
	var delta: float = frame_delta * _presentation_speed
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
	_mantle.rotation = idle_wave * 0.04 + run_wave * 0.12 + (attack_wave * 0.17 if attack else 0.0)
	queue_redraw()


func _draw() -> void:
	if current_pose not in [Pose.ATTACK, Pose.CAST] or _weapon_anchor == null:
		return
	var phase := clampf(_pose_elapsed / _pose_duration, 0.0, 1.0)
	var opacity := smoothstep(0.0, 0.13, phase) * (1.0 - smoothstep(0.35, 0.8, phase))
	if opacity <= 0.0:
		return
	if current_pose == Pose.ATTACK:
		var sweep := Vector2(4, -29)
		var angle := lerpf(-1.4, 0.65, phase)
		draw_arc(sweep, 27, angle - 1.05, angle, 14, Color(0.91, 0.32, 0.10, opacity * 0.35), 4.5, true)
		draw_arc(sweep, 27, angle - 0.88, angle, 14, Color(1.0, 0.76, 0.39, opacity), 1.4, true)
	else:
		var crystal := to_local(_weapon_anchor.to_global(Parts.WeaponGlyph.STAFF_TIP))
		var radius := lerpf(4.0, 13.0, phase)
		draw_circle(crystal, radius, Color(0.28, 0.52, 1.0, opacity * 0.19), true, -1.0, true)
		draw_arc(crystal, radius, -1.5, 3.2, 16, Color(0.61, 0.91, 1.0, opacity), 1.0, true)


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
	var mantle := Parts.MantleGlyph.new()
	mantle.name = "Mantle"
	mantle.class_id = class_id
	_body_anchor.add_child(mantle)
	_mantle = mantle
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
	var weapon := Parts.WeaponGlyph.new()
	weapon.name = "WeaponGear"
	weapon.class_id = class_id
	_weapon_anchor.add_child(weapon)
	weapon.queue_redraw()

	# Torso and head gear are attached at independent named anchors.
	var body_gear := Parts.GearGlyph.new()
	body_gear.name = "BodyGear"
	body_gear.slot = &"body"
	body_gear.class_id = class_id
	_body_anchor.add_child(body_gear)
	_head_anchor = Node2D.new()
	_head_anchor.name = "HeadAnchor"
	_head_anchor.position = Vector2(0.0, -12.0)
	_body_anchor.add_child(_head_anchor)
	var head := Parts.HeadGlyph.new()
	head.name = "Head"
	head.class_id = class_id
	_head_anchor.add_child(head)
	var helmet := Parts.GearGlyph.new()
	helmet.name = "HelmetGear"
	helmet.slot = &"helmet"
	helmet.class_id = class_id
	_head_anchor.add_child(helmet)
	for node: Node in [body_gear, head, helmet]:
		node.queue_redraw()


func _apply_armor_atlas(texture: Texture2D, layout: Array) -> void:
	if layout.size() != Parts.ATLAS_PARTS.size() * 2:
		return
	for child: Node in find_children("*", "Node2D", true, false):
		if child is Parts.Glyph:
			var slot: int = Parts.atlas_slot(child.name, class_id)
			if slot < 0:
				continue
			var source: Rect2 = layout[slot]
			child.atlas = texture
			child.atlas_source = source
			var local := (source.position - Parts.atlas_region(slot).position) / Parts.ATLAS_RASTER_SCALE - Parts.ATLAS_ORIGIN
			child.atlas_destination = Rect2(local, source.size / Parts.ATLAS_RASTER_SCALE)


func _build_leg(hip: Node2D, side: String, thigh_angle: float, calf_local_angle: float, thigh_len: float, calf_len: float, foot_direction: float) -> void:
	var upper: Dictionary = _create_link(hip, side + "Thigh", Vector2.ZERO, thigh_len, 7.4, thigh_angle)
	var knee: Node2D = upper.tip
	knee.name = side + "KneeAnchor"
	var lower: Dictionary = _create_link(knee, side + "Calf", Vector2.ZERO, calf_len, 6.8, calf_local_angle)
	var ankle: Node2D = lower.tip
	ankle.name = side + "AnkleAnchor"
	_ankle_anchors.append(ankle)
	var foot := Parts.FootGlyph.new()
	foot.name = side + "Foot"
	foot.direction = foot_direction
	foot.accent = Parts.BLUE if class_id == &"mage" else Parts.GOLD
	ankle.add_child(foot)
	foot.queue_redraw()
	_links["thigh_" + side.to_lower()] = upper.link
	_links["calf_" + side.to_lower()] = lower.link
	_base_angles["thigh_" + side.to_lower()] = thigh_angle
	_base_angles["calf_" + side.to_lower()] = calf_local_angle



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
	var link := Parts.StickLink.new()
	link.accent = Parts.BLUE if class_id == &"mage" else Parts.GOLD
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
