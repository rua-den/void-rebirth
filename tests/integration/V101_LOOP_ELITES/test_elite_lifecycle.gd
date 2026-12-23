extends GutTest
## P1-WP08: the alive cap counts only the elites of the running attempt, an elite keeps its
## numbers across stat replacements and its released shot outlives it.

const Isolation = preload("res://tests/integration/V101_LOOP_ELITES/test_elite_isolation.gd")


class EliteRig extends Isolation.EliteRig:
	var results: Array[SimEvent] = []

	func _on_step(result: StepResult) -> void:
		super(result)
		results.append_array(result.events)


func _block() -> Dictionary:
	var block := WorldProgressionState.initial_wire()
	block["area_unlocks"] = ["area_01", "area_02", "area_03"]
	block["areas"]["area_01"] = {"next_wave": 30, "cleared": true, "boss_clears": 1}
	block["areas"]["area_02"] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	block["foundation_complete"] = true
	return block


func _rig(area_id: StringName = &"area_02", wave: int = 15) -> Isolation.EliteRig:
	var rig := Isolation.EliteRig.new(_block())
	rig.chance = StatRegistry.BPS
	rig.level = 20
	assert_eq(rig.enter(area_id, false, wave), WorldSelectionService.Result.OK)
	return rig


func _elites(rig: Isolation.EliteRig) -> Array[CombatantSnapshot]:
	var out: Array[CombatantSnapshot] = []
	for entry: CombatantSnapshot in rig.session.snapshot().actors:
		if entry.elite_affix != &"":
			out.append(entry)
	return out


func _step(rig: Isolation.EliteRig, ticks: int) -> void:
	for tick: int in ticks:
		rig.session.step()


func _fill(rig: Isolation.EliteRig, label: String) -> void:
	# A count carried over from the previous attempt would hold new promotions below the cap.
	_step(rig, 600)
	assert_eq(_elites(rig).size(), EliteAffixes.MAX_ALIVE, label)
	var spawner := rig.session.spawner()
	assert_eq(spawner.elites.alive_count(rig.session.host(), spawner.get("_spawn_to_actor")),
		EliteAffixes.MAX_ALIVE, label)


func test_the_cap_restarts_after_retry_area_change_and_reopen() -> void:
	var rig := _rig()
	_fill(rig, "first attempt")
	rig.kill_player()
	rig.restart()
	_fill(rig, "retry")
	rig.leave()
	assert_eq(rig.enter(&"area_03", false, 15), WorldSelectionService.Result.OK)
	_fill(rig, "area change")
	rig.leave()
	var reopened := _rig()
	_fill(reopened, "reopen")
	assert_eq(rig.errors, PackedStringArray())
	assert_eq(reopened.errors, PackedStringArray())
	reopened.leave()


func test_stat_replacements_keep_one_copy_of_the_elite_rows() -> void:
	var rig := _rig()
	_step(rig, 600)
	var elite := _elites(rig)[0]
	var ref := elite.actor.actor
	var host := rig.session.host()
	var row := EnemyArchetypeContent.area_row(&"area_02", elite.actor.definition_id)
	var diag := ValidationResult.new()
	var rows := rig.service.run_content().phase_rows(elite.actor.definition_id, 15, false, diag)
	assert_true(diag.is_valid(), diag.summary())
	var seen: Array = []
	var empty: Array[TypedStatContribution] = []
	for replacement: Array[TypedStatContribution] in [rows, rows, empty, empty]:
		assert_eq(host.queue_stat_change_v101(ref, host.actor_state(ref).level(), replacement), &"")
		_step(rig, 1)
		var stats := host.actor_state(ref).final_stats()
		seen.append([stats.max_hp, stats.physical_atk, stats.magic_atk, stats.physical_def])
	assert_eq(seen[1], seen[0], "a second replacement stacks nothing")
	assert_eq(seen[3], seen[2])
	assert_eq(seen[2][0], int(row["max_hp"]) * 3, "the elite rows survive an empty replacement")
	rig.leave()


func test_an_elite_spitter_shot_lands_after_its_source_died() -> void:
	var rig := EliteRig.new(_block())
	rig.chance = StatRegistry.BPS
	rig.level = 20
	assert_eq(rig.enter(&"area_02", false, 15), WorldSelectionService.Result.OK)
	var shooter: ActorRef = null
	var damage := 0
	var landed: Array[int] = []
	for tick: int in 3000:
		if shooter == null:
			# Only a Spitter may keep an elite slot.
			for entry: CombatantSnapshot in _elites(rig):
				if entry.actor.definition_id != &"spitter":
					rig._fell(entry.actor.actor, false)
		rig.session.step()
		for event: SimEvent in rig.results:
			if shooter == null and event.type == SimEvent.PROJECTILE_RELEASED and event.origin_family_id == &"spitter":
				var source := rig.session.host().actor_snapshot(event.actor)
				if source != null and source.elite_affix != &"":
					shooter = event.actor.duplicate_ref()
					var stats := rig.session.host().actor_state(shooter).final_stats()
					damage = maxi(stats.physical_atk, stats.magic_atk)
			elif shooter != null and event.type == SimEvent.ATTACK_HIT and event.actor.equals(shooter):
				landed.append(event.applied_damage)
		rig.results.clear()
		if shooter != null and rig.session.host().actor_state(shooter) != null and landed.is_empty():
			rig._fell(shooter, false)
		if not landed.is_empty():
			break
	assert_not_null(shooter, "an elite Spitter fired")
	assert_eq(landed, [damage] as Array[int], "its elite attack still lands once")
	rig.leave()


func test_a_pending_volatile_stays_in_its_attempt_and_crosses_a_wave_of_it() -> void:
	var rig := EliteRig.new(_block())
	rig.chance = StatRegistry.BPS
	rig.level = 20
	rig.pool = [EliteAffixes.VOLATILE]
	assert_eq(rig.enter(&"area_02", false, 1), WorldSelectionService.Result.OK)
	# The last enemies of wave 1 are elites: the wave ends while their warnings are pending.
	var delivery: ActionDelivery = null
	for tick: int in 900:
		rig.session.step()
		for entry: CombatantSnapshot in rig.session.snapshot().actors:
			if entry.team == Combatant.Team.ENEMY:
				rig._fell(entry.actor.actor, false)
		delivery = rig.session.host().get("_delivery")
		if not rig.cleared_waves.is_empty():
			break
	assert_eq(rig.cleared_waves, [1] as Array[int])
	assert_gt(delivery.detached_count(), 0, "completion of the wave does not cancel a shown warning")
	for retry: String in ["retry", "area change"]:
		if retry == "retry":
			rig.kill_player()
			rig.restart()
		else:
			rig.leave()
			assert_eq(rig.enter(&"area_03", false, 1), WorldSelectionService.Result.OK)
		assert_eq((rig.session.host().get("_delivery") as ActionDelivery).detached_count(), 0, retry)
		rig.results.clear()
		_step(rig, 60)
		var bursts := rig.results.filter(func(event: SimEvent) -> bool: return event.area_detached)
		assert_eq(bursts.size(), 0, retry)
		# Leave one warning pending for the next transition.
		for entry: CombatantSnapshot in _elites(rig):
			rig._fell(entry.actor.actor, false)
		_step(rig, 1)
		assert_gt((rig.session.host().get("_delivery") as ActionDelivery).detached_count(), 0, retry)
	assert_eq(rig.errors, PackedStringArray())
	rig.leave()
