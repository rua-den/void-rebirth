class_name PlayerRig
extends Node2D
## Shared articulated player rig for both classes. Presentation only: it mirrors authoritative
## snapshots and resolved events, never moves an actor, and never delays or alters a hit.
##
## The node tree and the animations live in warrior_rig.tscn / mage_rig.tscn (open them in the
## Godot editor to edit by hand). At runtime this node instances the class scene, then SAMPLES the
## scene's AnimationPlayer clips: idle, run (seeked by distance travelled, so the stance foot does
## not slide), attack / cast, hurt, death and the preview-only dash. Clips are blended in code and
## secondary motion (cape, hair) is spring driven. Priority: death > hurt > attack/cast >
## locomotion > idle.

enum Pose { IDLE, RUN, ATTACK, DASH, CAST, HURT, DEATH }

const SCENES: Dictionary[StringName, String] = {
	&"warrior": "res://game/presentation/characters/rig/warrior_rig.tscn",
	&"mage": "res://game/presentation/characters/rig/mage_rig.tscn",
}
const RUN_HOLD: float = 0.14
const RUN_ENTER: float = 0.5
const RUN_LEAVE: float = 0.3
const PENDING_TTL: float = 0.3
const PREVIEW_RUN_SPEED: float = 150.0
const SIM_TICKS_PER_SECOND: float = 60.0
## Envelope (fade in, fade out) in seconds used when an action clip is blended over locomotion.
const ACTION_FADE: Vector2 = Vector2(0.05, 0.12)
const HURT_FADE: Vector2 = Vector2(0.025, 0.09)

@export var class_id: StringName = &"warrior"
var actor_ref: ActorRef = ActorRef.none()
var current_pose: int = Pose.IDLE
var display_scale: float = 1.0

var _facing: float = 1.0
var _clock: float = 0.0
var _phase: float = 0.0
var _speed: float = 0.0
var _run_weight: float = 0.0
var _move_hold: float = 0.0
var _last_position: Vector2 = Vector2.ZERO
var _has_last_position: bool = false
var _last_tick: int = -1

var _action_active: bool = false
var _action_t: float = 0.0
var _pending_action: bool = false
var _pending_age: float = 0.0
var _pending_facing: float = 0.0
var _hurt_active: bool = false
var _hurt_t: float = 0.0
var _dead: bool = false
var _death_t: float = 0.0

var _preview_mode: bool = false
var _preview_kind: StringName = &""
var _preview_gap: float = 0.0
var _presentation_paused: bool = false
var _presentation_speed: int = 1

var _cape_swing: float = 0.0
var _cape_vel: float = 0.0
var _hair_swing: float = 0.0
var _hair_vel: float = 0.0
var _prev_lean: float = 0.0
var _slash: PackedVector2Array = PackedVector2Array()

var _gear: Dictionary[StringName, GearDisplay.Entry] = {}
var _anchors: Dictionary[StringName, Node2D] = {}
var _nodes: RigNodes
var _pelvis: Node2D
var _torso: Node2D
var _mantle: RigCapeGlyph
var _helmet: RigHelmetGlyph
var _weapon: RigWeaponGlyph
var _trinket: RigTrinketGlyph
var _fx: RigFxGlyph
var _clips: Dictionary[StringName, Animation] = {}
var _tracks: Dictionary[StringName, PackedInt32Array] = {}
var _vector_flags: Array[bool] = []
var _rest: PackedFloat64Array = PackedFloat64Array()


func configure(p_actor_ref: ActorRef, p_class_id: StringName, _use_atlas: bool = true) -> void:
	actor_ref = p_actor_ref.duplicate_ref()
	class_id = p_class_id
	_build_rig()
	apply_equipment({})
	_reset_pose()
	_apply_facing()


func set_display_scale(factor: float) -> void:
	display_scale = maxf(0.01, factor)
	_apply_facing()


## Public mount lookup: named anchor node (RigSpec.ANCHORS) or null.
func anchor(anchor_name: StringName) -> Node2D:
	return _anchors.get(anchor_name)


