class_name V101ProfileSaveCodec
extends RefCounted
## C11 closed envelope. Ownership/roll validation delegates to
## V101ItemWireCodec, loop/collection blocks to V101LoopSaveBlocks. No repairs, file
## I/O, gameplay mutation or derived stats. Decode upgrades v2, v4, v5 through v8 in memory
## without writing a file. Only v9 is validated for writing.

const Codex = preload("res://game/application/composition/v101_codex.gd")
const TacticsRules = preload("res://game/controllers/idle/tactics_rules.gd")
const Offline = preload("res://game/application/composition/v101_offline.gd")
const Rift = preload("res://game/application/composition/v101_rift.gd")
## V101-D101: v9 admits Rank II/III, Levels to 200 and Tiers IV/V. No new character field.
const SAVE_VERSION: int = 9
const OFFLINE_VERSION: int = 8
const ECONOMY_VERSION: int = 7
const FRONTIER_VERSION: int = 6
const KNOWLEDGE_VERSION: int = 5
const LOOP_SAVE_VERSION: int = 4
## The older pre-loop version. v3 was never shipped.
const PREVIOUS_SAVE_VERSION: int = 2
const LOOP_SCHEMA: String = "loop_v1"
const CODE_LOOP_SCHEMA: StringName = &"v101_loop_schema_incompatible"
const PROGRESSION_UNITS: String = "points_x100"
const CODE_PROGRESSION_UNITS: StringName = &"v101_progression_units_incompatible"
const FIRST_LOOT_POLICY: String = "w1_first_valid_pick_v1"
const CODE_FIRST_LOOT_POLICY: StringName = &"v101_first_loot_policy_incompatible"
const FIRST_LOOT_ELIGIBLE: String = "eligible"
const FIRST_LOOT_CONSUMED: String = "consumed"
const FIRST_LOOT_LEGACY_UNKNOWN: String = "legacy_unknown"
const WALLET_SCHEMA: String = "gold_cogs_u53_v1"
const CODE_WALLET_WIRE: StringName = &"v101_wallet_wire_incompatible"
const WALLET_FIELDS: Array[String] = ["gold", "cogs"]

enum KeyScope { OTHER, ROOT, SETTINGS, CHARACTERS, CHARACTER, WALLET, LEARNED_SKILLS, ECONOMY }
const ROOT_FIELDS: Array[String] = ["save_version", "profile_id", "next_character_counter",
	"next_item_counter", "last_character_id", "characters", "item_instances", "shared_stash", "settings"]
const CHARACTER_FIELDS: Array[String] = ["character_id", "class_id", "rank_id", "level", "exp",
	"exp_reserve", "earned_attribute_points", "attribute_allocations", "unspent_attribute_points",
	"skill_points", "learned_skills", "skill_loadout", "mastery_by_family", "world_progress",
	"inventory", "equipment", "tactical_rules", "attempt_counter", "run_seed", "reward_claim_ids"]
const V4_CHARACTER_FIELDS: Array[String] = ["loop", "collection"]
const CAPSTONE_FIELD: String = "known_capstones"
const SKILL_BOOK_AREA_ID: String = "area_06"


static func new_profile() -> Dictionary:
	return {"save_version": SAVE_VERSION, "offline_clock": Offline.initial_clock(), "profile_id": "profile_local",
		"next_character_counter": 1, "next_item_counter": 1, "last_character_id": "",
		"characters": {}, "item_instances": {}, "shared_stash": [],
		"settings": {"progression_units": PROGRESSION_UNITS,
			"first_loot_policy": FIRST_LOOT_POLICY, "wallet_schema": WALLET_SCHEMA,
			"loop_schema": LOOP_SCHEMA}}


## Initial value only: application owner allocates the ID and chooses the seed.
static func new_character(id: String, seed: int) -> Dictionary:
	return {"character_id": id, "class_id": "base", "rank_id": "base", "level": 1,
		"exp": 0, "exp_reserve": 0, "earned_attribute_points": 0,
		"attribute_allocations": {"str": 0, "agi": 0, "vit": 0, "int": 0},
		"unspent_attribute_points": 0, "skill_points": 0, "learned_skills": {}, CAPSTONE_FIELD: [],
		"skill_loadout": [], "mastery_by_family": {},
		"world_progress": WorldProgressionState.initial_wire(),
		"inventory": [], "equipment": {},
		"tactical_rules": {"preference": "balanced", "custom_rules": []},
		"attempt_counter": 0, "run_seed": seed, "reward_claim_ids": [],
		"first_loot_state": FIRST_LOOT_ELIGIBLE, "wallet": _zero_wallet(),
		"offline": Offline.initial(), "rift": Rift.initial(), "economy": Codex.initial(), "loop": V101LoopSaveBlocks.default_loop(), "collection": V101LoopSaveBlocks.default_collection()}


