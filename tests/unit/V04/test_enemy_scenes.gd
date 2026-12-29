extends GutTest
## The enemies exist as real, editable scenes (like the player rig): the node hierarchy is saved in
## the .tscn with every node owned by the scene root, an AnimationPlayer holds keyed clips on the
## joint properties, and EnemyView plays those clips at runtime (an edited key reaches the game).

const Support = preload("res://tests/unit/V04/enemy_test_support.gd")
const SCENES: Dictionary[StringName, String] = {
	&"swarmer": "res://game/presentation/enemies/scenes/swarmer.tscn",
	&"grunt": "res://game/presentation/enemies/scenes/grunt.tscn",
	&"brute": "res://game/presentation/enemies/scenes/brute.tscn",
	&"hollow_warden": "res://game/presentation/enemies/scenes/warden.tscn",
}
const ROOT_NAMES: Dictionary[StringName, String] = {&"swarmer": "Swarmer", &"grunt": "Grunt", &"brute": "Brute", &"hollow_warden": "Warden"}
const COMMON: Array[String] = ["Body", "Pelvis", "Torso", "Head", "BackThigh", "FrontThigh", "BackCalf", "FrontCalf", "BackFoot", "FrontFoot", "AnimationPlayer"]
const SPECIFIC: Dictionary[StringName, Array] = {
	&"swarmer": ["Eye", "FrontWing", "BackWing", "Tail1", "Tail2", "Stinger", "Jaw", "FrontArm", "FrontFore", "BackArm"],
	&"grunt": ["Eye", "Shoulders", "FrontArm", "FrontFore", "BackArm", "BackFore", "Cleaver", "Blade", "Spike0", "Jaw"],
	&"brute": ["Eye", "NearArm", "NearFore", "NearFist", "BackArm", "BackFore", "BackFist", "NearPauldron", "BackPauldron", "Neck", "Belt"],
	&"hollow_warden": ["EyeBack", "EyeFront", "Shoulders", "Cape", "NearArm", "NearFore", "Blade", "BackArm", "BackFore", "Core", "CoreGlow", "Helm", "CrownSpike0", "Aura", "Fire", "Flame0", "Flame10", "EnrageHornL", "EnrageHornR", "BladeFire"],
}
const BASE_CLIPS: Array[StringName] = [&"idle", &"walk", &"attack", &"hurt", &"death"]
const LOOPED: Array[StringName] = [&"idle", &"walk"]

var _saved: Array[Array] = []


func after_each() -> void:
	# Tests below edit keys of the shared clip resources; put every one back.
	for entry: Array in _saved:
		var anim: Animation = entry[0]
		anim.track_set_key_value(entry[1], entry[2], entry[3])
	_saved.clear()


func _instance(profile: StringName) -> EnemyRig:
	var packed: PackedScene = load(SCENES[profile])
	assert_not_null(packed, "%s scene loads" % profile)
	return autofree(packed.instantiate()) as EnemyRig


func _player(rig: EnemyRig) -> AnimationPlayer:
	return rig.get_node("AnimationPlayer") as AnimationPlayer


func _track_of(anim: Animation, node_path: String, prop: String) -> int:
	return anim.find_track(NodePath("%s:%s" % [node_path, prop]), Animation.TYPE_VALUE)


func _edit_key(anim: Animation, track: int, key: int, value: Variant) -> void:
	_saved.append([anim, track, key, anim.track_get_key_value(track, key)])
	anim.track_set_key_value(track, key, value)


func test_every_scene_loads_with_the_rig_script_and_matching_id() -> void:
	for profile: StringName in SCENES:
		var rig: EnemyRig = _instance(profile)
		assert_true(rig is EnemyRig, "%s root carries the EnemyRig script" % profile)
		assert_eq(rig.enemy_id, profile)
		assert_eq(String(rig.name), ROOT_NAMES[profile])
		assert_gt(rig.bar_width, 20.0)
		assert_eq(rig.leg_phases.size(), 2)
		assert_eq(rig.foot_nodes.size(), 2)


