extends GutTest
## V04 EnemyLayer: view lifecycle, resolved-event routing, death only from ACTOR_DIED, bounded
## nodes at the arena cap plus the four boss adds, enrage once, bars and clock propagation.

const Support = preload("res://tests/unit/V04/enemy_test_support.gd")
const GEN: int = Support.GEN


func _layer() -> EnemyLayer:
	var layer := EnemyLayer.new()
	add_child_autofree(layer)
	return layer


func _views(layer: EnemyLayer) -> Array[EnemyView]:
	var out: Array[EnemyView] = []
	for child: Node in layer.get_children():
		if child is EnemyView and not child.is_queued_for_deletion():
			out.append(child)
	return out


func _acts(list: Array) -> Array[CombatantSnapshot]:
	var out: Array[CombatantSnapshot] = []
	for item: CombatantSnapshot in list:
		out.append(item)
	return out


func test_create_update_and_remove_views() -> void:
	var layer: EnemyLayer = _layer()
	layer.render(Support.snapshot(_acts([Support.actor(1, &"grunt", Vector2(10, 0)), Support.actor(2, &"swarmer", Vector2(-30, 40))]), 1))
	assert_eq(layer.live_count(), 2)
	assert_eq(_views(layer).size(), 2)
	layer.render(Support.snapshot(_acts([Support.actor(1, &"grunt", Vector2(14, 2)), Support.actor(2, &"swarmer", Vector2(-30, 40))]), 2))
	assert_eq(layer.live_count(), 2)
	assert_eq(layer.view_for(ActorRef.create(GEN, 1)).position, Vector2(14, 2))
	layer.render(Support.snapshot(_acts([Support.actor(2, &"swarmer", Vector2(-30, 40))]), 3))
	assert_eq(layer.live_count(), 1)
	assert_null(layer.view_for(ActorRef.create(GEN, 1)))
	layer.flush_unclaimed()
	await wait_frames(2)
	assert_eq(_views(layer).size(), 1, "removed actor leaves no node")


func test_player_team_is_never_given_an_enemy_view() -> void:
	var layer: EnemyLayer = _layer()
	layer.render(Support.snapshot(_acts([Support.player(), Support.actor(1, &"grunt", Vector2.ZERO)])))
	assert_eq(layer.live_count(), 1)
	assert_null(layer.view_for(ActorRef.create(GEN, 99)))


func test_administrative_despawn_never_plays_a_death() -> void:
	var layer: EnemyLayer = _layer()
	layer.render(Support.snapshot(_acts([Support.actor(1, &"brute", Vector2.ZERO)]), 1))
	layer.render(Support.snapshot(_acts([]), 2))
	assert_eq(layer.unclaimed_count(), 1)
	layer.flush_unclaimed()
	assert_eq(layer.dying_count(), 0, "no death visual without ACTOR_DIED")
	assert_eq(layer.unclaimed_count(), 0)
	await wait_frames(2)
	assert_eq(_views(layer).size(), 0)


func test_actor_died_after_the_snapshot_removed_it_plays_one_death() -> void:
	var layer: EnemyLayer = _layer()
	layer.render(Support.snapshot(_acts([Support.actor(1, &"brute", Vector2(5, 6))]), 1))
	layer.render(Support.snapshot(_acts([]), 2))
	var applied: int = layer.apply_events(Support.rows([Support.died_row(1)]))
	assert_eq(applied, 1)
	assert_eq(layer.dying_count(), 1)
	assert_eq(layer.unclaimed_count(), 0)
	var dying: EnemyView = _views(layer)[0]
	assert_true(dying.is_dying())
	assert_eq(dying.position, Vector2(5, 6), "dies where it stood")
	assert_eq(layer.apply_events(Support.rows([Support.died_row(1)])), 0, "a repeated row does nothing")
	layer.flush_unclaimed()
	assert_eq(_views(layer).size(), 1, "death visual outlives the removed actor")


func test_actor_died_while_actor_is_still_live_then_removed() -> void:
	var layer: EnemyLayer = _layer()
	layer.render(Support.snapshot(_acts([Support.actor(1, &"grunt", Vector2.ZERO)]), 1))
	assert_eq(layer.apply_events(Support.rows([Support.died_row(1)])), 1)
	assert_eq(layer.live_count(), 0)
	layer.render(Support.snapshot(_acts([]), 2))
	assert_eq(layer.dying_count(), 1)
	assert_eq(layer.unclaimed_count(), 0)


