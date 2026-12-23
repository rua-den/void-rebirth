extends GutTest
## The warning's impact tick and zone end line up with the simulation's own hits.

const Layer = preload("res://game/presentation/fx/telegraph_layer.gd")
const Sim = preload("res://tests/integration/V101_LOOP_ARCHETYPES/support_rig.gd")


func test_warning_impact_and_zone_end_match_the_simulation_hits() -> void:
	var sim := Sim.new(Vector2.ZERO)
	var boss := sim.add(AreaBossContent.spawn(&"mire_matron", Vector2(150, 0), 1))
	assert_true(sim.diag.is_valid(), sim.diag.summary())
	var zone: Dictionary = AreaBossContent.record(&"mire_matron")["actions"][&"v101_mire_matron_lob"]["zone"]
	var layer := Layer.new()
	add_child_autofree(layer)
	layer.observe_snapshot(sim.host.snapshot())
	assert_eq(sim.host.request_scripted_action(boss, sim.player, &"v101_mire_matron_lob"), &"")
	var impact := -1
	var hits: Array[int] = []
	var full_at := -1
	var gone_at := -1
	for i: int in 400:
		var result: StepResult = sim.host.step()
		var snapshot: SimulationSnapshot = sim.host.snapshot()
		layer.observe_snapshot(snapshot)
		for row: Dictionary in CombatVisualProjection.resolved_events(result):
			layer.apply_action_row(row)
			if row.has("area_impact_tick"):
				impact = int(row["area_impact_tick"])
		for event: SimEvent in result.events:
			if event.type == SimEvent.ATTACK_HIT and event.actor.equals(boss):
				hits.append(event.tick)
		# The first frame after the step that ran tick N shows time N.
		layer.sample(0.0)
		var slots := layer.active_slots()
		if full_at < 0 and not slots.is_empty() and slots[0].progress >= 1.0:
			full_at = result.tick
		if impact >= 0 and gone_at < 0 and slots.is_empty():
			gone_at = result.tick
			break
	var first := hits.min() as int if not hits.is_empty() else -1
	assert_gt(impact, 0)
	assert_eq(first, impact, "the fill completes on the tick the simulation hits")
	assert_eq(full_at, impact)
	var last := hits.max() as int if not hits.is_empty() else -1
	assert_gt(hits.size(), 3, "initial hit and zone pulses: %s" % str(hits))
	assert_eq(last, impact + int(zone["duration_ticks"]), "last pulse")
	assert_eq(gone_at, last, "the zone leaves with its last pulse")