## Trusted authored projection: skill ID -> {class_id:String, active:bool}.
## The default empty projection rejects every learned skill; the playtest store binds the
## authored one. Gates, costs, points and slots follow the authored trees either way.
## `check_items` false skips the item-graph decode for a caller that decodes the same candidate
## itself before publishing (the in-step reward transaction); every other caller keeps the default.
static func validate(profile: Dictionary, catalog: Dictionary,
		skill_catalog: Dictionary = {}, check_items: bool = true) -> ValidationResult:
	var diag := ValidationResult.new()
	var normalized: Dictionary = SaveWireNumbers.normalize(profile)
	_validate_envelope(normalized, skill_catalog, diag, SAVE_VERSION, catalog)
	if diag.is_valid() and check_items:
		V101ItemWireCodec.decode(normalized, catalog, diag)
	return diag


static func decode(json_text: String, catalog: Dictionary,
		skill_catalog: Dictionary = {}) -> Dictionary:
	var diag := ValidationResult.new()
	var parser := JSON.new()
	if parser.parse(json_text) != OK or not parser.data is Dictionary:
		_problem(diag, "$", "Expected a valid JSON profile object.")
		return {"data": {}, "diagnostics": diag}
	var normalized: Dictionary = SaveWireNumbers.normalize(parser.data)
	var version: Variant = normalized.get("save_version")
	var duplicate := _duplicate_protected_key(json_text, version in [KNOWLEDGE_VERSION, FRONTIER_VERSION, ECONOMY_VERSION, OFFLINE_VERSION, SAVE_VERSION])
	if duplicate.has("wallet"):
		_wallet_problem(diag, "wallet." + duplicate["wallet"], "Repeated wallet key; the original save is preserved.")
		return {"data": {}, "diagnostics": diag}
	if duplicate.has("protected"):
		_problem(diag, duplicate["protected"], "Repeated protected key; the original save is preserved.")
		return {"data": {}, "diagnostics": diag}
	if not _nonnegative(version) or int(version) not in [PREVIOUS_SAVE_VERSION, LOOP_SAVE_VERSION, KNOWLEDGE_VERSION, FRONTIER_VERSION, ECONOMY_VERSION, OFFLINE_VERSION, SAVE_VERSION]:
		_problem(diag, "save_version", "Unsupported profile version.")
		return {"data": {}, "diagnostics": diag}
	var previous := int(version) == PREVIOUS_SAVE_VERSION
	_validate_envelope(normalized, skill_catalog, diag, int(version), catalog)
	var items: V101ProfileItems
	if diag.is_valid():
		items = V101ItemWireCodec.decode(normalized, catalog, diag)
	if diag.is_valid() and items != null and not normalized["settings"].has("first_loot_policy"):
		if normalized["settings"].is_empty():
			_upgrade_known_whole_units(normalized, diag)
		if diag.is_valid():
			_upgrade_known_first_loot(normalized)
	if diag.is_valid() and items != null and not normalized["settings"].has("wallet_schema"):
		# All existing envelope, ownership and historical progression gates passed.
		# Only the detached read result changes; the caller does not checkpoint on load.
		for row: Dictionary in normalized["characters"].values():
			row["wallet"] = _zero_wallet()
		normalized["settings"]["wallet_schema"] = WALLET_SCHEMA
	if diag.is_valid() and items != null:
		if previous:
			_upgrade_to_v4(normalized, diag)
		else:
			_expand_v4_area_rows(normalized)
		if diag.is_valid() and int(version) < KNOWLEDGE_VERSION:
			_upgrade_to_v5(normalized)
		if diag.is_valid():
			if int(version) < ECONOMY_VERSION:
				normalized.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
				for row: Dictionary in normalized.characters.values():
					row["economy"] = Codex.initial()
					Codex.recover(row, items)
			if int(version) < OFFLINE_VERSION:
				normalized["offline_clock"] = Offline.initial_clock()
				for row: Dictionary in normalized.characters.values():
					row["offline"] = Offline.initial()
					row["rift"] = Rift.initial()
			normalized["save_version"] = SAVE_VERSION
	var accepted := diag.is_valid() and items != null
	return {"data": normalized if accepted else {}, "diagnostics": diag, "items": items if accepted else null}


