extends "res://tests/measure/V101_RANK/campaign_case.gd"
## One full organically played campaign. The shared preparation fixture contains no tests.


# Healing is dispatched after committed damage/deaths. Pulse geometry uses the
# detached event center and same-completed-step boss snapshot. The HP immediately
# before each successful heal is reconstructed from the final HP and ordered actual
# heal deltas for that tick. Never mutate actor state or infer a missed heal as paid.
func _record_boss_pulse_geometry(game: MvpGame, frame: StepResult, trace: Dictionary) -> void:
	if not game.director.boss_driver.is_active():
		return
	var boss := game.director.boss_driver.boss
	var pulse_count := 0
	var healed_total := 0
	for event: SimEvent in frame.events:
		if event.type == &"friendly_heal_pulse" and event.action_def_id == &"v101_totem_heal":
			pulse_count += 1
		elif event.type == &"ally_healed" and event.action_def_id == &"v101_totem_heal" and event.other_actor.equals(boss):
			healed_total += event.amount
	if pulse_count == 0:
		return
	var victim := game.session.host().actor_snapshot(boss)
	if victim == null or victim.actor.hp <= 0:
		return
	var hp := victim.actor.hp - healed_total
	if hp < 0:
		trace.reconstruction_errors += 1
		return
	for event: SimEvent in frame.events:
		if event.type == &"friendly_heal_pulse" and event.action_def_id == &"v101_totem_heal" and event.area_shape != null:
			var distance := event.area_shape.center.distance_to(victim.actor.position)
			trace.pulse_samples += 1
			trace.min_distance = distance if trace.min_distance < 0 else minf(float(trace.min_distance), distance)
			trace.max_distance = maxf(float(trace.max_distance), distance)
			if TargetSelector.within_reach(event.area_shape.center, victim.actor.position, event.area_shape.radius):
				trace.in_radius += 1
				if hp >= victim.actor.max_hp:
					trace.in_radius_full += 1
				else:
					trace.in_radius_wounded += 1
		elif event.type == &"ally_healed" and event.action_def_id == &"v101_totem_heal" and event.other_actor.equals(boss):
			trace.actual_heals += 1
			if trace.examples.size() < 8:
				trace.examples.append({"tick": event.tick, "source": event.actor.actor_id,
					"hp_before": hp, "hp_after": hp + event.amount, "actual": event.amount})
			hp += event.amount
	if hp != victim.actor.hp:
		trace.reconstruction_errors += 1


