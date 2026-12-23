extends GutTest
## V09 polish round 2: number lanes, slash anchoring, measured anchors, calm level-up cue.

const Support = preload("res://tests/unit/V04/enemy_test_support.gd")

var _fx: FxLayer


func before_each() -> void:
	_fx = FxLayer.new()
	_fx.bind_player(1, &"warrior")


func after_each() -> void:
	_fx.free()


func _numbers() -> Array[FxEffect]:
	var out: Array[FxEffect] = []
	for e: FxEffect in _fx._pool:
		if e.active and e.kind == FxEffect.Kind.NUMBER:
			out.append(e)
	return out


func test_burst_numbers_fan_out_without_overlap() -> void:
	# Four targets at the same spot (a 4x burst on a clump) must not print on top of each other.
	var rows: Array = []
	for i: int in 4:
		var row: Dictionary = FxTestRows.hit(20 + i, 1, 2 + i, 10 + i)
		row["target_position"] = Vector2(90.0, 10.0)
		rows.append(row)
	_fx.apply_events(FxTestRows.rows(rows))
	var numbers: Array[FxEffect] = _numbers()
	assert_eq(numbers.size(), 4)
	for i: int in numbers.size():
		for j: int in range(i + 1, numbers.size()):
			var a: Vector2 = FxPainter.number_position(numbers[i])
			var b: Vector2 = FxPainter.number_position(numbers[j])
			assert_true(absf(a.x - b.x) >= 52.0 or absf(a.y - b.y) >= 24.0, "numbers %d and %d overlap" % [i, j])


func test_numbers_on_one_target_stack_into_separate_lanes() -> void:
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 7), FxTestRows.hit(2, 1, 2, 9)]))
	var numbers: Array[FxEffect] = _numbers()
	assert_eq(numbers.size(), 2)
	assert_ne(numbers[0].to, numbers[1].to, "second number takes another lane")


func test_slash_apex_lands_on_the_target() -> void:
	var slash := FxEffect.new()
	for pair: Array in [[Vector2(100.0, 40.0), Vector2(190.0, 60.0)], [Vector2(300.0, 40.0), Vector2(210.0, 40.0)]]:
		slash.pos = pair[0]
		slash.to = pair[1]
		var dir: Vector2 = (slash.to - slash.pos).normalized()
		var apex: Vector2 = FxPainter.slash_center(slash) + dir * FxPainter.slash_radius(slash)
		assert_lt(apex.distance_to(slash.to), 0.01, "the cut's apex is on the target chest, along the swing direction")
		assert_lt(FxPainter.slash_center(slash).distance_to(slash.to), 80.0, "arc stays around the target")


func test_explicit_height_moves_the_chest_anchor() -> void:
	_fx.set_actor_height(2, 200.0)
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10)]))
	var flash_y: float = NAN
	for e: Dictionary in _fx.live_effects():
		if e["kind"] == FxEffect.Kind.HIT_FLASH:
			flash_y = (e["pos"] as Vector2).y
	# Target ground y is 20 (FxTestRows: 10 * target id).
	assert_almost_eq(flash_y, 20.0 - 200.0 * FxLayer.CHEST_FRACTION, 0.01)


func test_invalid_height_is_ignored_and_clear_forgets_it() -> void:
	_fx.set_actor_height(2, -5.0)
	_fx.set_actor_height(3, NAN)
	assert_eq(_fx._heights.size(), 0)
	_fx.set_actor_height(2, 120.0)
	_fx.clear()
	assert_eq(_fx._heights.size(), 0)


func test_player_rig_height_drives_the_attacker_anchor() -> void:
	var arena := Node2D.new()
	add_child_autofree(arena)
	var rig := PlayerRig.new()
	rig.configure(ActorRef.create(1, 1), &"warrior")
	rig.set_display_scale(2.0)
	arena.add_child(rig)
	var layer := FxLayer.new()
	layer.bind_player(1, &"warrior")
	arena.add_child(layer)
	layer.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10)]))
	var slash_y: float = NAN
	for e: Dictionary in layer.live_effects():
		if e["kind"] == FxEffect.Kind.SLASH:
			slash_y = (e["pos"] as Vector2).y
	assert_almost_eq(slash_y, -rig.body_height() * FxLayer.CHEST_FRACTION, 0.01)
	assert_gt(rig.body_height(), 100.0, "the rig reports a real height")