## EXT-60: the fully validated v2 graph gains documented defaults. Items, rolls,
## progression and wallet are untouched; nothing is drawn or paid retroactively.
static func _upgrade_to_v4(p: Dictionary, diag: ValidationResult) -> void:
	var catalog := WorldProgressionState.durable_catalog()
	for row: Dictionary in p["characters"].values():
		var state := WorldProgressionState.from_legacy_snapshot(row["world_progress"], catalog)
		if state == null:
			_problem(diag, "world_progress", "Saved world cannot be mapped to the area records.")
			return
		row["world_progress"] = state.wire_snapshot(catalog)
		# LOOP_SYSTEMS 1.8: last_area defaults to the highest unlocked area.
		row["loop"] = V101LoopSaveBlocks.default_loop(row["world_progress"]["area_unlocks"].back())
		row["collection"] = V101LoopSaveBlocks.reached_collection(int(row["level"]),
			row["world_progress"]["foundation_complete"])
	p["save_version"] = LOOP_SAVE_VERSION
	p["settings"]["loop_schema"] = LOOP_SCHEMA


## Earlier versions could not learn capstones. Prior Gearwright clears already
## carry the durable proof used to derive their first book credit.
static func _upgrade_to_v5(p: Dictionary) -> void:
	for row: Dictionary in p["characters"].values():
		row[CAPSTONE_FIELD] = []
	p["save_version"] = KNOWLEDGE_VERSION


## Validation has accepted the old v4 area shape. Materialize the locked row only in
## the detached decoded result, so the next regular checkpoint can write the current shape.
static func _expand_v4_area_rows(p: Dictionary) -> void:
	var catalog := WorldProgressionState.durable_catalog()
	for row: Dictionary in p["characters"].values():
		var world: Dictionary = row["world_progress"]
		if world["areas"].size() != AreaCatalog.populated_area_count():
			row["world_progress"] = WorldProgressionState.from_wire_snapshot(world, catalog).wire_snapshot(catalog)


static func _validate_envelope(p: Dictionary, skills: Dictionary,
		diag: ValidationResult, version: int, catalog: Dictionary) -> void:
	var allow_known_legacy := version == PREVIOUS_SAVE_VERSION
	var required := ROOT_FIELDS.duplicate()
	if version >= OFFLINE_VERSION:
		required.append("offline_clock")
		if not Offline.valid_clock(p.get("offline_clock")):
			_problem(diag, "offline_clock", "Invalid clock or settlement receipt.")
			return
	if not _exact_keys(p, required) or not _nonnegative(p.get("save_version")) \
			or int(p["save_version"]) != version or not _valid_id(p.get("profile_id")):
		_problem(diag, "$", "Invalid closed root, version or profile identity.")
		return
	for field: String in ["next_character_counter", "next_item_counter"]:
		if not _nonnegative(p.get(field)) or int(p[field]) < 1:
			_problem(diag, field, "Positive safe counter required.")
			return
	var settings: Variant = p.get("settings")
	var shared: Variant = settings
	if not allow_known_legacy and settings is Dictionary:
		shared = settings.duplicate()
		shared.erase("loop_schema")
	if not _validate_settings(shared, allow_known_legacy, diag):
		return
	if not allow_known_legacy and (not settings.get("loop_schema") is String
			or settings["loop_schema"] != LOOP_SCHEMA):
		diag.add(CODE_LOOP_SCHEMA, "v101_profile", "settings.loop_schema", "Unsupported loop schema.")
		return
	var has_first_loot: bool = settings.has("first_loot_policy")
	var has_wallet: bool = settings.has("wallet_schema")
	if not p.get("characters") is Dictionary or not p.get("last_character_id") is String:
		_problem(diag, "$", "Invalid character map or selection.")
		return
	var chars: Dictionary = p["characters"]
	if version >= OFFLINE_VERSION and p.offline_clock.recipient != "" and not chars.has(p.offline_clock.recipient):
		_problem(diag, "offline_clock", "Unknown settlement recipient.")
		return
	var last: String = p["last_character_id"]
	if last != "" and not chars.has(last):
		_problem(diag, "last_character_id", "Selected character does not exist.")
		return
	for id: Variant in chars:
		if not id is String or not _counter_id(id, int(p["next_character_counter"])) \
				or not chars[id] is Dictionary:
			_problem(diag, "characters", "Invalid character identity or counter.")
			return
		if version >= ECONOMY_VERSION and not Codex.valid(chars[id].get("economy"), catalog):
			_problem(diag, id + ".economy", "Invalid economy history.")
			return
		_validate_character(id, chars[id], skills, diag, has_first_loot, has_wallet, version)
		if not diag.is_valid():
			return
		if version >= OFFLINE_VERSION and (not Offline.valid(chars[id].offline, chars[id].world_progress)
				or not Rift.valid_row(chars[id], catalog)):
			_problem(diag, id + ".repeat", "Invalid Farm or Rift history.")
			return


