extends GutTest
## Isolated content receipt: no composer, save, runtime default or input wiring.

const LEVEL: int = 20
const FAMILIES: Array[StringName] = [&"sword", &"wand", &"slingshot", &"gloves", &"dagger"]
const SOURCES: Array[StringName] = [
	&"w1_sword_passive", &"w1_wand_passive", &"w2_slingshot_passive",
	&"w2_gloves_passive", &"w2_dagger_passive",
]


func _allocation(strength: int = 0, agility: int = 0, vitality: int = 0, intellect: int = 0) -> AttributeAllocation:
	var diag := ValidationResult.new()
	var earned := AttributeAllocation.earned_for(LEVEL, AttributeAllocation.BASE)
	var ledger := AttributeAllocation.restore(LEVEL, AttributeAllocation.BASE, earned, {
		AttributeAllocation.STR: strength,
		AttributeAllocation.AGI: agility,
		AttributeAllocation.VIT: vitality,
		AttributeAllocation.INT: intellect,
	}, earned - strength - agility - vitality - intellect, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(ledger)
	return ledger


func _values(snapshot: EffectivePrimarySnapshot) -> Array[int]:
	var values: Array[int] = []
	for attribute: StringName in AttributeAllocation.IDS:
		values.append(snapshot.value_q(attribute))
	return values


func _rows(rows: Array[TypedStatContribution]) -> Array:
	return rows.map(func(row: TypedStatContribution) -> Array:
		return [row.source_id, row.stat_id, row.modifier_kind, row.value])


func test_all_five_families_bind_original_source_and_exact_terms() -> void:
	var ledger := _allocation(13, 17, 19, 23)
	var spent_before := ledger.allocations()
	var earned_before := ledger.earned()
	var unspent_before := ledger.unspent()
	var baseline := [130000, 170000, 190000, 230000]
	var expected_primary := [baseline, baseline, baseline,
		[133900, 170000, 199500, 230000], [130000, 178500, 190000, 230000]]
	var expected_combat := [
		[[SOURCES[0], StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 5]],
		[[SOURCES[1], StatRegistry.MAGIC_ATK, StatRegistry.FLAT, 5]],
		[[SOURCES[2], StatRegistry.ATTACK_SPEED, StatRegistry.FLAT, 500]],
		[],
		[],
	]
	for i: int in FAMILIES.size():
		var diag := ValidationResult.new()
		var receipt := V101W2BaseWeaponContent.resolve_equipped_passive(FAMILIES[i], ledger, diag)
		assert_true(diag.is_valid(), diag.summary())
		assert_not_null(receipt)
		if receipt == null:
			continue
		assert_eq(receipt.family_id(), FAMILIES[i])
		assert_eq(receipt.source_id(), SOURCES[i])
		var primary := receipt.primary_snapshot()
		assert_true(primary.validate().is_valid())
		assert_eq(primary.family_id(), FAMILIES[i])
		assert_eq(_values(primary), expected_primary[i])
		assert_eq(_rows(receipt.combat_rows()), expected_combat[i])
	assert_eq(ledger.allocations(), spent_before)
	assert_eq(ledger.earned(), earned_before)
	assert_eq(ledger.unspent(), unspent_before)


func test_known_zero_and_legacy_combat_guard_are_distinct() -> void:
	var zero := _allocation()
	for i: int in FAMILIES.size():
		var diag := ValidationResult.new()
		var receipt := V101W2BaseWeaponContent.resolve_equipped_passive(FAMILIES[i], zero, diag)
		assert_true(diag.is_valid(), diag.summary())
		assert_not_null(receipt)
		if receipt == null:
			continue
		assert_eq(receipt.source_id(), SOURCES[i])
		assert_true(receipt.primary_snapshot().validate().is_valid())
		assert_eq(_values(receipt.primary_snapshot()), [0, 0, 0, 0])
		var previous := V101W2BaseWeaponContent.equipped_passive(FAMILIES[i], diag)
		assert_not_null(previous)
		if previous == null:
			continue
		var old_rows := previous.combat_rows(diag)
		assert_eq(_rows(old_rows), _rows(receipt.combat_rows()))
		assert_eq(diag.has_code(V101W2BaseWeaponContent.CODE_PENDING_PASSIVE), i >= 3)


func test_unknown_missing_and_preinvalid_inputs_do_not_publish_receipt() -> void:
	var zero := _allocation()
	for invalid: StringName in [&"", &"unknown_bow", &"w1_sword_passive", &"Gloves"]:
		var diag := ValidationResult.new()
		assert_null(V101W2BaseWeaponContent.resolve_equipped_passive(invalid, zero, diag))
		assert_true(diag.has_code(ValidationResult.CODE_UNKNOWN_KIND))
	var missing := ValidationResult.new()
	assert_null(V101W2BaseWeaponContent.resolve_equipped_passive(&"sword", null, missing))
	assert_false(missing.is_valid())
	assert_null(V101W2BaseWeaponContent.resolve_equipped_passive(&"gloves", zero, null))
	assert_null(V101W2BaseWeaponContent.resolve_equipped_passive(&"gloves", zero, missing))


func test_mixed_group_bridge_preserves_every_term_and_rejects_other_provenance() -> void:
	var source := SOURCES[3]
	var input_row := TypedStatContribution.create(source, StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 7)
	var primary_row := V101W2BaseWeaponContent.PrimaryPercent.make(AttributeAllocation.STR, 300)
	var diag := ValidationResult.new()
	var group := V101W2BaseWeaponContent.compile_passive_group(source, [input_row],
		[primary_row, V101W2BaseWeaponContent.PrimaryPercent.make(AttributeAllocation.VIT, 500)], diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(group)
	if group == null:
		return
	var zero := _allocation()
	var before := _allocation(13, 0, 19)
	input_row.value = 99
	primary_row.basis_points = 99
	assert_null(group._bind(&"dagger", zero, diag), "Even identical zero effective values do not prove source identity.")
	assert_true(diag.has_code(ValidationResult.CODE_UNKNOWN_KIND))
	diag = ValidationResult.new()
	assert_null(group._bind(&"not_trial", zero, diag))
	assert_false(diag.is_valid())
	diag = ValidationResult.new()
	assert_true(group.combat_rows(diag).is_empty())
	assert_true(diag.has_code(V101W2BaseWeaponContent.CODE_PENDING_PASSIVE), "Legacy mixed access must never omit primary terms.")
	diag = ValidationResult.new()
	var receipt := group._bind(&"gloves", before, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(receipt)
	if receipt == null:
		return
	assert_eq(receipt.family_id(), &"gloves")
	assert_eq(receipt.source_id(), source)
	assert_eq(_values(receipt.primary_snapshot()), [133900, 0, 199500, 0])
	var output := receipt.combat_rows()
	assert_eq(_rows(output), [[source, StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 7]])
	if not output.is_empty():
		output[0].source_id = &"other"
		output[0].value = 100
	output.clear()
	assert_eq(_rows(receipt.combat_rows()), [[source, StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 7]])
	var first_snapshot := receipt.primary_snapshot()
	assert_ne(first_snapshot, receipt.primary_snapshot())
	assert_eq(receipt.primary_snapshot().family_id(), &"gloves")
	var loaded := before.allocations()
	loaded[AttributeAllocation.STR] = 0
	assert_eq(_values(receipt.primary_snapshot()), [133900, 0, 199500, 0])


func test_compiler_rejects_mixed_sources_before_binding_and_public_binder_not_overridden() -> void:
	var source := SOURCES[3]
	var foreign_row := TypedStatContribution.create(SOURCES[4], StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 7)
	var diag := ValidationResult.new()
	assert_null(V101W2BaseWeaponContent.compile_passive_group(source, [foreign_row],
		[V101W2BaseWeaponContent.PrimaryPercent.make(AttributeAllocation.STR, 300)], diag))
	assert_true(diag.has_code(ValidationResult.CODE_UNKNOWN_KIND))
	var foreign_group := V101W2BaseWeaponContent.compile_passive_group(&"fixture_gloves_fake", [], [
		V101W2BaseWeaponContent.PrimaryPercent.make(AttributeAllocation.STR, 300)], ValidationResult.new())
	assert_not_null(foreign_group)
	if foreign_group == null:
		return
	var ledger := _allocation(13)
	diag = ValidationResult.new()
	assert_null(foreign_group._bind(&"gloves", ledger, diag))
	assert_true(diag.has_code(ValidationResult.CODE_UNKNOWN_KIND))
	diag = ValidationResult.new()
	var authored := V101W2BaseWeaponContent.resolve_equipped_passive(&"gloves", ledger, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(authored)
	if authored != null:
		assert_eq(authored.source_id(), source)
		assert_true(authored.combat_rows().is_empty())
		assert_eq(authored.primary_snapshot().value_q(AttributeAllocation.STR), 133900)