func test_enemy_view_height_drives_the_victim_anchor() -> void:
	var arena := FakeArena.new()
	add_child_autofree(arena)
	var actors: Array[CombatantSnapshot] = [Support.actor(7, &"grunt", Vector2(90.0, 10.0))]
	arena.layer.render(Support.snapshot(actors, 1))
	var layer := FxLayer.new()
	layer.bind_player(1, &"warrior")
	arena.add_child(layer)
	var row: Dictionary = FxTestRows.hit(1, 1, 7, 10)
	row["generation"] = Support.GEN
	row["target_position"] = Vector2(90.0, 70.0)
	layer.apply_events(FxTestRows.rows([row]))
	var view: EnemyView = arena.layer.view_for(ActorRef.create(Support.GEN, 7))
	assert_not_null(view)
	var height: float = -view.silhouette_bounds().position.y
	var flash_y: float = NAN
	for e: Dictionary in layer.live_effects():
		if e["kind"] == FxEffect.Kind.HIT_FLASH:
			flash_y = (e["pos"] as Vector2).y
	assert_almost_eq(flash_y, 70.0 - height * FxLayer.CHEST_FRACTION, 0.01)
	assert_ne(flash_y, 70.0 - FxLayer.CHEST_LIFT, "not the fixed fallback offset")


func test_level_up_cue_scales_with_player_height() -> void:
	_fx.set_actor_height(1, 300.0)
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 4)]))
	var level: Dictionary = {"type": "level_up", "attempt_id": 1, "session_generation": 1, "character_id": "c1", "level": 3}
	assert_eq(_fx.apply_reward(level, Vector2.ZERO), 1)
	var ring: FxEffect
	for e: FxEffect in _fx._pool:
		if e.active and e.kind == FxEffect.Kind.LEVEL_RING:
			ring = e
	assert_not_null(ring)
	assert_almost_eq(ring.size, 300.0 / FxLayer.DEFAULT_PLAYER_HEIGHT, 0.001)


func test_delayed_effect_is_not_drawn_before_its_start() -> void:
	var canvas := Node2D.new()
	var e := FxEffect.new()
	e.kind = FxEffect.Kind.HIT_FLASH
	e.age = -0.1
	e.ttl = 0.24
	var dispatched: Array[bool] = []
	canvas.draw.connect(func() -> void:
		dispatched.append(FxPainter.paint(canvas, e, true, false, ThemeDB.fallback_font)))
	add_child_autofree(canvas)
	await wait_process_frames(2)
	assert_eq(dispatched, [false], "the delayed effect is skipped in a real draw pass")
	e.age = 0.1
	canvas.queue_redraw()
	await wait_process_frames(2)
	assert_eq(dispatched, [false, true], "the same effect reaches its painter after its start")


class FakeArena extends Node2D:
	var layer := EnemyLayer.new()

	func _init() -> void:
		add_child(layer)

	func enemy_layer() -> EnemyLayer:
		return layer


func test_death_diamond_vertices_skip_degenerate_and_keep_normal_triangles() -> void:
	var center := Vector2(450.0, -200.0)
	assert_eq(FxPainter.diamond_vertices(center, 0.0, 0.0, 0.0).size(), 0)
	assert_eq(FxPainter.diamond_vertices(center, 0.0, 0.12, 0.06).size(), 0)
	assert_eq(FxPainter.diamond_vertices(center, NAN, 4.0, 2.0).size(), 0)
	assert_eq(FxPainter.diamond_vertices(Vector2.INF, 0.0, 4.0, 2.0).size(), 0)
	for p: float in [0.0, 0.5, 0.9, 0.99, 0.9999, 1.0]:
		var shrink: float = pow(1.0-p, 0.8)
		var points := FxPainter.diamond_vertices(center, 1.23, 6.0*shrink, 3.0*shrink)
		if not points.is_empty():
			assert_eq(Geometry2D.triangulate_polygon(points).size(), 6, "visible diamond is triangulable")
		else:
			assert_lt(3.0*shrink, 0.25)