static func _validate_settings(settings: Variant, allow_known_legacy: bool, diag: ValidationResult) -> bool:
	if not settings is Dictionary:
		_units_problem(diag, "settings.progression_units", "Expected the supported V2 points_x100 denomination.")
		return false
	if settings.is_empty() and allow_known_legacy:
		return true
	if not settings.get("progression_units") is String or settings["progression_units"] != PROGRESSION_UNITS:
		_units_problem(diag, "settings.progression_units", "Expected the supported V2 points_x100 denomination.")
		return false
	var has_wallet: bool = settings.has("wallet_schema")
	if has_wallet and (not settings["wallet_schema"] is String or settings["wallet_schema"] != WALLET_SCHEMA):
		_wallet_problem(diag, "settings.wallet_schema", "Unsupported per-character wallet schema.")
		return false
	if allow_known_legacy and _exact_keys(settings, ["progression_units"]):
		return true
	var expected := ["progression_units", "first_loot_policy"]
	if has_wallet:
		expected.append("wallet_schema")
	if (not _exact_keys(settings, expected)
			or not settings["first_loot_policy"] is String or settings["first_loot_policy"] != FIRST_LOOT_POLICY):
		_loot_policy_problem(diag, "settings.first_loot_policy", "Expected the supported versioned first-loot policy.")
		return false
	if not has_wallet and not allow_known_legacy:
		_wallet_problem(diag, "settings.wallet_schema", "Canonical writes require the supported wallet schema.")
		return false
	return true


## Old experimental attempts could have cleared their receipts. Only a zero
## high-water proves combat never started; do not infer prior eligibility from
## inventory, gear, receipts or progression.
static func _upgrade_known_first_loot(p: Dictionary) -> void:
	for row: Dictionary in p["characters"].values():
		row["first_loot_state"] = FIRST_LOOT_ELIGIBLE if int(row["attempt_counter"]) == 0 else FIRST_LOOT_LEGACY_UNKNOWN
	p["settings"]["first_loot_policy"] = FIRST_LOOT_POLICY


static func valid_first_loot_state(value: Variant) -> bool:
	return value is String and value in [FIRST_LOOT_ELIGIBLE, FIRST_LOOT_CONSUMED, FIRST_LOOT_LEGACY_UNKNOWN]


static func _loot_policy_problem(diag: ValidationResult, path: String, message: String) -> void:
	diag.add(CODE_FIRST_LOOT_POLICY, "v101_profile", path, message)


## The only unmarked V2 shape had empty settings and whole points. It is
## fully validated before converting this detached JSON graph. Canonical
## snapshots never re-enter the conversion; a failed field rejects the graph.
static func _upgrade_known_whole_units(p: Dictionary, diag: ValidationResult) -> void:
	for id: String in p["characters"]:
		var row: Dictionary = p["characters"][id]
		for field: String in ["exp", "exp_reserve"]:
			if not _scale_whole_field(row, field, id + "." + field, diag):
				return
		var mastery: Dictionary = row["mastery_by_family"]
		for family: String in mastery:
			if not _scale_whole_field(mastery, family, id + ".mastery_by_family." + family, diag):
				return
	p["settings"] = {"progression_units": PROGRESSION_UNITS}


@warning_ignore("integer_division")
static func _scale_whole_field(values: Dictionary, key: String, path: String, diag: ValidationResult) -> bool:
	var units := ProgressionRecord.POINTS_X100_SCALE
	var whole: int = values[key]
	if whole > SaveWireNumbers.MAX_SAFE_INTEGER / units:
		_units_problem(diag, path, "Legacy whole progression is too large for exact points_x100 conversion.")
		return false
	values[key] = whole * units
	return true


static func _units_problem(diag: ValidationResult, path: String, message: String) -> void:
	diag.add(CODE_PROGRESSION_UNITS, "v101_profile", path, message)


