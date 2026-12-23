extends RefCounted
## One whole area conquest through the same calls the live composition makes: the rewarded
## W2 runtime, CombatSession with the area's builder, the director, the idle player source,
## weapon auto-cast and the phase-5 reward publisher. No damage or reward is injected.

const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY

var session := CombatSession.new()
var director := ConquestDirector.new(session)
var content: AreaRunContent
var runtime: V101ProfileRuntime
var player: ActorRef
var rewards: Array[Dictionary] = []
## enemy definition id -> deaths rewarded
var kills: Dictionary = {}
var errors: PackedStringArray = []
var wave_clear_ticks: Array[int] = []
var boss_spawn_tick := -1
var conquest_tick := -1
var lowest_hp_pct := 100
var duplicate_rewards := -1
var start_level := 1
var _rng := RandomNumberGenerator.new()
var _checkpoint_due := false


static func guard(test: GutTest) -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and suffix.length() == 12 and suffix.is_valid_hex_number() \
		and expected.is_absolute_path() and actual == expected and actual.get_file() == name
	test.assert_true(safe, "Use only the pinned runner's disposable save namespace.")
	if not safe:
		return false
	var empty := not DirAccess.dir_exists_absolute(DIRECTORY) or DirAccess.get_files_at(DIRECTORY).is_empty()
	test.assert_true(empty, "Existing save: " + DIRECTORY)
	return empty


## Only call after guard() succeeded.
static func clean() -> void:
	for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME, ProfileSaveStore.TEMP_NAME]:
		if FileAccess.file_exists(DIRECTORY + name):
			DirAccess.remove_absolute(DIRECTORY + name)


## A fresh profile raised to `level` with all earned points spent in `spread` shares.
func _init(area_id: StringName, level: int, spread: Dictionary, run_seed: int = 11,
		start_wave: int = 1) -> void:
	start_level = level
	content = AreaRunContent.for_area(area_id)
	var diag := ValidationResult.new()
	var setup := V101W2RewardComposer.create_mastery_candidate(diag)
	setup.initialize(run_seed)
	var weapon: StringName = setup.inventory_ids()[0]
	if not setup.menu_loadout(&"equip", weapon, setup.revision(), true, diag):
		errors.append("equip: " + diag.summary())
	var candidate := setup.snapshot()
	var row: Dictionary = candidate["characters"][String(setup.selected_id())]
	row["level"] = level
	row["exp"] = 0
	var points := AttributeAllocation.earned_for(level, AttributeAllocation.BASE)
	var allocations := {"str": 0, "agi": 0, "vit": 0, "int": 0}
	var spent := 0
	for id: StringName in spread:
		@warning_ignore("integer_division")
		var share: int = points * int(spread[id]) / 100
		allocations[String(id)] = share
		spent += share
	row["earned_attribute_points"] = points
	row["attribute_allocations"] = allocations
	row["unspent_attribute_points"] = points - spent
	_outfit(candidate, setup.selected_id())
	var saved := setup.bound_store().save_snapshot(SaveSnapshot.create(candidate))
	if not saved.succeeded():
		errors.append("save: " + saved.diagnostics.summary())
	runtime = V101W2RewardComposer.create_mastery_candidate(diag)
	runtime.initialize(run_seed)
	var attempt := runtime.reserve_attempt(runtime.revision(), true, diag)
	_rng.seed = hash("%d|%d|loot" % [run_seed, attempt])
	director.report_error = func(message: String) -> void: errors.append(message)
	if not session.start(attempt, run_seed, diag, runtime.selected_id(), content.enemy_builder):
		errors.append("start: " + diag.summary())
	director.configure_area(content)
	var paired := runtime.playtest_binding(diag, session.attempt_id())
	var spawn := paired.player_spawn(runtime.selected_id(), int(runtime.selected_row()["level"]),
		session.arena().player_start)
	player = session.register_player(spawn, null, diag)
	var policy: StringName = &"w1_wand" if paired.actions[0].delivery_kind == ActionDef.PROJECTILE else &"warrior"
	session.bind_player_source(IdlePlayerSourceFactory.create(policy, player.duplicate_ref(), diag))
	session.phase5_pre_spawn.connect(_on_pre_spawn)
	session.stepped.connect(_on_stepped)
	director.conquest_event.connect(_on_conquest_event)
	director.begin(player, run_seed, start_wave)
	session.host().set_weapon_active_autocast(player, func() -> bool:
		return director.run.phase == ConquestRun.Phase.WAVE)
	if not diag.is_valid():
		errors.append(diag.summary())


## Measurement seam: change the saved candidate (items, mastery) before the attempt starts.
func _outfit(_candidate: Dictionary, _character: StringName) -> void:
	pass


func _on_pre_spawn(result: StepResult) -> void:
	if director.run.phase != ConquestRun.Phase.WAVE:
		return
	director.regenerate_player_if_due(V101W1BattleContent.BASE_HP_REGEN_PER_60_WAVE_TICKS)
	var died: Array[StringName] = []
	for event: SimEvent in result.events:
		if event.type == SimEvent.ACTOR_DIED and not event.actor.equals(player):
			died.append(director.reward_metadata(event.actor).get("profile_id", &""))
	if died.is_empty():
		return
	var diag := ValidationResult.new()
	var batch := runtime.apply_conquest_rewards(result, director, player, content.leveling_table, _rng, diag)
	if not diag.is_valid():
		errors.append("reward: " + diag.summary())
	for id: StringName in died:
		kills[id] = kills.get(id, 0) + 1
	rewards.append_array(batch)
	if duplicate_rewards < 0 and not batch.is_empty():
		# The same committed deaths can never be claimed twice.
		duplicate_rewards = runtime.apply_conquest_rewards(result, director, player,
			content.leveling_table, _rng, diag).size()


func _on_conquest_event(event: ConquestEvent) -> void:
	if event.type == ConquestEvent.WAVE_COMPLETED:
		wave_clear_ticks.append(session.host().tick())
		runtime.note_retired_reward_scope(event, director)
		_checkpoint_due = true
	elif event.type == ConquestEvent.CONQUEST_COMPLETED:
		conquest_tick = session.host().tick()


func _on_stepped(_result: StepResult) -> void:
	if _checkpoint_due:
		_checkpoint_due = false
		var saved := runtime.checkpoint_current()
		if not saved.succeeded():
			errors.append("checkpoint: " + saved.diagnostics.summary())


## Steps until conquest, failure, the tick budget or `waves` cleared waves (0: no limit).
func run(max_ticks: int, waves: int = 0) -> void:
	while (conquest_tick < 0 and not director.is_failed() and errors.is_empty()
			and session.host().tick() < max_ticks and (waves == 0 or wave_clear_ticks.size() < waves)):
		session.step()
		var state := session.host().actor_state(player)
		if state != null:
			@warning_ignore("integer_division")
			var pct := state.hp() * 100 / state.max_hp()
			lowest_hp_pct = mini(lowest_hp_pct, pct)
		if boss_spawn_tick < 0 and director.boss_driver.is_active():
			boss_spawn_tick = session.host().tick()


func row() -> Dictionary:
	return runtime.selected_row()


func dispose() -> void:
	director.detach()
	session.dispose()
