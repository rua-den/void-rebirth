extends SceneTree
## Focused independent repro for rua-den/void-rebirth PR #2, e1235ccbdba41a9475f718ad2b9e0e0334622ac3.
## Run against an imported checkout, with Godot 4.7.2 and a disposable user-data root.
## godot --headless --path . --script /absolute/path/to/void_w1_regression_probe.gd
## Exit 1 means a regression was observed. Exit 2 means the fixture failed.
## The v2 fixture uses a fresh subdirectory. It leaves the two synthetic save states
## or their quarantine output there for inspection. No gameplay input is needed.

var failures: int = 0
var invalid_setup: bool = false


func _initialize() -> void:
	_check_save_boundary()
	_check_targeting(0.0)
	_check_targeting(10.0)
	print("PROBE END failures=%d invalid_setup=%s" % [failures, invalid_setup])
	quit(2 if invalid_setup else (1 if failures else 0))


func _check_save_boundary() -> void:
	var folder := "user://saves_v101/w1_probe_%s/" % Crypto.new().generate_random_bytes(12).hex_encode()
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(folder)):
		invalid_setup = true
		return
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101({}, diag, folder)
	if store == null or not diag.is_valid():
		invalid_setup = true
		return
	var p := V101ProfileSaveCodec.new_profile()
	p.next_character_counter = 3
	p.characters["char_1"] = V101ProfileSaveCodec.new_character("char_1", 123)
	p.characters["char_2"] = V101ProfileSaveCodec.new_character("char_2", 456)
	for selected: String in ["char_1", "char_2"]:
		p.last_character_id = selected
		if not store.save_snapshot(SaveSnapshot.create(p)).succeeded():
			invalid_setup = true
			return
	var primary := folder + ProfileSaveStore.FILE_NAME
	var backup := folder + ProfileSaveStore.BACKUP_NAME
	var prior := store.load_snapshot()
	if prior.snapshot == null or prior.snapshot.duplicate_data() != p or not FileAccess.file_exists(backup):
		invalid_setup = true
		return
	var hashes := [FileAccess.get_sha256(primary), FileAccess.get_sha256(backup)]
	var game := MvpGame.new(store)
	var init := game.initialize()
	game.session.dispose()
	var reopened := ProfileSaveStore.create_v101({}, diag, folder).load_snapshot()
	var intact := reopened.snapshot != null and reopened.snapshot.duplicate_data() == p
	var preserved := FileAccess.file_exists(primary) and FileAccess.file_exists(backup)
	if preserved:
		preserved = hashes == [FileAccess.get_sha256(primary), FileAccess.get_sha256(backup)]
	print("SAVE init=%s reopen=%s latest=%s both_preserved=%s folder=%s files=%s" % [
		init.status, reopened.status, intact, preserved, folder, DirAccess.get_files_at(folder)])
	# A facade that explicitly rejects an unsupported format before any I/O is safe.
	# Successful v2 gameplay initialization needs a separate end-to-end acceptance test.
	if not intact or not preserved:
		failures += 1


func _spawn(host: SimulationHost, player: bool, x: float, radius: float) -> ActorRef:
	var stats := StatBlock.create(1000, 132, 32)
	stats.magic_atk = 100
	stats.magic_def = 15
	stats.attack_speed = 10000
	stats.cast_speed = 10000
	stats.projectile_speed = 10000
	var action := ActionDef.new()
	action.action_id = &"wand_probe" if player else &"sword_probe"
	action.origin_family_id = &"wand" if player else &"sword"
	action.cooldown_group = action.action_id
	action.windup_ticks = 12
	action.recovery_ticks = 18
	action.cooldown_ticks = 30
	action.range_units = 90.0 if player else 30.0
	if player:
		action.damage_channel = DamageRequest.MAGIC
		action.delivery_kind = ActionDef.PROJECTILE
		action.speed_channel = StatRegistry.CAST_SPEED
		action.projectile_speed_units_s = 300.0
		action.projectile_expiry_ticks = 60
		action.projectile_hit_radius = 8.0
	var spec := ActorSpawn.new()
	spec.team = Combatant.Team.PLAYER if player else Combatant.Team.ENEMY
	spec.position = Vector2(x, 0.0)
	spec.radius = radius
	spec.definition_id = &"probe"
	spec.profile = ClassStatProfile.create(&"probe", &"w1", stats, StatBlock.new())
	spec.action_definitions = [action]
	spec.normal_action_id = action.action_id
	var diag := ValidationResult.new()
	var actor := host.register_actor(spec, diag)
	if actor == null or not diag.is_valid():
		invalid_setup = true
		print("SPAWN ", diag.summary())
	return actor


func _check_targeting(radius: float) -> void:
	var host := SimulationHost.new()
	if not host.start(1, ValidationResult.new(), 9, &"char_1", true):
		invalid_setup = true
		return
	var player := _spawn(host, true, 0.0, 0.0)
	var far_target := _spawn(host, false, 95.0, radius)
	if invalid_setup:
		host.stop()
		return
	host.add_source(MageController.create(player, Vector2.ZERO))
	host.step()
	var near_target := _spawn(host, false, 60.0, 10.0)
	if invalid_setup:
		host.stop()
		return
	var near_hits := 0
	var rejected := 0
	for i in 120:
		var result := host.step()
		for e: SimEvent in result.events:
			if e.type == SimEvent.ATTACK_HIT and e.other_actor.equals(near_target):
				near_hits += 1
		for r: IntentRejection in result.rejections:
			if r.code == IntentRejection.OUT_OF_REACH or r.diagnostics.has_code(IntentRejection.OUT_OF_REACH):
				rejected += 1
	var far_hp := host.actor_state(far_target).hp() if host.actor_state(far_target) != null else 0
	var near_hp := host.actor_state(near_target).hp() if host.actor_state(near_target) != null else 0
	print("REACH radius=%d near_hits=%d range_rejections=%d hp_far=%d hp_near=%d" % [
		int(radius), near_hits, rejected, far_hp, near_hp])
	if near_hits != 4 or rejected != 0 or far_hp != 1000 or near_hp != 660:
		failures += 1
	host.stop()
