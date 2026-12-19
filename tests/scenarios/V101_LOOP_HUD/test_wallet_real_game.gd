extends GutTest
## P0-WP05: with the real MvpGame and scene, the HUD wallet row shows the committed profile wallet:
## 0/0 on a fresh profile, unchanged until a real kill's reward commits, then equal to the runtime
## row and, after the checkpoint, to the save file.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const DIRECTORY := "user://saves_v101/loop_hud_wallet_test/"
const LIVE_SEED: int = 27887


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	_clear()


func after_each() -> void:
	_clear()
	DirAccess.remove_absolute(DIRECTORY)


func _clear() -> void:
	for file: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + file)


func _texts(main: Control) -> Array[String]:
	main.call("_process", 0.3)
	var row := main.find_child("WalletRow", true, false) as Control
	assert_not_null(row, "wallet row exists in the running combat HUD")
	if row == null:
		return []
	assert_true(row.is_visible_in_tree())
	return [(main.find_child("GoldValue", true, false) as Label).text,
		(main.find_child("CogsValue", true, false) as Label).text]


func test_hud_wallet_follows_the_committed_reward_and_matches_the_save() -> void:
	var catalog := V101W1BattleContent.item_catalog()
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101(catalog, diag, DIRECTORY)
	assert_not_null(store, diag.summary())
	var seed := V101ProfileRuntime.create(store, catalog, diag)
	assert_true(seed.initialize(LIVE_SEED).has_profile())
	assert_true(seed.menu_loadout(&"equip", &"item_1", seed.revision(), true, diag), diag.summary())
	var pilot := V101ConquestRewards.create_w2_pilot(catalog, diag)
	var runtime := V101ProfileRuntime.create(store, catalog, diag, pilot)
	assert_true(runtime.initialize(LIVE_SEED).has_profile())
	var main := MAIN.instantiate() as Control
	main.set_script(Fixture)
	assert_true(bool(main.call("inject_fixture", null, runtime)))
	add_child_autofree(main)
	main.set_process(false)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var rewards: Array[Dictionary] = []
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.type == "enemy_reward":
			rewards.append(event))
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	assert_eq(game.get_read_model()["wallet"], {"gold": 0, "cogs": 0}, "fresh profile")
	assert_eq(_texts(main), ["0", "0"])
	for tick: int in 1400:
		game.step()
		if not rewards.is_empty():
			break
		if tick % 100 == 0:
			assert_eq(_texts(main), ["0", "0"], "no number moves before a reward commits")
	assert_eq(rewards.size(), 1)
	if rewards.is_empty():
		game.stop_run()
		return
	var row_wallet: Dictionary = runtime.selected_row()["wallet"]
	assert_true(int(row_wallet["gold"]) > 0 and int(row_wallet["cogs"]) > 0, "the kill paid currency")
	assert_eq(_texts(main), [str(int(row_wallet["gold"])), str(int(row_wallet["cogs"]))])
	assert_true(game.request_focus_checkpoint().succeeded())
	var saved: Dictionary = store.load_snapshot().snapshot.duplicate_data()["characters"]["char_1"]["wallet"]
	assert_eq(_texts(main), [str(int(saved["gold"])), str(int(saved["cogs"]))], "HUD equals the save file wallet")
	assert_true(game.stop_run().accepted)
