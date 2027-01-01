class_name V101W2EquipmentRewards
extends RefCounted
## Deterministic W2 equipment offers, not entitlement admission or persistence.
## Current group odds are locked; family weights and all item rolls are authored inputs.
## An explicit slot table opts into the mixed weapon/wearable pool
## (W2_WEARABLE_VERTICAL_SLICE); without one the policy stays weapon-only.

const SMALL: StringName = &"small"
const MEDIUM: StringName = &"medium"
const LARGE: StringName = &"large"
const BOSS: StringName = &"boss"
## Promoted ordinary enemy (WORLD_AND_LOOT 4): certain drop, Silver weight doubled, no Gold.
const ELITE: StringName = &"elite"
const BRONZE: StringName = &"bronze"
const SILVER: StringName = &"silver"
const GOLD: StringName = &"gold"
const CODE_POLICY: StringName = &"invalid_w2_equipment_policy"
const ERROR_INVALID_CLAIM: StringName = &"invalid_w2_equipment_claim"
const ERROR_UNKNOWN_GROUP: StringName = &"unknown_w2_equipment_group"
const ERROR_DRAW_EXHAUSTED: StringName = &"w2_equipment_draw_exhausted"

const _BPS: int = StatRegistry.BPS
const _QUALITY_IDS: Array[StringName] = [BRONZE, SILVER, GOLD]
const _MAX_POOL_WEIGHT: int = V101EquipmentQualityRoll.MAX_WEIGHT_TOTAL
const _MAX_RULES_PER_TEMPLATE: int = 3 * StatCalculator.MAX_V101_CONTRIBUTIONS
const _DRAW_DOMAIN: int = 1 << 53
const _DRAW_RETRIES: int = 8
const _STREAM_VERSION: String = "void_rebirth|w2_equipment_roll|1"


class FamilyWeight extends RefCounted:
	var family_id: StringName
	var weight: int

	static func create(family: StringName, value: int) -> FamilyWeight:
		var row := FamilyWeight.new()
		row.family_id = family
		row.weight = value
		return row


class SlotWeight extends RefCounted:
	var slot_id: StringName
	var weight: int

	static func create(slot: StringName, value: int) -> SlotWeight:
		var row := SlotWeight.new()
		row.slot_id = slot
		row.weight = value
		return row


class Offer extends RefCounted:
	var error: StringName = &""
	var slot_id: StringName = &""
	var family_id: StringName = &""
	var template_id: StringName = &""
	var quality_id: StringName = &""
	var first_ordinary: bool = false
	var gate_ticket: int = 0
	var quality_ticket: int = 0
	var family_ticket: int = 0
	## Zero when no slot was drawn (weapon-only policy or first ordinary offer).
	var slot_ticket: int = 0
	var main: Array[ItemRolledValue] = []
	var affixes: Array[ItemRolledValue] = []

	func dropped() -> bool:
		return error == &"" and template_id != &""


