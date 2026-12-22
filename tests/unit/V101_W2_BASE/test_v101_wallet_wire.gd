extends GutTest
## The v2 wallet stays wire-only; exact decimal payloads are not JSON numbers.
## EXT-60: wallet-free legacy profiles are v2 inputs that upgrade to v4.
const V2Shape = preload("res://tests/integration/V101_LOOP_SAVE/v2_shape.gd")


func _profile() -> Dictionary:
	var profile := V101ProfileSaveCodec.new_profile()
	profile["next_character_counter"] = 3
	profile["last_character_id"] = "char_1"
	profile["characters"] = {"char_1": V101ProfileSaveCodec.new_character("char_1", 11),
		"char_2": V101ProfileSaveCodec.new_character("char_2", 12)}
	return profile


func _decode(profile: Dictionary) -> Dictionary:
	return V101ProfileSaveCodec.decode(JSON.stringify(profile), V101W1BattleContent.item_catalog())


func test_canonical_amounts_preserve_character_identity_and_exact_bounds() -> void:
	var profile := _profile()
	assert_eq(profile["settings"]["wallet_schema"], V101ProfileSaveCodec.WALLET_SCHEMA)
	assert_eq(profile["characters"]["char_1"]["wallet"], {"gold": "0", "cogs": "0"})
	profile["characters"]["char_1"]["wallet"] = {"gold": "9007199254740991", "cogs": "17"}
	profile["characters"]["char_2"]["wallet"] = {"gold": "0", "cogs": "41"}
	assert_true(V101ProfileSaveCodec.validate(profile, V101W1BattleContent.item_catalog()).is_valid())
	var decoded := _decode(profile)
	assert_true(decoded.diagnostics.is_valid(), decoded.diagnostics.summary())
	assert_eq(decoded.data, profile)


func test_rejects_malformed_wallet_words_or_numbers_without_normalization() -> void:
	var profile := _profile()
	for amount: Variant in ["", "-1", "+1", "01", " 1", "1 ", "1\n", "1.5", "1.0", "1e3", "0x2",
			"９", "9007199254740992", "99999999999999999", null, true, 1, 0.5, [], {}]:
		for key: String in ["gold", "cogs"]:
			var bad := profile.duplicate(true)
			bad["characters"]["char_1"]["wallet"][key] = amount
			var decoded := _decode(bad)
			assert_true(decoded.diagnostics.has_code(V101ProfileSaveCodec.CODE_WALLET_WIRE), "%s %s" % [key, str(amount)])
			assert_true(decoded.data.is_empty())
	# Explicit raw fractional tokens which Godot's generic parser rounds to integers.
	profile["characters"]["char_2"]["wallet"]["gold"] = "555555"
	for number: String in ["9007199254740990.5", "1.00000000000000001"]:
		var wire := JSON.stringify(profile).replace("\"555555\"", number)
		var decoded := V101ProfileSaveCodec.decode(wire, V101W1BattleContent.item_catalog())
		assert_true(decoded.diagnostics.has_code(V101ProfileSaveCodec.CODE_WALLET_WIRE), number)


func test_marker_and_wallet_presence_must_match_whole_roster() -> void:
	var good := _profile()
	var no_marker := good.duplicate(true)
	no_marker["settings"].erase("wallet_schema")
	assert_true(_decode(no_marker).diagnostics.has_code(V101ProfileSaveCodec.CODE_WALLET_WIRE))
	for marker: Variant in ["wallet_future_v2", "", null, 1, []]:
		var invalid := good.duplicate(true)
		invalid["settings"]["wallet_schema"] = marker
		assert_true(_decode(invalid).diagnostics.has_code(V101ProfileSaveCodec.CODE_WALLET_WIRE))
	var missing := good.duplicate(true)
	missing["characters"]["char_2"].erase("wallet")
	assert_true(_decode(missing).diagnostics.has_code(V101ProfileSaveCodec.CODE_WALLET_WIRE))
	for wallet: Variant in [{"gold": "1"}, {"cogs": "1"}, {"gold": "0", "cogs": "0", "other": "3"}, [], null]:
		var invalid := good.duplicate(true)
		invalid["characters"]["char_2"]["wallet"] = wallet
		assert_true(_decode(invalid).diagnostics.has_code(V101ProfileSaveCodec.CODE_WALLET_WIRE))


