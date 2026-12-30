extends Node2D
## Ground warnings for enemy area actions. Geometry comes only from the published
## ACTION_STARTED row; progress comes from simulation ticks, so it freezes with the
## simulation. A fixed pool is built once: a running warning only changes node transforms
## and modulation, never allocates or redraws.
##
## Reading a warning (no reliance on hue): a dark-under-bright double outline with inward
## teeth marks the area that will be hit; a fill grows from the origin and meets the outline
## exactly at impact; a white flash marks the impact. A lingering zone has a dashed outline
## and speckles instead of teeth.

const CollapseBoundary := preload("res://game/presentation/fx/collapse_boundary.gd")
const SHELTER_EDGE := Color("e2ffe4")
const BLINK_EDGE := Color("e7d3ff")
const BLINK_IDS := [&"v101_phaser_blink", &"v101_herald_blink"]
const SIGIL := &"v101_caster_sigil"
const Batch := preload("res://game/presentation/enemies/rig/enemy_shape_batch.gd")

const POOL_SIZE: int = 32
const FLASH_TICKS: float = 9.0
const ARC_STEPS: int = 48
const WARN: Color = Color(1.0, 0.63, 0.1)
const WARN_EDGE: Color = Color(1.0, 0.93, 0.62)
const DARK: Color = Color(0.02, 0.01, 0.03, 0.85)
const ZONE: Color = Color(0.52, 0.86, 0.16)
const ZONE_EDGE: Color = Color(0.86, 1.0, 0.45)


