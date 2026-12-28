extends RefCounted
## Effects of the local player's class skills. It composes the parts of SkillFxTable from the
## published action rows and samples them on simulation ticks, so pause, 1x to 4x, retry and menu
## need no handling of their own. Fixed pools: QUADS shader quads and SHAPES drawn shapes. Two
## planes: `floor_plane` under every body and enemy warning, `body_plane` over the bodies and
## under damage numbers. Presentation only: it reads rows and writes nothing back.

const Table := preload("res://game/presentation/fx/skill/skill_fx_table.gd")
const Part := preload("res://game/presentation/fx/skill/skill_fx_part.gd")
const Shapes := preload("res://game/presentation/fx/skill/skill_fx_shapes.gd")
const Gate := preload("res://game/presentation/fx/skill/flash_gate.gd")
const SHADERS: Dictionary = {
	&"ring": preload("res://game/presentation/fx/skill/shaders/fx_ring.gdshader"),
	&"spin": preload("res://game/presentation/fx/skill/shaders/fx_spin.gdshader"),
	&"sweep": preload("res://game/presentation/fx/skill/shaders/fx_sweep.gdshader"),
	&"crack": preload("res://game/presentation/fx/skill/shaders/fx_crack.gdshader"),
	&"flame": preload("res://game/presentation/fx/skill/shaders/fx_flame.gdshader"),
	&"beam": preload("res://game/presentation/fx/skill/shaders/fx_beam.gdshader"),
	&"flare": preload("res://game/presentation/fx/skill/shaders/fx_flare.gdshader"),
	&"claw": preload("res://game/presentation/fx/skill/shaders/fx_claw.gdshader"),
}
const QUADS: int = 14
const SHAPES: int = 12
const CAST_CAP: int = 6
## Moments (kills, shots) share the pools with skills but hold at most this many places.
const MOMENT_CAP: int = 10
const REDUCED_GAIN: float = 0.45
## Aura length when the published skill has no readable Haste.
const AURA_TICKS: int = 300
const _TAIL_TICKS: float = 6.0

## Unit quad with its own material; drawn once, then only moved and fed.
class Quad extends Node2D:
	static var _pixel: ImageTexture
	var fx := ShaderMaterial.new()
	var used: bool = false

	func _init() -> void:
		visible = false
		material = fx

	func _draw() -> void:
		if _pixel == null:
			var image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
			image.fill(Color.WHITE)
			_pixel = ImageTexture.create_from_image(image)
		draw_texture_rect(_pixel, Rect2(-0.5, -0.5, 1.0, 1.0), false)


## One accepted cast, kept to resolve its strikes.
class Cast extends RefCounted:
	var sequence: int = 0
	var action_id: StringName = &""
	var class_active: bool = false
	var look: Dictionary = {}
	var strikes: int = 1
	var seen: Dictionary = {}
	var last_contact := Vector2.INF
	var last_body := 0.0
	var planned_embers: Array[Part] = []
	var reach: float = 0.0
	var line: bool = false
	var angle: float = 0.0
	var body: float = 150.0
	var end_tick: float = 0.0
	var tint: Color = Color.WHITE


var floor_plane := Node2D.new()
var body_plane := Node2D.new()
var gate := Gate.new()
var _floor_quads: Array[Quad] = []
var _body_quads: Array[Quad] = []
var _shapes := Shapes.new()
var _floor_shapes := Shapes.new()
var _parts: Array[Part] = []
var _casts: Array[Cast] = []
var _now: float = 0.0
var _speed: int = 1
var _stretch: float = 1.0
var _reduced: bool = false
var _ground_light: float = 1.0
var _was_drawn: bool = false
static var _noise: Texture2D


func _init() -> void:
	floor_plane.name = "SkillFloorFx"
	body_plane.name = "SkillBodyFx"
	for i: int in QUADS:
		_floor_quads.append(Quad.new())
		floor_plane.add_child(_floor_quads[i])
		_body_quads.append(Quad.new())
		body_plane.add_child(_body_quads[i])
	body_plane.add_child(_shapes)
	floor_plane.add_child(_floor_shapes)


