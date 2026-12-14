extends GutTest
## V01 scenario: the rig inside the live scene tree (real _process, real transform propagation).

const Support = preload("res://tests/unit/V01/rig_support.gd")


func test_rig_processes_in_the_tree_and_keeps_both_facings_mounted() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var rig: PlayerRig = add_child_autofree(Support.make(class_id, 2.0))
		rig.position = Vector2(200, 300)
		rig.preview_pose(&"run")
		await get_tree().process_frame
		await get_tree().process_frame
		assert_gt(rig.run_weight(), 0.0, "the engine drives _process")
		var weapon: Node2D = rig.find_child("WeaponGear", true, false)
		var hand: Node2D = rig.anchor(&"FrontHand")
		assert_almost_eq(weapon.global_position.distance_to(hand.global_position), 0.0, 0.001, "weapon sits on the hand in global space")
		rig.scale.x = -absf(rig.scale.x)
		assert_almost_eq(weapon.global_position.distance_to(hand.global_position), 0.0, 0.001, "and still does when mirrored")
		assert_lt(hand.global_position.x, rig.global_position.x + 60.0)
		var head: Node2D = rig.anchor(&"HeadAnchor")
		assert_lt(head.global_position.y, rig.global_position.y - 90.0, "the head is above the feet pivot in screen space")
		assert_between(rig.body_height() * 0.72, 90.0, 105.0, "the measured neutral height is unchanged by running in the tree")
