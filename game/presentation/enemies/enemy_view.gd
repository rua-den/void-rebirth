class_name EnemyView
extends Node2D
## One code-drawn enemy. Presentation only: mirrors snapshot position (never moves an actor),
## derives locomotion from displacement, and plays attack / hurt / death only when told to by a
## resolved event. Origin is the feet pivot; the body faces +X and is mirrored for -X.

const Batch := preload("res://game/presentation/enemies/rig/enemy_shape_batch.gd")
const NO_TARGET: Vector2 = Vector2(INF, INF)
const SCENES: Dictionary[StringName, String] = {
	&"swarmer": "res://game/presentation/enemies/scenes/swarmer.tscn",
	&"grunt": "res://game/presentation/enemies/scenes/grunt.tscn",
	&"brute": "res://game/presentation/enemies/scenes/brute.tscn",
	&"hollow_warden": "res://game/presentation/enemies/scenes/warden.tscn",
}
## Preloaded so the scenes parse once at start-up instead of hitching the first wave.
const _PACKED: Dictionary[StringName, PackedScene] = {
	&"swarmer": preload("res://game/presentation/enemies/scenes/swarmer.tscn"),
	&"grunt": preload("res://game/presentation/enemies/scenes/grunt.tscn"),
	&"brute": preload("res://game/presentation/enemies/scenes/brute.tscn"),
	&"hollow_warden": preload("res://game/presentation/enemies/scenes/warden.tscn"),
}
const _MOVE_HOLD: float = 0.14
const _HURT_TIME: float = 0.26
const _ENRAGE_BLEND: float = 0.5
const _BURST_TIME: float = 0.9
## Per-actor brightness and hue offsets so bodies of one kind stay separable in a pile.
const _TONES: Array[float] = [-0.09, -0.02, 0.06, 0.14]
const _HUES: Array[float] = [0.0, 0.022, -0.022, 0.011]

## Draws the burst ring and the death motes above the body (the body is the rig's own nodes).
class Overlay extends Node2D:
	var view: EnemyView

	func _draw() -> void:
		if view != null:
			view._draw_overlay(self)

var actor_ref: ActorRef = ActorRef.none()
var profile_id: StringName = &""
var hp_fraction: float = 1.0
var facing: float = 1.0
var enraged: bool = false

var _rig: EnemyRig
var _anim: EnemyAnimator
var _overlay: Overlay
var _height: float = 0.0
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
var _death_waiting: bool = false
var _reduced_cosmetics: bool = false
var _enrage_blend: float = 0.0
var _burst_t: float = -1.0
var _paused: bool = false
var _speed: int = 1
var _dying_motes: Array[Vector2] = []
var _head_top: float = 0.0
var _frame: int = 0


func _init() -> void:
	# The shadow shares the rig's batched texture; see EnemyShapeBatch.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func configure(p_actor_ref: ActorRef, p_profile_id: StringName) -> void:
	actor_ref = p_actor_ref.duplicate_ref()
	profile_id = p_profile_id
	if _rig != null:
		_rig.queue_free()
		_overlay.queue_free()
	var scene: PackedScene = _PACKED.get(p_profile_id, _PACKED[&"grunt"])
	_rig = scene.instantiate() as EnemyRig
	_rig.name = "Rig"
	add_child(_rig)
	_overlay = Overlay.new()
	_overlay.name = "Overlay"
	_overlay.view = self
	add_child(_overlay)
	_anim = EnemyAnimator.bind(_rig)
	_rig.tone = _TONES[absi(actor_ref.actor_id) % 4]
	_rig.hue = _HUES[(absi(actor_ref.actor_id) / 4) % 4]
	_dying_motes.clear()
	for k in 9:
		_dying_motes.append(Vector2(sin(k * 2.399) * 0.8, cos(k * 1.7)))
	_apply_pose()
	var box: Rect2 = silhouette_bounds()
	_head_top = -box.position.y
	_height = box.size.y
	queue_redraw()


## Seconds of the scene's clip (attack, death, ...). 0 when the scene has no such clip.
func clip_length(clip: StringName) -> float:
	return _anim.clip_length(clip)


func rig() -> EnemyRig:
	return _rig


func is_dying() -> bool:
	return _death_t >= 0.0


