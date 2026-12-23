extends GutTest
## P1-WP08: one entitlement per elite through the real runtime publisher: triple XP and gold,
## a certain Bronze or Silver drop, own-row attribution and nothing paid again after reopen.

const AreaRig = preload("res://tests/integration/V101_LOOP_AREA_RUNTIME/area_rig.gd")


class EliteRig extends AreaRig:
	var elites: Dictionary = {}  # spawn id -> affix
	var profiles: Dictionary = {}  # spawn id -> archetype
	var elite_spitter_shots := 0
	var foreign_shots := 0

	func _outfit(_candidate: Dictionary, _character: StringName) -> void:
		var spawner := session.spawner()
		spawner.elites.chance_bps = StatRegistry.BPS
		spawner.placed.connect(func(result: SpawnResult) -> void:
			profiles[String(result.spawn_id)] = session.host().actor_snapshot(result.actor).actor.definition_id
			if session.spawner().elite_affix_of(result.spawn_id) != &"":
				elites[String(result.spawn_id)] = session.spawner().elite_affix_of(result.spawn_id))
		session.stepped.connect(_watch_shots)

	func _watch_shots(result: StepResult) -> void:
		for event: SimEvent in result.events:
			if event.type != SimEvent.PROJECTILE_RELEASED or event.origin_family_id != &"spitter":
				continue
			var spawn_id := session.spawner().spawn_id_of(event.actor)
			var source := session.host().actor_snapshot(event.actor)
			if source != null and source.actor.definition_id != &"spitter":
				foreign_shots += 1
			if source != null and elites.has(String(spawn_id)) and source.elite_affix == elites[String(spawn_id)]:
				elite_spitter_shots += 1


## Sword mastery high enough to splash; the two bodies it can hit are set to 1 HP side by side.
class SplashRig extends EliteRig:
	func _outfit(candidate: Dictionary, character: StringName) -> void:
		super(candidate, character)
		candidate["characters"][String(character)]["mastery_by_family"] = {
			"sword": V101WeaponMasteryRules.threshold_x100(V101WeaponMasteryRules.SPLASH_MILESTONE_LEVEL)}

	func line_up_a_pair() -> void:
		var host := session.host()
		var bodies: Dictionary = host.get("_combatants")
		var hero: Combatant = bodies[player.actor_id]
		var elite: Combatant = null
		var ordinary: Combatant = null
		for id: int in bodies:
			var body: Combatant = bodies[id]
			if body.team != Combatant.Team.ENEMY or not body.is_alive():
				continue
			if body.elite_affix != &"" and elite == null:
				elite = body
			elif body.elite_affix == &"" and ordinary == null:
				ordinary = body
			else:
				body.position = hero.position + Vector2(400.0, 0.0)
		if elite == null or ordinary == null:
			return
		elite.position = hero.position + Vector2(30.0, 0.0)
		ordinary.position = hero.position + Vector2(30.0, 20.0)
		for body: Combatant in [elite, ordinary]:
			var excess := body.state.hp() - 1
			if excess <= 0:
				continue
			var request := DamageRequest.create_v101(player, body.actor(), StatBlock.create(1, 0, 0),
				DamageRequest.PHYSICAL, StatRegistry.BPS)
			request.pre_defense_amount = excess + body.state.final_stats().physical_def
			request.source_position = body.position
			request.victim_position = body.position
			body.state.apply_damage(request)


var _guarded := false


func after_each() -> void:
	if _guarded:
		AreaRig.clean()
	_guarded = false


func _rig() -> EliteRig:
	_guarded = AreaRig.guard(self)
	if not _guarded:
		return null
	return EliteRig.new(&"area_02", 18, {&"str": 50, &"vit": 50}, 11)


func test_elite_kills_pay_one_boosted_entitlement_each_and_survive_reopen() -> void:
	var rig := _rig()
	if rig == null:
		return
	rig.run(60 * 180, 3)
	assert_eq(rig.errors, PackedStringArray())
	assert_eq(rig.duplicate_rewards, 0, "The same committed deaths cannot be claimed twice.")
	var run_seed := int(rig.row()["run_seed"])
	var character := rig.runtime.selected_id()
	var multiplier := AreaCatalog.shared().find(&"area_02").currency_mult_bps
	var seen := {}
	var paid_elites := 0
	var gold_elites := 0
	for receipt: Dictionary in rig.rewards:
		var spawn_id: String = receipt["spawn_id"]
		assert_false(seen.has(spawn_id), "one receipt for %s" % spawn_id)
		seen[spawn_id] = true
		var archetype: StringName = rig.profiles[spawn_id]
		var wave := int(spawn_id.substr(1, spawn_id.find("c") - 1))
		var base := LevelingService.exp_for_kill(rig.content.leveling_table, archetype, wave, ValidationResult.new())
		var elite := rig.elites.has(spawn_id)
		assert_eq(receipt["exp"], base * (3 if elite else 1), "XP of %s" % spawn_id)
		var key := RewardEntitlementKey.create(character, rig.session.attempt_id(), StringName(spawn_id))
		var roll := V101CurrencyRoll.roll(V101W2EquipmentRewards.group_for_enemy(archetype), run_seed, key, multiplier)
		assert_eq(receipt["wallet_credit"]["gold"], roll.gold * (3 if elite else 1), "gold of %s" % spawn_id)
		assert_eq(receipt["wallet_credit"]["cogs"], roll.cogs, "cogs of %s" % spawn_id)
		if not elite:
			continue
		paid_elites += 1
		gold_elites += 1 if roll.gold > 0 else 0
		assert_ne(receipt["loot_status"], LootDelivery.STATUS_NO_DROP, "elite gate is 100%")
		assert_ne(receipt["loot_status"], LootDelivery.STATUS_INVALID)
		if receipt["loot_status"] == LootDelivery.STATUS_ADMITTED:
			assert_has(["bronze", "silver"], receipt["loot_quality_id"])
	assert_gt(paid_elites, 2)
	assert_gt(gold_elites, 0, "at least one elite had a gold award to triple")
	assert_eq(rig.foreign_shots, 0, "Spitter shots come from Spitter rows only.")
	assert_gt(rig.elite_spitter_shots, 0, "An elite Spitter shoots as its own source row.")
	var saved := rig.runtime.checkpoint_current()
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	var before := rig.row().duplicate(true)
	rig.dispose()
	var diag := ValidationResult.new()
	var reopened := V101W2RewardComposer.create_mastery_candidate(diag)
	assert_true(reopened.initialize(11).has_profile(), diag.summary())
	var after := reopened.selected_row()
	for field: String in ["reward_claim_ids", "wallet", "inventory", "level", "exp", "mastery_by_family"]:
		assert_eq(after[field], before[field], "reopen keeps %s" % field)


