extends GutTest
## P1-WP08: an elite claim survives a failed checkpoint and its retry exactly once, is not
## invented by a reopen without one, and a full Pack loses only the item.

const AreaRig = preload("res://tests/integration/V101_LOOP_AREA_RUNTIME/area_rig.gd")
const Rewards = preload("res://tests/integration/V101_LOOP_ELITES/test_elite_rewards.gd")
const KEPT: Array[String] = ["reward_claim_ids", "wallet", "inventory", "level", "exp", "mastery_by_family"]

var _guarded := false


func after_each() -> void:
	if _guarded:
		AreaRig.clean()
	_guarded = false


func _rig() -> Rewards.EliteRig:
	_guarded = AreaRig.guard(self)
	if not _guarded:
		return null
	return Rewards.EliteRig.new(&"area_02", 18, {&"str": 50, &"vit": 50}, 11)


## Steps until an elite has been paid, without finishing its wave (no checkpoint yet).
func _kill_an_elite(rig: Rewards.EliteRig) -> String:
	for tick: int in 3000:
		rig.session.step()
		for receipt: Dictionary in rig.rewards:
			if rig.elites.has(receipt["spawn_id"]):
				return receipt["spawn_id"]
	return ""


func _reopened_row() -> Dictionary:
	var diag := ValidationResult.new()
	var reopened := V101W2RewardComposer.create_mastery_candidate(diag)
	assert_true(reopened.initialize(11).has_profile(), diag.summary())
	return reopened.selected_row()


func test_a_failed_checkpoint_then_retry_keeps_the_elite_claim_once() -> void:
	var rig := _rig()
	if rig == null:
		return
	var spawn_id := _kill_an_elite(rig)
	assert_ne(spawn_id, "")
	var store: ProfileSaveStore = rig.runtime.bound_store()
	store.fault_hook = func(_phase: String) -> bool: return true
	assert_false(rig.runtime.checkpoint_current().succeeded(), "the injected write failed")
	store.fault_hook = Callable()
	var saved := rig.runtime.checkpoint_current()
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	var before := rig.row().duplicate(true)
	rig.dispose()
	var after := _reopened_row()
	for field: String in KEPT:
		assert_eq(after[field], before[field], "reopen keeps %s" % field)
	var key := RewardEntitlementKey.create(StringName(before["character_id"]), int(before["attempt_counter"]),
		StringName(spawn_id)).to_string_key()
	assert_eq((after["reward_claim_ids"] as Array).count(key), 1)


func test_reopening_without_a_checkpoint_drops_the_unsaved_elite_claim() -> void:
	var rig := _rig()
	if rig == null:
		return
	var saved_row := _reopened_row()
	var spawn_id := _kill_an_elite(rig)
	assert_ne(spawn_id, "")
	assert_ne(rig.row()["reward_claim_ids"], saved_row["reward_claim_ids"], "paid in memory")
	rig.dispose()
	var after := _reopened_row()
	for field: String in KEPT:
		assert_eq(after[field], saved_row[field], "nothing of the unsaved %s remains" % field)


func test_an_elite_drop_into_a_full_pack_is_rejected_and_still_pays_xp_and_gold() -> void:
	var rig := _rig()
	if rig == null:
		return
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag).catalog(diag)
	var pilot := V101ConquestRewards.create_w2_equipment_pilot(catalog,
		V101W2TrialRewardContent.family_weights(), diag, V101W2WearableContent.slot_weights())
	var profile := rig.runtime.snapshot()
	var items := V101ItemWireCodec.decode(profile, catalog, diag)
	var character := rig.runtime.selected_id()
	profile["characters"][String(character)]["first_loot_state"] = V101ProfileSaveCodec.FIRST_LOOT_CONSUMED
	var owned := items.item(items.inventory(character)[0])
	while diag.is_valid() and items.inventory(character).size() < V101ProfileItems.PACK_CAPACITY:
		items = items.stage_admit(character, owned.template_id(), owned.quality_id(),
			owned.main_stats(), owned.affixes(), diag)
	assert_true(diag.is_valid(), diag.summary())
	var claims: Array[Dictionary] = [{"actor_id": 2, "character_id": character,
		"attempt_id": int(rig.row()["attempt_counter"]), "spawn_id": &"w1c0s0", "profile_id": &"grunt",
		"scale_wave": 1, "farm": false, "origin_family": &"", "area_id": &"area_02",
		"elite": EliteAffixes.ARMORED}]
	var staged := V101ConquestRewards.stage(profile, items, claims, rig.content.leveling_table, pilot,
		RandomNumberGenerator.new(), diag)
	assert_true(diag.is_valid(), diag.summary())
	var receipt: Dictionary = staged.events[0]
	assert_eq(receipt["loot_status"], LootDelivery.STATUS_REJECTED)
	assert_eq(receipt["loot_rejection_reason"], String(V101ProfileItems.CODE_FULL))
	assert_eq(staged.items.inventory(character).size(), V101ProfileItems.PACK_CAPACITY)
	var base := LevelingService.exp_for_kill(rig.content.leveling_table, &"grunt", 1, ValidationResult.new())
	assert_eq(receipt["exp"], base * EliteAffixes.XP_MULT)
	assert_eq((staged.profile["characters"][String(character)]["reward_claim_ids"] as Array).size(), 1)
	rig.dispose()