func test_death_visual_finishes_and_is_pruned() -> void:
	var layer: EnemyLayer = _layer()
	layer.render(Support.snapshot(_acts([Support.actor(1, &"swarmer", Vector2.ZERO)]), 1))
	layer.render(Support.snapshot(_acts([]), 2))
	layer.apply_events(Support.rows([Support.died_row(1)]))
	var view: EnemyView = _views(layer)[0]
	view.advance(5.0)
	layer._process(0.0)
	assert_eq(layer.dying_count(), 0)
	await wait_frames(2)
	assert_eq(_views(layer).size(), 0)


func test_rows_for_unknown_actors_or_other_generations_are_ignored() -> void:
	var layer: EnemyLayer = _layer()
	layer.render(Support.snapshot(_acts([Support.actor(1, &"grunt", Vector2.ZERO)]), 1))
	assert_eq(layer.apply_events(Support.rows([Support.died_row(1, GEN + 1)])), 0, "stale generation")
	assert_eq(layer.apply_events(Support.rows([Support.died_row(77)])), 0, "unknown actor")
	assert_eq(layer.apply_events(Support.rows([Support.hit_row(88, 77)])), 0)
	assert_eq(layer.apply_events(Support.rows([{"type": &"something_else", "generation": GEN, "actor_id": 1}])), 0, "other types ignored")
	assert_eq(layer.dying_count(), 0)
	assert_false(layer.view_for(ActorRef.create(GEN, 1)).is_dying())


func test_attack_hit_animates_enemy_attacker_and_enemy_victim_only() -> void:
	var layer: EnemyLayer = _layer()
	layer.render(Support.snapshot(_acts([Support.player(), Support.actor(1, &"grunt", Vector2(50, 0)), Support.actor(2, &"brute", Vector2(90, 0))]), 1))
	var enemy: EnemyView = layer.view_for(ActorRef.create(GEN, 1))
	var other: EnemyView = layer.view_for(ActorRef.create(GEN, 2))
	# Enemy hits the player: the enemy attacks, no victim view exists.
	assert_eq(layer.apply_events(Support.rows([Support.hit_row(1, 99)])), 1)
	assert_true(enemy.is_attacking())
	assert_false(other.is_attacking())
	# The player hits an enemy: that enemy flinches, nothing attacks.
	assert_eq(layer.apply_events(Support.rows([Support.hit_row(99, 2)])), 1)
	assert_gt(other.hurt_amount(), 0.0)
	assert_eq(enemy.hurt_amount(), 0.0)


func test_attack_row_turns_the_attacker_toward_the_target_anchor() -> void:
	var layer: EnemyLayer = _layer()
	layer.render(Support.snapshot(_acts([Support.actor(1, &"grunt", Vector2(50, 0))]), 1))
	var row: Dictionary = Support.hit_row(1, 99)
	row["target_position"] = Vector2(-400, 0)
	layer.apply_events(Support.rows([row]))
	assert_eq(layer.view_for(ActorRef.create(GEN, 1)).facing, -1.0)


func test_generation_change_clears_everything() -> void:
	var layer: EnemyLayer = _layer()
	layer.render(Support.snapshot(_acts([Support.actor(1, &"grunt", Vector2.ZERO), Support.actor(2, &"brute", Vector2.ZERO)]), 1))
	layer.render(Support.snapshot(_acts([Support.actor(2, &"brute", Vector2.ZERO)]), 2))
	layer.apply_events(Support.rows([Support.died_row(1)]))
	assert_eq(layer.dying_count(), 1)
	layer.render(Support.snapshot(_acts([Support.actor(1, &"grunt", Vector2.ZERO, 50, 100, GEN + 1)]), 1, GEN + 1))
	assert_eq(layer.live_count(), 1)
	assert_eq(layer.dying_count(), 0)
	assert_null(layer.view_for(ActorRef.create(GEN, 2)))
	await wait_frames(2)
	assert_eq(_views(layer).size(), 1, "no stale nodes after a retry")


func test_clear_leaves_no_views_and_resets_mood() -> void:
	var layer: EnemyLayer = _layer()
	layer.render(Support.snapshot(_acts([Support.actor(1, &"hollow_warden", Vector2.ZERO), Support.actor(2, &"grunt", Vector2.ZERO)]), 1))
	layer.set_boss_enraged(true)
	layer.render(Support.snapshot(_acts([Support.actor(1, &"hollow_warden", Vector2.ZERO)]), 2))
	layer.apply_events(Support.rows([Support.died_row(2)]))
	layer.clear()
	assert_eq(layer.live_count() + layer.dying_count() + layer.unclaimed_count(), 0)
	await wait_frames(2)
	assert_eq(_views(layer).size(), 0)
	layer.render(Support.snapshot(_acts([Support.actor(1, &"hollow_warden", Vector2.ZERO)]), 1))
	assert_false(layer.view_for(ActorRef.create(GEN, 1)).enraged, "a cleared layer is calm again")


