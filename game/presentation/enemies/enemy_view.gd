class_name EnemyView
extends Node2D
## One code-drawn enemy. Presentation only: mirrors snapshot position (never moves an actor),
## derives locomotion from displacement, and plays attack / hurt / death only when told to by a
## resolved event. Origin is the feet pivot; the body faces +X and is mirrored for -X.

const LookSwarmer = preload("res://game/presentation/enemies/look_swarmer.gd")
const LookGrunt = preload("res://game/presentation/enemies/look_grunt.gd")
const LookBrute = preload("res://game/presentation/enemies/look_brute.gd")
const LookWarden = preload("res://game/presentation/enemies/look_warden.gd")
const NO_TARGET: Vector2 = Vector2(INF, INF)
const _MOVE_HOLD: float = 0.14
const _HURT_TIME: float = 0.26
const _ENRAGE_BLEND: float = 0.5
const _BURST_TIME: float = 0.9

var actor_ref: ActorRef = ActorRef.none()
var profile_id: StringName = &""
var hp_fraction: float = 1.0
var facing: float = 1.0
var enraged: bool = false

var _look: EnemyLook
var _prev_pos: Vector2 = Vector2.ZERO
var _cur_pos: Vector2 = Vector2.ZERO
var _has_pos: bool = false
var _last_tick: int = -999
var _last_display: Vector2 = Vector2.ZERO
var _has_display: bool = false
var _walk_dist: float = 0.0
var _move_hold: float = 0.0
var _moving: float = 0.0
var _clock: float = 0.0
var _attack_t: float = -1.0
var _hurt_t: float = 0.0
var _death_t: float = -1.0
var _enrage_blend: float = 0.0
var _burst_t: float = -1.0
var _paused: bool = false
var _speed: int = 1
var _dying_motes: Array[Vector2] = []
var _head_top: float = 0.0


func configure(p_actor_ref: ActorRef, p_profile_id: StringName) -> void:
	actor_ref = p_actor_ref.duplicate_ref()
	profile_id = p_profile_id
	_look = _make_look(p_profile_id)
	_look.canvas = self
	_look.tone = [-0.05, 0.0, 0.05, 0.1][absi(actor_ref.actor_id) % 4]
	_look.feet = PackedVector2Array()
	for i in _look.leg_phases().size():
		_look.feet.append(Vector2.ZERO)
	_dying_motes.clear()
	for k in 9:
		_dying_motes.append(Vector2(sin(k * 2.399) * 0.8, cos(k * 1.7)))
	_apply_pose()
	_head_top = -silhouette_bounds().position.y
	queue_redraw()


static func _make_look(id: StringName) -> EnemyLook:
	match id:
		&"swarmer":
			return LookSwarmer.new()
		&"brute":
			return LookBrute.new()
		&"hollow_warden":
			return LookWarden.new()
		_:
			return LookGrunt.new()


func is_dying() -> bool:
	return _death_t >= 0.0


func death_finished() -> bool:
	return _death_t >= 0.0 and _death_t >= _look.death_duration()


func is_attacking() -> bool:
	return _attack_t >= 0.0


func hurt_amount() -> float:
	return _hurt_t / _HURT_TIME


func enrage_amount() -> float:
	return _enrage_blend


func burst_playing() -> bool:
	return _burst_t >= 0.0


func is_moving() -> bool:
	return _move_hold > 0.0


func walk_distance() -> float:
	return _walk_dist


func clock_time() -> float:
	return _clock


func clock_speed() -> int:
	return _speed


func is_clock_paused() -> bool:
	return _paused


## Parent-space point above the head where a health bar should be centred.
func hp_bar_anchor() -> Vector2:
	return position + hp_bar_local_anchor()


func hp_bar_local_anchor() -> Vector2:
	return Vector2(0.0, -(_head_top + 10.0))


func bar_width() -> float:
	return _look.bar_width()


## Silhouette of the idle pose in feet-origin local space (shadow and effects excluded).
func silhouette_bounds() -> Rect2:
	var saved_t: float = _look.attack
	var saved_h: float = _look.hurt
	_look.attack = -1.0
	_look.hurt = 0.0
	_look.dry = true
	_look.reset_bounds()
	_look.paint()
	_look.dry = false
	_look.attack = saved_t
	_look.hurt = saved_h
	return _look.bounds


## Local foot positions of the walking legs (x forward, y up positive lift folded into y).
func foot_positions() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in _look.leg_phases().size():
		out.append(_look.foot(i))
	return out


func foot_is_planted(i: int) -> bool:
	return _foot_state(i).z < 0.5


