class_name EnemyAnimator
extends RefCounted
## Samples the clips of an enemy scene's AnimationPlayer and writes the blended joint values onto
## the rig (it never plays the AnimationPlayer). Idle runs by the presentation clock, walk by the
## distance travelled (so a planted foot does not slide), attack / hurt / enrage by event time and
## death by elapsed time. Priority: death > enrage burst > hurt > attack > locomotion > idle. A
## track missing from a clip falls back to the idle value, so a hand-edited scene never breaks.

const CLIPS: Array[StringName] = [&"idle", &"walk", &"windup", &"attack", &"hurt", &"death", &"enrage"]
const ATTACK_FADE: Vector2 = Vector2(0.12, 0.25)
const HURT_FADE: Vector2 = Vector2(0.12, 0.5)
const ENRAGE_FADE: Vector2 = Vector2(0.2, 0.3)
const DEATH_FADE_IN: float = 0.1

var rig: EnemyRig
var _clips: Dictionary[StringName, Animation] = {}
## Per clip: track index for every animated target (-1 when the clip has no such track).
var _tracks: Dictionary[StringName, PackedInt32Array] = {}
var _targets: Array[Node2D] = []
var _props: Array[StringName] = []
var _vector: Array[bool] = []
var _last_values: Array = []


static func bind(p_rig: EnemyRig) -> EnemyAnimator:
	var a := EnemyAnimator.new()
	a.rig = p_rig
	var player: AnimationPlayer = p_rig.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if player == null:
		return a
	for clip: StringName in CLIPS:
		if player.has_animation(clip):
			a._clips[clip] = player.get_animation(clip)
	var idle: Animation = a._clips.get(&"idle")
	if idle == null:
		return a
	var key_of: Dictionary[String, int] = {}
	for i in idle.get_track_count():
		var path: NodePath = idle.track_get_path(i)
		var node: Node2D = p_rig.get_node_or_null(NodePath(path.get_concatenated_names())) as Node2D
		if node == null or path.get_subname_count() == 0:
			continue
		var prop: StringName = StringName(path.get_concatenated_subnames())
		a._targets.append(node)
		a._props.append(prop)
		a._vector.append(prop == &"position" or prop == &"scale")
		key_of[String(path)] = a._targets.size() - 1
	for clip: StringName in a._clips:
		var anim: Animation = a._clips[clip]
		var map := PackedInt32Array()
		map.resize(a._targets.size())
		map.fill(-1)
		for i in anim.get_track_count():
			var idx: int = key_of.get(String(anim.track_get_path(i)), -1)
			if idx >= 0:
				map[idx] = i
		a._tracks[clip] = map
	a._last_values.resize(a._targets.size())
	return a


func has_clip(clip: StringName) -> bool:
	return _clips.has(clip)


func clip_length(clip: StringName) -> float:
	var anim: Animation = _clips.get(clip)
	return anim.length if anim != null else 0.0


func track_count() -> int:
	return _targets.size()


func _clip_time(clip: StringName, time: float) -> float:
	var anim: Animation = _clips.get(clip)
	if anim == null:
		return 0.0
	if anim.loop_mode == Animation.LOOP_LINEAR and anim.length > 0.0:
		time = fposmod(time, anim.length)
	return clampf(time, 0.0, anim.length)


func _sample(clip: StringName, i: int, time: float) -> Variant:
	var anim: Animation = _clips[clip]
	var track: int = _tracks[clip][i]
	return null if track < 0 else anim.value_track_interpolate(track, time)


func _mix(a: Variant, b: Variant, weight: float, is_vector: bool) -> Variant:
	if b == null:
		return a
	if is_vector:
		return (a as Vector2).lerp(b as Vector2, weight)
	return lerpf(float(a), float(b), weight)


## Writes the pose. `walk_phase` is 0..1 per stride, `attack_t` / `burst_t` are 0..1 progress (or
## below 0 when inactive), `hurt_t` is 0..1 progress, `death_time` is seconds since death (-1 alive).
func apply(clock: float, walk_phase: float, moving: float, attack_t: float, hurt_t: float, burst_t: float, death_time: float, windup_t: float = -1.0) -> void:
	var idle_time: float = _clip_time(&"idle", clock)
	var attack_w: float = 0.0
	if attack_t >= 0.0 and has_clip(&"attack"):
		attack_w = EnemyDef.env(attack_t, ATTACK_FADE.x, ATTACK_FADE.y)
	# The windup holds its coiled pose until the strike replaces it.
	var windup_w: float = 0.0
	if windup_t >= 0.0 and has_clip(&"windup"):
		windup_w = smoothstep(0.0, 0.2, windup_t)
	var hurt_w: float = 0.0
	if hurt_t >= 0.0 and hurt_t < 1.0 and has_clip(&"hurt"):
		hurt_w = EnemyDef.env(hurt_t, HURT_FADE.x, HURT_FADE.y)
	var burst_w: float = 0.0
	if burst_t >= 0.0 and has_clip(&"enrage"):
		burst_w = EnemyDef.env(burst_t, ENRAGE_FADE.x, ENRAGE_FADE.y)
	var death_w: float = 0.0
	if death_time >= 0.0 and has_clip(&"death"):
		death_w = smoothstep(0.0, DEATH_FADE_IN, death_time)
	var walk_w: float = moving if has_clip(&"walk") else 0.0
	# Clip-time wrapping and length lookups are identical for every track.
	# Compute them once per pose, not hundreds of times per enemy.
	var walk_time: float = _clip_time(&"walk", walk_phase * clip_length(&"walk"))
	var attack_time: float = _clip_time(&"attack", attack_t * clip_length(&"attack"))
	var windup_time: float = _clip_time(&"windup", windup_t * clip_length(&"windup"))
	var hurt_time: float = _clip_time(&"hurt", hurt_t * clip_length(&"hurt"))
	var burst_time: float = _clip_time(&"enrage", burst_t * clip_length(&"enrage"))
	var death_sample: float = _clip_time(&"death", death_time)
	for i in _targets.size():
		var vec: bool = _vector[i]
		var v: Variant = null
		if walk_w >= 0.999:
			v = _sample(&"walk", i, walk_time)
		if v == null:
			v = _sample(&"idle", i, idle_time)
			if v == null:
				continue
			if walk_w > 0.001:
				v = _mix(v, _sample(&"walk", i, walk_time), walk_w, vec)
		if windup_w > 0.001:
			v = _mix(v, _sample(&"windup", i, windup_time), windup_w, vec)
		if attack_w > 0.001:
			v = _mix(v, _sample(&"attack", i, attack_time), attack_w, vec)
		if hurt_w > 0.001:
			v = _mix(v, _sample(&"hurt", i, hurt_time), hurt_w, vec)
		if burst_w > 0.001:
			v = _mix(v, _sample(&"enrage", i, burst_time), burst_w, vec)
		if death_w > 0.0:
			v = _mix(v, _sample(&"death", i, death_sample), death_w, vec)
		# The animator exclusively writes these tracks. Static keys do not
		# need to invalidate the same Node2D transform every rendered frame.
		if _last_values[i] != v:
			_targets[i].set(_props[i], v)
			_last_values[i] = v
	rig.refresh_light()
