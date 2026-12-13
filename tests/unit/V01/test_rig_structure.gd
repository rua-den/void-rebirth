extends GutTest
## V01 shared rig contract: one scene/script for both classes, stable anchors, neutral height,
## mirrored facing, snapshot-only positioning, reset and leak freedom.

const Support = preload("res://tests/unit/V01/rig_support.gd")
const CLASSES: Array[StringName] = [&"warrior", &"mage"]


func test_both_classes_use_the_same_rig_script_and_node_layout() -> void:
	var warrior: PlayerRig = autofree(Support.make(&"warrior"))
	var mage: PlayerRig = autofree(Support.make(&"mage"))
	assert_eq(warrior.get_script(), mage.get_script(), "one rig script for both classes")
	var warrior_names: Array[String] = []
	var mage_names: Array[String] = []
	for node: Node in warrior.find_children("*", "", true, false):
		warrior_names.append(String(node.name))
	for node: Node in mage.find_children("*", "", true, false):
		mage_names.append(String(node.name))
	assert_gt(warrior_names.size(), 30)
	assert_eq(warrior_names, mage_names, "identical hierarchy; only class_id drives the look")


func test_all_documented_anchors_exist_for_both_classes() -> void:
	for class_id: StringName in CLASSES:
		var rig: PlayerRig = autofree(Support.make(class_id))
		for anchor_name: StringName in RigSpec.ANCHORS:
			var node: Node2D = rig.anchor(anchor_name)
			assert_not_null(node, "%s anchor %s" % [class_id, anchor_name])
			if node != null:
				assert_true(rig.is_ancestor_of(node))
		for gear_name: StringName in RigSpec.GEAR_NODES:
			assert_not_null(rig.find_child(String(gear_name), true, false), "%s gear node %s" % [class_id, gear_name])
		assert_null(rig.anchor(&"NoSuchAnchor"), "unknown anchor lookups are null, not an error")


func test_anchors_stay_mounted_after_100_pose_switches() -> void:
	for class_id: StringName in CLASSES:
		var rig: PlayerRig = autofree(Support.make(class_id))
		var parents: Dictionary = {}
		var offsets: Dictionary = {}
		for anchor_name: StringName in RigSpec.ANCHORS:
			var node: Node2D = rig.anchor(anchor_name)
			parents[anchor_name] = node.get_parent()
			offsets[anchor_name] = node.position
		var names: Array[StringName] = [&"idle", &"run", &"attack", &"dash", &"cast", &"hurt", &"death"]
		for i: int in 100:
			assert_true(rig.preview_pose(names[i % names.size()]))
			Support.frames(rig, 0.05)
		for anchor_name: StringName in RigSpec.ANCHORS:
			var node: Node2D = rig.anchor(anchor_name)
			assert_eq(node.get_parent(), parents[anchor_name], "%s keeps its parent" % anchor_name)
			assert_eq(node.position, offsets[anchor_name], "%s keeps its local mount offset (no drift)" % anchor_name)
			assert_true(is_finite(node.rotation))
		for gear_name: StringName in RigSpec.GEAR_NODES:
			assert_true(rig.is_ancestor_of(rig.find_child(String(gear_name), true, false)), "%s still mounted" % gear_name)
		assert_eq(rig.find_child("WeaponGear", true, false).get_parent(), rig.anchor(&"WeaponAnchor"))
		assert_eq(rig.anchor(&"WeaponAnchor").get_parent(), rig.anchor(&"FrontHand"))
		assert_eq(rig.find_child("HelmetGear", true, false).get_parent(), rig.anchor(&"HeadAnchor"))


func test_neutral_height_is_inside_the_approved_band_at_the_documented_scale() -> void:
	for class_id: StringName in CLASSES:
		var rig: PlayerRig = autofree(Support.make(class_id, 2.0))
		var height: float = rig.neutral_height_px()
		assert_between(height, VoidTokens.PLAYER_VISIBLE_HEIGHT_MIN, VoidTokens.PLAYER_VISIBLE_HEIGHT_MAX, "%s neutral height %.1f" % [class_id, height])
		assert_almost_eq(rig.body_height(), height / RigSpec.REFERENCE_VIEW_SCALE, 0.001)
		assert_gt(rig.visual_height(), rig.body_height() - 0.001, "visual height includes the weapon and is never smaller")


func test_height_measure_is_sensitive_to_the_pose() -> void:
	var rig: PlayerRig = autofree(Support.make(&"warrior", 2.0))
	var standing: float = rig.body_height()
	assert_true(rig.play_death(rig.actor_ref))
	Support.frames(rig, 1.4)
	assert_lt(rig.body_height(), standing * 0.6, "a collapsed rig is clearly shorter, so the 90-105 check is a real measurement")


func test_height_scales_with_display_scale_only() -> void:
	var rig: PlayerRig = autofree(Support.make(&"mage", 1.0))
	var base: float = rig.body_height()
	rig.set_display_scale(2.0)
	assert_almost_eq(rig.body_height(), base * 2.0, 0.001)
	rig.set_display_scale(-5.0)
	assert_gt(rig.display_scale, 0.0, "scale is clamped, never zero or negative")


