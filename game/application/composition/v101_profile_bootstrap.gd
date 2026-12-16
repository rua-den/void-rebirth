class_name V101ProfileBootstrap
extends RefCounted
## Stateless initialization seam for the existing application facade's future
## Base roster. No second profile owner, catalog or storage protocol.
## Return the staged snapshot only after a successful first checkpoint.

static func initialize(store: ProfileSaveStore, initial_seed: int) -> SaveLoadResult:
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
	var saved := store.save_snapshot(SaveSnapshot.create(profile))
	if not saved.succeeded():
		rejected.diagnostics.merge(saved.diagnostics)
		return rejected
	loaded.snapshot = SaveSnapshot.create(profile)
	return loaded
