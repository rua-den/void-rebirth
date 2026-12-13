extends GutTest
## F06 / D12 behavioural distinction. The Warrior side is the test-only pursuit reference in
## F06Harness, NOT the F05 controller. The real Warrior/Mage comparison (F06-T05) stays BLOCKED
## until the verified F05 fixture exists; this scenario proves only that the Mage follows
## D12/D15-f where a pursuing class demonstrably leaves center.

const PursuitReference = F06Harness.PursuitReference


func _run(mage_side: bool, enemy_at: Vector2, steps: int) -> Dictionary:
	var h := F06Harness.new()
	var player: ActorRef
	if mage_side:
		player = h.add_mage()
	else:
		player = h.add(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO)
		var reference := PursuitReference.new(player)
		reference.leash = 400.0  # test-only: lets the reference chase the target below
		h.host.add_source(reference)
	var enemy: ActorRef = h.add(&"grunt", Combatant.Team.ENEMY, enemy_at)
	var max_distance: float = 0.0
	var first_hit_distance: float = -1.0
	for _i: int in steps:
		h.step(1)
		max_distance = maxf(max_distance, h.pos(player).length())
		if first_hit_distance < 0.0 and h.hit_ticks(player).size() > 0:
			first_hit_distance = h.pos(player).distance_to(enemy_at)
	var result: Dictionary = {
		"max_distance": max_distance,
		"first_hit_distance": first_hit_distance,
		"hits": h.hit_ticks(player).size(),
		"rejections": h.rejections.size(),
	}
	h.host.stop()
	return result


func test_mage_does_not_leave_tolerance_to_chase_target_outside_reach() -> void:
	var enemy_at := Vector2(330, 0)  # 330 > mage reach 312
	var mage: Dictionary = _run(true, enemy_at, 150)
	var pursuer: Dictionary = _run(false, enemy_at, 150)
	assert_lte(mage["max_distance"], 30.0, "Mage stays within center tolerance")
	assert_eq(mage["hits"], 0, "no attack outside reach")
	assert_gt(pursuer["max_distance"], 200.0, "pursuing reference leaves center")
	assert_eq(mage["rejections"], 0)


func test_attack_distance_differs_not_only_damage() -> void:
	var enemy_at := Vector2(260, 0)
	var mage: Dictionary = _run(true, enemy_at, 400)
	var pursuer: Dictionary = _run(false, enemy_at, 400)
	assert_gt(mage["hits"], 0)
	assert_gt(pursuer["hits"], 0)
	assert_almost_eq(mage["first_hit_distance"], 260.0, 0.001, "Mage fires from where it stands")
	assert_lte(pursuer["first_hit_distance"], 52.0 + CombatConstants.EPS, "melee-style reference closes to reach 40+12")
	assert_lte(mage["max_distance"], 30.0)
	assert_gt(pursuer["max_distance"], 100.0)