static func _zero_wallet() -> Dictionary:
	return {"gold": "0", "cogs": "0"}


static func _wallet_problem(diag: ValidationResult, path: String, message: String) -> void:
	diag.add(CODE_WALLET_WIRE, "v101_profile", path, message)


## Godot verifies the JSON grammar above, but its Dictionary discards earlier
## duplicate keys. Check wallet, skill and economy paths, including ancestors
## that could otherwise replace the entire character record or collection.
static func _duplicate_protected_key(raw: String, check_skills: bool) -> Dictionary:
	var scopes: Array[int] = []
	var keys: Array[Dictionary] = []
	var child_scope := KeyScope.OTHER
	var wallet_seen := false
	var wallet_duplicate := ""
	var protected_duplicate := ""
	var at := 0
	while at < raw.length():
		match raw.unicode_at(at):
			34: # Quoted text; only a token followed by a colon can be a key.
				var start := at
				at = _json_quote_end(raw, at)
				if scopes.is_empty() or scopes.back() == KeyScope.OTHER:
					continue
				var next := at
				while next < raw.length() and _json_space(raw.unicode_at(next)):
					next += 1
				if next >= raw.length() or raw.unicode_at(next) != 58:
					continue
				var key: String = JSON.parse_string(raw.substr(start, at - start))
				child_scope = KeyScope.OTHER
				var wallet_key := true
				var protected_key := false
				match scopes.back():
					KeyScope.ROOT:
						wallet_key = key == "settings" or key == "characters"
						protected_key = check_skills and key in ["characters", "save_version", "item_instances"]
						if key == "item_instances":
							protected_key = true
							child_scope = KeyScope.ECONOMY
						elif wallet_key:
							child_scope = KeyScope.SETTINGS if key == "settings" else KeyScope.CHARACTERS
					KeyScope.SETTINGS:
						wallet_key = key == "wallet_schema"
						wallet_seen = wallet_seen or wallet_key
					KeyScope.CHARACTERS:
						child_scope = KeyScope.CHARACTER
						protected_key = check_skills
					KeyScope.CHARACTER:
						wallet_key = key == "wallet"
						protected_key = check_skills and key in [CAPSTONE_FIELD, "learned_skills"]
						if wallet_key:
							child_scope = KeyScope.WALLET
							wallet_seen = true
						elif key in ["economy", "tactical_rules"]:
							protected_key = true
							child_scope = KeyScope.ECONOMY
						elif protected_key and key == "learned_skills":
							child_scope = KeyScope.LEARNED_SKILLS
					KeyScope.ECONOMY:
						wallet_key = false
						protected_key = true
						child_scope = KeyScope.ECONOMY
					KeyScope.LEARNED_SKILLS:
						wallet_key = false
						protected_key = true
				if wallet_key or protected_key:
					var members := keys.back() as Dictionary
					if members.has(key):
						if wallet_key and wallet_duplicate.is_empty():
							wallet_duplicate = key
						if protected_key and protected_duplicate.is_empty():
							protected_duplicate = key
					members[key] = true
			123, 91: # Object or array; only object members have a wallet path.
				if not scopes.is_empty() and scopes.back() == KeyScope.ECONOMY:
					scopes.append(KeyScope.ECONOMY)
				elif raw.unicode_at(at) == 91:
					scopes.append(KeyScope.OTHER)
				else:
					scopes.append(KeyScope.ROOT if scopes.is_empty() else child_scope)
				keys.append({})
				child_scope = KeyScope.OTHER
				at += 1
			125, 93:
				scopes.pop_back()
				keys.pop_back()
				child_scope = KeyScope.OTHER
				at += 1
			_:
				at += 1
		if wallet_seen and not wallet_duplicate.is_empty():
			return {"wallet": wallet_duplicate}
	return {"protected": protected_duplicate} if not protected_duplicate.is_empty() else {}


static func _json_quote_end(raw: String, start: int) -> int:
	var at := start + 1
	while at < raw.length():
		match raw.unicode_at(at):
			34: return at + 1
			92: at += 2 # The escaped character never terminates its token.
			_: at += 1
	return at


static func _json_space(code: int) -> bool:
	return code == 32 or code == 9 or code == 10 or code == 13


