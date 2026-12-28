extends GutTest
## Class skill effects: data, bounded pools, cleanup and the published impact contract.

const SkillFx = preload("res://game/presentation/fx/skill/skill_fx_layer.gd")
const Table = preload("res://game/presentation/fx/skill/skill_fx_table.gd")
const Shapes = preload("res://game/presentation/fx/skill/skill_fx_shapes.gd")
const Gate = preload("res://game/presentation/fx/skill/flash_gate.gd")
const HERO := 1
const FISTS := &"brawler_hundred_fists"
const RAIN := &"archer_rain_of_arrows"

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
	if id in [&"wizard_glyph_of_binding", &"archer_trap", &"w9_spellbook_active"]:
		row["area_zone_duration_ticks"] = 300 if id == &"archer_trap" else 240
		row["area_zone_pulse_interval_ticks"] = 60 if id == &"archer_trap" else 30
	return row


func _hit(start: Dictionary, tick: int, index: int, target: int) -> Dictionary:
	_event += 1
	var row := start.duplicate()
	row.merge({"type": SimEvent.ATTACK_HIT, "event_id": _event, "tick": tick, "impact_index": index, "target_id": target,
		"applied_damage": 5, "formula_damage": 5, "killed": false}, true)
	return row


func _send(row: Dictionary) -> void:
	_fx.apply_events([row] as Array[Dictionary])


## Exercise the same simulation and projection that publish the live cast's parent ID and timing.
func _published_cast(class_id: StringName, family: StringName, id: StringName, upgrade: StringName = &"") -> Array[Dictionary]:
	var learned := {String(id): 1}
	if upgrade != &"":
		learned[String(upgrade)] = 1
	var compiled := ClassSkillCompiler.compile(class_id, id, 1, family, learned)
	assert_true(compiled.accepted, String(compiled.reason))
	if not compiled.accepted:
		return []
	var action := compiled.action
	var host := SimulationHost.new()
	var diag := ValidationResult.new()
	assert_true(host.start(1, diag, 7, &"char_1", true), diag.summary())
	var normal := ActionDef.new()
	normal.action_id = &"fixture_normal"
	normal.cooldown_group = normal.action_id
	normal.origin_family_id = family
	normal.range_units = 80.0
	var player := ActorSpawn.new()
	player.profile = V101ClassCatalog.profile(class_id)
	player.definition_id = class_id
	player.level = 60
	player.team = Combatant.Team.PLAYER
	player.action_definitions = [normal, action]
	player.normal_action_id = normal.action_id
	var hero := host.register_actor(player, diag)
	var enemy := ActorSpawn.new()
	var base := StatBlock.create(5000, 1, 0)
	base.attack_speed = StatRegistry.BPS
	base.cast_speed = StatRegistry.BPS
	base.projectile_speed = StatRegistry.BPS
	enemy.profile = ClassStatProfile.create(&"fixture", &"w11", base, StatBlock.new())
	enemy.definition_id = &"fixture"
	enemy.passive_enemy = true
	enemy.position = Vector2(30.0, 0.0)
	var foe := host.register_actor(enemy, diag)
	assert_true(diag.is_valid(), diag.summary())
	if hero == null or foe == null:
		host.stop()
		return []
	assert_eq(hero.actor_id, HERO)
	assert_true(host.register_class_actions(hero, AttributeAllocation.RANK_1, [id], action.resource_id,
		V101ClassCatalog.RESOURCE_CAPACITY_X100, action.resource_cost, 0, 30))
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, foe, id)), &"")
	var projection := CombatVisualProjection.new()
	projection.prime(host.snapshot())
	var rows: Array[Dictionary] = []
	for ignored: int in action.windup_ticks + action.recovery_ticks + 1:
		var result := host.step()
		assert_eq(result.rejections.size(), 0)
		for row: Dictionary in projection.prepare(result, false, host.snapshot()):
			if row.get("action_def_id") == id:
				rows.append(row)
	host.stop()
	return rows


