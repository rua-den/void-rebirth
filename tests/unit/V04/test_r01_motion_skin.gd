extends GutTest
const Motion := preload("res://game/presentation/review/r01/r01_motion.gd")
const Support := preload("res://tests/unit/V04/enemy_test_support.gd")


func _actor(id: StringName, mode: Motion.Mode = Motion.Mode.MOTION) -> EnemyView:
	var view := EnemyView.new()
	view.configure(ActorRef.create(Support.GEN, 1), id, mode)
	add_child_autofree(view)
	view.set_process(false)
	return view


func test_all_eight_actual_views_use_the_stock_clip_names_and_durations() -> void:
	for id in Motion.IDS:
		var v=_actor(id)
		var art=v.get_node_or_null("R01Art") as AnimatedSprite2D
		assert_not_null(art, String(id))
		if art==null: continue
		assert_false(v.rig().visible)
		assert_true(v.feedback_height()>=Motion.LIVING_HEAD_TOP[id])
		assert_false(art.is_playing())
		var a=Motion.create(id)
		assert_eq((a.sprite_frames.get_frame_texture(&"idle",0) as AtlasTexture).atlas.get_rid(),(art.sprite_frames.get_frame_texture(&"idle",0) as AtlasTexture).atlas.get_rid())
		a.free()
		for clip in EnemyAnimator.CLIPS:
			assert_eq(art.sprite_frames.has_animation(clip),v.clip_length(clip)>0.0, str(id)+" "+str(clip))
			if art.sprite_frames.has_animation(clip):
				assert_almost_eq(float(art.sprite_frames.get_frame_count(clip))/art.sprite_frames.get_animation_speed(clip),v.clip_length(clip),0.0001)
		assert_eq(art.scale.x,1.0)
		var pivot=art.offset
		v.facing=-1.0
		v.advance(0.0)
		assert_eq(art.scale.x,-1.0)
		assert_eq(art.offset,pivot)

func test_two_polished_idle_cycles_sample_four_registered_poses_at_original_period() -> void:
	# The additional pose must be sampled during both halves of a normal
	# presentation cycle, not simply present in an unused texture cell.
	for spec: Array in [[&"grunt", 256, Vector2(0, 768)], [&"quarry_colossus", 512, Vector2(512, 1536)]]:
		var id: StringName = spec[0]
		var width: int = spec[1]
		var mid: Vector2 = spec[2]
		var view := _actor(id)
		var art := view.get_node("R01Art") as AnimatedSprite2D
		var original_pivot := art.offset
		var original_position := view.position
		assert_almost_eq(view.clip_length(&"idle"), 2.4, 0.0001)
		assert_eq(art.sprite_frames.get_frame_count(&"idle"), 4, String(id))
		var wanted := [Vector2.ZERO, mid, Vector2(width, 0), mid, Vector2.ZERO]
		var previous_time := 0.0
		for i: int in wanted.size():
			var time: float = [0.0, 0.61, 1.21, 1.81, 2.41][i]
			view.facing = -1.0 if i >= 2 else 1.0
			view.advance(time - previous_time)
			previous_time = time
			assert_eq(art.animation, &"idle", String(id))
			var frame_texture := art.sprite_frames.get_frame_texture(art.animation, art.frame) as AtlasTexture
			assert_not_null(frame_texture)
			if frame_texture == null:
				continue
			assert_eq(frame_texture.region, Rect2(wanted[i], Vector2(width, width)), "%s t=%.2f" % [id, time])
			assert_eq(art.offset, original_pivot)
			assert_eq(art.scale.x, view.facing)
			assert_eq(view.position, original_position)
			assert_false(art.is_playing(), "phase must be driven by presentation clock")