## Rig-local (unscaled, unmirrored) position of a node under this rig, plus an optional offset.
func rig_local(node: Node2D, offset: Vector2 = Vector2.ZERO) -> Vector2:
	var xf: Transform2D = Transform2D.IDENTITY
	var cursor: Node = node
	while cursor != null and cursor != self:
		xf = (cursor as Node2D).transform * xf
		cursor = cursor.get_parent()
	return xf * offset


func body_height() -> float:
	var head: Node2D = anchor(&"HeadAnchor")
	if head == null:
		return 0.0
	var top_y: float = rig_local(head).y - RigSpec.HEAD_TOP
	return (_feet_bottom_y() - top_y) * display_scale


## Neutral-height measurement used by V01-AC02: body height under the documented shell fit.
func neutral_height_px(view_scale: float = RigSpec.REFERENCE_VIEW_SCALE) -> float:
	return body_height() * view_scale


func visual_height() -> float:
	var head: Node2D = anchor(&"HeadAnchor")
	if head == null:
		return 0.0
	var top_y: float = rig_local(head).y - RigSpec.HEAD_TOP
	if _weapon != null:
		top_y = minf(top_y, rig_local(anchor(&"WeaponAnchor"), _weapon.tip_offset()).y)
	return (_feet_bottom_y() - top_y) * display_scale


func _feet_bottom_y() -> float:
	var bottom: float = -INF
	for key: StringName in [&"BackAnkleAnchor", &"FrontAnkleAnchor"]:
		var ankle: Node2D = anchor(key)
		if ankle != null:
			bottom = maxf(bottom, rig_local(ankle).y)
	return bottom + RigSpec.ANKLE_H + 0.5


func observe_snapshot(actor: ActorSnapshot, generation: int, tick: int) -> void:
	if actor == null or actor_ref.is_none() or not actor.actor.equals(actor_ref):
		return
	if generation != actor_ref.generation:
		return
	position = actor.position
	if _has_last_position and tick > _last_tick:
		var displacement: Vector2 = actor.position - _last_position
		var distance: float = displacement.length()
		var seconds: float = float(tick - _last_tick) / SIM_TICKS_PER_SECOND
		if distance > RigSpec.MOVE_EPSILON and not _dead:
			_phase = fposmod(_phase + distance / stride_length_world(), 1.0)
			_move_hold = RUN_HOLD
			_speed = lerpf(_speed, distance / seconds, 0.5)
			if _allows_movement_facing() and absf(displacement.x) > 0.01 and absf(displacement.x) > 0.1 * absf(displacement.y):
				var facing: float = -1.0 if displacement.x < 0.0 else 1.0
				if facing != _facing:
					_facing = facing
					_apply_facing()
	_last_position = actor.position
	_last_tick = tick
	_has_last_position = true


## Legacy rigs retain movement-facing behavior; the live adapter latches active actions/hurt.
func _allows_movement_facing() -> bool:
	return true


## Resolved attack (Warrior) or cast (Mage) by this actor. Stale references are rejected.
## Optional direction is a presentation cue, never a simulation aim or timing command.
func play_combat_action(p_actor_ref: ActorRef, requested_facing: float = 0.0) -> bool:
	if not _accepts(p_actor_ref):
		return false
	_preview_mode = false
	_request_action(requested_facing)
	_refresh_pose()
	_apply_pose()
	return true


## Resolved hit on this actor: brief flinch with a knock-back lean.
func play_hurt(p_actor_ref: ActorRef) -> bool:
	if not _accepts(p_actor_ref):
		return false
	_preview_mode = false
	_start_hurt()
	_refresh_pose()
	_apply_pose()
	return true


## Resolved death of this actor: collapse and hold. Noninteractive; reconfigure clears it.
func play_death(p_actor_ref: ActorRef) -> bool:
	if actor_ref.is_none() or not actor_ref.equals(p_actor_ref):
		return false
	_preview_mode = false
	_start_death()
	_refresh_pose()
	_apply_pose()
	return true


func is_dead() -> bool:
	return _dead


func action_elapsed() -> float:
	return _action_t if _action_active else 0.0


