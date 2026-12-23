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
	var stage := func(first_elite: bool) -> Dictionary:
		var claims: Array[Dictionary] = []
		for index: int in 8:
			var claim := {"actor_id": index + 2, "character_id": character, "attempt_id": attempt,
				"spawn_id": StringName("w1c0s%d" % index), "profile_id": &"grunt", "scale_wave": 1,
				"farm": false, "origin_family": &"", "area_id": &"area_02"}
			if first_elite and index == 0:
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
	var plain: Dictionary = stage.call(false)
	var promoted: Dictionary = stage.call(true)
	assert_eq(promoted.events[0]["exp"], plain.events[0]["exp"] * 3)
	assert_ne(promoted.events[0]["loot_status"], LootDelivery.STATUS_NO_DROP)
	for index: int in range(1, 8):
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
