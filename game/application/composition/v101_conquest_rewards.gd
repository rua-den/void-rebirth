class_name V101ConquestRewards
extends RefCounted
## W1/W2 C10/D11: stage one in-memory batch in enemy actor-ID order. No save I/O,
## gameplay timers or live mutation. The profile owner commits the result once.

class Pilot extends RefCounted:
	var roller: LootRoller
	var mastery_ratio_bps: int = 0
	var _first_loot_enabled: bool = false
	var _first_loot_ordinary_only: bool = false
	var _currency_enabled: bool = false
	var _w2_equipment: V101W2EquipmentRewards.Policy
	var _frontier_equipment: Dictionary = {}

	## `rank_id` raises Area 08's tier (V101-D100); empty keeps the area's own.
	func equipment_for(area: AreaDefinition, wave: int, rank_id: StringName = &"") -> V101W2EquipmentRewards.Policy:
		var tier := V101W2EquipmentRewards.drop_tier(area.id, area.item_tier_at_wave(wave), rank_id)
		if tier == 1:
			return _w2_equipment
		var policies: Dictionary = _frontier_equipment.get(area.id, {})
		return policies.get(tier)


## Private, one-shot output of the existing allowed W2 producer. These
## numbers are the actual LevelingService result, never public receipt data.
class W2AcceptedExp extends RefCounted:
	var key: RewardEntitlementKey
	var actor_id: int
	var award: ExpAwardResult


class W2ExpCapture extends RefCounted:
	var _entries: Array[W2AcceptedExp] = []
	var _settled: bool = false

	func _settle(entries: Array[W2AcceptedExp]) -> void:
		_entries.assign(entries)
		_entries.make_read_only()
		_settled = true

	func entries() -> Array[W2AcceptedExp]:
		return _entries.duplicate()


## The exact rolled offer a full Pack refused. Private like W2ExpCapture: it
## feeds the run-only floor and never appears in a receipt.
class W2LostOffer extends RefCounted:
	var actor_id: int
	var spawn_id: StringName
	var template_id: StringName
	var quality_id: StringName
	var main: Array[ItemRolledValue] = []
	var affixes: Array[ItemRolledValue] = []


class W2LostCapture extends RefCounted:
	var _entries: Array[W2LostOffer] = []

	func entries() -> Array[W2LostOffer]:
		return _entries.duplicate()


## The authored W1 sample opts in to its historical durable first valid pick.
static func create_representative_pilot(catalog: Dictionary, diag: ValidationResult) -> Pilot:
	var pilot := create_pilot(V101W1BattleContent.representative_loot(),
		ExpFixtureData.W1_MASTERY_RATIO_BPS, catalog, diag)
	if pilot != null:
		pilot._first_loot_enabled = true
	return pilot


## W2 opt-in for wallet awards and the first ordinary Bronze offer.
## W1 and injected fixture callers retain their behavior.
static func create_w2_pilot(catalog: Dictionary, diag: ValidationResult) -> Pilot:
	var pilot := create_representative_pilot(catalog, diag)
	if pilot != null:
		pilot._currency_enabled = true
		pilot._first_loot_ordinary_only = true
	return pilot


## Separate W2 opt-in. The trusted caller must use the same authored catalog
## for the staged ownership graph and the policy. No defaults or W1 mastery.
static func create_w2_equipment_pilot(catalog: Dictionary,
		family_weights: Array[V101W2EquipmentRewards.FamilyWeight], diag: ValidationResult,
		slot_weights: Array[V101W2EquipmentRewards.SlotWeight] = [],
		include_frontier: bool = false) -> Pilot:
	var policy := V101W2EquipmentRewards.create_policy(family_weights, catalog, diag, slot_weights)
	if policy == null:
		return null
	var pilot := Pilot.new()
	pilot._w2_equipment = policy
	if include_frontier:
		for index: int in range(3, AreaCatalog.populated_area_count()):
			var area := AreaCatalog.AREA_IDS[index]
			var policies := {}
			var tiers: Array = [2, 3] if area == &"area_06" else [3, 4, 5] if area == &"area_08" \
				else [3] if index >= 6 else [2]
			for tier: int in tiers:
				var frontier := V101W2EquipmentRewards.create_frontier_policy(area, catalog, diag, tier)
				if frontier == null:
					return null
				policies[tier] = frontier
			policies.make_read_only()
			pilot._frontier_equipment[area] = policies
		pilot._frontier_equipment.make_read_only()
	pilot._first_loot_enabled = true
	pilot._first_loot_ordinary_only = true
	pilot._currency_enabled = true
	return pilot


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
			var claim := {"actor_id": event.actor.actor_id, "character_id": step.character_id,
				"attempt_id": step.attempt_id, "spawn_id": metadata.spawn_id, "profile_id": metadata.profile_id,
				"scale_wave": metadata.scale_wave, "farm": director.run.farm,
				"origin_family": origins.get(event.actor.actor_id, &"")}
			if metadata.has("area_id"):
				claim["area_id"] = metadata.area_id
				claim["wave"] = metadata.wave
			var affix := director.session.spawner().elite_affix_of(metadata.spawn_id)
			if affix != &"":
				claim["elite"] = affix
			claims.append(claim)
	claims.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.actor_id < b.actor_id)
	return claims