func test_every_look_is_drawable_and_every_live_active_has_one() -> void:
	var looks: Array = Table.LOOKS.values()
	looks.append(Table.FALLBACK)
	for look: Dictionary in looks:
		for part: Dictionary in look["parts"] + look.get("aura", []):
			assert_true(SkillFx.SHADERS.has(part["k"]) or part["k"] in Shapes.NAMES, str(part))
			assert_true(part.has("size") or part.has("fit"), str(part))
		for part: Dictionary in look["parts"]:
			assert_has([&"cast", &"impact", &"strike", &"victim", &"last", &"area", &"planned", &"path", &"launch", &"zone"], part["on"])
			assert_true(part.has("life"))
		assert_true((look["parts"] as Array).any(func(part: Dictionary) -> bool: return part.get("lite", false)) or look == Table.FALLBACK)
	for id: StringName in V101SkillCombatCatalog.DEFINITIONS:
		if V101SkillCombatCatalog.definition(id)["type"] == V101SkillCombatCatalog.ACTION:
			assert_true(Table.has_look(id), "%s has its own look" % id)


func test_pools_stay_bounded_and_no_node_is_added_under_a_flood() -> void:
	var skill := _fx.skill_fx()
	var nodes := _fx.find_children("*", "", true, false).size()
	var peak := 0
	var sequence := 0
	for speed: int in [1, 4]:
		_fx.set_presentation_clock(false, speed)
		for tick: int in range(speed * 1000, speed * 1000 + 200):
			for id: StringName in Table.LOOKS:
				sequence += 1
				var start := _start(id, tick, sequence)
				_send(start)
				for target: int in range(2, 6):
					_send(_hit(start, tick, 0, target))
			_fx.sample_area_cues(tick)
			peak = maxi(peak, skill.live_parts())
	assert_between(peak, 10, skill.capacity())
	assert_eq(_fx.find_children("*", "", true, false).size(), nodes)


func test_every_skill_ends_by_ticks_alone_and_pause_holds_it() -> void:
	var skill := _fx.skill_fx()
	for id: StringName in Table.LOOKS:
		var start := _start(id, 100, 1 + _event)
		_send(start)
		_send(_hit(start, 110, 0, 2))
		_fx.sample_area_cues(112.0)
		assert_gt(skill.live_parts(), 0, String(id))
		_fx.set_presentation_clock(true, 1)
		_fx.sample_area_cues(5000.0)
		assert_gt(skill.live_parts(), 0, "%s paused" % id)
		_fx.set_presentation_clock(false, 1)
		_fx.sample_area_cues(5000.0)
		assert_eq(skill.live_parts(), 0, "%s is over" % id)
		_fx.clear()
		_fx.bind_player(HERO, &"warrior")


func test_an_aura_lasts_as_long_as_the_published_haste_and_does_not_stack() -> void:
	var skill := _fx.skill_fx()
	var length := int(V101SkillCombatCatalog.definition(&"warrior_war_cry")["statuses"][0]["duration_ticks"])
	_send(_start(&"warrior_war_cry", 100, 1, false))
	var one := skill.aura_count()
	_fx.sample_area_cues(200.0)
	_send(_start(&"warrior_war_cry", 200, 2, false))
	assert_eq(skill.aura_count(), one, "refreshed, not doubled")
	_fx.sample_area_cues(210.0 + length - 1.0)
	assert_eq(skill.aura_count(), one)
	_fx.sample_area_cues(210.0 + length)
	assert_eq(skill.aura_count(), 0)


