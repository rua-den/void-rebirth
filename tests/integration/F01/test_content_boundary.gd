extends GutTest
## Synthetic fixtures only: numbers are validation examples, not balance or approved targets.
## Pure value tests are named test_value_*; Resource-loading tests are named test_resource_*.


class FixturePart:
	extends Resource
	@export var label: String = "part"
	@export var counter: int = 0


class FixtureNestedDefinition:
	extends ActorDefinition
	@export var tags: Array[String] = []
	@export var table: Dictionary = {}
	@export var part: FixturePart = null


func _def(id: StringName, class_id: StringName = &"", hp: float = 10.0, speed: float = 2.0) -> ActorDefinition:
	var def := ActorDefinition.new()
	def.definition_id = id
	def.class_id = class_id
	def.max_hp = hp
	def.move_speed_units_per_second = speed
	return def


func _list(items: Array) -> Array[ActorDefinition]:
	var out: Array[ActorDefinition] = []
	for item: ActorDefinition in items:
		out.append(item)
	return out


func _accepted_catalog() -> DefinitionCatalog:
	var catalog := DefinitionCatalog.new()
	var result: ValidationResult = catalog.try_replace(
		_list([_def(&"hero", &"warrior"), _def(&"dummy")])
	)
	assert_true(result.is_valid(), result.summary())
	return catalog


# ---- Pure value tests (AC01) ----

func test_value_valid_candidate_accepted() -> void:
	var catalog: DefinitionCatalog = _accepted_catalog()
	assert_eq(catalog.definition_count(), 2)
	assert_true(catalog.has_definition(&"hero"))
	assert_eq(catalog.definition_ids(), [&"hero", &"dummy"] as Array[StringName])


func test_value_duplicate_definition_diagnostic() -> void:
	var catalog := DefinitionCatalog.new()
	var result: ValidationResult = catalog.try_replace(_list([_def(&"a"), _def(&"b"), _def(&"a")]))
	assert_true(result.has_issue(ValidationResult.CODE_DUPLICATE_ID, "definitions[2].definition_id"))
	assert_eq(result.issues[0].source_id, "a")
	assert_eq(catalog.definition_count(), 0)


func test_value_empty_id_and_null_entry_diagnostics() -> void:
	var catalog := DefinitionCatalog.new()
	var result: ValidationResult = catalog.try_replace(_list([_def(&""), null]))
	assert_true(result.has_issue(ValidationResult.CODE_EMPTY_ID, "definitions[0].definition_id"))
	assert_true(result.has_issue(ValidationResult.CODE_NULL_VALUE, "definitions[1]"))


func test_value_unknown_class_reference_diagnostic() -> void:
	var catalog := DefinitionCatalog.new()
	var result: ValidationResult = catalog.try_replace(_list([_def(&"x", &"paladin")]))
	assert_true(result.has_issue(ValidationResult.CODE_UNKNOWN_CLASS, "definitions[0].class_id"))
	assert_eq(result.issues[0].source_id, "x")


func test_value_missing_definition_reference_diagnostic() -> void:
	var catalog: DefinitionCatalog = _accepted_catalog()
	var diagnostics := ValidationResult.new()
	var snapshot: ActorSnapshot = catalog.create_snapshot(
		&"ghost", ActorRef.create(0, 1), &"", Vector2.ZERO, 1.0, diagnostics
	)
	assert_null(snapshot)
	assert_true(diagnostics.has_issue(DefinitionCatalog.CODE_MISSING_REFERENCE, "definition_id"))
	assert_eq(diagnostics.issues[0].source_id, "ghost")
	assert_null(catalog.get_definition(&"ghost"))