func test_grunt_cleaver_uses_midpoint_grip_in_both_facings_and_returns_to_old_grips() -> void:
	var view := _actor(&"grunt")
	var art := view.get_node("R01Art") as AnimatedSprite2D
	var prop := art.get_child(0) as Sprite2D
	var wanted := [Vector2(12.834, -21.459), Vector2(17.5, -29.5), Vector2(19.947, -34.306),
		Vector2(17.5, -29.5), Vector2(12.834, -21.459)]
	var previous_time := 0.0
	for i: int in wanted.size():
		var time: float = [0.0, 0.61, 1.21, 1.81, 2.41][i]
		view.facing = -1.0 if i >= 2 else 1.0
		view.advance(time - previous_time)
		previous_time = time
		assert_almost_eq(prop.position, wanted[i], Vector2(0.001, 0.001))
		assert_eq(prop.rotation_degrees, 0.0)
		assert_true(prop.show_behind_parent)
		assert_almost_eq(prop.scale, Vector2.ONE * 0.15833333333333333, Vector2(0.0001, 0.0001))


func test_other_idle_sets_still_hold_two_keys_and_colossus_retains_windup_cell() -> void:
	for id: StringName in [&"swarmer", &"brute", &"spitter", &"shieldbearer", &"hollow_warden", &"mire_matron"]:
		var view := _actor(id)
		var art := view.get_node("R01Art") as AnimatedSprite2D
		assert_eq(art.sprite_frames.get_frame_count(&"idle"), 2, String(id))
		view.advance(view.clip_length(&"idle") * 0.3)
		assert_eq(art.frame, 0)
		view.advance(view.clip_length(&"idle") * 0.3)
		assert_eq(art.frame, 1)
	var boss := _actor(&"quarry_colossus")
	var art := boss.get_node("R01Art") as AnimatedSprite2D
	assert_true(boss.play_windup(0.6))
	boss.advance(0.2)
	assert_eq(art.animation, &"windup")
	var frame_texture := art.sprite_frames.get_frame_texture(art.animation, art.frame) as AtlasTexture
	assert_eq(frame_texture.region, Rect2(0, 1536, 512, 512), "index 12 remains the windup, not the new idle")
	boss.release_windup()
	boss.advance(0.0)
	assert_eq([art.animation, art.frame], [&"attack", 1])


func test_polished_idle_validation_rejects_wrong_cell_or_missing_midpoint() -> void:
	for id: StringName in [&"grunt", &"quarry_colossus"]:
		var folder := Motion.ROOT.path_join(String(id))
		# Validate the authored scene before runtime attaches its optional prop.
		var scene := load(folder.path_join("candidate.tscn")) as PackedScene
		var sprite := scene.instantiate() as AnimatedSprite2D
		assert_not_null(sprite)
		if sprite == null:
			continue
		var valid_frames := sprite.sprite_frames
		assert_eq(Motion._validate(id, folder, sprite), "")
		sprite.sprite_frames = valid_frames.duplicate()
		# Replacing the mid key by the old A key must be rejected even if it
		# resolves to a valid rectangle on the correct page.
		var frames := sprite.sprite_frames
		frames.set_frame(&"idle", 1, frames.get_frame_texture(&"idle", 0))
		assert_ne(Motion._validate(id, folder, sprite), "")
		sprite.sprite_frames = valid_frames.duplicate()
		sprite.sprite_frames.remove_frame(&"idle", 1)
		assert_ne(Motion._validate(id, folder, sprite), "")
		sprite.free()


