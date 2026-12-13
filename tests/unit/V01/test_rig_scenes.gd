extends GutTest
## The rig exists as real, editable scenes: node hierarchy saved in the .tscn with every node
## owned by the scene root, plus an AnimationPlayer with keyed animations. The runtime rig
## instances these scenes, so editor edits take effect in the game.

const SCENES: Dictionary[StringName, String] = {
	&"warrior": "res://game/presentation/characters/rig/warrior_rig.tscn",
	&"mage": "res://game/presentation/characters/rig/mage_rig.tscn",
}
const COMMON_NODES: Array[String] = [
	"Pelvis", "HipAnchor", "Torso", "BodyAnchor", "TrinketAnchor", "NeckAnchor", "HeadAnchor", "Head", "HelmetGear",
	"Mantle", "BodyGear", "TrinketGear", "WeaponAnchor", "WeaponGear", "Fx", "AnimationPlayer",
	"BackShoulderAnchor", "FrontShoulderAnchor", "BackElbowAnchor", "FrontElbowAnchor", "BackHand", "FrontHand",
	"BackThigh", "FrontThigh", "BackKneeAnchor", "FrontKneeAnchor", "BackCalf", "FrontCalf",
	"BackAnkleAnchor", "FrontAnkleAnchor", "BackFoot", "FrontFoot",
	"BackUpperArm", "FrontUpperArm", "BackForearm", "FrontForearm",
	"BackShoulderGear", "FrontShoulderGear", "BackArmGear", "FrontArmGear", "BackLegGear", "FrontLegGear",
]


func _load(class_id: StringName) -> Node2D:
	var packed: PackedScene = load(SCENES[class_id])
	assert_not_null(packed, "%s scene loads" % class_id)
	return autofree(packed.instantiate())


func test_both_scenes_load_headless_with_the_player_rig_script() -> void:
	for class_id: StringName in SCENES:
		var root: Node2D = _load(class_id)
		assert_true(root is PlayerRig, "%s root carries the rig script" % class_id)
		assert_eq((root as PlayerRig).class_id, class_id)
		assert_eq(root.name, &"MageRig" if class_id == &"mage" else &"WarriorRig")


func test_scene_holds_the_full_named_hierarchy_owned_by_the_root() -> void:
	for class_id: StringName in SCENES:
		var root: Node2D = _load(class_id)
		for node_name: String in COMMON_NODES:
			var node: Node = root.find_child(node_name, true, true)
			assert_not_null(node, "%s: %s is saved in the scene (owned by the root)" % [class_id, node_name])
			if node != null:
				assert_eq(node.owner, root)
		for node: Node in root.find_children("*", "", true, true):
			assert_eq(node.owner, root, "%s is owned by the scene root so the editor shows and saves it" % node.name)
		assert_eq(root.find_child("Torso", true, true).get_parent(), root.find_child("Pelvis", true, true), "hierarchy: pelvis -> torso")
		assert_eq(root.find_child("WeaponAnchor", true, true).get_parent(), root.find_child("FrontHand", true, true))
		assert_true(root.find_child("WeaponGear", true, true) is RigWeaponGlyph)
		assert_true(root.find_child("BodyGear", true, true) is RigArmorGlyph)
		assert_gt(root.find_children("*", "", true, true).size(), 45)


func test_animation_player_has_keyed_editable_animations() -> void:
	for class_id: StringName in SCENES:
		var root: Node2D = _load(class_id)
		var player: AnimationPlayer = root.find_child("AnimationPlayer", true, true)
		assert_not_null(player)
		var expected: Array[StringName] = [&"idle", &"run", &"hurt", &"death", &"dash", &"cast" if class_id == &"mage" else &"attack"]
		for clip: StringName in expected:
			assert_true(player.has_animation(clip), "%s has animation %s" % [class_id, clip])
			var anim: Animation = player.get_animation(clip)
			assert_gt(anim.length, 0.2)
			assert_eq(anim.get_track_count(), 16, "%s/%s keys every animated joint property" % [class_id, clip])
			for track: int in anim.get_track_count():
				assert_gt(anim.track_get_key_count(track), 5, "%s/%s track %d has keyframes" % [class_id, clip, track])
				assert_not_null(root.get_node_or_null(NodePath(String(anim.track_get_path(track)).get_slice(":", 0))), "track path resolves to a node: %s" % anim.track_get_path(track))
		assert_eq(player.get_animation(&"run").loop_mode, Animation.LOOP_LINEAR, "run is an authored looping cycle")
		assert_eq(player.get_animation(&"idle").loop_mode, Animation.LOOP_LINEAR)
		assert_eq(player.get_animation(&"death").loop_mode, Animation.LOOP_NONE)
		assert_false(player.has_animation(&"cast" if class_id == &"warrior" else &"attack"), "class-specific action clip only")


func test_run_animation_scrubs_through_a_full_stride_in_the_editor_player() -> void:
	var root: Node2D = _load(&"warrior")
	add_child_autofree(root)
	var player: AnimationPlayer = root.find_child("AnimationPlayer", true, true)
	var ankle: Node2D = root.find_child("FrontAnkleAnchor", true, true)
	var lifts: Array[float] = []
	for i: int in 12:
		player.play(&"run")
		player.seek(0.75 * float(i) / 12.0, true)
		player.pause()
		lifts.append(root.to_local(ankle.global_position).y)
	assert_gt(lifts.max() - lifts.min(), 8.0, "scrubbing the run animation visibly lifts the foot")


func test_the_runtime_rig_uses_the_scene_animations_so_edits_take_effect() -> void:
	var packed: PackedScene = load(SCENES[&"warrior"])
	var probe: Node = packed.instantiate()
	var anim: Animation = (probe.find_child("AnimationPlayer", true, true) as AnimationPlayer).get_animation(&"idle")
	var track: int = anim.find_track(NodePath("Pelvis:position"), Animation.TYPE_VALUE)
	assert_gte(track, 0)
	var original: Vector2 = anim.track_get_key_value(track, 0)
	var before: PlayerRig = autofree(PlayerRig.new())
	before.configure(ActorRef.create(1, 1), &"warrior")
	assert_almost_eq(before._pelvis.position.y, original.y, 0.001, "runtime pose comes from the scene animation")
	anim.track_set_key_value(track, 0, original + Vector2(0, -3.0))
	var after: PlayerRig = autofree(PlayerRig.new())
	after.configure(ActorRef.create(1, 1), &"warrior")
	anim.track_set_key_value(track, 0, original)
	probe.free()
	assert_almost_eq(after._pelvis.position.y, original.y - 3.0, 0.001, "an edited key shows up in the game rig")


func test_a_scene_missing_a_clip_falls_back_to_the_rest_pose_without_crashing() -> void:
	var rig: PlayerRig = autofree(PlayerRig.new())
	rig.configure(ActorRef.create(1, 1), &"mage")
	rig._clips.erase(&"hurt")
	assert_true(rig.play_hurt(rig.actor_ref))
	Support_frames(rig, 0.5)
	assert_true(rig._pelvis.position.is_finite())


func Support_frames(rig: PlayerRig, seconds: float) -> void:
	for i: int in roundi(seconds * 60.0):
		rig._process(1.0 / 60.0)