func set_mode(speed: int, time_scale: float, reduced: bool) -> void:
	_speed = speed
	_stretch = maxf(1.0, float(speed) / time_scale)
	_reduced = reduced
	_shapes.strength = REDUCED_GAIN if reduced else 1.0
	_shapes.few = _lite()
	_floor_shapes.strength = _shapes.strength
	_floor_shapes.few = _shapes.few
	if _lite():
		for cast: Cast in _casts:
			cast.planned_embers.clear()
		for i: int in range(_parts.size() - 1, -1, -1):
			if not _parts[i].spec.get("lite", false):
				_free_at(i)
	for part: Part in _parts:
		if part.quad != null:
			part.quad.fx.set_shader_parameter(&"gain", _gain(part))


## Dims the parts on the floor plane, through `gain`: these shaders do not see a node's modulate.
func set_ground_light(light: float) -> void:
	if is_equal_approx(light, _ground_light):
		return
	_ground_light = light
	_floor_shapes.modulate = Color(light, light, light)
	for part: Part in _parts:
		if part.quad != null and part.spec.get("back", false):
			part.quad.fx.set_shader_parameter(&"gain", _gain(part))


func _lite() -> bool:
	return _reduced or _speed >= 4


## True for a cast this layer drew, so the caller leaves out its generic weapon arc.
func owns(sequence: int) -> bool:
	var cast := _cast_of(sequence)
	return cast != null and cast.class_active and Table.has_look(cast.action_id)


## Tint of a skill's hits, or `other` for one without a look.
static func tint_of(action_id: StringName, other: Color) -> Color:
	return Table.look(action_id)["tint"] if Table.has_look(action_id) else other


func is_heavy(sequence: int) -> bool:
	var cast := _cast_of(sequence)
	return cast != null and (cast.look.has("kick") or cast.look.has("kick_last"))


static func has_look(action_id: StringName) -> bool:
	return Table.has_look(action_id)


## A skill or weapon active was accepted: its planned parts are placed now.
func begin(row: Dictionary, ground: Vector2, body: float, family_color: Color) -> void:
	var cast := Cast.new()
	cast.sequence = int(row.get("action_instance_id", 0))
	if _cast_of(cast.sequence) != null:
		return
	cast.action_id = StringName(row.get("action_def_id", &""))
	cast.class_active = row.get("action_category") == ActionDef.CLASS_ACTIVE
	cast.look = Table.look(cast.action_id)
	cast.body = body
	cast.tint = family_color
	cast.end_tick = float(row.get("end_tick", row.get("tick", 0)))
	var authored := V101SkillCombatCatalog.definition(cast.action_id)
	var planned: Array = row.get("planned_impact_ticks", [])
	cast.strikes = planned.size() if not planned.is_empty() else maxi(1, (authored.get("impacts", [0]) as Array).size())
	var shape: Variant = row.get("area_shape")
	var center := ground
	var target: Variant = row.get("target_position")
	if target is Vector2 and target.is_finite():
		cast.angle = ground.angle_to_point(target)
	if shape is Dictionary:
		center = shape.get("center", ground)
		cast.angle = (shape["facing"] as Vector2).angle()
		cast.line = int(shape["kind"]) == ImpactShape.Kind.LINE
		cast.reach = maxf(float(shape["radius"]), float(shape["range_units"]))
	while _casts.size() >= CAST_CAP:
		_casts.pop_front()
	_casts.append(cast)
	var start := float(row.get("start_tick", row.get("tick", 0)))
	_now = maxf(_now, start)
	var impact := float(row.get("area_impact_tick", row.get("release_tick", start)))
	var seed_value := int(row.get("event_id", 0))
	_place_all(cast, &"cast", start, ground, body, cast.angle, seed_value)
	_place_all(cast, &"impact", impact, ground, body, cast.angle, seed_value)
	_place_all(cast, &"area", impact, center, body, cast.angle, seed_value)
	for spec: Dictionary in cast.look["parts"]:
		if spec["on"] == &"launch":
			var launch := maxf(start, impact - float(spec["life"]))
			if spec.has("fan") and shape is Dictionary:
				var count: int = spec["fan"]
				var half_angle: float = shape["half_angle_radians"]
				for i: int in count:
					var offset := lerpf(-half_angle, half_angle, float(i) / float(count - 1))
					var tip := ground + Vector2.from_angle(cast.angle + offset) * cast.reach
					_place_flight(cast, spec, launch, ground, tip + Vector2.UP * body * 0.5, body, impact - launch, seed_value + i)
			else:
				_place_flight(cast, spec, launch, ground, center, body, impact - launch, seed_value)
	if planned.is_empty():
		planned = [impact]
	for index: int in planned.size():
		_place_all(cast, &"planned", float(planned[index]), center, body, cast.angle, seed_value, index)
	var duration := int(row.get("area_zone_duration_ticks", 0))
	var interval := int(row.get("area_zone_pulse_interval_ticks", 0))
	if duration > 0 and interval > 0:
		_place_zone(cast, impact, center, body, duration, interval, seed_value)
	if cast.look.has("aura"):
		_place_aura(cast, impact, ground, authored, seed_value)