# --- Snapshot mirroring -----------------------------------------------------------------------
## Mirrors authoritative state. With interpolate the new position is only recorded and shown
## through present(weight); otherwise the view sits exactly on the snapshot position.
func observe_snapshot(actor: ActorSnapshot, generation: int, tick: int, interpolate: bool = false) -> bool:
	if actor == null or actor_ref.is_none() or not actor.actor.equals(actor_ref) or generation != actor_ref.generation:
		return false
	hp_fraction = 0.0 if actor.max_hp <= 0 else clampf(float(actor.hp) / float(actor.max_hp), 0.0, 1.0)
	if not _has_pos or tick != _last_tick + 1 or not interpolate:
		_prev_pos = actor.position
	else:
		_prev_pos = _cur_pos
	_cur_pos = actor.position
	_has_pos = true
	_last_tick = tick
	if not is_dying():
		if interpolate:
			_show(_prev_pos)
		else:
			_show(_cur_pos)
	return true


## Interpolated display between the previous and current snapshot positions.
func present(weight: float) -> void:
	if _has_pos and not is_dying():
		_show(_prev_pos.lerp(_cur_pos, clampf(weight, 0.0, 1.0)))


func _show(p: Vector2) -> void:
	position = p
	if _has_display:
		var d: Vector2 = p - _last_display
		var adv: float = absf(d.x) + 0.45 * absf(d.y)
		if adv > 0.002:
			_walk_dist += adv
			_move_hold = _MOVE_HOLD
			if absf(d.x) > 0.01:
				facing = -1.0 if d.x < 0.0 else 1.0
	_last_display = p
	_has_display = true


# --- Events -----------------------------------------------------------------------------------
func play_attack(p_actor_ref: ActorRef, toward: Vector2 = NO_TARGET) -> bool:
	if actor_ref.is_none() or not actor_ref.equals(p_actor_ref) or is_dying():
		return false
	if toward.is_finite() and absf(toward.x - position.x) > 1.0:
		facing = -1.0 if toward.x < position.x else 1.0
	_attack_t = 0.0
	return true


func play_hurt(p_actor_ref: ActorRef) -> bool:
	if actor_ref.is_none() or not actor_ref.equals(p_actor_ref) or is_dying():
		return false
	_hurt_t = _HURT_TIME
	return true


func play_death(p_actor_ref: ActorRef) -> bool:
	if actor_ref.is_none() or not actor_ref.equals(p_actor_ref) or is_dying():
		return false
	_death_t = 0.0
	_attack_t = -1.0
	_hurt_t = 0.0
	return true


## Boss mood. Only the Hollow Warden transforms; the burst plays once per false->true change.
func set_enraged(value: bool, animate: bool = true) -> void:
	if profile_id != &"hollow_warden" or value == enraged:
		return
	enraged = value
	if enraged:
		_burst_t = 0.0 if animate else -1.0
		_enrage_blend = 0.0 if animate else 1.0
	else:
		_burst_t = -1.0
		_enrage_blend = 0.0
	_apply_pose()
	queue_redraw()


func set_presentation_clock(paused: bool, speed: int) -> void:
	_paused = paused
	_speed = maxi(1, speed)


# --- Animation --------------------------------------------------------------------------------
func _process(frame_delta: float) -> void:
	if _paused:
		return
	advance(frame_delta * float(_speed))


## Advances the presentation clock by `dt` seconds. _process feeds it; tests may call it.
func advance(dt: float) -> void:
	if _look == null:
		return
	_clock += dt
	_move_hold = maxf(0.0, _move_hold - dt)
	_moving = move_toward(_moving, 1.0 if _move_hold > 0.0 else 0.0, dt * (14.0 if _move_hold > 0.0 else 7.0))
	if _attack_t >= 0.0:
		_attack_t += dt / _look.attack_duration()
		if _attack_t >= 1.0:
			_attack_t = -1.0
	_hurt_t = maxf(0.0, _hurt_t - dt)
	if _death_t >= 0.0:
		_death_t = minf(_death_t + dt, _look.death_duration())
	if _burst_t >= 0.0:
		_burst_t += dt / _BURST_TIME
		if _burst_t >= 1.0:
			_burst_t = -1.0
	if enraged:
		_enrage_blend = minf(1.0, _enrage_blend + dt / _ENRAGE_BLEND)
	_apply_pose()
	queue_redraw()


