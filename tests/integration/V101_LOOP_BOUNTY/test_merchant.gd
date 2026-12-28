extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"

const Screen := preload("res://game/presentation/screens/bounty/bounty_screen.gd")
const Widgets := preload("res://game/presentation/ui/shared/ui_widgets.gd")


func _shop(game: MvpGame) -> Dictionary:
	return game.get_read_model().merchant


func _command(game: MvpGame, operation: StringName, id: String) -> bool:
	return game.bounty_command(operation, id, game._v101.selected_id(), game._v101.revision()).accepted


static func _rich(row: Dictionary) -> void:
	_both_cleared(row)
	row.wallet.gold = "1000"


func test_clear_opens_stock_once_and_purchase_publishes_the_exact_roll() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary) -> void:
		_area_01_cleared(row)
		row.world_progress.areas.area_02 = {"next_wave": 21, "cleared": false, "boss_clears": 0}
		row.wallet.gold = "1000")
	assert_false(_command(game, &"merchant", "0:1"))
	var counter := int(game._v101.snapshot().next_item_counter)
	game._v101.note_conquest_completion(game._v101.selected_attempt_counter(), 21,
		[&"area_01", &"area_02", &"area_03"], &"area_02")
	var shop := _shop(game)
	assert_eq(shop.offers.size(), 4)
	assert_ne(shop.offers[0].template_id, shop.offers[1].template_id)
	assert_eq(shop.offers[1].price, 60)
	assert_eq(shop.offers[3].quality, "bronze")
	assert_eq(int(game._v101.snapshot().next_item_counter), counter)
	game._v101.note_run_death()
	assert_eq(_shop(game), shop)
	assert_true(game._v101.checkpoint_current().succeeded())
	game = _reopen(game)
	assert_eq(_shop(game), shop)
	var gold := _gold(game)
	var revision := game._v101.revision()
	_block_saves()
	assert_false(_command(game, &"merchant", "1:0"))
	_unblock_saves()
	assert_eq(_gold(game), gold)
	assert_eq(_shop(game), shop)
	assert_true(_command(game, &"merchant", "1:0"), game.last_message)
	assert_false(game.bounty_command(&"merchant", "1:0", game._v101.selected_id(), revision).accepted)
	assert_false(_command(game, &"merchant", "1:0"))
	game = _reopen(game)
	assert_true(_shop(game).offers[0].sold)
	var offer: Dictionary = shop.offers[0]
	assert_eq(_gold(game), gold - int(offer.price))
	var item: Dictionary = game._v101.snapshot().item_instances["item_%d" % counter]
	assert_eq(item.template_id, offer.template_id)
	assert_eq(item.main_stats, offer.main)
	assert_eq(item.affixes, offer.affixes)


func test_free_rotation_invalidates_payment_manual_rotation_survives_restart() -> void:
	if not _guard():
		return
	var game := _boot(30, _rich)
	assert_true(_command(game, &"draw", ""))
	for i in 9:
		game._v101.note_farm_cycle(&"area_02", 600)
	assert_eq(_shop(game).remaining, 1)
	var revision := game._v101.revision()
	game._v101.note_farm_cycle(&"area_02", 600)
	assert_false(game.bounty_command(&"merchant", "1:-1", game._v101.selected_id(), revision).accepted)
	assert_false(_command(game, &"merchant", "1:-1"))
	assert_eq(_gold(game), 1000)
	game._v101.note_farm_cycle(&"area_02", 600)
	_block_saves()
	assert_false(_command(game, &"merchant", "2:-1"))
	_unblock_saves()
	assert_eq(_shop(game).remaining, 9)
	assert_eq(_gold(game), 1000)
	assert_true(_command(game, &"merchant", "2:-1"), game.last_message)
	var stock := _shop(game)
	game = _reopen(game)
	assert_eq(_gold(game), 950)
	assert_eq(_shop(game), stock)
	assert_eq(stock.serial, 3)
	assert_eq(stock.remaining, 10)


func test_token_cap_and_transactional_reroll() -> void:
	if not _guard():
		return
	var game := _boot(30, _rich)
	assert_true(_command(game, &"draw", ""))
	for serial: int in range(1, 4):
		assert_true(_command(game, &"merchant", "%d:2" % serial))
		assert_true(_command(game, &"merchant", "%d:-1" % serial))
	assert_false(_command(game, &"merchant", "4:2"))
	assert_eq(_gold(game), 775)
	var card: String = game.get_read_model().bounty_board.cards[0].id
	assert_false(_command(game, &"reroll", "missing"))
	_block_saves()
	assert_false(_command(game, &"reroll", card))
	_unblock_saves()
	assert_eq(_shop(game).tokens, 3)
	assert_true(_command(game, &"reroll", card))
	game = _reopen(game)
	assert_eq(_gold(game), 775)
	assert_eq(_shop(game).tokens, 2)