## JSON parses raw numbers as floating-point values. Check the entire decimal
## lexeme before conversion, so fractional or overflowing data never rounds in.
static func _valid_wallet_balance(value: Variant) -> bool:
	if not value is String:
		return false
	var digits: String = value
	var upper := str(SaveWireNumbers.MAX_SAFE_INTEGER)
	if digits.is_empty() or digits.length() > upper.length() or (digits.length() > 1 and digits.begins_with("0")):
		return false
	for index: int in digits.length():
		var code := digits.unicode_at(index)
		if code < 48 or code > 57:
			return false
	return digits.length() < upper.length() or digits <= upper


static func _validate_character(id: String, r: Dictionary, skills: Dictionary,
		diag: ValidationResult, has_first_loot: bool, has_wallet: bool, version: int) -> void:
	if r.has("first_loot_state") != has_first_loot or (has_first_loot and not valid_first_loot_state(r["first_loot_state"])):
		_loot_policy_problem(diag, id + ".first_loot_state", "Character first-loot state must match the profile policy.")
		return
	if r.has("wallet") != has_wallet:
		_wallet_problem(diag, id + ".wallet", "Wallet presence must match the profile wallet schema.")
		return
	if has_wallet:
		var wallet: Variant = r["wallet"]
		if not wallet is Dictionary or not _exact_keys(wallet, WALLET_FIELDS):
			_wallet_problem(diag, id + ".wallet", "Expected exactly gold and cogs.")
			return
		for field: String in WALLET_FIELDS:
			if not _valid_wallet_balance(wallet[field]):
				_wallet_problem(diag, id + ".wallet." + field, "Expected a bounded canonical nonnegative decimal integer.")
				return
	var fields: Array[String] = CHARACTER_FIELDS.duplicate()
	if version >= LOOP_SAVE_VERSION:
		fields.append_array(V4_CHARACTER_FIELDS)
	if version >= KNOWLEDGE_VERSION:
		fields.append(CAPSTONE_FIELD)
	if version >= ECONOMY_VERSION:
		fields.append("economy")
	if version >= OFFLINE_VERSION:
		fields.append("offline")
		fields.append("rift")
	var expected_size := fields.size() + int(has_first_loot) + int(has_wallet)
	if (r.size() != expected_size or not fields.all(func(field: String) -> bool: return r.has(field))
			or not r.get("character_id") is String or r["character_id"] != id
			or not r.get("class_id") is String or not r.get("rank_id") is String):
		_problem(diag, id, "Invalid closed character or identity.")
		return
	for field: String in ["level", "exp", "exp_reserve", "earned_attribute_points",
			"unspent_attribute_points", "skill_points", "attempt_counter", "run_seed"]:
		if not _nonnegative(r.get(field)):
			_problem(diag, id + "." + field, "Nonnegative safe integer required.")
			return
	if has_first_loot and r["first_loot_state"] != FIRST_LOOT_ELIGIBLE and int(r["attempt_counter"]) == 0:
		_loot_policy_problem(diag, id + ".first_loot_state", "A settled first-loot state requires an earlier attempt.")
		return
	var level: int = r["level"]
	var rank := StringName(r["rank_id"])
	var profession := StringName(r["class_id"])
	var earned := AttributeAllocation.earned_for(level, rank)
	if earned < 0 or not V101ItemTemplate.CLASSES.has(profession) \
			or ((rank == &"base") != (profession == &"base")) \
			or (version < SAVE_VERSION and RankRules.order(rank) > RankRules.order(RankRules.RANK_1)):
		_problem(diag, id, "Invalid class/rank/level combination.")
		return
	var cap := RankRules.cap(rank)
	if level == cap and int(r["exp"]) != 0:
		_problem(diag, id + ".exp", "At cap, EXP progress must be zero; reserve is separate.")
		return
	if not r.get("attribute_allocations") is Dictionary:
		_problem(diag, id + ".attribute_allocations", "Four allocated values required.")
		return
	if AttributeAllocation.restore(level, rank, int(r["earned_attribute_points"]),
			r["attribute_allocations"], int(r["unspent_attribute_points"]), diag) == null:
		return
	if not _validate_mastery(r, profession):
		_problem(diag, id, "Invalid mastery progression.")
		return
	var world: Variant = r.get("world_progress")
	var world_ok := _validate_world(world) if version == PREVIOUS_SAVE_VERSION else _validate_areas(world, level, rank)
	if world_ok and version >= LOOP_SAVE_VERSION:
		# Legacy worlds are strict prefixes. A v5 file cannot prove a future clear.
		var count: int = world["areas"].size()
		match version:
			LOOP_SAVE_VERSION: world_ok = count >= 3 and count <= 6
			KNOWLEDGE_VERSION: world_ok = count == 6
			FRONTIER_VERSION, ECONOMY_VERSION, OFFLINE_VERSION, SAVE_VERSION: world_ok = count >= 7 and count <= AreaCatalog.populated_area_count()
	if not world_ok or not _validate_tactics(r.get("tactical_rules"), version, RankRules.order(rank) >= 1):
		_problem(diag, id, "Invalid world or tactical record.")
		return
	if not _validate_skills(r, profession, rank, skills): # Needs the validated world.
		_problem(diag, id, "Invalid learned skill, loadout or skill points.")
		return
	if version >= LOOP_SAVE_VERSION:
		if not V101LoopSaveBlocks.valid_loop(r["loop"], world["area_unlocks"]):
			_problem(diag, id + ".loop", "Invalid or partial loop record.")
			return
		if not V101LoopSaveBlocks.valid_collection(r["collection"]) or not BountyBoard.valid_first_clears(r):
			_problem(diag, id + ".collection", "Invalid or partial collection record.")
			return
	if not _validate_claims(r.get("reward_claim_ids"), id, int(r["attempt_counter"])):
		_problem(diag, id + ".reward_claim_ids", "Duplicate or invalid scoped reward claim.")


