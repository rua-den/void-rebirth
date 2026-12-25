extends GutTest
const Motion=preload("res://game/presentation/review/r01/r01_motion.gd")
const Support=preload("res://tests/unit/V04/enemy_test_support.gd")
var saved_setting: bool

func before_all() -> void:
	saved_setting=bool(ProjectSettings.get_setting("void_review/r01_skins",false))
	ProjectSettings.set_setting("void_review/r01_skins",true)

func after_all() -> void:
	ProjectSettings.set_setting("void_review/r01_skins",saved_setting)

func _actor(id:StringName, n:int=1) -> EnemyView:
	var v=Support.view(id,n)
	add_child_autofree(v)
	v.set_process(false)
	return v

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

func test_grunt_load_contact_and_settle_are_driven_by_projection_not_a_sprite_clock() -> void:
	var layer=EnemyLayer.new()
	add_child_autofree(layer)
	layer.set_process(false)
	layer.render(Support.snapshot([Support.actor(1,&"grunt",Vector2(100,100)),Support.player()]))
	var v=layer.view_for(ActorRef.create(Support.GEN,1))
	v.set_process(false)
	var art=v.get_node("R01Art") as AnimatedSprite2D
	var ref=v.actor_ref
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

func test_presentation_off_leaves_the_stock_rig_and_unknown_ids_unbound() -> void:
	var unknown=_actor(&"r01_unknown")
	assert_null(unknown.get_node_or_null("R01Art"))
	assert_true(unknown.rig().visible)
	ProjectSettings.set_setting("void_review/r01_skins",false)
	var stock=_actor(&"grunt")
	assert_null(stock.get_node_or_null("R01Art"))
	assert_true(stock.rig().visible)
	ProjectSettings.set_setting("void_review/r01_skins",true)
