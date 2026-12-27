extends GutTest
## Each enemy id has its own visual; guard facing, windup and bosses follow the published data.

const Support = preload("res://tests/scenarios/V101_LOOP_AREA_VIEW/support.gd")
const CombatHud = preload("res://game/presentation/hud/combat_hud.gd")
const BossCatalog = preload("res://game/presentation/enemies/boss_catalog.gd")
const IDS: Array[StringName] = [&"swarmer", &"grunt", &"brute", &"hollow_warden", &"spitter",
	&"shieldbearer", &"mire_matron", &"quarry_colossus"]
const BOSSES: Dictionary = {&"hollow_warden": "Hollow Warden", &"mire_matron": "Mire Matron",
	&"quarry_colossus": "Quarry Colossus"}
const NEW_IDS: Array[StringName] = [&"spitter", &"shieldbearer", &"mire_matron", &"quarry_colossus"]


func _view(id: StringName) -> EnemyView:
	var view: EnemyView = Support.Enemy.view(id)
	add_child_autofree(view)
	return view


func test_every_id_maps_to_its_own_visual() -> void:
	var paths := {}
	for id: StringName in IDS:
		var view := _view(id)
		assert_eq(view.rig().enemy_id, id, "%s has its own rig" % id)
		paths[EnemyView.SCENES[id]] = true
	assert_eq(paths.size(), IDS.size())


func test_new_rigs_have_every_clip_and_distinct_silhouettes() -> void:
	var sizes: Array[Vector2] = []
	for id: StringName in NEW_IDS:
		var view := _view(id)
		for clip: StringName in [&"idle", &"walk", &"windup", &"attack", &"hurt", &"death"]:
			assert_gt(view.clip_length(clip), 0.0, "%s %s" % [id, clip])
		var box := view.silhouette_bounds()
		assert_gt(box.size.y, 40.0, String(id))
		assert_false(sizes.has(box.size), String(id))
		sizes.append(box.size)
	assert_gt(_view(&"quarry_colossus").feedback_height(), _view(&"shieldbearer").feedback_height())
	var matron := _view(&"mire_matron").silhouette_bounds().size
	assert_gt(matron.x, matron.y, "the matron is broad and low")


func test_guard_follows_snapshot_heading_and_motion_never_overrides_it() -> void:
	var layer := EnemyLayer.new()
	add_child_autofree(layer)
	var entry := Support.Enemy.actor(1, &"shieldbearer", Vector2(100, 0))
	var grunt := Support.Enemy.actor(2, &"grunt", Vector2(100, 90))
	for i: int in 12:
		var heading := Vector2.from_angle(i * TAU / 12.0 + 0.05)
		entry.facing = heading
		grunt.facing = heading
		entry.actor.position.x += 3.0
		layer.render(Support.Enemy.snapshot([entry, grunt] as Array[CombatantSnapshot], i + 1))
		var view := layer.view_for(entry.actor.actor)
		assert_almost_eq(angle_difference(view.guard_angle(), heading.angle()), 0.0, 0.001)
		if absf(heading.x) > 0.2:
			assert_eq(view.facing, signf(heading.x), "body faces the heading %s" % heading)
	var view := layer.view_for(entry.actor.actor)
	view.play_attack(view.actor_ref, Vector2(-999, 0))
	assert_eq(view.facing, 1.0, "an attack target never turns a guarded body")
	assert_false(layer.view_for(grunt.actor.actor).is_guarded_kind())
	assert_true(is_nan(layer.view_for(grunt.actor.actor).guard_angle()))
	view.set_guard_down(20, 10)
	view.observe_facing(Vector2.RIGHT, 25)
	assert_false(view.guard_visible(), "hidden while the authored Exposed window runs")
	view.observe_facing(Vector2.RIGHT, 30)
	assert_true(view.guard_visible())


func test_snapshot_copies_the_authoritative_facing() -> void:
	var diag := ValidationResult.new()
	var host := SimulationHost.new()
	host.start(1, diag, 1, &"rig", true)
	var spawn := EnemyArchetypeContent.spawn(&"area_03", &"shieldbearer", Vector2(10, 10), 1)
	var ref := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	var entry := host.snapshot().find(ref)
	assert_eq(entry.facing, host.actor_facing(ref))
	host.stop()