func test_scene_holds_the_named_hierarchy_owned_by_the_root() -> void:
	for profile: StringName in SCENES:
		var rig: EnemyRig = _instance(profile)
		var wanted: Array[String] = COMMON.duplicate()
		wanted.append_array(SPECIFIC[profile])
		for node_name: String in wanted:
			var node: Node = rig.find_child(node_name, true, true)
			assert_not_null(node, "%s: %s is saved in the scene" % [profile, node_name])
		for node: Node in rig.find_children("*", "", true, true):
			assert_eq(node.owner, rig, "%s/%s is owned by the scene root so the editor shows and saves it" % [profile, node.name])
		assert_eq(rig.find_child("Torso", true, true).get_parent(), rig.find_child("Pelvis", true, true), "hierarchy: pelvis -> torso")
		assert_eq(rig.find_child("Pelvis", true, true).get_parent(), rig.find_child("Body", true, true), "hierarchy: body -> pelvis")
		assert_gt(rig.find_children("*", "EnemyPart", true, true).size(), 25, "%s is built from many editable parts" % profile)


func test_parts_never_use_z_index_so_overlapping_enemies_still_sort_by_foot_y() -> void:
	for profile: StringName in SCENES:
		var rig: EnemyRig = _instance(profile)
		for part: Node in rig.find_children("*", "EnemyPart", true, true):
			assert_eq((part as EnemyPart).z_index, 0, "%s/%s draws by tree order" % [profile, part.name])


func test_animation_player_has_keyed_editable_clips() -> void:
	for profile: StringName in SCENES:
		var rig: EnemyRig = _instance(profile)
		var player: AnimationPlayer = _player(rig)
		var expected: Array[StringName] = BASE_CLIPS.duplicate()
		if profile == &"hollow_warden":
			expected.append(&"enrage")
		for clip: StringName in expected:
			assert_true(player.has_animation(clip), "%s has clip %s" % [profile, clip])
			var anim: Animation = player.get_animation(clip)
			assert_gt(anim.length, 0.1)
			assert_gt(anim.get_track_count(), 15, "%s/%s keys the joint properties" % [profile, clip])
			var looped: bool = LOOPED.has(clip)
			assert_eq(anim.loop_mode, Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE, "%s/%s loop mode" % [profile, clip])
			for track: int in anim.get_track_count():
				assert_gt(anim.track_get_key_count(track), 1, "%s/%s track %d has keys" % [profile, clip, track])
		if profile != &"hollow_warden":
			assert_false(player.has_animation(&"enrage"), "only the Warden has an enrage clip")


func test_every_track_targets_an_existing_joint_property() -> void:
	for profile: StringName in SCENES:
		var rig: EnemyRig = _instance(profile)
		var anim: Animation = _player(rig).get_animation(&"walk")
		for track: int in anim.get_track_count():
			var path: NodePath = anim.track_get_path(track)
			var node: Node = rig.get_node_or_null(NodePath(path.get_concatenated_names()))
			assert_not_null(node, "%s: %s resolves" % [profile, path])
			if node != null:
				assert_true(String(path.get_concatenated_subnames()) in ["rotation", "position", "scale"], "%s: %s is a joint property" % [profile, path])
		# All clips share the walk clip's tracks so the blend never meets a missing joint.
		for clip: StringName in BASE_CLIPS:
			assert_eq(_player(rig).get_animation(clip).get_track_count(), anim.get_track_count(), "%s/%s track count" % [profile, clip])


func test_enrage_parts_exist_only_on_the_warden_and_are_hidden_until_enraged() -> void:
	for profile: StringName in SCENES:
		var rig: EnemyRig = _instance(profile)
		var only: int = 0
		for part: Node in rig.find_children("*", "EnemyPart", true, true):
			if (part as EnemyPart).enrage_only:
				only += 1
		if profile == &"hollow_warden":
			assert_gt(only, 10, "a plume of flames, a halo and extra horns exist behind/on the figure")
		else:
			assert_eq(only, 0, "%s has no enrage-only art" % profile)


func test_view_instances_the_scene_and_samples_its_clips() -> void:
	for profile: StringName in SCENES:
		var v: EnemyView = Support.view(profile, 1)
		add_child_autofree(v)
		assert_not_null(v.rig(), "%s view owns a rig" % profile)
		assert_eq(v.rig().enemy_id, profile)
		assert_true(v.rig().get_parent() == v)
		assert_eq(EnemyView.SCENES[profile], SCENES[profile])
		assert_almost_eq(v.clip_length(&"attack"), _player(_instance(profile)).get_animation(&"attack").length, 0.0001)
		assert_almost_eq(v.clip_length(&"death"), _player(_instance(profile)).get_animation(&"death").length, 0.0001)


