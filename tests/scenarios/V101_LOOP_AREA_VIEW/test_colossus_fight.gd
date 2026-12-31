extends GutTest
## A real Colossus fight up to its first Exposed window, through the real presentation.

const Rig = preload("res://tests/integration/V101_LOOP_AREA_RUNTIME/area_rig.gd")
const EnemyFixture = preload("res://tests/unit/V04/enemy_test_support.gd")

var _owns := false
var _rig: Rig


func after_each() -> void:
	if _rig != null:
		_rig.dispose()
		_rig = null
	if _owns:
		Rig.clean()
		_owns = false


func test_quarry_atlas_uses_the_same_rig_and_windup_in_both_facings() -> void:
	var layer := EnemyLayer.new()
	add_child_autofree(layer)
	var quarry := EnemyFixture.actor(1, &"quarry_colossus", Vector2(56, 32))
	var gearwright := EnemyFixture.actor(2, &"gearwright", Vector2.ZERO)
	var ember_khan := EnemyFixture.actor(3, &"ember_khan", Vector2.ZERO)
	layer.render(EnemyFixture.snapshot([quarry, gearwright, ember_khan]))
	var boss := layer.view_for(quarry.actor.actor)
	var rig := boss.rig()
	var fist := rig.find_child("NearFist", true, false) as EnemyPart
	var stock_bounds := boss.silhouette_bounds()
	var stock_anchor := boss.hp_bar_anchor()
	assert_false(fist.has_part_atlas(), "stock art before opt-in")
	assert_true(boss.play_windup(1.0))
	boss.restore_current_facing(Vector2.RIGHT, 1)
	var rest := boss.to_local(fist.global_position)
	boss.advance(0.70)
	var wound := boss.to_local(fist.global_position)
	assert_gt(rest.distance_to(wound), 10.0, "the original rig winds up the striking fist")
	var progress := boss.windup_progress()
	layer.set_enemy_motion(true, true)
	assert_eq(boss.rig(), rig)
	assert_true(rig.visible)
	assert_false(boss.has_node("R01Art"), "High-detail takes precedence over full-frame motion")
	for part_name: String in ["Head", "Torso", "NearFist", "BackFoot"]:
		var part := rig.find_child(part_name, true, false) as EnemyPart
		assert_true(part.has_part_atlas(), "paint is mounted on " + part_name)
	var gearwright_rig := layer.view_for(gearwright.actor.actor).rig()
	var gearwright_fist := gearwright_rig.find_child("NearFist", true, false) as EnemyPart
	var gearwright_atlas := gearwright_fist.get("_part_atlas") as Texture2D
	assert_not_null(gearwright_atlas, "Gearwright uses its own R01 atlas")
	if gearwright_atlas != null:
		assert_eq(gearwright_atlas.resource_path, "res://assets/characters/gearwright_part_atlas/gearwright_parts.png")
		assert_ne(gearwright_atlas, fist.get("_part_atlas"), "Shared rig does not share boss art")
	assert_false((gearwright_rig.find_child("Scaffold", true, false) as CanvasItem).visible)
	var khan_rig := layer.view_for(ember_khan.actor.actor).rig()
	var khan_fist := khan_rig.find_child("NearFist", true, false) as EnemyPart
	var khan_atlas := khan_fist.get("_part_atlas") as Texture2D
	assert_not_null(khan_atlas, "Ember Khan uses its own R01 atlas")
	if khan_atlas != null:
		assert_eq(khan_atlas.resource_path, "res://assets/characters/ember_khan_part_atlas/ember_khan_parts.png")
		assert_ne(khan_atlas, fist.get("_part_atlas"), "Shared rigs must not share boss art")
	assert_almost_eq(boss.windup_progress(), progress, 0.0001)
	assert_almost_eq(boss.to_local(fist.global_position), wound, Vector2.ONE * 0.001)
	assert_eq(boss.silhouette_bounds(), stock_bounds)
	assert_eq(boss.hp_bar_anchor(), stock_anchor)
	boss.restore_current_facing(Vector2.LEFT, 2)
	assert_true(boss.guard_visible())
	assert_almost_eq(boss.guard_angle(), PI, 0.0001)
	assert_almost_eq(boss.to_local(fist.global_position), Vector2(-wound.x, wound.y), Vector2.ONE * 0.001)
	layer.set_enemy_motion(false, false)
	assert_eq(boss.rig(), rig)
	assert_true(rig.visible)
	assert_false(boss.has_node("R01Art"))
	assert_almost_eq(boss.windup_progress(), progress, 0.0001)
	for part: EnemyPart in rig.parts() + khan_rig.parts():
		assert_false(part.has_part_atlas(), "stock painter restored on " + String(part.name))