func test_grunt_load_contact_and_settle_are_driven_by_projection_not_a_sprite_clock() -> void:
	var layer := EnemyLayer.new(Motion.Mode.MOTION)
	add_child_autofree(layer)
	layer.set_process(false)
	layer.render(Support.snapshot([Support.actor(1,&"grunt",Vector2(100,100)),Support.player()]))
	var v=layer.view_for(ActorRef.create(Support.GEN,1))
	v.set_process(false)
	var art=v.get_node("R01Art") as AnimatedSprite2D
	var action={"type":SimEvent.ACTION_STARTED,"generation":Support.GEN,"actor_id":1,"start_tick":10,"release_tick":16}
	layer.apply_action_row(action)
	assert_false(v.is_winding_up(),"stock rig still has no windup clip")
	v.advance(0.01)
	assert_eq([art.animation,art.frame],[&"attack",0])
	var prop=art.get_child(0) as Sprite2D
	assert_true(prop.show_behind_parent)
	assert_eq(prop.z_index,0)
	var load_grip=prop.position
	layer.apply_events(Support.rows([Support.hit_row(1,99)]))
	v.advance(0.0)
	assert_eq([art.animation,art.frame],[&"attack",1])
	assert_ne(prop.position,load_grip)
	assert_true(v.is_attacking())
	v.advance(v.clip_length(&"attack")*0.57)
	assert_eq(art.frame,2)
	v.advance(v.clip_length(&"attack")*0.44)
	assert_false(v.is_attacking())
	assert_ne(art.animation,&"attack")
	layer.apply_action_row(action)
	v.advance(.01)
	layer.apply_action_row({"type":SimEvent.ACTION_CANCELLED,"generation":Support.GEN,"actor_id":1})
	v.advance(0.0)
	assert_ne(art.animation,&"attack")
	assert_eq(v.position,Vector2(100,100))

func test_windup_release_and_held_death_reuse_original_clock() -> void:
	for id in [&"spitter",&"shieldbearer",&"mire_matron",&"quarry_colossus"]:
		var v=_actor(id)
		var art=v.get_node("R01Art") as AnimatedSprite2D
		assert_true(v.play_windup(0.6))
		v.advance(.2)
		assert_eq([art.animation,art.frame],[&"windup",1])
		v.release_windup()
		v.advance(0.0)
		assert_eq([art.animation,art.frame],[&"attack",1])
		assert_true(v.play_death(v.actor_ref,true))
		v.advance(1.0)
		assert_eq(art.animation,&"attack","deferred contact must preserve last body")
		assert_false(v.death_finished())
		v.release_death_contact()
		v.advance(v.clip_length(&"death")*.60)
		assert_eq([art.animation,art.frame],[&"death",2])
		assert_false(v.death_finished())
		v.advance(v.clip_length(&"death"))
		assert_true(v.death_finished())

func test_distance_drives_walk_and_enrage_is_a_distinct_key() -> void:
	var v=_actor(&"hollow_warden")
	var art=v.get_node("R01Art") as AnimatedSprite2D
	assert_true(v.observe_snapshot(Support.actor(1,&"hollow_warden",Vector2.ZERO).actor,Support.GEN,1))
	var phases={}
	for i in 5:
		assert_true(v.observe_snapshot(Support.actor(1,&"hollow_warden",Vector2(v.rig().cycle_length*.25*(i+1),0)).actor,Support.GEN,i+2))
		v.advance(.04)
		assert_eq(art.animation,&"walk")
		phases[art.frame]=true
	assert_eq(phases.size(),4)
	v.set_enraged(true)
	v.advance(.2)
	assert_eq([art.animation,art.frame],[&"enrage",1])
	v.advance(1.0)
	assert_ne(art.animation,&"enrage")

func test_flag_precedence_and_exact_id_selection() -> void:
	assert_eq(Motion.mode_for([]), Motion.Mode.STOCK)
	assert_eq(Motion.mode_for(["--r01-actor-art"]), Motion.Mode.STILL)
	assert_eq(Motion.mode_for(["--r01-enemy-motion"]), Motion.Mode.MOTION)
	assert_eq(Motion.mode_for(["--r01-enemy-motion", "--r01-actor-art"]), Motion.Mode.MOTION)
	assert_eq(Motion.mode_for(["--r01-enemy-motion", "--r01-actor-art", "--stock-actor-art"]), Motion.Mode.STOCK)
	var unknown := _actor(&"r01_unknown")
	assert_null(unknown.get_node_or_null("R01Art"))
	assert_true(unknown.rig().visible)
	var aliased := _actor(&"gearwright")
	assert_null(aliased.get_node_or_null("R01Art"))
	assert_true(aliased.rig().visible)
	var stock := _actor(&"grunt", Motion.Mode.STOCK)
	assert_null(stock.get_node_or_null("R01Art"))
	assert_true(stock.rig().visible)
	var still := _actor(&"grunt", Motion.Mode.STILL)
	assert_true(still.get_node_or_null("R01Art") is Sprite2D)
	assert_false(still.rig().visible)