static func _validate_skills(r: Dictionary, profession: StringName, rank: StringName,
		skills: Dictionary) -> bool:
	if not r.get("learned_skills") is Dictionary or not r.get("skill_loadout") is Array:
		return false
	var learned: Dictionary = r["learned_skills"]
	var slots: Array = r["skill_loadout"]
	var known: Variant = r.get(CAPSTONE_FIELD, [])
	if not known is Array:
		return false
	if rank == &"base":
		return learned.is_empty() and slots.is_empty() and known.is_empty()
	for key: Variant in learned:
		var def: Variant = skills.get(key)
		if not _valid_id(key) or not _nonnegative(learned[key]) or not def is Dictionary:
			return false
		if not def.get("class_id") is String or StringName(def["class_id"]) != profession \
				or typeof(def.get("active")) != TYPE_BOOL:
			return false
	# V101-D50/D51: learned skills must be reachable, `skill_points` must equal earned minus
	# spent and the slots must be legal.
	var ledger := skill_ledger(r, ValidationResult.new())
	return ledger != null and SkillLoadoutRules.check(ledger, slots) == SkillLoadoutRules.OK


## The ledger of a stored row whose fields have their wire types; null when no sequence of
## learns and rank ups could have produced it.
static func skill_ledger(row: Dictionary, diag: ValidationResult) -> SkillPointLedger:
	var profession := StringName(row["class_id"])
	var tree := V101SkillCatalog.for_class(profession)
	var known: Variant = row.get(CAPSTONE_FIELD, [])
	if not _validate_capstone_knowledge(known, tree, int(row["level"]), row["world_progress"]):
		_problem(diag, CAPSTONE_FIELD, "Invalid or unearned capstone knowledge.")
		return null
	# The generic ledger can infer the knowledge of a learned skill, but the wire
	# must prove it explicitly. Legacy rows lack the field and cannot have learned one.
	var learned: Dictionary = row["learned_skills"]
	for node: SkillNodeDef in tree:
		var id := String(node.skill_id)
		if node.kind == SkillNodeDef.CAPSTONE and learned.has(id) and not known.has(id):
			_problem(diag, CAPSTONE_FIELD, "Learned capstone has no prior book expenditure.")
			return null
	return SkillPointLedger.restore(tree, profession,
		StringName(row["rank_id"]), int(row["level"]), cleared_area_ids(row["world_progress"]),
		learned, int(row["skill_points"]), diag, known)


## Only first clears earn books. Rematches never increase the entitlement.
static func skill_book_credits(world: Dictionary) -> int:
	var cleared := cleared_area_ids(world)
	var total := 0
	for id: String in [SKILL_BOOK_AREA_ID, "area_07", "area_08"]:
		total += int(cleared.has(id))
	return total


static func has_skill_book_credit(world: Dictionary) -> bool:
	return skill_book_credits(world) > 0


static func _validate_capstone_knowledge(known: Variant, tree: Array[SkillNodeDef],
		level: int, world: Dictionary) -> bool:
	if not known is Array or known.size() > skill_book_credits(world):
		return false
	var eligible := {}
	for node: SkillNodeDef in tree:
		if level >= node.min_character_level and V101SkillCombatCatalog.is_live_capstone(node):
			eligible[String(node.skill_id)] = true
	for id: Variant in known:
		if not _valid_id(id) or not eligible.erase(id):
			return false
	return true