class Slot extends Node2D:
	var active: bool = false
	var actor_id: int = -1
	var action_id: StringName = &""
	var sequence: int = 0
	var serial: int = 0
	var kind: int = ImpactShape.Kind.CIRCLE
	var radius: float = 0.0
	var inner_radius: float = 0.0
	var range_units: float = 0.0
	var width: float = 0.0
	var half_angle: float = PI
	var warning_tick: int = 0
	var impact_tick: int = 0
	## 0 for a warning without a lingering zone.
	var zone_ticks: int = 0
	var pulse_ticks: int = 0
	var zone_live: bool = false
	## The caster is already dead: the warning stays until it lands or the player is gone.
	var detached: bool = false
	var progress: float = 0.0
	var shelter_tip: bool = false
	var restored_zone: bool = false
	var restored_dash: bool = false
	var end_tick: int = -1
	var base: Node2D
	var grow: Node2D
	## Outline repeated above the bodies, shown only for a detached warning: a small circle
	## at a corpse is otherwise covered by the pile standing on it.
	var rim: Node2D

	func _init() -> void:
		base = Node2D.new()
		grow = Node2D.new()
		for node: Node2D in [base, grow]:
			node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			add_child(node)
		base.draw.connect(_draw_base)
		grow.draw.connect(_draw_grow)
		rim = Node2D.new()
		rim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		rim.z_index = 1
		rim.visible = false
		rim.draw.connect(_draw_rim)
		add_child(rim)
		visible = false

	## Local-space boundary loops (origin at the shape centre, +X along its facing).
	func outlines() -> Array[PackedVector2Array]:
		var loops: Array[PackedVector2Array] = []
		match kind:
			ImpactShape.Kind.CIRCLE, ImpactShape.Kind.OUTSIDE_CIRCLE:
				loops.append(_arc(radius, -PI, PI, false))
			ImpactShape.Kind.RING:
				loops.append(_arc(radius, -PI, PI, false))
				if inner_radius > 0.0:
					loops.append(_arc(inner_radius, -PI, PI, false))
			ImpactShape.Kind.CONE:
				if half_angle >= PI - 0.001:
					loops.append(_arc(range_units, -PI, PI, false))
				else:
					var loop := PackedVector2Array([Vector2.ZERO])
					loop.append_array(_arc(range_units, -half_angle, half_angle, true))
					loops.append(loop)
			ImpactShape.Kind.LINE:
				var half: float = width * 0.5
				loops.append(PackedVector2Array([Vector2(0, -half), Vector2(range_units, -half),
					Vector2(range_units, half), Vector2(0, half)]))
		return loops

	func _arc(at_radius: float, from: float, to: float, include_end: bool) -> PackedVector2Array:
		var out := PackedVector2Array()
		var steps: int = maxi(8, int(ceil(ARC_STEPS * (to - from) / TAU)))
		for i: int in (steps + 1 if include_end else steps):
			out.append(Vector2.from_angle(lerpf(from, to, float(i) / float(steps))) * at_radius)
		return out

	func _fill(canvas: Node2D, color: Color) -> void:
		var loops := outlines()
		if loops.is_empty():
			return
		var outer: PackedVector2Array = loops[0]
		var n: int = outer.size()
		match kind:
			ImpactShape.Kind.LINE:
				Batch.quad(canvas, outer[0], outer[1], outer[2], outer[3], color)
			ImpactShape.Kind.RING:
				var inner: PackedVector2Array = _arc(inner_radius, -PI, PI, false) if inner_radius > 0.0 else PackedVector2Array()
				for i: int in n:
					var j: int = (i + 1) % n
					if inner.is_empty():
						Batch.triangle(canvas, Vector2.ZERO, outer[i], outer[j], color)
					else:
						Batch.quad(canvas, inner[i], outer[i], outer[j], inner[j], color)
			_:
				var closed: bool = outer[0] != Vector2.ZERO
				for i: int in (n if closed else n - 1):
					Batch.triangle(canvas, Vector2.ZERO, outer[i], outer[(i + 1) % n], color)

	func _draw_base() -> void:
		if not active:
			return
		if kind == ImpactShape.Kind.OUTSIDE_RECT:
			return # The active and preview borders both come from the snapshot.
		if kind == ImpactShape.Kind.OUTSIDE_CIRCLE:
			_draw_shelter()
			return
		if action_id in BLINK_IDS:
			_draw_blink(base, false)
			return
		if zone_live:
			_fill(base, Color(ZONE, 0.24))
			for loop: PackedVector2Array in outlines():
				Batch.stroke(base, loop, true, 5.0, DARK)
				_dashes(base, loop, 3.0, ZONE_EDGE)
			for i: int in 9:
				var spot := Vector2.from_angle(i * 2.399) * radius * (0.2 + 0.07 * (i % 9))
				Batch.disc(base, spot, 3.6, DARK)
				Batch.disc(base, spot, 2.4, ZONE_EDGE)
			return
		_fill(base, Color(WARN, 0.17))
		for loop: PackedVector2Array in outlines():
			Batch.stroke(base, loop, true, 9.0, DARK)
			Batch.stroke(base, loop, true, 4.2, WARN_EDGE)
		_teeth(base)

	func _draw_shelter() -> void:
		var loop := outlines()[0]
		Batch.stroke(base, loop, true, 8.0, DARK)
		Batch.stroke(base, loop, true, 3.4, SHELTER_EDGE)
		for i in 8:
			var axis := Vector2.from_angle(i * TAU / 8.0)
			var p := axis * radius
			var wing := axis.orthogonal() * 7.0
			var leaf := PackedVector2Array([p + wing, p - axis * 13.0, p - wing])
			Batch.stroke(base, leaf, false, 5.0, DARK)
			Batch.stroke(base, leaf, false, 2.6, SHELTER_EDGE)
		if shelter_tip:
			var caption := base.tr("Hollow leaf · shelter inside")
			var font := ThemeDB.fallback_font
			var pos := Vector2(-110, radius + 27.0)
			base.draw_string_outline(font, pos, caption, HORIZONTAL_ALIGNMENT_CENTER, 220, 17, 5, DARK)
			base.draw_string(font, pos, caption, HORIZONTAL_ALIGNMENT_CENTER, 220, 17, SHELTER_EDGE)

	func _draw_blink(canvas: Node2D, inner: bool) -> void:
		for side: float in [-1.0, 1.0]:
			var from: float = side * PI * 0.5 - 1.2
			var to: float = side * PI * 0.5 + 1.2
			var loop := _arc(radius * (0.77 if inner else 1.0), from, to, true)
			Batch.stroke(canvas, loop, false, 7.0, DARK)
			Batch.stroke(canvas, loop, false, 2.8 if inner else 3.6, BLINK_EDGE)

	func _draw_rim() -> void:
		if not active:
			return
		for loop: PackedVector2Array in outlines():
			Batch.stroke(rim, loop, true, 5.0, Color(DARK, 0.7))
			Batch.stroke(rim, loop, true, 2.0, WARN_EDGE)

	func _draw_grow() -> void:
		if not active or zone_live or kind in [ImpactShape.Kind.OUTSIDE_CIRCLE, ImpactShape.Kind.OUTSIDE_RECT]:
			return
		if action_id in BLINK_IDS:
			_draw_blink(grow, true)
			return
		if action_id == SIGIL:
			Batch.stroke(grow, _arc(radius, -PI, PI, false), true, 7.0, WARN_EDGE)
			return
		if kind == ImpactShape.Kind.RING:
			# The hole stays safe: a bright rim travels from the inner to the outer edge.
			Batch.stroke(grow, _arc(radius, -PI, PI, false), true, 6.0, Color(WARN_EDGE, 0.9))
			return
		_fill(grow, Color(WARN, 0.46))
		if kind == ImpactShape.Kind.LINE:
			Batch.stroke(grow, PackedVector2Array([Vector2(range_units, -width * 0.5), Vector2(range_units, width * 0.5)]),
				false, 5.0, WARN_EDGE)
			return
		var loop: PackedVector2Array = outlines()[0]
		# The growing rim is scaled with the fill, so it is authored wide.
		Batch.stroke(grow, loop, true, 8.0, Color(WARN_EDGE, 0.95))

	## Inward teeth along the boundary: the shape cue that reads without colour.
	func _teeth(canvas: Node2D) -> void:
		var points := PackedVector2Array()
		var inward: Array[Vector2] = []
		match kind:
			ImpactShape.Kind.LINE:
				for i: int in 5:
					var x: float = range_units * (i + 0.5) / 5.0
					points.append(Vector2(x, -width * 0.5))
					inward.append(Vector2.DOWN)
					points.append(Vector2(x, width * 0.5))
					inward.append(Vector2.UP)
			_:
				var reach: float = range_units if kind == ImpactShape.Kind.CONE else radius
				var span: float = half_angle if kind == ImpactShape.Kind.CONE else PI
				var count: int = maxi(3, int(round(8.0 * span / PI)))
				for i: int in count:
					var angle: float = -span + 2.0 * span * (i + 0.5) / count
					points.append(Vector2.from_angle(angle) * reach)
					inward.append(-Vector2.from_angle(angle))
		var size: float = clampf((width if kind == ImpactShape.Kind.LINE else maxf(radius, range_units)) * 0.18, 7.0, 16.0)
		for i: int in points.size():
			var tip: Vector2 = points[i] + inward[i] * size
			var side: Vector2 = inward[i].orthogonal() * size * 0.45
			Batch.triangle(canvas, points[i] + side, tip, points[i] - side, WARN_EDGE)

	func _dashes(canvas: Node2D, loop: PackedVector2Array, w: float, color: Color) -> void:
		for i: int in range(0, loop.size(), 2):
			Batch.stroke(canvas, PackedVector2Array([loop[i], loop[(i + 1) % loop.size()]]), false, w, color)