func test_rebind_detaches_old_body_props_and_pose_clocks() -> void:
	var view := _actor(&"shieldbearer")
	var old := view.get_node("R01Art") as AnimatedSprite2D
	assert_eq(old.get_child_count(), 2)
	var old_rig := view.rig()
	assert_true(view.play_windup(0.25))
	view.advance(0.05)
	assert_true(view.play_death(view.actor_ref, true))
	view.configure(ActorRef.create(Support.GEN, 2), &"grunt", Motion.Mode.MOTION)
	assert_null(old.get_parent(), "all old props leave with the old body")
	assert_null(old_rig.get_parent(), "old rig leaves immediately")
	var current := view.get_node("R01Art") as AnimatedSprite2D
	assert_eq(current.get_child_count(), 1)
	assert_ne(current, old)
	assert_false(view.death_waiting_for_contact())
	assert_false(view.is_winding_up())
	assert_eq(view.clock_time(), 0.0)
	assert_eq(current.animation, &"idle")
	assert_eq(view.feedback_height(), Motion.LIVING_HEAD_TOP[&"grunt"])
	view.configure(ActorRef.create(Support.GEN, 3), &"grunt", Motion.Mode.STOCK)
	assert_null(view.get_node_or_null("R01Art"))
	assert_true(view.rig().visible)
	await get_tree().process_frame
	assert_false(is_instance_valid(old))
	assert_false(is_instance_valid(old_rig))
	assert_false(is_instance_valid(current))


func test_hurt_mask_does_not_replay_contact() -> void:
	var view := _actor(&"brute")
	var art := view.get_node("R01Art") as AnimatedSprite2D
	view.play_attack(view.actor_ref)
	view.advance(0.01)
	assert_eq([art.animation, art.frame], [&"attack", 1])
	view.play_hurt(view.actor_ref)
	view.advance(0.01)
	assert_eq([art.animation, art.frame], [&"hurt", 1])
	view.advance(0.26)
	assert_eq([art.animation, art.frame], [&"attack", 2])
	view.play_hurt(view.actor_ref)
	view.advance(0.01)
	view.play_attack(view.actor_ref)
	view.advance(0.26)
	assert_eq([art.animation, art.frame], [&"attack", 2])
	view.play_attack(view.actor_ref)
	view.advance(0.0)
	assert_eq([art.animation, art.frame], [&"attack", 1])


func test_candidate_validation_rejects_missing_clips_or_mismatched_grips() -> void:
	var sprite := Motion.create(&"grunt")
	if sprite == null:
		fail_test("expected the authored grunt candidate")
		return
	var folder := Motion.ROOT.path_join("grunt")
	var clips := {}
	for clip: String in sprite.sprite_frames.get_animation_names():
		clips[clip] = ["idle_a", "idle_mid", "idle_b", "idle_mid"] if clip == "idle" else Motion._expected_keys(clip)
	var gear: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("gear.json")))
	assert_false(Motion._validated_gear(&"grunt", gear, clips).is_empty())
	var bad := gear.duplicate(true)
	bad["clip_to_keys"]["walk"][0] = "wrong_key"
	assert_true(Motion._validated_gear(&"grunt", bad, clips).is_empty())
	bad = gear.duplicate(true)
	bad["props"]["grunt-cleaver"]["frames"].erase("idle_mid")
	assert_true(Motion._validated_gear(&"grunt", bad, clips).is_empty())
	bad = gear.duplicate(true)
	bad["props"]["grunt-cleaver"]["frames"].erase("walk_a")
	assert_true(Motion._validated_gear(&"grunt", bad, clips).is_empty())
	bad = gear.duplicate(true)
	bad["props"]["grunt-cleaver"]["sprite"] = "../equipment/invalid.png"
	assert_true(Motion._validated_gear(&"grunt", bad, clips).is_empty())
	assert_true(Motion._validated_gear(&"grunt", null, clips).is_empty())
	sprite.sprite_frames = sprite.sprite_frames.duplicate()
	sprite.sprite_frames.remove_animation(&"attack")
	assert_ne(Motion._validate(&"grunt", folder, sprite), "")
	sprite.free()