func hurt_elapsed() -> float:
	return _hurt_t if _hurt_active else 0.0


## Presentation gait length; the locked live adapter supplies its authored stride.
func stride_length_world() -> float:
	return display_scale * RigSpec.CYCLE_LENGTH


func stride_phase() -> float:
	return _phase


func run_weight() -> float:
	return _run_weight


func has_pending_action() -> bool:
	return _pending_action


## Name of the animation clip in the rig scene that plays for a resolved attack or cast.
func action_clip() -> StringName:
	return &"cast" if class_id == &"mage" else &"attack"


## QA hook for a visual preview only. DASH here does not move or alter the simulation.
func preview_pose(pose_name: StringName) -> bool:
	if not [&"idle", &"run", &"attack", &"dash", &"cast", &"hurt", &"death"].has(pose_name):
		return false
	_clear_actions()
	_preview_mode = true
	_preview_kind = pose_name
	_preview_gap = 0.0
	match pose_name:
		&"attack", &"cast":
			_request_action()
		&"hurt":
			_start_hurt()
		&"death":
			_start_death()
	_refresh_pose()
	_apply_pose()
	return true


func set_presentation_clock(paused: bool, speed: int) -> void:
	_presentation_paused = paused
	_presentation_speed = speed


## Applies the facade read-model `equipment` dict (slot -> {template_id, ...}). Empty or unknown
## entries show the default class look; every call replaces all gear so no stale layer remains.
func apply_equipment(equipment: Dictionary) -> void:
	_gear = GearDisplay.from_equipment(equipment)
	_apply_gear()


func gear_entry(slot: StringName) -> GearDisplay.Entry:
	return _gear.get(slot)


func _process(frame_delta: float) -> void:
	if _presentation_paused:
		return
	var delta: float = frame_delta * _presentation_speed
	_clock += delta
	_step(delta)
	var values: PackedFloat64Array = _compose_values()
	_step_springs(delta, values)
	_apply_pose(values)


func _accepts(p_actor_ref: ActorRef) -> bool:
	return not actor_ref.is_none() and actor_ref.equals(p_actor_ref) and not _dead


func _clear_actions() -> void:
	_action_active = false
	_action_t = 0.0
	_pending_action = false
	_pending_age = 0.0
	_pending_facing = 0.0
	_hurt_active = false
	_hurt_t = 0.0
	_dead = false
	_death_t = 0.0
	_preview_mode = false
	_preview_kind = &""
	_slash.clear()


func _request_action(requested_facing: float = 0.0) -> void:
	var duration: float = _clip_length(action_clip())
	if _hurt_active or (_action_active and _action_t < duration * 0.55):
		_pending_action = true
		_pending_age = 0.0
		# The newest acknowledged action replaces the previous pending cue, including its direction.
		_pending_facing = requested_facing
		return
	_begin_action(requested_facing)


func _begin_action(requested_facing: float) -> void:
	_pending_action = false
	_pending_age = 0.0
	_pending_facing = 0.0
	_action_active = true
	_action_t = 0.0
	_slash.clear()
	if is_finite(requested_facing) and not is_zero_approx(requested_facing):
		_facing = -1.0 if requested_facing < 0.0 else 1.0
		_apply_facing()


func _start_hurt() -> void:
	if _dead:
		return
	if _hurt_active and _hurt_t < _clip_length(&"hurt") * 0.5:
		return
	_hurt_active = true
	_hurt_t = 0.0
	_action_active = false
	_action_t = 0.0
	_slash.clear()


func _start_death() -> void:
	if _dead:
		return
	_dead = true
	_death_t = 0.0
	_hurt_active = false
	_action_active = false
	_pending_action = false
	_pending_age = 0.0
	_pending_facing = 0.0
	_slash.clear()


