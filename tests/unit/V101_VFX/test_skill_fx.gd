extends GutTest
## Class skill effects: data, bounded pools, cleanup, reduced and 4x variants. Synthetic rows.

const SkillFx = preload("res://game/presentation/fx/skill/skill_fx_layer.gd")
const Table = preload("res://game/presentation/fx/skill/skill_fx_table.gd")
const Shapes = preload("res://game/presentation/fx/skill/skill_fx_shapes.gd")
const Gate = preload("res://game/presentation/fx/skill/flash_gate.gd")
const HERO := 1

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


func test_every_look_is_drawable_and_every_live_active_has_one() -> void:
	var looks: Array = Table.LOOKS.values()
	looks.append(Table.FALLBACK)
	for look: Dictionary in looks:
		for part: Dictionary in look["parts"] + look.get("aura", []):
			assert_true(SkillFx.SHADERS.has(part["k"]) or part["k"] in Shapes.NAMES, str(part))
			assert_true(part.has("size") or part.has("fit"), str(part))
		for part: Dictionary in look["parts"]:
			assert_has([&"cast", &"impact", &"strike", &"victim", &"last"], part["on"])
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
		for quad: Node in skill.floor_plane.get_children() + skill.body_plane.get_children().filter(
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