func test_value_invalid_field_diagnostics() -> void:
	var catalog := DefinitionCatalog.new()
	var result: ValidationResult = catalog.try_replace(
		_list([
			_def(&"nan_hp", &"", NAN),
			_def(&"zero_hp", &"", 0.0),
			_def(&"inf_speed", &"", 1.0, INF),
			_def(&"neg_speed", &"", 1.0, -0.5),
		])
	)
	assert_true(result.has_issue(ValidationResult.CODE_NOT_FINITE, "definitions[0].max_hp"))
	assert_true(result.has_issue(ValidationResult.CODE_NOT_POSITIVE, "definitions[1].max_hp"))
	assert_true(
		result.has_issue(ValidationResult.CODE_NOT_FINITE, "definitions[2].move_speed_units_per_second")
	)
	assert_true(
		result.has_issue(ValidationResult.CODE_NEGATIVE, "definitions[3].move_speed_units_per_second")
	)
	assert_eq(result.issues.size(), 4)


func test_value_zero_speed_and_empty_class_accepted() -> void:
	var catalog := DefinitionCatalog.new()
	assert_true(catalog.try_replace(_list([_def(&"still", &"", 5.0, 0.0)])).is_valid())


func test_value_failed_candidate_preserves_valid_catalog() -> void:
	var catalog: DefinitionCatalog = _accepted_catalog()
	var bad: ValidationResult = catalog.try_replace(
		_list([_def(&"new_one"), _def(&"broken", &"", -1.0)])
	)
	assert_false(bad.is_valid())
	assert_eq(catalog.definition_count(), 2)
	assert_true(catalog.has_definition(&"hero"))
	assert_false(catalog.has_definition(&"new_one"))
	var good: ValidationResult = catalog.try_replace(_list([_def(&"only")]))
	assert_true(good.is_valid())
	assert_eq(catalog.definition_ids(), [&"only"] as Array[StringName])


# ---- Pure value tests (AC02) ----

func test_value_two_snapshots_are_independent() -> void:
	var catalog: DefinitionCatalog = _accepted_catalog()
	var diag := ValidationResult.new()
	var a: ActorSnapshot = catalog.create_snapshot(
		&"hero", ActorRef.create(0, 1), &"char_a", Vector2(1, 2), 10.0, diag
	)
	var b: ActorSnapshot = catalog.create_snapshot(
		&"hero", ActorRef.create(0, 2), &"char_b", Vector2(1, 2), 10.0, diag
	)
	assert_true(diag.is_valid(), diag.summary())
	a.hp = 3.0
	a.position = Vector2(9, 9)
	assert_eq(b.hp, 10.0)
	assert_eq(b.position, Vector2(1, 2))
	assert_eq(catalog.get_definition(&"hero").max_hp, 10.0)
	assert_eq(a.max_hp, 10.0)


func test_value_snapshot_hp_must_be_within_definition_bounds() -> void:
	var catalog: DefinitionCatalog = _accepted_catalog()
	for hp: float in [-1.0, 10.5, NAN]:
		var diag := ValidationResult.new()
		var snapshot: ActorSnapshot = catalog.create_snapshot(
			&"hero", ActorRef.create(0, 1), &"", Vector2.ZERO, hp, diag
		)
		assert_null(snapshot)
		assert_true(diag.has_code(ValidationResult.CODE_OUT_OF_RANGE) or diag.has_code(ValidationResult.CODE_NOT_FINITE))


func test_value_get_definition_returns_copy() -> void:
	var catalog: DefinitionCatalog = _accepted_catalog()
	var copy: ActorDefinition = catalog.get_definition(&"hero")
	copy.max_hp = 999.0
	copy.definition_id = &"tampered"
	assert_eq(catalog.get_definition(&"hero").max_hp, 10.0)
	assert_true(catalog.has_definition(&"hero"))
	assert_false(catalog.has_definition(&"tampered"))


func test_value_authored_edit_after_accept_does_not_change_catalog() -> void:
	var authored: ActorDefinition = _def(&"edit_me", &"mage", 8.0)
	var catalog := DefinitionCatalog.new()
	assert_true(catalog.try_replace(_list([authored])).is_valid())
	authored.max_hp = 1000.0
	authored.class_id = &"bogus"
	assert_eq(catalog.get_definition(&"edit_me").max_hp, 8.0)
	assert_eq(catalog.get_definition(&"edit_me").class_id, &"mage")