func _reset_pose() -> void:
	_clear_actions()
	_clock = 0.0
	_phase = 0.0
	_speed = 0.0
	_run_weight = 0.0
	_move_hold = 0.0
	_has_last_position = false
	_last_tick = -1
	_last_position = Vector2.ZERO
	_facing = 1.0
	_cape_swing = 0.0
	_cape_vel = 0.0
	_hair_swing = 0.0
	_hair_vel = 0.0
	_prev_lean = 0.0
	current_pose = Pose.IDLE
	modulate = Color.WHITE
	_apply_facing()
	_apply_pose()


## Advance every presentation timer by `delta` presentation seconds (never simulation time).
func _step(delta: float) -> void:
	var run_target: float = 0.0
	if _preview_mode and _preview_kind == &"run":
		_phase = fposmod(_phase + PREVIEW_RUN_SPEED * delta / stride_length_world(), 1.0)
		_speed = PREVIEW_RUN_SPEED
		run_target = 1.0
	elif not _dead:
		_move_hold = maxf(0.0, _move_hold - delta)
		if _move_hold > 0.0:
			run_target = 1.0
		else:
			_speed = move_toward(_speed, 0.0, 600.0 * delta)
	_run_weight = move_toward(_run_weight, run_target, delta * (12.0 if run_target > _run_weight else 7.0))
	if _pending_action:
		_pending_age += delta
		if _pending_age > PENDING_TTL and (_hurt_active or _action_active):
			_pending_action = false
			_pending_age = 0.0
			_pending_facing = 0.0
	if _action_active:
		_action_t += delta
		if _action_t >= _clip_length(action_clip()):
			_action_active = false
			_action_t = 0.0
			_slash.clear()
			if _pending_action:
				_begin_action(_pending_facing)
	if _hurt_active:
		_hurt_t += delta
		if _hurt_t >= _clip_length(&"hurt"):
			_hurt_active = false
			_hurt_t = 0.0
			if _pending_action:
				_begin_action(_pending_facing)
	if _dead:
		_death_t += delta
	if _preview_mode:
		_step_preview(delta)
	_refresh_pose()


func _step_preview(delta: float) -> void:
	match _preview_kind:
		&"attack", &"cast":
			if not _action_active:
				_preview_gap += delta
				if _preview_gap >= 0.35:
					_preview_gap = 0.0
					_request_action()
		&"hurt":
			if not _hurt_active:
				_preview_gap += delta
				if _preview_gap >= 0.6:
					_preview_gap = 0.0
					_start_hurt()
		&"death":
			if _death_t > _clip_length(&"death") + 1.2:
				_dead = false
				_death_t = 0.0
				_start_death()


func _refresh_pose() -> void:
	if _dead:
		current_pose = Pose.DEATH
	elif _hurt_active:
		current_pose = Pose.HURT
	elif _action_active:
		current_pose = Pose.CAST if class_id == &"mage" else Pose.ATTACK
	elif _preview_mode and _preview_kind == &"dash":
		current_pose = Pose.DASH
	elif current_pose == Pose.RUN:
		current_pose = Pose.IDLE if _run_weight < RUN_LEAVE else Pose.RUN
	else:
		current_pose = Pose.RUN if _run_weight > RUN_ENTER else Pose.IDLE


# --- Clip sampling -------------------------------------------------------------------------

func _clip_length(clip: StringName) -> float:
	var anim: Animation = _clips.get(clip)
	return 1.0 if anim == null else anim.length


## Value vector of `clip` at `time` (looping clips wrap). Missing clips or tracks fall back to the
## rest pose, so a hand-edited scene that drops a track still renders.
func _sample(clip: StringName, time: float) -> PackedFloat64Array:
	var anim: Animation = _clips.get(clip)
	if anim == null:
		return _rest.duplicate()
	var t: float = fposmod(time, anim.length) if anim.loop_mode != Animation.LOOP_NONE else clampf(time, 0.0, anim.length)
	var indices: PackedInt32Array = _tracks[clip]
	var out: PackedFloat64Array = _rest.duplicate()
	var slot: int = 0
	for i: int in _vector_flags.size():
		var track: int = indices[i]
		if _vector_flags[i]:
			if track >= 0:
				var vec: Vector2 = anim.value_track_interpolate(track, t)
				out[slot] = vec.x
				out[slot + 1] = vec.y
			slot += 2
		else:
			if track >= 0:
				out[slot] = float(anim.value_track_interpolate(track, t))
			slot += 1
	return out


