extends GutTest
## P0-WP01 game path: real W2 profile runtime and MvpGame facade. STR allocated through the
## facade command changes authoritative stats and hit damage; Base growth reaches the read
## model; Lv.1 with 0 points equals the zero-growth, zero-rule baseline; a family swap
## recomputes once at the commit boundary. Disposable fixture saves only.

const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
var _owns: bool = false
var _games: Array[MvpGame] = []


func _guard() -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and suffix.length() == 12 and suffix.is_valid_hex_number() \
		and expected.is_absolute_path() and actual == expected and actual.get_file() == name
	assert_true(safe, "Use only the pinned runner's disposable save namespace.")
	if not safe:
		return false
	for path: String in [DIRECTORY, V101W2PlaytestPolicy.SAVE_DIRECTORY, ProfileSaveStore.V101_DIRECTORY, "user://saves/"]:
		var empty := not DirAccess.dir_exists_absolute(path) or DirAccess.get_files_at(path).is_empty()
		assert_true(empty, "Existing save: " + path)
		if not empty:
			return false
	_owns = true
	return true


func _wipe() -> void:
	for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME, ProfileSaveStore.TEMP_NAME]:
		if FileAccess.file_exists(DIRECTORY + name):
			DirAccess.remove_absolute(DIRECTORY + name)


func after_each() -> void:
	for game: MvpGame in _games:
		game.session.dispose()
	_games.clear()
	if not _owns:
		return
	_wipe()
	_owns = false


func _build(level: int) -> Dictionary:
	_wipe()  # Each call is a fresh disposable profile (the guard proved the namespace is ours).
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_approved(diag)
	assert_not_null(runtime, diag.summary())
	if runtime == null:
		return {}
	var game := MvpGame.new(null, null, null, Callable(), runtime)
	_games.append(game)
	assert_true(game.initialize().has_profile())
	game.clock().set_process(false)
	var equip := game.equip(&"item_1", runtime.revision())
	assert_true(equip.get("accepted", false), str(equip))
	if level > 1:
		var candidate := runtime.snapshot()
		var row: Dictionary = candidate["characters"][String(runtime.selected_id())]
		var points := AttributeAllocation.earned_for(level, AttributeAllocation.BASE)
		row["level"] = level
		row["earned_attribute_points"] = points
		row["unspent_attribute_points"] = points
		var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
		assert_true(saved.succeeded(), saved.diagnostics.summary())
		# The saved snapshot is the cold boundary: reopen through a fresh runtime/game.
		game.session.dispose()
		_games.erase(game)
		var reopened := V101W2RewardComposer.create_approved(diag)
		assert_not_null(reopened, diag.summary())
		runtime = reopened
		game = MvpGame.new(null, null, null, Callable(), runtime)
		_games.append(game)
		assert_true(game.initialize().has_profile())
		game.clock().set_process(false)
	return {"game": game, "runtime": runtime}


func _allocate(game: MvpGame, runtime: V101ProfileRuntime, attribute: StringName, count: int) -> void:
	for i: int in count:
		var result := game.allocate_base_attribute(attribute, runtime.selected_id(), runtime.revision())
		assert_true(result.get("accepted", false), str(result))


func _start(game: MvpGame, runtime: V101ProfileRuntime) -> ActorRef:
	var result := game.start_run(runtime.revision())
	assert_true(result.get("accepted", false), str(result))
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	return game.director.player if result.get("accepted", false) else null


## First real Sword normal hit by the hero on a fixture foe placed beside it.
func _first_hit(game: MvpGame, hero: ActorRef) -> int:
	var host := game.session.host()
	game.step()
	var bodies: Dictionary = host.get("_combatants")
	var sources: Array[IntentSource] = host.get("_sources")
	for source: IntentSource in sources.duplicate():
		if source is EnemyChaseSource:
			sources.erase(source)
	var target := ActorRef.none()
	for snap: CombatantSnapshot in host.snapshot().actors:
		if snap.team == Combatant.Team.ENEMY and target.is_none():
			target = snap.actor.actor
	assert_false(target.is_none())
	if target.is_none():
		return -1
	var foe: Combatant = bodies[target.actor_id]
	foe.position = (bodies[hero.actor_id] as Combatant).position + Vector2(24.0, 0.0)
	for ignored: int in 240:
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if event.type == SimEvent.ATTACK_HIT and event.actor.equals(hero) and event.other_actor.equals(target):
				return event.amount
	fail_test("No genuine hero hit reached the fixture foe.")
	return -1