func test_an_edited_idle_key_reaches_the_running_enemy() -> void:
	var rig: EnemyRig = _instance(&"grunt")
	var anim: Animation = _player(rig).get_animation(&"idle")
	var track: int = _track_of(anim, "Body/Pelvis/Torso", "rotation")
	assert_gt(track, -1, "the torso rotation is keyed")
	var v: EnemyView = Support.view(&"grunt", 1)
	add_child_autofree(v)
	v.advance(0.0)
	var torso: Node2D = v.rig().find_child("Torso", true, true)
	var before: float = torso.rotation
	for key: int in anim.track_get_key_count(track):
		_edit_key(anim, track, key, 0.9)
	v.advance(0.1)
	assert_almost_eq(torso.rotation, 0.9, 0.001, "the edited key drives the live joint")
	assert_false(is_equal_approx(before, 0.9))


func test_an_edited_walk_key_reaches_a_walking_enemy() -> void:
	var rig: EnemyRig = _instance(&"brute")
	var anim: Animation = _player(rig).get_animation(&"walk")
	var track: int = _track_of(anim, "Body/Pelvis/Torso", "rotation")
	assert_gt(track, -1)
	for key: int in anim.track_get_key_count(track):
		_edit_key(anim, track, key, -0.6)
	var v: EnemyView = Support.view(&"brute", 1)
	add_child_autofree(v)
	var x: float = 0.0
	var tick: int = 1
	v.observe_snapshot(Support.actor(1, &"brute", Vector2(x, 0)).actor, Support.GEN, tick)
	for i in 30:
		x += 2.0
		tick += 1
		v.observe_snapshot(Support.actor(1, &"brute", Vector2(x, 0)).actor, Support.GEN, tick)
		v.advance(0.03)
	assert_almost_eq((v.rig().find_child("Torso", true, true) as Node2D).rotation, -0.6, 0.02, "walk clip drives the joint while moving")


func test_attack_clip_plays_only_when_the_event_arrives() -> void:
	for profile: StringName in [&"swarmer", &"grunt", &"brute", &"hollow_warden"]:
		var v: EnemyView = Support.view(profile, 1)
		add_child_autofree(v)
		v.advance(0.1)
		var body: Node2D = v.rig().find_child("Body", true, true)
		var idle_x: float = body.position.x
		assert_false(v.is_attacking())
		v.play_attack(ActorRef.create(Support.GEN, 1))
		v.advance(v.clip_length(&"attack") * 0.4)
		assert_gt(body.position.x, idle_x + 1.0, "%s lunges forward during the attack clip" % profile)
		v.advance(v.clip_length(&"attack"))
		assert_false(v.is_attacking())
		assert_almost_eq(body.position.x, idle_x, 0.05, "%s returns to rest" % profile)


func test_hurt_and_death_clips_move_the_body_and_death_ends_lying_down() -> void:
	for profile: StringName in [&"swarmer", &"grunt", &"brute", &"hollow_warden"]:
		var v: EnemyView = Support.view(profile, 1)
		add_child_autofree(v)
		v.advance(0.1)
		var body: Node2D = v.rig().find_child("Body", true, true)
		var ref: ActorRef = ActorRef.create(Support.GEN, 1)
		v.play_hurt(ref)
		v.advance(0.06)
		assert_lt(body.position.x, -0.5, "%s recoils backward" % profile)
		v.advance(1.0)
		v.play_death(ref)
		v.advance(v.clip_length(&"death"))
		assert_lt(body.rotation, -1.0, "%s has fallen over" % profile)


func test_enrage_burst_uses_the_enrage_clip_once_and_turns_the_figure_red() -> void:
	var boss: EnemyView = Support.view(&"hollow_warden", 1)
	add_child_autofree(boss)
	assert_eq(boss.rig().enrage, 0.0)
	var head: Node2D = boss.rig().find_child("Head", true, true)
	var rest_head: Vector2 = head.position
	boss.set_enraged(true)
	boss.advance(0.45)
	assert_true(boss.burst_playing())
	assert_ne(head.position, rest_head, "the roar lifts the head (enrage clip sampled)")
	boss.advance(1.0)
	assert_false(boss.burst_playing())
	assert_eq(boss.rig().enrage, 1.0, "the rig is fully enraged: flames, halo, red eyes and core")
	boss.set_enraged(true)
	assert_false(boss.burst_playing(), "never replays")