func test_cancel_death_and_boundaries_leave_nothing_behind() -> void:
	var skill := _fx.skill_fx()
	_send(_start(&"warrior_earthsplitter", 100, 1))
	_fx.cancel_area_cue(HERO, 1)
	assert_eq(skill.live_parts(), 0, "nothing planned survives a cancel")
	for ending: Callable in [_fx.clear, _fx.clear_area_cues, func() -> void:
			_event += 1
			_send({"type": SimEvent.ACTOR_DIED, "typed": true, "generation": 1, "attempt_id": 1, "character_id": &"c1",
				"event_id": _event, "tick": 120, "actor_id": HERO, "actor_position": Vector2.ZERO})]:
		_fx.clear()
		_fx.bind_player(HERO, &"warrior")
		_send(_start(&"warrior_rampage", 100, 5 + _event, false))
		_fx.sample_area_cues(115.0)
		assert_gt(skill.live_parts(), 0)
		ending.call()
		assert_eq(skill.live_parts(), 0)
		for quad: Node in (skill.floor_plane.get_children() + skill.body_plane.get_children()).filter(
				func(node: Node) -> bool: return node is SkillFx.Quad):
			assert_false((quad as Node2D).visible)


func test_reduced_and_4x_draw_the_lighter_variant() -> void:
	var skill := _fx.skill_fx()
	_send(_start(&"warrior_earthsplitter", 100, 1))
	var full := skill.live_parts()
	_fx.set_reduced_effects(true)
	var lite := skill.live_parts()
	assert_between(lite, 1, full - 1, "running parts are cut at once")
	_fx.set_reduced_effects(false)
	_fx.set_presentation_clock(false, 4)
	_send(_start(&"warrior_earthsplitter", 300, 2))
	_fx.sample_area_cues(301.0)
	assert_eq(skill.live_parts(), lite)


func test_one_strike_draws_once_however_many_bodies_it_hits() -> void:
	var skill := _fx.skill_fx()
	var start := _start(&"brawler_hundred_fists", 100, 1)
	_send(start)
	var before := skill.live_parts()
	for target: int in range(2, 6):
		_send(_hit(start, 106, 0, target))
	assert_eq(skill.live_parts() - skill.moment_parts(), before + 1, "One fist per strike.")
	assert_lte(skill.moment_parts(), 4, "At most one impact flare per body.")


func test_fists_finish_only_on_the_published_landed_last_strike() -> void:
	for upgrade: StringName in [&"", &"brawler_thousand_fists"]:
		var rows := _published_cast(&"brawler", &"gloves", FISTS, upgrade)
		var count := 12 if upgrade == &"" else 18
		assert_eq(rows.size(), count + 1)
		if rows.size() != count + 1:
			continue
		var start := rows[0]
		assert_eq(start["type"], SimEvent.ACTION_STARTED)
		assert_eq(start["action_def_id"], FISTS)
		assert_eq(start["planned_impact_ticks"].size(), count)
		for mode: Vector2i in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(4, 0)]:
			_fx.clear()
			_fx.bind_player(HERO, &"brawler")
			_fx.set_presentation_clock(false, mode.x)
			_fx.set_reduced_effects(bool(mode.y))
			_send(start)
			var previous_tick: int = start["tick"]
			for index: int in count:
				var hit := rows[index + 1]
				var tick: int = start["planned_impact_ticks"][index]
				assert_eq(hit["type"], SimEvent.ATTACK_HIT)
				assert_eq(hit["impact_index"], index)
				assert_eq(hit["tick"], tick)
				_fx.advance(float(tick - previous_tick) / (60.0 * mode.x))
				previous_tick = tick
				_fx.sample_area_cues(tick)
				_send(hit)
				var finishers: Array = _fx.skill_fx()._parts.filter(func(part) -> bool: return part.spec.get("on") == &"last")
				if index == count - 1:
					var kinds := finishers.map(func(part) -> StringName: return part.spec["k"])
					var expected := [&"fist", &"ring", &"flare"] if mode == Vector2i(1, 0) else [&"fist", &"ring"]
					if mode.x == 4:
						expected = [&"fist"]
						assert_true(finishers.any(func(part) -> bool: return part.spec.get("unlit", false)))
						assert_false(_fx.skill_fx().gate.allow(&"strike"))
					assert_eq(kinds, expected)
				else:
					assert_eq(finishers.size(), 0, "Strike %d is not final for %d published impacts" % [index, count])