func test_live_motion_preference_preserves_actor_and_rig() -> void:
	var layer := EnemyLayer.new()
	add_child_autofree(layer)
	layer.render(Support.snapshot([Support.actor(1, &"grunt", Vector2(100, 100)), Support.player()]))
	var ref := ActorRef.create(Support.GEN, 1)
	var view := layer.view_for(ref)
	var rig := view.rig()
	var pos := view.position
	for enabled in [true, false, true]:
		layer.set_enemy_motion(enabled)
		assert_eq(layer.view_for(ref), view)
		assert_eq(view.rig(), rig)
		assert_eq(view.position, pos)
		assert_eq(rig.visible, not enabled)
		assert_eq(view.has_node("R01Art"), enabled)


func test_clarity_toggle_keeps_pose_and_separates_exact_profiles() -> void:
	var layer := EnemyLayer.new()
	add_child_autofree(layer)
	layer.render(Support.snapshot([Support.actor(1, &"grunt", Vector2(100, 100)),
		Support.actor(2, &"swarmer", Vector2(180, 100)),
		Support.actor(3, &"brute", Vector2(240, 100)),
		Support.actor(4, &"spitter", Vector2(300, 100)),
		Support.actor(5, &"splitter_child", Vector2(360, 100)),
		Support.actor(6, &"charger", Vector2(420, 100)),
		Support.actor(7, &"shieldbearer", Vector2(480,100)),
		Support.actor(8, &"hollow_warden", Vector2(540,100)),
		Support.actor(9, &"mire_matron", Vector2(600,100)),
		Support.actor(10, &"quarry_colossus", Vector2(660,100)),
		Support.actor(11, &"weeping_stag", Vector2(720,100)), Support.player()]))
	var grunt := layer.view_for(ActorRef.create(Support.GEN, 1))
	var swarmer := layer.view_for(ActorRef.create(Support.GEN, 2))
	var brute := layer.view_for(ActorRef.create(Support.GEN, 3))
	var spitter := layer.view_for(ActorRef.create(Support.GEN, 4))
	var child := layer.view_for(ActorRef.create(Support.GEN, 5))
	var charger := layer.view_for(ActorRef.create(Support.GEN, 6))
	var shield := layer.view_for(ActorRef.create(Support.GEN, 7))
	var warden := layer.view_for(ActorRef.create(Support.GEN, 8))
	var matron := layer.view_for(ActorRef.create(Support.GEN, 9))
	var colossus := layer.view_for(ActorRef.create(Support.GEN, 10))
	var stag := layer.view_for(ActorRef.create(Support.GEN, 11))
	var spitter_gland := spitter.rig().find_child("Gland", true, false) as EnemyPart
	var shield_slab := shield.rig().find_child("Slab", true, false) as EnemyPart
	var warden_blade := warden.rig().find_child("Steel", true, false) as EnemyPart
	var matron_jaw := matron.rig().find_child("JawBone", true, false) as EnemyPart
	var stag_blade := stag.rig().find_child("Steel", true, false) as EnemyPart
	var swarmer_claw := swarmer.rig().find_child("FrontClaw", true, false) as EnemyPart
	var brute_fist := brute.rig().find_child("NearFist", true, false) as EnemyPart
	var charger_fist := charger.rig().find_child("NearFist", true, false) as EnemyPart
	var splitter_claw := child.rig().find_child("FrontClaw", true, false) as EnemyPart
	var rig := grunt.rig()
	var anchor := grunt.hp_bar_anchor()
	assert_true(grunt.play_attack(grunt.actor_ref))
	grunt.advance(0.08)
	var feet := grunt.foot_positions()
	for enabled: bool in [true, false, true, false]:
		layer.set_enemy_motion(false, enabled)
		assert_eq(grunt.rig(), rig)
		assert_eq(rig.visible, not enabled)
		assert_eq(grunt.has_node("GruntClarity"), enabled)
		assert_eq(swarmer_claw.has_part_atlas(), enabled)
		assert_true(brute.rig().visible)
		assert_false(brute.has_node("GruntClarity"))
		assert_eq(brute_fist.has_part_atlas(), enabled)
		assert_eq(charger_fist.has_part_atlas(), enabled)
		assert_eq(splitter_claw.has_part_atlas(), enabled)
		assert_false(charger.rig().has_meta(&"_brute_original_paint"))
		assert_false(spitter.rig().has_meta(&"_brute_original_paint"))
		assert_eq(spitter_gland.has_part_atlas(), enabled)
		assert_eq(shield_slab.has_part_atlas(), enabled)
		assert_true(shield.is_guarded_kind())
		assert_eq(warden_blade.has_part_atlas(), enabled)
		assert_eq(matron_jaw.has_part_atlas(), enabled)
		assert_eq((colossus.rig().find_child("NearFist", true, false) as EnemyPart).has_part_atlas(), enabled)
		assert_eq(stag_blade.has_part_atlas(), enabled)
		assert_false(stag.rig().has_meta(&"_roster_original_paint"))
		assert_false(charger.rig().has_meta(&"_roster_original_paint"))
		assert_eq(grunt.hp_bar_anchor(), anchor)
		assert_eq(grunt.foot_positions(), feet)
		assert_true(grunt.is_attacking())
	layer.set_enemy_motion(true, true)
	assert_true(grunt.has_node("GruntClarity"))
	assert_false(grunt.has_node("R01Art"))
	assert_false(brute.has_node("R01Art"))
	assert_true(brute.rig().visible)
	assert_true(brute_fist.has_part_atlas())
	assert_false(spitter.has_node("R01Art"))
	assert_true(spitter_gland.has_part_atlas())
	assert_false(shield.has_node("R01Art"))
	assert_true(shield_slab.has_part_atlas())
	assert_false(warden.has_node("R01Art"))
	assert_false(matron.has_node("R01Art"))
	assert_false(colossus.has_node("R01Art"))
	assert_true(warden_blade.has_part_atlas())
	assert_true(matron_jaw.has_part_atlas())
	assert_true((colossus.rig().find_child("NearFist", true, false) as EnemyPart).has_part_atlas())
	assert_false(stag.has_node("R01Art"), "exact Stag remains on the native host")
	assert_true(stag_blade.has_part_atlas())
	assert_true(splitter_claw.has_part_atlas())
	assert_false(charger.rig().has_meta(&"_brute_original_paint"))
	layer.set_enemy_motion(true, false)
	assert_true(grunt.has_node("R01Art"))
	assert_false(grunt.has_node("GruntClarity"))
	assert_false(swarmer_claw.has_part_atlas())
	assert_true(brute.has_node("R01Art"))
	assert_false(brute.rig().visible)
	assert_false(brute_fist.has_part_atlas())
	assert_true(spitter.has_node("R01Art"))
	assert_true(shield.has_node("R01Art"))
	assert_false(spitter_gland.has_part_atlas())
	assert_false(shield_slab.has_part_atlas())
	assert_true(warden.has_node("R01Art"))
	assert_true(matron.has_node("R01Art"))
	assert_true(colossus.has_node("R01Art"))
	assert_false(warden_blade.has_part_atlas())
	assert_false(matron_jaw.has_part_atlas())
	assert_false((colossus.rig().find_child("NearFist", true, false) as EnemyPart).has_part_atlas())
	assert_false(stag_blade.has_part_atlas())
	assert_false(splitter_claw.has_part_atlas())
	assert_false(charger.rig().has_meta(&"_brute_original_paint"))


