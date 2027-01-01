extends GutTest
const PlaytestTrace = preload("res://game/presentation/telemetry/playtest_trace.gd")
## P0-WP11: the real MVP scene presents many kill/reward waves without leaking nodes, within the
## FX pool cap, and with trace output coalesced. Timings are printed, never asserted (host noise).

const MAIN = preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const STEPS := 1250


## These tests delete profile files in the real reward save directory, so they only
## run when user:// is the pinned runner's disposable root.
func should_skip_script():
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and suffix.length() == 12 and suffix.is_valid_hex_number() \
		and expected.is_absolute_path() and actual == expected and actual.get_file() == name
	return false if safe else "Refusing to run: user:// is not the pinned runner's disposable save root."


func after_each() -> void:
	# Disposable reward-playtest save written by the run; the gate requires a clean root.
	for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME, ProfileSaveStore.TEMP_NAME]:
		if FileAccess.file_exists(V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY + name):
			DirAccess.remove_absolute(V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY + name)


func _kill_all(host: Object, player: Variant) -> void:
	for a: CombatantSnapshot in host.snapshot().actors:
		if a.team == Combatant.Team.ENEMY:
			var body: Variant = host.actor_state(a.actor.actor)
			body.apply_damage(DamageRequest.create_v101(player, a.actor.actor, StatBlock.create(1, body.hp() * 20 + 5000, 0), DamageRequest.PHYSICAL, StatRegistry.BPS))


func _subtree(node: Node) -> int:
	var total := 1
	for child: Node in node.get_children(true):
		total += _subtree(child)
	return total


## Nodes that should stay flat from wave to wave: all of them except what the battle owns right now,
## one body per tracked enemy (live, awaiting its death row, or falling) and one tag per floor drop.
## A body or tag the owner dropped without freeing is no longer tracked, so it counts as a leak.
func _fixed_nodes(enemies: EnemyLayer, loot: Node) -> int:
	var owned: Array = (enemies.get("_views") as Dictionary).values()
	owned.append_array((enemies.get("_limbo") as Dictionary).values())
	owned.append_array(enemies.get("_dying") as Array)
	owned.append_array((loot.get("_tags") as Dictionary).values())
	var total := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for node: Node in owned:
		total -= _subtree(node)
	return total


func test_waves_do_not_leak_nodes_and_stay_within_fx_cap() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	add_child(view)
	var main := MAIN.instantiate() as Control
	main.set_script(Fixture)
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_mastery_candidate(diag)
	assert_not_null(runtime, diag.summary())
	assert_true(bool(main.call("inject_fixture", null, runtime)), diag.summary())
	view.add_child(main)
	await get_tree().process_frame
	# The run starts on full effects and the player flips the setting twice; the enemy layer
	# keeps its cheap cosmetics throughout, so the node plateau below holds in both modes.
	var arena := main.get("_arena_view") as ArenaView
	assert_false(arena.fx_layer().is_reduced(), "full effects by default")
	assert_true(arena.enemy_layer().get("_reduced_cosmetics"), "calm enemies at launch")
	var game: MvpGame = main.get("_game")
	game.equip("item_1", runtime.revision())
	game.start_run(runtime.revision())
	game.clock().set_process(false)
	var host := game.session.host()
	var player := game.director.player
	var src: Array[IntentSource] = host.get("_sources")
	for item: IntentSource in src.duplicate():
		if item is EnemyChaseSource:
			src.erase(item)
	var fx: FxLayer = (main.get("_arena_view") as ArenaView).get("_fx_layer")
	var wave_start := game.director.run.wave
	var settled_nodes := -1
	var peak_live := 0
	var worst_us := 0
	var per_wave := {}
	var loot := main.find_child("FloorLootLayer", true, false)
	assert_not_null(loot)
	var peak_dying := 0
	var peak_tags := 0
	var prints_before := PlaytestTrace.print_calls()
	for i in STEPS:
		if i == STEPS / 3 or i == STEPS * 2 / 3:
			arena.set_reduced_effects(i == STEPS / 3)
			assert_true(arena.enemy_layer().get("_reduced_cosmetics"), "calm enemies after a flip")
		_kill_all(host, player)
		var t := Time.get_ticks_usec()
		game.step()
		worst_us = maxi(worst_us, Time.get_ticks_usec() - t)
		await get_tree().process_frame
		peak_live = maxi(peak_live, fx.live_count())
		peak_dying = maxi(peak_dying, (arena.enemy_layer().get("_dying") as Array).size())
		peak_tags = maxi(peak_tags, (loot.get("_tags") as Dictionary).size())
		var wv: int = game.director.run.wave
		if not per_wave.has(wv):
			per_wave[wv] = _fixed_nodes(arena.enemy_layer(), loot)
	print("PRESENT_PERF per_wave_fixed_nodes=", per_wave)
	settled_nodes = int(per_wave.get(wave_start + 4, -1))
	var end_nodes := _fixed_nodes(arena.enemy_layer(), loot)
	assert_gt(game.director.run.wave, wave_start + 5, "several waves were presented")
	assert_lte(end_nodes, settled_nodes + 4, "node count plateaus after the enemy/UI pools fill (no per-wave leak)")
	var alive: int = host.snapshot().actors.filter(
		func(a: CombatantSnapshot) -> bool: return a.team == Combatant.Team.ENEMY).size()
	assert_lte(arena.enemy_layer().live_count(), alive, "no body outlives its enemy")
	assert_lte(peak_dying, EnemyLayer.MAX_DYING, "falling bodies stay within their cap")
	assert_lte(peak_tags, FloorLoot.CAPACITY, "floor tags stay within the floor cap")
	assert_lte(peak_live, fx.effective_capacity(), "live FX never exceed the data-driven pool cap")
	assert_eq(fx.pool_capacity(), FxLayer.POOL_SIZE)
	var prints := PlaytestTrace.print_calls() - prints_before
	assert_lte(prints, STEPS * 2 + 8, "at most about one trace print per frame (plus frame-less flushes)")
	print("PRESENT_PERF waves=%d fixed_nodes %d->%d peak_dying=%d peak_tags=%d peak_fx=%d worst_step_us=%d trace_prints=%d" % [game.director.run.wave - wave_start, settled_nodes, end_nodes, peak_dying, peak_tags, peak_live, worst_us, prints])
	runtime.bound_store().wait_async()
	view.free()