func test_boss_enrage_applies_once_and_boss_adds_stay_ordinary() -> void:
	var layer: EnemyLayer = _layer()
	layer.render(Support.snapshot(_acts([Support.actor(1, &"hollow_warden", Vector2.ZERO)]), 1))
	var boss: EnemyView = layer.view_for(ActorRef.create(GEN, 1))
	layer.set_boss_enraged(true)
	assert_true(boss.enraged)
	assert_true(boss.burst_playing())
	boss.advance(2.0)
	layer.set_boss_enraged(true)
	assert_false(boss.burst_playing(), "second accept does not replay")
	# The four adds are plain spawn snapshots; they carry no boss mood.
	var actors: Array[CombatantSnapshot] = [Support.actor(1, &"hollow_warden", Vector2.ZERO)]
	for i in 4:
		actors.append(Support.actor(10 + i, &"swarmer", Vector2(-200 + i * 30, 50)))
	layer.render(Support.snapshot(actors, 2))
	assert_eq(layer.live_count(), 5)
	for i in 4:
		var add: EnemyView = layer.view_for(ActorRef.create(GEN, 10 + i))
		assert_false(add.enraged)
		assert_false(add.burst_playing())
	# A warden that appears while the mood is already set snaps without a second burst.
	layer.render(Support.snapshot(_acts([Support.actor(30, &"hollow_warden", Vector2.ZERO)]), 3))
	var late: EnemyView = layer.view_for(ActorRef.create(GEN, 30))
	assert_true(late.enraged)
	assert_false(late.burst_playing())


func test_node_count_is_bounded_at_the_enemy_cap_plus_boss_and_four_adds() -> void:
	var cap: int = ArenaDefinition.fixture().enemy_cap
	var total: int = cap + 4 + 1
	var layer: EnemyLayer = _layer()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var profiles: Array[StringName] = [&"grunt", &"swarmer", &"brute"]
	for tick in 120:
		var actors: Array[CombatantSnapshot] = []
		for i in total:
			var profile: StringName = &"hollow_warden" if i == 0 else profiles[i % 3]
			actors.append(Support.actor(i + 1, profile, Vector2(rng.randf_range(-300, 300), rng.randf_range(-200, 200))))
		layer.render(Support.snapshot(actors, tick + 1, GEN), true)
		layer.present_frame(0.5)
	assert_eq(layer.live_count(), total)
	assert_eq(layer.get_child_count(), total + 1, "one view per actor plus the bar canvas, no growth over 120 ticks")
	# Churn: every wave clears and respawns. Nodes still stay bounded.
	for wave in 30:
		layer.render(Support.snapshot(_acts([]), 1000 + wave * 2))
		layer.flush_unclaimed()
		var actors: Array[CombatantSnapshot] = []
		for i in total:
			actors.append(Support.actor(500 + wave * 100 + i, &"grunt", Vector2(i * 10, 0)))
		layer.render(Support.snapshot(actors, 1001 + wave * 2))
		await wait_frames(1)
	assert_lte(layer.get_child_count(), total * 2 + 1)
	layer.clear()
	await wait_frames(2)
	assert_eq(layer.get_child_count(), 1)


func test_dying_visuals_are_capped() -> void:
	var layer: EnemyLayer = _layer()
	var actors: Array[CombatantSnapshot] = []
	for i in 40:
		actors.append(Support.actor(i + 1, &"swarmer", Vector2(i, 0)))
	layer.render(Support.snapshot(actors, 1))
	layer.render(Support.snapshot(_acts([]), 2))
	var rows: Array[Dictionary] = []
	for i in 40:
		rows.append(Support.died_row(i + 1))
	layer.apply_events(rows)
	assert_eq(layer.dying_count(), EnemyLayer.MAX_DYING)


func test_depth_sort_and_bars_above_bodies() -> void:
	var layer: EnemyLayer = _layer()
	assert_true(layer.y_sort_enabled)
	layer.render(Support.snapshot(_acts([Support.actor(1, &"grunt", Vector2(0, 80)), Support.actor(2, &"grunt", Vector2(0, -80))])))
	var bars: Node2D = layer.get_node("Bars")
	assert_gt(bars.z_index, 0)
	assert_gt(layer.view_for(ActorRef.create(GEN, 1)).position.y, layer.view_for(ActorRef.create(GEN, 2)).position.y)