## One of Table.MOMENTS at a body, in the caller's colours.
func moment(id: StringName, tick: float, ground: Vector2, body: float, angle: float, core: Color, edge: Color, seed_value: int) -> void:
	var live: int = moment_parts()
	for spec: Dictionary in Table.MOMENTS[id]:
		if live >= MOMENT_CAP:
			return
		var part := Part.new()
		part.spec = spec
		part.sequence = -1
		part.start = maxf(tick, _now) + float(spec.get("d", 0)) * _stretch
		part.end = part.start + float(spec["life"]) * _stretch
		part.ground = ground
		part.body = body
		part.angle = angle
		part.stretch = _stretch
		part.seed_value = (seed_value * 7919 + live * 131) & 0x7fffffff
		part.color_core = spec.get("core", core)
		part.color_edge = spec.get("edge", edge)
		_admit(part, false)
		live += 1


## A landed hit of a known cast: once per strike, and once per body. Returns the camera kick
## the strike asks for, in pixels.
func strike(row: Dictionary, victim_ground: Vector2, victim_body: float, hero_ground: Vector2) -> float:
	var cast := _cast_of(int(row.get("action_instance_id", 0)))
	if cast == null or bool(row.get("mastery_secondary", false)) or row.get("delivery_kind") == StatusDef.BURN:
		return 0.0
	var tick := float(row.get("tick", _now))
	var index := int(row.get("impact_index", 0))
	var aim: Vector2 = row.get("area_facing", Vector2.ZERO)
	var angle: float = cast.angle if aim == Vector2.ZERO else aim.angle()
	var seed_value := int(row.get("event_id", 0))
	_place_all(cast, &"victim", tick, victim_ground, victim_body, angle, seed_value, index)
	if cast.seen.has(index):
		return 0.0
	cast.seen[index] = true
	if row.get("delivery_kind") != ActionDef.PROJECTILE:
		var chain := bool(cast.look.get("chain", false))
		var linked := chain and cast.last_contact.is_finite()
		_place_path(cast, index, tick, cast.last_contact if linked else hero_ground, victim_ground,
			cast.last_body if linked else cast.body, victim_body, seed_value)
		if chain:
			cast.last_contact = victim_ground
			cast.last_body = victim_body
	var final_strike := cast.strikes > 1 and index == cast.strikes - 1
	if _speed >= 4 and not gate.allow(&"strike"):
		if final_strike:
			_place_all(cast, &"last", tick, hero_ground, cast.body, angle, seed_value, index, true)
		return 0.0
	_place_all(cast, &"strike", tick, hero_ground, cast.body, angle, seed_value, index)
	var kick := float(cast.look.get("kick", 0.0))
	if final_strike:
		_place_all(cast, &"last", tick, hero_ground, cast.body, angle, seed_value, index)
		kick = maxf(kick, float(cast.look.get("kick_last", 0.0)))
	return kick