static func _mix(a: PackedFloat64Array, b: PackedFloat64Array, weight: float) -> PackedFloat64Array:
	var w: float = clampf(weight, 0.0, 1.0)
	if w <= 0.0:
		return a
	var out := PackedFloat64Array()
	out.resize(a.size())
	for i: int in a.size():
		out[i] = lerpf(a[i], b[i], w)
	return out


static func _envelope(t: float, duration: float, fade: Vector2) -> float:
	var up: float = smoothstep(0.0, maxf(0.0001, fade.x), t)
	var down: float = 1.0 - smoothstep(duration - fade.y, duration, t)
	return clampf(up * down, 0.0, 1.0)


func _compose_values() -> PackedFloat64Array:
	var idle_length: float = _clip_length(&"idle")
	var values: PackedFloat64Array = _sample(&"idle", fposmod(_clock, idle_length))
	if _run_weight > 0.0:
		values = _mix(values, _sample(&"run", _phase * _clip_length(&"run")), _run_weight)
	if _preview_mode and _preview_kind == &"dash":
		values = _mix(values, _sample(&"dash", _clock), 1.0)
	if _dead:
		return _mix(values, _sample(&"death", _death_t), smoothstep(0.0, 0.05, _death_t))
	if _hurt_active:
		return _mix(values, _sample(&"hurt", _hurt_t), _envelope(_hurt_t, _clip_length(&"hurt"), HURT_FADE))
	if _action_active:
		var clip: StringName = action_clip()
		return _mix(values, _sample(clip, _action_t), _envelope(_action_t, _clip_length(clip), ACTION_FADE))
	return values


func _apply_pose(values: PackedFloat64Array = PackedFloat64Array()) -> void:
	if _nodes == null:
		return
	var applied: PackedFloat64Array = values if not values.is_empty() else _compose_values()
	_nodes.write_values(applied)
	_update_secondary(applied)
	queue_redraw()


# --- Secondary motion and effects ----------------------------------------------------------

## Cape, hair, trinket sway and weapon flare. Springs advance only in presentation time.
func _update_secondary(values: PackedFloat64Array) -> void:
	var lean: float = values[RigNodes.IDX_TORSO]
	var phase_wave: float = sin(TAU * _phase * 2.0 + 0.8)
	var flutter: float = 0.0 if _dead else phase_wave * 1.3 * _run_weight + 0.35 * sin(_clock * 2.1)
	_mantle.swing = clampf(_cape_swing, -0.3, 1.5)
	_mantle.flutter = flutter
	_mantle.rotation = -lean * 0.8 if not _dead else -lean * 0.15
	_helmet.swing = clampf(_hair_swing, -0.3, 1.4)
	_helmet.flutter = flutter * 0.6
	_trinket.phase = _clock
	_trinket.sway = clampf(_cape_swing, -1.0, 1.5) * 0.7
	_weapon.phase = _clock
	_mantle.queue_redraw()
	_helmet.queue_redraw()
	_trinket.queue_redraw()
	_weapon.queue_redraw()
	_update_fx()


func _update_fx() -> void:
	var charge: float = 0.0
	_fx.slash_alpha = 0.0
	_fx.burst_alpha = 0.0
	if _action_active:
		var t: float = _action_t
		if class_id == &"mage":
			charge = smoothstep(0.1, 0.34, t) * (1.0 - smoothstep(0.34, 0.62, t))
			if t >= 0.3:
				var k: float = clampf((t - 0.3) / 0.32, 0.0, 1.0)
				_fx.burst_center = rig_local(anchor(&"WeaponAnchor"), _weapon.tip_offset() - Vector2(3.0, 0.0))
				_fx.burst_radius = lerpf(4.0, 17.0, k)
				_fx.burst_alpha = 1.0 - k
		else:
			charge = smoothstep(0.18, 0.24, t) * (1.0 - smoothstep(0.24, 0.4, t))
			if t >= 0.2 and t < 0.5:
				_slash.append(rig_local(anchor(&"WeaponAnchor"), _weapon.tip_offset()))
				if _slash.size() > 7:
					_slash = _slash.slice(_slash.size() - 7)
				_fx.slash = _slash
				_fx.slash_alpha = (1.0 - smoothstep(0.3, 0.5, t)) * 0.9
	_weapon.charge = charge
	_fx.queue_redraw()