func test_feet_rest_on_the_projected_snapshot_position() -> void:
	for class_id: StringName in CLASSES:
		var rig: PlayerRig = autofree(Support.make(class_id))
		Support.tick(rig, Vector2(321.5, -88.25))
		assert_eq(rig.position, Vector2(321.5, -88.25), "position mirrors the snapshot exactly")
		assert_almost_eq(rig._feet_bottom_y(), 0.5, 0.6, "soles sit on the ground pivot (within the outline)")


func test_facing_mirrors_the_whole_rig_and_keeps_mount_offsets() -> void:
	var rig: PlayerRig = autofree(Support.make(&"warrior", 2.0))
	Support.tick(rig, Vector2(100, 0))
	Support.tick(rig, Vector2(102.5, 0))
	assert_gt(rig.scale.x, 0.0, "moving right faces right")
	var right_hand: Vector2 = rig.rig_local(rig.anchor(&"FrontHand"))
	var right_world_x: float = rig.position.x + rig.scale.x * right_hand.x
	assert_gt(right_world_x, rig.position.x, "facing right: the weapon hand is ahead of the pivot, on the right")
	Support.tick(rig, Vector2(100, 0))
	assert_lt(rig.scale.x, 0.0, "moving left mirrors the rig")
	assert_almost_eq(absf(rig.scale.x), 2.0, 0.0001, "mirroring never changes the display scale")
	var left_hand: Vector2 = rig.rig_local(rig.anchor(&"FrontHand"))
	var left_world_x: float = rig.position.x + rig.scale.x * left_hand.x
	assert_lt(left_world_x, rig.position.x, "facing left: the weapon hand is ahead of the pivot, on the left")
	assert_almost_eq(rig.position.x - left_world_x, right_world_x - 102.5, 12.0, "the figure is mirrored, not re-posed")
	assert_eq(rig.rig_local(rig.anchor(&"WeaponAnchor")), left_hand, "weapon mount sits exactly on the hand")


func test_vertical_motion_and_jitter_do_not_flip_the_facing() -> void:
	var rig: PlayerRig = autofree(Support.make(&"warrior"))
	Support.tick(rig, Vector2(0, 0))
	Support.tick(rig, Vector2(2.5, 0))
	assert_gt(rig.scale.x, 0.0)
	Support.tick(rig, Vector2(2.49, 2.5))
	Support.tick(rig, Vector2(2.48, 5.0))
	assert_gt(rig.scale.x, 0.0, "vertical travel with tiny x noise keeps the facing")


func test_observe_snapshot_rejects_stale_actor_and_generation() -> void:
	var rig: PlayerRig = autofree(Support.make(&"warrior", 2.0, 3, 7))
	rig.position = Vector2(5, 5)
	var other_id := ActorSnapshot.create(ActorRef.create(3, 8), &"warrior", &"", Vector2(99, 99), 10, 10, 0.0)
	rig.observe_snapshot(other_id, 3, 1)
	assert_eq(rig.position, Vector2(5, 5), "another actor id never moves this rig")
	var own := ActorSnapshot.create(ActorRef.create(3, 7), &"warrior", &"", Vector2(77, 77), 10, 10, 0.0)
	rig.observe_snapshot(own, 2, 1)
	assert_eq(rig.position, Vector2(5, 5), "a snapshot of another generation never moves this rig")
	rig.observe_snapshot(null, 3, 1)
	assert_eq(rig.position, Vector2(5, 5))
	rig.observe_snapshot(own, 3, 1)
	assert_eq(rig.position, Vector2(77, 77))


func test_reconfigure_resets_state_and_rebuilds_without_leaking_nodes() -> void:
	var baseline: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var rig: PlayerRig = Support.make(&"warrior")
	var first_count: int = rig.find_children("*", "", true, false).size()
	rig.play_death(rig.actor_ref)
	Support.frames(rig, 1.2)
	Support.tick(rig, Vector2(30, 30))
	assert_true(rig.is_dead())
	var rebuilt_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for i: int in 5:
		rig.configure(ActorRef.create(2 + i, 1), &"mage" if i % 2 == 0 else &"warrior")
	assert_false(rig.is_dead(), "reconfigure clears the death hold")
	assert_eq(rig.current_pose, PlayerRig.Pose.IDLE)
	assert_eq(rig.stride_phase(), 0.0)
	assert_false(rig.has_pending_action())
	assert_eq(rig.find_children("*", "", true, false).size(), first_count, "same node count after rebuilds")
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), rebuilt_before, "rebuilds free the old joints instead of orphaning them")
	rig.free()
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), baseline, "freeing the rig leaves nothing behind")


func test_legacy_stickman_rig_is_the_same_rig() -> void:
	var rig := StickmanRig.new()
	rig.configure(ActorRef.create(4, 1), &"mage")
	assert_true(rig is PlayerRig)
	assert_eq(StickmanRig.Pose.ATTACK, PlayerRig.Pose.ATTACK)
	assert_not_null(rig.find_child("WeaponGear", true, false))
	assert_true(rig.preview_pose(&"dash"))
	assert_eq(rig.current_pose, StickmanRig.Pose.DASH)
	assert_false(rig.preview_pose(&"moonwalk"), "unknown preview poses are rejected")
	rig.free()