func test_an_elite_claim_moves_no_other_claims_equipment_or_currency() -> void:
	var rig := _rig()
	if rig == null:
		return
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	var catalog := policy.catalog(diag)
	var pilot := V101ConquestRewards.create_w2_equipment_pilot(catalog,
		V101W2TrialRewardContent.family_weights(), diag, V101W2WearableContent.slot_weights())
	var profile := rig.runtime.snapshot()
	var items := V101ItemWireCodec.decode(profile, catalog, diag)
	var character := rig.runtime.selected_id()
	var attempt := int(rig.row()["attempt_counter"])
	assert_true(diag.is_valid(), diag.summary())
	# Otherwise the guaranteed first Bronze would land on the first claim, elite or not.
	profile["characters"][String(character)]["first_loot_state"] = V101ProfileSaveCodec.FIRST_LOOT_CONSUMED
	var stage := func(elite_index: int) -> Dictionary:
		var claims: Array[Dictionary] = []
		for index: int in 8:
			var claim := {"actor_id": index + 2, "character_id": character, "attempt_id": attempt,
				"spawn_id": StringName("w1c0s%d" % index), "profile_id": &"grunt", "scale_wave": 1,
				"farm": false, "origin_family": &"", "area_id": &"area_02"}
			if index == elite_index:
				claim["elite"] = EliteAffixes.ARMORED
			claims.append(claim)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var result := ValidationResult.new()
		var staged := V101ConquestRewards.stage(profile, items, claims, rig.content.leveling_table,
			pilot, rng, result)
		assert_true(result.is_valid(), result.summary())
		assert_eq(int(staged.rng_state), rng.state, "no sequential draw is consumed")
		return staged
	var plain: Dictionary = stage.call(-1)
	var chosen := -1
	for index: int in 8:
		if plain.events[index]["loot_status"] == LootDelivery.STATUS_NO_DROP:
			chosen = index
			break
	assert_gt(chosen, -1, "some ordinary claim drops nothing")
	var promoted: Dictionary = stage.call(chosen)
	assert_eq(promoted.events[chosen]["exp"], plain.events[chosen]["exp"] * 3)
	assert_eq(promoted.events[chosen]["loot_status"], LootDelivery.STATUS_ADMITTED,
		"the elite group drops where the ordinary roll did not")
	assert_has(["bronze", "silver"], promoted.events[chosen]["loot_quality_id"])
	for index: int in 8:
		if index == chosen:
			continue
		for field: String in ["exp", "loot_status", "loot_template_id", "loot_quality_id", "loot_slot_id", "wallet_credit"]:
			assert_eq(promoted.events[index].get(field), plain.events[index].get(field), "claim %d %s" % [index, field])
	var again := ValidationResult.new()
	var replay: Array[Dictionary] = [{"actor_id": 2, "character_id": character, "attempt_id": attempt,
		"spawn_id": &"w1c0s0", "profile_id": &"grunt", "scale_wave": 1, "farm": false,
		"origin_family": &"", "area_id": &"area_02", "elite": EliteAffixes.ARMORED}]
	assert_eq(V101ConquestRewards.stage(promoted.profile, promoted.items, replay,
		rig.content.leveling_table, pilot, RandomNumberGenerator.new(), again), {},
		"a paid elite spawn is never paid again")
	rig.dispose()


## Both die to one real swing (mastery splash), so one reward batch holds an elite and an ordinary.
func test_one_batch_of_an_elite_and_an_ordinary_kill_credits_both_masteries() -> void:
	_guarded = AreaRig.guard(self)
	if not _guarded:
		return
	var rig := SplashRig.new(&"area_02", 18, {&"str": 50, &"vit": 50}, 11)
	var batch: Array[Dictionary] = []
	var before: Dictionary = {}
	for tick: int in 900:
		rig.line_up_a_pair()
		before = rig.row()["mastery_by_family"].duplicate()
		var paid := rig.rewards.size()
		rig.session.step()
		batch = rig.rewards.slice(paid)
		if batch.size() == 2 and rig.elites.has(batch[0]["spawn_id"]) != rig.elites.has(batch[1]["spawn_id"]):
			break
		batch = []
	assert_eq(rig.errors, PackedStringArray())
	assert_eq(batch.size(), 2, "an elite and an ordinary died on one tick")
	if batch.size() == 2:
		var earned := int(batch[0]["exp"]) + int(batch[1]["exp"])
		assert_eq(int(rig.row()["mastery_by_family"]["sword"]) - int(before["sword"]), earned)
	rig.dispose()
