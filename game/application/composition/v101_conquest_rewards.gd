class_name V101ConquestRewards
extends RefCounted
## W1 C10/D11: stage one in-memory batch in enemy actor-ID order. No save I/O,
## gameplay timers or live mutation. The profile owner commits the result once.

class Pilot extends RefCounted:
	var roller: LootRoller
	var mastery_ratio_bps: int = 0


## Explicit W1 test-balance injection. There is no implicit loot or mastery rule.
static func create_pilot(content: LootContent, ratio_bps: int,
		catalog: Dictionary, diag: ValidationResult) -> Pilot:
	if content == null or ratio_bps < 0 or ratio_bps > StatRegistry.BPS:
		_problem(diag, "pilot", "Explicit valid W1 loot and mastery fixture required.")
		return null
	diag.merge(content.validate(null))
	if not diag.is_valid():
		return null
	for enemy: StringName in V101W1BattleContent.ENEMIES:
		if enemy != WaveFixture.BOSS_PROFILE and not content.drop_pct_by_enemy.has(enemy):
			_problem(diag, "pilot.loot", "An explicit chance is required for every normal W1 enemy.")
			return null
	for table: Dictionary in content.tables.values():
		for id: Variant in table["ids"]:
			var template: Variant = catalog.get(id)
			if not template is V101ItemTemplate or V101W1BattleContent.starter_id(template.weapon_family_id) != id:
				_problem(diag, "pilot.loot", "W1 loot must reference an admitted typed starter-family template.")
				return null
	var frozen := LootContent.new()
	frozen.tables = content.tables.duplicate(true)
	frozen.drop_pct_by_enemy = content.drop_pct_by_enemy.duplicate(true)
	frozen.tier1_max_wave = content.tier1_max_wave
	frozen.tier2_max_wave = content.tier2_max_wave
	var pilot := Pilot.new()
	pilot.roller = LootRoller.create(frozen)
	pilot.mastery_ratio_bps = ratio_bps
	return pilot


## D11 metadata is still available in the pre-spawn phase before retirement.
## Keep weapon attribution only from the authoritative lethal impact by the
## scoped player. The victim-only death can still grant EXP without mastery.
static func collect(step: StepResult, director: ConquestDirector,
		player: ActorRef) -> Array[Dictionary]:
	var claims: Array[Dictionary] = []
	var origins: Dictionary = {}
	for event: SimEvent in step.events:
		if (event.type == SimEvent.ATTACK_HIT and event.killed and event.actor.equals(player)
				and _same_step(event, step) and event.other_actor.generation == step.generation):
			origins[event.other_actor.actor_id] = event.origin_family_id
	for event: SimEvent in step.events:
		if event.type != SimEvent.ACTOR_DIED or event.actor.equals(player) or not _same_step(event, step):
			continue
		var metadata := director.reward_metadata(event.actor)
		if not metadata.is_empty() and metadata.get("attempt_id") == step.attempt_id:
			claims.append({"actor_id": event.actor.actor_id, "character_id": step.character_id,
				"attempt_id": step.attempt_id, "spawn_id": metadata.spawn_id, "profile_id": metadata.profile_id,
				"scale_wave": metadata.scale_wave, "farm": director.run.farm,
				"origin_family": origins.get(event.actor.actor_id, &"")})
	claims.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.actor_id < b.actor_id)
	return claims


