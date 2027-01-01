extends GutTest
## Rank II/III wave 5 measurement, not a regression test; it is registered in no suite. Mockup
## fixtures only, in the disposable save namespace of tools/bootstrap/check.py. The real rewarded
## game plays at 1x with no input after the start; nothing is injected during combat.
##
## VOID_R23_MODE=rift: a Lv.150 Rank II character in Tier IV starts the Rift at floor 11 and
##   plays until floor 20 is cleared or it dies, once per profession (or per family with
##   VOID_R23_FAMILIES=all) and per floor 20 boss.
## VOID_R23_MODE=farm: one Area 08 farm per case of VOID_R23_CASES, each
##   "class:level:tier:placed(0|1):seed", for VOID_R23_MINUTES of game time. Rank II.
## Other variables: VOID_R23_CLASSES, VOID_R23_QUALITY (bronze is minimum rolls, silver and
## gold are maximum rolls), VOID_R23_BOSSES (area ids), VOID_R23_MASTERY (rift only: mastery level
## of the weapon family, default 0). Results are "R23|..." lines.

const Rig = preload("res://tests/integration/V101_LOOP_AREA_RUNTIME/area_rig.gd")
const Fixture = preload("res://tests/support/v101_rank_fixture.gd")
const Rift = preload("res://game/application/composition/v101_rift.gd")
const HERO: StringName = &"char_1"
const RIFT_LIMIT := 60 * 60 * 30

var _game: MvpGame
var _runtime: V101ProfileRuntime
var _deaths := 0
var _kills := 0
var _first_death := -1
var _ticks := 0


func test_measure() -> void:
	if not Rig.guard(self):
		return
	match OS.get_environment("VOID_R23_MODE"):
		"rift":
			_measure_rift()
		"farm":
			_measure_farm()
		_:
			assert_true(false, "Set VOID_R23_MODE to rift or farm.")


func _env(name: String, fallback: String) -> PackedStringArray:
	var value := OS.get_environment(name)
	return (fallback if value.is_empty() else value).split(",", false)


func _open() -> void:
	var diag := ValidationResult.new()
	_runtime = V101W2RewardComposer.create_rank1_candidate(diag)
	assert_not_null(_runtime, diag.summary())
	_game = MvpGame.new(null, AreaCatalog.live(), null, Callable(), _runtime)
	assert_true(_game.host_loop())
	_runtime.offline.utc_now = func(): return 1900000000
	assert_true(_game.initialize().has_profile())
	_game.clock().set_process(false)
	_game.event_published.connect(_on_event)


## Writes the built character over a fresh profile and reopens on it.
func _character(spec: Dictionary, run_seed: int) -> bool:
	Rig.clean()
	_open()
	var diag := ValidationResult.new()
	var data := Fixture.build(_game, spec, diag)
	assert_true(diag.is_valid(), diag.summary())
	if data.is_empty():
		_game.session.dispose()
		return false
	data["characters"][String(HERO)]["run_seed"] = run_seed
	var saved := _game.profile_store.save_snapshot(SaveSnapshot.create(data))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	_game.session.dispose()
	_open()
	_deaths = 0
	_kills = 0
	_first_death = -1
	_ticks = 0
	return saved.succeeded()


func _on_event(event: Dictionary) -> void:
	if event.get("type") == String(ConquestEvent.RUN_FAILED):
		_deaths += 1
		if _first_death < 0:
			_first_death = _ticks
	elif event.get("type") == "enemy_reward":
		_kills += 1


func _hp_pct() -> int:
	if _game.session.host() == null:
		return 100
	var state := _game.session.host().actor_state(_game._player)
	@warning_ignore("integer_division")
	return 100 if state == null else state.hp() * 100 / state.max_hp()


## One run seed per floor 20 boss: the seed decides which area's boss stands there.
func _boss_seeds() -> Dictionary:
	var out := {}
	var seed := 1
	while out.size() < AreaCatalog.AREA_IDS.size() and seed < 10000:
		var area := Rift.boss_area({"character_id": String(HERO), "run_seed": seed}, 20)
		if not out.has(area):
			out[area] = seed
		seed += 1
	return out


