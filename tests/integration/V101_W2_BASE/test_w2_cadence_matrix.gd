extends GutTest
## W2 matched-tick regression.  This uses the approved production reward
## catalog and the shared SimulationHost directly; it does not inject the
## historical scene fixtures or pass a launch-mode argument to Godot.

const WINDOW_TICKS: int = 192
const FAMILIES: Array[StringName] = [&"sword", &"slingshot", &"wand", &"gloves", &"dagger"]
const FRAME_PATTERNS := [
	[1.0 / 60.0],
	[1.0 / 30.0],
	[1.0 / 120.0],
	[1.0 / 60.0, 1.0 / 60.0, 1.0 / 30.0, 1.0 / 15.0, 1.0 / 20.0, 1.0 / 12.0],
]
const FRAME_NAMES := ["60Hz", "30Hz", "120Hz", "bounded-jitter"]


func _assert_isolated_no_arg_profile() -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().replace("\\", "/").trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().replace("\\", "/").trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and suffix.length() == 12 \
		and suffix.is_valid_hex_number() and expected.is_absolute_path() and actual == expected \
		and actual.get_file() == name
	assert_true(safe, "W2 cadence must run in the disposable bootstrap profile.")
	assert_true(OS.get_cmdline_user_args().is_empty(), "Cadence proof is a host-only GUT run with no user args.")
	if not safe:
		return false
	for directory: String in [ProfileSaveStore.V101_DIRECTORY, "user://saves/"]:
		var empty := not DirAccess.dir_exists_absolute(directory) or DirAccess.get_files_at(directory).is_empty()
		assert_true(empty, "No production or legacy save may leak into cadence proof: " + directory)
		if not empty:
			return false
	return true


func _enemy(at: Vector2) -> ActorSpawn:
	var target := V101W1BattleContent.enemy_spawn(&"grunt", at, 1)
	target.radius = 1.0
	target.profile.base.max_hp = 1000000
	return target


func _new_case(family: StringName, action_index: int) -> Dictionary:
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	assert_not_null(policy, diag.summary())
	if policy == null:
		return {}
	var loadout := policy.compile_loadout(family, 1, AttributeAllocation.new(), [], [], [], diag)
	assert_not_null(loadout, diag.summary())
	if loadout == null or loadout.actions.size() <= action_index:
		return {}
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 61, &"char_1", true), diag.summary())
	var player := host.register_actor(loadout.player_spawn(&"char_1", 1, Vector2.ZERO), diag)
	var target := host.register_actor(_enemy(Vector2(24.0, 0.0)), diag)
	assert_true(diag.is_valid() and not player.is_none() and not target.is_none(), diag.summary())
	if not diag.is_valid() or player.is_none() or target.is_none():
		host.stop()
		return {}
	var action := loadout.actions[action_index]
	assert_eq(host.submit_attack(AttackIntent.create(1, player, target, action.action_id)), &"")
	return {"host": host, "player": player, "target": target, "action": action}


func _fingerprint(host: SimulationHost, result: StepResult) -> String:
	var actors: Array[String] = []
	for body: CombatantSnapshot in host.snapshot().actors:
		var actor := body.actor
		actors.append("%d:%s:%d:%d:%s:%d" % [actor.actor.actor_id, actor.actor.label(), int(body.team), actor.hp, actor.position, actor.max_hp])
	var events: Array[String] = []
	for event: SimEvent in result.events:
		events.append("%d:%s:%d:%d:%d:%s:%s:%s" % [event.tick, event.type, event.actor.actor_id,
			event.other_actor.actor_id, event.impact_index, event.action_def_id, event.origin_family_id,
			str(event.applied_damage)])
	var rejects: Array[String] = []
	for rejection: IntentRejection in result.rejections:
		rejects.append("%d:%s:%s" % [rejection.sequence, rejection.actor.label(), rejection.code])
	return "%d|%s|%s|%s" % [host.tick(), ";".join(actors), ";".join(events), ";".join(rejects)]


func _run_cell(family: StringName, action_index: int, speed: int, pattern: Array) -> Array[String]:
	var setup := _new_case(family, action_index)
	if setup.is_empty():
		return []
	var host: SimulationHost = setup.host
	var chosen_player: ActorRef = setup["player"] as ActorRef
	var chosen_target: ActorRef = setup["target"] as ActorRef
	var chosen_action: ActionDef = setup["action"] as ActionDef
	var trace: Array[String] = []
	var witness := {"accepted_start": false, "positive_damage": false, "rejection_count": 0}
	var host_ref: WeakRef = weakref(host)
	host.stepped.connect(func(result: StepResult) -> void:
		for rejection: IntentRejection in result.rejections:
			witness["rejection_count"] = int(witness["rejection_count"]) + 1
		for event: SimEvent in result.events:
			if (event.type == SimEvent.ACTION_STARTED and event.actor.equals(chosen_player)
					and event.other_actor.equals(chosen_target) and event.action_def_id == chosen_action.action_id):
				witness["accepted_start"] = true
			if (event.type == SimEvent.ATTACK_HIT and event.actor.equals(chosen_player)
					and event.other_actor.equals(chosen_target) and event.action_def_id == chosen_action.action_id
					and event.applied_damage > 0):
				witness["positive_damage"] = true
		var observed_host := host_ref.get_ref() as SimulationHost
		if observed_host != null:
			trace.append(_fingerprint(observed_host, result)))
	var adapter := SimulationClockAdapter.new()
	adapter.bind_host(host)
	assert_true(adapter.set_time_scale(speed, true), "%s %dx accepts W1 playback scale" % [family, speed])
	var frame := 0
	while host.tick() < WINDOW_TICKS and frame < 10000:
		adapter.advance_frame(pattern[frame % pattern.size()])
		frame += 1
	assert_eq(host.tick(), WINDOW_TICKS, "%s %dx matched final tick" % [family, speed])
	assert_eq(trace.size(), WINDOW_TICKS, "%s %dx emitted one record per tick" % [family, speed])
	assert_true(bool(witness["accepted_start"]), "%s %dx accepted the chosen player action START against its registered target" % [family, speed])
	assert_true(bool(witness["positive_damage"]), "%s %dx dealt positive damage from the chosen player action to its registered target" % [family, speed])
	assert_eq(int(witness["rejection_count"]), 0, "%s %dx produced no intent rejections" % [family, speed])
	host.stop()
	adapter.free()
	return trace


func test_w2_production_loadouts_match_at_each_authoritative_tick_across_speed_and_frame_cadence() -> void:
	if not _assert_isolated_no_arg_profile():
		return
	for family: StringName in FAMILIES:
		var action_count := 2
		for action_index: int in action_count:
			var reference := _run_cell(family, action_index, 1, FRAME_PATTERNS[0])
			assert_eq(reference.size(), WINDOW_TICKS, "%s action %d reference trace" % [family, action_index])
			if reference.size() != WINDOW_TICKS:
				continue
			for speed: int in [1, 2, 3, 4]:
				for pattern_index: int in FRAME_PATTERNS.size():
					var observed := _run_cell(family, action_index, speed, FRAME_PATTERNS[pattern_index])
					assert_eq(observed, reference, "%s action %d %s at %dx" % [family, action_index, FRAME_NAMES[pattern_index], speed])