func test_windup_holds_then_strikes_and_arrival_does_not_replay_it() -> void:
	var layer := EnemyLayer.new()
	add_child_autofree(layer)
	layer.render(Support.world(1, [[1, &"spitter"]]))
	var view := layer.view_for(ActorRef.create(Support.GEN, 1))
	var start := {"type": SimEvent.ACTION_STARTED, "generation": Support.GEN, "actor_id": 1,
		"start_tick": 0, "release_tick": 30}
	layer.apply_action_row(start)
	assert_true(view.is_winding_up())
	view.advance(0.25)
	assert_almost_eq(view.windup_progress(), 0.5, 0.01)
	layer.apply_action_row({"type": SimEvent.PROJECTILE_RELEASED, "generation": Support.GEN, "actor_id": 1})
	assert_false(view.is_winding_up())
	assert_true(view.is_attacking())
	view.advance(2.0)
	assert_false(view.is_attacking())
	layer.apply_events([{"type": SimEvent.ATTACK_HIT, "generation": Support.GEN, "actor_id": 1,
		"target_id": 900, "typed": true, "delivery_kind": ActionDef.PROJECTILE}] as Array[Dictionary])
	assert_false(view.is_attacking(), "the arriving glob does not swing again")
	layer.apply_action_row(start)
	layer.apply_action_row({"type": SimEvent.ACTION_CANCELLED, "generation": Support.GEN, "actor_id": 1})
	assert_false(view.is_winding_up())


func test_boss_name_and_bar_for_every_boss() -> void:
	for id: StringName in BOSSES:
		assert_true(BossCatalog.is_boss(id))
		var boss_actor := Support.Enemy.actor(1, id, Vector2(50, 0), 30, 120)
		var model: Dictionary = MvpCombatReadModel.actors(
			Support.Enemy.snapshot([boss_actor] as Array[CombatantSnapshot]), null, false)
		assert_true(model["boss"]["present"], String(id))
		assert_eq(model["enemies"].size(), 0)
		var label := Label.new()
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.step = 0.0
		autofree(label)
		autofree(bar)
		CombatHud.update(model, {"boss_hp_label": label, "boss_hp_bar": bar}, null, false, false)
		assert_eq(label.text, String(BOSSES[id]).to_upper())
		assert_almost_eq(bar.value, 0.25, 0.001)
		assert_gt(_view(id).bar_width(), 90.0, "boss-sized world bar")
	for id: StringName in IDS:
		assert_eq(BossCatalog.is_boss(id), BOSSES.has(id))


func test_crowd_detail_never_reduces_a_boss() -> void:
	for id: StringName in IDS:
		var view := _view(id)
		view.set_detail(2)
		assert_eq(view.rig().detail, 0 if BOSSES.has(id) else 2, String(id))


func test_cinder_attachments_follow_the_animated_body() -> void:
	for id: StringName in [&"splitter", &"splitter_child", &"cinder_bomber", &"ash_caller", &"coal_warden", &"ember_khan"]:
		var view := _view(id)
		assert_eq(view.rig().enemy_id, id)
		assert_gt(view.feedback_height(), 30.0)
		assert_eq(BossCatalog.is_boss(id), id == &"ember_khan")
		assert_true(view.play_attack(view.actor_ref))
		view.advance(0.15)
		assert_true(view.is_attacking())
		assert_true(view.play_hurt(view.actor_ref))
		assert_gt(view.hurt_amount(), 0.0)
		assert_true(view.play_death(view.actor_ref))
		view.advance(2.0)
		assert_true(view.death_finished())


func test_abbey_support_pulse_and_recipient_use_resolved_nonhostile_facts() -> void:
	var result := StepResult.new()
	result.generation = Support.GEN
	result.attempt_id = 33
	result.character_id = &"abbey"
	result.tick = 120
	var source := ActorRef.create(Support.GEN, 1)
	var ally := ActorRef.create(Support.GEN, 2)
	var pulse := SimEvent.create(SimEvent.FRIENDLY_HEAL_PULSE, 1, 120, source, ActorRef.none(), 0, 33, &"abbey")
	pulse.typed = true
	pulse.action_def_id = &"v101_totem_heal"
	pulse.area_shape = ImpactShape.circle(Vector2.ZERO, AreaBossContent.heal_radius(&"totem"))
	var healed := SimEvent.create(SimEvent.ALLY_HEALED, 2, 120, source, ally, 35, 33, &"abbey")
	healed.typed = true
	healed.action_def_id = pulse.action_def_id
	# Old attempt must not paint support feedback into a new fight.
	var stale := SimEvent.create(SimEvent.ALLY_HEALED, 3, 120, source, ally, 999, 32, &"abbey")
	stale.typed = true
	result.events.assign([pulse, healed, stale])
	var rows := CombatVisualProjection.resolved_events(result, {1: Vector2.ZERO, 2: Vector2(20, 0)})
	assert_eq(rows.size(), 2)
	assert_eq(rows[0].support_radius, 120.0)
	assert_false(rows[0].has("target_id"))
	assert_false(rows[0].has("area_warning_tick"))
	assert_eq(rows[1].target_id, ally.actor_id)
	assert_eq(rows[1].healed_hp, 35)
	assert_false(rows[1].has("applied_damage"))
	var layer := EnemyLayer.new()
	add_child_autofree(layer)
	layer.render(Support.world(120, [[1, &"totem"], [2, &"bell_ringer"]]))
	var shrine := layer.view_for(source)
	var ringer := layer.view_for(ally)
	assert_eq(shrine.support_radius(), 120.0)
	assert_eq(ringer.support_radius(), 0.0)
	layer.apply_action_row(rows[0])
	assert_gt(float(shrine.get("_heal_flash")), 0.0)
	assert_eq(float(ringer.get("_heal_flash")), 0.0)
	layer.apply_action_row(rows[1])
	assert_gt(float(ringer.get("_heal_flash")), 0.0)
	shrine.advance(1.0)
	ringer.advance(1.0)
	assert_eq(float(shrine.get("_heal_flash")), 0.0)
	assert_eq(float(ringer.get("_heal_flash")), 0.0)
	for id: StringName in [&"totem", &"bell_ringer", &"undertow", &"drowned_prior", &"abbess_of_tides"]:
		var view := _view(id)
		assert_eq(view.rig().enemy_id, id)
		assert_eq(BossCatalog.is_boss(id), id == &"abbess_of_tides")


