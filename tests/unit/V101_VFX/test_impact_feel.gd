extends GutTest
## Hits, kills, the camera kick and the weapon trail: bounded, calm in reduced mode, no leftovers.

const SkillFx = preload("res://game/presentation/fx/skill/skill_fx_layer.gd")
const CameraKick = preload("res://game/presentation/fx/camera_kick.gd")
const Trail = preload("res://game/presentation/fx/weapon_trail.gd")
const HEAVY := &"warrior_earthsplitter"
const HERO := 1
const WEAPON_CUES := {&"sword": &"sweep", &"wand": &"ring", &"slingshot": &"flare",
	&"gloves": &"ring", &"dagger": &"claw", &"saber": &"sweep", &"hammer": &"crack", &"claws": &"claw",
	&"knuckle_dusters": &"claw", &"crossbow": &"flare", &"bow": &"flare", &"dual_blades": &"claw", &"curved_sword": &"sweep", &"rod": &"bolt"}

var _fx: FxLayer
var _event := 0


func before_each() -> void:
	_fx = FxLayer.new()
	add_child_autofree(_fx)
	_fx.set_process(false)
	_fx.bind_player(HERO, &"warrior")


func _start(id: StringName, tick: int, sequence: int, area: bool = true) -> Dictionary:
	_event += 1
	var row := {"type": SimEvent.ACTION_STARTED, "typed": true, "generation": 1, "attempt_id": 1, "character_id": &"c1",
		"event_id": _event, "tick": tick, "start_tick": tick, "release_tick": tick + 10, "end_tick": tick + 40,
		"actor_id": HERO, "target_id": 2, "actor_position": Vector2.ZERO, "target_position": Vector2(40, 0),
		"action_def_id": id, "action_instance_id": sequence, "origin_family_id": &"sword",
		"action_category": ActionDef.CLASS_ACTIVE, "delivery_kind": ActionDef.INSTANT}
	if area:
		row["area_impact_tick"] = tick + 10
		row["area_shape"] = {"kind": ImpactShape.Kind.CIRCLE, "center": Vector2.ZERO, "facing": Vector2.RIGHT, "radius": 90.0,
			"inner_radius": 0.0, "range_units": 0.0, "width": 0.0, "half_angle_radians": 0.0, "offsets": PackedVector2Array()}
	return row


func _hit(start: Dictionary, tick: int, index: int, target: int) -> Dictionary:
	_event += 1
	var row := start.duplicate()
	row.merge({"type": SimEvent.ATTACK_HIT, "event_id": _event, "tick": tick, "impact_index": index, "target_id": target,
		"applied_damage": 5, "formula_damage": 5, "killed": false}, true)
	return row


func _send(row: Dictionary) -> void:
	_fx.apply_events([row] as Array[Dictionary])


func _heavy(tick: int, sequence: int, target: int = 2) -> void:
	var start := _start(HEAVY, tick, sequence)
	_send(start)
	_send(_hit(start, tick + 10, 0, target))


func _weapon_start(family: StringName, tick: int, sequence: int) -> Dictionary:
	var spec := V101W2BaseWeaponContent.active_spec(family, ValidationResult.new())
	var row := _start(spec.action_id, tick, sequence, false)
	row.merge({"action_category": ActionDef.WEAPON_ACTIVE, "origin_family_id": family,
		"delivery_kind": spec.delivery, "release_tick": tick + spec.impact_ticks[0],
		"end_tick": tick + spec.end_tick}, true)
	if spec.area_shape != null:
		spec.area_shape.facing = Vector2.LEFT
		row["area_impact_tick"] = row["release_tick"]
		row["area_shape"] = CombatVisualProjection._area_values(spec.area_shape)
	return row


