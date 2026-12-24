extends GutTest
## V101-D63: the pure slot and victim choice over hand-built combatants and authored data.


func _body(id: int, team: Combatant.Team, position: Vector2) -> Combatant:
	var profile := ClassStatProfile.create(&"fixture", &"w3", StatBlock.create(100, 10, 0), StatBlock.new())
	var body := Combatant.new()
	body.state = ActorCombatState.create(ActorRef.create(1, id), profile, 1,
		[] as Array[StatContribution], ValidationResult.new())
	body.team = team
	body.position = position
	body.facing = Vector2.RIGHT
	return body


func _def(shape: ImpactShape = null, reach: float = 100.0) -> ActionDef:
	var def := ActionDef.new()
	def.action_id = &"skill"
	def.category = ActionDef.CLASS_ACTIVE
	def.range_units = reach
	if shape != null:
		def.delivery_kind = ActionDef.INSTANT
		def.area_shape = shape
		def.area_center_source = true
	return def


func _pick(def: ActionDef, current: Vector2, others: Array) -> int:
	var source := _body(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var hostiles: Array[Combatant] = [_body(2, Combatant.Team.ENEMY, current)]
	for i: int in others.size():
		hostiles.append(_body(3 + i, Combatant.Team.ENEMY, others[i]))
	var target := ClassAutoCastPolicy.pick_target(def, source, hostiles[0], hostiles)
	return 0 if target == null else target.actor_id


func test_victim_order_is_controller_target_then_distance_then_actor_id() -> void:
	var reach := _def()
	assert_eq(_pick(reach, Vector2(90, 0), [Vector2(10, 0)]), 2, "the controller target inside wins")
	assert_eq(_pick(reach, Vector2(150, 0), [Vector2(60, 0), Vector2(40, 0)]), 4)
	assert_eq(_pick(reach, Vector2(150, 0), [Vector2(0, 40), Vector2(40, 0)]), 3, "tie: lower id")
	assert_eq(_pick(reach, Vector2(150, 0), [Vector2(120, 0)]), 0)


func test_the_shape_is_the_one_the_cast_freezes_toward_the_victim() -> void:
	var line := _def(ImpactShape.line(Vector2.ZERO, Vector2.RIGHT, 160.0, 30.0), 160.0)
	assert_eq(_pick(line, Vector2(0, -150), []), 2, "the line aims at its victim")
	var ring := _def(ImpactShape.ring(Vector2.ZERO, 40.0, 110.0), 110.0)
	assert_eq(_pick(ring, Vector2(30, 0), []), 0)
	assert_eq(_pick(ring, Vector2(30, 0), [Vector2(41, 0)]), 3)


## Current rule, recorded: a ring centred on its victim never holds that victim, so nothing is
## picked; the same ring on the caster picks an enemy at 41.
func test_a_target_centred_ring_picks_nobody() -> void:
	var ring := _def(ImpactShape.ring(Vector2.ZERO, 40.0, 110.0), 110.0)
	ring.area_center_source = false
	assert_eq(_pick(ring, Vector2(41, 0), []), 0)
	assert_eq(_pick(ring, Vector2(30, 0), [Vector2(41, 0), Vector2(0, 100)]), 0)
	ring.area_center_source = true
	assert_eq(_pick(ring, Vector2(41, 0), []), 2)


func test_slots_are_tried_in_order_and_a_self_cast_needs_a_controller_target() -> void:
	var source := _body(1, Combatant.Team.PLAYER, Vector2.ZERO)
	var foe := _body(2, Combatant.Team.ENEMY, Vector2(90, 0))
	var hostiles: Array[Combatant] = [foe]
	var cry := _def()
	cry.delivery_kind = ActionDef.SELF
	var short := _def(null, 50.0)
	var slots: Array[ActionDef] = [short, cry]
	var pick := ClassAutoCastPolicy.choose(slots, source, foe, hostiles)
	assert_eq([pick.def, pick.target.actor_id], [cry, 1])
	assert_eq(ClassAutoCastPolicy.choose(slots, source, null, hostiles), {})