func test_value_nested_array_dictionary_resource_isolation() -> void:
	var authored := FixtureNestedDefinition.new()
	authored.definition_id = &"nested"
	authored.max_hp = 10.0
	authored.tags = ["a"]
	authored.table = {"k": [1, 2]}
	authored.part = FixturePart.new()
	var catalog := DefinitionCatalog.new()
	assert_true(catalog.try_replace(_list([authored])).is_valid())

	# Mutating the authored Resource afterwards does not reach the catalog.
	authored.tags.append("late")
	authored.table["k"].append(3)
	authored.table["new"] = 1
	authored.part.counter = 5
	var stored: FixtureNestedDefinition = catalog.get_definition(&"nested") as FixtureNestedDefinition
	assert_not_null(stored)
	assert_eq(stored.tags, ["a"] as Array[String])
	assert_eq(stored.table, {"k": [1, 2]})
	assert_eq(stored.part.counter, 0)
	assert_ne(stored.part, authored.part)

	# Mutating a returned copy does not reach the catalog or a later copy.
	stored.tags.append("x")
	stored.table["k"].append(99)
	stored.part.counter = 7
	var again: FixtureNestedDefinition = catalog.get_definition(&"nested") as FixtureNestedDefinition
	assert_eq(again.tags, ["a"] as Array[String])
	assert_eq(again.table, {"k": [1, 2]})
	assert_eq(again.part.counter, 0)

	# Snapshots carry only values, so runtime mutation cannot touch the definition.
	var diag := ValidationResult.new()
	var snap: ActorSnapshot = catalog.create_snapshot(
		&"nested", ActorRef.create(0, 1), &"", Vector2.ZERO, 4.0, diag
	)
	assert_not_null(snap)
	snap.hp = 1.0
	snap.max_hp = 2.0
	assert_eq((catalog.get_definition(&"nested") as FixtureNestedDefinition).max_hp, 10.0)


# ---- Pure value tests (AC03) ----

func test_value_same_input_reproduces_same_output() -> void:
	var first: DefinitionCatalog = _accepted_catalog()
	var second: DefinitionCatalog = _accepted_catalog()
	assert_eq(first.definition_ids(), second.definition_ids())
	var d1 := ValidationResult.new()
	var d2 := ValidationResult.new()
	var s1: ActorSnapshot = first.create_snapshot(&"hero", ActorRef.create(1, 4), &"c", Vector2(2, 3), 5.0, d1)
	var s2: ActorSnapshot = second.create_snapshot(&"hero", ActorRef.create(1, 4), &"c", Vector2(2, 3), 5.0, d2)
	assert_true(s1.equals(s2))
	var bad_a: ValidationResult = DefinitionCatalog.new().validate_candidate(_list([_def(&"z", &"nope", -1.0)]))
	var bad_b: ValidationResult = DefinitionCatalog.new().validate_candidate(_list([_def(&"z", &"nope", -1.0)]))
	assert_eq(bad_a.summary(), bad_b.summary())


# ---- Resource-loading tests (file-backed authored Resource) ----

func test_resource_file_backed_definition_loads_and_is_accepted() -> void:
	var loaded: ActorDefinition = load("res://tests/integration/F01/fixtures/valid_definition.tres") as ActorDefinition
	assert_not_null(loaded)
	assert_eq(loaded.definition_id, &"file_fixture")
	var catalog := DefinitionCatalog.new()
	var result: ValidationResult = catalog.try_replace(_list([loaded]))
	assert_true(result.is_valid(), result.summary())
	assert_eq(catalog.get_definition(&"file_fixture").class_id, &"mage")