class Policy extends RefCounted:
	var _families: Array[StringName] = []
	var _weights: Array[int] = []
	var _templates: Dictionary = {}
	var _total: int = 0
	var _slots: Array[StringName] = []
	var _slot_weights: Array[int] = []
	var _wearables: Dictionary = {}
	var _slot_total: int = 0
	var _frontier_odds: bool = false
	var _herald_weapon_bonus: int = 0

	func is_mixed() -> bool:
		return _slot_total > 0

	func roll(group: StringName, run_seed: int, claim: RewardEntitlementKey,
			first_ordinary_eligible: bool, profession: StringName = &"") -> Offer:
		var offer := Offer.new()
		var chance := V101W2EquipmentRewards.drop_chance_bps(group, _frontier_odds)
		if chance == 0:
			offer.error = ERROR_UNKNOWN_GROUP
			return offer
		if (_total < 1 or claim == null or run_seed < 0 or run_seed >= _DRAW_DOMAIN
				or claim.attempt_id < 1 or claim.attempt_id >= _DRAW_DOMAIN
				or not V101ItemTemplate.valid_id(claim.character_id)
				or not V101ItemTemplate.valid_id(claim.spawn_id)):
			offer.error = ERROR_INVALID_CLAIM
			return offer
		# This stream never advances W1 RNG or currency lanes. Boss always uses
		# the regular quality pool; its kill can never be a first-ordinary offer.
		var prefix := "%s|%d|%s" % [_STREAM_VERSION, run_seed, claim.to_string_key()]
		var first := first_ordinary_eligible and group != BOSS
		if not first:
			offer.gate_ticket = V101W2EquipmentRewards._uniform(prefix, "gate", 1, _BPS)
			if offer.gate_ticket < 1:
				offer.error = ERROR_DRAW_EXHAUSTED
				return offer
			if offer.gate_ticket > chance:
				return offer
			var quality_weights := V101W2EquipmentRewards._quality_weights(group)
			var quality_total := 0
			for weight: int in quality_weights:
				quality_total += weight
			offer.quality_ticket = V101W2EquipmentRewards._uniform(prefix, "quality", 1, quality_total)
			offer.quality_id = V101W2EquipmentRewards.quality_for_ticket(group, offer.quality_ticket)
			if offer.quality_id == &"":
				offer.error = ERROR_DRAW_EXHAUSTED
				return offer
		else:
			offer.quality_id = BRONZE
		return _pick_item(offer, prefix, first, group == BOSS, profession)

	## A promised item of one quality (Milestone Chest): same pool and rolls as a drop, no gate.
	func offer_of_quality(quality: StringName, prefix: String, profession: StringName = &"") -> Offer:
		var offer := Offer.new()
		offer.quality_id = quality
		return _pick_item(offer, prefix, false, false, profession)

	func _pick_item(offer: Offer, prefix: String, first: bool, boss: bool,
			profession: StringName) -> Offer:
		# Separate hash lane: weapon gate, quality, family and value tickets
		# are unaffected. The first ordinary offer is always a weapon.
		var slot: StringName = &"weapon"
		if is_mixed() and not first:
			# A bonus interval at the end preserves every existing slot boundary.
			var bonus := _herald_weapon_bonus if boss and offer.quality_id == GOLD else 0
			offer.slot_ticket = V101W2EquipmentRewards._uniform(prefix, "slot", 1, _slot_total + bonus)
			if offer.slot_ticket < 1:
				offer.error = ERROR_DRAW_EXHAUSTED
				return offer
			if offer.slot_ticket <= _slot_total:
				slot = LootRoller.id_for_weight_roll(_slots, _slot_weights, offer.slot_ticket)
		if slot != &"weapon":
			var wearable: V101ItemTemplate = _wearables.get(slot)
			if wearable == null or not _resolve_rolls(wearable, prefix, offer):
				offer.error = ERROR_DRAW_EXHAUSTED
				return offer
			offer.slot_id = slot
			offer.template_id = wearable.template_id
			return offer
		offer.family_ticket = family_ticket(prefix, profession)
		offer.family_id = LootRoller.id_for_weight_roll(_families, _weights, offer.family_ticket)
		var template: V101ItemTemplate = _templates.get(offer.family_id)
		if template == null or not _resolve_rolls(template, prefix, offer):
			offer.error = ERROR_DRAW_EXHAUSTED
			return offer
		offer.slot_id = slot
		offer.template_id = template.template_id
		offer.first_ordinary = first
		return offer

	## Keep the ticket in full-pool coordinates for replay and diagnostics.
	## Profession selection is independent of slot, rarity and the original family lane.
	func family_ticket(prefix: String, profession: StringName) -> int:
		if profession != &"":
			var lane := V101W2EquipmentRewards._uniform(prefix, "profession", 1, 10)
			if lane < 1:
				return -1
			if lane <= 7:
				var total := profession_weight(profession)
				if total > 0:
					var ticket := V101W2EquipmentRewards._uniform(prefix, "family", 1, total)
					return full_ticket(profession, ticket)
		return V101W2EquipmentRewards._uniform(prefix, "family", 1, _total)

	func profession_weight(profession: StringName) -> int:
		var total := 0
		for i: int in _families.size():
			if V101ItemTemplate.is_weapon_family_eligible(_families[i], profession, &"rank_1"):
				total += _weights[i]
		return total

	func full_ticket(profession: StringName, ticket: int) -> int:
		if ticket < 1:
			return -1
		var offset := 0
		for i: int in _families.size():
			if V101ItemTemplate.is_weapon_family_eligible(_families[i], profession, &"rank_1"):
				if ticket <= _weights[i]:
					return offset + ticket
				ticket -= _weights[i]
			offset += _weights[i]
		return -1

	func _resolve_rolls(template: V101ItemTemplate, prefix: String, offer: Offer) -> bool:
		for rule: ItemRollRule in template.main_roll_rules:
			if rule.quality_id != offer.quality_id:
				continue
			var key := "main_value:%s:%s" % [rule.stat_id, rule.kind]
			var main_value := V101W2EquipmentRewards._value_for_rule(prefix, key, rule)
			if main_value == null:
				return false
			offer.main.append(main_value)
		var eligible: Array[ItemRollRule] = []
		for rule: ItemRollRule in template.affix_rules:
			if rule.quality_id == offer.quality_id:
				eligible.append(rule)
		for i: int in template.required_affix_count(offer.quality_id):
			var ticket := V101W2EquipmentRewards._uniform(prefix, "affix_pick:%d" % i, 1, eligible.size())
			if ticket < 1:
				return false
			# No per-affix weights are authored: eligible registered IDs are
			# sampled uniformly without replacement, preserving input order.
			var rule: ItemRollRule = eligible.pop_at(ticket - 1)
			var affix := V101W2EquipmentRewards._value_for_rule(prefix, "affix_value:%s" % rule.affix_id, rule)
			if affix == null:
				return false
			offer.affixes.append(affix)
		return true