var _slots: Array[Slot] = []
var _generation: int = -1
var _tick: int = 0
var _serial: int = 0
var _player_id: int = -1
var _sources: Dictionary = {}
var _boundary := CollapseBoundary.new()
var _seen_shelter_tip := false


func _init() -> void:
	_boundary.name = "CollapseBoundary"
	add_child(_boundary)
	for i: int in POOL_SIZE:
		var slot := Slot.new()
		slot.name = "Telegraph%d" % i
		_slots.append(slot)
		add_child(slot)


# --- input ------------------------------------------------------------------------------------
func observe_snapshot(snapshot: SimulationSnapshot) -> void:
	if snapshot == null:
		return
	if snapshot.generation != _generation:
		clear()
		_generation = snapshot.generation
	if not snapshot.running:
		# The attempt ended: nothing left to warn about.
		clear()
		return
	_tick = snapshot.tick
	_boundary.project(snapshot.collapse_shape, snapshot.collapse_future_shape)
	_sources.clear()
	_player_id = -1
	for entry: CombatantSnapshot in snapshot.actors:
		var id: int = entry.actor.actor.actor_id
		if entry.team == Combatant.Team.PLAYER:
			_player_id = id
		else:
			_sources[id] = entry.actor.definition_id
	for slot: Slot in _slots:
		# Pending warnings are cancelled with their caster and zones end with their source.
		if slot.active and (_player_id < 0 if slot.detached else not _sources.has(slot.actor_id)):
			_release(slot)
	sample(0.0)