func _measure_rift() -> void:
	var seeds := _boss_seeds()
	var quality := StringName(_env("VOID_R23_QUALITY", "bronze")[0])
	var all := OS.get_environment("VOID_R23_FAMILIES") == "all"
	for class_id: String in _env("VOID_R23_CLASSES", "warrior,archer,wizard,brawler,assassin"):
		var families := V101ClassCatalog.families(StringName(class_id))
		for family: StringName in (families if all else families.slice(0, 1)):
			for boss: String in _env("VOID_R23_BOSSES", ",".join(PackedStringArray(AreaCatalog.AREA_IDS))):
				_rift_run(StringName(class_id), family, StringName(boss), int(seeds[StringName(boss)]), quality)


func _rift_run(class_id: StringName, family: StringName, boss: StringName, run_seed: int,
		quality: StringName) -> void:
	var spec := {"rank": &"rank_2", "level": 150, "tier": 4, "class": class_id, "family": family,
		"fragments": 10, "floor": 10, "quality": quality,
		"mastery": _env("VOID_R23_MASTERY", "0")[0].to_int()}
	if not _character(spec, run_seed):
		return
	var started := _game.start_rift(11, _runtime.revision())
	assert_true(started.accepted, "%s %s" % [started, _game.last_message])
	_game.clock().set_process(false)
	var floor_id := 11
	var lowest := 100
	while started.accepted and _ticks < RIFT_LIMIT and _game.app_state == MvpGame.AppState.RUNNING \
			and int(_runtime.selected_row()["rift"]["best_floor"]) < 20:
		floor_id = _game._rift.floor_id
		_game.step()
		_ticks += 1
		if _ticks % 10 == 0 and _game.app_state == MvpGame.AppState.RUNNING:
			lowest = mini(lowest, _hp_pct())
	var row := _runtime.selected_row()
	var won := int(row["rift"]["best_floor"]) >= 20
	print("R23|rift|%s|%s|%s|mastery=%d|boss=%s|%s|floor=%d|min=%.1f|low_hp=%d" % [class_id, family,
		quality, spec.mastery, boss,
		"WIN" if won else ("DEAD" if _game.app_state != MvpGame.AppState.RUNNING else "LIMIT"),
		20 if won else floor_id, _ticks / 3600.0, lowest])
	_game.session.dispose()
	Rig.clean()


func _measure_farm() -> void:
	var minutes := _env("VOID_R23_MINUTES", "10")[0].to_int()
	var quality := StringName(_env("VOID_R23_QUALITY", "bronze")[0])
	for case: String in _env("VOID_R23_CASES", "warrior:80:3:1:11"):
		var part := case.split(":")
		var spec := {"rank": &"rank_2", "level": part[1].to_int(), "tier": part[2].to_int(),
			"class": StringName(part[0]), "fragments": 3, "placed": part[3] == "1", "quality": quality}
		if not _character(spec, part[4].to_int()):
			continue
		assert_true(_game.select_area(&"area_08").accepted, _game.last_message)
		var started := _game.start_run(_runtime.revision())
		assert_true(started.accepted, "%s %s" % [started, _game.last_message])
		_game.clock().set_process(false)
		var before := _progress()
		var running := 0
		var areas := {}
		while started.accepted and _ticks < minutes * 3600:
			if _game.app_state == MvpGame.AppState.RUNNING:
				_game.step()
				running += 1
			_ticks += 1
			_game.advance_loop(1.0 / 60.0)
			if _ticks % 600 == 0:
				areas[String(_game.selected_area_id)] = true
		var after := _progress()
		var gained: float = (after[1] - before[1]) / 100.0
		print("R23|farm|%s|minutes=%d|xp=%.0f|xp_per_hour=%.0f|level=%d>%d|kills=%d|deaths=%d|first_death_s=%s|up=%.0f%%|areas=%s" % [
			case, minutes, gained, gained * 60.0 / minutes, before[0], after[0], _kills, _deaths,
			"-" if _first_death < 0 else str(_first_death / 60), running * 100.0 / _ticks, areas.keys()])
		_game.session.dispose()
		Rig.clean()


## [level, EXP earned since Level 1 on the Rank II table in x100 points].
func _progress() -> Array:
	var row := _runtime.selected_row()
	var table := ExpFixtureData.for_rank(ExpFixtureData.w1_table(), StringName(row["rank_id"]))
	var total := int(row["exp"]) + int(row.get("exp_reserve", 0))
	for level: int in range(1, int(row["level"])):
		total += table.exp_to_next(level)
	return [int(row["level"]), total]
