extends GutTest
## Exercise the same real actors, scheduler, bound actions and event trace used by D63.
const HostFixture = preload("res://tests/integration/V101_LOOP_AUTOSKILL/test_class_auto_cast_host.gd")
const Tactics = preload("res://game/application/simulation/tactics_phase.gd")
var f: HostFixture


func before_each() -> void:
	f = HostFixture.new()
	f.gut = gut


func after_each() -> void:
	f.after_each()
	f.free()


func _flag(action: ActionDef) -> ActionDef:
	if "auto_reserve" in action:
		action.set("auto_reserve", true)
	action.resource_cost = 8000
	return action


func _open(reserve: ActionDef, use_tactics: bool, at: Vector2 = Vector2(60, 0)) -> Tactics:
	var cheap := f._action(&"cheap", ActionDef.CLASS_ACTIVE)
	f._open([reserve, cheap], [at], 7900, 1000, false)
	var tactic: Tactics = Tactics.new({"auto": true, "preference": "balanced", "custom_rules": []}) if use_tactics else null
	assert_true(f.host.set_weapon_active_autocast(f.hero, func() -> bool: return f._gate, tactic))
	return tactic


func test_reserve_waits_and_releases_on_next_eligible_tick() -> void:
	for with_tactics: bool in [false, true]:
		var tactic := _open(_flag(f._slash()), with_tactics)
		var starts := f._casts(8)
		assert_eq(starts.size(), 1)
		if not starts.is_empty():
			assert_eq(starts[0][1], f.WEAPON, "resource-only block lets the weapon through")
		assert_eq(f._rage(), 7900)
		if tactic:
			assert_eq(tactic.decision.get("reserve_slot"), "class_1")
		assert_false(f.host.class_action_status(f.hero)[0].ready)
		f.host._scheduler._class_actions[f.hero.actor_id]._amount = 8000
		assert_true(f.host.class_action_status(f.hero)[0].ready)
		var now := f.host.tick()
		var next := now if not with_tactics else now + posmod(f.hero.actor_id - now, 6)
		assert_eq(f._casts(next - now + 1), [[next, f.SLASH]])
		assert_eq(f._rage(), 0)


func test_resource_only_check_is_identical_in_plain_and_tactics_fallback() -> void:
	for with_tactics: bool in [false, true]:
		for blocker: String in ["range", "haste", "cooldown", "dead target"]:
			var reserve := _flag(f._cry() if blocker == "haste" else f._slash())
			var tactic := _open(reserve, with_tactics, Vector2(90 if blocker == "range" else 60, 0))
			var foe: ActorRef = f.host._combatants[f.hero.actor_id].target
			if blocker == "haste":
				f.host._statuses[f.hero.actor_id] = ActorStatuses.new()
				f.host._statuses[f.hero.actor_id].merge(reserve.statuses[0], 1200, 0)
			if blocker == "cooldown":
				f.host._scheduler._cooldowns[f.hero.actor_id] = {reserve.cooldown_group: 100}
			if blocker == "dead target":
				f.host.remove_actor(foe)
			var casts := f._casts(7)
			if blocker == "dead target":
				assert_true(casts.is_empty())
			else:
				assert_false(casts.is_empty(), blocker)
				if not casts.is_empty():
					assert_eq(casts[0][1], &"cheap", blocker)
			if tactic:
				assert_false(tactic.decision.has("reserve_slot"), blocker)


func test_stun_pause_wave_swap_or_line_wait_do_not_leave_a_reserve() -> void:
	var tactic := _open(_flag(f._slash()), true)
	f._casts(7)
	assert_eq(tactic.decision.get("reserve_slot"), "class_1")
	f._gate = false
	assert_eq(f._casts(7), [])
	f._gate = true
	f.host._scheduler.stun(f.hero, f.host.tick() + 6)
	assert_eq(f._casts(7), [])
	var foe: ActorRef = f.host._combatants[f.hero.actor_id].target
	f._place(foe, Vector2(90, 0))
	var reopened := f._casts(7)
	assert_false(reopened.is_empty())
	if not reopened.is_empty():
		assert_eq(reopened[0][1], &"cheap")
	assert_false(tactic.decision.has("reserve_slot"))
	# A fresh attempt/loadout cannot inherit a previous reserve.
	_open(f._slash(), false)
	assert_eq(f._casts(1), [[0, f.SLASH]])


func test_old_unflagged_trace_and_manual_request_are_unchanged() -> void:
	var trace := f._trace(1, [f._cry(), f._slash()], 400)
	assert_eq(f._trace(4, [f._cry(), f._slash()], 400), trace)
	var raw := JSON.stringify(trace)
	assert_eq(raw.sha256_text(), "841f956baab89b0848cd14e9eed0ec11834f1cb7dcc7e70665e470e510430f8d",
		"unflagged logical tick/event/actor/amount trace from pre-S1 d28ccdb")
	print("S1_UNFLAGGED_TRACE ", raw)
	var flagged := f._trace(1, [_flag(f._slash()), f._cry()], 400)
	assert_eq(f._trace(4, [_flag(f._slash()), f._cry()], 400), flagged)
	_open(_flag(f._slash()), false)
	var foe: ActorRef = f.host._combatants[f.hero.actor_id].target
	assert_eq(f.host.submit_attack(AttackIntent.create(1, f.hero, foe, &"cheap")), &"")
	assert_eq(f._casts(1), [[0, &"cheap"]])