func apply_action_row(row: Dictionary) -> void:
	if int(row.get("generation", -1)) != _generation:
		return
	match row.get("type"):
		SimEvent.ACTION_STARTED:
			if row.has("area_shape"):
				_add(row)
		SimEvent.ATTACK_HIT, SimEvent.ACTION_MISSED:
			# A restored first-contact dash remains live until the real
			# contact/whiff row retires its current path, not an old flash.
			for slot: Slot in _slots:
				if slot.active and slot.restored_dash and slot.actor_id == int(row.get("actor_id", -1)) and slot.sequence == int(row.get("action_instance_id", 0)):
					_release(slot)
		SimEvent.ACTION_CANCELLED:
			for slot: Slot in _slots:
				if (slot.active and not slot.zone_live and slot.actor_id == int(row.get("actor_id", -1))
						and slot.sequence == int(row.get("action_instance_id", 0))):
					_release(slot)


func apply_events(rows: Array[Dictionary]) -> void:
	for row: Dictionary in rows:
		if row.get("type") == SimEvent.ACTOR_DIED and int(row.get("generation", -1)) == _generation:
			for slot: Slot in _slots:
				if slot.active and not slot.detached and slot.actor_id == int(row.get("actor_id", -1)):
					_release(slot)


func clear() -> void:
	_boundary.project(null, null)
	_seen_shelter_tip = false
	for slot: Slot in _slots:
		if slot.active:
			_release(slot)


## On-demand current-area restore uses only the B1 admitted state, not
## synthesized ACTION_STARTED rows. Collapse is already projected by render().
func current_ground_slots(cues: Dictionary) -> int:
	var count := 0
	for row: Dictionary in cues.get("areas", []):
		if row.source_team != Combatant.Team.ENEMY:
			continue
		var shape: Dictionary = row.area_shape
		if int(shape.kind) == ImpactShape.Kind.OUTSIDE_RECT and not cues.get("collapse_shape", {}).is_empty():
			continue
		count += maxi(1, shape.offsets.size())
	return count


func can_restore_current(cues: Dictionary) -> bool:
	return current_ground_slots(cues) <= POOL_SIZE


func restore_current(cues: Dictionary) -> bool:
	if cues.get("status") != &"ok" or cues.get("generation") != _generation or cues.get("next_tick") != _tick or not can_restore_current(cues):
		return false
	for row: Dictionary in cues.get("areas", []):
		if row.source_team != Combatant.Team.ENEMY:
			continue
		if int(row.area_shape.kind) == ImpactShape.Kind.OUTSIDE_RECT and not cues.get("collapse_shape", {}).is_empty():
			continue
		_add(row, true)
	return true