func _baseline_stats(level: int, rows: Array[TypedStatContribution]) -> StatBlock:
	var diag := ValidationResult.new()
	return StatCalculator.calculate_v101(V101W1BattleContent.base_profile(), 1, rows, diag) if level == 1 else null


func test_level_one_zero_points_is_byte_identical_to_zero_growth_baseline() -> void:
	if not _guard():
		return
	var built := _build(1)
	if built.is_empty():
		return
	var game: MvpGame = built.game
	var runtime: V101ProfileRuntime = built.runtime
	var hero := _start(game, runtime)
	if hero == null:
		return
	var diag := ValidationResult.new()
	var loadout := runtime.playtest_binding(diag)
	assert_not_null(loadout, diag.summary())
	var expected := _baseline_stats(1, loadout.rows)
	var actual := game.session.host().actor_state(hero).final_stats()
	for id: StringName in StatRegistry.INTEGER_IDS:
		assert_eq(actual.get_integer(id), expected.get_integer(id), String(id))
	assert_eq(actual.move_speed, expected.move_speed)


func test_allocated_str_through_facade_raises_stats_read_model_and_authoritative_hit() -> void:
	if not _guard():
		return
	var base_built := _build(5)
	if base_built.is_empty():
		return
	var g0: MvpGame = base_built.game
	var r0: V101ProfileRuntime = base_built.runtime
	var hero0 := _start(g0, r0)
	if hero0 == null:
		return
	var stats0: StatBlock = g0.session.host().actor_state(hero0).final_stats()
	var model0: Dictionary = g0.get_read_model().stats
	var hit0: int = _first_hit(g0, hero0)
	g0.session.dispose()
	_games.erase(g0)
	# Growth alone: Lv.5 is Lv.1 + 4 steps of (+8 HP, +1 PATK, +1 MATK) over the same items.
	var one := _build(1)
	var one_game: MvpGame = one.game
	var one_runtime: V101ProfileRuntime = one.runtime
	var h1 := _start(one_game, one_runtime)
	var stats1: StatBlock = one_game.session.host().actor_state(h1).final_stats()
	assert_eq(stats0.max_hp, stats1.max_hp + 32)
	assert_eq(stats0.physical_atk, stats1.physical_atk + 4)
	assert_eq(stats0.magic_atk, stats1.magic_atk + 4)
	assert_eq(int(model0.max_hp), stats0.max_hp, "Read model reflects level-up growth HP.")
	assert_eq(int(model0.physical_atk), stats0.physical_atk, "Read model reflects level-up growth ATK.")
	one_game.session.dispose()
	_games.erase(one_game)

	var built := _build(5)
	var game: MvpGame = built.game
	var runtime: V101ProfileRuntime = built.runtime
	_allocate(game, runtime, &"str", 10)
	var hero := _start(game, runtime)
	if hero == null:
		return
	var stats: StatBlock = game.session.host().actor_state(hero).final_stats()
	assert_eq(stats.physical_atk, stats0.physical_atk + 10 * 2 + 10 * 1, "STR 2 class + 1 Sword family per point.")
	assert_eq(stats.max_hp, stats0.max_hp)
	assert_eq(int(game.get_read_model().stats.physical_atk), stats.physical_atk)
	var hit: int = _first_hit(game, hero)
	assert_gt(hit0, 0)
	assert_gt(hit, hit0, "Authoritative hit damage increases with the allocated point (not only HUD).")


func test_family_swap_recomputes_once_at_the_commit_boundary() -> void:
	if not _guard():
		return
	var built := _build(5)
	if built.is_empty():
		return
	var game: MvpGame = built.game
	var runtime: V101ProfileRuntime = built.runtime
	_allocate(game, runtime, &"str", 10)
	var hero := _start(game, runtime)
	if hero == null:
		return
	var state: ActorCombatState = game.session.host().actor_state(hero)
	var sword := state.final_stats().physical_atk
	var request := game.request_live_weapon_swap(game.live_weapon_swap_view(&"item_3"))
	assert_true(request.get("accepted", false), str(request))
	for ignored: int in 100:
		if runtime.weapon_family() == &"wand":
			break
		game.step()
	assert_eq(runtime.weapon_family(), &"wand")
	var wand: StatBlock = state.final_stats()
	# Wand scales INT: STR keeps only its class +2 per point; the Sword item/family bonus leaves.
	assert_lt(wand.physical_atk, sword)
	assert_eq(wand.magic_atk, runtime.playtest_binding(ValidationResult.new()).final_stats.magic_atk)
	var again := state.final_stats().physical_atk
	game.step()
	assert_eq(state.final_stats().physical_atk, again, "No further recompute after the commit boundary.")