func test_fists_do_not_finish_on_a_miss_secondary_or_burn() -> void:
	var start := _start(FISTS, 100, 1)
	start["planned_impact_ticks"] = [110, 116]
	_send(start)
	var secondary := _hit(start, 116, 1, 2)
	secondary["mastery_secondary"] = true
	_send(secondary)
	var burn := _hit(start, 116, 1, 2)
	burn["delivery_kind"] = StatusDef.BURN
	_send(burn)
	var miss := _hit(start, 116, 1, 2)
	miss["type"] = SimEvent.ACTION_MISSED
	_send(miss)
	_fx.cancel_area_cue(HERO, 1)
	_fx.sample_area_cues(120)
	assert_false(_fx.skill_fx()._parts.any(func(part) -> bool: return part.spec.get("on") == &"last"))


func test_zone_anchors_to_the_published_center_and_uses_simulation_ticks() -> void:
	var start := _start(&"wizard_glyph_of_binding", 100, 1)
	start["area_shape"]["center"] = Vector2(460, 270)
	_send(start)
	var skill := _fx.skill_fx()
	_fx.set_presentation_clock(false, 4)
	_fx.follow_area_cues(Vector2(680, 318))
	_fx.sample_area_cues(118)
	assert_eq(skill._floor_shapes.parts.size(), 1)
	var zone := skill._floor_shapes.parts[0]
	assert_eq(zone.ground, Vector2(460, 270))
	assert_eq(zone.pulse_ticks, 30)
	assert_eq(zone.end, 350.0)
	_fx.cancel_area_cue(HERO, 1)
	_fx.sample_area_cues(349)
	assert_eq(skill.live_parts(), 1, "The surfaced zone is detached from the cast.")
	_fx.sample_area_cues(350)
	assert_eq(skill.live_parts(), 0)


func test_planned_area_draws_each_at_its_center_even_without_hits() -> void:
	var start := _start(RAIN, 100, 1)
	start["area_shape"]["center"] = Vector2(340, 280)
	start["planned_impact_ticks"] = [110, 134, 158, 182, 206]
	_send(start)
	_fx.follow_area_cues(Vector2(120, 500))
	for tick: int in start["planned_impact_ticks"]:
		_fx.sample_area_cues(tick)
		var parts := _fx.skill_fx()._shapes.parts.filter(func(part) -> bool: return part.spec["k"] == &"rain")
		assert_eq(parts.size(), 1)
		assert_eq(parts[0].ground, Vector2(340, 280))


func test_storm_preserves_all_eight_rain_starts_under_the_shape_cap() -> void:
	var rows := _published_cast(&"archer", &"slingshot", RAIN, &"archer_storm_of_arrows")
	assert_false(rows.is_empty())
	if rows.is_empty():
		return
	var start := rows[0]
	var ticks: Array = start["planned_impact_ticks"]
	assert_eq(start["action_def_id"], RAIN)
	assert_eq(ticks.size(), 8)
	for mode: Vector2i in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(4, 0)]:
		_fx.clear()
		_fx.bind_player(HERO, &"archer")
		_fx.set_presentation_clock(false, mode.x)
		_fx.set_reduced_effects(bool(mode.y))
		_send(start)
		var skill := _fx.skill_fx()
		# A second cast and its impact moment share the pools while Storm is pending.
		skill.begin(_start(&"brawler_rising_dragon", int(start["tick"]), 990), Vector2.ZERO, 150.0, Color.WHITE)
		skill.moment(&"crit", float(ticks[0]), Vector2.ZERO, 150.0, 0.0, Color.WHITE, Color.CORAL, 990)
		for tick: int in ticks:
			_fx.follow_area_cues(Vector2(120.0, 500.0))
			_fx.sample_area_cues(tick)
			var stretch := 4.0 / 1.75 if mode.x == 4 else 1.0
			var expected_start := maxf(float(start["tick"]), float(tick) - 7.0 * stretch)
			var rain: Array = skill._shapes.parts.filter(func(part) -> bool:
				return part.spec["k"] == &"rain" and is_equal_approx(part.start, expected_start))
			assert_eq(rain.size(), 1, "Primary rain for published impact %d at mode %s" % [tick, mode])
			if not rain.is_empty():
				assert_eq(rain[0].ground, start["area_shape"]["center"])
			assert_eq(skill._shapes.parts.any(func(part) -> bool: return part.action_id == RAIN and part.spec["k"] == &"embers"),
				mode == Vector2i(1, 0))
			assert_lte(skill._parts.filter(func(part) -> bool: return part.quad == null).size(), SkillFx.SHAPES)
		_fx.sample_area_cues(float(ticks.back()) + 120.0)
		assert_eq(skill.live_parts(), 0)