## A missing family, quality or roll rule is a setup failure, never an implicit
## drop table. Only stable schema-2 trial IDs are approved for this foundation.
## An empty slot table is the explicit weapon-only compatibility path.
static func create_policy(ordered: Array[FamilyWeight], catalog: Dictionary,
		diag: ValidationResult, slots: Array[SlotWeight] = []) -> Policy:
	return _create_policy(ordered, catalog, diag, slots, &"", 1)


static func create_cinder_policy(catalog: Dictionary, diag: ValidationResult) -> Policy:
	return create_frontier_policy(&"area_04", catalog, diag)


static func create_abbey_policy(catalog: Dictionary, diag: ValidationResult) -> Policy:
	return create_frontier_policy(&"area_05", catalog, diag)


static func create_rust_policy(catalog: Dictionary, diag: ValidationResult, tier: int) -> Policy:
	return create_frontier_policy(&"area_06", catalog, diag, tier)


static func frontier_favored_slots(area: StringName) -> Array[StringName]:
	match area:
		&"area_07": return [&"ring", &"necklace"]
		&"area_08": return [&"boots", &"pants"]
	return []


## V101-D100: Area 08 (its drops and Rift Silver) pays the higher of the area's tier and the
## top tier of the character's rank. Every other area keeps its own.
static func drop_tier(area: StringName, area_tier: int, rank_id: StringName) -> int:
	if area != &"area_08":
		return area_tier
	return maxi(area_tier, RankRules.top_gear_tier(rank_id))


static func create_frontier_policy(area: StringName, catalog: Dictionary,
		diag: ValidationResult, tier: int = 2) -> Policy:
	if diag == null or not diag.is_valid():
		return null
	var slots: Array[SlotWeight]
	if area in [&"area_04", &"area_05"] and tier != 2:
		_problem(diag, String(area), "Cinder and Abbey bind Tier II only.")
		return null
	match area:
		&"area_04":
			slots = V101CinderEquipmentContent.slot_weights()
		&"area_05":
			slots = V101AbbeyEquipmentContent.slot_weights()
		&"area_06":
			if tier not in [2, 3]:
				_problem(diag, String(area), "Rust binds Tier II or III only.")
				return null
			slots = V101RustEquipmentContent.slot_weights()
		&"area_07", &"area_08":
			if area == &"area_07" and tier != 3:
				_problem(diag, String(area), "Canopy binds Tier III only.")
				return null
			if tier not in [3, 4, 5]:
				_problem(diag, String(area), "Threshold binds Tier III to V only.")
				return null
			slots = V101TierTwoEquipmentContent.slot_weights(frontier_favored_slots(area))
		_:
			_problem(diag, String(area), "Unknown frontier equipment pool.")
			return null
	var families := V101W2TrialRewardContent.family_weights()
	for family: StringName in V101ItemTemplate.RANK_I_WEAPON_FAMILIES:
		families.append(FamilyWeight.create(family, 1))
	for row: FamilyWeight in families:
		if (area == &"area_07" and row.family_id in [&"dual_blades", &"dagger", &"sword"]) or (
				area == &"area_08" and row.family_id in [&"wand", &"gloves", &"slingshot"]):
			row.weight *= 2
	var bound := _create_policy(families, catalog, diag, slots, area, tier)
	if bound != null and area == &"area_08":
		bound._herald_weapon_bonus = bound._slot_weights[bound._slots.find(&"weapon")]
	return bound


