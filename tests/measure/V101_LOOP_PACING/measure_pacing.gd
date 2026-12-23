extends GutTest
## Pacing measurement (P1-WP13), not a regression test; it is registered in no suite. A bot plays the
## live rewarded game from a new profile at 1x until Level 30 and the Area 03 boss clear, or until
## LIMIT. Time is simulated game time (60 steps a second) plus a fixed charge per menu visit.
## Only player commands are used: no damage, XP, item or save edit is injected.
##
## The player it models visits the menu when attribute points are waiting (at most every
## VISIT_GAP), or when the Pack is nearly full: spends points half primary half VIT, equips better
## gear, salvages the rest, claims bounties and opens chests.
##
## One wrapper per family, named case_<family>.gd. VOID_PACING_SEED picks the seed (default 11).
## Results are "PACING|..." lines in the log.

const Rig = preload("res://tests/integration/V101_LOOP_AREA_RUNTIME/area_rig.gd")
const PRIMARY: Dictionary = {&"sword": &"str", &"slingshot": &"agi", &"wand": &"int",
	&"gloves": &"str", &"dagger": &"agi"}
const LIMIT := 5 * 60 * 3600
const VISIT_GAP := 5 * 3600
const VISIT_COST := 20 * 60
const QUALITY: Dictionary = {&"bronze": 0, &"silver": 1, &"gold": 2}

var _game: MvpGame
var _runtime: V101ProfileRuntime
var _family: StringName
var _ticks := 0
var _visited := 0
var _visits := 0
var _deaths := {}
var _kills := {}
var _level := 1
var _cleared := {}


func test_measure() -> void:
	_family = StringName((get_script() as Script).resource_path.get_file().get_basename().trim_prefix("case_"))
	if not Rig.guard(self):
		return
	var diag := ValidationResult.new()
	_runtime = V101W2RewardComposer.create_rank1_candidate(diag)
	assert_not_null(_runtime, diag.summary())
	var seeded := OS.get_environment("VOID_PACING_SEED")
	_runtime.initialize(11 if seeded.is_empty() else seeded.to_int())
	_game = MvpGame.new(null, AreaCatalog.live(), null, Callable(), _runtime)
	assert_true(_game.host_loop())
	assert_true(_game.initialize().has_profile())
	_game.clock().set_process(false)
	_game.event_published.connect(_on_event)
	for id: StringName in _runtime.inventory_ids():
		if _template(id).weapon_family_id == _family:
			_game.equip(id, _runtime.revision())
			break
	assert_eq(_runtime.weapon_family(), _family)
	assert_true(_game.start_run(_runtime.revision()).accepted)
	var done := false
	var limit := LIMIT if OS.get_environment("VOID_PACING_MINUTES").is_empty() \
		else OS.get_environment("VOID_PACING_MINUTES").to_int() * 3600
	while _ticks < limit and not done:
		if _game.app_state == MvpGame.AppState.RUNNING:
			_game.step()
		_ticks += 1
		_game.advance_loop(1.0 / 60.0)
		if _ticks % 60 == 0:
			done = _observe()
			if _wants_menu():
				_visit()
	var row := _runtime.selected_row()
	print("PACING|end|%s|%s|min=%.1f|level=%d|visits=%d|deaths=%s|cleared=%s" % [_family,
		"done" if done else "limit", _minutes(), int(row["level"]), _visits, _deaths, _cleared])
	_game.session.dispose()
	Rig.clean()


func _minutes() -> float:
	return _ticks / 3600.0


func _observe() -> bool:
	var row := _runtime.selected_row()
	if int(row["level"]) != _level:
		_level = int(row["level"])
		print("PACING|level|%s|%d|min=%.1f|area=%s|wave=%d|farm=%s|deaths=%s|kills=%s" % [_family, _level, _minutes(),
			_game.loop.state.area_id, _game.director.run.wave, _game.director.run.farm, _deaths, _kills])
	var areas: Dictionary = _runtime.loop_world()["areas"]
	for id: String in areas:
		if areas[id]["cleared"] and not _cleared.has(id):
			_cleared[id] = snappedf(_minutes(), 0.1)
			print("PACING|clear|%s|%s|min=%.1f|level=%d" % [_family, id, _minutes(), _level])
	return _level >= AttributeAllocation.BASE_CAP and _cleared.has("area_03")


func _on_event(event: Dictionary) -> void:
	var area := String(_game.loop.state.area_id)
	if event.get("type") == String(ConquestEvent.RUN_FAILED):
		_deaths[area] = int(_deaths.get(area, 0)) + 1
	elif event.get("type") == "enemy_reward":
		_kills[area] = int(_kills.get(area, 0)) + 1


func _wants_menu() -> bool:
	if _game.app_state != MvpGame.AppState.RUNNING or _ticks - _visited < VISIT_GAP:
		return false
	return int(_runtime.selected_row()["unspent_attribute_points"]) > 0 or _runtime.inventory_ids().size() >= 25


func _visit() -> void:
	if _game.director.run.phase != ConquestRun.Phase.INTERMISSION:
		return
	if not _game.return_to_menu().accepted:
		return
	_visits += 1
	_ticks += VISIT_COST
	_visited = _ticks
	var hero := _runtime.selected_id()
	for bounty: Dictionary in _bounties()["active"]:
		if bounty["state"] == "complete":
			_game.bounty_command(&"claim", bounty["bounty_id"], hero, _runtime.revision())
	for chest: Dictionary in _bounties()["chest_queue"]:
		_game.bounty_command(&"open_chest", chest["chest_id"], hero, _runtime.revision())
	var turn := 0
	while int(_runtime.selected_row()["unspent_attribute_points"]) > 0 and turn < 200:
		_game.allocate_base_attribute(PRIMARY[_family] if turn % 2 == 0 else &"vit", hero, _runtime.revision())
		turn += 1
	for id: StringName in _runtime.inventory_ids():
		var slot := _template(id).slot_id
		if slot == &"weapon" and _template(id).weapon_family_id != _family:
			continue
		var held := StringName(_runtime.equipped_items().get(slot, &""))
		if held == &"" or _score(id) > _score(held):
			_game.equip(id, _runtime.revision())
	for id: StringName in _runtime.inventory_ids():
		var asked := _game.request_pack_salvage(id, hero, _runtime.revision())
		if asked.accepted:
			_game.confirm_pack_salvage(asked["action_id"])
	# Push the newest open area; after a fallback the Director's farm area stays selected.
	var target := &"area_01"
	var world: Dictionary = _runtime.loop_world()
	for id: String in world["area_unlocks"]:
		target = StringName(id)
	for id: StringName in [&"area_03", &"area_02"]:
		if _game.select_area(id).accepted:
			target = id
			break
	_game.select_area(target)
	var started := _game.start_run(_runtime.revision())
	assert_true(started.accepted, str(started))


func _bounties() -> Dictionary:
	return _runtime._stored_row()["loop"]["bounties"].duplicate(true)


func _template(id: StringName) -> V101ItemTemplate:
	return _runtime._catalog[_runtime.item(id).template_id()]


func _score(id: StringName) -> int:
	var stored := _runtime.item(id)
	var total: int = QUALITY.get(stored.quality_id(), 3) * 1000000
	for main: ItemRolledValue in stored.main_stats():
		total += main.value
	return total