# --- burst cues ------------------------------------------------------------------------------

class Recorder extends RefCounted:
	var shapes: Array[PackedVector2Array] = []
	var colors: Array[PackedColorArray] = []

	func draw_primitive(points: PackedVector2Array, tints: PackedColorArray, _uvs: PackedVector2Array, _texture: Texture2D) -> void:
		shapes.append(points.duplicate())
		colors.append(tints.duplicate())

	func peak_alpha() -> float:
		var peak: float = 0.0
		for tints: PackedColorArray in colors:
			for tint: Color in tints:
				peak = maxf(peak, tint.a)
		return peak


func _live_of(kind: FxEffect.Kind) -> Array[FxEffect]:
	var out: Array[FxEffect] = []
	for e: FxEffect in _fx._pool:
		if e.active and e.kind == kind:
			out.append(e)
	return out


func _active_start(event_id: int, actor: int, action: StringName) -> Dictionary:
	var row: Dictionary = FxTestRows.hit(event_id, actor, 2, 0)
	row.merge({"type": SimEvent.ACTION_STARTED, "typed": true, "origin_family_id": &"sword",
		"action_def_id": action, "action_instance_id": event_id}, true)
	return row


func test_skill_cast_cue_is_only_for_the_players_active_skill_start() -> void:
	var others: Array = [
		_active_start(1, 1, &"w1_sword_normal"),
		_active_start(2, 2, &"w1_sword_active"),
		FxTestRows.hit(3, 1, 2, 4).merged({"type": SimEvent.ACTION_STARTED}, true),
	]
	assert_eq(_fx.apply_events(FxTestRows.rows(others)), 0, "normal attack, enemy action and untyped row are ignored")
	assert_eq(_fx.live_count(), 0)
	var start: Dictionary = _active_start(4, 1, &"w1_sword_active")
	assert_eq(_fx.apply_events(FxTestRows.rows([start, start])), 1, "a replayed start is one cast")
	var cues: Array[FxEffect] = _live_of(FxEffect.Kind.SKILL_CAST)
	assert_eq(cues.size(), 1)
	assert_eq(_fx.live_count(), 1, "a start draws no hit, number or flash")
	if cues.size() == 1:
		assert_eq(cues[0].color, VoidTokens.GOLD_BRIGHT)
		assert_almost_eq(cues[0].pos.y + cues[0].floor_drop, 0.0, 0.001, "the sigil sits on the caster's feet")


func test_typed_arena_rows_reach_the_skill_cast_cue() -> void:
	var arena := ArenaView.new()
	add_child_autofree(arena)
	arena.fx_layer().bind_player(1, &"warrior")
	var row: Dictionary = _active_start(1, 1, &"w1_sword_active")
	row.merge({"delivery_kind": ActionDef.MELEE, "start_tick": 5, "release_tick": 15, "end_tick": 30, "phase": &"start"})
	arena.apply_typed_combat_events(FxTestRows.rows([row]))
	assert_eq(arena.fx_layer().count_kind(FxEffect.Kind.SKILL_CAST), 1)


func _burst_for_enemy(affix: StringName) -> FxEffect:
	var arena := FakeArena.new()
	add_child_autofree(arena)
	var enemy: CombatantSnapshot = Support.actor(7, &"grunt", Vector2(90.0, 10.0))
	enemy.elite_affix = affix
	var actors: Array[CombatantSnapshot] = [enemy]
	arena.layer.render(Support.snapshot(actors, 1))
	var layer := FxLayer.new()
	layer.set_reduced_effects(true)
	layer.bind_player(1, &"warrior")
	arena.add_child(layer)
	var row: Dictionary = FxTestRows.death(1, 7)
	row["generation"] = Support.GEN
	layer.apply_events(FxTestRows.rows([row]))
	for e: FxEffect in layer._pool:
		if e.active and e.kind == FxEffect.Kind.DEATH_BURST:
			return e
	return null