func test_resource_cached_resource_not_aliased_by_catalog() -> void:
	var loaded: ActorDefinition = load("res://tests/integration/F01/fixtures/valid_definition.tres") as ActorDefinition
	var catalog := DefinitionCatalog.new()
	assert_true(catalog.try_replace(_list([loaded])).is_valid())
	var stored: ActorDefinition = catalog.get_definition(&"file_fixture")
	assert_ne(stored, loaded)
	stored.max_hp = 1.0
	assert_eq(loaded.max_hp, 12.5)
	assert_eq(catalog.get_definition(&"file_fixture").max_hp, 12.5)


# ---- Nested Resource isolation (Array / Dictionary / external pathed sub-resource) ----

const HOLDER_SCRIPT: GDScript = preload("res://tests/integration/F01/fixtures/fixture_holder.gd")
const PART_SCRIPT: GDScript = preload("res://tests/integration/F01/fixtures/fixture_part.gd")


func _new_part(counter: int) -> Resource:
	var part: Resource = PART_SCRIPT.new()
	part.set("counter", counter)
	return part


func _counter(part: Resource) -> int:
	return part.get("counter")


func _accept(holder: ActorDefinition) -> DefinitionCatalog:
	var catalog := DefinitionCatalog.new()
	var result: ValidationResult = catalog.try_replace(_list([holder]))
	assert_true(result.is_valid(), result.summary())
	return catalog


func test_value_resource_in_array_isolated_both_directions() -> void:
	var holder: ActorDefinition = HOLDER_SCRIPT.new()
	holder.definition_id = &"h_array"
	var part: Resource = _new_part(1)
	holder.set("parts", [part] as Array[Resource])
	var catalog: DefinitionCatalog = _accept(holder)
	part.set("counter", 50)  # authored -> catalog
	var copy: ActorDefinition = catalog.get_definition(&"h_array")
	var copy_part: Resource = copy.get("parts")[0]
	assert_ne(copy_part, part)
	assert_eq(_counter(copy_part), 1)
	copy_part.set("counter", 77)  # returned copy -> catalog and later copy
	assert_eq(_counter(catalog.get_definition(&"h_array").get("parts")[0]), 1)


func test_value_resource_in_dictionary_isolated_both_directions() -> void:
	var holder: ActorDefinition = HOLDER_SCRIPT.new()
	holder.definition_id = &"h_dict"
	var part: Resource = _new_part(2)
	holder.set("part_table", {"p": part, "list": [1]})
	var catalog: DefinitionCatalog = _accept(holder)
	part.set("counter", 50)
	holder.get("part_table")["list"].append(2)
	var copy: ActorDefinition = catalog.get_definition(&"h_dict")
	var copy_part: Resource = copy.get("part_table")["p"]
	assert_ne(copy_part, part)
	assert_eq(_counter(copy_part), 2)
	assert_eq(copy.get("part_table")["list"], [1])
	copy_part.set("counter", 77)
	copy.get("part_table")["list"].append(9)
	var later: ActorDefinition = catalog.get_definition(&"h_dict")
	assert_eq(_counter(later.get("part_table")["p"]), 2)
	assert_eq(later.get("part_table")["list"], [1])


func test_resource_external_pathed_subresource_isolated_both_directions() -> void:
	var holder: ActorDefinition = load("res://tests/integration/F01/fixtures/holder_with_external.tres") as ActorDefinition
	assert_not_null(holder)
	var external: Resource = holder.get("external_part")
	assert_not_null(external)
	assert_eq(external.resource_path, "res://tests/integration/F01/fixtures/external_part.tres")
	var catalog: DefinitionCatalog = _accept(holder)
	external.set("counter", 50)  # mutates the cached authored resource
	var copy: ActorDefinition = catalog.get_definition(&"holder_file")
	var copy_part: Resource = copy.get("external_part")
	assert_ne(copy_part, external)
	assert_eq(_counter(copy_part), 4)
	copy_part.set("counter", 77)
	var later: ActorDefinition = catalog.get_definition(&"holder_file")
	assert_eq(_counter(later.get("external_part")), 4)
	assert_ne(later.get("external_part"), copy_part)
	assert_eq(_counter(external), 50)
	external.set("counter", 4)  # restore the cached resource for other tests