# --- V101-D106 to D110: the two forms ---------------------------------------------------------
const ORDINARY: Array[StringName] = [&"grunt", &"swarmer", &"brute", &"spitter", &"shieldbearer"]


func _two_forms(wave: int) -> EnemyLayer:
	var layer := EnemyLayer.new()
	add_child_autofree(layer)
	layer.set_process(false)
	layer.use_two_forms()
	layer.set_stage_wave(wave)
	return layer


func _rendered(layer: EnemyLayer, id: int) -> EnemyView:
	var view := layer.view_for(ActorRef.create(Support.GEN, id))
	view.set_process(false)
	return view


func _roster(ids: Array[StringName], hp: int = 100) -> Array[CombatantSnapshot]:
	var actors: Array[CombatantSnapshot] = []
	for i in ids.size():
		actors.append(Support.actor(i + 1, ids[i], Vector2(i * 200, 100), hp))
	return actors


func _assert_painted(view: EnemyView) -> void:
	var label := String(view.profile_id)
	assert_null(view.get_node_or_null("R01Art"), label)
	assert_true(view.has_node("GruntClarity") or view.rig().parts().any(func(part: EnemyPart) -> bool:
		return part.has_part_atlas()), "%s is painted, not stock" % label)


func _assert_r01(view: EnemyView) -> void:
	var label := String(view.profile_id)
	assert_not_null(view.get_node_or_null("R01Art") as AnimatedSprite2D, label)
	assert_false(view.rig().visible, label)
	assert_false(view.has_node("GruntClarity"), label)