func _add(row: Dictionary, silent: bool = false) -> void:
	var actor_id: int = int(row.get("actor_id", -1))
	if actor_id == _player_id:
		return
	var shape: Dictionary = row["area_shape"]
	var facing: Vector2 = shape["facing"]
	var center: Vector2 = shape["center"]
	var zone: Dictionary = AreaBossContent.record(_sources.get(actor_id, &"")).get("actions", {}).get(
		row.get("action_def_id"), {}).get("zone", {})
	var offsets: PackedVector2Array = shape["offsets"]
	var count: int = maxi(1, offsets.size())
	for i: int in count:
		var slot := _claim()
		slot.active = true
		slot.actor_id = actor_id
		slot.action_id = StringName(row.get("action_def_id", ""))
		slot.sequence = int(row.get("action_instance_id", 0))
		_serial += 1
		slot.serial = _serial
		slot.kind = int(shape["kind"])
		slot.shelter_tip = not silent and slot.kind == ImpactShape.Kind.OUTSIDE_CIRCLE and not _seen_shelter_tip
		_seen_shelter_tip = _seen_shelter_tip or slot.kind == ImpactShape.Kind.OUTSIDE_CIRCLE
		slot.radius = shape["radius"]
		slot.inner_radius = shape["inner_radius"]
		slot.range_units = shape["range_units"]
		slot.width = shape["width"]
		slot.half_angle = shape["half_angle_radians"]
		slot.warning_tick = int(row["area_warning_tick"])
		slot.impact_tick = int(row["area_impact_tick"])
		slot.zone_ticks = int(zone.get("duration_ticks", 0))
		slot.pulse_ticks = int(zone.get("pulse_ticks", 0))
		slot.zone_live = false
		slot.restored_zone = silent and row.get("kind") == &"zone"
		slot.restored_dash = silent and row.get("kind") == &"dash_travel"
		slot.end_tick = int(row.get("end_tick", -1))
		if slot.restored_zone:
			slot.impact_tick = int(row["zone_start_tick"])
			slot.zone_ticks = int(row["zone_duration_ticks"])
			slot.pulse_ticks = int(row["zone_pulse_interval_ticks"])
		slot.detached = row.get("area_detached", false)
		# Repeats sit in the facing frame, exactly as ImpactShape.contains() reads them.
		slot.position = center if offsets.is_empty() else center + offsets[i].rotated(facing.angle())
		slot.rotation = facing.angle()
		slot.visible = true
		slot.base.queue_redraw()
		slot.grow.queue_redraw()
		slot.rim.visible = slot.detached or slot.action_id in [&"v101_ember_khan_storm", &"v101_abbess_of_tides_tidal_wave", &"v101_gearwright_overheat", &"v101_charger_charge", &"v101_iron_bailiff_charge", &"v101_iron_bailiff_vent", &"v101_vent_keeper_attack"]
		if slot.action_id == SIGIL:
			slot.rim.visible = true
		slot.rim.queue_redraw()
		_sample_slot(slot, float(_tick - 1) if silent else float(slot.warning_tick))


## A free slot, else the oldest one (zones first): warnings are never dropped for a zone.
func _claim() -> Slot:
	var oldest: Slot
	for slot: Slot in _slots:
		if not slot.active:
			return slot
		if oldest == null or (slot.zone_live and not oldest.zone_live) or (slot.zone_live == oldest.zone_live and slot.serial < oldest.serial):
			oldest = slot
	_release(oldest)
	return oldest


func _release(slot: Slot) -> void:
	slot.active = false
	slot.zone_live = false
	slot.restored_zone = false
	slot.restored_dash = false
	slot.visible = false
	slot.actor_id = -1


# --- animation --------------------------------------------------------------------------------
## `interpolation` is the fraction of the next fixed tick already shown.
func sample(interpolation: float) -> void:
	var now: float = float(_tick - 1) + clampf(interpolation, 0.0, 1.0)
	for slot: Slot in _slots:
		if slot.active:
			_sample_slot(slot, now)