## A cancelled action owes nothing further: planned parts go, running ones die down.
func cancel(sequence: int) -> void:
	var cast := _cast_of(sequence)
	if cast != null:
		cast.planned_embers.clear()
	for i: int in range(_parts.size() - 1, -1, -1):
		var part := _parts[i]
		if part.sequence != sequence:
			continue
		if part.start > _now:
			_free_at(i)
		elif part.pulse_ticks == 0 and int(part.spec.get("life", 1)) == 0:
			part.end = minf(part.end, _now + _TAIL_TICKS)


func extend_rampage(count: int) -> void:
	var source: Part
	var marks: Part
	for part: Part in _parts:
		if part.aura and part.action_id == &"warrior_rampage":
			part.end += 60.0
			if part.spec["k"] == &"horns":
				marks = part
			else:
				source = part
	if source == null:
		return
	if marks == null:
		marks = Part.new()
		marks.spec = {"k": &"horns", "lite": true}
		marks.aura = true
		marks.follows = true
		marks.ground = source.ground
		marks.body = source.body
		marks.action_id = source.action_id
		marks.sequence = source.sequence
		marks.start = _now
		marks.end = source.end
		_admit(marks)
	marks.spec["count"] = clampi(count, 1, 4)


func fang(at: Vector2, angle: float) -> void:
	var part := Part.new()
	part.spec = {"k": &"fang", "lite": true}
	part.ground = at
	part.angle = angle
	part.start = _now
	part.end = _now + 12.0
	_admit(part)


func follow(at: Vector2) -> void:
	for part: Part in _parts:
		if part.follows:
			part.ground = at


## `now` is the resolved simulation tick plus interpolation.
func sample(now: float) -> void:
	_now = now
	_shapes.parts.clear()
	_floor_shapes.parts.clear()
	for i: int in range(_parts.size() - 1, -1, -1):
		if now >= _parts[i].end:
			_free_at(i)
	for cast: Cast in _casts:
		while not cast.planned_embers.is_empty() and now >= cast.planned_embers[0].start:
			var embers: Part = cast.planned_embers.pop_front()
			if now < embers.end:
				_admit(embers, false)
	for i: int in range(_parts.size() - 1, -1, -1):
		var part := _parts[i]
		if part.quad != null:
			_feed(part)
		elif now >= part.start:
			var painter := _floor_shapes if part.spec.get("back", false) else _shapes
			painter.parts.append(part)
	var has_shapes := not _shapes.parts.is_empty() or not _floor_shapes.parts.is_empty()
	if _was_drawn or has_shapes:
		_shapes.now = now
		_floor_shapes.now = now
		_shapes.refresh()
		_floor_shapes.refresh()
	_was_drawn = has_shapes


func clear() -> void:
	while not _parts.is_empty():
		_free_at(_parts.size() - 1)
	_casts.clear()
	_shapes.parts.clear()
	_floor_shapes.parts.clear()
	_shapes.refresh()
	_floor_shapes.refresh()
	_was_drawn = false
	_now = 0.0


func live_parts() -> int:
	return _parts.size()


## Places held by moments; the rest belong to skills.
func moment_parts() -> int:
	var n: int = 0
	for part: Part in _parts:
		n += 1 if part.sequence < 0 else 0
	return n


func aura_count() -> int:
	var n: int = 0
	for part: Part in _parts:
		n += 1 if part.aura else 0
	return n


func capacity() -> int:
	return QUADS * 2 + SHAPES


func _cast_of(sequence: int) -> Cast:
	for cast: Cast in _casts:
		if cast.sequence == sequence:
			return cast
	return null


