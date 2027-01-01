class_name EnemyView
extends Node2D
## One code-drawn enemy. Presentation only: mirrors snapshot position (never moves an actor),
## derives locomotion from displacement, and plays attack / hurt / death only when told to by a
## resolved event. Origin is the feet pivot; the body faces +X and is mirrored for -X.

const RosterClarity := preload("res://game/presentation/enemies/rig/roster_clarity.gd")
const WardenPartAtlas := preload("res://game/presentation/enemies/rig/warden_part_atlas.gd")
const WardenClarity := preload("res://game/presentation/enemies/rig/warden_clarity.gd")
const MatronPartAtlas := preload("res://game/presentation/enemies/rig/matron_part_atlas.gd")
const MatronClarity := preload("res://game/presentation/enemies/rig/matron_clarity.gd")
const ColossusClarity := preload("res://game/presentation/enemies/rig/colossus_clarity.gd")
const ColossusPartAtlas := preload("res://game/presentation/enemies/rig/colossus_part_atlas.gd")
const GruntClarity := preload("res://game/presentation/enemies/rig/grunt_clarity.gd")
const SpitterPartAtlas := preload("res://game/presentation/enemies/rig/spitter_part_atlas.gd")
const SpitterClarity := preload("res://game/presentation/enemies/rig/spitter_clarity.gd")
const ShieldbearerPartAtlas := preload("res://game/presentation/enemies/rig/shieldbearer_part_atlas.gd")
const ShieldbearerClarity := preload("res://game/presentation/enemies/rig/shieldbearer_clarity.gd")
const BrutePartAtlas := preload("res://game/presentation/enemies/rig/brute_part_atlas.gd")
const BruteClarity := preload("res://game/presentation/enemies/rig/brute_clarity.gd")
const RANK_PART_ATLASES := {
	&"phaser": preload("res://game/presentation/enemies/rig/phaser_part_atlas.gd"),
	&"rift_keeper": preload("res://game/presentation/enemies/rig/rift_keeper_part_atlas.gd"),
	&"lesson_rift": preload("res://game/presentation/enemies/rig/lesson_rift_part_atlas.gd"),
	&"herald_of_the_void": preload("res://game/presentation/enemies/rig/herald_of_the_void_part_atlas.gd"),
	&"encounter_rift": preload("res://game/presentation/enemies/rig/encounter_rift_part_atlas.gd"),
	&"caster": preload("res://game/presentation/enemies/rig/caster_part_atlas.gd"),
	&"briar_hart": preload("res://game/presentation/enemies/rig/briar_hart_part_atlas.gd"),
	&"weeping_stag": preload("res://game/presentation/enemies/rig/weeping_stag_part_atlas.gd"),
	&"charger": preload("res://game/presentation/enemies/rig/charger_part_atlas.gd"),
	&"splitter": preload("res://game/presentation/enemies/rig/splitter_part_atlas.gd"),
	&"cinder_bomber": preload("res://game/presentation/enemies/rig/cinder_bomber_part_atlas.gd"),
	&"splitter_child": preload("res://game/presentation/enemies/rig/splitter_child_part_atlas.gd"),
	&"ash_caller": preload("res://game/presentation/enemies/rig/ash_caller_part_atlas.gd"),
	&"coal_warden": preload("res://game/presentation/enemies/rig/coal_warden_part_atlas.gd"),
	&"ember_khan": preload("res://game/presentation/enemies/rig/ember_khan_part_atlas.gd"),
	&"totem": preload("res://game/presentation/enemies/rig/totem_part_atlas.gd"),
	&"bell_ringer": preload("res://game/presentation/enemies/rig/bell_ringer_part_atlas.gd"),
	&"drowned_prior": preload("res://game/presentation/enemies/rig/drowned_prior_part_atlas.gd"),
	&"abbess_of_tides": preload("res://game/presentation/enemies/rig/abbess_of_tides_part_atlas.gd"),
	&"undertow": preload("res://game/presentation/enemies/rig/undertow_part_atlas.gd"),
	&"riveter": preload("res://game/presentation/enemies/rig/riveter_part_atlas.gd"),
	&"turret": preload("res://game/presentation/enemies/rig/turret_part_atlas.gd"),
	&"vent_keeper": preload("res://game/presentation/enemies/rig/vent_keeper_part_atlas.gd"),
	&"iron_bailiff": preload("res://game/presentation/enemies/rig/iron_bailiff_part_atlas.gd"),
	&"gearwright": preload("res://game/presentation/enemies/rig/gearwright_part_atlas.gd"),
}
const SwarmerClarity := preload("res://game/presentation/enemies/rig/swarmer_clarity.gd")
const SwarmerPartAtlas := preload("res://game/presentation/enemies/rig/swarmer_part_atlas.gd")
const R01Motion := preload("res://game/presentation/review/r01/r01_motion.gd")
const R01 := preload("res://game/presentation/review/r01/r01_skins.gd")
const Batch := preload("res://game/presentation/enemies/rig/enemy_shape_batch.gd")
const NO_TARGET: Vector2 = Vector2(INF, INF)
const SCENES: Dictionary[StringName, String] = {
	&"swarmer": "res://game/presentation/enemies/scenes/swarmer.tscn",
	&"grunt": "res://game/presentation/enemies/scenes/grunt.tscn",
	&"brute": "res://game/presentation/enemies/scenes/brute.tscn",
	&"hollow_warden": "res://game/presentation/enemies/scenes/warden.tscn",
	&"spitter": "res://game/presentation/enemies/scenes/spitter.tscn",
	&"shieldbearer": "res://game/presentation/enemies/scenes/shieldbearer.tscn",
	&"mire_matron": "res://game/presentation/enemies/scenes/matron.tscn",
	&"quarry_colossus": "res://game/presentation/enemies/scenes/colossus.tscn",
}
## Preloaded so the scenes parse once at start-up instead of hitching the first wave.
const _PACKED: Dictionary[StringName, PackedScene] = {
	&"swarmer": preload("res://game/presentation/enemies/scenes/swarmer.tscn"),
	&"grunt": preload("res://game/presentation/enemies/scenes/grunt.tscn"),
	&"brute": preload("res://game/presentation/enemies/scenes/brute.tscn"),
	&"hollow_warden": preload("res://game/presentation/enemies/scenes/warden.tscn"),
	&"spitter": preload("res://game/presentation/enemies/scenes/spitter.tscn"),
	&"shieldbearer": preload("res://game/presentation/enemies/scenes/shieldbearer.tscn"),
	&"mire_matron": preload("res://game/presentation/enemies/scenes/matron.tscn"),
	&"quarry_colossus": preload("res://game/presentation/enemies/scenes/colossus.tscn"),
}
const RankArt := preload("res://game/presentation/enemies/rank_enemy_art.gd")
const BossCatalog := preload("res://game/presentation/enemies/boss_catalog.gd")
const EliteMark := preload("res://game/presentation/enemies/elite_mark.gd")
## Windup clips end where the attack clip's strike begins; skip its fade-in.
const _STRIKE_AT: float = 0.14
## Smallest sideways heading component that turns a guarded body to the other side.
const _MIRROR_DEADZONE: float = 0.12
const _MOVE_HOLD: float = 0.14
const _HURT_TIME: float = 0.26
## V101-D78: the white body flash restarts at most once in this much REAL time.
const _FLASH_REARM: float = 0.33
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
var elite_affix: StringName = &""