func test_all_weapon_actives_show_their_primary_cue_in_full_reduced_and_fast_modes() -> void:
	var layer := _fx.skill_fx()
	for mode: String in ["full", "reduced", "fast"]:
		_fx.set_reduced_effects(mode == "reduced")
		_fx.set_presentation_clock(false, 4 if mode == "fast" else 1)
		for family: StringName in WEAPON_CUES:
			_fx.clear()
			_fx.bind_player(HERO, &"warrior")
			var start := _weapon_start(family, 10, 1)
			var tick: int = start["release_tick"]
			var label := "%s in %s" % [family, mode]
			assert_eq(_fx.apply_events([start] as Array[Dictionary]), 1, label)
			assert_false(layer.owns(1), "Weapon cues leave hit ownership to the weapon renderer. " + label)
			assert_eq(_fx.area_cues().size(), 0, label)
			_fx.sample_area_cues(tick - 1)
			for part: RefCounted in layer._parts:
				if part.quad != null:
					assert_false(part.quad.visible, "No early primary cue. " + label)
			if family in [&"claws", &"dual_blades", &"rod"]:
				assert_eq(layer.live_parts(), 0, "This cue needs a landed hit. " + label)
				var hit := _hit(start, tick, 0, 2)
				hit["actor_position"] = Vector2(10, 0)
				_send(hit)
			_fx.sample_area_cues(tick + 6)
			var primary_count := 0
			for part: RefCounted in layer._parts:
				if mode != "full":
					assert_true(part.spec.get("lite", false), label)
				var drawn_link: bool = family == &"rod" and part.quad == null and part.endpoint != Vector2.ZERO
				if part.spec.get("lite", false) and (drawn_link or (part.quad != null and part.quad.visible)):
					assert_eq(part.spec["k"], WEAPON_CUES[family], label)
					assert_eq(part.start, float(tick), label)
					primary_count += 1
			assert_eq(primary_count, 1, label)
			_fx.sample_area_cues(tick + 200)
			assert_eq(layer.live_parts(), 0, label)


func test_saber_and_hammer_use_the_published_area_even_without_victims() -> void:
	var layer := _fx.skill_fx()
	for family: StringName in [&"saber", &"hammer"]:
		_fx.clear()
		_fx.bind_player(HERO, &"warrior")
		var start := _weapon_start(family, 10, 1)
		var tick: int = start["area_impact_tick"]
		_send(start)
		_fx.sample_area_cues(tick - 1)
		_fx.cancel_area_cue(HERO, 1)
		assert_eq(layer.live_parts(), 0, "Cancellation removes the pending area cue.")
		start = _weapon_start(family, 60, 2)
		tick = start["area_impact_tick"]
		_send(start)
		_fx.follow_area_cues(Vector2(90, 50))
		_fx.sample_area_cues(tick + 6)
		assert_gt(layer.live_parts(), 1, "Full effects include a second layer.")
		for part: RefCounted in layer._parts:
			assert_eq(part.ground, start["area_shape"]["center"])
			assert_almost_eq(part.angle, PI, 0.001)
			if part.spec.get("lite", false):
				assert_eq(part.spec.get("back", false), family == &"hammer")


func test_claws_landed_cue_uses_resolved_lunge_and_keeps_weapon_hit_feedback() -> void:
	var layer := _fx.skill_fx()
	var start := _weapon_start(&"claws", 10, 1)
	var tick: int = start["release_tick"]
	_send(start)
	var secondary := _hit(start, tick, 0, 3)
	secondary["mastery_secondary"] = true
	_send(secondary)
	var burn := _hit(start, tick, 0, 2)
	burn["delivery_kind"] = StatusDef.BURN
	_send(burn)
	assert_eq(layer.live_parts(), 0, "Only the original landed weapon strike starts the motif.")
	watch_signals(_fx)
	for i: int in 8:
		var hit := _hit(start, tick + i, 0, 2)
		hit["actor_position"] = Vector2(10, 0)
		_send(hit)
	_fx.follow_area_cues(Vector2(70, 0))
	assert_eq(layer.live_parts(), 2, "One pair of gouges for the resolved strike index.")
	for part: RefCounted in layer._parts:
		assert_eq(part.ground, Vector2(10, 0))
	assert_signal_emit_count(_fx, "hit_flash_requested", 3)
	assert_eq(_fx.count_kind(FxEffect.Kind.SLASH), 8, "Weapon contact effects are still routed.")


func test_a_heavy_blow_kicks_the_view_once_and_settles_exactly() -> void:
	var stage := Node2D.new()
	stage.position = Vector2(960, 540)
	add_child_autofree(stage)
	var kick := CameraKick.new()
	kick.fx = _fx
	stage.add_child(kick)
	kick.set_process(false)
	_heavy(0, 1)
	var peak := 0.0
	for ignored: int in 30:
		_fx.advance(1.0 / 60.0)
		kick._process(0.0)
		peak = maxf(peak, kick.shown().length())
		assert_eq(stage.position, Vector2(960, 540), "Only the drawing moves.")
	assert_gt(peak, 1.0)
	assert_lt(peak, 12.0)
	assert_eq(kick.shown(), Vector2.ZERO)