static func stage(profile: Dictionary, items: V101ProfileItems, claims: Array[Dictionary],
		table: LevelingTable, pilot: Pilot, rng: RandomNumberGenerator,
		diag: ValidationResult, private_exp: W2ExpCapture = null,
		lost: W2LostCapture = null, pickup_rules: Dictionary = {}) -> Dictionary:
	if claims.is_empty() or diag == null:
		return {}
	if (items == null or pilot == null or rng == null or table == null
			or (pilot.roller == null) == (pilot._w2_equipment == null)):
		_problem(diag, "batch", "Exactly one bound loot policy and current ownership are required.")
		return {}
	if private_exp != null and (pilot._w2_equipment == null or private_exp._settled):
		_problem(diag, "batch.private_exp", "A fresh capture belongs only to the authored W2 equipment producer.")
		return {}
	var captured: Array[W2AcceptedExp] = []
	var refused: Array[W2LostOffer] = []
	var selected := StringName(profile.get("last_character_id", ""))
	var candidate := profile.duplicate(true)
	var row: Dictionary = candidate.get("characters", {}).get(String(selected), {})
	var rank := StringName(row.get("rank_id", ""))
	if not RankRules.has(rank):
		_problem(diag, "batch.selection", "Selected record of a known rank required.")
		return {}
	if table.max_level != ExpFixtureData.for_rank(table, rank).max_level:
		_problem(diag, "batch.table", "The leveling table must carry the record's rank cap.")
		return {}
	if pilot._first_loot_enabled:
		var settings: Variant = candidate.get("settings")
		if (not settings is Dictionary or settings.get("first_loot_policy") != V101ProfileSaveCodec.FIRST_LOOT_POLICY
				or not V101ProfileSaveCodec.valid_first_loot_state(row.get("first_loot_state"))):
			_problem(diag, "batch.first_loot", "The authored pilot requires the verified first-loot policy state.")
			return {}
	var record := ProgressionRecord.from_dict(row, table, diag)
	var allocation := AttributeAllocation.restore(int(row["level"]), rank,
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
		var area_id := StringName(claim.get("area_id", &"area_01"))
		# Both ways: an Area 02+ claim needs its own table, and Area 01 takes no area table.
		var wrong_table: bool = String(table.label).begins_with(String(ExpFixtureData.area_label(&""))) \
			if area_id == &"area_01" else table.label != ExpFixtureData.area_label(area_id)
		if wrong_table:
			_problem(diag, "batch.area", "An area claim requires that area's kill-award table.")
			return {}
		var wave: int = int(claim.get("scale_wave", 0))
		var equipment_policy := pilot._w2_equipment
		if equipment_policy != null and area_id != &"area_01":
			var area := AreaCatalog.shared().find(area_id)
			if area != null:
				equipment_policy = pilot.equipment_for(area, int(claim.get("wave", wave)), rank)
			if area == null or equipment_policy == null:
				_problem(diag, "batch.loot", "No equipment policy for the area's active tier.")
				return {}
		var amount := LevelingService.exp_for_kill(table, enemy, wave, diag)
		if amount < 0:
			return {}
		var elite := claim.has("elite")
		if elite:
			amount *= EliteAffixes.XP_MULT
		var award := LevelingService.apply_exp(record, table, amount)
		diag.merge(award.diagnostics)
		if not award.accepted:
			return {}
		row["exp_reserve"] = mini(SaveWireNumbers.MAX_SAFE_INTEGER, int(row["exp_reserve"]) + award.discarded)
		var origin := StringName(claim.get("origin_family", ""))
		if equipment_policy == null and V101W1BattleContent.FAMILIES.has(origin):
			@warning_ignore("integer_division")
			var credit: int = amount * pilot.mastery_ratio_bps / StatRegistry.BPS
			if credit > 0:
				var family := String(origin)
				row["mastery_by_family"][family] = int(row["mastery_by_family"].get(family, 0)) + credit
		var boss: bool = AreaCatalog.is_boss_id(enemy) if pilot._first_loot_enabled else table.is_boss(enemy)
		var offer_in_scope := pilot._first_loot_enabled and (not boss or not pilot._first_loot_ordinary_only)
		var first: bool = offer_in_scope and row["first_loot_state"] == V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE
		var dropped: bool
		var template_id: StringName
		var equipment_offer: V101W2EquipmentRewards.Offer
		if equipment_policy == null:
			var rolled := pilot.roller.roll_boss(staged_rng) if boss else (
				pilot.roller.roll_normal(enemy, wave, bool(claim.get("farm", false)), first, staged_rng))
			if not rolled.is_ok():
				_problem(diag, "batch.loot", "Pilot loot roll failed.")
				return {}
			dropped = rolled.dropped
			template_id = rolled.template_id
		else:
			var group := V101W2EquipmentRewards.ELITE if elite else V101W2EquipmentRewards.group_for_enemy(enemy)
			var profession := &""
			if not first and area_id != &"area_01" and RankRules.order(rank) >= 1:
				profession = StringName(row["class_id"])
			equipment_offer = equipment_policy.roll(group, int(row["run_seed"]), key, first, profession)
			if equipment_offer.error != &"" and equipment_offer.error != V101W2EquipmentRewards.ERROR_DRAW_EXHAUSTED:
				_problem(diag, "batch.loot", "W2 equipment requires a bound enemy group and a valid scoped claim.")
				return {}
			dropped = equipment_offer.dropped()
			template_id = equipment_offer.template_id
			first = equipment_offer.first_ordinary
		if first:
			# A valid offer consumes the entitlement even if a full Pack
			# loses it. Marker, XP, item and receipt share one candidate.
			row["first_loot_state"] = V101ProfileSaveCodec.FIRST_LOOT_CONSUMED
		var status := LootDelivery.STATUS_NO_DROP
		var filtered_id := ""
		var admitted_id := ""
		var rejection := ""
		if equipment_offer != null and equipment_offer.error != &"":
			# Exceptionally unavailable equipment randomness cannot erase
			# the trusted kill, grant a free reroll, or spend the next offer.
			status = LootDelivery.STATUS_INVALID
		elif dropped:
			status = LootDelivery.STATUS_REJECTED
			var filtered: V101ProfileItems
			var manual := equipment_offer != null and not items.matches_pickup(template_id, equipment_offer.quality_id, pickup_rules)
			if not manual and equipment_offer != null and not first and equipment_offer.quality_id == &"bronze" \
					and row.economy.filter and row.economy.gear.has(String(template_id)) \
					and int(row.wallet.gold) < SaveWireNumbers.MAX_SAFE_INTEGER and int(row.wallet.cogs) < SaveWireNumbers.MAX_SAFE_INTEGER:
				filtered = items.stage_filtered(selected, template_id, equipment_offer.main, equipment_offer.affixes)
			if filtered != null:
				filtered_id = "item_%d" % items.next_item_counter()
				items = filtered
				status = &"filtered"
				row.wallet.gold = str(int(row.wallet.gold) + 1)
				row.wallet.cogs = str(int(row.wallet.cogs) + 1)
			elif manual or items.inventory(selected).size() >= V101ProfileItems.PACK_CAPACITY:
				rejection = "manual_pickup" if manual else String(V101ProfileItems.CODE_FULL)
				if equipment_offer != null:
					var offer := W2LostOffer.new()
					offer.actor_id = actor_id
					offer.spawn_id = key.spawn_id
					offer.template_id = template_id
					offer.quality_id = equipment_offer.quality_id
					offer.main.assign(equipment_offer.main)
					offer.affixes.assign(equipment_offer.affixes)
					refused.append(offer)
			elif equipment_offer != null and items.next_item_counter() >= V101ProfileItems.MAX_SAFE_COUNTER:
				rejection = "item_counter_exhausted"
			else:
				if equipment_offer == null:
					var family := _starter_family(template_id)
					items = items.stage_admit(selected, template_id, &"bronze",
						V101W1BattleContent.starter_main_rolls(family),
						V101W1BattleContent.starter_affix_rolls(), diag)
				else:
					items = items.stage_admit(selected, template_id, equipment_offer.quality_id,
						equipment_offer.main, equipment_offer.affixes, diag)
				if items == null:
					return {}
				status = LootDelivery.STATUS_ADMITTED
				admitted_id = String(items.inventory(selected).back())
		row["reward_claim_ids"].append(key_text)
		var receipt := {"spawn_id": String(key.spawn_id), "exp": amount,
			"origin_family": String(origin), "loot_status": status,
			"loot_template_id": String(template_id)}
		if not filtered_id.is_empty():
			receipt["filtered_id"] = filtered_id
		if not admitted_id.is_empty():
			receipt["loot_item_instance_id"] = admitted_id
		if equipment_offer != null:
			receipt["loot_family_id"] = String(equipment_offer.family_id) if dropped else ""
			receipt["loot_quality_id"] = String(equipment_offer.quality_id) if dropped else ""
			receipt["loot_first_ordinary_offer"] = first
			if equipment_policy.is_mixed():
				receipt["loot_slot_id"] = String(equipment_offer.slot_id) if dropped else ""
			if not rejection.is_empty():
				receipt["loot_rejection_reason"] = rejection
			if equipment_offer.error != &"":
				receipt["loot_error"] = String(equipment_offer.error)
		if pilot._currency_enabled:
			receipt["wallet_credit"] = _stage_currency(row, enemy, key, area_id, EliteAffixes.GOLD_MULT if elite else 1)
		events.append(receipt)
		if private_exp != null:
			var accepted := W2AcceptedExp.new()
			accepted.key = key
			accepted.actor_id = actor_id
			accepted.award = award
			captured.append(accepted)
	if events.is_empty():
		return {}
	if record.level != original_level and not allocation.grant_levels(original_level, record.level, rank):
		_problem(diag, "batch.level", "Invalid level transition.")
		return {}
	row["level"] = record.level
	row["exp"] = record.exp_points
	row["earned_attribute_points"] = allocation.earned()
	row["unspent_attribute_points"] = allocation.unspent()
	candidate.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	row.merge(V101ItemWireCodec.encode_location(items, selected), true)
	if not diag.is_valid():
		return {}
	if private_exp != null:
		private_exp._settle(captured)
	if lost != null:
		lost._entries.assign(refused)
	return {"profile": candidate, "items": items, "events": events, "rng_state": staged_rng.state}


## The already-admitted kill owns the currency payment. A currency-only roll
## error remains in its receipt rather than discarding EXP or gear. The
## caller validates and publishes this detached graph with the existing RNG.
static func _stage_currency(row: Dictionary, enemy: StringName,
		key: RewardEntitlementKey, area_id: StringName = &"area_01",
		gold_mult: int = 1) -> Dictionary:
	# Equipment and currency share the authored size groups.
	var group := V101W2EquipmentRewards.group_for_enemy(enemy)
	var multiplier := 10000 if area_id == &"area_01" else AreaCatalog.shared().find(area_id).currency_mult_bps
	var rolled := V101CurrencyRoll.roll(group, int(row["run_seed"]), key, multiplier)
	var receipt := {"gold": 0, "cogs": 0, "capped_gold": 0, "capped_cogs": 0}
	if not rolled.error.is_empty():
		receipt["error"] = String(rolled.error)
		return receipt
	# The profile owner has already validated these canonical decimal strings.
	var wallet: Dictionary = row["wallet"]
	var gold := int(wallet["gold"])
	var cogs := int(wallet["cogs"])
	var gold_award := rolled.gold * gold_mult
	var paid_gold := mini(gold_award, SaveWireNumbers.MAX_SAFE_INTEGER - gold)
	var paid_cogs := mini(rolled.cogs, SaveWireNumbers.MAX_SAFE_INTEGER - cogs)
	wallet["gold"] = str(gold + paid_gold)
	wallet["cogs"] = str(cogs + paid_cogs)
	receipt["gold"] = paid_gold
	receipt["cogs"] = paid_cogs
	receipt["capped_gold"] = gold_award - paid_gold
	receipt["capped_cogs"] = rolled.cogs - paid_cogs
	return receipt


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