func _place_all(cast: Cast, moment: StringName, tick: float, ground: Vector2, body: float, angle: float,
		seed_value: int, index: int = 0, silhouette: bool = false) -> void:
	for spec: Dictionary in cast.look["parts"]:
		if spec["on"] != moment or (silhouette and spec["k"] != &"fist"):
			continue
		if _lite() and not spec.get("lite", false):
			continue
		var part := _part(cast, spec, tick + float(spec.get("d", 0)) * (_stretch if moment != &"cast" else 1.0), ground, body, angle, seed_value)
		var life := float(spec["life"])
		part.end = part.start + life * _stretch if life > 0.0 else maxf(cast.end_tick, part.start) + _TAIL_TICKS
		part.follows = not spec.get("stay", false) and moment not in [&"victim", &"area"]
		part.mirrored = spec.get("flip", false) and index % 2 == 1
		if silhouette:
			# The last contact remains legible when the fast-mode flash budget is spent.
			part.spec = spec.merged({"unlit": true})
		if moment == &"planned" and spec["k"] == &"embers":
			# Reserve pool places for rain during windup. Landing embers only use spare places.
			cast.planned_embers.append(part)
		else:
			_admit(part)


## True projectile flights read the published trajectory. Instant volleys use _place_path on hit.
func release(row: Dictionary, hero_body: float, target_body: float) -> void:
	var cast := _cast_of(int(row.get("action_instance_id", 0)))
	if cast == null:
		return
	var path: Dictionary = row["trajectory"]
	_place_path(cast, int(row.get("impact_index", 0)), float(row["tick"]), path["origin"], path["endpoint"],
		hero_body, target_body, int(row.get("event_id", 0)), float(path["arrival_tick"]) - float(row["tick"]))


func _place_path(cast: Cast, index: int, tick: float, origin: Vector2, endpoint: Vector2, hero_body: float,
		target_body: float, seed_value: int, travel: float = 0.0) -> void:
	for spec: Dictionary in cast.look["parts"]:
		if spec["on"] != &"path" or (spec.get("first", false) and index != 0):
			continue
		var flight_ticks := travel if travel > 0.0 else float(spec["life"]) * _stretch
		_place_flight(cast, spec, tick, origin, endpoint - Vector2(0.0, target_body * 0.50),
			hero_body, flight_ticks, seed_value)


func _place_flight(cast: Cast, spec: Dictionary, tick: float, origin: Vector2, endpoint: Vector2,
		body: float, travel: float, seed_value: int) -> void:
	var part := _part(cast, spec, tick, origin, body, origin.angle_to_point(endpoint), seed_value)
	part.endpoint = endpoint
	part.end = part.start + maxf(1.0, travel)
	_admit(part)


func _place_zone(cast: Cast, tick: float, center: Vector2, body: float, duration: int, interval: int, seed_value: int) -> void:
	for spec: Dictionary in cast.look["parts"]:
		if spec["on"] != &"zone":
			continue
		var part := _part(cast, spec, tick, center, body, cast.angle, seed_value)
		part.end = part.start + duration
		part.pulse_ticks = interval
		_admit(part)


func _place_aura(cast: Cast, tick: float, ground: Vector2, authored: Dictionary, seed_value: int) -> void:
	for i: int in range(_parts.size() - 1, -1, -1):
		if _parts[i].aura and _parts[i].action_id == cast.action_id:
			_free_at(i)
	var ticks: int = AURA_TICKS
	for status: Dictionary in authored.get("statuses", []):
		if status.get("id") == StatusDef.HASTE:
			ticks = int(status.get("duration_ticks", ticks))
	for spec: Dictionary in cast.look["aura"]:
		var part := _part(cast, spec, tick, ground, cast.body, cast.angle, seed_value)
		part.aura = true
		part.follows = true
		part.end = tick + float(ticks)
		_admit(part)


func _part(cast: Cast, spec: Dictionary, start: float, ground: Vector2, body: float, angle: float, seed_value: int) -> Part:
	var part := Part.new()
	part.spec = spec
	part.sequence = cast.sequence
	part.action_id = cast.action_id
	part.start = maxf(start, _now)
	part.ground = ground
	part.body = body
	part.angle = angle
	part.reach = cast.reach
	part.line = cast.line
	part.stretch = _stretch
	part.seed_value = (seed_value * 7919 + _parts.size() * 131) & 0x7fffffff
	part.color_core = spec.get("core", Color.WHITE)
	part.color_edge = spec.get("edge", cast.tint)
	return part


