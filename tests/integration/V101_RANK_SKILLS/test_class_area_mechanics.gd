extends GutTest
## Run compiled, data-only class skills through the live host, not weapon-definition stand-ins.
const Rows = preload("res://tests/unit/V101_RANK_SKILLS/test_compiler_keys.gd")
const Fixture = preload("res://tests/integration/V101_LOOP_AUTOSKILL/test_class_auto_cast_host.gd")

var f: Fixture

func before_each() -> void:
	f = Fixture.new()
	f.gut = gut

func after_each() -> void:
	f.after_each()
	f.free()

func _bind(row: Dictionary, positions: Array, id: StringName = &"fixture_rank_key") -> Array[ActorRef]:
	var out := ClassSkillCompiler.compile_definition(Rows.sample_node(id), row, &"warrior", 1, &"sword")
	assert_true(out.accepted, str(out.reason))
	if not out.accepted: return []
	return f._open([out.action], positions, 10000, 1000, false)

func _request(foe: ActorRef, id: StringName = &"fixture_rank_key") -> void:
	assert_eq(f.host.submit_attack(AttackIntent.create(1, f.hero, foe, id)), &"")

func _hits(ticks: int) -> Array[SimEvent]:
	var hits: Array[SimEvent] = []
	for i: int in ticks:
		var step := f.host.step()
		assert_true(step.rejections.is_empty())
		for event: SimEvent in step.events:
			if event.type == SimEvent.ATTACK_HIT:
				assert_eq(event.action_category, ActionDef.CLASS_ACTIVE)
				hits.append(event)
	return hits

func _ids(hits: Array[SimEvent]) -> Array:
	return hits.map(func(event: SimEvent) -> int: return event.other_actor.actor_id)

func test_repeated_shape_hits_union_once_and_rotates() -> void:
	for direction: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		var row := Rows.sample_row()
		row.offsets = [Vector2(35, 0), Vector2(45, 0)]
		var foes := _bind(row, [direction * 40, direction * 58, direction.orthogonal() * 40])
		if foes.is_empty(): return
		_request(foes[0])
		var ids := _ids(_hits(10))
		ids.sort()
		assert_eq(ids, [foes[0].actor_id, foes[1].actor_id], "overlap selected once, offsets rotate with aim")

func test_chain_visits_unique_foes_and_stops_when_none() -> void:
	for positions: Array in [[Vector2(30, 0), Vector2(60, 0), Vector2(115, 0), Vector2(240, 0)], [Vector2(30, 0)]]:
		var foes := _bind(Rows.chain_row(), positions)
		if foes.is_empty(): return
		_request(foes[0])
		var hits := _hits(18)
		var expected: Array = [foes[0].actor_id]
		if foes.size() > 1: expected.append_array([foes[1].actor_id, foes[2].actor_id])
		assert_eq(_ids(hits), expected)
		for i: int in hits.size():
			assert_eq(hits[i].impact_index, i)
			assert_eq(hits[i].tick, 4 * (i + 1))

func test_final_status_occurs_only_on_last_impact() -> void:
	var row := Rows.sample_row()
	row.impacts = [4, 8]
	row.final_statuses = [{"id": StatusDef.ARMOR_BREAK, "magnitude_bps": 1000, "duration_ticks": 60}]
	var foes := _bind(row, [Vector2(12, 0)])
	if foes.is_empty(): return
	_request(foes[0])
	assert_eq(_hits(7).size(), 1)
	assert_false(f.host.actor_statuses(foes[0]).has(StatusDef.ARMOR_BREAK))
	assert_eq(_hits(4).size(), 1)
	assert_true(f.host.actor_statuses(foes[0]).has(StatusDef.ARMOR_BREAK))

func test_blink_is_bounded_and_behind() -> void:
	for at_edge: bool in [false, true]:
		var row := Rows.sample_row()
		row.center_source = false
		row.cast_range = 160
		row.blink_offset = 24
		row.blink_behind = true
		row.shape.radius = 36
		var foes := _bind(row, [Vector2(50, 0)])
		if foes.is_empty(): return
		var limit: float = f.host._arena_half_extents.x - f.host._combatants[f.hero.actor_id].radius
		var x := limit - 8.0 if at_edge else 50.0
		f._place(f.hero, Vector2(x - 50.0, 0))
		f._place(foes[0], Vector2(x, 0))
		f.host._combatants[foes[0].actor_id].facing = Vector2.LEFT
		_request(foes[0])
		assert_eq(_ids(_hits(10)), [foes[0].actor_id])
		assert_eq(f.host.actor_snapshot(f.hero).actor.position, Vector2(minf(limit, x + 24.0), 0))

func test_line_traverse_stops_at_boundary_and_hits_once() -> void:
	var row := Rows.sample_row()
	row.shape = {"kind": ImpactShape.Kind.LINE, "range_units": 130, "width": 20}
	row.traverse_line = true
	var foes := _bind(row, [Vector2(20, 0), Vector2(30, 0)])
	if foes.is_empty(): return
	var limit: float = f.host._arena_half_extents.x - f.host._combatants[f.hero.actor_id].radius
	f._place(f.hero, Vector2(limit - 55, 0))
	f._place(foes[0], Vector2(limit - 30, 0))
	f._place(foes[1], Vector2(limit - 8, 0))
	_request(foes[0])
	assert_eq(_ids(_hits(10)), [foes[0].actor_id, foes[1].actor_id])
	assert_eq(f.host.actor_snapshot(f.hero).actor.position, Vector2(limit, 0))

func test_data_only_variant_compiles_and_casts() -> void:
	var row := Rows.sample_row()
	row.impacts = [4, 6]
	row.final_statuses = [{"id": StatusDef.STUN, "magnitude_bps": 0, "duration_ticks": 20}]
	row.auto_reserve = true
	var foes := _bind(row, [Vector2(12, 0)], &"synthetic_unregistered_variant")
	if foes.is_empty(): return
	_request(foes[0], &"synthetic_unregistered_variant")
	var hits := _hits(12)
	assert_eq(hits.size(), 2)
	assert_eq(f._rage(), 9900)
	for hit: SimEvent in hits:
		assert_eq(hit.action_def_id, &"synthetic_unregistered_variant")
	assert_true(f.host.actor_statuses(foes[0]).has(StatusDef.STUN))