## Cleared areas of a stored world; the previous version's world has no area rows.
static func cleared_area_ids(world: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	var areas: Dictionary = world.get("areas", {})
	for id: String in areas:
		if areas[id].get("cleared", false):
			ids.append(id)
	return ids


static func _validate_mastery(r: Dictionary, profession: StringName) -> bool:
	if not r.get("mastery_by_family") is Dictionary:
		return false
	var mastery: Dictionary = r["mastery_by_family"]
	for key: Variant in mastery:
		if not _valid_id(key) or not _nonnegative(mastery[key]):
			return false
		var family := StringName(key)
		# Retain previously earned trial mastery after permanent specialization.
		if not V101ItemTemplate.TRIAL_FAMILIES.has(family) \
				and not V101ItemTemplate.is_weapon_family_eligible(family, profession, StringName(r["rank_id"])):
			return false
	return true


static func _validate_world(value: Variant) -> bool:
	if not value is Dictionary or not _exact_keys(value, ["next_wave", "conquest_complete", "area_unlocks"]):
		return false
	if not _nonnegative(value.get("next_wave")) or int(value["next_wave"]) < 1 or int(value["next_wave"]) > 30 \
			or typeof(value.get("conquest_complete")) != TYPE_BOOL or not value.get("area_unlocks") is Array:
		return false
	var areas: Array = value["area_unlocks"]
	if areas.size() < 1 or areas.size() > 2 or not areas.has("area_01"):
		return false
	for area: Variant in areas:
		if not area is String or area not in ["area_01", "area_02"] or areas.count(area) != 1:
			return false
	return areas.has("area_02") == value["conquest_complete"]


static func _validate_areas(value: Variant, level: int, rank_id: StringName) -> bool:
	if not value is Dictionary:
		return false
	var catalog := WorldProgressionState.durable_catalog()
	var state := WorldProgressionState.from_wire_snapshot(value, catalog)
	return state != null and state.rank_gates_met(catalog, level, rank_id)


static func _validate_tactics(value: Variant, version: int, ranked: bool) -> bool:
	if version >= ECONOMY_VERSION and value is Dictionary and value.has("auto"):
		return TacticsRules.valid(value, ranked)
	# An untouched character keeps the original controller and saved preset.
	return value is Dictionary and _exact_keys(value, ["preference", "custom_rules"]) \
		and value.get("preference") is String and value["preference"] in ["aggressive", "balanced", "defensive"] \
		and value.get("custom_rules") is Array and value["custom_rules"].is_empty()


static func _validate_claims(value: Variant, character: String, attempt_counter: int) -> bool:
	if not value is Array:
		return false
	var seen: Dictionary = {}
	for key: Variant in value:
		if not key is String or seen.has(key):
			return false
		var parts: PackedStringArray = key.split("|")
		if parts.size() != 3 or parts[0] != character or not _valid_id(parts[2]) \
				or not parts[1].is_valid_int() or parts[1].length() > 16:
			return false
		var attempt := int(parts[1])
		if attempt < 1 or attempt > attempt_counter or parts[1] != str(attempt):
			return false
		if RewardEntitlementKey.create(StringName(character), attempt, StringName(parts[2])).to_string_key() != key:
			return false
		seen[key] = true
	return true


static func _counter_id(id: String, counter: int) -> bool:
	if not id.begins_with("char_"):
		return false
	var suffix := id.trim_prefix("char_")
	if suffix.length() > 16 or not suffix.is_valid_int():
		return false
	var n := int(suffix)
	return n > 0 and n < counter and id == "char_" + str(n)


static func _valid_id(value: Variant) -> bool:
	return value is String and V101ItemTemplate.valid_id(StringName(value))


static func _nonnegative(value: Variant) -> bool:
	return SaveWireNumbers.is_safe_integer(value) and int(value) >= 0


static func _exact_keys(rec: Dictionary, fields: Array) -> bool:
	if rec.size() != fields.size():
		return false
	for key: Variant in rec:
		if not key is String or not fields.has(key):
			return false
	return true


static func _problem(diag: ValidationResult, path: String, message: String) -> void:
	diag.add(ValidationResult.CODE_UNKNOWN_KIND, "profile_v101", path, message)
