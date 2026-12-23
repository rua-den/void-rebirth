extends GutTest
## P1-WP04: Shieldbearer = chase + turn-rate limit + shared frontal reduction.
## A03 Shieldbearer PDEF 9; a 100 ATK hit deals 91 from side/back and 36 from the front.

const Rig := preload("res://tests/integration/V101_LOOP_ARCHETYPES/support_rig.gd")
const FULL: int = 91
const BLOCKED: int = 36


func _shield(rig: Rig, position: Vector2, level := 1) -> ActorRef:
	var ref := rig.add(EnemyArchetypeContent.spawn(&"area_03", &"shieldbearer", position, level))
	assert_not_null(ref, rig.diag.summary())
	return ref


## Victim at the origin facing RIGHT (no controller), player at the given bearing.
func _damage_from(degrees: float) -> int:
	var rig := Rig.new(Vector2.from_angle(deg_to_rad(degrees)) * 50.0)
	var enemy := _shield(rig, Vector2.ZERO)
	rig.attack(enemy)
	rig.run(3)
	var hit := rig.first(SimEvent.ATTACK_HIT, rig.player)
	return -1 if hit == null else hit.applied_damage


func test_front_arc_edges_and_behind() -> void:
	for degrees: float in [0.0, 59.9, 60.0, -60.0]:
		assert_eq(_damage_from(degrees), BLOCKED, str(degrees))
	for degrees: float in [60.5, -60.5, 90.0, 180.0]:
		assert_eq(_damage_from(degrees), FULL, str(degrees))


func test_movement_heading_turns_at_two_degrees_per_tick() -> void:
	var rig := Rig.new(Vector2.ZERO)
	var enemy := _shield(rig, Vector2(500, 0))
	rig.control()
	for tick: int in [1, 30, 45, 89]:
		rig.run(tick - rig.host.tick())
		var turned := rad_to_deg(absf(Vector2.RIGHT.angle_to(rig.host.actor_facing(enemy))))
		assert_almost_eq(turned, 2.0 * tick, 0.01)
	rig.run(10)
	assert_almost_eq(rig.host.actor_facing(enemy).x, -1.0, 0.0001, "settles on the heading")


func test_attack_heading_is_turn_limited_and_opens_the_back() -> void:
	# The player stands in bash reach on the far side of the initial RIGHT facing.
	var rig := Rig.new(Vector2(-20, 0))
	var enemy := _shield(rig, Vector2.ZERO)
	rig.control()
	rig.attack(enemy)
	rig.run(3)
	assert_eq(rig.first(SimEvent.ATTACK_HIT, rig.player).applied_damage, FULL, "not turned yet")
	rig.run(100)
	assert_almost_eq(rig.host.actor_facing(enemy).x, -1.0, 0.0001)
	rig.events.clear()
	rig.attack(enemy)
	rig.run(3)
	assert_eq(rig.first(SimEvent.ATTACK_HIT, rig.player).applied_damage, BLOCKED)


func test_bash_is_full_patk_after_twenty_ticks_at_range_26() -> void:
	var rig := Rig.new(Vector2.ZERO)
	var enemy := _shield(rig, Vector2(100, 0))
	rig.control()
	rig.run(200)
	var started := rig.first(SimEvent.ACTION_STARTED, enemy)
	var hit := rig.first(SimEvent.ATTACK_HIT, enemy)
	assert_not_null(hit)
	assert_eq(hit.tick - started.tick, 20)
	assert_eq(hit.applied_damage, 20)  # A03 attack 20000 bps, owner approved 2026-12-23
	assert_between(rig.position_of(enemy).length(), 25.0, 26.001)


func test_wave_scaling_keeps_frontal_reduction() -> void:
	var rig := Rig.new(Vector2(50, 0))
	var enemy := _shield(rig, Vector2.ZERO)
	var diag := ValidationResult.new()
	var rows := EnemyArchetypeContent.phase_rows(&"area_03", &"shieldbearer", 11, diag)
	assert_eq(rig.host.queue_stat_change_v101(enemy, 1, rows), &"")
	rig.attack(enemy)
	rig.run(3)
	assert_eq(rig.host.actor_state(enemy).max_hp(), 462)  # A03 HP 30000 bps, owner approved 2026-12-23
	assert_eq(rig.first(SimEvent.ATTACK_HIT, rig.player).applied_damage, BLOCKED)