func test_pending_lethal_shot_blocks_line_reservation() -> void:
	for with_tactics: bool in [false, true]:
		var line := _flag(f._area(&"fixed_line", ImpactShape.line(Vector2.ZERO, Vector2.RIGHT, 130, 30)))
		var tactic := _open(line, with_tactics)
		f._gate = false
		var foe: ActorRef = f.host._combatants[f.hero.actor_id].target
		var victim: Combatant = f.host._combatants[foe.actor_id]
		victim.state._hp = 1
		var arrow := f._action(&"flight", ActionDef.NORMAL)
		arrow.delivery_kind = ActionDef.PROJECTILE
		arrow.projectile_collision = ActionDef.FIRST_ELIGIBLE_CONTACT
		arrow.projectile_speed_units_s = 60
		arrow.projectile_travel_limit_units = 120
		arrow.projectile_hit_radius = 1
		arrow.projectile_expiry_ticks = 180
		assert_true(arrow.validate().is_valid(), arrow.validate().summary())
		f.host._bound_actions[f.hero.actor_id][arrow.action_id] = arrow
		assert_eq(f.host.submit_attack(AttackIntent.create(1, f.hero, foe, arrow.action_id)), &"")
		assert_eq(f._casts(1), [[0, arrow.action_id]])
		assert_true(f.host._delivery.pending_shot_can_finish(f.host._combatants[f.hero.actor_id],
			victim, f.host._statuses.get(foe.actor_id), f.host.tick()))
		f._gate = true
		var casts := f._casts(7)
		assert_false(casts.is_empty())
		if not casts.is_empty():
			assert_eq(casts[0][1], &"cheap", "resource is not the only blocker")
		if tactic:
			assert_false(tactic.decision.has("reserve_slot"))


## A genuine in-flight shot outlasts the existing 40-tick line defer horizon.
func _prepare_slow_line_shot(foe: ActorRef) -> void:
	f._gate = false
	var victim: Combatant = f.host._combatants[foe.actor_id]
	victim.state._hp = 1
	var arrow := f._action(&"slow_flight", ActionDef.NORMAL)
	arrow.delivery_kind = ActionDef.PROJECTILE
	arrow.projectile_collision = ActionDef.FIRST_ELIGIBLE_CONTACT
	arrow.projectile_speed_units_s = 60
	arrow.projectile_travel_limit_units = 120
	arrow.projectile_hit_radius = 1
	arrow.projectile_expiry_ticks = 180
	assert_true(arrow.validate().is_valid(), arrow.validate().summary())
	f.host._bound_actions[f.hero.actor_id][arrow.action_id] = arrow
	assert_eq(f.host.submit_attack(AttackIntent.create(1, f.hero, foe, arrow.action_id)), &"")
	assert_eq(f._casts(1), [[0, arrow.action_id]])
	f.host._scheduler._cooldowns[f.hero.actor_id] = {&"cheap": 100, f.WEAPON: 100}
	f._gate = true


func _assert_shot_can_finish(foe: ActorRef) -> void:
	assert_true(f.host._delivery.pending_shot_can_finish(f.host._combatants[f.hero.actor_id],
		f.host._combatants[foe.actor_id], f.host._statuses.get(foe.actor_id), f.host.tick()),
		"the lethal flight must still be pending when the bounded line defer has expired")


func test_pending_line_wait_expires_at_the_existing_horizon_in_both_fallbacks() -> void:
	for with_tactics: bool in [false, true]:
		var line := _flag(f._area(&"fixed_line", ImpactShape.line(Vector2.ZERO, Vector2.RIGHT, 130, 30)))
		var tactic := _open(line, with_tactics)
		var foe: ActorRef = f.host._combatants[f.hero.actor_id].target
		_prepare_slow_line_shot(foe)
		var now := f.host.tick()
		var first := now if not with_tactics else now + posmod(f.hero.actor_id - now, 6)
		var capped := first + AutoCastPhase.MAX_SHOT_WAIT_TICKS
		if with_tactics:
			capped += posmod(f.hero.actor_id - capped, 6)
		assert_eq(f._casts(capped - now), [], "both other slots are cooling during the line wait")
		_assert_shot_can_finish(foe)
		f.host._scheduler._cooldowns[f.hero.actor_id][&"cheap"] = capped
		assert_eq(f._casts(1), [], "a capped pending line now reserves instead of spending on cheap")
		assert_eq(f._rage(), 7900, "bounded wait expiry is resource-only in both fallbacks")
		if tactic:
			assert_eq(tactic.decision.get("reserve_slot"), "class_1")


