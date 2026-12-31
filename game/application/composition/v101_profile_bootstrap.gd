class_name V101ProfileBootstrap
extends RefCounted
## Stateless initialization seam for the existing application facade's future
## Base roster. No second profile owner, catalog or storage protocol.
## Return the staged snapshot only after a successful first checkpoint.

static func initialize(store: ProfileSaveStore, initial_seed: int,
		starter_catalog: Dictionary = {}, w2_playtest: V101W2PlaytestPolicy = null) -> SaveLoadResult:
	var rejected := SaveLoadResult.new()
	if store == null or store.wire_version() != V101ProfileSaveCodec.SAVE_VERSION:
		rejected.diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "application", "save_version", "V2 initialization requires a v2 store.")
		return rejected
	var reserved_playtest := store.save_directory in [V101W2PlaytestPolicy.SAVE_DIRECTORY,
		V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY]
	if (w2_playtest == null and reserved_playtest) or (w2_playtest != null
			and store.save_directory != w2_playtest.save_directory()):
		rejected.diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "application", "playtest_namespace",
			"A W2 playtest policy and its exclusive save namespace must be bound together.")
		return rejected
	if initial_seed < 0 or not SaveWireNumbers.is_safe_integer(initial_seed):
		rejected.diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "application", "run_seed", "Expected a nonnegative safe integer seed.")
		return rejected
	var loaded := store.load_snapshot()
	if not loaded.has_profile() or loaded.status != SaveLoadResult.STATUS_NEW_PROFILE:
		return loaded
	var profile := loaded.snapshot.duplicate_data()
	if not stage_base_character(profile, initial_seed, starter_catalog, w2_playtest, rejected.diagnostics):
		return rejected
	var saved := store.save_snapshot(SaveSnapshot.create(profile))
	if not saved.succeeded():
		rejected.diagnostics.merge(saved.diagnostics)
		return rejected
	loaded.snapshot = SaveSnapshot.create(profile)
	return loaded


## The one Base construction: the next counter ID, its starting equipment and the selection,
## staged on the caller's detached profile. The caller publishes only after its durable write.
static func stage_base_character(profile: Dictionary, run_seed: int, starter_catalog: Dictionary,
		w2_playtest: V101W2PlaytestPolicy, diag: ValidationResult) -> bool:
	var counter := int(profile["next_character_counter"])
	var id := "char_%d" % counter
	if not SaveWireNumbers.is_safe_integer(counter + 1) or profile["characters"].has(id):
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "application", "next_character_counter",
			"No unused character ID is available.")
		return false
	profile["characters"][id] = V101ProfileSaveCodec.new_character(id, run_seed)
	profile["next_character_counter"] = counter + 1
	profile["last_character_id"] = id
	if w2_playtest != null:
		return _stage_w2_starters(profile, StringName(id), w2_playtest, diag)
	return starter_catalog.is_empty() or _stage_starters(profile, StringName(id), starter_catalog, diag)


## Optional W1 starting equipment is part of the same atomic Base checkpoint.
## Existing characters are returned unchanged, even when their inventory is empty.
static func _stage_starters(profile: Dictionary, id: StringName, catalog: Dictionary,
		diag: ValidationResult) -> bool:
	var owner := V101ItemWireCodec.decode(profile, catalog, diag)
	if owner == null:
		return false
	for family: StringName in V101W1BattleContent.FAMILIES:
		owner = owner.stage_admit(id, V101W1BattleContent.starter_id(family), &"bronze",
			V101W1BattleContent.starter_main_rolls(family),
			V101W1BattleContent.starter_affix_rolls(), diag)
		if owner == null:
			return false
	return _encode_starters(profile, id, owner, diag)


static func _stage_w2_starters(profile: Dictionary, id: StringName, policy: V101W2PlaytestPolicy,
		diag: ValidationResult) -> bool:
	var catalog := policy.catalog(diag)
	if not diag.is_valid():
		return false
	var owner := V101ItemWireCodec.decode(profile, catalog, diag)
	if owner == null:
		return false
	# The first character ever keeps the stricter brand-new-graph rule.
	var staged := policy.stage_new_starters(owner, id, diag) if id == &"char_1" \
			else policy.stage_character_starters(owner, id, diag)
	return staged != null and _encode_starters(profile, id, staged, diag)


static func _encode_starters(profile: Dictionary, id: StringName, owner: V101ProfileItems,
		diag: ValidationResult) -> bool:
	profile.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	profile["characters"][String(id)].merge(V101ItemWireCodec.encode_location(owner, id), true)
	V101ProfileSaveCodec.Codex.recover(profile.characters[String(id)], owner)
	return diag.is_valid()
