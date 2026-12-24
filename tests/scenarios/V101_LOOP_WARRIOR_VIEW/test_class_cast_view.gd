extends GutTest
## V101 W3-12: a class cast is readable through the existing feedback layers.

const Support = preload("res://tests/scenarios/V101_LOOP_WARRIOR_VIEW/support.gd")
const ActiveSkillArt = preload("res://game/presentation/fx/active_skill_art.gd")

var world: Support


func after_each() -> void:
	if world != null:
		world.close()
	world = null


## Foes around the hero, inside every shape that faces the first one.
func _open(skill_id: StringName, positions: Array[Vector2] = [Vector2(60, 0)]) -> void:
	after_each()
	world = Support.new(self)
	autofree(world.arena)
	world.open([skill_id], positions)


func _ring(count: int, radius: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i: int in count:
		out.append(Vector2.from_angle(TAU * i / count) * radius)
	return out


func _fx() -> FxLayer:
	return world.arena.fx_layer()


## Empties the feedback layer between two casts, keeping the local player bound.
func _reset_fx() -> void:
	_fx().clear()
	_fx().bind_player(world.hero.actor_id, &"warrior")


func _cast(skill_id: StringName) -> Dictionary:
	world.submit(skill_id, world.hero if skill_id == Support.CRY else world.foes[0])
	var row := world.step_until(SimEvent.ACTION_STARTED, 3)
	assert_false(row.is_empty(), "%s was accepted" % skill_id)
	return row


func test_one_cast_cue_per_accepted_start_of_every_class_active() -> void:
	var skills: Array[StringName] = Support.COMPILED.duplicate()
	skills.append(Support.CRY)
	for skill_id: StringName in skills:
		_open(skill_id)
		var start := _cast(skill_id)
		assert_eq(_fx().count_kind(FxEffect.Kind.SKILL_CAST), 1, String(skill_id))
		# A replayed row is not a second cast.
		world.arena.apply_typed_combat_events([start] as Array[Dictionary])
		assert_eq(_fx().count_kind(FxEffect.Kind.SKILL_CAST), 1, "%s replay" % skill_id)
		assert_eq(_fx().area_cues().size(), 0 if skill_id == Support.CRY else 1, "%s area" % skill_id)


func test_the_category_selects_the_cue_not_the_skill_id() -> void:
	_open(&"warrior_whirl")
	var start: Dictionary = _cast(&"warrior_whirl").duplicate()
	var player := int(start["actor_id"])
	start["action_def_id"] = &"some_later_skill"
	start["origin_family_id"] = &"some_later_family"
	assert_true(ActiveSkillArt.is_active_start(start, player))
	assert_false(ActiveSkillArt.is_active_start(start, player + 1), "only the local player")
	start["action_category"] = ActionDef.NORMAL
	assert_false(ActiveSkillArt.is_active_start(start, player))


func test_the_weapon_active_keeps_its_cue_and_gets_no_ground_outline() -> void:
	_open(&"warrior_whirl")
	var row: Dictionary = _cast(&"warrior_whirl").duplicate()
	_reset_fx()
	row["action_category"] = ActionDef.WEAPON_ACTIVE
	row["action_def_id"] = &"w1_sword_active"
	row["event_id"] = 9000
	row.erase("area_shape")
	world.arena.apply_typed_combat_events([row] as Array[Dictionary])
	assert_eq(_fx().count_kind(FxEffect.Kind.SKILL_CAST), 1)
	assert_eq(_fx().area_cues().size(), 0)


func test_the_ground_outline_is_the_frozen_shape_of_every_area_active() -> void:
	for skill_id: StringName in Support.COMPILED:
		_open(skill_id, [Vector2(48, 36)])
		var start := _cast(skill_id)
		var cue: ActiveSkillArt.AreaCue = _fx().area_cues()[0]
		var values: Dictionary = start["area_shape"]
		var shape := Support.action(skill_id).area_shape
		shape.center = values["center"]
		shape.facing = values["facing"]
		var loops := cue.outlines()
		var wrong := 0
		var inside := 0
		for x: int in range(-200, 201, 5):
			for y: int in range(-200, 201, 5):
				var point := shape.center + Vector2(x + 0.31, y + 0.17)
				var expected := shape.contains(point)
				var edge := false
				for offset: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
					edge = edge or shape.contains(point + offset) != expected
				if edge:
					continue
				var local := (point - cue.centres()[0]).rotated(-(values["facing"] as Vector2).angle())
				var drawn := Geometry2D.is_point_in_polygon(local, loops[0]) and (loops.size() == 1
					or not Geometry2D.is_point_in_polygon(local, loops[1]))
				inside += 1 if expected else 0
				wrong += 1 if drawn != expected else 0
		assert_eq(wrong, 0, String(skill_id))
		assert_gt(inside, 20, String(skill_id))


func test_a_player_area_takes_no_enemy_warning_slot() -> void:
	for skill_id: StringName in Support.COMPILED:
		_open(skill_id)
		_cast(skill_id)
		# Checked on the start tick too: the next snapshot would already release a player's slot.
		assert_eq(world.arena.telegraph_layer().active_count(), 0, "%s start" % skill_id)
		for i: int in 60:
			world.step()
			assert_eq(world.arena.telegraph_layer().active_count(), 0, "%s tick %d" % [skill_id, i])


func test_the_ground_outline_lies_below_enemy_warnings_and_bodies() -> void:
	_open(&"warrior_whirl")
	var layer := _fx().area_cue_layer()
	assert_eq(layer.get_parent(), world.arena)
	assert_true(layer.show_behind_parent)
	assert_lt(layer.get_index(), world.arena.telegraph_layer().get_index())
	assert_lt(layer.get_index(), world.arena.enemy_layer().get_index())


func test_eight_target_whirl_flashes_on_each_impact_and_stays_inside_the_pool() -> void:
	_open(&"warrior_whirl", _ring(8, 70.0))
	var start := _cast(&"warrior_whirl")
	var impacts: Dictionary = {}
	var peak := 0
	while world.host.snapshot().tick - 1 < int(start["end_tick"]) - 1:
		var hits := 0
		for row: Dictionary in world.step():
			hits += 1 if row["type"] == SimEvent.ATTACK_HIT else 0
		peak = maxi(peak, _fx().live_count())
		if hits > 0:
			var tick := world.host.snapshot().tick - 1
			impacts[tick] = hits
			assert_eq(_fx().area_cues()[0].flash(float(tick)), 1.0, "flash at tick %d" % tick)
		assert_eq(_fx().area_cues().size(), 1)
	assert_eq(impacts.values(), [8, 8, 8], "three impacts, eight victims each")
	assert_between(peak, 8, _fx().effective_capacity())
	for kind: FxEffect.Kind in [FxEffect.Kind.SLASH, FxEffect.Kind.SPARK, FxEffect.Kind.HIT_FLASH,
			FxEffect.Kind.NUMBER]:
		assert_lte(_fx().count_kind(kind), 24)
	for i: int in 3:
		world.step()
	assert_eq(_fx().area_cues().size(), 0, "released with the action")


func test_a_self_cast_shows_a_cue_only_and_keeps_the_facing() -> void:
	_open(Support.CRY, [Vector2(-60, 0)])
	# Turn the hero to the foe on the left first.
	world.submit(&"strike", world.foes[0])
	for i: int in 30:
		world.step()
	var rig: StickmanRig = world.arena.get_node("PlayerStickmanRig")
	assert_eq(rig.facing_direction(), -1.0)
	for i: int in 40:
		world.step()
	_reset_fx()
	_cast(Support.CRY)
	assert_eq(_fx().count_kind(FxEffect.Kind.SKILL_CAST), 1, "the self-cast cue")
	for i: int in 20:
		world.step()
		assert_eq(rig.facing_direction(), -1.0, "tick %d" % i)
		for kind: FxEffect.Kind in [FxEffect.Kind.SLASH, FxEffect.Kind.SPARK, FxEffect.Kind.NUMBER,
				FxEffect.Kind.HIT_FLASH, FxEffect.Kind.BOLT, FxEffect.Kind.CLAW]:
			assert_eq(_fx().count_kind(kind), 0, "kind %d at tick %d" % [kind, i])
		assert_eq(world.arena.telegraph_layer().active_count(), 0)
		assert_eq(_fx().area_cues().size(), 0)


## The published anchors of a self-cast equal the rig's own position today; the rig must not
## depend on that to keep its side.
func test_a_self_cast_row_never_turns_the_rig_toward_its_anchor() -> void:
	_open(Support.CRY, [Vector2(-60, 0)])
	var rig: StickmanRig = world.arena.get_node("PlayerStickmanRig")
	world.submit(Support.CRY, world.hero)
	var result := world.host.step()
	world.arena.render(world.host.snapshot())
	var rows := world.projection.prepare(result, false, world.host.snapshot())
	var row: Dictionary = rows[0].duplicate()
	assert_eq(row["target_id"], row["actor_id"])
	row["target_position"] = (row["target_position"] as Vector2) + Vector2(-40, 0)
	assert_eq(rig.facing_direction(), 1.0)
	world.arena.apply_typed_combat_events([row] as Array[Dictionary])
	assert_eq(rig.facing_direction(), 1.0)
	assert_eq(rig.resolved_action_pose_time(), 0.0, "the start was still accepted")


func test_a_cancelled_cast_removes_its_outline() -> void:
	_open(&"warrior_whirl")
	var start := _cast(&"warrior_whirl")
	var cancel: Dictionary = start.duplicate()
	cancel["type"] = SimEvent.ACTION_CANCELLED
	cancel["action_instance_id"] = int(start["action_instance_id"]) + 1
	world.arena.apply_typed_combat_events([cancel] as Array[Dictionary])
	assert_eq(_fx().area_cues().size(), 1, "another action's cancel")
	cancel["action_instance_id"] = start["action_instance_id"]
	world.arena.apply_typed_combat_events([cancel] as Array[Dictionary])
	assert_eq(_fx().area_cues().size(), 0)


func test_the_outline_is_frozen_while_paused_and_cleared_at_boundaries() -> void:
	_open(&"warrior_seismic_ring")
	_cast(&"warrior_seismic_ring")
	world.arena.set_presentation_clock(true, 1)
	_fx().sample_area_cues(100000.0)
	assert_eq(_fx().area_cues().size(), 1, "paused")
	world.arena.set_presentation_clock(false, 1)
	world.arena.retain_terminal_presentation()
	assert_eq(_fx().area_cues().size(), 0, "terminal")
	_open(&"warrior_seismic_ring")
	_cast(&"warrior_seismic_ring")
	world.arena.clear_presentation()
	assert_eq(_fx().area_cues().size(), 0, "new run")