func test_unselected_foe_cannot_start_or_age_the_existing_line_wait() -> void:
	var line := _flag(f._area(&"fixed_line", ImpactShape.line(Vector2.ZERO, Vector2.RIGHT, 130, 30)))
	var cheap := f._action(&"cheap", ActionDef.CLASS_ACTIVE)
	var foes := f._open([line, cheap], [Vector2(100, 0), Vector2(0, 40)], 7900, 1000, false)
	var tactic: Tactics = Tactics.new({"auto": true, "preference": "balanced", "custom_rules": []})
	assert_true(f.host.set_weapon_active_autocast(f.hero, func() -> bool: return f._gate, tactic))
	_prepare_slow_line_shot(foes[0])
	assert_eq(f._casts(48), [])
	assert_eq(tactic.decision.target, foes[1].actor_id)
	assert_true(f.host._autocast._line_wait.is_empty(), "the unselected target's lethal flight cannot age a timer")
	_assert_shot_can_finish(foes[0])
	f._place(foes[1], Vector2(0, 250))
	var now := f.host.tick()
	var next := now + posmod(f.hero.actor_id - now, 6)
	f.host._scheduler._cooldowns[f.hero.actor_id][&"cheap"] = next
	assert_eq(f._casts(next - now + 1), [[next, &"cheap"]], "freshly selected pending line must defer")
	assert_eq(tactic.decision.target, foes[0].actor_id)
	assert_false(tactic.decision.has("reserve_slot"))
	assert_eq(f.host._autocast._line_wait.get(line.action_id), next, "only observation on selected fallback starts wait")


func test_passive_only_reservation_reaches_80_and_100_at_the_existing_tick_boundary() -> void:
	for cost: int in [8000, 10000]:
		var reserve := _flag(f._slash())
		reserve.resource_cost = cost
		_open(reserve, false)
		f.host._bound_actions[f.hero.actor_id][f.WEAPON].cooldown_ticks = 100000
		var pool: ClassActionState = f.host._scheduler._class_actions[f.hero.actor_id]
		pool._amount = 0
		pool._regen_amount = 100  # 1 per 30 ticks, no on-hit rule or other gains.
		var threshold_tick := cost * 30 / 100
		var early_spends := []
		for tick: int in threshold_tick:
			for id: StringName in f._started(f.host.step()):
				if id != f.WEAPON:
					early_spends.append([tick, id])
		assert_true(early_spends.is_empty(), "no class spend before last regen")
		assert_eq(pool.amount(), cost - 100)
		assert_eq(f._started(f.host.step()), [], "scheduler regenerates after this tick's fallback choice")
		assert_eq(pool.amount(), cost)
		assert_eq(f._started(f.host.step()), [f.SLASH], "next decision tick starts at exact cost")


func test_live_weapon_swap_rechecks_the_recompiled_action_and_normal_attacks_continue() -> void:
	const SwapFixture = preload("res://tests/integration/V101_LOOP_PRIMITIVES/test_class_active_rebind.gd")
	var swap: SwapFixture = SwapFixture.new()
	swap.gut = gut
	var reserve := _flag(swap._bash())
	var cheap := swap._bash()
	cheap.action_id = &"cheap"
	cheap.cooldown_group = cheap.action_id
	swap._open(reserve, [cheap])
	swap.host.acquire_target(swap.hero, TargetPolicy.any())
	swap.host._scheduler._class_actions[swap.hero.actor_id]._amount = 7900
	swap.host._bound_actions[swap.hero.actor_id][&"sword_active"].cooldown_ticks = 1000
	assert_true(swap.host.set_weapon_active_autocast(swap.hero, func() -> bool: return true))
	assert_true(swap.host.class_action_status(swap.hero)[1].ready)
	var result := swap.host.step()
	var first := result.events.filter(func(e: SimEvent) -> bool: return e.type == SimEvent.ACTION_STARTED)
	assert_true(first.is_empty(), "this rebind fixture has no effective-primary weapon active; cheaper slot waits")
	assert_eq(swap.host.class_resource_amount(swap.hero), 7900)
	swap.host.step()
	swap._use(&"sword_normal")
	result = swap.host.step()
	assert_true(result.events.any(func(e: SimEvent) -> bool:
		return e.type == SimEvent.ACTION_STARTED and e.action_def_id == &"sword_normal"))
	swap.host.step()
	var saber := swap._lanes(&"saber")
	var changed := _flag(swap._bash(&"saber"))
	changed.range_units = 10  # Target at 30 is no longer a legal victim.
	saber.append(changed)
	assert_true(swap._swap(saber))
	assert_eq(swap._bound().origin_family_id, &"saber")
	assert_eq(swap.host.class_resource_amount(swap.hero), 4900, "new facts permit the cheaper later class slot")
	swap.after_each()
	swap.free()