func test_elite_death_bursts_bigger_in_its_affix_colour() -> void:
	var plain: FxEffect = _burst_for_enemy(&"")
	var armored: FxEffect = _burst_for_enemy(&"armored")
	assert_not_null(plain)
	assert_not_null(armored)
	if plain == null or armored == null:
		return
	assert_eq(plain.variant, 0)
	assert_eq(armored.variant, 2)
	assert_eq(armored.accent, Color(0.45, 0.82, 1.0))
	assert_gt(armored.size, plain.size)
	assert_gt(armored.ttl, plain.ttl)
	assert_eq(armored.intensity, 1.0)


func test_volatile_elite_leaves_the_ground_to_its_warning_circle() -> void:
	var volatile: FxEffect = _burst_for_enemy(&"volatile")
	assert_not_null(volatile)
	if volatile == null:
		return
	assert_eq(volatile.intensity, 0.0)
	volatile.age = volatile.ttl * 0.1
	var without_rings := Recorder.new()
	FxBurst.shapes(without_rings, volatile, true)
	volatile.intensity = 1.0
	var with_rings := Recorder.new()
	FxBurst.shapes(with_rings, volatile, true)
	assert_gt(with_rings.shapes.size(), without_rings.shapes.size())


func test_volatile_burst_draws_nothing_at_floor_level_in_either_pass() -> void:
	var volatile: FxEffect = _burst_for_enemy(&"volatile")
	assert_not_null(volatile)
	if volatile == null:
		return
	var floor_y: float = volatile.pos.y + volatile.floor_drop
	var warning_seconds: float = float(EliteAffixes.VOLATILE_WARNING_TICKS) / CombatConstants.TICK_RATE
	for reduced: bool in [true, false]:
		var drawn_late: int = 0
		for step: int in 90:
			volatile.age = warning_seconds * step / 90.0
			var canvas := Recorder.new()
			FxBurst.shapes(canvas, volatile, reduced)
			FxBurst.glow(canvas, volatile, reduced)
			var lowest: float = -INF
			for points: PackedVector2Array in canvas.shapes:
				for point: Vector2 in points:
					lowest = maxf(lowest, point.y)
			assert_lte(lowest, floor_y - FxBurst.ALOFT_CLEARANCE + 0.01, "reduced %s, age %.3f" % [reduced, volatile.age])
			if volatile.age >= 0.4 and volatile.age < 0.45:
				drawn_late += canvas.shapes.size()
		assert_gt(drawn_late, 0, "the death still reads at body height")
	# Control: any other elite does light and litter the floor.
	volatile.intensity = 1.0
	volatile.age = 0.05
	var grounded := Recorder.new()
	FxBurst.glow(grounded, volatile, true)
	var reached: float = -INF
	for points: PackedVector2Array in grounded.shapes:
		for point: Vector2 in points:
			reached = maxf(reached, point.y)
	assert_gt(reached, floor_y)


func test_death_debris_leans_away_from_the_player() -> void:
	# The player's anchor (x 0) comes from an earlier hit; the victim dies later at x 50.
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10)]))
	_fx.apply_events(FxTestRows.rows([FxTestRows.death(2, 2)]))
	var bursts: Array[FxEffect] = _live_of(FxEffect.Kind.DEATH_BURST)
	assert_eq(bursts.size(), 1)
	if bursts.size() == 1:
		assert_eq(bursts[0].to, Vector2.RIGHT)
		assert_almost_eq(bursts[0].pos.y + bursts[0].floor_drop, 20.0, 0.001, "debris rests on the victim's ground")