func _sample_slot(slot: Slot, now: float) -> void:
	var impact: float = float(slot.impact_tick)
	if now < impact:
		var p: float = clampf((now - slot.warning_tick) / maxf(1.0, impact - slot.warning_tick), 0.0, 1.0)
		slot.progress = p
		var scale_to: float = maxf(0.02, p)
		if slot.kind == ImpactShape.Kind.RING:
			scale_to = lerpf(slot.inner_radius / maxf(1.0, slot.radius), 1.0, p)
		if slot.action_id == SIGIL:
			scale_to = lerpf(1.0, 0.08, p)
		if slot.action_id in BLINK_IDS:
			scale_to = 1.0
		slot.grow.scale = Vector2(scale_to, 1.0 if slot.kind == ImpactShape.Kind.LINE else scale_to)
		# The last quarter blinks brighter: "move now".
		var urgent: float = 1.0 + (0.45 if p > 0.75 and int(now) % 8 < 4 else 0.0)
		slot.base.modulate = Color(urgent, urgent, urgent, 1.0)
		slot.grow.modulate = slot.base.modulate
		slot.rim.modulate = slot.base.modulate
		slot.grow.visible = not slot.action_id in BLINK_IDS or now >= impact - 30.0
		return
	slot.progress = 1.0
	if slot.restored_dash:
		if now >= slot.end_tick:
			_release(slot)
			return
		# Actual area geometry still active; no old impact flash.
		slot.grow.scale = Vector2.ONE
		slot.grow.visible = true
		slot.base.modulate = Color.WHITE
		slot.grow.modulate = Color.WHITE
		slot.rim.modulate = Color.WHITE
		return
	if slot.zone_ticks > 0:
		if now >= impact + slot.zone_ticks:
			_release(slot)
			return
		if not slot.zone_live:
			slot.zone_live = true
			slot.base.queue_redraw()
			slot.grow.visible = false
		var since: float = now - impact
		var pulse: float = 0.0
		if slot.pulse_ticks > 0:
			pulse = pow(fposmod(since, slot.pulse_ticks) / slot.pulse_ticks, 3.0)
		var glow: float = 1.0 + 0.5 * pulse + (0.0 if slot.restored_zone else maxf(0.0, 1.0 - since / FLASH_TICKS))
		var fade: float = clampf((slot.zone_ticks - since) / 30.0, 0.35, 1.0)
		slot.base.modulate = Color(glow, glow, glow, fade)
		return
	if now >= impact + FLASH_TICKS:
		_release(slot)
		return
	var left: float = 1.0 - (now - impact) / FLASH_TICKS
	slot.grow.scale = Vector2.ONE
	slot.grow.visible = true
	slot.base.modulate = Color(1.0 + 2.0 * left, 1.0 + 2.0 * left, 1.0 + 2.0 * left, left)
	slot.grow.modulate = slot.base.modulate
	slot.rim.modulate = slot.base.modulate


# --- introspection ----------------------------------------------------------------------------
func active_count() -> int:
	var has_boundary := _boundary.current.has_area() or _boundary.future.has_area()
	var n := 1 if has_boundary else 0
	for slot: Slot in _slots:
		n += 1 if slot.active and (slot.kind != ImpactShape.Kind.OUTSIDE_RECT or not has_boundary) else 0
	return n


## Earliest not-yet-landed boss warning. No predictor or presentation timer:
## this reads the same live slots and simulation tick as the floor warning.
func boss_warning_label(boss_id: StringName) -> String:
	if boss_id not in [&"ember_khan", &"abbess_of_tides", &"gearwright", &"weeping_stag", &"herald_of_the_void"]:
		return ""
	var chosen: Slot
	for slot: Slot in _slots:
		if not slot.active or slot.detached or _tick - 1 >= slot.impact_tick or _sources.get(slot.actor_id) != boss_id:
			continue
		if chosen == null or slot.impact_tick < chosen.impact_tick:
			chosen = slot
	if chosen == null:
		return ""
	match chosen.action_id:
		&"v101_ember_khan_charge": return "War Charge"
		&"v101_ember_khan_storm": return "Ember Storm"
		&"v101_abbess_of_tides_bell_toll": return "Bell Toll"
		&"v101_abbess_of_tides_tidal_wave": return "Tidal Wave"
		&"v101_gearwright_deploy": return "Deploy Turrets"
		&"v101_gearwright_overheat": return "Overheat"
	var name := _frontier_warning_name(chosen.action_id)
	var seconds := float(chosen.impact_tick - (_tick - 1)) / CombatConstants.TICK_RATE
	return "%s · %.1f s" % [name, seconds] if not name.is_empty() else ""


static func _frontier_warning_name(id: StringName) -> String:
	match id:
		&"v101_weeping_stag_sweep": return "Antler Sweep"
		&"v101_weeping_stag_volley": return "Petal Volley"
		&"v101_weeping_stag_lament": return "Lament · Shelter inside"
		&"v101_herald_blink": return "Blink Strike"
		&"v101_herald_collapse": return "Collapse · Stay inside"
		&"v101_herald_bolt": return "Void Bolt"
	return ""


## Active warnings and zones, oldest first.
func active_slots() -> Array[Slot]:
	var out: Array[Slot] = []
	for slot: Slot in _slots:
		if slot.active:
			out.append(slot)
	out.sort_custom(func(a: Slot, b: Slot) -> bool: return a.serial < b.serial)
	return out