func test_storm_drops_pending_embers_and_future_rain_when_cancelled() -> void:
	var start := _start(RAIN, 100, 1)
	start["planned_impact_ticks"] = [116, 140, 164, 188, 212, 236, 260, 284]
	_send(start)
	_fx.sample_area_cues(110.0)
	_fx.set_presentation_clock(true, 1)
	_fx.sample_area_cues(116.0)
	var skill := _fx.skill_fx()
	assert_eq(skill._shapes.parts.size(), 1)
	_fx.cancel_area_cue(HERO, 1)
	_fx.set_presentation_clock(false, 1)
	_fx.sample_area_cues(116.0)
	assert_eq(skill._shapes.parts.size(), 1)
	assert_eq(skill._shapes.parts[0].spec["k"], &"rain")
	_fx.sample_area_cues(284.0)
	assert_eq(skill.live_parts(), 0)


func test_burn_hit_only_prints_damage_and_leaves_the_flash_budget_available() -> void:
	var start := _start(&"wizard_fireball", 100, 1)
	_send(start)
	var burn := _hit(start, 145, 0, 2)
	burn["delivery_kind"] = StatusDef.BURN
	_fx.clear()
	_fx.bind_player(HERO, &"wizard")
	_send(burn)
	assert_eq(_fx.count_kind(FxEffect.Kind.NUMBER), 1)
	assert_eq(_fx.live_effects().size(), 1)
	assert_eq(_fx.skill_fx().moment_parts(), 0)
	assert_eq(_fx.current_shake(), Vector2.ZERO)
	assert_true(_fx.skill_fx().gate.allow(2))


func test_crit_number_is_prominent_and_flare_shares_the_target_gate() -> void:
	var start := _start(&"w1_sword_normal", 100, 1)
	var first := _hit(start, 110, 0, 2)
	var second := _hit(start, 110, 0, 2)
	first["critical"] = true
	second["critical"] = true
	for index: int in Gate.LIMIT - 1:
		assert_true(_fx.skill_fx().gate.allow(2))
	_send(first)
	_send(second)
	var crit_numbers: int = 0
	for effect: FxEffect in _fx._pool:
		if effect.active and effect.kind == FxEffect.Kind.NUMBER:
			assert_eq(effect.color, FxLayer.CRIT_COLOR)
			assert_gt(effect.size, 1.0)
			crit_numbers += 1
	assert_eq(crit_numbers, 2)
	assert_eq(_fx.skill_fx().moment_parts(), 1, "A crit past the existing target limit cannot add another flare.")