var _clarity_body: GruntClarity
var _r01: Node2D
var _r01_motion: AnimatedSprite2D
var _r01_prepare_remaining: float = -1.0
var _r01_contact_masked: bool = false
## V101-D108: set until a two-form boss has taken its R01 form.
var _second_form_armed: bool = false
var _rig: EnemyRig
var _anim: EnemyAnimator
var _overlay: Overlay
var _height: float = 0.0
## The standing body in feet-origin local space, measured when the body art is set.
var _body_box := Rect2()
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
## The flash fades on the presentation clock like the flinch, but restarts on its own gate.
var _flash_t: float = 0.0
var _flash_wait: float = 0.0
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
var _aura_radius: float = 0.0
var _heal_flash: float = 0.0
var _windup_t: float = -1.0
var _windup_seconds: float = 0.0
var _guard: Node2D
var _guard_half: float = 0.0
var _guard_down_from: int = -1
var _guard_down_until: int = -1


func _init() -> void:
	# The shadow shares the rig's batched texture; see EnemyShapeBatch.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func configure(p_actor_ref: ActorRef, p_profile_id: StringName, art_mode: R01Motion.Mode = R01Motion.Mode.COMMAND_LINE, clarity: bool = false) -> void:
	if _rig != null:
		# Detach the entire previous presentation before adding the replacement body.
		for node: Node2D in [_rig, _overlay, _r01, _clarity_body]:
			if node != null:
				remove_child(node)
				node.queue_free()
		_clarity_body = null
		_reset_pose_state()
	actor_ref = p_actor_ref.duplicate_ref()
	profile_id = p_profile_id
	var scene: PackedScene = _PACKED.get(RankArt.base_id(p_profile_id), _PACKED[&"grunt"])
	_rig = scene.instantiate() as EnemyRig
	_rig.name = "Rig"
	_aura_radius = AreaBossContent.heal_radius(p_profile_id)
	_heal_flash = 0.0
	RankArt.dress(_rig, p_profile_id)
	add_child(_rig)
	_overlay = Overlay.new()
	_overlay.name = "Overlay"
	_overlay.view = self
	add_child(_overlay)
	_anim = EnemyAnimator.bind(_rig)
	_rig.tone = _TONES[absi(actor_ref.actor_id) % 4]
	_rig.hue = _HUES[(absi(actor_ref.actor_id) / 4) % 4]
	_set_body_art(art_mode, clarity)
	_windup_t = -1.0
	_flash_t = 0.0
	_flash_wait = 0.0
	_setup_guard()
	_dying_motes.clear()
	for k in 9:
		_dying_motes.append(Vector2(sin(k * 2.399) * 0.8, cos(k * 1.7)))
	_refresh_body()