# W8 read-only runtime trace. No test decision changes the actor, RNG, wave or
# rewards. Per-step boss samples record live bodies; ordinary samples once per
# simulated second are observations, not proofs of live+pending cap boundaries.
class RustTrace extends RefCounted:
	var boss := ActorRef.none()
	var enemy_actions := {}
	var enemy_projectiles := {}
	var enemy_hits := {}
	var charges := {}
	var last_miss := {}
	var miss_gaps := []
	var dash_miss_contract_errors := 0
	var sampled_roles := {}
	var boss_turrets := {}
	var boss_chargers := {}
	var max_ordinary_turrets := 0
	var max_boss_turrets := 0
	var max_turrets_phase1 := 0
	var max_turrets_phase2 := 0
	var phase2_hp := []
	var expected_duration := 0
	var declared_from := -1
	var declared_windows := []
	var declared_action_starts := {}
	var effective_action_starts := {}
	var effective_ticks := 0
	var exposed_remaining_max := 0
	var effective_declared_mismatches := 0
	var boss_hits_in_effective := {}
	var damage_to_boss := {}
	var overheat_warnings := []
	var last_observed_tick := -1

	func _inc(bucket: Dictionary, id: String, amount: int = 1) -> void:
		bucket[id] = int(bucket.get(id, 0)) + amount

	func _charge(action: StringName) -> bool:
		return action in [&"v101_charger_charge", &"v101_iron_bailiff_charge"]

	func _cast_key(event: SimEvent) -> String:
		return "%d:%d" % [event.actor.actor_id, event.action_sequence]

	# The W8 driver schedules Exposed beginning on the exact next tick after
	# the vent impact. Query the driver with the next authoritative host tick
	# immediately before stepping; turret actions are not boss attacks.
	func exposed_before_step(game: MvpGame) -> bool:
		return (game.director.boss_driver.is_active()
			and game.director.boss_driver.is_exposed(game.session.host().tick()))

	func observe(game: MvpGame, frame: StepResult, wave: int, effective: bool) -> void:
		last_observed_tick = frame.tick
		var driver := game.director.boss_driver
		var active := driver.is_active()
		if active:
			boss = driver.boss.duplicate_ref()
		var declared := active and driver.is_exposed(frame.tick)
		if active:
			exposed_remaining_max = maxi(exposed_remaining_max, driver.exposed_remaining(frame.tick))
			if declared != effective:
				effective_declared_mismatches += 1
		if declared and declared_from < 0:
			declared_from = frame.tick
			expected_duration = driver.exposed_total(frame.tick)
		elif not declared and declared_from >= 0:
			var duration := frame.tick-declared_from
			declared_windows.append({"from":declared_from,"until":frame.tick,"ticks":duration,
				"expected":expected_duration,"completed":active})
			declared_from = -1
		if effective:
			effective_ticks += 1
		if active and driver.phase() >= 2 and phase2_hp.is_empty():
			var value := game.session.host().actor_state(boss)
			if value != null:
				phase2_hp = [value.hp(), value.max_hp(), frame.tick]
		if active or frame.tick % 60 == 0:
			var view := game.session.host().snapshot()
			var turrets := 0
			for body: CombatantSnapshot in view.actors:
				if body.team != Combatant.Team.ENEMY or body.actor.hp <= 0:
					continue
				var id := body.actor.definition_id
				sampled_roles[str(body.actor.actor.actor_id)] = String(id)
				if id == &"turret":
					turrets += 1
					if active:
						boss_turrets[str(body.actor.actor.actor_id)] = true
				if active and id == &"charger":
					boss_chargers[str(body.actor.actor.actor_id)] = true
			if active:
				max_boss_turrets = maxi(max_boss_turrets, turrets)
				if driver.phase() == 1:
					max_turrets_phase1 = maxi(max_turrets_phase1, turrets)
				else:
					max_turrets_phase2 = maxi(max_turrets_phase2, turrets)
			elif wave < 21:
				max_ordinary_turrets = maxi(max_ordinary_turrets, turrets)
		for event: SimEvent in frame.events:
			var id := String(event.action_def_id)
			var hero := event.actor.equals(game.director.player)
			var source := event.actor.actor_id
			if event.type == SimEvent.ACTION_STARTED and not hero:
				_inc(enemy_actions,id)
				if last_miss.has(source):
					miss_gaps.append(event.tick - int(last_miss[source]))
					last_miss.erase(source)
				if event.actor.equals(boss):
					if declared:
						_inc(declared_action_starts,id)
					if effective:
						_inc(effective_action_starts,id)
					if "overheat" in id:
						overheat_warnings.append({"start":event.tick,"warning":event.area_warning_tick,
							"impact":event.area_impact_tick,"end":event.end_tick})
				if _charge(event.action_def_id):
					charges[_cast_key(event)] = {"id":id,"start":event.tick,"hits":0,"damage":0,
						"misses":0,"cancelled":0,"terminal_tick":-1,"warning":event.area_warning_tick,
						"impact":event.area_impact_tick,"end_tick":event.end_tick}
			elif event.type == SimEvent.PROJECTILE_RELEASED and not hero:
				_inc(enemy_projectiles,id)
			elif event.type == SimEvent.ATTACK_HIT:
				if not hero:
					_inc(enemy_hits,id)
					if effective and event.actor.equals(boss):
						_inc(boss_hits_in_effective,id)
					if _charge(event.action_def_id) and charges.has(_cast_key(event)):
						var record: Dictionary = charges[_cast_key(event)]
						record.hits += 1
						record.damage += event.applied_damage
						record.terminal_tick = event.tick
				elif not boss.is_none() and event.other_actor.equals(boss):
					# Group actual hit amounts by action/critical flag. Exposed and
					# outside groups remain descriptive (buffs/rounding can differ).
					var key := ("%s|%s|%s" % ["exposed" if effective else "outside",id,
						"critical" if event.critical else "normal"])
					var group: Dictionary = damage_to_boss.get(key, {"count":0,"formula":0,"applied":0,
						"nonlethal_count":0,"nonlethal_applied":0,"min":-1,"max":0})
					group.count += 1
					group.formula += event.amount
					group.applied += event.applied_damage
					if not event.killed:
						group.nonlethal_count += 1
						group.nonlethal_applied += event.applied_damage
						group.min = event.applied_damage if group.min < 0 else mini(int(group.min), event.applied_damage)
						group.max = maxi(int(group.max),event.applied_damage)
					damage_to_boss[key] = group
			elif _charge(event.action_def_id) and charges.has(_cast_key(event)):
				var record: Dictionary = charges[_cast_key(event)]
				if event.type == SimEvent.ACTION_MISSED:
					record.misses += 1
					record.terminal_tick = event.tick
					record["miss_reason"] = String(event.miss_reason)
					record["miss_end_tick"] = event.end_tick
					if event.miss_reason == &"dash_miss":
						if event.end_tick != event.tick + 41:
							dash_miss_contract_errors += 1
						last_miss[source] = event.tick
				elif event.type == SimEvent.ACTION_CANCELLED:
					record.cancelled += 1
					record.terminal_tick = event.tick

	func summary() -> Dictionary:
		var windows := declared_windows.duplicate(true)
		if declared_from >= 0:
			windows.append({"from":declared_from,"until":last_observed_tick+1,
				"ticks":last_observed_tick+1-declared_from,"completed":false})
		var by_action := {}
		var max_hits := 0
		var examples := []
		for record: Dictionary in charges.values():
			var id := String(record.id)
			var group: Dictionary = by_action.get(id, {"starts":0,"hits":0,"damage":0,"misses":0,"cancelled":0,
				"unobserved_terminal":0,"max_hits_per_cast":0,"miss_reasons":{}})
			group.starts += 1
			group.hits += record.hits
			group.damage += record.damage
			group.misses += record.misses
			group.cancelled += record.cancelled
			group.unobserved_terminal += 1 if record.terminal_tick < 0 else 0
			max_hits = maxi(max_hits, int(record.hits))
			group.max_hits_per_cast = maxi(int(group.max_hits_per_cast), int(record.hits))
			if record.has("miss_reason"):
				_inc(group.miss_reasons, String(record.miss_reason))
			by_action[id] = group
			if examples.size() < 10:
				examples.append(record)
		var roles := {}
		for id: String in sampled_roles.values():
			_inc(roles,id)
		return {"enemy_actions":enemy_actions,"enemy_projectiles":enemy_projectiles,"enemy_hits":enemy_hits,
			"charge_actions":by_action,"charge_examples":examples,"max_hits_per_charge":max_hits,
			"dash_miss_contract_errors":dash_miss_contract_errors,
			"observed_miss_next_start_count":miss_gaps.size(),
			"min_miss_next_start_gap":miss_gaps.min() if not miss_gaps.is_empty() else -1,
			"sampled_distinct_roles":roles,"ordinary_sampled_max_turrets":max_ordinary_turrets,
			"boss_max_live_turrets":max_boss_turrets,"boss_phase1_max_live_turrets":max_turrets_phase1,
			"boss_phase2_max_live_turrets":max_turrets_phase2,"boss_distinct_turrets":boss_turrets.size(),
			"boss_distinct_chargers":boss_chargers.size(),"phase2_first_boss_hp":phase2_hp,
			"overheat_warnings":overheat_warnings,"declared_exposed_windows":windows,
			"effective_sample_ticks":effective_ticks,"exposed_remaining_max":exposed_remaining_max,
			"effective_declared_mismatches":effective_declared_mismatches,
			"declared_exposed_action_starts":declared_action_starts,
			"effective_exposed_action_starts":effective_action_starts,"boss_hits_during_effective":boss_hits_in_effective,
			"damage_to_boss_groups":damage_to_boss}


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
	assert_true(gear_variant == &"default" or (area == 5 and gear_variant == &"cinder")
		or (area == 6 and gear_variant == &"abbey"))
	var target := StringName("area_%02d" % area)
	var family := StringName(OS.get_environment("W9_FAMILY"))
	if family == &"":
		family = CAREERS[job]
	var capstone := OS.get_environment("W9_CAP")
	if not capstone.is_empty():
		assert_true(capstone in ["0", "1"] and area == 6 and level >= 60 and not naked)
		_measure_capstone_rematch(job, level, run_seed, gear_variant, family, capstone == "1")
		return
	var game := _prepare(job, level, area, run_seed, naked, gear_variant, family)
	if game == null:
		return
	game.async_boundary_checkpoint = false
	assert_true(game.select_area(target).accepted, game.last_message)
	if not _start(game):
		return
	assert_eq(game.director.run.area_id, target)
	assert_eq(game._v101.weapon_family(), family)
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
	var class_contacts := {}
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
	var boss_pulse_geometry := {"pulse_samples": 0, "in_radius": 0, "in_radius_full": 0,
		"in_radius_wounded": 0, "min_distance": -1.0, "max_distance": -1.0, "actual_heals": 0,
		"examples": [], "reconstruction_errors": 0}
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
	var support_geometry := {}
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
	var rust := RustTrace.new()
	for index: int in MAX_TICKS:
		var effective_exposed := area == 6 and rust.exposed_before_step(game)
		var participant := game.director.player.duplicate_ref()
		var frame := game.step()
		if frame == null:
			outcome = "unexpected_stop"
			break
		ticks += 1
		wave = game.director.run.wave
		if area == 6:
			rust.observe(game, frame, wave, effective_exposed)
		if not wave_first_ticks.has(str(wave)):
			wave_first_ticks[str(wave)] = ticks
		if area in [5, 6] and ticks % 60 == 0:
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
					var geometry: Dictionary = support_geometry.get(str(wave), {"totem_body_samples": 0,
						"ally_body_within_120": 0, "nearest_ally_min": -1.0, "nearest_ally_max": -1.0,
						"boss_present": 0, "boss_within_120": 0, "boss_distance_min": -1.0, "boss_distance_max": -1.0})
					geometry.totem_body_samples += 1
					var closest := INF
					for victim: CombatantSnapshot in view.actors:
						if victim.team != candidate.team or victim.actor.actor.equals(candidate.actor.actor) or victim.actor.hp <= 0:
							continue
						var separation := candidate.actor.position.distance_to(victim.actor.position)
						closest = minf(closest, separation)
						if victim.actor.definition_id == &"abbess_of_tides":
							geometry.boss_present += 1
							geometry.boss_within_120 += 1 if separation <= 120.0 else 0
							geometry.boss_distance_min = separation if geometry.boss_distance_min < 0 else minf(separation, float(geometry.boss_distance_min))
							geometry.boss_distance_max = maxf(separation, float(geometry.boss_distance_max))
					if is_finite(closest):
						geometry.ally_body_within_120 += 1 if closest <= 120.0 else 0
						geometry.nearest_ally_min = closest if geometry.nearest_ally_min < 0 else minf(closest, float(geometry.nearest_ally_min))
						geometry.nearest_ally_max = maxf(closest, float(geometry.nearest_ally_max))
					support_geometry[str(wave)] = geometry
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
			if area in [5, 6]:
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
			if event.type == SimEvent.ATTACK_HIT and event.actor.equals(game.director.player) and V101SkillCombatCatalog.has_definition(event.action_def_id):
				var action := String(event.action_def_id)
				class_contacts[action] = 1 + int(class_contacts.get(action, 0))
			if event.type == SimEvent.ACTION_STARTED and event.actor.equals(game.director.player):
				if event.action_category == ActionDef.CLASS_ACTIVE:
					class_actions[String(event.action_def_id)] = 1 + int(class_actions.get(String(event.action_def_id), 0))
				elif event.action_category == ActionDef.WEAPON_ACTIVE:
					weapon_actions[String(event.action_def_id)] = 1 + int(weapon_actions.get(String(event.action_def_id), 0))
			if event.type == SimEvent.ACTOR_DIED and not event.actor.equals(game.director.player):
				deaths += 1
		if area in [5, 6]:
			_record_boss_pulse_geometry(game, frame, boss_pulse_geometry)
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
		if game.director.run.conquered():
			outcome = "clear"
			if not hero_end.is_empty():
				hero_end[0] = _hp_after_events(hero_end, frame, participant)
				min_hp = mini(min_hp, floori(100.0 * hero_end[0] / hero_end[1]))
			if not boss_end.is_empty():
				boss_end[0] = 0
			break
		var actor := _live(game)
		if actor != null and actor.max_hp() > 0:
			hero_end = [actor.hp(), actor.max_hp()]
			min_hp = mini(min_hp, floori(100.0 * actor.hp() / actor.max_hp()))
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
		"wave10_start_tick": miniboss_at, "attempt_id": game.director.run.attempt_id, "first_loot_state": initial.first_loot_state, "starting_class": initial.class_id, "starting_rank": initial.rank_id, "start_skill_loadout": start_skills, "career_family": String(CAREERS[job]), "equipped_family": String(family),
		"boss_entry_player_hp": hp_entry, "terminal_player_hp": hero_end, "last_boss_hp": boss_end,
		"charge_hits_by_damage": charge_hits, "boss_wave_incoming_damage": all_boss_hits, "class_casts": class_actions, "class_contacts": class_contacts, "weapon_casts": weapon_actions,
		"admitted_templates": named_admitted, "offers_by_template": drops, "loot_errors": reward_errors,
		"gear_variant": String(gear_variant), "gear_set": String(_gear_set(area, level, gear_variant)), "start_gear": start_gear,
		"start_stats": starting_stats, "learned_skill_ranks": start_learned, "wave_first_ticks": wave_first_ticks,
		"start_attribute_allocations": initial.attribute_allocations, "start_unspent_skill_points": initial.skill_points,
		"start_mastery_by_family": initial.mastery_by_family,
		"paid_by_wave": paid_by_wave,"xp_by_wave":xp_by_wave,"offered_templates_by_wave":offered_templates_by_wave,
		"admitted_templates_by_wave":admitted_templates_by_wave,"rust_trace":rust.summary() if area == 6 else {},
		"boss_net_hp_rises": boss_net_rises, "boss_net_restored_lower_bound": boss_net_restored,
		"boss_min_hp": 0 if outcome == "clear" else boss_min_hp, "boss_max_ticks_without_new_low": max_ticks_without_new_low,
		"boss_window_paid_kills": boss_paid, "boss_pulse_geometry": boss_pulse_geometry,
		"totem_heal_pulses": heal_pulses, "totem_heal_events": heal_targets, "totem_healed_hp": healed_hp_total,
		"boss_wave_totem_heal_pulses": boss_heal_pulses, "totem_healed_boss_hp": healed_boss_total,
		"sampled_support_geometry_by_wave": support_geometry, "totem_sample_seconds": totem_samples, "sampled_distinct_totems": totem_seen.size(),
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
		assert_eq(int(boss_pulse_geometry.reconstruction_errors), 0, "Ordered actual HP deltas reconstruct post-heal health")
		assert_lte(max_live_totems, 2, "Sampled live Totem cap")
		assert_true(phase_transitions in [[], [1], [1, 2]], "Abbess phases may not repeat or regress")
		assert_lte(boss_paid, 1, "Boss-summoned Totems pay no reward")
	if area == 6:
		assert_true(phase_transitions in [[], [1], [1, 2]], "Gearwright phases may not repeat or regress")
		assert_lte(boss_paid, 1, "Boss-summoned turret and Chargers pay no reward")
		assert_lte(rust.boss_chargers.size(), 2, "Only two once-summoned Gearwright Chargers")
		assert_lte(int(result.rust_trace.max_hits_per_charge), 1, "First contact only per observed charge")
		assert_eq(rust.dash_miss_contract_errors, 0, "Observed misses reserve 40 full recovery ticks")
		if not rust.miss_gaps.is_empty():
			assert_gte(int(rust.miss_gaps.min()), 41, "No new action starts during observed recovery")
		assert_lte(rust.max_boss_turrets, 4, "Gearwright live turret cap")
		assert_true(rust.effective_action_starts.is_empty(), "Gearwright does not start attacks while Exposed")
		assert_true(rust.boss_hits_in_effective.is_empty(), "Gearwright applies no attack impact while Exposed")
		assert_lte(rust.exposed_remaining_max, 210, "At most one turret bonus per window")
		for window: Dictionary in result.rust_trace.declared_exposed_windows:
			if window.completed:
				assert_true(int(window.expected) in [150, 210], "Base or turret-extended window")
				assert_eq(int(window.ticks), int(window.expected), "Complete observed Exposed window")
		if not rust.phase2_hp.is_empty():
			assert_lte(int(rust.phase2_hp[0]) * 10000, int(rust.phase2_hp[1]) * 6000,
				"Gearwright phase II at or below 60% HP")
		for wave_id: String in offered_templates_by_wave:
			assert_true(wave_id.is_valid_int(), "Scheduled reward must identify authored wave")
			var expected := "w2_rust_t2_" if int(wave_id) < 10 else "w2_rust_t3_"
			for template: String in offered_templates_by_wave[wave_id]:
				assert_true(template.begins_with(expected), "Actual drop tier follows paid wave " + wave_id)
	if outcome == "clear":
		assert_eq(wave, 21)
		assert_true(game._v101.loop_world().areas[String(target)].cleared)
		if area == 5:
			assert_eq(phase_transitions, [1, 2], "Organic Abbess clear through both phases")
			assert_eq(boss_paid, 1, "Only the final boss is paid during the Abbess fight")
		elif area == 6:
			assert_eq(phase_transitions, [1, 2], "Organic Gearwright clear through both phases")
			assert_eq(boss_paid, 1, "Only Gearwright is paid during the boss fight")
	elif outcome == "death":
		var attempt := game.director.run.attempt_id
		assert_true(game.retry().accepted, game.last_message)
		assert_eq(game.director.run.area_id, target)
		assert_eq(game.director.run.wave, wave)
		assert_gt(game.director.run.attempt_id, attempt)
	print("CAMPAIGN_END " + JSON.stringify(result))


