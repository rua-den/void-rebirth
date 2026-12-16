class_name V101ProfileBootstrap
extends RefCounted
## Stateless initialization seam for the existing application facade's future
## Base roster. No second profile owner, catalog or storage protocol.
## Return the staged snapshot only after a successful first checkpoint.

static func initialize(store: ProfileSaveStore, initial_seed: int,
		starter_catalog: Dictionary = {}) -> SaveLoadResult:
	var rejected := SaveLoadResult.new()
	if store == null or store.wire_version() != V101ProfileSaveCodec.SAVE_VERSION:
		rejected.diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "application", "save_version", "V2 initialization requires a v2 store.")
		return rejected
	if initial_seed < 0 or not SaveWireNumbers.is_safe_integer(initial_seed):
		rejected.diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "application", "run_seed", "Expected a nonnegative safe integer seed.")
		return rejected
	var loaded := store.load_snapshot()
	if not loaded.has_profile() or loaded.status != SaveLoadResult.STATUS_NEW_PROFILE:
		return loaded
	var profile := loaded.snapshot.duplicate_data()
	var id := "char_1"
	profile["characters"][id] = V101ProfileSaveCodec.new_character(id, initial_seed)
	profile["next_character_counter"] = 2
	profile["last_character_id"] = id
	if not starter_catalog.is_empty() and not _stage_starters(profile, StringName(id), starter_catalog,
			rejected.diagnostics):
		return rejected
	var saved := store.save_snapshot(SaveSnapshot.create(profile))
	if not saved.succeeded():
		rejected.diagnostics.merge(saved.diagnostics)
		return rejected
	loaded.snapshot = SaveSnapshot.create(profile)
	return loaded


## Optional W1 starting equipment is part of the first atomic Base checkpoint.
## Existing profiles are returned unchanged, even when their inventory is empty.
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
	profile.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	profile["characters"][String(id)].merge(V101ItemWireCodec.encode_location(owner, id), true)
	return diag.is_valid()
