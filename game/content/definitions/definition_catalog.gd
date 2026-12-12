class_name DefinitionCatalog
extends RefCounted
## Validating catalog of authored ActorDefinitions. A candidate set is validated as a whole and
## replaces the accepted set atomically; a failed candidate leaves the previous set untouched.
## Copies use duplicate_deep(DEEP_DUPLICATE_ALL) (Godot 4.5+; verified present in 4.7.2), which also
## copies Resources inside Arrays/Dictionaries and external (pathed) sub-resources.
## Accepted definitions are stored as deep copies, so later edits to the authored Resources
## never change the catalog, and reads return copies, so callers cannot mutate stored data.
## Snapshots are plain values built from explicit inputs; no hidden global state is used.

## Catalog-local diagnostic: a requested definition id is not in the accepted catalog.
const CODE_MISSING_REFERENCE: StringName = &"missing_reference"

var _definitions: Dictionary = {}  # StringName -> ActorDefinition (private deep copies)
var _order: Array[StringName] = []


## Validates the candidate without touching the accepted catalog.
func validate_candidate(candidate: Array[ActorDefinition]) -> ValidationResult:
	var result := ValidationResult.new()
	var seen: Dictionary = {}
	for index: int in candidate.size():
		var definition: ActorDefinition = candidate[index]
		var path: String = "definitions[%d]" % index
		if definition == null:
			result.add(
				ValidationResult.CODE_NULL_VALUE, "catalog", path, "Definition must not be null."
			)
			continue
		for issue: ValidationIssue in definition.validate().issues:
			result.add(issue.code, issue.source_id, path + "." + issue.field_path, issue.message)
		if definition.definition_id != &"":
			if seen.has(definition.definition_id):
				result.add(
					ValidationResult.CODE_DUPLICATE_ID,
					String(definition.definition_id),
					path + ".definition_id",
					"Duplicate definition id."
				)
			seen[definition.definition_id] = true
	return result


## Validates and, only if fully valid, replaces the accepted catalog. Returns the diagnostics.
func try_replace(candidate: Array[ActorDefinition]) -> ValidationResult:
	var result: ValidationResult = validate_candidate(candidate)
	if not result.is_valid():
		return result
	var next_definitions: Dictionary = {}
	var next_order: Array[StringName] = []
	for definition: ActorDefinition in candidate:
		next_definitions[definition.definition_id] = definition.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as ActorDefinition
		next_order.append(definition.definition_id)
	_definitions = next_definitions
	_order = next_order
	return result


func definition_count() -> int:
	return _order.size()


func has_definition(definition_id: StringName) -> bool:
	return _definitions.has(definition_id)


## Accepted ids in candidate order (a copy).
func definition_ids() -> Array[StringName]:
	return _order.duplicate()


## Independent deep copy of an accepted definition, or null if the id is unknown.
func get_definition(definition_id: StringName) -> ActorDefinition:
	if not _definitions.has(definition_id):
		return null
	var stored: ActorDefinition = _definitions[definition_id]
	return stored.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as ActorDefinition


## Builds a new independent snapshot from an accepted definition plus explicit runtime inputs.
## hp is an explicit input (no healing/damage); it must lie within [0, definition max_hp].
## On failure returns null and appends diagnostics to `diagnostics`.
func create_snapshot(
	definition_id: StringName,
	actor: ActorRef,
	character_id: StringName,
	position: Vector2,
	hp: float,
	diagnostics: ValidationResult
) -> ActorSnapshot:
	if not _definitions.has(definition_id):
		diagnostics.add(
			CODE_MISSING_REFERENCE,
			String(definition_id),
			"definition_id",
			"No accepted definition with this id."
		)
		return null
	if actor == null:
		diagnostics.add(
			ValidationResult.CODE_NULL_VALUE,
			String(definition_id),
			"actor",
			"Actor reference must not be null."
		)
		return null
	var stored: ActorDefinition = _definitions[definition_id]
	var snapshot: ActorSnapshot = ActorSnapshot.create(
		actor,
		stored.definition_id,
		character_id,
		position,
		hp,
		stored.max_hp,
		stored.move_speed_units_per_second
	)
	var check: ValidationResult = snapshot.validate()
	if not check.is_valid():
		diagnostics.merge(check)
		return null
	return snapshot
