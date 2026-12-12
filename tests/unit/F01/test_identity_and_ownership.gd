extends GutTest
## Synthetic fixtures only: ids below are author-defined labels, not balance or content data.


func _warrior() -> CharacterIdentity:
	return CharacterIdentity.create(&"fixture_char_a", CharacterIdentity.CLASS_WARRIOR)


func _mage() -> CharacterIdentity:
	return CharacterIdentity.create(&"fixture_char_b", CharacterIdentity.CLASS_MAGE)


func test_warrior_and_mage_are_distinct_valid_characters() -> void:
	var warrior: CharacterIdentity = _warrior()
	var mage: CharacterIdentity = _mage()
	assert_true(warrior.validate().is_valid(), "Warrior identity should validate.")
	assert_true(mage.validate().is_valid(), "Mage identity should validate.")
	assert_ne(warrior.character_id, mage.character_id, "Characters are distinct records.")
	assert_ne(warrior.class_id, mage.class_id, "Classes differ.")
	assert_false(warrior.equals(mage), "Warrior and Mage identities are not equal.")
	var roster: Array[CharacterIdentity] = [warrior, mage]
	assert_true(CharacterIdentity.validate_roster(roster).is_valid(), "Roster should validate.")


func test_character_id_is_independent_of_class_id() -> void:
	# A character id may not need to equal or be derived from its class id.
	var same_label: CharacterIdentity = CharacterIdentity.create(&"warrior", &"warrior")
	var other: CharacterIdentity = CharacterIdentity.create(&"fixture_char_c", &"warrior")
	assert_true(same_label.validate().is_valid(), "Validation does not derive one id from the other.")
	assert_eq(other.class_id, CharacterIdentity.CLASS_WARRIOR, "Class reference preserved.")
	assert_ne(other.character_id, other.class_id, "Character id keeps its own value.")


func test_two_characters_of_same_class_remain_independent() -> void:
	var first: CharacterIdentity = _warrior()
	var second: CharacterIdentity = CharacterIdentity.create(&"fixture_char_d", &"warrior")
	var roster: Array[CharacterIdentity] = [first, second]
	assert_true(CharacterIdentity.validate_roster(roster).is_valid(), "Same class is allowed.")
	second.character_id = &"fixture_char_e"
	assert_eq(first.character_id, &"fixture_char_a", "Mutating one record leaves the other intact.")


func test_empty_ids_rejected_with_diagnostic() -> void:
	var result: ValidationResult = CharacterIdentity.create(&"", &"").validate()
	assert_true(result.has_issue(ValidationResult.CODE_EMPTY_ID, "character_id"), "Empty character id.")
	assert_true(result.has_issue(ValidationResult.CODE_EMPTY_ID, "class_id"), "Empty class id.")
	assert_eq(result.issues.size(), 2, "Exactly two issues.")
	assert_eq(result.issues[0].source_id, "", "Source id is the (empty) character id.")
	assert_ne(result.issues[0].message, "", "Diagnostic carries a message.")


func test_unknown_and_case_mismatched_class_rejected() -> void:
	var unknown: ValidationResult = CharacterIdentity.create(&"fixture_char_a", &"rogue").validate()
	assert_true(unknown.has_issue(ValidationResult.CODE_UNKNOWN_CLASS, "class_id"), "Unknown class.")
	assert_eq(unknown.issues[0].source_id, "fixture_char_a", "Source id identifies the character.")
	var cased: ValidationResult = CharacterIdentity.create(&"fixture_char_a", &"Warrior").validate()
	assert_true(cased.has_issue(ValidationResult.CODE_UNKNOWN_CLASS, "class_id"), "Ids are case-sensitive.")


func test_duplicate_character_id_in_roster_rejected() -> void:
	var roster: Array[CharacterIdentity] = [
		_warrior(), CharacterIdentity.create(&"fixture_char_a", CharacterIdentity.CLASS_MAGE)
	]
	var result: ValidationResult = CharacterIdentity.validate_roster(roster)
	assert_true(result.has_issue(ValidationResult.CODE_DUPLICATE_ID, "roster[1].character_id"), "Duplicate.")
	assert_eq(result.issues[0].source_id, "fixture_char_a", "Duplicate names its source id.")


func test_character_ids_are_case_sensitive() -> void:
	var roster: Array[CharacterIdentity] = [
		CharacterIdentity.create(&"Fixture", &"warrior"),
		CharacterIdentity.create(&"fixture", &"mage"),
	]
	assert_true(CharacterIdentity.validate_roster(roster).is_valid(), "Different case is a different id.")


func test_empty_roster_entry_diagnostics_have_indexed_paths() -> void:
	var roster: Array[CharacterIdentity] = [_warrior(), CharacterIdentity.create(&"", &"mage")]
	var result: ValidationResult = CharacterIdentity.validate_roster(roster)
	assert_true(result.has_issue(ValidationResult.CODE_EMPTY_ID, "roster[1].character_id"), "Indexed path.")


func test_same_actor_number_in_different_generations_is_unequal() -> void:
	var first: ActorRef = ActorRef.create(0, 7)
	var later: ActorRef = ActorRef.create(1, 7)
	assert_false(first.equals(later), "Reused number in another generation is another actor.")
	assert_true(first.equals(ActorRef.create(0, 7)), "Same generation and number are equal.")
	assert_false(first.equals(ActorRef.create(0, 8)), "Different number is unequal.")
	assert_false(first.equals(null), "Null is never equal.")


func test_actor_ref_validation_and_none_sentinel() -> void:
	assert_true(ActorRef.create(0, 1).validate("t", "actor").is_valid(), "Generation 0 is valid.")
	var bad: ValidationResult = ActorRef.create(-1, 0).validate("t", "actor")
	assert_true(bad.has_issue(ValidationResult.CODE_NEGATIVE, "actor.generation"), "Negative generation.")
	assert_true(bad.has_issue(ValidationResult.CODE_NOT_POSITIVE, "actor.actor_id"), "Zero actor id.")
	assert_true(ActorRef.none().is_none(), "None sentinel is none.")
	assert_false(ActorRef.none().validate("t", "actor").is_valid(), "Sentinel is not a valid required ref.")
	assert_true(ActorRef.none().validate_optional("t", "target").is_valid(), "Optional accepts sentinel.")
	assert_false(ActorRef.none().equals(ActorRef.create(0, 1)), "Sentinel never equals a valid ref.")
	assert_false(ActorRef.create(2, 0).validate_optional("t", "target").is_valid(), "Half-set ref rejected.")


func test_character_state_stays_separate_between_snapshots() -> void:
	# Test-owned per-character state: snapshots of Warrior and Mage never share storage.
	var warrior_snap: ActorSnapshot = ActorSnapshot.create(
		ActorRef.create(0, 1), &"fixture_def", &"fixture_char_a", Vector2.ZERO, 10.0, 10.0, 1.0
	)
	var mage_snap: ActorSnapshot = ActorSnapshot.create(
		ActorRef.create(0, 2), &"fixture_def", &"fixture_char_b", Vector2.ZERO, 10.0, 10.0, 1.0
	)
	warrior_snap.hp = 3.0
	assert_eq(mage_snap.hp, 10.0, "Mutating one character's state leaves the other untouched.")
	assert_true(warrior_snap.has_character(), "Player fixture has a character reference.")