func test_overlapping_enemies_get_non_overlapping_readable_bars() -> void:
	var layer: EnemyLayer = _layer()
	var actors: Array[CombatantSnapshot] = []
	var profiles: Array[StringName] = [&"grunt", &"swarmer", &"brute", &"grunt"]
	for i in 12:
		actors.append(Support.actor(i + 1, profiles[i % 4], Vector2(i * 3, i % 2), 10 + i * 7, 100))
	layer.render(Support.snapshot(actors))
	var items: Array[Dictionary] = layer.bar_layout()
	assert_eq(items.size(), 12)
	for i in items.size():
		var a: Rect2 = items[i]["rect"]
		assert_gt(a.size.x, 20.0)
		assert_gt(a.size.y, 4.0)
		for j in range(i + 1, items.size()):
			var b: Rect2 = items[j]["rect"]
			assert_false(a.intersects(b), "bars %d and %d overlap" % [i, j])
	var fractions: Array[float] = []
	for item: Dictionary in items:
		fractions.append(item["fraction"])
	assert_almost_eq(fractions[0], 0.10, 0.001)
	assert_almost_eq(fractions[11], 0.87, 0.001)


## V101-D118: health is shown on the enemies that need it, and the HUD owns the boss bar.
func test_bars_wait_for_damage_except_elites_minibosses_and_rifts() -> void:
	var layer: EnemyLayer = _layer()
	var elite := Support.actor(2, &"grunt", Vector2(200, 0), 100, 100)
	elite.elite_affix = EliteAffixes.HASTED
	var actors := _acts([Support.actor(1, &"grunt", Vector2.ZERO, 100, 100), elite,
		Support.actor(3, &"coal_warden", Vector2(400, 0), 100, 100),
		Support.actor(4, &"encounter_rift", Vector2(600, 0), 100, 100),
		Support.actor(5, &"hollow_warden", Vector2(800, 0), 40, 100),
		Support.actor(6, &"quarry_colossus", Vector2(1000, 0), 40, 100)])
	layer.render(Support.snapshot(actors, 1))
	var shown: Array = layer.bar_layout().map(func(item: Dictionary) -> float: return (item["rect"] as Rect2).get_center().x)
	assert_eq(shown, [200.0, 400.0, 600.0], "elite, miniboss and rift; no untouched grunt, no boss")
	actors[0].actor = ActorSnapshot.create(ActorRef.create(GEN, 1), &"grunt", &"", Vector2.ZERO, 99, 100, 0.0)
	layer.render(Support.snapshot(actors, 2))
	assert_eq(layer.bar_layout().size(), 4, "one point of damage is enough")
	assert_almost_eq(float(layer.bar_layout()[0]["fraction"]), 0.99, 0.001)


func test_clock_propagates_to_existing_and_new_views() -> void:
	var layer: EnemyLayer = _layer()
	layer.render(Support.snapshot(_acts([Support.actor(1, &"grunt", Vector2.ZERO)]), 1))
	layer.set_presentation_clock(true, 2)
	var first: EnemyView = layer.view_for(ActorRef.create(GEN, 1))
	assert_true(first.is_clock_paused())
	assert_eq(first.clock_speed(), 2)
	layer.render(Support.snapshot(_acts([Support.actor(1, &"grunt", Vector2.ZERO), Support.actor(2, &"swarmer", Vector2.ZERO)]), 2))
	var second: EnemyView = layer.view_for(ActorRef.create(GEN, 2))
	assert_true(second.is_clock_paused())
	assert_eq(second.clock_speed(), 2)


func test_layer_never_alters_actor_positions_or_counts() -> void:
	var layer: EnemyLayer = _layer()
	var actors: Array[CombatantSnapshot] = []
	for i in 6:
		actors.append(Support.actor(i + 1, &"grunt", Vector2(i * 17.5, -i * 9.25)))
	var snap: SimulationSnapshot = Support.snapshot(actors)
	layer.render(snap)
	assert_eq(layer.live_count(), snap.actors.size())
	for entry: CombatantSnapshot in snap.actors:
		assert_eq(layer.view_for(entry.actor.actor).position, entry.actor.position)
		assert_eq(entry.actor.position, Vector2((entry.actor.actor.actor_id - 1) * 17.5, -(entry.actor.actor.actor_id - 1) * 9.25))


func test_reduced_cosmetic_corpse_cap_keeps_bodies_waiting_for_contact() -> void:
	var layer: EnemyLayer = _layer()
	layer.set_reduced_cosmetics(true)
	var actors: Array[CombatantSnapshot] = []
	for i: int in 12:
		actors.append(Support.actor(i+1, &"swarmer", Vector2(i*20, 0)))
	layer.render(Support.snapshot(actors, 1))
	assert_eq(layer.live_count(), 12, "the profile never caps live enemies")
	var held: EnemyView = layer.view_for(ActorRef.create(GEN, 1))
	layer.render(Support.snapshot(_acts([]), 2))
	assert_true(layer.defer_death_contact(Support.died_row(1)))
	var rows: Array[Dictionary] = []
	for i: int in range(2, 13):
		rows.append(Support.died_row(i))
	layer.apply_events(rows)
	assert_eq(layer.dying_count(), EnemyLayer.MAX_RELEASED_DYING_REDUCED + 1)
	assert_true(held.death_waiting_for_contact())
	assert_false(held.is_queued_for_deletion(), "a waiting victim cannot disappear before contact")
	layer.release_death_contact(GEN, 1)
	assert_eq(layer.dying_count(), EnemyLayer.MAX_RELEASED_DYING_REDUCED)
	assert_false(held.is_queued_for_deletion(), "the newest visible collapse gets priority")


