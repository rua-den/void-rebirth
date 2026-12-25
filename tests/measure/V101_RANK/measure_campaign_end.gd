extends "res://tests/measure/V101_RANK/campaign_case.gd"
## One full organically played campaign. The shared preparation fixture contains no tests.


func test_campaign_endpoint() -> void:
	if not _guard():
		return
	var area := int(OS.get_environment("CAMPAIGN_AREA"))
	var job := StringName(OS.get_environment("CAMPAIGN_JOB"))
	var level := int(OS.get_environment("CAMPAIGN_LEVEL"))
	var run_seed := int(OS.get_environment("CAMPAIGN_SEED"))
	var naked := OS.get_environment("CAMPAIGN_NAKED") == "1"
	var gear_variant := StringName(OS.get_environment("CAMPAIGN_GEAR"))
	if gear_variant == &"":
		gear_variant = &"default"
	assert_true(gear_variant == &"default" or (area == 5 and gear_variant == &"cinder"))
	var target := StringName("area_%02d" % area)
	var game := _prepare(job, level, area, run_seed, naked, gear_variant)
	if game == null:
		return
	game.async_boundary_checkpoint = false
	assert_true(game.select_area(target).accepted, game.last_message)
	if not _start(game):
		return
	assert_eq(game.director.run.area_id, target)
	assert_eq(game._v101.weapon_family(), CAREERS[job])
	var initial := game._v101.selected_row()
	assert_eq(initial.class_id, "base" if area == 3 else String(job))
	assert_eq(initial.rank_id, "base" if area == 3 else "rank_1")
	assert_eq(initial.run_seed, run_seed)
	assert_eq(initial.level, level)
	assert_eq(game.director.run.wave, 1)
	assert_eq(initial.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
	assert_eq(game.director.run.attempt_id, PRIOR_ATTEMPTS + 1)
	if not naked:
		assert_eq(game._v101.equipped_items().size(), 8)
	var start_skills: Array = initial.skill_loadout.duplicate()
	var start_learned: Dictionary = initial.learned_skills.duplicate()
	var start_gear := _described_gear(game)
	var starting_stats := _described_stats(game)
	for skill: String in start_skills:
		assert_true(V101SkillCombatCatalog.has_definition(StringName(skill)))
		assert_gt(int(start_learned.get(skill, 0)), 0)
	var class_actions := {}
	var weapon_actions := {}
	var boss_phases := {}
	var boss_actions_started := {}
	var phase_transitions := []
	var last_phase := -1
	var miniboss_at := -1
	game.event_published.connect(_receipt)
	var ticks := 0
	var boss_at := -1
	var paid_at_boss_entry := -1
	# Authoritative actor-state samples; no decisions or writes depend on telemetry.
	var hp_entry := []
	var hero_end := []
	var boss_end := []
	var heal_pulses := 0
	var heal_targets := 0
	var healed_hp_total := 0
	var healed_boss_total := 0
	var boss_heal_pulses := 0
	var boss_net_rises := 0
	var boss_net_restored := 0
	var boss_min_hp := -1
	var boss_new_low_tick := -1
	var max_ticks_without_new_low := 0
	var totem_seen := {}
	var totem_samples := 0
	var max_live_totems := 0
	var boss_max_live_totems := 0
	var in_totem_ring_samples := 0
	var target_totem_samples := 0
	var no_target_in_ring_samples := 0
	var wave_first_ticks := {}
	var charge_hits := {}
	var all_boss_hits := {}
	var deaths := 0
	var min_hp := 100
	var outcome := "tick_limit"
	var wave := 1
	for index: int in MAX_TICKS:
		var frame := game.step()
		if frame == null:
			outcome = "unexpected_stop"
			break
		ticks += 1
		wave = game.director.run.wave
		if not wave_first_ticks.has(str(wave)):
			wave_first_ticks[str(wave)] = ticks
		if area == 5 and ticks % 60 == 0:
			# Read-only one-second sample of live geometry and auto-target. These are
			# observations, not proofs of the per-tick cap or target-selection rule.
			var view := game.session.host().snapshot()
			var hero_view := view.find(game.director.player)
			var live_totems := 0
			var near_totem := false
			var targeting_totem := false
			if hero_view != null:
				for candidate: CombatantSnapshot in view.actors:
					if candidate.actor.definition_id != &"totem" or candidate.actor.hp <= 0:
						continue
					live_totems += 1
					totem_seen[candidate.actor.actor.actor_id] = true
					near_totem = near_totem or hero_view.actor.position.distance_to(candidate.actor.position) <= 120.0
					targeting_totem = targeting_totem or hero_view.target.equals(candidate.actor.actor)
				if live_totems > 0:
					totem_samples += 1
				max_live_totems = maxi(max_live_totems, live_totems)
				if game.director.boss_driver.is_active():
					boss_max_live_totems = maxi(boss_max_live_totems, live_totems)
				if near_totem:
					in_totem_ring_samples += 1
					if targeting_totem:
						target_totem_samples += 1
					elif hero_view.target.is_none():
						no_target_in_ring_samples += 1
		if wave == 10 and miniboss_at < 0:
			miniboss_at = ticks
		for event: SimEvent in frame.events:
			if (event.type == SimEvent.ACTION_STARTED and game.director.boss_driver.is_active()
					and event.actor.equals(game.director.boss_driver.boss)):
				var boss_action := String(event.action_def_id)
				boss_actions_started[boss_action] = int(boss_actions_started.get(boss_action, 0)) + 1
			if area == 5:
				if event.type == &"friendly_heal_pulse" and event.action_def_id == &"v101_totem_heal":
					heal_pulses += 1
					if game.director.boss_driver.is_active():
						boss_heal_pulses += 1
				elif event.type == &"ally_healed" and event.action_def_id == &"v101_totem_heal":
					heal_targets += 1
					healed_hp_total += event.amount
					if game.director.boss_driver.is_active() and event.other_actor.equals(game.director.boss_driver.boss):
						healed_boss_total += event.amount
			if boss_at >= 0 and event.type == SimEvent.ATTACK_HIT and event.other_actor.equals(game.director.player):
				var key := String(event.action_def_id)
				all_boss_hits[key] = int(all_boss_hits.get(key, 0)) + event.applied_damage
				if key == "v101_ember_khan_charge":
					charge_hits[str(event.applied_damage)] = int(charge_hits.get(str(event.applied_damage), 0)) + 1
			if event.type == SimEvent.ACTION_STARTED and event.actor.equals(game.director.player):
				if event.action_category == ActionDef.CLASS_ACTIVE:
					class_actions[String(event.action_def_id)] = 1 + int(class_actions.get(String(event.action_def_id), 0))
				elif event.action_category == ActionDef.WEAPON_ACTIVE:
					weapon_actions[String(event.action_def_id)] = 1 + int(weapon_actions.get(String(event.action_def_id), 0))
			if event.type == SimEvent.ACTOR_DIED and not event.actor.equals(game.director.player):
				deaths += 1
		if game.director.boss_driver.is_active():
			if boss_at < 0:
				boss_at = ticks
				paid_at_boss_entry = receipts.size()
				var hero := _live(game)
				hp_entry = [hero.hp(), hero.max_hp()]
			var foe := game.session.host().actor_state(game.director.boss_driver.boss)
			if foe != null:
				var observed_hp := foe.hp()
				if not boss_end.is_empty() and observed_hp > int(boss_end[0]):
					boss_net_rises += 1
					boss_net_restored += observed_hp - int(boss_end[0])
				if boss_min_hp < 0 or observed_hp < boss_min_hp:
					if boss_new_low_tick >= 0:
						max_ticks_without_new_low = maxi(max_ticks_without_new_low, ticks - boss_new_low_tick)
					boss_min_hp = observed_hp
					boss_new_low_tick = ticks
				boss_end = [observed_hp, foe.max_hp()]
			var phase_number := game.director.boss_driver.phase()
			var phase := str(phase_number)
			if phase_number != last_phase:
				phase_transitions.append(phase_number)
				last_phase = phase_number
			if not boss_phases.has(phase):
				boss_phases[phase] = ticks
		var actor := _live(game)
		if actor != null and actor.max_hp() > 0:
			hero_end = [actor.hp(), actor.max_hp()]
			min_hp = mini(min_hp, floori(100.0 * actor.hp() / actor.max_hp()))
		if game.director.run.conquered():
			outcome = "clear"
			if not boss_end.is_empty():
				boss_end[0] = 0
			break
		if game.app_state == MvpGame.AppState.FAILED or game.director.is_failed():
			outcome = "death"
			if not hero_end.is_empty():
				hero_end[0] = 0
			min_hp = 0
			break
	var row := game._v101.selected_row()
	if boss_new_low_tick >= 0:
		max_ticks_without_new_low = maxi(max_ticks_without_new_low, ticks - boss_new_low_tick)
	var boss_paid := receipts.size() - paid_at_boss_entry if paid_at_boss_entry >= 0 else 0
	var result := {"area": area, "job": String(job), "entry_level": level, "seed": run_seed, "naked": naked, "outcome": outcome,
		"wave": wave, "ticks": ticks, "min_hp_pct": min_hp, "nonplayer_deaths": deaths, "kills_per_sim_min": snappedf(deaths * 3600.0 / maxi(ticks, 1), 0.01),
		"paid_kills": receipts.size(), "duplicate_receipts": duplicate_receipts, "boss_ticks": (ticks - boss_at if boss_at >= 0 else -1),
		"earned_xp": earned_xp, "end_level": row.level, "end_exp": row.exp, "item_offers": offered, "admitted": admitted,
		"exp_reserve_x100": row.exp_reserve, "boss_start_tick": boss_at, "boss_phase_first_ticks": boss_phases,
		"phase_transitions": phase_transitions, "boss_actions_started": boss_actions_started,
		"wave10_start_tick": miniboss_at, "attempt_id": game.director.run.attempt_id, "first_loot_state": initial.first_loot_state, "starting_class": initial.class_id, "starting_rank": initial.rank_id, "start_skill_loadout": start_skills, "career_family": String(CAREERS[job]),
		"boss_entry_player_hp": hp_entry, "terminal_player_hp": hero_end, "last_boss_hp": boss_end,
		"charge_hits_by_damage": charge_hits, "boss_wave_incoming_damage": all_boss_hits, "class_casts": class_actions, "weapon_casts": weapon_actions,
		"admitted_templates": named_admitted, "offers_by_template": drops, "loot_errors": reward_errors,
		"gear_variant": String(gear_variant), "gear_set": String(_gear_set(area, level, gear_variant)), "start_gear": start_gear,
		"start_stats": starting_stats, "learned_skill_ranks": start_learned, "wave_first_ticks": wave_first_ticks,
		"boss_net_hp_rises": boss_net_rises, "boss_net_restored_lower_bound": boss_net_restored,
		"boss_min_hp": 0 if outcome == "clear" else boss_min_hp, "boss_max_ticks_without_new_low": max_ticks_without_new_low,
		"boss_window_paid_kills": boss_paid,
		"totem_heal_pulses": heal_pulses, "totem_heal_events": heal_targets, "totem_healed_hp": healed_hp_total,
		"boss_wave_totem_heal_pulses": boss_heal_pulses, "totem_healed_boss_hp": healed_boss_total,
		"totem_sample_seconds": totem_samples, "sampled_distinct_totems": totem_seen.size(),
		"sampled_max_live_totems": max_live_totems, "sampled_boss_max_live_totems": boss_max_live_totems,
		"in_totem_ring_samples": in_totem_ring_samples, "target_totem_samples_in_ring": target_totem_samples,
		"no_target_samples_in_ring": no_target_in_ring_samples}
	assert_false(weapon_actions.is_empty(), "Equipped family must actually cast its weapon action")
	if not start_skills.is_empty():
		assert_false(class_actions.is_empty(), "Upper-band slotted skills must actually cast")
	assert_eq(duplicate_receipts, 0)
	assert_eq(reward_errors, 0)
	assert_true(outcome in ["clear", "death"], str(result))
	assert_gt(earned_xp, 0)
	if area == 5:
		assert_lte(max_live_totems, 2, "Sampled live Totem cap")
		assert_true(phase_transitions in [[], [1], [1, 2]], "Abbess phases may not repeat or regress")
		assert_lte(boss_paid, 1, "Boss-summoned Totems pay no reward")
	if outcome == "clear":
		assert_eq(wave, 21)
		assert_true(game._v101.loop_world().areas[String(target)].cleared)
		if area == 5:
			assert_eq(phase_transitions, [1, 2], "Organic Abbess clear through both phases")
			assert_eq(boss_paid, 1, "Only the final boss is paid during the Abbess fight")
	elif outcome == "death":
		var attempt := game.director.run.attempt_id
		assert_true(game.retry().accepted, game.last_message)
		assert_eq(game.director.run.area_id, target)
		assert_eq(game.director.run.wave, wave)
		assert_gt(game.director.run.attempt_id, attempt)
	print("CAMPAIGN_END " + JSON.stringify(result))