func test_hit_flare_is_larger_on_a_killing_blow_and_smaller_on_the_player() -> void:
	var normal: Dictionary = FxTestRows.hit(1, 1, 2, 10)
	normal.merge({"typed": true, "applied_damage": 10, "origin_family_id": &"sword"})
	var killing: Dictionary = FxTestRows.hit(2, 1, 3, 10)
	killing.merge({"typed": true, "applied_damage": 10, "origin_family_id": &"sword", "killed": true})
	_fx.apply_events(FxTestRows.rows([normal, killing, FxTestRows.hit(3, 2, 1, 5)]))
	var sizes: Array[float] = []
	for e: FxEffect in _live_of(FxEffect.Kind.SPARK):
		sizes.append(e.size)
		assert_gt(e.floor_drop, 0.0, "chips have a floor to fall to")
	sizes.sort()
	assert_eq(sizes, [FxLayer.INCOMING_HIT_SCALE, 1.0, 1.3])


func test_shard_lands_hops_once_and_rests() -> void:
	var origin := Vector2(10.0, -40.0)
	var velocity := Vector2(100.0, -150.0)
	for i: int in 200:
		var state: Vector3 = FxBurst.shard_state(origin, velocity, 0.0, i * 0.01)
		assert_lte(state.y, 0.001, "never below the floor")
	var rest: Vector3 = FxBurst.shard_state(origin, velocity, 0.0, 2.0)
	assert_eq(FxBurst.shard_state(origin, velocity, 0.0, 5.0), rest, "position and spin stop")
	assert_almost_eq(rest.y, 0.0, 0.001)
	assert_gt(rest.x, origin.x)


func test_burst_geometry_is_deterministic_bounded_and_visible_in_reduced_mode() -> void:
	var cases: Array = [[FxEffect.Kind.SPARK, 0, 0.3], [FxEffect.Kind.DEATH_BURST, 0, 0.9],
		[FxEffect.Kind.DEATH_BURST, 2, 1.2], [FxEffect.Kind.SKILL_CAST, 0, 0.5],
		[FxEffect.Kind.LEVEL_RING, 0, 1.0], [FxEffect.Kind.TEXT, 1, 1.2]]
	for spec: Array in cases:
		var e := FxEffect.new()
		e.kind = spec[0]
		e.variant = spec[1]
		e.ttl = spec[2]
		e.seed_value = 4242
		e.pos = Vector2(100.0, -40.0)
		e.floor_drop = 40.0
		e.to = Vector2.RIGHT
		e.text = "Iron Sword"
		var seen: int = 0
		for step: int in 20:
			e.age = e.ttl * step / 20.0
			var full := Recorder.new()
			var again := Recorder.new()
			var reduced := Recorder.new()
			FxBurst.shapes(full, e, false)
			FxBurst.shapes(again, e, false)
			FxBurst.shapes(reduced, e, true)
			assert_eq(full.shapes, again.shapes, "same record and age, same geometry")
			assert_lte(reduced.shapes.size(), full.shapes.size())
			assert_lte(full.shapes.size(), 160, "kind %d stays cheap" % e.kind)
			for points: PackedVector2Array in full.shapes:
				for point: Vector2 in points:
					assert_true(point.is_finite())
			seen = maxi(seen, reduced.shapes.size())
		assert_gt(seen, 0, "kind %d still reads with reduced effects" % e.kind)
		e.age = e.ttl
		var expired := Recorder.new()
		FxBurst.shapes(expired, e, false)
		assert_eq(expired.shapes.size(), 0)


func _burst_record(kind: FxEffect.Kind, variant: int, age: float) -> FxEffect:
	var e := FxEffect.new()
	e.kind = kind
	e.variant = variant
	e.ttl = 1.0
	e.age = age
	e.color = Color(0.9, 0.5, 0.1)
	e.accent = Color(0.3, 0.6, 1.0)
	e.seed_value = 4242
	e.floor_drop = 40.0
	e.to = Vector2.RIGHT
	e.text = "Iron Sword"
	return e