func test_actor_tone_and_hue_vary_so_a_pile_of_one_type_stays_separable() -> void:
	var seen: Dictionary = {}
	for id in range(1, 17):
		var v: EnemyView = Support.view(&"grunt", id)
		add_child_autofree(v)
		seen["%.3f/%.3f" % [v.rig().tone, v.rig().hue]] = true
	assert_gt(seen.size(), 8, "sixteen consecutive actors get many distinct looks")


func test_a_clip_with_a_missing_track_falls_back_to_the_idle_pose() -> void:
	var rig: EnemyRig = _instance(&"grunt")
	var player: AnimationPlayer = _player(rig)
	# Work on a private copy of the library: the scene's own resource is shared by every instance.
	var library: AnimationLibrary = player.get_animation_library(&"").duplicate(true)
	player.remove_animation_library(&"")
	player.add_animation_library(&"", library)
	var walk: Animation = library.get_animation(&"walk")
	var torso_track: int = _track_of(walk, "Body/Pelvis/Torso", "rotation")
	walk.remove_track(torso_track)
	var animator: EnemyAnimator = EnemyAnimator.bind(rig)
	animator.apply(0.0, 0.3, 1.0, -1.0, -1.0, -1.0, -1.0)
	var idle_torso: float = (_player(rig).get_animation(&"idle") as Animation).value_track_interpolate(_track_of(_player(rig).get_animation(&"idle"), "Body/Pelvis/Torso", "rotation"), 0.0)
	assert_almost_eq((rig.find_child("Torso", true, true) as Node2D).rotation, idle_torso, 0.0001, "missing walk track leaves the idle value")


func test_clip_blend_priority_death_overrides_attack() -> void:
	var v: EnemyView = Support.view(&"grunt", 1)
	add_child_autofree(v)
	var ref: ActorRef = ActorRef.create(Support.GEN, 1)
	v.play_attack(ref)
	v.advance(0.1)
	v.play_death(ref)
	assert_false(v.is_attacking(), "death cancels the attack")
	v.advance(v.clip_length(&"death"))
	assert_true(v.death_finished())


const SwarmerClarity := preload("res://game/presentation/enemies/rig/swarmer_clarity.gd")


func _paint_state(rig: EnemyRig) -> Array:
	var result := []
	for part: EnemyPart in rig.parts():
		result.append([part.name, part.transform, part.color, part.points, part.width, part.radius])
	return result


func test_swarmer_clarity_is_reversible_during_a_bite_and_preserves_the_rig() -> void:
	var v := Support.view(&"swarmer", 3)
	add_child_autofree(v)
	v.play_attack(ActorRef.create(Support.GEN, 3))
	v.advance(0.15)
	var rig := v.rig()
	var stock := _paint_state(rig)
	var feet := v.foot_positions()
	var hp := v.hp_bar_anchor()
	var wing := rig.find_child("FrontWing") as EnemyPart
	var cold := wing.color
	SwarmerClarity.set_enabled(rig, true)
	var painted := _paint_state(rig)
	assert_ne(wing.color, cold)
	assert_gt(wing.color.get_luminance(), (rig.find_child("BackWing") as EnemyPart).color.get_luminance())
	assert_eq(painted.size(), stock.size())
	for i in stock.size():
		assert_eq(painted[i][1], stock[i][1], "joint %s" % stock[i][0])
	for p: EnemyPart in rig.parts():
		if p.name in [&"FrontWing", &"Fangs", &"Stinger"]:
			assert_false(Geometry2D.triangulate_polygon(p.points).is_empty())
	SwarmerClarity.set_enabled(rig, true)
	assert_eq(_paint_state(rig), painted)
	assert_eq(v.foot_positions(), feet)
	assert_eq(v.hp_bar_anchor(), hp)
	assert_true(v.is_attacking())
	assert_almost_eq(v.clip_length(&"attack"), 0.3, 0.001)
	SwarmerClarity.set_enabled(rig, false)
	SwarmerClarity.set_enabled(rig, false)
	assert_eq(_paint_state(rig), stock)
	assert_true(v.is_attacking())


func test_swarmer_clarity_never_repaints_a_shared_skeleton_variant() -> void:
	for profile: StringName in [&"splitter_child", &"grunt", &"brute"]:
		var v := Support.view(profile, 3)
		add_child_autofree(v)
		var before := _paint_state(v.rig())
		SwarmerClarity.set_enabled(v.rig(), true)
		assert_eq(_paint_state(v.rig()), before, String(profile))