func test_full_pack_refuses_purchase_but_accepts_token() -> void:
	if not _guard():
		return
	var game := _boot(30, _rich)
	var candidate := game._v101.snapshot()
	var row: Dictionary = candidate.characters.char_1
	while row.inventory.size() < V101ProfileItems.PACK_CAPACITY:
		var id := "item_%d" % int(candidate.next_item_counter)
		var copy: Dictionary = candidate.item_instances.item_2.duplicate(true)
		copy.instance_id = id
		candidate.item_instances[id] = copy
		row.inventory.append(id)
		candidate.next_item_counter = int(candidate.next_item_counter) + 1
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	game = _reopen(game)
	assert_true(_command(game, &"draw", ""))
	assert_false(_command(game, &"merchant", "1:1"))
	assert_true(_command(game, &"merchant", "1:2"))
	assert_eq(_gold(game), 975)


func test_tab_refresh_cancel_keeps_stock_and_restores_focus() -> void:
	if not _guard():
		return
	var game := _boot(30, _rich)
	var opener := Button.new()
	add_child_autofree(opener)
	var layer := Screen.open(opener, game, Widgets.new())
	await wait_process_frames(4)
	layer.find_child("Tab_merchant", true, false).pressed.emit()
	await wait_process_frames(4)
	var stock := _shop(game)
	assert_not_null(layer.find_child("Buy_3", true, false))
	layer.find_child("Refresh", true, false).pressed.emit()
	await wait_process_frames(4)
	assert_eq(get_viewport().gui_get_focus_owner().name, &"CancelRefresh")
	layer.find_child("CancelRefresh", true, false).pressed.emit()
	await wait_process_frames(4)
	assert_eq(get_viewport().gui_get_focus_owner().name, &"Refresh")
	assert_eq(_shop(game), stock)
	assert_eq(_gold(game), 1000)
	layer.find_child("CloseBounties", true, false).pressed.emit()
	await wait_process_frames(3)
	assert_eq(get_viewport().gui_get_focus_owner(), opener)


func test_frontier_stock_is_deterministic_and_rejects_altered_rolls() -> void:
	if not _guard():
		return
	var game := _boot(30, _rich)
	var catalog := game._v101._catalog
	for area: String in ["area_04", "area_05", "area_06", "area_07", "area_08"]:
		var row := _row(game)
		row.world_progress.area_unlocks.append(area)
		var replay := row.duplicate(true)
		V101ProfileRuntime.Merchant.ensure(row, &"char_1", catalog)
		V101ProfileRuntime.Merchant.ensure(replay, &"char_1", catalog)
		var stock: Dictionary = row.economy.merchant
		assert_eq(stock, replay.economy.merchant)
		assert_true(V101ProfileRuntime.Merchant.valid(stock, catalog))
		var shop := V101ProfileRuntime.Merchant.board(row, catalog, false)
		var tier := 2 if area in ["area_04", "area_05"] else 3
		assert_eq(shop.offers[1].tier, tier)
		assert_eq(shop.offers[1].price, 150 if tier == 2 else 180)
		assert_eq(shop.offers[3].tier, tier)
		stock.offers[0].main[0].value = -9999
		assert_false(V101ProfileRuntime.Merchant.valid(stock, catalog))


func test_empty_wallet_stale_character_and_combat_cannot_buy() -> void:
	if not _guard():
		return
	var game := _boot(30, _both_cleared)
	assert_true(_command(game, &"draw", ""))
	var snapshot := game._v101.snapshot()
	for id: String in ["1:0", "1:1", "1:2", "1:3", "1:-1"]:
		assert_false(_command(game, &"merchant", id))
	assert_eq(game._v101.snapshot(), snapshot)
	snapshot.characters.char_1.wallet.gold = "1000"
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(snapshot)).succeeded())
	game = _reopen(game)
	assert_false(game.bounty_command(&"merchant", "1:2", &"char_2", game._v101.revision()).accepted)
	_start(game)
	assert_false(_command(game, &"merchant", "1:2"))
	assert_eq(_gold(game), 1000)


func test_paid_rotation_at_seven_moves_next_free_stock_to_seventeen_across_areas() -> void:
	if not _guard():
		return
	var game := _boot(30, _rich)
	assert_true(_command(game, &"draw", ""))
	for cycle in 7:
		game._v101.note_farm_cycle(&"area_01", 600)
	assert_eq(_shop(game).remaining, 3)
	assert_true(_command(game, &"merchant", "1:-1"))
	for cycle in 3:
		game._v101.note_farm_cycle(&"area_02", 600)
	assert_eq(_shop(game).serial, 2)
	assert_eq(_shop(game).remaining, 7)
	assert_true(game._v101.checkpoint_current().succeeded())
	game = _reopen(game)
	for cycle in 6:
		game._v101.note_farm_cycle(&"area_01", 600)
	assert_eq(_shop(game).remaining, 1)
	game._v101.note_farm_cycle(&"area_02", 600)
	assert_eq(_shop(game).serial, 3)
	assert_eq(_shop(game).remaining, 10)
	assert_eq(_gold(game), 950)