static func _template_id(area: StringName, key: StringName, wearable: bool, tier: int) -> StringName:
	match area:
		&"area_04":
			return V101CinderEquipmentContent.template_id(key, wearable)
		&"area_05":
			return V101AbbeyEquipmentContent.template_id(key, wearable)
		&"area_06", &"area_07", &"area_08":
			return V101RustEquipmentContent.template_id(key, wearable, tier)
	return V101W2WearableContent.template_id(key) if wearable else V101W2TrialWeaponDefinitions.schema2_template_id(key)


static func _create_policy(ordered: Array[FamilyWeight], catalog: Dictionary,
		diag: ValidationResult, slots: Array[SlotWeight], frontier_area: StringName, tier: int) -> Policy:
	var frontier := frontier_area != &""
	if diag == null or not diag.is_valid():
		return null
	var allowed := V101ItemTemplate.weapon_families() if frontier else V101ItemTemplate.TRIAL_FAMILIES
	if ordered.is_empty() or ordered.size() > allowed.size():
		_problem(diag, "family_weights", "Supply a nonempty ordered family pool for this area.")
		return null
	var policy := Policy.new()
	policy._frontier_odds = frontier
	for row: FamilyWeight in ordered:
		if (row == null or not allowed.has(row.family_id)
				or policy._templates.has(row.family_id) or row.weight <= 0
				or row.weight > _MAX_POOL_WEIGHT - policy._total):
			_problem(diag, "family_weights", "Unknown/duplicate family or unbounded/nonpositive weight.")
			return null
		var id := _template_id(frontier_area, row.family_id, false, tier)
		var value: Variant = catalog.get(id)
		if not value is V101ItemTemplate or not _validate_template(value, id, row.family_id, diag, tier):
			if diag.is_valid():
				_problem(diag, String(id), "Complete typed weapon definition required.")
			return null
		policy._families.append(row.family_id)
		policy._weights.append(row.weight)
		policy._total += row.weight
		policy._templates[row.family_id] = value.duplicate_template()
	if not slots.is_empty() and not _bind_slots(policy, slots, catalog, diag, frontier_area, tier):
		return null
	policy._families.make_read_only()
	policy._weights.make_read_only()
	policy._templates.make_read_only()
	return policy


## The mixed table must name the weapon and every wearable slot exactly once.
static func _bind_slots(policy: Policy, slots: Array[SlotWeight], catalog: Dictionary,
		diag: ValidationResult, frontier_area: StringName, tier: int) -> bool:
	for row: SlotWeight in slots:
		if (row == null or not V101ItemTemplate.SLOT_ORDER.has(row.slot_id)
				or policy._slots.has(row.slot_id) or row.weight <= 0
				or row.weight > _MAX_POOL_WEIGHT - policy._slot_total):
			_problem(diag, "slot_weights", "Unknown/duplicate slot or unbounded/nonpositive weight.")
			return false
		if row.slot_id != &"weapon":
			var id := _template_id(frontier_area, row.slot_id, true, tier)
			var value: Variant = catalog.get(id)
			if not value is V101ItemTemplate or not _validate_wearable(value, id, row.slot_id, diag, tier):
				if diag.is_valid():
					_problem(diag, String(id), "Complete typed wearable definition required.")
				return false
			policy._wearables[row.slot_id] = value.duplicate_template()
		policy._slots.append(row.slot_id)
		policy._slot_weights.append(row.weight)
		policy._slot_total += row.weight
	if policy._slots.size() != V101ItemTemplate.SLOT_ORDER.size():
		_problem(diag, "slot_weights", "The weapon and all seven wearable slots are required.")
		return false
	policy._slots.make_read_only()
	policy._slot_weights.make_read_only()
	policy._wearables.make_read_only()
	return true


## Size group of an authored enemy: archetype rows name small or large, area bosses are boss.
static func group_for_enemy(profile_id: StringName) -> StringName:
	if AreaCatalog.is_boss_id(profile_id):
		return BOSS
	return EnemyArchetypeContent.base_row(profile_id).get("group", &"")


static func drop_chance_bps(group: StringName, frontier: bool = false) -> int:
	match group:
		SMALL:
			return 300 if frontier else 4500
		MEDIUM, LARGE:
			return 600 if frontier else 3500
		BOSS, ELITE:
			return _BPS
	return 0


static func passes_gate(group: StringName, ticket: int) -> bool:
	return ticket >= 1 and ticket <= drop_chance_bps(group)


static func quality_for_ticket(group: StringName, ticket: int) -> StringName:
	var weights := _quality_weights(group)
	if weights.is_empty():
		return &""
	return LootRoller.id_for_weight_roll(_QUALITY_IDS.slice(0, weights.size()), weights, ticket)