func test_weapon_actives_add_one_look_without_suppressing_existing_weapon_art() -> void:
	var skill := _fx.skill_fx()
	for family: StringName in [&"sword", &"wand", &"slingshot", &"gloves", &"dagger"]:
		var prefix := "w1" if family in [&"sword", &"wand"] else "w2"
		var id := StringName("%s_%s_active" % [prefix, family])
		var start := _start(id, 100, 1)
		start["origin_family_id"] = family
		start["action_category"] = ActionDef.WEAPON_ACTIVE
		_send(start)
		_send(start)
		assert_eq(skill.live_parts(), 1, String(id))
		assert_false(skill.owns(1), "Existing weapon art still owns the swing.")
		_fx.clear()
		_fx.bind_player(HERO, &"base")
		start["action_def_id"] = StringName("%s_%s_normal" % [prefix, family])
		_send(start)
		assert_eq(skill.live_parts(), 0, "Normal attacks have no extra skill look.")
		_fx.clear()
		_fx.bind_player(HERO, &"base")


func test_an_unknown_skill_gets_the_fallback() -> void:
	_send(_start(&"some_later_skill", 100, 1))
	assert_gt(_fx.skill_fx().live_parts(), 0)
	assert_false(_fx.skill_fx().owns(1), "and keeps its weapon arc")


func test_a_key_lights_up_three_times_per_real_second() -> void:
	var gate := Gate.new()
	var lit := 0
	for frame: int in 120:
		lit += 1 if gate.allow(&"target") else 0
		gate.advance(1.0 / 60.0)
	assert_between(lit, 4, 6, "three per second over two seconds")
	assert_true(gate.allow(&"other"), "keys are independent")


## A very short sweep makes slivers that polygon triangulation rejects with an engine error.
func test_a_sliver_of_a_slash_draws_without_an_engine_error() -> void:
	var canvas := Node2D.new()
	add_child_autofree(canvas)
	var drawn := [0]
	canvas.draw.connect(func() -> void:
		for sweep: float in [0.0, 0.00001, 0.001, 0.01, 0.02, 0.05]:
			for width: float in [0.0, 0.01, 1.5, 46.0]:
				FxPainter._arc_strip(canvas, Vector2(812.3, 455.7), 61.0, 1.0, 1.0 + sweep, width, Color.WHITE, Color.WHITE, 14)
		drawn[0] += 1)
	canvas.queue_redraw()
	await wait_process_frames(3)
	assert_gt(drawn[0], 0, "The strip was drawn.")


func test_scatter_emits_one_visual_fan_per_cast_even_with_seven_contacts() -> void:
	var start := _start(&"archer_scatter_bolts", 120, 1)
	start.area_shape.merge({"kind": ImpactShape.Kind.CONE, "radius": 0.0, "range_units": 220.0,
		"half_angle_radians": PI / 6.0}, true)
	_send(start)
	var layer := _fx.skill_fx()
	assert_eq(layer.live_parts(), 7)
	var parts: Array = layer.get("_parts")
	for i: int in 7:
		var end: Vector2 = parts[i].endpoint + Vector2.DOWN * parts[i].body * 0.5
		assert_almost_eq(end.angle(), deg_to_rad(-30.0 + 10.0 * i), 0.001)
	for target: int in range(2, 9):
		_send(_hit(start, 130, 0, target))
	assert_eq(parts.filter(func(p: Variant) -> bool: return p.spec["k"] == &"arrow").size(), 7)


func test_rampage_extension_refreshes_one_counter_and_retires_with_the_aura() -> void:
	var skill := _fx.skill_fx()
	_send(_start(&"warrior_rampage", 100, 1, false))
	_fx.sample_area_cues(200.0)
	var normal := skill.aura_count()
	for n: int in range(1, 5):
		skill.extend_rampage(n)
		assert_eq(skill.aura_count(), normal + 1)
	_fx.sample_area_cues(709.0)
	assert_eq(skill.aura_count(), normal + 1)
	_fx.sample_area_cues(710.0)
	assert_eq(skill.aura_count(), 0)
	skill.extend_rampage(1)
	assert_eq(skill.aura_count(), 0)