func test_ordinary_enemies_are_painted_up_to_wave_10_and_animated_from_wave_11() -> void:
	# Farm plays wave 15 or 20; Rift has no stage wave.
	for wave: int in [0, 1, 10, 11, 15, 20]:
		var layer := _two_forms(wave)
		layer.render(Support.snapshot(_roster(ORDINARY)))
		for i in ORDINARY.size():
			if wave >= 11:
				_assert_r01(_rendered(layer, i + 1))
			else:
				_assert_painted(_rendered(layer, i + 1))


func test_enemies_without_a_set_stay_painted_on_late_waves() -> void:
	var layer := _two_forms(20)
	layer.render(Support.snapshot(_roster([&"splitter_child", &"charger", &"ember_khan"])))
	for i in 3:
		_assert_painted(_rendered(layer, i + 1))


func test_a_living_ordinary_enemy_keeps_the_look_it_spawned_with() -> void:
	var layer := _two_forms(10)
	var actors := _roster([&"grunt"])
	layer.render(Support.snapshot(actors))
	var painted := _rendered(layer, 1)
	layer.set_stage_wave(11)
	actors.append(Support.actor(2, &"grunt", Vector2(200, 100), 100))
	layer.render(Support.snapshot(actors, 2))
	var animated := _rendered(layer, 2)
	_assert_painted(painted)
	_assert_r01(animated)
	# Neither half HP nor a later wave number changes either of them.
	layer.set_stage_wave(1)
	actors[0] = Support.actor(1, &"grunt", Vector2(100, 100), 10)
	actors[1] = Support.actor(2, &"grunt", Vector2(200, 100), 10)
	layer.render(Support.snapshot(actors, 3))
	_assert_painted(painted)
	_assert_r01(animated)
	# An elite and a summoned add follow the same wave rule.
	var elite := Support.actor(3, &"brute", Vector2(300, 100))
	elite.elite_affix = &"armored"
	actors.append(elite)
	layer.set_stage_wave(11)
	layer.render(Support.snapshot(actors, 4))
	_assert_r01(_rendered(layer, 3))