func _step_springs(delta: float, values: PackedFloat64Array) -> void:
	var lean: float = values[RigNodes.IDX_TORSO]
	var speed_ratio: float = clampf(_speed / 150.0, 0.0, 1.3)
	var trail: float = _run_weight * (0.25 + 0.75 * speed_ratio)
	trail += clampf((lean - 0.06) * 1.3, 0.0, 0.8) * (1.0 - _run_weight)
	if _dead:
		trail = 0.0
	var lean_rate: float = (lean - _prev_lean) / maxf(delta, 0.0001)
	var kick: float = clampf(lean_rate * 0.12, -0.5, 0.9)
	var remaining: float = minf(delta, 0.25)
	while remaining > 0.0:
		var h: float = minf(remaining, 1.0 / 120.0)
		var target: float = trail + kick
		_cape_vel += (70.0 * (target - _cape_swing) - 11.0 * _cape_vel) * h
		_cape_swing += _cape_vel * h
		var hair_target: float = trail * 0.85 + kick * 0.8
		_hair_vel += (95.0 * (hair_target - _hair_swing) - 12.0 * _hair_vel) * h
		_hair_swing += _hair_vel * h
		remaining -= h
	_prev_lean = lean


# --- Scene binding -------------------------------------------------------------------------

func _build_rig() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.free()
	_anchors.clear()
	_clips.clear()
	_tracks.clear()
	_slash.clear()
	var path: String = SCENES.get(class_id, SCENES[&"warrior"])
	var instance: Node = (load(path) as PackedScene).instantiate()
	for child: Node in instance.get_children():
		child.owner = null
		instance.remove_child(child)
		add_child(child)
	instance.free()
	_nodes = RigNodes.bind(self)
	assert(_nodes.is_complete(), "rig scene %s is missing required nodes" % path)
	_pelvis = _nodes.pelvis
	_torso = _nodes.torso
	_mantle = _nodes.mantle
	_helmet = _nodes.helmet
	_weapon = _nodes.weapon
	_trinket = _nodes.trinket
	_fx = _nodes.fx
	for anchor_name: StringName in RigSpec.ANCHORS:
		_anchors[anchor_name] = find_child(String(anchor_name), true, false) as Node2D
	_bind_clips()


func _bind_clips() -> void:
	var entries: Array[Array] = _nodes.entries()
	_vector_flags.clear()
	for entry: Array in entries:
		_vector_flags.append(entry[2])
	var player: AnimationPlayer = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player != null:
		for clip: StringName in player.get_animation_list():
			var anim: Animation = player.get_animation(clip)
			_clips[clip] = anim
			var indices := PackedInt32Array()
			for entry: Array in entries:
				indices.append(anim.find_track(_nodes.track_path(entry), Animation.TYPE_VALUE))
			_tracks[clip] = indices
	_rest = _nodes.read_values()
	if _clips.has(&"idle"):
		_rest = _sample(&"idle", 0.0)


func _apply_gear() -> void:
	if _weapon == null:
		return
	var armor: GearDisplay.Entry = _gear[GearDisplay.SLOT_ARMOR]
	_weapon.look = _gear[GearDisplay.SLOT_WEAPON]
	_trinket.look = _gear[GearDisplay.SLOT_TRINKET]
	for glyph: RigArmorGlyph in _nodes.armor:
		glyph.look = armor
		glyph.queue_redraw()
	for glyph: RigFootGlyph in _nodes.feet:
		glyph.look = armor
		glyph.queue_redraw()
	_weapon.queue_redraw()
	_trinket.queue_redraw()


func _apply_facing() -> void:
	scale = Vector2(_facing * display_scale, display_scale)