func death_finished() -> bool:
	return not _death_waiting and _death_t >= 0.0 and _death_t >= _anim.clip_length(&"death")


func death_waiting_for_contact() -> bool:
	return _death_waiting


## Cached at configure() from the same idle silhouette. Feedback must not
## re-sample all animation tracks just to locate a chest anchor.
func feedback_height() -> float:
	return _head_top


## Crowd level of detail (0 full .. 2 minimal), pushed by the EnemyLayer.
func set_detail(level: int) -> void:
	if _rig != null and _rig.enemy_id != &"hollow_warden":
		_rig.set_detail(level)


func set_reduced_cosmetics(enabled: bool) -> void:
	_reduced_cosmetics = enabled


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
	return _rig.bar_width


## Silhouette of the idle pose in feet-origin local space (shadow and effects excluded).
func silhouette_bounds() -> Rect2:
	_anim.apply(0.0, 0.0, 0.0, -1.0, -1.0, -1.0, -1.0)
	var box: Rect2 = _rig.silhouette()
	_apply_pose()
	return box


## Rig-local positions of the walking feet (ankle joints, x forward).
func foot_positions() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in _rig.leg_phases.size():
		var foot: Node2D = _rig.foot_node(i)
		out.append(_rig.rig_transform(foot).origin if foot != null else Vector2.ZERO)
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


func play_death(p_actor_ref: ActorRef, wait_for_contact: bool = false) -> bool:
	if actor_ref.is_none() or not actor_ref.equals(p_actor_ref) or is_dying():
		return false
	_death_t = 0.0
	_death_waiting = wait_for_contact
	_attack_t = -1.0
	_hurt_t = 0.0
	return true


func release_death_contact() -> void:
	_death_waiting = false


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
	_frame += 1
	advance(frame_delta * float(_speed), _pose_due())


## Advances the presentation clock by `dt` seconds. _process feeds it; tests may call it.
func advance(dt: float, pose: bool = true) -> void:
	# Already dead in the simulation, but retain the last displayed body
	# until the acknowledged player strike reaches its visual contact.
	if _rig == null or _death_waiting:
		return
	_clock += dt
	_move_hold = maxf(0.0, _move_hold - dt)
	_moving = move_toward(_moving, 1.0 if _move_hold > 0.0 else 0.0, dt * (14.0 if _move_hold > 0.0 else 7.0))
	if _attack_t >= 0.0:
		_attack_t += dt / _anim.clip_length(&"attack")
		if _attack_t >= 1.0:
			_attack_t = -1.0
	_hurt_t = maxf(0.0, _hurt_t - dt)
	if _death_t >= 0.0:
		_death_t = minf(_death_t + dt, _anim.clip_length(&"death"))
	if _burst_t >= 0.0:
		_burst_t += dt / _BURST_TIME
		if _burst_t >= 1.0:
			_burst_t = -1.0
	if enraged:
		_enrage_blend = minf(1.0, _enrage_blend + dt / _ENRAGE_BLEND)
	if pose:
		_apply_pose()
	if _death_t >= 0.0:
		queue_redraw()
	if _burst_t >= 0.0 or _death_t >= 0.0:
		_overlay.queue_redraw()


## Plain walking/idling bodies in a dense crowd re-pose every 2nd or 3rd frame (staggered by actor
## id). Any event animation, the boss and the first frames always pose every frame.
func _pose_due() -> bool:
	var level: int = _rig.detail if _rig != null else 0
	if level == 0 or _rig.enemy_id == &"hollow_warden":
		return true
	if _attack_t >= 0.0 or _hurt_t > 0.0 or _death_t >= 0.0 or _burst_t >= 0.0 or enraged or _rig.scale.x != facing:
		return true
	return (_frame + absi(actor_ref.actor_id)) % (level + 1) == 0


func _foot_state(i: int) -> Vector3:
	# Returns (x offset from rest, lift, swing flag) for leg i from the distance-driven phase.
	var c: float = _rig.cycle_length
	var d: float = _rig.duty
	var u: float = fposmod(_walk_dist / c + _rig.leg_phases[i], 1.0)
	if u < d:
		return Vector3(c * (d * 0.5 - u), 0.0, 0.0)
	var v: float = (u - d) / (1.0 - d)
	var s: float = smoothstep(0.0, 1.0, v)
	return Vector3(c * d * (-0.5 + s), sin(PI * v) * _rig.lift, 1.0)