func test_each_boss_changes_form_once_at_half_hp_on_any_wave() -> void:
	for id: StringName in EnemyLayer.TWO_FORM_BOSSES:
		for wave: int in [0, 30]:
			var layer := _two_forms(wave)
			layer.render(Support.snapshot(_roster([id], 100)))
			var view := _rendered(layer, 1)
			_assert_painted(view)
			layer.render(Support.snapshot(_roster([id], 51), 2))
			_assert_painted(view)
			assert_false(view.burst_playing(), String(id))
			layer.render(Support.snapshot(_roster([id], 50), 3))
			_assert_r01(view)
			assert_true(view.burst_playing(), String(id))
			view.advance(1.0)
			assert_false(view.burst_playing(), String(id))
			var art := view.get_node("R01Art")
			for step: Array in [[20, 4], [80, 5], [40, 6]]:
				layer.render(Support.snapshot(_roster([id], step[0]), step[1]))
				assert_eq(view.get_node("R01Art"), art, "one change only: " + String(id))
				assert_false(view.burst_playing(), "one burst only: " + String(id))
			# A retry is a new generation: the boss starts painted again.
			var retry: Array[CombatantSnapshot] = [Support.actor(1, id, Vector2(0, 100), 100, 100, Support.GEN + 1)]
			layer.render(Support.snapshot(retry, 1, Support.GEN + 1))
			_assert_painted(layer.view_for(ActorRef.create(Support.GEN + 1, 1)))


func test_a_boss_first_shown_below_half_hp_is_animated_without_a_burst() -> void:
	for id: StringName in EnemyLayer.TWO_FORM_BOSSES:
		var layer := _two_forms(30)
		layer.render(Support.snapshot(_roster([id], 30)))
		var view := _rendered(layer, 1)
		_assert_r01(view)
		assert_false(view.burst_playing(), String(id))


func test_the_warden_enrage_and_form_change_share_one_burst() -> void:
	var layer := _two_forms(30)
	layer.render(Support.snapshot(_roster([&"hollow_warden"], 60)))
	var view := _rendered(layer, 1)
	# The run publishes the enrage during the step, before its snapshot is drawn.
	layer.set_boss_enraged(true)
	view.advance(0.1)
	layer.render(Support.snapshot(_roster([&"hollow_warden"], 50), 2))
	view.advance(0.0)
	_assert_r01(view)
	assert_eq((view.get_node("R01Art") as AnimatedSprite2D).animation, &"enrage")
	view.advance(0.81)
	assert_false(view.burst_playing(), "the running burst was not restarted")


func test_the_eight_sets_load_when_the_layer_starts() -> void:
	Motion._scenes.clear()
	Motion._gear.clear()
	_two_forms(1)
	for id: StringName in Motion.IDS:
		assert_true(Motion._scenes.has(id), String(id))
	assert_eq(Motion._gear.size(), Motion.PROP_IDS.size())


func test_a_set_that_fails_to_load_is_painted_never_stock() -> void:
	var before := Motion._failed.duplicate()
	Motion._failed[&"grunt"] = true
	Motion._failed[&"mire_matron"] = true
	var layer := _two_forms(11)
	var actors: Array[CombatantSnapshot] = [Support.actor(1, &"grunt", Vector2.ZERO, 100),
		Support.actor(2, &"mire_matron", Vector2(200, 0), 100)]
	layer.render(Support.snapshot(actors))
	_assert_painted(_rendered(layer, 1))
	actors[1] = Support.actor(2, &"mire_matron", Vector2(200, 0), 40)
	layer.render(Support.snapshot(actors, 2))
	var matron := _rendered(layer, 2)
	_assert_painted(matron)
	assert_false(matron.burst_playing(), "no change of form to announce")
	_assert_painted(_actor(&"grunt"))
	Motion._failed = before