static func _quality_weights(group: StringName) -> Array[int]:
	match group:
		SMALL:
			return [30]
		MEDIUM, LARGE:
			return [30, 15]
		BOSS:
			return [30, 20, 5]
		ELITE:
			return [30, 30]
	return []


static func _validate_template(template: V101ItemTemplate, id: StringName, family: StringName,
		diag: ValidationResult, tier: int) -> bool:
	var frontier := tier > 1
	var expected_rank := V101TierTwoEquipmentContent.floor_rank(tier)
	var expected_class: StringName = V101ItemTemplate.FAMILY_CLASSES[family] if frontier else &"base"
	if (template.template_id != id or template.roll_schema_version != V101ItemTemplate.ROLL_SCHEMA_V2
			or template.slot_id != &"weapon" or template.weapon_family_id != family
			or template.tier != tier
			or template.min_class_rank != expected_rank
			or (template.min_character_level != V101TierTwoEquipmentContent.floor_level(tier)
				if frontier else template.min_character_level > 30)
			or not template.class_eligibility.has(expected_class)
			or template.allowed_quality_ids.size() != _QUALITY_IDS.size()
			or template.main_roll_rules.size() + template.affix_rules.size() > _MAX_RULES_PER_TEMPLATE):
		_problem(diag, String(id), "Distinct schema-2 weapon, roll bounds, and complete quality coverage required.")
		return false
	for q: StringName in _QUALITY_IDS:
		if not template.allowed_quality_ids.has(q):
			_problem(diag, String(id), "All reachable qualities need explicit rules.")
			return false
	diag.merge(template.validate())
	return diag.is_valid()


static func _validate_wearable(template: V101ItemTemplate, id: StringName, slot: StringName,
		diag: ValidationResult, tier: int) -> bool:
	var frontier := tier > 1
	var classes := V101ItemTemplate.CLASSES.duplicate()
	if frontier:
		classes.erase(&"base")
	if (template.template_id != id or template.roll_schema_version != V101ItemTemplate.ROLL_SCHEMA_V2
			or template.category != &"equipment" or template.slot_id != slot
			or template.weapon_family_id != &""
			or template.tier != tier
			or template.min_class_rank != V101TierTwoEquipmentContent.floor_rank(tier)
			or template.min_character_level != V101TierTwoEquipmentContent.floor_level(tier)
			or template.class_eligibility.size() != classes.size()
			or template.allowed_quality_ids.size() != _QUALITY_IDS.size()
			or template.main_roll_rules.size() + template.affix_rules.size() > _MAX_RULES_PER_TEMPLATE):
		_problem(diag, String(id), "Shared schema-2 wearable with the expected tier eligibility required.")
		return false
	for class_id: StringName in classes:
		if not template.class_eligibility.has(class_id):
			_problem(diag, String(id), "Wearables are shared by every class.")
			return false
	for q: StringName in _QUALITY_IDS:
		if not template.allowed_quality_ids.has(q):
			_problem(diag, String(id), "All reachable qualities need explicit rules.")
			return false
	diag.merge(template.validate())
	return diag.is_valid()


static func _value_for_rule(prefix: String, lane: String, rule: ItemRollRule) -> ItemRolledValue:
	# Draw the inclusive offset, not the signed stat value, to keep -1 an
	# unambiguous RNG failure without excluding authored negative contributions.
	var offset := _uniform(prefix, lane, 0, rule.maximum - rule.minimum)
	return null if offset < 0 else ItemRolledValue.create(
		rule.affix_id, rule.stat_id, rule.kind, rule.minimum + offset)


static func _uniform(prefix: String, lane: String, lower: int, upper: int) -> int:
	var width := upper - lower + 1
	if width < 1 or width > _MAX_POOL_WEIGHT:
		return -1
	if width == 1:
		return lower
	# Low 53 bits of the first eight SHA-256 bytes (little-endian). Reject
	# incomplete modulo buckets to preserve exact integer ticket odds.
	var cutoff := _DRAW_DOMAIN - _DRAW_DOMAIN % width
	for retry: int in _DRAW_RETRIES:
		var digest := ("%s|%s|%d" % [prefix, lane, retry]).sha256_buffer()
		var sample := digest.decode_u64(0) & (_DRAW_DOMAIN - 1)
		if sample < cutoff:
			return lower + sample % width
	return -1


static func _problem(diag: ValidationResult, path: String, message: String) -> void:
	diag.add(CODE_POLICY, "w2_equipment_rewards", path, message)