## Paired simulations start at the same legitimately unlocked rematch. One
## spends the first-clear book through the normal menu command.
func _measure_capstone_rematch(job: StringName, level: int, run_seed: int, gear_variant: StringName,
		family: StringName, learn_upgrade: bool) -> void:
	var game := _prepare(job, level, 6, run_seed, false, gear_variant, family, true)
	if game == null:
		return
	var capstone := _capstone(job)
	var target := capstone.capstone_target_skill_id
	var initial := game._v101.selected_row()
	assert_true(initial.skill_loadout.has(String(target)), "Both runs must slot the upgrade's target.")
	if learn_upgrade:
		_ok(game, &"learn", capstone.skill_id)
		initial = game._v101.selected_row()
		assert_eq(initial.learned_skills.get(String(capstone.skill_id), 0), 1)
	game.async_boundary_checkpoint = false
	var area_id: StringName = &"area_06"
	assert_true(game.select_area(area_id).accepted, game.last_message)
	var start := game.start_boss_rematch(game._v101.revision())
	assert_true(start.accepted, str(start))
	if not start.accepted:
		return
	game.clock().set_process(false)
	assert_eq(game.director.run.wave, 21)
	assert_eq(game._v101.weapon_family(), family)
	var gear := _described_gear(game)
	var stats := _described_stats(game)
	var hero_end := [_live(game).hp(), _live(game).max_hp()]
	var outcome := "tick_limit"
	var ticks := 0
	var boss_time := -1
	var kills := 0
	var casts: Dictionary = {}
	var contacts_by_cast: Dictionary = {}
	var victims_by_cast: Dictionary = {}
	var impacts_by_cast: Dictionary = {}
	var damage := 0
	var misses := 0
	var cast_timeline: Array[Dictionary] = []
	for index: int in MAX_TICKS:
		var participant := game.director.player.duplicate_ref()
		var frame := game.step()
		if frame == null:
			break
		ticks += 1
		if boss_time < 0 and game.director.boss_driver.is_active():
			boss_time = ticks
		for event: SimEvent in frame.events:
			if event.type == SimEvent.ACTOR_DIED and not event.actor.equals(participant):
				kills += 1
			if not event.actor.equals(participant):
				continue
			if event.type == SimEvent.ACTION_STARTED:
				var id := String(event.action_def_id)
				casts[id] = int(casts.get(id, 0)) + 1
			if event.action_def_id != target:
				continue
			if event.type == SimEvent.ACTION_STARTED:
				cast_timeline.append({"tick": event.tick, "sequence": event.action_sequence, "end": event.end_tick})
			elif event.type == SimEvent.ATTACK_HIT:
				var sequence := str(event.action_sequence)
				contacts_by_cast[sequence] = int(contacts_by_cast.get(sequence, 0)) + 1
				if not victims_by_cast.has(sequence):
					victims_by_cast[sequence] = {}
					impacts_by_cast[sequence] = {}
				victims_by_cast[sequence][event.other_actor.actor_id] = true
				impacts_by_cast[sequence][event.impact_index] = true
				damage += event.applied_damage
			elif event.type == SimEvent.ACTION_MISSED:
				misses += 1
		if int(game._v101.loop_world().areas.area_06.boss_clears) >= 2:
			outcome = "clear"
			hero_end[0] = _hp_after_events(hero_end, frame, participant)
			break
		if game.director.is_failed() or game.director.run.farm:
			outcome = "death"
			hero_end[0] = 0
			break
		var hero := _live(game)
		if hero != null:
			hero_end = [hero.hp(), hero.max_hp()]
	assert_true(outcome in ["clear", "death"], "Rematch must reach a terminal state.")
	var report := {"area": 6, "job": String(job), "entry_level": level, "seed": run_seed,
		"family": String(family), "capstone": String(capstone.skill_id), "learned": learn_upgrade,
		"target": String(target), "outcome": outcome, "wave": 21, "ticks": ticks,
		"boss_ticks": ticks - boss_time if boss_time >= 0 else -1, "nonplayer_deaths": kills,
		"terminal_player_hp": hero_end, "start_gear": gear, "start_stats": stats,
		"start_attribute_allocations": initial.attribute_allocations,
		"learned_skill_ranks": initial.learned_skills, "start_skill_loadout": initial.skill_loadout,
		"action_casts": casts, "target_casts": cast_timeline, "target_contacts_by_cast": contacts_by_cast,
		"target_distinct_victims_by_cast": _set_sizes(victims_by_cast),
		"target_landed_impacts_by_cast": _set_sizes(impacts_by_cast),
		"target_applied_damage": damage, "target_misses": misses}
	print("W9_REMATCH " + JSON.stringify(report))


func _set_sizes(sets: Dictionary) -> Dictionary:
	var sizes := {}
	for key: String in sets:
		sizes[key] = sets[key].size()
	return sizes


## A successful clear can reset the actor into Farm before step() returns.
## Use the previous HP and the completed frame's actual HP deltas.
func _hp_after_events(previous: Array, frame: StepResult, participant: ActorRef) -> int:
	var hp := int(previous[0])
	for event: SimEvent in frame.events:
		if not event.other_actor.equals(participant):
			continue
		if event.type == SimEvent.ATTACK_HIT:
			hp -= event.applied_damage
		elif event.type == SimEvent.ALLY_HEALED:
			hp += event.amount
	return clampi(hp, 0, previous[1])