func test_rust_attachments_keep_lifecycle_and_exposed_comes_from_resolved_status() -> void:
	for id: StringName in [&"charger", &"riveter", &"vent_keeper", &"turret", &"iron_bailiff", &"gearwright"]:
		var view := _view(id)
		assert_eq(view.rig().enemy_id,id)
		assert_gt(view.feedback_height(),25.0)
		assert_eq(BossCatalog.is_boss(id),id == &"gearwright")
		assert_true(view.play_attack(view.actor_ref))
		assert_true(view.play_hurt(view.actor_ref))
		assert_true(view.play_death(view.actor_ref))
		view.advance(2.0)
		assert_true(view.death_finished())
	var label := Label.new()
	autofree(label)
	var input := {"boss":{"present":true,"definition_id":"gearwright","display_name":"Gearwright","exposed":false}}
	var controls := {"boss_hp_label":label,"boss_warning":"Overheat"}
	CombatHud.update(input,controls,null,false,false)
	assert_eq(label.text,"GEARWRIGHT  ·  OVERHEAT")
	input.boss.exposed = true
	controls.boss_warning = ""
	CombatHud.update(input,controls,null,false,false)
	assert_eq(label.text,"GEARWRIGHT  ·  EXPOSED +30%")
	input.boss.exposed_ticks = 149
	CombatHud.update(input,controls,null,false,false)
	assert_eq(label.text,"GEARWRIGHT  ·  EXPOSED +30%  2.5S")
	input.boss.exposed = false
	CombatHud.update(input,controls,null,false,false)
	assert_eq(label.text,"GEARWRIGHT")
	input.boss.overheat_bonus_ready = true
	CombatHud.update(input,controls,null,false,false)
	assert_string_contains(label.text,"VENT +1S")
	input.boss.merge({"overheat_bonus_ready":false, "exposed":true, "exposed_ticks":210, "exposed_total_ticks":210}, true)
	CombatHud.update(input,controls,null,false,false)
	assert_string_contains(label.text,"EXTENDED EXPOSED +30%  3.5S")


func test_frontier_rigs_bind_actual_kinds_and_boss_names() -> void:
	var boxes: Array[Rect2] = []
	for id: StringName in [&"caster", &"briar_hart", &"weeping_stag", &"phaser",
			&"rift_keeper", &"herald_of_the_void", &"encounter_rift", &"lesson_rift"]:
		var view := _view(id)
		assert_eq(view.rig().enemy_id, id)
		var box := view.silhouette_bounds()
		assert_gt(box.size.y, 30.0, String(id))
		assert_false(boxes.has(box), String(id))
		boxes.append(box)
		var boss := id in [&"weeping_stag", &"herald_of_the_void"]
		assert_eq(BossCatalog.is_boss(id), boss)
		if boss:
			var actor := Support.Enemy.actor(1, id, Vector2.ZERO)
			var model := MvpCombatReadModel.actors(Support.Enemy.snapshot([actor]), null, false)
			assert_eq(model["boss"]["display_name"], AreaCatalog.boss_display_name(id))


func test_rift_bar_tracks_scoped_summon_due_tick_and_disappears() -> void:
	var layer := EnemyLayer.new()
	add_child_autofree(layer)
	var snapshot := Support.world(120, [[1, &"encounter_rift"]])
	var rift := snapshot.actors[1]
	rift.summon_due_tick = 300
	layer.render(snapshot)
	var layout := layer.bar_layout()[0]
	assert_eq(layout["fraction"], 0.5)
	assert_eq(layout["marker"], &"rift")
	assert_eq(layout["label"], "Break the rift · 3s")
	snapshot.tick = 241
	layer.render(snapshot)
	assert_eq(layer.bar_layout()[0]["label"], "Break the rift · 1s")
	rift.summon_due_tick = -1
	layer.render(snapshot)
	assert_eq(layer.bar_layout()[0]["label"], "Rift")
	layer.render(Support.world(242, []))
	assert_true(layer.bar_layout().is_empty())