func test_kicks_are_spaced_and_off_when_paused_reduced_or_cleared() -> void:
	watch_signals(_fx)
	for i: int in 5:
		_heavy(i * 2, i + 1)
	assert_signal_emit_count(_fx, "shake_requested", 1, "One kick per gap of real time.")
	_fx.advance(0.02)
	_fx.set_presentation_clock(true, 1)
	assert_eq(_fx.current_shake(), Vector2.ZERO)
	_fx.set_presentation_clock(false, 1)
	_fx.clear()
	assert_eq(_fx.current_shake(), Vector2.ZERO)
	_fx.set_reduced_effects(true)
	_heavy(100, 20)
	_fx.advance(0.02)
	assert_eq(_fx.current_shake(), Vector2.ZERO)


func test_one_target_lights_up_three_times_a_second_but_every_hit_still_sparks() -> void:
	var lit := [0]
	_fx.hit_flash_requested.connect(func(target: int, _c: Color, _i: float, _d: float) -> void: lit[0] += 1 if target == 2 else 0)
	var start := _start(&"plain_cut", 0, 1, false)
	start["action_category"] = ActionDef.NORMAL
	_send(start)
	for i: int in 8:
		_send(_hit(start, 10 + i, i, 2))
	assert_eq(lit[0], 3)
	assert_eq(_fx.count_kind(FxEffect.Kind.SPARK), 8)


func test_moments_stay_under_their_cap_and_never_push_out_a_skill() -> void:
	var layer: SkillFx = _fx.skill_fx()
	_send(_start(&"warrior_whirl", 0, 1))
	var skill := layer.live_parts()
	assert_gt(skill, 0)
	for i: int in 40:
		layer.moment(&"elite_kill", 0.0, Vector2(i, 0), 80.0, 0.0, Color.WHITE, Color.RED, i)
	assert_between(layer.live_parts(), skill + 1, skill + SkillFx.MOMENT_CAP)
	layer.sample(200.0)
	assert_eq(layer.live_parts(), 0)


func test_the_weapon_trail_forgets_its_rig_and_everything_it_drew() -> void:
	var trail := Trail.new()
	add_child_autofree(trail)
	trail.set_process(false)
	trail.family = &"sword"
	for i: int in 3:
		trail._ages.append(0.0)
		trail._hands.append(Vector2.ZERO)
		trail._tips.append(Vector2(i * 20, 0))
	trail.set_clock(true, 1)
	trail._process(1.0)
	assert_eq(trail.sample_count(), 3, "Pause holds it.")
	trail.set_clock(false, 1)
	trail._process(Trail.LIFE + 0.02)
	assert_eq(trail.sample_count(), 0)
	trail.bind(null)
	trail._process(0.016)
	assert_eq(trail.sample_count(), 0)


func test_the_effects_mode_can_be_switched_in_the_middle_of_a_fight() -> void:
	var arena := ArenaView.new()
	add_child_autofree(arena)
	arena.set_calm_enemies(true)
	var layer: FxLayer = arena.fx_layer()
	layer.set_process(false)
	layer.bind_player(HERO, &"warrior")
	_fx = layer
	var nodes := layer.get_child_count()
	for round_index: int in 6:
		_heavy(round_index * 100, round_index + 1)
		layer.advance(0.02)
		arena.set_reduced_effects(round_index % 2 == 0)
		assert_eq(layer.is_reduced(), round_index % 2 == 0)
		if layer.is_reduced():
			assert_eq(layer.current_shake(), Vector2.ZERO)
			assert_lte(layer.live_count(), layer.effective_capacity())
			for part: RefCounted in layer.skill_fx()._parts:
				assert_true(part.spec.get("lite", false), "Only the light parts stay.")
		assert_true(arena.enemy_layer()._reduced_cosmetics, "Enemies stay calm in both modes.")
	assert_eq(layer.get_child_count(), nodes)
	for ignored: int in 120:
		layer.advance(1.0 / 30.0)
	layer.skill_fx().sample(5000.0)
	assert_eq(layer.live_count(), 0)
	assert_eq(layer.skill_fx().live_parts(), 0)
	assert_eq(layer.current_shake(), Vector2.ZERO)