## Exact definition IDs only. Ranked enemies can share a skeleton without
## sharing its paint, and an individual profile need not have a motion atlas.
static func supports_enemy_clarity(id: StringName) -> bool:
	return id in [&"grunt", &"swarmer", &"brute", &"spitter", &"shieldbearer",
			&"hollow_warden", &"mire_matron", &"quarry_colossus"] or RosterClarity.supports(id)


## Reuse the rig and presentation clocks when changing the skin during a fight.
func switch_body_art(mode: R01Motion.Mode, clarity: bool = false) -> void:
	if _rig == null or (profile_id not in R01Motion.IDS and not supports_enemy_clarity(profile_id)):
		return
	if _r01 != null:
		remove_child(_r01)
		_r01.queue_free()
	if _clarity_body != null:
		remove_child(_clarity_body)
		_clarity_body.queue_free()
		_clarity_body = null
	_set_body_art(mode, clarity)
	_refresh_body()


func _set_body_art(art_mode: R01Motion.Mode, clarity: bool) -> void:
	_r01 = null
	_r01_motion = null
	if art_mode == R01Motion.Mode.COMMAND_LINE:
		var args := OS.get_cmdline_user_args()
		art_mode = R01Motion.mode_for(args)
		if args.has("--enemy-clarity") and not args.has("--stock-actor-art"):
			clarity = true
	if art_mode == R01Motion.Mode.MOTION and not clarity and profile_id in R01Motion.IDS:
		_r01_motion = R01Motion.create(profile_id)
		_r01 = _r01_motion
		# V101-D110: a missing or invalid set is painted, never stock.
		clarity = _r01 == null
	if profile_id == &"swarmer":
		var atlas_enabled := SwarmerPartAtlas.set_enabled(_rig, clarity)
		SwarmerClarity.set_enabled(_rig, clarity and not atlas_enabled)
	elif profile_id == &"brute":
		var atlas_enabled := BrutePartAtlas.set_enabled(_rig, clarity)
		BruteClarity.set_enabled(_rig, clarity and not atlas_enabled)
	elif profile_id == &"spitter":
		var atlas_enabled := SpitterPartAtlas.set_enabled(_rig, clarity)
		SpitterClarity.set_enabled(_rig, clarity and not atlas_enabled)
	elif profile_id == &"shieldbearer":
		var atlas_enabled := ShieldbearerPartAtlas.set_enabled(_rig, clarity)
		ShieldbearerClarity.set_enabled(_rig, clarity and not atlas_enabled)
	elif profile_id == &"hollow_warden":
		var atlas_enabled := WardenPartAtlas.set_enabled(_rig, clarity)
		WardenClarity.set_enabled(_rig, clarity and not atlas_enabled)
	elif profile_id == &"mire_matron":
		var atlas_enabled := MatronPartAtlas.set_enabled(_rig, clarity)
		MatronClarity.set_enabled(_rig, clarity and not atlas_enabled)
	elif profile_id == &"quarry_colossus":
		var atlas_enabled := ColossusPartAtlas.set_enabled(_rig, clarity)
		ColossusClarity.set_enabled(_rig, clarity and not atlas_enabled)
	elif RosterClarity.supports(profile_id):
		var atlas: GDScript = RANK_PART_ATLASES.get(profile_id)
		var atlas_enabled: bool = atlas != null and atlas.set_enabled(_rig, clarity)
		RosterClarity.set_enabled(_rig, profile_id, clarity and not atlas_enabled)
	if clarity and supports_enemy_clarity(profile_id):
		_rig.show()
		if profile_id == &"grunt":
			var body := GruntClarity.new()
			if body.bind(_rig):
				_clarity_body = body
				add_child(body)
				move_child(body, _overlay.get_index())
				_rig.hide()
			else:
				body.free()
		return
	if art_mode == R01Motion.Mode.STILL:
		_r01 = R01.sprite_for(profile_id)
	if _r01 != null:
		add_child(_r01)
		if _overlay != null and _overlay.get_parent() == self:
			move_child(_r01, _overlay.get_index())
	_rig.visible = _r01 == null