func test_reduced_effects_draw_every_burst_light_at_the_shared_lower_level() -> void:
	assert_between(FxBurst.REDUCED_LIGHT, 0.2, 0.7, "clearly lower, still readable")
	# Every kind with a light pass whose alpha does not come from the record's intensity.
	var cases: Array = [[FxEffect.Kind.SPARK, 0, 0.01], [FxEffect.Kind.CAST, 0, 0.1],
		[FxEffect.Kind.SKILL_CAST, 0, 0.75], [FxEffect.Kind.DEATH_BURST, 0, 0.01],
		[FxEffect.Kind.DEATH_BURST, 2, 0.1], [FxEffect.Kind.LEVEL_RING, 0, 0.1], [FxEffect.Kind.TEXT, 1, 0.05]]
	for spec: Array in cases:
		var e: FxEffect = _burst_record(spec[0], spec[1], spec[2])
		var full := Recorder.new()
		var reduced := Recorder.new()
		FxBurst.glow(full, e, false)
		FxBurst.glow(reduced, e, true)
		assert_gt(full.peak_alpha(), 0.0, "kind %d has light" % e.kind)
		assert_eq(reduced.colors.size(), full.colors.size(), "kind %d keeps its light" % e.kind)
		for i: int in mini(full.colors.size(), reduced.colors.size()):
			for v: int in full.colors[i].size():
				assert_almost_eq(reduced.colors[i][v].a, full.colors[i][v].a * FxBurst.REDUCED_LIGHT, 0.001,
					"kind %d variant %d" % [e.kind, e.variant])


func test_reduced_effects_dim_the_hit_and_kill_flashes_but_keep_their_core() -> void:
	# Ages inside the three cross beats of a hit and the pop of a kill, ordinary and volatile.
	var cases: Array = [[FxEffect.Kind.SPARK, 0, 0.01, 1.0], [FxEffect.Kind.SPARK, 0, 0.05, 1.0],
		[FxEffect.Kind.DEATH_BURST, 0, 0.01, 1.0],
		[FxEffect.Kind.DEATH_BURST, 2, 0.01, 0.0]]
	for spec: Array in cases:
		var e: FxEffect = _burst_record(spec[0], spec[1], spec[2])
		e.intensity = spec[3]
		var tint: Color = e.color.lightened(0.45) if e.kind == FxEffect.Kind.SPARK else VoidTokens.INK.lightened(0.45)
		var full := Recorder.new()
		var reduced := Recorder.new()
		FxBurst.shapes(full, e, false)
		FxBurst.shapes(reduced, e, true)
		var full_peak: float = _peak_of(full, tint)
		assert_gt(full_peak, 0.8, "full flash, age %.2f" % e.age)
		assert_almost_eq(_peak_of(reduced, tint), full_peak * FxBurst.REDUCED_LIGHT, 0.001, "kind %d age %.2f" % [e.kind, e.age])
		assert_gt(reduced.peak_alpha(), 0.9, "sparks, core or shards still read")


func test_reduced_effects_dim_the_lingering_hit_blade() -> void:
	# The third beat shares its colour with the sparks, so look for its own alpha (0.9 at full).
	var e: FxEffect = _burst_record(FxEffect.Kind.SPARK, 0, 0.1)
	for spec: Array in [[false, 0.9], [true, 0.9 * FxBurst.REDUCED_LIGHT]]:
		var canvas := Recorder.new()
		FxBurst.shapes(canvas, e, spec[0])
		var found: bool = false
		for tints: PackedColorArray in canvas.colors:
			found = found or (Color(tints[0], 1.0).is_equal_approx(e.color) and absf(tints[0].a - float(spec[1])) < 0.001)
		assert_true(found, "reduced %s" % spec[0])


## Strongest alpha drawn in one colour.
func _peak_of(canvas: Recorder, color: Color) -> float:
	var peak: float = 0.0
	for tints: PackedColorArray in canvas.colors:
		for tint: Color in tints:
			if Color(tint, 1.0).is_equal_approx(Color(color, 1.0)):
				peak = maxf(peak, tint.a)
	return peak


func test_registered_raster_cue_gets_no_added_burst() -> void:
	var e := FxEffect.new()
	e.kind = FxEffect.Kind.SPARK
	e.ttl = 0.3
	e.raster = FxLayer.ActiveSkillArt.Cue.new()
	var shapes := Recorder.new()
	var light := Recorder.new()
	FxBurst.shapes(shapes, e, false)
	FxBurst.glow(light, e, false)
	assert_eq(shapes.shapes.size() + light.shapes.size(), 0)
