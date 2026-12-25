extends GutTest

const LiveRig := preload("res://game/presentation/characters/live/live_player_rig.gd")
const Looks := preload("res://game/presentation/characters/gear/v101_w2_weapon_visuals.gd")


func test_dagger_class_uses_the_stab_even_when_an_area_hits_nothing() -> void:
	var rig := _rig(&"dagger")
	assert_false(rig.apply_typed_action_event(_start(&"dagger", ActionDef.WEAPON_ACTIVE)))
	assert_true(rig.apply_typed_action_event(_start(&"dagger", ActionDef.CLASS_ACTIVE)))
	assert_eq(rig.rendered_motion_id(), "dagger_normal")
	assert_lt(rig.facing_direction(), 0.0)
	_advance(rig, 5)
	assert_almost_eq(rig.resolved_action_pose_time(), 0.38, 0.001)
	assert_eq(rig.dagger_contact_index(), -1)
	_advance(rig, 9)
	assert_gt(rig.resolved_action_pose_time(), 0.38)
	_advance(rig, 10)
	assert_eq(rig.rendered_motion_id(), "combat_idle")


func test_slingshot_class_draw_and_recoil_follow_the_cast_clock_without_a_flight() -> void:
	var rig := _rig(&"slingshot")
	assert_false(rig.apply_typed_action_event(_start(&"slingshot", ActionDef.WEAPON_ACTIVE)))
	assert_true(rig.apply_typed_action_event(_start(&"slingshot", ActionDef.CLASS_ACTIVE)))
	assert_eq(rig.rendered_motion_id(), "slingshot_draw")
	assert_lt(rig.facing_direction(), 0.0)
	_advance(rig, 5)
	assert_eq(rig.rendered_motion_id(), "slingshot_recoil")
	await get_tree().process_frame
	_advance(rig, 11)
	assert_eq(rig.rendered_motion_id(), "combat_idle")


func _rig(family: StringName) -> LiveRig:
	var rig := LiveRig.new()
	rig.configure(ActorRef.create(1, 1), &"base")
	rig.set_typed_weapon_family(family)
	rig.apply_equipment({"weapon": {"template_id": String(Looks.trial_template_id(family)),
		"weapon_family": String(family), "slot_id": "weapon"}})
	add_child_autofree(rig)
	_advance(rig, 0)
	return rig


func _advance(rig: LiveRig, tick: int) -> void:
	var actor := ActorSnapshot.create(ActorRef.create(1, 1), &"base", &"char_1", Vector2.ZERO, 100, 100, 0.0)
	rig.observe_snapshot(actor, 1, tick + 1)


func _start(family: StringName, category: StringName) -> Dictionary:
	var row := {
		"type": SimEvent.ACTION_STARTED, "typed": true, "generation": 1, "attempt_id": 1,
		"character_id": &"char_1", "actor_id": 1, "target_id": 2, "tick": 0,
		"action_instance_id": 1, "action_def_id": &"synthetic_class_cast",
		"action_category": category, "delivery_kind": ActionDef.INSTANT, "origin_family_id": family,
		"start_tick": 0, "release_tick": 5, "end_tick": 10, "actor_position": Vector2.ZERO,
		"target_position": Vector2(-40, 0), "actor_position_source": &"resolved_snapshot",
		"target_position_source": &"resolved_snapshot",
	}
	row.make_read_only()
	return row