func test_exact_brute_r01_toggles_existing_and_new_without_repainting_rank_siblings() -> void:
	var layer := _layer()
	var roster := _acts([
		Support.actor(1, &"brute", Vector2.ZERO), Support.actor(2, &"splitter", Vector2.ZERO),
		Support.actor(3, &"splitter_child", Vector2.ZERO), Support.actor(4, &"charger", Vector2.ZERO)])
	layer.render(Support.snapshot(roster))
	var brute := layer.view_for(ActorRef.create(GEN, 1))
	var fist := brute.rig().find_child("NearFist", true, false) as EnemyPart
	var stock := [fist.shape, fist.points, fist.color, fist.radius, fist.width]
	assert_false(fist.has_part_atlas())
	assert_false(EnemyView.supports_enemy_clarity(&"unknown"))
	layer.set_enemy_motion(false, true)
	assert_true(fist.has_part_atlas())
	assert_eq([fist.shape, fist.points, fist.color, fist.radius, fist.width], stock)
	var anchor := brute.hp_bar_anchor()
	for id: int in [2, 3, 4]:
		var sibling := layer.view_for(ActorRef.create(GEN, id))
		assert_true(EnemyView.supports_enemy_clarity(sibling.profile_id))
		var variant_atlas := sibling.profile_id in [&"splitter", &"splitter_child", &"charger"]
		assert_eq(sibling.rig().has_meta(&"_roster_original_paint"), not variant_atlas)
		var has_atlas := sibling.rig().parts().any(func(part: EnemyPart) -> bool:
			return part.has_part_atlas())
		assert_eq(has_atlas, variant_atlas)
		assert_false(sibling.rig().has_meta(&"_swarmer_original_paint"))
	roster.append(Support.actor(5, &"brute", Vector2.ZERO))
	layer.render(Support.snapshot(roster, 2))
	var spawned := layer.view_for(ActorRef.create(GEN, 5))
	var spawned_fist := spawned.rig().find_child("NearFist", true, false) as EnemyPart
	assert_true(spawned_fist.has_part_atlas())
	layer.set_enemy_motion(false, false)
	assert_false(fist.has_part_atlas())
	assert_false(spawned_fist.has_part_atlas())
	assert_eq([fist.shape, fist.points, fist.color, fist.radius, fist.width], stock)
	assert_eq(brute.hp_bar_anchor(), anchor)



func test_new_base_clarity_never_overwrites_shared_rig_variants() -> void:
	var layer := _layer()
	var profiles := [&"spitter", &"shieldbearer", &"vent_keeper", &"undertow", &"ash_caller",
		&"caster", &"iron_bailiff", &"drowned_prior", &"coal_warden", &"rift_keeper"]
	var actors: Array[CombatantSnapshot] = []
	for index in profiles.size():
		actors.append(Support.actor(index + 1, profiles[index], Vector2(index * 170, 0)))
	layer.render(Support.snapshot(actors))
	var stock := {}
	for index in profiles.size():
		var view := layer.view_for(ActorRef.create(GEN,index+1))
		var paints := []
		for part: EnemyPart in view.rig().parts():
			paints.append([part.color, part.rim, part.shape, part.points, part.radius, part.width])
		stock[index] = paints
	for enabled in [true, false, true, false]:
		layer.set_enemy_motion(false, enabled)
		for index in profiles.size():
			var view := layer.view_for(ActorRef.create(GEN,index+1))
			assert_eq(view.rig().enemy_id, profiles[index])
			var has_atlas := view.rig().parts().any(func(part: EnemyPart) -> bool:
				return part.has_part_atlas())
			var rank_atlas: bool = profiles[index] in [&"ash_caller", &"coal_warden", &"drowned_prior", &"undertow", &"vent_keeper", &"iron_bailiff", &"caster", &"rift_keeper"]
			assert_eq(has_atlas, enabled and (index < 2 or rank_atlas))
			var paints := []
			for part: EnemyPart in view.rig().parts():
				paints.append([part.color, part.rim, part.shape, part.points, part.radius, part.width])
			assert_eq(view.rig().has_meta(&"_roster_original_paint"), enabled and index >= 2 and not rank_atlas)
			if not enabled or index < 2 or rank_atlas:
				assert_eq(paints, stock[index], "exact full-paint restoration: "+String(profiles[index]))
			else:
				assert_ne(paints, stock[index], "new target visible: "+String(profiles[index]))