func _apply_pose() -> void:
	if _rig == null:
		return
	var phase: float = fposmod(_walk_dist / _rig.cycle_length, 1.0)
	var attack: float = _attack_t
	var hurt_progress: float = 1.0 - hurt_amount() if _hurt_t > 0.0 else -1.0
	_anim.apply(_clock, phase, _moving, attack, hurt_progress, _burst_t, _death_t)
	var flash: float = maxf(0.0, hurt_amount() - 0.35) * 1.45 if not is_dying() else maxf(0.0, 1.0 - _death_t / 0.18) * 0.7
	# Flash would otherwise rebuild every piece's procedural geometry at
	# every frame of a flinch. Reduced live mode uses six brightness steps.
	if _reduced_cosmetics:
		flash = roundf(flash * 6.0) / 6.0
	_rig.set_look(flash, _enrage_blend, _rig.tone, _rig.hue)
	_rig.scale = Vector2(facing, 1.0)
	modulate.a = 1.0 - smoothstep(0.62, 1.0, _death_t / _anim.clip_length(&"death")) if _death_t >= 0.0 else 1.0


func _draw() -> void:
	if _rig == null:
		return
	var death: float = 0.0
	if _death_t >= 0.0:
		death = clampf(_death_t / _anim.clip_length(&"death"), 0.0, 1.0)
	# Contact shadow stays under the feet and fades with the body.
	var shadow_scale: float = 1.0 - 0.18 * death
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(shadow_scale, shadow_scale))
	_draw_shadow(_rig.shadow_radius)
	draw_set_transform(Vector2.ZERO)


func _draw_shadow(radius: Vector2) -> void:
	# Three stacked ellipses (one batched primitive each) replace 36 fan quads and are smoother.
	Batch.ellipse(self, Vector2.ZERO, radius.x * 1.18, radius.y * 1.18, Color(0.01, 0.01, 0.03, 0.30))
	Batch.ellipse(self, Vector2.ZERO, radius.x, radius.y, Color(0.01, 0.01, 0.03, 0.62))
	Batch.ellipse(self, Vector2.ZERO, radius.x * 0.66, radius.y * 0.66, Color(0.01, 0.01, 0.03, 0.5))


func _draw_overlay(canvas: Node2D) -> void:
	var death: float = 0.0
	if _death_t >= 0.0:
		death = clampf(_death_t / _anim.clip_length(&"death"), 0.0, 1.0)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing, 1.0))
	if _burst_t >= 0.0:
		_draw_burst(canvas)
	canvas.draw_set_transform(Vector2.ZERO)
	if death > 0.0:
		_draw_motes(canvas, death)


func _draw_burst(canvas: Node2D) -> void:
	var t: float = clampf(_burst_t, 0.0, 1.0)
	var r: float = lerpf(20.0, 170.0, t)
	var a: float = (1.0 - t) * 0.9
	var col: Color = VoidTokens.ENEMY_ENRAGED
	var centre := Vector2(6.0, -118.0)
	canvas.draw_arc(centre, r, 0.0, TAU, 48, Color(col.r, col.g, col.b, a), 8.0 * (1.0 - t) + 1.5, true)
	canvas.draw_arc(centre, r * 0.62, 0.0, TAU, 40, Color(1.0, 0.82, 0.6, a * 0.7), 2.5, true)


func _draw_motes(canvas: Node2D, death: float) -> void:
	var h: float = _height
	var col: Color = VoidTokens.ENEMY_EYE.lerp(VoidTokens.ENEMY_ENRAGED, _enrage_blend)
	var count: int = mini(3, _dying_motes.size()) if _reduced_cosmetics else _dying_motes.size()
	for k in count:
		var m: Vector2 = _dying_motes[k]
		var rise: float = death * (h * 0.5 + k * 4.0)
		var p := Vector2(m.x * h * 0.28 * (0.4 + death), -h * 0.12 - m.y * h * 0.1 - rise)
		var a: float = clampf(1.0 - death, 0.0, 1.0) * 0.9 * smoothstep(0.0, 0.2, death)
		canvas.draw_circle(p, maxf(1.0, h * 0.02) * (1.2 - death * 0.6), Color(col.r, col.g, col.b, a), true, -1.0, true)
