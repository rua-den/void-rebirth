extends GutTest
## B02: exact item comparison on the real typed Pack/Stash, without a save.
const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const DIR := "user://saves_v101/w2_pack_inspection_test/"
var _main: Control
var _quit_policy: bool
var _catalog: Dictionary
var _store: ProfileSaveStore


func before_each() -> void:
	_quit_policy = get_tree().auto_accept_quit
	DirAccess.make_dir_recursive_absolute(DIR)
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + file)
	_catalog = V101W1BattleContent.item_catalog()
	var wand: V101ItemTemplate = _catalog[&"w1_starter_wand"]
	# Test-only range: two same-template/quality copies must show different rolls.
	wand.main_roll_rules[0].maximum = 33
	wand.affix_rules.append(ItemRollRule.create(&"bronze", &"test_vitality", StatRegistry.MAX_HP,
		StatRegistry.PERCENT_BPS, 350, 350))
	var diag := ValidationResult.new()
	_store = ProfileSaveStore.create_v101(_catalog, diag, DIR)
	assert_not_null(_store, diag.summary())


func after_each() -> void:
	if is_instance_valid(_main):
		_main.free()
	get_tree().auto_accept_quit = _quit_policy
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + file)
	DirAccess.remove_absolute(DIR)


func _runtime() -> V101ProfileRuntime:
	var diag := ValidationResult.new()
	var pilot := V101ConquestRewards.create_representative_pilot(_catalog, diag)
	var runtime := V101ProfileRuntime.create(_store, _catalog, diag, pilot)
	assert_not_null(runtime, diag.summary())
	assert_true(runtime.initialize(539316520).has_profile())
	return runtime