func _refresh_body() -> void:
	_apply_pose()
	var box: Rect2 = silhouette_bounds()
	_head_top = -box.position.y
	if _r01_motion != null:
		_head_top = maxf(_head_top, R01Motion.LIVING_HEAD_TOP[profile_id])
	_height = box.size.y
	_body_box = Rect2(box.position.x, -_head_top, box.size.x, box.end.y + _head_top)
	queue_redraw()


func _reset_pose_state() -> void:
	hp_fraction = 1.0
	facing = 1.0
	enraged = false
	elite_affix = &""
	_has_pos = false
	_last_tick = -999
	_has_display = false
	_walk_dist = 0.0
	_move_hold = 0.0
	_moving = 0.0
	_clock = 0.0
	_frame = 0
	_attack_t = -1.0
	_hurt_t = 0.0
	_death_t = -1.0
	_death_waiting = false
	_enrage_blend = 0.0
	_burst_t = -1.0
	_r01_prepare_remaining = -1.0
	_r01_contact_masked = false
	_second_form_armed = false


# --- Second form -------------------------------------------------------------------------------
## V101-D108: this view changes to its R01 body the first time it is shown alive at half HP or less.
func arm_second_form() -> void:
	_second_form_armed = true


## A view first seen below half HP (a rebuilt screen) changes silently: nothing just happened.
func _take_second_form(animate: bool) -> void:
	_second_form_armed = false
	switch_body_art(R01Motion.Mode.MOTION)
	# The Warden's enrage may already be running this same burst.
	if animate and _r01 != null and _burst_t < 0.0:
		_burst_t = 0.0
		_apply_pose()
		_overlay.queue_redraw()


# --- Elite -------------------------------------------------------------------------------------
## Snapshot tag of a promoted enemy. The ground ring is drawn under the body here; the name
## plate and affix icon are drawn by the EnemyLayer above the crowd.
func set_elite(affix: StringName) -> void:
	elite_affix = affix
	queue_redraw()


func elite_label() -> String:
	if elite_affix == &"":
		return ""
	return "%s %s" % [EliteAffixes.display_name(elite_affix), String(profile_id).capitalize()]


# --- Frontal guard -----------------------------------------------------------------------------
## Ids with an authored frontal reduction show their guarded arc on the ground, oriented by the
## snapshot heading only. The node is built once and rotated; it is never redrawn per frame.
class GuardArc extends Node2D:
	var radius: float = 0.0
	var half: float = 0.0

	func _draw() -> void:
		var points := PackedVector2Array()
		for i in 17:
			points.append(Vector2.from_angle(lerpf(-half, half, float(i) / 16.0)) * radius)
		for i in 16:
			Batch.quad(self, points[i] * 0.76, points[i], points[i + 1], points[i + 1] * 0.76, Color(0.55, 0.8, 1.0, 0.1))
		# V101-D118: half weight, so an enemy's guard no longer reads as the hero's own effect.
		Batch.stroke(self, points, false, 4.5, Color(0.01, 0.02, 0.05, 0.38))
		Batch.stroke(self, points, false, 2.25, Color(0.72, 0.9, 1.0, 0.48))
		for end: Vector2 in [points[0], points[16]]:
			Batch.stroke(self, PackedVector2Array([end * 0.82, end * 1.14]), false, 1.5, Color(0.72, 0.9, 1.0, 0.48))


