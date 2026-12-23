extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
## The product scene on its real launch route: mvp_main composes the live area catalog and the
## rewarded runtime itself. Deaths are forced as in the loop rig; nothing else is injected.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")


class RouteMain extends "res://game/presentation/mvp/mvp_main.gd":
	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray()

	func _launch_engine_args() -> PackedStringArray:
		return PackedStringArray()


var _mains: Dictionary = {}


func _open(_catalog: WorldCatalog = null) -> MvpGame:
	var main := MAIN.instantiate() as Control
	main.set_script(RouteMain)
	add_child(main)
	var game: MvpGame = main.get("_game")
	assert_not_null(game)
	main.set_process(false)
	game.clock().set_process(false)
	_games.append(game)
	_mains[game] = main
	game.event_published.connect(func(event: Dictionary): _events.append(event))
	return game


## A killed process: a started boundary write lands, nothing is saved on the way out.
func _close(game: MvpGame) -> void:
	_mains[game].set("_quit_checkpointed", true)
	game.profile_store.wait_async()
	game.session.dispose()
	_games.erase(game)
	(_mains[game] as Node).free()
	_mains.erase(game)


func after_each() -> void:
	for game: MvpGame in _games.duplicate():
		_close(game)
	super.after_each()


## The selected character's row as a cold reader of the primary file sees it.
func _stored(game: MvpGame) -> Dictionary:
	game.profile_store.wait_async()
	var diag := ValidationResult.new()
	var primary := game.profile_store.capture_verified_v101_primary(diag)
	assert_not_null(primary, diag.summary())
	return {} if primary == null else primary.data()["characters"][String(game._v101.selected_id())]


func _area(game: MvpGame, area_id: String) -> Dictionary:
	return _stored(game)["world_progress"]["areas"][area_id]


func _card(game: MvpGame, area_id: String) -> Dictionary:
	for row: Dictionary in game.get_read_model().areas:
		if row.area_id == area_id:
			return row
	return {}


## The wallet less the two item-quality milestones: whether a Silver or Gold item has dropped yet
## depends on the run seed, which the product route draws at random.
func _wallet(game: MvpGame) -> Vector2i:
	var row: Dictionary = game._v101.selected_row()
	var out := Vector2i(int(row["wallet"]["gold"]), int(row["wallet"]["cogs"]))
	var marks: Array = row["collection"]["milestones"]
	out.y -= (10 if marks.has("ms.first_silver") else 0) + (50 if marks.has("ms.first_gold") else 0)
	return out


## Every recorded id except those two.
func _milestones(game: MvpGame) -> Array:
	return game._v101.selected_row()["collection"]["milestones"].filter(func(id: String) -> bool:
		return id != "ms.first_silver" and id != "ms.first_gold")


## Fills the selected Pack with Bronze trial weapons (ownership graph, as a save would hold them).
static func _fill_pack(game: MvpGame) -> void:
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag).catalog(diag)
	var candidate := game._v101.snapshot()
	var character := game._v101.selected_id()
	var items := V101ItemWireCodec.decode(candidate, catalog, diag)
	var template_id := V101W2TrialWeaponDefinitions.schema2_template_id(&"sword")
	var main: Array[ItemRolledValue] = []
	for rule: ItemRollRule in (catalog[template_id] as V101ItemTemplate).main_roll_rules:
		if rule.quality_id == &"bronze":
			main.append(ItemRolledValue.create(&"", rule.stat_id, rule.kind, rule.minimum))
	while items.inventory(character).size() < V101ProfileItems.PACK_CAPACITY:
		items = items.stage_admit(character, template_id, &"bronze", main, [], diag)
	candidate.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	candidate["characters"][String(character)].merge(V101ItemWireCodec.encode_location(items, character), true)
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert(saved.succeeded() and diag.is_valid(), saved.diagnostics.summary() + diag.summary())


func _in_area(game: MvpGame, area_id: StringName) -> bool:
	return game.app_state == MvpGame.AppState.RUNNING and game.director.run.area_id == area_id


func _cleared(game: MvpGame, area_id: String) -> bool:
	return bool(game._v101.loop_world()["areas"][area_id]["cleared"])
