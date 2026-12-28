extends GutTest
## A real Area 02 boss fight through the real projection and ArenaView: warnings appear with
## the published geometry, nodes stay bounded and nothing survives the run.

const Rig = preload("res://tests/integration/V101_LOOP_AREA_RUNTIME/area_rig.gd")
const TICKS: int = 900

var _owns := false
var _rig: Rig


func after_each() -> void:
	if _rig != null:
		_rig.dispose()
		_rig = null
	if _owns:
		Rig.clean()
		_owns = false


func test_matron_fight_warnings_and_node_budget() -> void:
	_owns = Rig.guard(self)
	if not _owns:
		return
	_rig = Rig.new(&"area_02", 18, {&"str": 50, &"vit": 50}, 11, 21)
	assert_eq(_rig.errors, PackedStringArray())
	var view := ArenaView.new()
	add_child_autofree(view)
	view.set_area(&"area_02")
	var projection := CombatVisualProjection.new()
	var telegraphs := view.telegraph_layer()
	var seen := {"warnings": 0, "zones": 0, "boss": false}
	_rig.session.stepped.connect(func(result: StepResult) -> void:
		var snapshot: SimulationSnapshot = _rig.session.host().snapshot(true)
		view.render(snapshot, true)
		var rows := projection.prepare(result, false, snapshot)
		view.apply_typed_combat_events(rows)
		view.present_frame(0.5)
		for entry: CombatantSnapshot in snapshot.actors:
			if entry.actor.definition_id == &"mire_matron":
				seen["boss"] = true
		for row: Dictionary in rows:
			if row.has("area_shape"):
				seen["warnings"] += 1
				var slot = telegraphs.active_slots().back()
				assert_almost_eq(slot.radius, float(row["area_shape"]["radius"]), 0.001))
	var nodes := telegraphs.find_children("*", "", true, false).size()
	for i: int in TICKS:
		_rig.session.step()
		for slot in telegraphs.active_slots():
			if slot.zone_live:
				seen["zones"] += 1
		if i % 30 == 0:
			await wait_frames(1)
		if not _rig.director.boss_driver.is_active() and seen["boss"]:
			break
	assert_true(seen["boss"])
	assert_gt(seen["warnings"], 0)
	assert_gt(seen["zones"], 0)
	assert_eq(telegraphs.find_children("*", "", true, false).size(), nodes)
	var snapshot: SimulationSnapshot = _rig.session.host().snapshot()
	assert_lte(view.enemy_layer().live_count(), snapshot.actors.size())
	var last_player := view.get_node_or_null("PlayerStickmanRig")
	view.clear_presentation()
	assert_eq(telegraphs.active_count(), 0)
	await wait_process_frames(2)
	assert_false(is_instance_valid(last_player), "the detached rig is freed at frame teardown")