func _setup_guard() -> void:
	if _guard != null:
		remove_child(_guard)
		_guard.queue_free()
		_guard = null
	_guard_half = 0.0
	_guard_down_from = -1
	_guard_down_until = -1
	var row: Dictionary = (AreaBossContent.record(profile_id) if BossCatalog.is_boss(profile_id)
		else EnemyArchetypeContent.base_row(profile_id))
	var frontal: Dictionary = row.get("frontal", {})
	if frontal.is_empty():
		return
	var arc := GuardArc.new()
	arc.half = deg_to_rad(float(frontal["arc_degrees"]) * 0.5)
	arc.radius = float(row["radius"]) * 1.6 + 24.0
	arc.name = "GuardArc"
	# In front of the body, so a guard facing up the screen is still readable.
	arc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(arc)
	_guard = arc
	_guard_half = arc.half


func is_guarded_kind() -> bool:
	return _guard != null


## Heading of the drawn guard arc in radians (NAN for unguarded kinds).
func guard_angle() -> float:
	return NAN if _guard == null else _guard.rotation


func guard_visible() -> bool:
	return _guard != null and _guard.visible


## Mirrors the authoritative heading: the arc turns with it and the body faces its side.
func observe_facing(heading: Vector2, tick: int) -> void:
	if _guard == null or is_dying() or not heading.is_finite() or heading.length_squared() < 0.0001:
		return
	_guard.rotation = heading.angle()
	_guard.visible = not (_guard_down_from >= 0 and tick >= _guard_down_from and tick < _guard_down_until)
	var side: float = heading.normalized().x
	if absf(side) > _MIRROR_DEADZONE:
		facing = -1.0 if side < 0.0 else 1.0


## Silent restore at the current resolved tick. The actor's own heading is
## authoritative even for non-guarded bodies; no motion or hit is synthesized.
func restore_current_facing(heading: Vector2, tick: int) -> void:
	observe_facing(heading, tick)
	if heading.is_finite() and absf(heading.x) > _MIRROR_DEADZONE:
		facing = signf(heading.x)
	_apply_pose()


func restore_current_phase(row: Dictionary, now: int) -> bool:
	if row.get("actor_id") != actor_ref.actor_id or row.get("phase") != &"windup" or is_dying():
		return false
	var start := int(row.get("start_tick", -1))
	var release := int(row.get("next_release_tick", -1))
	if start > now or release <= now or release <= start or release != int(row.get("release_tick", -1)):
		return false
	# An authored first windup clip can be sampled at its exact elapsed fraction;
	# if no clip exists, the existing R01 preparation is a bounded cue.
	if has_windup():
		_windup_seconds = float(release - start) / CombatConstants.TICK_RATE
		_windup_t = clampf(float(now - start) / float(release - start), 0.0, 1.0)
		_attack_t = -1.0
	elif _r01_motion != null:
		_r01_prepare_remaining = float(release - now) / CombatConstants.TICK_RATE
	else:
		return false
	_apply_pose()
	return true


## A published boss ability that authors an Exposed window hides the arc for its duration.
func set_guard_down(from_tick: int, ticks: int) -> void:
	_guard_down_from = from_tick
	_guard_down_until = from_tick + ticks


# --- Windup ------------------------------------------------------------------------------------
func has_windup() -> bool:
	return _anim != null and _anim.has_clip(&"windup")


## Holds the coiled pose for the action's published windup, then strikes.
func play_windup(seconds: float) -> bool:
	if is_dying() or seconds <= 0.0:
		return false
	if not has_windup():
		# The typed action start supplies the load for kinds with no stock windup.
		if _r01_motion != null:
			_r01_prepare_remaining = seconds
		return false
	_windup_t = 0.0
	_windup_seconds = seconds
	_attack_t = -1.0
	return true


func is_winding_up() -> bool:
	return _windup_t >= 0.0