## Takes a pool place. With `push`, a full pool gives up the part nearest its end; never an aura.
func _admit(part: Part, push: bool = true) -> void:
	if _lite() and not part.spec.get("lite", false):
		return
	var is_shape: bool = part.spec["k"] in Shapes.NAMES
	var pool: Array[Quad] = _floor_quads if part.spec.get("back", false) else _body_quads
	if is_shape:
		var drawn: int = 0
		for other: Part in _parts:
			drawn += 1 if other.quad == null else 0
		if drawn >= SHAPES and not (push and _evict(func(other: Part) -> bool: return other.quad == null)):
			return
	else:
		var free := _free_quad(pool)
		if free == null and push and _evict(func(other: Part) -> bool: return other.quad != null and pool.has(other.quad)):
			free = _free_quad(pool)
		if free == null:
			return
		_dress(free, part)
	_parts.append(part)


static func _free_quad(pool: Array[Quad]) -> Quad:
	for quad: Quad in pool:
		if not quad.used:
			return quad
	return null


func _evict(fits: Callable) -> bool:
	var pick: int = -1
	for i: int in _parts.size():
		if not _parts[i].aura and _parts[i].pulse_ticks == 0 and fits.call(_parts[i]) and (pick < 0 or _parts[i].end < _parts[pick].end):
			pick = i
	if pick >= 0:
		_free_at(pick)
	return pick >= 0


func _free_at(index: int) -> void:
	var quad := _parts[index].quad as Quad
	if quad != null:
		quad.used = false
		quad.visible = false
	_parts.remove_at(index)


func _gain(part: Part) -> float:
	return float(part.spec.get("gain", 1.0)) * (REDUCED_GAIN if _reduced else 1.0) \
		* (_ground_light if part.spec.get("back", false) else 1.0)


func _dress(quad: Quad, part: Part) -> void:
	quad.used = true
	part.quad = quad
	var fx := quad.fx
	fx.shader = SHADERS[part.spec["k"]]
	fx.set_shader_parameter(&"noise_tex", _noise_texture())
	fx.set_shader_parameter(&"seed", float(part.seed_value % 997) / 997.0)
	fx.set_shader_parameter(&"core", part.color_core)
	fx.set_shader_parameter(&"edge", part.color_edge)
	fx.set_shader_parameter(&"p", part.spec.get("p", Vector4.ZERO))
	fx.set_shader_parameter(&"solid", float(part.spec.get("solid", 0.0)))
	fx.set_shader_parameter(&"gain", _gain(part))
	_feed(part)


func _feed(part: Part) -> void:
	var quad := part.quad as Quad
	quad.visible = _now >= part.start
	if not quad.visible:
		return
	quad.fx.set_shader_parameter(&"t", part.progress(_now))
	quad.fx.set_shader_parameter(&"clock", part.clock(_now))
	var size := part.extent()
	var at := part.anchor()
	var turn: float = 0.0
	var down: float = 1.0
	if part.line and part.spec.has("fit"):
		turn = part.angle
		at += Vector2.from_angle(turn) * size.x * 0.5
	elif part.spec.get("turn", false):
		turn = part.angle
		down = -1.0 if cos(turn) < 0.0 else 1.0
		turn += float(part.spec.get("tilt", 0.0)) * down * (-1.0 if part.mirrored else 1.0)
	else:
		turn = float(part.spec.get("tilt", 0.0))
	if part.spec["k"] in [&"flame", &"beam"]:
		at.y -= size.y * 0.5 - 5.0
	if part.mirrored:
		down = -down
	quad.transform = Transform2D(turn, Vector2(size.x, size.y * down), 0.0, at)


static func _noise_texture() -> Texture2D:
	if _noise == null:
		var source := FastNoiseLite.new()
		source.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		source.frequency = 0.03
		source.fractal_octaves = 3
		_noise = ImageTexture.create_from_image(source.get_seamless_image(128, 128))
	return _noise