func _foot_state(i: int) -> Vector3:
	# Returns (x offset from rest, lift, swing flag) for leg i from the distance-driven phase.
	var c: float = _look.cycle_length()
	var d: float = _look.duty()
	var u: float = fposmod(_walk_dist / c + _look.leg_phases()[i], 1.0)
	if u < d:
		return Vector3(c * (d * 0.5 - u), 0.0, 0.0)
	var v: float = (u - d) / (1.0 - d)
	var s: float = smoothstep(0.0, 1.0, v)
	return Vector3(c * d * (-0.5 + s), sin(PI * v) * _look.lift(), 1.0)


func _apply_pose() -> void:
	if _look == null:
		return
	var phase: float = fposmod(_walk_dist / _look.cycle_length(), 1.0)
	var count: int = _look.leg_phases().size()
	if _look.feet.size() != count:
		_look.feet.resize(count)
	for i in count:
		var st: Vector3 = _foot_state(i)
		# Settle toward the rest stance when standing; exact stance geometry while moving.
		_look.feet[i] = Vector2(st.x * _moving, st.y * _moving)
	_look.clock = _clock
	_look.phase = phase
	_look.moving = _moving
	_look.attack = _attack_t
	_look.hurt = hurt_amount()
	_look.flash = maxf(0.0, hurt_amount() - 0.35) * 1.45 if not is_dying() else maxf(0.0, 1.0 - _death_t / 0.18) * 0.7
	_look.enrage = _enrage_blend
	_look.burst = _burst_t
	modulate.a = 1.0 - smoothstep(0.62, 1.0, _death_t / _look.death_duration()) if _death_t >= 0.0 else 1.0


func _draw() -> void:
	if _look == null:
		return
	var death: float = 0.0
	if _death_t >= 0.0:
		death = clampf(_death_t / _look.death_duration(), 0.0, 1.0)
	# Contact shadow stays under the feet and fades with the body.
	var sr: Vector2 = _look.shadow_radius()
	var shadow_scale: float = 1.0 - 0.18 * death
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(shadow_scale, shadow_scale))
	_draw_shadow(sr)
	var hurt: float = hurt_amount()
	var wave: float = sin(PI * clampf(_attack_t, 0.0, 1.0)) if _attack_t >= 0.0 else 0.0
	var fall: float = death * death * (3.0 - 2.0 * death) if death < 1.0 else 1.0
	var rot: float = -facing * (_look.death_rotation() * fall) - facing * 0.09 * hurt
	var offset := Vector2(-facing * (4.5 * hurt) + facing * _look.lunge() * wave, 0.0)
	if death > 0.0:
		offset.y = _look.height() * 0.04 * death
	draw_set_transform(offset, rot, Vector2(facing, 1.0))
	_look.dry = false
	_look.paint()
	if _look.burst >= 0.0:
		_draw_burst()
	draw_set_transform(Vector2.ZERO)
	if death > 0.0:
		_draw_motes(death)


func _draw_shadow(radius: Vector2) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a: float = TAU * float(i) / 24.0
		pts.append(Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(pts, Color(0.02, 0.02, 0.045, 0.62))
	var inner := PackedVector2Array()
	for i in 24:
		var a2: float = TAU * float(i) / 24.0
		inner.append(Vector2(cos(a2) * radius.x * 0.62, sin(a2) * radius.y * 0.62))
	draw_colored_polygon(inner, Color(0.02, 0.02, 0.045, 0.45))


func _draw_burst() -> void:
	var t: float = clampf(_look.burst, 0.0, 1.0)
	var r: float = lerpf(20.0, 150.0, t)
	var a: float = (1.0 - t) * 0.8
	var col: Color = VoidTokens.ENEMY_ENRAGED
	draw_arc(Vector2(10.0, -120.0), r, 0.0, TAU, 48, Color(col.r, col.g, col.b, a), 6.0 * (1.0 - t) + 1.5, true)
	draw_arc(Vector2(10.0, -120.0), r * 0.62, 0.0, TAU, 40, Color(1.0, 0.82, 0.6, a * 0.7), 2.0, true)


func _draw_motes(death: float) -> void:
	var h: float = _look.height()
	var col: Color = VoidTokens.ENEMY_EYE.lerp(VoidTokens.ENEMY_ENRAGED, _enrage_blend)
	for k in _dying_motes.size():
		var m: Vector2 = _dying_motes[k]
		var rise: float = death * (h * 0.5 + k * 4.0)
		var p := Vector2(m.x * h * 0.28 * (0.4 + death), -h * 0.12 - m.y * h * 0.1 - rise)
		var a: float = clampf(1.0 - death, 0.0, 1.0) * 0.9 * smoothstep(0.0, 0.2, death)
		draw_circle(p, maxf(1.0, h * 0.02) * (1.2 - death * 0.6), Color(col.r, col.g, col.b, a), true, -1.0, true)