func windup_progress() -> float:
	return _windup_t


func cancel_windup() -> void:
	_r01_prepare_remaining = -1.0
	_windup_t = -1.0


func release_windup() -> void:
	_r01_prepare_remaining = -1.0
	if _windup_t < 0.0:
		return
	_windup_t = -1.0
	_attack_t = _STRIKE_AT
	_r01_contact_masked = _hurt_t > 0.0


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
	if _rig != null and not BossCatalog.is_boss(_rig.enemy_id):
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


## Where the standing body is drawn, in the layer's space (effects and animation reach excluded).
func body_rect() -> Rect2:
	# The box is measured unmirrored; the body is drawn mirrored about the feet when facing left.
	var left := -_body_box.end.x if facing < 0.0 else _body_box.position.x
	return Rect2(position + Vector2(left, _body_box.position.y), _body_box.size)


## Silhouette of the idle pose in feet-origin local space (shadow and effects excluded).
func silhouette_bounds() -> Rect2:
	if _r01 != null:
		return R01.bounds_for(profile_id)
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
	if _second_form_armed and not is_dying() and actor.hp > 0 and actor.hp * 2 <= actor.max_hp:
		_take_second_form(_has_pos)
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
			# A guarded body turns with the simulation heading, never with its motion.
			if absf(d.x) > 0.01 and _guard == null:
				facing = -1.0 if d.x < 0.0 else 1.0
	_last_display = p
	_has_display = true


# --- Events -----------------------------------------------------------------------------------
func play_attack(p_actor_ref: ActorRef, toward: Vector2 = NO_TARGET) -> bool:
	if actor_ref.is_none() or not actor_ref.equals(p_actor_ref) or is_dying():
		return false
	if _guard == null and toward.is_finite() and absf(toward.x - position.x) > 1.0:
		facing = -1.0 if toward.x < position.x else 1.0
	_r01_prepare_remaining = -1.0
	_attack_t = 0.0
	_r01_contact_masked = _hurt_t > 0.0
	return true


func play_hurt(p_actor_ref: ActorRef) -> bool:
	if actor_ref.is_none() or not actor_ref.equals(p_actor_ref) or is_dying():
		return false
	_hurt_t = _HURT_TIME
	if _attack_t >= 0.0:
		_r01_contact_masked = true
	if _flash_wait <= 0.0:
		_flash_t = _HURT_TIME
		_flash_wait = _FLASH_REARM
	return true


