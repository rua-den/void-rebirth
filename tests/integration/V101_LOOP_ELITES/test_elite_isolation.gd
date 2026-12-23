extends GutTest
## P1-WP08: elites live on their own stream. Area 01 is untouched, Area 02 placement draws do
## not move, at most two elites live at once and a seed reproduces them.

const Rig = preload("res://tests/integration/V101_LOOP_AREA_RUNTIME/live_rig.gd")


class EliteRig extends Rig:
	var chance := EliteAffixes.CHANCE_BPS
	var enabled := true
	var pool: Array[StringName] = EliteAffixes.AFFIX_IDS
	var placed: Array = []  # [spawn id, x, y, tick]
	var affixes: Array = []  # [spawn id, affix]
	var most_alive := 0
	var steps: Array = []

	func _open_session() -> void:
		super()
		var spawner := session.spawner()
		spawner.elites.chance_bps = chance
		spawner.elites.enabled = enabled
		spawner.elites.affix_pool = pool.duplicate()
		if not spawner.placed.is_connected(_on_placed):
			spawner.placed.connect(_on_placed)
		if not session.stepped.is_connected(_on_step):
			session.stepped.connect(_on_step)

	func _on_placed(result: SpawnResult) -> void:
		var snapshot := session.host().actor_snapshot(result.actor)
		placed.append([result.spawn_id, snapshot.actor.position.x, snapshot.actor.position.y, session.host().tick()])
		var affix := session.spawner().elite_affix_of(result.spawn_id)
		assert(snapshot.elite_affix == affix)
		if affix != &"":
			affixes.append([result.spawn_id, affix])

	func _on_step(result: StepResult) -> void:
		var alive := 0
		var row: Array = [result.tick]
		for entry: CombatantSnapshot in session.snapshot().actors:
			if entry.elite_affix != &"":
				alive += 1
			row.append([entry.actor.actor.actor_id, entry.actor.definition_id, entry.actor.position,
				entry.actor.hp, entry.actor.max_hp])
		for event: SimEvent in result.events:
			row.append([event.type, event.actor.actor_id, event.amount])
		steps.append(row)
		most_alive = maxi(most_alive, alive)


func _cleared_block() -> Dictionary:
	var block := WorldProgressionState.initial_wire()
	block["area_unlocks"] = ["area_01", "area_02", "area_03"]
	block["areas"]["area_01"] = {"next_wave": 30, "cleared": true, "boss_clears": 1}
	block["areas"]["area_02"] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	block["foundation_complete"] = true
	return block


func _run(area_id: StringName, enabled: bool, chance: int, waves: int = 3) -> EliteRig:
	var rig := EliteRig.new(_cleared_block())
	rig.enabled = enabled
	rig.chance = chance
	rig.level = 20
	assert_eq(rig.enter(area_id, false, 1), WorldSelectionService.Result.OK)
	assert_true(rig.run(func() -> bool: return rig.cleared_waves.size() == waves))
	assert_eq(rig.errors, PackedStringArray())
	rig.leave()
	return rig


func test_area_01_is_identical_with_elites_compiled_in_even_at_certain_chance() -> void:
	var off := _run(&"area_01", false, StatRegistry.BPS, 2)
	var on := _run(&"area_01", true, StatRegistry.BPS, 2)
	assert_eq(on.affixes, [])
	assert_eq(on.placed, off.placed)
	assert_eq(on.steps, off.steps)


func test_toggling_elites_moves_no_placement_draw_in_areas_02_and_03() -> void:
	for area_id: StringName in [&"area_02", &"area_03"]:
		var off := _run(area_id, false, StatRegistry.BPS)
		var on := _run(area_id, true, StatRegistry.BPS)
		assert_eq(off.affixes, [])
		assert_gt(on.affixes.size(), 2, "%s promoted spawns" % area_id)
		assert_eq(on.placed, off.placed, "%s: same spawns, positions and ticks" % area_id)


func test_never_more_than_two_alive_and_a_dead_elite_frees_a_slot() -> void:
	var rig := EliteRig.new(_cleared_block())
	rig.chance = StatRegistry.BPS
	rig.level = 20
	assert_eq(rig.enter(&"area_02", false, 15), WorldSelectionService.Result.OK)
	# Nothing dies: the wave fills while every roll succeeds.
	for tick: int in 600:
		rig.session.step()
	assert_gt(rig.placed.size(), EliteAffixes.MAX_ALIVE + 2)
	assert_eq(rig.affixes.size(), EliteAffixes.MAX_ALIVE, "Capped rolls are skipped.")
	assert_eq(rig.most_alive, EliteAffixes.MAX_ALIVE)
	var seen := rig.placed.size()
	rig._fell(rig.session.spawner().actor_for(rig.affixes[0][0]), false)
	for tick: int in 90:
		rig.session.step()
	assert_gt(rig.placed.size(), seen)
	assert_eq(rig.affixes.size(), EliteAffixes.MAX_ALIVE + 1, "The freed slot goes to a new spawn.")
	assert_eq(rig.most_alive, EliteAffixes.MAX_ALIVE)
	rig.leave()


func test_a_seed_reproduces_elites_through_the_director() -> void:
	var first := _run(&"area_03", true, 2500)
	var second := _run(&"area_03", true, 2500)
	assert_gt(first.affixes.size(), 0)
	assert_eq(second.affixes, first.affixes)
	assert_eq(second.steps, first.steps)