static func stage(profile: Dictionary, items: V101ProfileItems, claims: Array[Dictionary],
		table: LevelingTable, pilot: Pilot, rng: RandomNumberGenerator,
		diag: ValidationResult) -> Dictionary:
	if claims.is_empty():
		return {}
	if items == null or pilot == null or pilot.roller == null or rng == null or table == null:
		_problem(diag, "batch", "A bound reward fixture and current ownership are required.")
		return {}
	var selected := StringName(profile.get("last_character_id", ""))
	var candidate := profile.duplicate(true)
	var row: Dictionary = candidate.get("characters", {}).get(String(selected), {})
	if row.is_empty() or row.get("rank_id") != "base":
		_problem(diag, "batch.selection", "Selected Base record required.")
		return {}
	var record := ProgressionRecord.from_dict(row, table, diag)
	var allocation := AttributeAllocation.restore(int(row["level"]), &"base",
		int(row["earned_attribute_points"]), row["attribute_allocations"],
		int(row["unspent_attribute_points"]), diag)
	if record == null or allocation == null or not diag.is_valid():
		return {}
	var original_level := record.level
	var staged_rng := RandomNumberGenerator.new()
	staged_rng.seed = rng.seed
	staged_rng.state = rng.state
	var events: Array[Dictionary] = []
	var previous_actor_id: int = 0
	for claim: Dictionary in claims:
		var actor_id: int = int(claim.get("actor_id", 0))
		var key := RewardEntitlementKey.create(StringName(claim.get("character_id", "")),
			int(claim.get("attempt_id", 0)), StringName(claim.get("spawn_id", "")))
		if (actor_id <= previous_actor_id or not key.is_valid() or key.character_id != selected
				or key.attempt_id != int(row["attempt_counter"])):
			_problem(diag, "batch.scope", "Out-of-order or out-of-scope reward claim.")
			return {}
		previous_actor_id = actor_id
		var key_text := key.to_string_key()
		if row["reward_claim_ids"].has(key_text):
			continue
		var enemy := StringName(claim.get("profile_id", ""))
		var wave: int = int(claim.get("scale_wave", 0))
		var amount := LevelingService.exp_for_kill(table, enemy, wave, diag)
		if amount < 0:
			return {}
		var award := LevelingService.apply_exp(record, table, amount)
		diag.merge(award.diagnostics)
		if not award.accepted:
			return {}
		row["exp_reserve"] = int(row["exp_reserve"]) + award.discarded
		var origin := StringName(claim.get("origin_family", ""))
		if V101W1BattleContent.FAMILIES.has(origin):
			@warning_ignore("integer_division")
			var credit: int = amount * pilot.mastery_ratio_bps / StatRegistry.BPS
			if credit > 0:
				var family := String(origin)
				row["mastery_by_family"][family] = int(row["mastery_by_family"].get(family, 0)) + credit
		var rolled := pilot.roller.roll_boss(staged_rng) if table.is_boss(enemy) else (
			pilot.roller.roll_normal(enemy, wave, bool(claim.get("farm", false)), false, staged_rng))
		if not rolled.is_ok():
			_problem(diag, "batch.loot", "Pilot loot roll failed.")
			return {}
		var status := LootDelivery.STATUS_NO_DROP
		if rolled.dropped:
			status = LootDelivery.STATUS_REJECTED
			if items.inventory(selected).size() < V101ProfileItems.CAPACITY:
				var family := _starter_family(rolled.template_id)
				items = items.stage_admit(selected, rolled.template_id, &"bronze",
					V101W1BattleContent.starter_main_rolls(family),
					V101W1BattleContent.starter_affix_rolls(), diag)
				if items == null:
					return {}
				status = LootDelivery.STATUS_ADMITTED
		row["reward_claim_ids"].append(key_text)
		events.append({"spawn_id": String(key.spawn_id), "exp": amount,
			"origin_family": String(origin), "loot_status": status,
			"loot_template_id": String(rolled.template_id)})
	if events.is_empty():
		return {}
	if record.level != original_level and not allocation.grant_levels(original_level, record.level, &"base"):
		_problem(diag, "batch.level", "Invalid Base level transition.")
		return {}
	row["level"] = record.level
	row["exp"] = record.exp_points
	row["earned_attribute_points"] = allocation.earned()
	row["unspent_attribute_points"] = allocation.unspent()
	candidate.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	row.merge(V101ItemWireCodec.encode_location(items, selected), true)
	if not diag.is_valid():
		return {}
	return {"profile": candidate, "items": items, "events": events, "rng_state": staged_rng.state}


static func _same_step(event: SimEvent, step: StepResult) -> bool:
	return event.attempt_id == step.attempt_id and event.character_id == step.character_id \
		and event.tick == step.tick and event.actor.generation == step.generation


static func _starter_family(template_id: StringName) -> StringName:
	for family: StringName in V101W1BattleContent.FAMILIES:
		if V101W1BattleContent.starter_id(family) == template_id:
			return family
	return &""


static func _problem(diag: ValidationResult, path: String, message: String) -> void:
	diag.add(ValidationResult.CODE_OUT_OF_RANGE, "v101_conquest_rewards", path, message)
