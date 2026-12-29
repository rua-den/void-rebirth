class_name V101W2RewardComposer
extends RefCounted
## The explicit reward trial shares one catalog and the existing phase-5
## memory publisher. No reserve policy, Mastery producer or save I/O here.

class Stager extends V101ProfileRuntime.MemoryRewardStager:
	var _pilot: V101ConquestRewards.Pilot
	var _capture_mastery_exp: bool

	func _init(pilot: V101ConquestRewards.Pilot, capture_mastery_exp: bool = false) -> void:
		_pilot = pilot
		_capture_mastery_exp = capture_mastery_exp

	func stage(profile: Dictionary, owner: V101ProfileItems, claims: Array[Dictionary],
			table: LevelingTable, draws: RandomNumberGenerator, diag: ValidationResult) -> V101ProfileRuntime.MemoryRewardBatch:
		var private_exp := V101ConquestRewards.W2ExpCapture.new() if _capture_mastery_exp else null
		var lost := V101ConquestRewards.W2LostCapture.new()
		var staged := V101ConquestRewards.stage(profile, owner, claims, table, _pilot, draws, diag,
			private_exp, lost, pickup_rules)
		if staged.is_empty() or not diag.is_valid():
			return null
		var batch := V101ProfileRuntime.MemoryRewardBatch.new()
		batch.profile = staged.profile
		batch.receipts.assign(staged.events)
		batch.mastery_exp = private_exp
		batch.lost_offers = lost
		draws.state = staged.rng_state  # Detached; only the Runtime commits this cursor.
		return batch


## No caller-controlled path, starter rows or roll weights. Do not fall back
## to the old owner or W1 graph if the exact authored packet fails validation.
static func create_approved(diag: ValidationResult) -> V101ProfileRuntime:
	return _compose(diag, false)


## Opt-in owner reward trial only. Every existing asset and save identity is
## shared with the prior reward trial; only its trusted Mastery bind is enabled.
static func create_mastery_candidate(diag: ValidationResult) -> V101ProfileRuntime:
	return _compose(diag, true)


## Candidate F5 route adds only the earned namespace's read-only Rank I menu.
static func create_rank1_candidate(diag: ValidationResult) -> V101ProfileRuntime:
	var runtime := _compose(diag, true)
	return runtime if runtime != null and runtime.bind_reward_playtest_rank1(diag) else null


static func _compose(diag: ValidationResult, enable_mastery: bool) -> V101ProfileRuntime:
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag, true)
	if policy == null:
		return null
	var catalog := policy.catalog(diag)
	var weights := V101W2TrialRewardContent.family_weights()
	if weights.size() != V101ItemTemplate.TRIAL_FAMILIES.size():
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "w2_reward_playtest", "family_weights",
			"The approved Base trial must cover all five families.")
		return null
	var pilot := V101ConquestRewards.create_w2_equipment_pilot(catalog, weights, diag,
		V101W2WearableContent.slot_weights(), true)
	if pilot == null or not diag.is_valid():
		return null
	var runtime := V101ProfileRuntime.create_playtest(policy, diag)
	var stager := Stager.new(pilot, enable_mastery)
	if runtime == null or not runtime.bind_playtest_memory_rewards(stager, diag):
		return null
	if enable_mastery and not runtime.bind_playtest_mastery(stager, diag):
		return null
	return runtime