func test_a_damage_number_starts_above_the_health_bar() -> void:
	_fx.set_actor_height(2, 80.0)
	_heavy(0, 1)
	var seen := 0
	for e: Dictionary in _fx.live_effects():
		if e["kind"] == FxEffect.Kind.NUMBER:
			seen += 1
			var chest: Vector2 = Vector2(40, 0) + Vector2(0, -80.0 * FxLayer.CHEST_FRACTION)
			assert_lt((e["pos"] as Vector2).y, chest.y - 80.0 * (1.0 - FxLayer.CHEST_FRACTION) - 10.0)
	assert_eq(seen, 1)


## Zero-length flights, a weapon that does not move and tiny diamonds: no engine error.
func test_collapsed_geometry_draws_without_an_engine_error() -> void:
	var trail := Trail.new()
	add_child_autofree(trail)
	trail.set_clock(true, 1)
	var canvas := Node2D.new()
	add_child_autofree(canvas)
	var drawn := [0]
	canvas.draw.connect(func() -> void:
		for step: float in [0.0, 0.00001, 0.001, 0.02, 1.0]:
			var shot := FxEffect.new()
			shot.kind = FxEffect.Kind.BOLT
			shot.color = Color.WHITE
			shot.flight_launch_tick = 1
			shot.flight_endpoint = Vector2(step, 0.0)
			shot.to = shot.flight_endpoint
			FxPainter.paint(canvas, shot, true, false, null)
			FxPainter.paint(canvas, shot, false, false, null)
			FxPainter._diamond(canvas, Vector2(812.3, 455.7), 1.0, 0.25 + step, 0.25, Color.WHITE)
		drawn[0] += 1)
	for family: StringName in Trail.COLORS:
		trail.clear()
		trail.family = family
		for i: int in 5:
			trail._ages.append(0.0)
			trail._hands.append(Vector2(812.3, 455.7))
			trail._tips.append(Vector2(812.3, 455.7 + 0.00001 * i))
		trail.queue_redraw()
		canvas.queue_redraw()
		await wait_process_frames(2)
	assert_gt(drawn[0], 0)


func test_player_ground_light_steps_back_for_an_enemy_warning() -> void:
	var layer: SkillFx = _fx.skill_fx()
	_send(_start(&"warrior_seismic_ring", 0, 1))
	var full := _ground_gain(layer)
	assert_gt(full, 0.0)
	_fx.yield_to_warnings(true)
	for ignored: int in 20:
		_fx.advance(1.0 / 60.0)
	assert_almost_eq(_ground_gain(layer), full * FxLayer.YIELD_LIGHT, 0.01, "What the shader is given.")
	_fx.yield_to_warnings(false)
	for ignored: int in 20:
		_fx.advance(1.0 / 60.0)
	assert_almost_eq(_ground_gain(layer), full, 0.001)
	_fx.yield_to_warnings(true)
	_fx.advance(1.0)
	_fx.clear()
	_fx.bind_player(HERO, &"warrior")
	_send(_start(&"warrior_seismic_ring", 500, 2))
	assert_almost_eq(_ground_gain(layer), full, 0.001, "Nothing carries over a boundary.")


func _ground_gain(layer: SkillFx) -> float:
	var total := 0.0
	for part: RefCounted in layer._parts:
		if part.quad != null and part.spec.get("back", false):
			total += float(part.quad.fx.get_shader_parameter(&"gain"))
	return total


func test_sigil_border_stays_at_placement_until_last_pulse() -> void:
	for reduced: bool in [false, true]:
		_fx.clear()
		_fx.bind_player(HERO, &"wizard")
		_fx.set_reduced_effects(reduced)
		var start := _weapon_start(&"spellbook", 10, 1)
		start["area_shape"] = start["area_shape"].duplicate()
		start["area_shape"]["center"] = Vector2(190, 40)
		start["area_zone_duration_ticks"] = 240
		start["area_zone_pulse_interval_ticks"] = 30
		_send(start)
		_fx.sample_area_cues(58)
		var layer := _fx.skill_fx()
		assert_eq(layer.live_parts(), 1)
		for part: RefCounted in layer._parts:
			assert_eq(part.spec["k"], &"sigil")
			assert_eq(part.ground, Vector2(190, 40))
			assert_eq(part.pulse_ticks, 30)
			assert_eq(part.end, 268.0)
		_fx.sample_area_cues(269)
		assert_eq(layer.live_parts(), 0)