func test_boss_clarity_preserves_phase_and_separates_shared_skeletons() -> void:
	var layer := _layer()
	var profiles := [&"hollow_warden", &"mire_matron", &"quarry_colossus", &"abbess_of_tides",
		&"weeping_stag", &"briar_hart", &"gearwright", &"ember_khan", &"herald_of_the_void"]
	var actors: Array[CombatantSnapshot] = []
	for i in profiles.size():
		actors.append(Support.actor(i + 1, profiles[i], Vector2(i * 300, 0)))
	layer.render(Support.snapshot(actors))
	var warden := layer.view_for(ActorRef.create(GEN,1))
	warden.set_enraged(true)
	warden.advance(0.20)
	var blend := warden.enrage_amount()
	var colossus := layer.view_for(ActorRef.create(GEN,3))
	colossus.observe_facing(Vector2.LEFT,1)
	colossus.set_guard_down(2,120)
	colossus.observe_facing(Vector2.LEFT,2)
	assert_false(colossus.guard_visible())
	var stock := {}
	for i in profiles.size():
		var view := layer.view_for(ActorRef.create(GEN,i+1))
		var paints := []
		for part: EnemyPart in view.rig().parts():
			paints.append([part.color, part.rim, part.shape, part.points, part.radius, part.width])
		stock[i] = paints
	for enabled in [true, false, true, false]:
		layer.set_enemy_motion(false, enabled)
		assert_true(warden.enraged)
		assert_eq(warden.enrage_amount(), blend)
		assert_false(colossus.guard_visible())
		assert_almost_eq(colossus.guard_angle(),PI,0.00001)
		for i in profiles.size():
			var view := layer.view_for(ActorRef.create(GEN,i+1))
			assert_eq(view.rig().enemy_id, profiles[i])
			var has_atlas := view.rig().parts().any(func(part: EnemyPart) -> bool:
				return part.has_part_atlas())
			var ember_khan: bool = profiles[i] == &"ember_khan"
			var abbess: bool = profiles[i] == &"abbess_of_tides"
			var gearwright: bool = profiles[i] == &"gearwright"
			var exact_atlas: bool = i < 3 or ember_khan or abbess or gearwright or profiles[i] in [&"briar_hart", &"weeping_stag", &"herald_of_the_void"]
			assert_eq(has_atlas, enabled and exact_atlas)
			var head := view.rig().find_child("Head", true, false) as EnemyPart
			if head != null:
				assert_eq(head.has_part_atlas(), enabled and (i == 2 or ember_khan or gearwright or profiles[i] == &"herald_of_the_void"))
			if gearwright and enabled:
				assert_eq(head._part_atlas.resource_path, "res://assets/characters/gearwright_part_atlas/gearwright_parts.png")
			if abbess:
				var helm := view.rig().find_child("Helm", true, false) as EnemyPart
				assert_eq(helm.has_part_atlas(), enabled)
				if enabled:
					assert_eq(helm._part_atlas.resource_path,
						"res://assets/characters/abbess_of_tides_part_atlas/abbess_of_tides_parts.png")
			var paints := []
			for part: EnemyPart in view.rig().parts():
				paints.append([part.color, part.rim, part.shape, part.points, part.radius, part.width])
			assert_eq(view.rig().has_meta(&"_roster_original_paint"), enabled and not exact_atlas)
			if not enabled or exact_atlas:
				assert_eq(paints,stock[i],"exact paint restoration: "+String(profiles[i]))
			else:
				assert_ne(paints,stock[i],"exact boss paint: "+String(profiles[i]))


func _rig_paint(view: EnemyView) -> Array:
	var paint := []
	for part: EnemyPart in view.rig().parts():
		paint.append([part.color, part.rim, part.shape, part.points, part.radius,
			part.width, part.visible, part.in_silhouette])
	return paint