func test_slam_position_and_guard_arc_through_exposed() -> void:
	_owns = Rig.guard(self)
	if not _owns:
		return
	_rig = Rig.new(&"area_03", 29, {&"str": 50, &"vit": 50}, 11, 21)
	assert_eq(_rig.errors, PackedStringArray())
	var view := ArenaView.new()
	add_child_autofree(view)
	view.set_area(&"area_03")
	view.enemy_layer().set_enemy_motion(false, true)
	var projection := CombatVisualProjection.new()
	var seen := {"slam": 0, "hidden": 0, "shown_after": 0, "exposed": 0, "mismatch": 0, "angle_error": 0.0, "impact": -1, "at": Vector2.INF}
	_rig.session.stepped.connect(func(result: StepResult) -> void:
		var snapshot: SimulationSnapshot = _rig.session.host().snapshot(true)
		view.render(snapshot, true)
		var rows := projection.prepare(result, false, snapshot)
		view.apply_typed_combat_events(rows)
		view.present_frame(1.0)
		var boss: CombatantSnapshot
		for entry: CombatantSnapshot in snapshot.actors:
			if entry.actor.definition_id == &"quarry_colossus":
				boss = entry
		if boss == null:
			return
		var enemy := view.enemy_layer().view_for(boss.actor.actor)
		if enemy == null:
			return
		for row: Dictionary in rows:
			if row.get("type") == SimEvent.ACTION_STARTED and row.has("area_shape") and seen["slam"] == 0:
				seen["slam"] = 1
				seen["impact"] = int(row["area_impact_tick"])
				seen["at"] = boss.actor.position
				var slot = view.telegraph_layer().active_slots().back()
				assert_almost_eq(slot.position.distance_to(boss.actor.position), 0.0, 0.01, "slam is centred on the boss")
				assert_eq(slot.position, row["area_shape"]["center"])
				assert_almost_eq(slot.radius, 110.0, 0.001)
		if not enemy.is_dying():
			seen["angle_error"] = maxf(seen["angle_error"], absf(angle_difference(enemy.guard_angle(), boss.facing.angle())))
			var exposed: bool = _rig.director.boss_driver.is_exposed(snapshot.tick)
			seen["exposed"] += 1 if exposed else 0
			seen["mismatch"] += 1 if exposed == enemy.guard_visible() else 0
			seen["hidden"] += 0 if enemy.guard_visible() else 1
			if seen["hidden"] > 0 and enemy.guard_visible():
				seen["shown_after"] += 1)
	for i: int in 1500:
		_rig.session.step()
		if i % 60 == 0:
			await wait_frames(1)
		if seen["shown_after"] > 5 or _rig.director.is_failed():
			break
	assert_false(_rig.director.is_failed())
	assert_eq(seen["slam"], 1)
	assert_gt(seen["exposed"], 100, "the authored window ran")
	assert_gt(seen["shown_after"], 5, "the arc returns")
	assert_lte(seen["mismatch"], 2, "arc hidden exactly while the driver says Exposed (boundary tick)")
	assert_almost_eq(seen["angle_error"], 0.0, 0.001)