func test_only_known_valid_wallet_free_profiles_get_detached_zeros() -> void:
	var good := _profile()
	var old := V2Shape.from_v4(good)
	old["settings"].erase("wallet_schema")
	for row: Dictionary in old["characters"].values():
		row.erase("wallet")
	var normalized := _decode(old)
	assert_true(normalized.diagnostics.is_valid(), normalized.diagnostics.summary())
	assert_eq(normalized.data, good)
	assert_false(old["characters"]["char_1"].has("wallet"))
	normalized.data["characters"]["char_1"]["wallet"]["gold"] = "9"
	assert_eq(normalized.data["characters"]["char_2"]["wallet"], {"gold": "0", "cogs": "0"})
	# EXT-60: only v4 is written, so probe the missing marker on a v4 graph.
	var unmarked := good.duplicate(true)
	unmarked["settings"].erase("wallet_schema")
	for row: Dictionary in unmarked["characters"].values():
		row.erase("wallet")
	assert_false(V101ProfileSaveCodec.validate(old, V101W1BattleContent.item_catalog()).is_valid())
	assert_true(V101ProfileSaveCodec.validate(unmarked, V101W1BattleContent.item_catalog()).has_code(
		V101ProfileSaveCodec.CODE_WALLET_WIRE), "No unmarked canonical write even if the historical read is supported.")
	old["characters"]["char_1"]["inventory"].append("item_99")
	var corrupt := _decode(old)
	assert_false(corrupt.diagnostics.is_valid())
	assert_true(corrupt.data.is_empty(), "Wallet compatibility cannot rescue unknown prior ownership.")


func test_raw_duplicate_wallet_keys_and_escaped_aliases_reject_before_json_overwrite() -> void:
	var profile := _profile()
	profile["characters"]["char_1"]["wallet"]["gold"] = "6"
	var raw := JSON.stringify(profile)
	var catalog := V101W1BattleContent.item_catalog()
	var marker := '"wallet_schema":"' + V101ProfileSaveCodec.WALLET_SCHEMA + '"'
	var bad: Array[String] = [
		raw.replace('"gold":"6"', '"gold":"bad","gold":"6"'),
		raw.replace('"gold":"6"', '"gold":"bad","g\\u006fld":"6"'),
		raw.replace('"cogs":"0"', '"cogs":null,"co\\u0067s":"0"'),
		raw.replace('"wallet":{', '"wallet":null,"w\\u0061llet":{'),
		raw.replace(marker, '"wallet_schema":"future",' + marker.replace("wallet_schema", "wallet\\u005fschema")),
		raw.replace('"settings":{', '"settings":{"wallet_schema":"future"},"s\\u0065ttings":{'),
		raw.replace('"characters":{', '"characters":{"char_1":{"wallet":{"gold":"bad"}}},"c\\u0068aracters":{'),
		raw.replace('"characters":{"char_1":{', '"characters":{"char_1":{"wallet":null},"cha\\u0072_1":{'),
	]
	for fixture: String in bad:
		assert_ne(fixture, raw, "The raw duplicate fixture must be injected.")
		assert_true(V101ProfileSaveCodec.decode(fixture, catalog).diagnostics.has_code(
			V101ProfileSaveCodec.CODE_WALLET_WIRE))
	var escaped := raw.replace('"gold":"6"', '"g\\u006fld":"6"')
	assert_eq(V101ProfileSaveCodec.decode(escaped, catalog).data, profile, "A single valid escaped key is not a duplicate.")


func test_raw_wallet_duplicate_guard_does_not_change_known_wallet_free_legacy() -> void:
	var old := V2Shape.from_v4(_profile())
	old["settings"].erase("wallet_schema")
	for row: Dictionary in old["characters"].values():
		row.erase("wallet")
	var raw := JSON.stringify(old)
	var legacy := raw.replace('"exp":0', '"exp":0,"exp":0')
	assert_ne(legacy, raw)
	assert_eq(V101ProfileSaveCodec.decode(legacy, V101W1BattleContent.item_catalog()).data, _profile())