func play_death(p_actor_ref: ActorRef, wait_for_contact: bool = false) -> bool:
	if actor_ref.is_none() or not actor_ref.equals(p_actor_ref) or is_dying():
		return false
	_r01_prepare_remaining = -1.0
	_death_t = 0.0
	_death_waiting = wait_for_contact
	_attack_t = -1.0
	_windup_t = -1.0
	_hurt_t = 0.0
	_flash_t = 0.0
	_flash_wait = 0.0
	if _guard != null:
		_guard.visible = false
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
	if _r01_prepare_remaining >= 0.0:
		_r01_prepare_remaining -= dt
	if _heal_flash > 0.0:
		_heal_flash = maxf(0.0, _heal_flash - dt)
		queue_redraw()
		_overlay.queue_redraw()
	_move_hold = maxf(0.0, _move_hold - dt)
	_moving = move_toward(_moving, 1.0 if _move_hold > 0.0 else 0.0, dt * (14.0 if _move_hold > 0.0 else 7.0))
	if _windup_t >= 0.0:
		_windup_t += dt / _windup_seconds
		if _windup_t >= 1.0:
			release_windup()
	if _attack_t >= 0.0:
		_attack_t += dt / _anim.clip_length(&"attack")
		if _attack_t >= 1.0:
			_attack_t = -1.0
	_hurt_t = maxf(0.0, _hurt_t - dt)
	_flash_t = maxf(0.0, _flash_t - dt)
	# `dt` is presentation time; dividing by the speed leaves the real frame time.
	_flash_wait = maxf(0.0, _flash_wait - dt / float(_speed))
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
	if level == 0 or BossCatalog.is_boss(_rig.enemy_id):
		return true
	if _r01_prepare_remaining >= 0.0 or _windup_t >= 0.0 or _attack_t >= 0.0 or _hurt_t > 0.0 or _death_t >= 0.0 or _burst_t >= 0.0 or enraged or _rig.scale.x != facing:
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
	_anim.apply(_clock, phase, _moving, attack, hurt_progress, _burst_t, _death_t, _windup_t)
	var flash: float = maxf(0.0, _flash_t / _HURT_TIME - 0.35) * 1.45 if not is_dying() else maxf(0.0, 1.0 - _death_t / 0.18) * 0.7
	# Flash would otherwise rebuild every piece's procedural geometry at
	# every frame of a flinch. Reduced live mode uses six brightness steps.
	if _reduced_cosmetics:
		flash = roundf(flash * 6.0) / 6.0
	_rig.set_look(flash, _enrage_blend, _rig.tone, _rig.hue)
	_rig.scale = Vector2(facing, 1.0)
	if _clarity_body != null:
		_clarity_body.sync_pose()
	if _r01_motion != null and not _death_waiting:
		# Once hurt has masked contact, only the remainder of the settle can show.
		var motion_attack := maxf(_attack_t, R01Motion.CONTACT_END) if _attack_t >= 0.0 and _r01_contact_masked else _attack_t
		R01Motion.apply(_r01_motion, _clock / _anim.clip_length(&"idle"), phase, _moving,
			motion_attack, hurt_progress, _burst_t, _death_t / _anim.clip_length(&"death"),
			_windup_t, _r01_prepare_remaining >= 0.0)
	if _r01 != null:
		# Mirror about the original feet pivot, not the centre of the atlas cell.
		_r01.scale.x = absf(_r01.scale.y) * facing
		_r01.modulate = Color.WHITE.lerp(Color(1.9, 1.6, 1.7), clampf(flash, 0.0, 1.0))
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
	if _aura_radius > 0.0 and not is_dying():
		# One world unit equals one canvas unit. Solid simulation radius, split mint
		# brackets and plus signs, never the hostile yellow serrated boundary.
		var mint := Color("92efce").lerp(Color.WHITE, minf(1.0,_heal_flash * 2.0))
		draw_arc(Vector2.ZERO,_aura_radius,0,TAU,72,Color(0.012,0.11,0.12,0.82),4.5,true)
		for i: int in 8:
			var a := i * TAU / 8.0
			draw_arc(Vector2.ZERO,_aura_radius,a+0.11,a+TAU/8.0-0.11,10,Color(mint,0.78),2.2,true)
			if i % 2 == 0:
				var pt := Vector2.from_angle(a)*_aura_radius
				draw_line(pt-Vector2(4,0),pt+Vector2(4,0),mint,2,true)
				draw_line(pt-Vector2(0,4),pt+Vector2(0,4),mint,2,true)
	if elite_affix != &"":
		EliteMark.draw_aura(self, _rig.shadow_radius, elite_affix, 1.0 - death)
	draw_set_transform(Vector2.ZERO)


## Cosmetic feedback only, admitted by a scoped resolved support event.
func show_healing() -> void:
	if not is_dying():
		_heal_flash = 0.36
		queue_redraw()
		if _overlay != null:
			_overlay.queue_redraw()


func support_radius() -> float:
	return _aura_radius


func _draw_shadow(radius: Vector2) -> void:
	# Three stacked ellipses (one batched primitive each) replace 36 fan quads and are smoother.
	Batch.ellipse(self, Vector2.ZERO, radius.x * 1.18, radius.y * 1.18, Color(0.01, 0.01, 0.03, 0.30))
	Batch.ellipse(self, Vector2.ZERO, radius.x, radius.y, Color(0.01, 0.01, 0.03, 0.62))
	Batch.ellipse(self, Vector2.ZERO, radius.x * 0.66, radius.y * 0.66, Color(0.01, 0.01, 0.03, 0.5))


func _draw_overlay(canvas: Node2D) -> void:
	if _heal_flash > 0.0 and not is_dying():
		var a := clampf(_heal_flash / 0.36,0.0,1.0)
		var pt := Vector2(0,-_head_top-14-(1.0-a)*12.0)
		canvas.draw_line(pt-Vector2(6,0),pt+Vector2(6,0),Color(0.58,1,0.81,a),3,true)
		canvas.draw_line(pt-Vector2(0,6),pt+Vector2(0,6),Color(0.58,1,0.81,a),3,true)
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