func _with_extra_wands(stash_count: int) -> V101ProfileRuntime:
	var runtime := _runtime()
	var diag := ValidationResult.new()
	var profile := runtime.snapshot()
	var owner := V101ItemWireCodec.decode(profile, _catalog, diag)
	assert_not_null(owner, diag.summary())
	if owner == null:
		return runtime
	var rolls := V101W1BattleContent.starter_main_rolls(&"wand")
	rolls[0].value = 33
	for index: int in maxi(1, stash_count):
		var id := StringName("item_%d" % owner.next_item_counter())
		owner = owner.stage_admit(&"char_1", &"w1_starter_wand", &"bronze",
			rolls, [ItemRolledValue.create(&"test_vitality", StatRegistry.MAX_HP,
				StatRegistry.PERCENT_BPS, 350)], diag)
		assert_not_null(owner, diag.summary())
		if owner == null:
			return runtime
		if index < stash_count:
			owner = owner.stage_transfer(&"char_1", id, true, true, diag)
			assert_not_null(owner, diag.summary())
			if owner == null:
				return runtime
	profile.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	profile["characters"]["char_1"].merge(V101ItemWireCodec.encode_location(owner, &"char_1"), true)
	assert_true(_store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	return _runtime()


func _open(runtime: V101ProfileRuntime) -> void:
	_main = MAIN.instantiate() as Control
	_main.set_script(Fixture)
	assert_true(bool(_main.call("inject_fixture", null, runtime)))
	add_child(_main)
	await get_tree().process_frame
	await _press("MenuInventory")


func _press(id: String) -> void:
	var button := _main.find_child(id, true, false) as Button
	assert_not_null(button, id)
	if button != null:
		assert_false(button.disabled, id)
		if not button.disabled:
			button.pressed.emit()
	await get_tree().process_frame


func _text(node_name: String) -> String:
	var label := _main.find_child(node_name, true, false) as Label
	assert_not_null(label, node_name)
	return label.text if label != null else ""


func _files() -> Dictionary:
	var result := {}
	for file: String in DirAccess.get_files_at(DIR):
		result[file] = FileAccess.get_sha256(DIR + file)
	return result


func test_exact_copy_compares_same_slot_and_inspection_does_not_save() -> void:
	var runtime := _with_extra_wands(0)
	await _open(runtime)
	var before := runtime.snapshot()
	var bytes := _files()
	var revision := runtime.revision()
	var chest := _main.find_child("MenuInventory", true, false) as Button
	assert_not_null(chest)
	if chest != null:
		assert_string_contains(chest.text, "3 / 30")
		assert_not_null(chest.icon)
		if chest.icon != null:
			assert_eq(chest.icon.get_size(), Vector2(30, 30))
		assert_gt(chest.size.y, 30.0, "The glyph does not shrink the Pack pointer target.")
	var row := _main.find_child("Item_item_3", true, false) as Control
	assert_not_null(row)
	if row != null:
		var glyph := row.find_child("ItemIcon", true, false) as Control
		assert_not_null(glyph)
		if glyph != null:
			assert_eq(glyph.custom_minimum_size, Vector2(30, 30))
		assert_gte(row.size.y, 72.0)
	await _press("Inspect_item_3")
	assert_string_contains(_text("SelectedItemRolls"), "Starter Wand #3")
	assert_string_contains(_text("SelectedItemRolls"), "+33")
	assert_string_contains(_text("SelectedItemRolls"), "+3.5%")
	assert_string_contains(_text("EquippedItemRolls"), "Empty slot")
	assert_eq(runtime.snapshot(), before)
	assert_eq(runtime.revision(), revision)
	assert_eq(_files(), bytes)
	await _press("Equip_item_2")
	assert_string_contains(_text("SelectedItemRolls"), "Starter Wand #3")
	assert_string_contains(_text("EquippedItemRolls"), "Starter Wand #2")
	assert_string_contains(_text("EquippedItemRolls"), "+20")
	await _press("Inspect_item_2")
	assert_eq(_text("EquippedItemRolls"), "ALREADY EQUIPPED")
	assert_true(runtime.inspect_item(&"item_3", &"char_unknown", true).is_empty())
	var detached := runtime.inspect_item(&"item_3", &"char_1", true)
	detached["selected"]["main_rolls"][0]["value"] = 9999
	assert_eq(runtime.inspect_item(&"item_3", &"char_1", true)["selected"]["main_rolls"][0]["value"], 33)


func test_full_stash_reports_capacity_when_pack_has_room_and_can_inspect_owned_copy() -> void:
	var runtime := _with_extra_wands(V101ProfileItems.SHARED_STASH_CAPACITY)
	await _open(runtime)
	assert_eq(runtime.inventory_ids().size(), 2)
	assert_eq(runtime.stash_ids().size(), V101ProfileItems.SHARED_STASH_CAPACITY)
	assert_not_null(_main.find_child("SharedStashFullHint", true, false))
	assert_null(_main.find_child("TypedPackCapacityHint", true, false))
	var deposit := _main.find_child("Deposit_item_2", true, false) as Button
	assert_not_null(deposit)
	if deposit != null:
		assert_true(deposit.disabled)
		assert_eq(deposit.tooltip_text, "Shared Stash is full.")
	await _press("Inspect_item_3")
	assert_string_contains(_text("SelectedItemRolls"), "Starter Wand #3")
	assert_string_contains(_text("SelectedItemRolls"), "+33")
	assert_string_contains(_text("SelectedItemRolls"), "+3.5%")
	assert_true(runtime.inspect_item(&"item_3", &"char_1", false).is_empty())


# The pre-increase and expanded profiles use the same closed V2 wire shape.
func test_pack_restore_reads_old_24_unchanged_and_accepts_25_through_30_only() -> void:
	var profile := _runtime().snapshot()
	var pack: Array = profile["characters"]["char_1"]["inventory"]
	while pack.size() < 24:
		_append_wire_copy(profile, pack)
	var receipt := _store.save_snapshot(SaveSnapshot.create(profile))
	assert_true(receipt.succeeded(), receipt.diagnostics.summary())
	var bytes := _files()
	var cold := ProfileSaveStore.create_v101(_catalog, ValidationResult.new(), DIR)
	var loaded := cold.load_snapshot()
	assert_true(loaded.has_profile(), loaded.diagnostics.summary())
	if loaded.has_profile():
		assert_eq(loaded.snapshot.duplicate_data(), profile)
	assert_eq(_files(), bytes, "Opening an earlier 24-item V2 profile must not rewrite it.")
	for count: int in range(25, 31):
		_append_wire_copy(profile, pack)
		var decoded := V101ProfileSaveCodec.decode(JSON.stringify(profile), _catalog)
		assert_true(decoded.diagnostics.is_valid(), "Pack size %d" % count)
		if decoded.items != null:
			assert_eq(decoded.items.inventory(&"char_1").size(), count)
			assert_eq(decoded.data["item_instances"], profile["item_instances"])
		var saved := _store.save_snapshot(SaveSnapshot.create(profile))
		assert_true(saved.succeeded(), saved.diagnostics.summary())
		var reopened := ProfileSaveStore.create_v101(_catalog, ValidationResult.new(), DIR).load_snapshot()
		assert_true(reopened.has_profile(), reopened.diagnostics.summary())
		if reopened.has_profile():
			assert_eq(reopened.snapshot.duplicate_data(), profile)
	var accepted_bytes := _files()
	assert_eq(accepted_bytes.size(), 2, "Both save copies exist before rejected 31st entry.")
	_append_wire_copy(profile, pack)
	assert_true(V101ProfileSaveCodec.validate(profile, _catalog).has_code(V101ProfileItems.CODE_FULL))
	assert_false(_store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	assert_eq(_files(), accepted_bytes, "Pack 31 cannot change either durable copy.")


func test_wire_rejects_stash_25_but_retains_stash_24() -> void:
	var profile := _runtime().snapshot()
	var stash: Array = profile["shared_stash"]
	while stash.size() < 24:
		_append_wire_copy(profile, stash)
	var decoded := V101ProfileSaveCodec.decode(JSON.stringify(profile), _catalog)
	assert_true(decoded.diagnostics.is_valid(), decoded.diagnostics.summary())
	if decoded.items != null:
		assert_eq(decoded.items.shared_stash().size(), 24)
	assert_true(_store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	var accepted_bytes := _files()
	assert_eq(accepted_bytes.size(), 2, "Both save copies exist before rejected 25th stash entry.")
	_append_wire_copy(profile, stash)
	assert_false(V101ProfileSaveCodec.validate(profile, _catalog).is_valid())
	assert_false(_store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	assert_eq(_files(), accepted_bytes, "Stash 25 cannot change either durable copy.")


func _append_wire_copy(profile: Dictionary, into: Array) -> void:
	var count: int = int(profile["next_item_counter"])
	var id := "item_%d" % count
	var row: Dictionary = profile["item_instances"]["item_1"].duplicate(true)
	row["instance_id"] = id
	profile["item_instances"][id] = row
	into.append(id)
	profile["next_item_counter"] = count + 1
