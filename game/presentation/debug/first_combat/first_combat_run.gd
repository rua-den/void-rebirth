class_name FirstCombatRun
extends RefCounted
## DEMO1 scene logic (no Node): one combat run for a chosen class driven by the F07
## ConquestDirector (30 waves + boss, then farm). Player death -> FAILED (D02: no auto-respawn);
## retry() restarts the same wave with a new attempt. Kills and hit distances are tallied from
## session `stepped` events.

const CLASS_WARRIOR: StringName = &"warrior"
const CLASS_MAGE: StringName = &"mage"
const RUN_SEED: int = 20261213

var session := CombatSession.new()
var class_id: StringName = CLASS_WARRIOR
var attempt_id: int = 0
var kills: int = 0
var dead: bool = false
var max_player_distance: float = 0.0
var hit_distance_sum: float = 0.0
var player_hits: int = 0
var player: ActorRef = ActorRef.none()
var failed: bool = false
## Debug option (default 30, boss on the last wave); never acceptance evidence.
var conquest_wave_count: int = WaveFixture.FINAL_WAVE
var start_wave: int = 1
var player_max_hp: int = 0
var director: ConquestDirector = ConquestDirector.new(session)


func begin(p_class_id: StringName) -> bool:
	return _start(p_class_id, false)


## R retry: after a failure restart the SAME wave with a new attempt; otherwise a fresh run.
func retry() -> bool:
	return _start(class_id, director.is_failed())


func _start(p_class_id: StringName, keep_wave: bool) -> bool:
	class_id = p_class_id
	attempt_id += 1
	kills = 0
	dead = false
	failed = false
	max_player_distance = 0.0
	hit_distance_sum = 0.0
	player_hits = 0
	var diagnostics := ValidationResult.new()
	if session.stepped.is_connected(_on_stepped):
		session.stepped.disconnect(_on_stepped)
	if not session.start(attempt_id, RUN_SEED, diagnostics):
		push_error("FirstCombatRun: start failed: %s" % diagnostics.summary())
		failed = true
		return false
	var spawn: ActorSpawn = ActorSpawn.from_fixture(class_id, Combatant.Team.PLAYER, Vector2.ZERO)
	player = session.register_player(spawn, null, diagnostics)
	if player.is_none():
		push_error("FirstCombatRun: player failed: %s" % diagnostics.summary())
		failed = true
		return false
	var source: IntentSource = _make_controller(diagnostics)
	if source == null:
		push_error("FirstCombatRun: controller failed: %s" % diagnostics.summary())
		failed = true
		return false
	session.host().add_source(source)
	session.stepped.connect(_on_stepped)
	var me: CombatantSnapshot = player_snapshot()
	player_max_hp = 0 if me == null else me.actor.max_hp
	if keep_wave:
		director.retry(player)
	else:
		director.begin(player, RUN_SEED, start_wave, conquest_wave_count)
	if not director.conquest_event.is_connected(_on_conquest_event):
		director.conquest_event.connect(_on_conquest_event)
	return true


func stop() -> void:
	if session.stepped.is_connected(_on_stepped):
		session.stepped.disconnect(_on_stepped)
	session.stop()
	director.detach()
	if director.conquest_event.is_connected(_on_conquest_event):
		director.conquest_event.disconnect(_on_conquest_event)


## Headless/test step through the same path as the clock adapter.
func step() -> StepResult:
	return session.step()


func player_snapshot() -> CombatantSnapshot:
	return session.snapshot().find(player)


func mean_hit_distance() -> float:
	return 0.0 if player_hits == 0 else hit_distance_sum / float(player_hits)


func overlay_text(time_scale: int, paused: bool) -> String:
	var snap: SimulationSnapshot = session.snapshot()
	var me: CombatantSnapshot = snap.find(player)
	var hp_text: String = "0/%d" % player_max_hp if me == null else "%d/%d" % [me.actor.hp, me.actor.max_hp]
	var lines: Array[String] = [
		"Class: %s   Tick: %d   Kills: %d   HP: %s   x%d%s" % [
			String(class_id).capitalize(), snap.tick, kills, hp_text, time_scale, "  PAUSED" if paused else ""
		],
		"1 Warrior  2 Mage  R retry  Space pause  F speed",
		director.hud_text(),
	]
	if failed:
		lines.append("RUN FAILED TO START - see Output for diagnostics")
	if dead:
		lines.append("FAILED - R retry (Esc to quit)")
	return "\n".join(lines)


func _make_controller(diagnostics: ValidationResult) -> IntentSource:
	if class_id == CLASS_MAGE:
		return MageController.create(player, Vector2.ZERO, null, diagnostics)
	return WarriorController.create(player, Vector2.ZERO, null, diagnostics)


func _on_conquest_event(event: ConquestEvent) -> void:
	if event.type == ConquestEvent.RUN_FAILED:
		dead = true


func _on_stepped(result: StepResult) -> void:
	for event: SimEvent in result.events:
		if event.type == SimEvent.ATTACK_HIT and event.actor.equals(player):
			var snap: SimulationSnapshot = session.snapshot()
			var me: CombatantSnapshot = snap.find(player)
			var target: CombatantSnapshot = snap.find(event.other_actor)
			if me != null and target != null:
				hit_distance_sum += me.actor.position.distance_to(target.actor.position)
				player_hits += 1
		elif event.type == SimEvent.ACTOR_DIED:
			if not event.actor.equals(player):
				kills += 1
	var me_now: CombatantSnapshot = session.snapshot().find(player)
	if me_now != null:
		max_player_distance = maxf(max_player_distance, me_now.actor.position.length())