func test_rank_frontier_and_summon_clarity_is_reversible_for_every_exact_id() -> void:
	const IDS := [&"splitter", &"splitter_child", &"totem", &"charger", &"caster", &"phaser",
		&"cinder_bomber", &"ash_caller", &"coal_warden", &"ember_khan", &"bell_ringer",
		&"undertow", &"drowned_prior", &"abbess_of_tides", &"riveter", &"vent_keeper",
		&"turret", &"iron_bailiff", &"gearwright", &"briar_hart", &"weeping_stag",
		&"rift_keeper", &"lesson_rift", &"herald_of_the_void", &"encounter_rift"]
	const ATLAS_JOINTS := {
		&"phaser": ["Torso", "Head", "BackFist", "Blade", "Handle", "PhaserShard0", "PhaserShard1", "PhaserShard2"],
		&"rift_keeper": ["Torso", "Head", "Slab", "Pauldron", "RiftKeeperPillarLeft", "RiftKeeperPillarRight"],
		&"lesson_rift": ["LessonRiftPillarLeft", "LessonRiftPillarRight", "LessonRiftShard"],
		&"herald_of_the_void": ["Torso", "Head", "NearFist", "ShoulderRock", "HeraldShard0", "HeraldShard1", "HeraldShard2", "HeraldShard3", "HeraldRuneLeft", "HeraldRuneRight"],
		&"encounter_rift": ["EncounterRiftPillarLeft", "EncounterRiftPillarRight", "EncounterRiftShard"],
		&"caster": ["Torso", "Head", "Gland", "FrontFoot", "CasterRuneLeft", "CasterRuneRight"],
		&"briar_hart": ["Torso", "Skull", "JawBone", "Hump", "Sac0", "Sac1", "Sac2", "Sac3", "Sac4", "BriarHartHornLeft", "BriarHartHornRight"],
		&"weeping_stag": ["Torso", "Helm", "Steel", "Cape", "FrontPauldron", "WeepingStagHornLeft", "WeepingStagHornRight", "CrownBand"],
		&"charger": ["Head", "Torso", "NearFist", "FrontFoot", "ChargerLance", "ChargerCore", "ChargerPiston", "ChargerPistonCap", "ChargerPistonRim"],
		&"splitter": ["ChestPlate", "ChestSeam", "BackSplitterSpur", "FrontSplitterSpurCore"],
		&"cinder_bomber": ["Torso", "Head", "BackFore", "FrontFoot", "CinderVessel", "CinderFlue"],
		&"splitter_child": ["Torso", "Head", "FrontClaw", "Stinger", "BackSplitterSpurCore", "FrontSplitterSpur"],
		&"ash_caller": ["Head", "Gland", "NeckSeg", "AshCowl", "AshVent0", "AshVent1", "AshVent2"],
		&"coal_warden": ["Slab", "Torso", "Head", "CoalCrownCore", "CoalNearFin"],
		&"ember_khan": ["NearFist", "ShoulderRock", "Head", "KhanCrown", "KhanBackFinCore"],
		&"totem": ["TotemPlinth", "TotemMonolith", "TotemProngLeft", "TotemProngRight", "TotemWard", "TotemInlay"],
		&"bell_ringer": ["Torso", "Head", "BellRingerHood", "BellRingerBell", "BellRingerClapper"],
		&"drowned_prior": ["Slab", "Head", "Torso", "DrownedPriorBell", "DrownedPriorMitreInset"],
		&"abbess_of_tides": ["Helm", "Cape", "AbbessBackVeil", "AbbessFrontVeil", "AbbessBell",
			"AbbessBackBranch", "AbbessFrontBranch", "AbbessCrown", "AbbessCrownStone",
			"AbbessMantle", "AbbessClapper"],
		&"undertow": ["Head", "Gland", "NeckSeg", "FrontFore", "UndertowCrest", "UndertowTail"],
		&"riveter": ["Head", "Torso", "RiveterCylinder", "RiveterCylinderHousing", "RiveterCylinderCore", "RiveterVisor"],
		&"turret": ["TurretChassis", "TurretStem", "TurretHousing", "TurretSleeve", "TurretCollar",
			"TurretIndicatorRing", "TurretIndicatorGlass"],
		&"vent_keeper": ["Head", "Torso", "Gland", "NeckSeg", "FrontFore"],
		&"iron_bailiff": ["Head", "Torso", "Slab", "Pauldron"],
		&"gearwright": ["Head", "Torso", "NearFist", "ShoulderRock"],
	}
	for id: StringName in IDS + [&"splitter_unregistered", &"lesson_rift_extra", &"riveter_extra", &"turret_extra", &"unknown"]:
		var supported := id in IDS
		assert_eq(EnemyView.supports_enemy_clarity(id), supported, String(id))
		var layer := _layer()
		var actors: Array[CombatantSnapshot] = [Support.actor(1, id, Vector2.ZERO)]
		layer.render(Support.snapshot(actors))
		var view := layer.view_for(ActorRef.create(GEN, 1))
		var rig := view.rig()
		var stock := _rig_paint(view)
		var anchor := view.hp_bar_anchor()
		var enhanced := []
		assert_false(rig.has_meta(&"_roster_original_paint"))
		for enabled: bool in [true, false, true, false]:
			layer.set_enemy_motion(false, enabled)
			if actors.size() == 1:
				actors.append(Support.actor(2, id, Vector2(180, 0)))
				layer.render(Support.snapshot(actors, 2))
			var spawned := layer.view_for(ActorRef.create(GEN, 2))
			assert_eq(view.rig(), rig)
			assert_eq(view.hp_bar_anchor(), anchor)
			var uses_atlas := ATLAS_JOINTS.has(id)
			assert_eq(rig.has_meta(&"_roster_original_paint"), enabled and supported and not uses_atlas)
			assert_eq(spawned.rig().has_meta(&"_roster_original_paint"), enabled and supported and not uses_atlas)
			if uses_atlas:
				for target: EnemyView in [view, spawned]:
					for joint: String in ATLAS_JOINTS[id]:
						var paint := target.rig().find_child(joint, true, false) as EnemyPart
						assert_eq(paint.has_part_atlas(), enabled, joint)
			if id in [&"cinder_bomber", &"bell_ringer", &"riveter"]:
				for target: EnemyView in [view, spawned]:
					for joint: String in ["Handle", "Blade", "Edge"]:
						var cleaver_part := target.rig().find_child(joint, true, false) as EnemyPart
						assert_false(cleaver_part.has_part_atlas(), joint)
			if id in [&"phaser", &"rift_keeper", &"herald_of_the_void"]:
				var live_names := ["Eye"]
				if id == &"rift_keeper":
					live_names.append_array(["Haft", "MaulHead"])
				elif id == &"herald_of_the_void":
					live_names.append_array(["EyeB", "CoreGlow"])
				for target: EnemyView in [view, spawned]:
					for live_name: String in live_names:
						var cue := target.rig().find_child(live_name, true, false) as EnemyPart
						assert_not_null(cue, live_name)
						assert_false(cue.has_part_atlas(), "live or held native painter: " + live_name)
			if id in [&"lesson_rift", &"encounter_rift"]:
				for target: EnemyView in [view, spawned]:
					for painter: EnemyPart in target.rig().parts():
						if painter.owner != null:
							assert_false(painter.visible, String(painter.name))
							assert_false(painter.has_part_atlas(), "hidden stock body is never packed")
			if id in [&"briar_hart", &"weeping_stag"]:
				var live_names := ["MawGlow", "Eye", "EyeB"] if id == &"briar_hart" else ["CoreGlow", "Core", "CoreSpark", "BladeFire", "Aura", "EyeBack", "EyeFront", "EnrageHornL", "EnrageHornR"]
				for target: EnemyView in [view, spawned]:
					for live_name: String in live_names:
						var cue := target.rig().find_child(live_name, true, false) as EnemyPart
						assert_not_null(cue, live_name)
						assert_false(cue.has_part_atlas(), "live cue remains unbaked: " + live_name)
			if id == &"charger":
				for target: EnemyView in [view, spawned]:
					var eye := target.rig().find_child("Eye", true, false) as EnemyPart
					assert_true(eye.tone_exempt)
					assert_false(eye.has_part_atlas(), "live Charger eye remains unbaked")
			if id in [&"totem", &"turret"]:
				for target: EnemyView in [view, spawned]:
					assert_false((target.rig().get_node("Body") as CanvasItem).visible)
			if id == &"ember_khan":
				var core_glow := rig.find_child("CoreGlow", true, false) as EnemyPart
				assert_false(core_glow.has_part_atlas())
				assert_false((rig.find_child("Scaffold", true, false) as CanvasItem).visible)
			if id == &"drowned_prior":
				for joint: String in ["Haft", "MaulHead"]:
					var maul_part := rig.find_child(joint, true, false) as EnemyPart
					assert_false(maul_part.has_part_atlas(), joint)
			if id == &"abbess_of_tides":
				for target: EnemyView in [view, spawned]:
					for joint: String in ["Steel", "BladeFire", "Aura", "CoreGlow"]:
						var live_part := target.rig().find_child(joint, true, false) as EnemyPart
						assert_false(live_part.has_part_atlas(), joint)
			if id in [&"ash_caller", &"undertow", &"vent_keeper", &"caster"]:
				for target: EnemyView in [view, spawned]:
					var glow := target.rig().find_child("MouthGlow", true, false) as EnemyPart
					assert_eq(glow.shape, EnemyPart.Shape.GLOW)
					assert_false(glow.has_part_atlas())
			assert_eq(_rig_paint(spawned), _rig_paint(view), String(id))
			if enabled and supported and not uses_atlas:
				var current := _rig_paint(view)
				assert_ne(current, stock, String(id))
				var changed_polygon := false
				for i in current.size():
					if current[i][3] != stock[i][3]:
						changed_polygon = true
				assert_true(changed_polygon, String(id))
				if enhanced.is_empty():
					enhanced = _rig_paint(view)
				assert_eq(_rig_paint(view), enhanced, String(id))
			else:
				assert_eq(_rig_paint(view), stock, String(id))
