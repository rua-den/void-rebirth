extends Node2D
## V09 preview harness: drives FxLayer with synthetic resolved rows over the real ArenaView.
## Run: <engine> --path . res://game/presentation/fx/fx_preview.tscn  (add --write-movie for frames).
## Timeline (seconds): 0.3-2.6 Warrior volley, kills, reward, level-up; 3.2-4.6 Mage bolts and a
## rejected-loot cue; 5.2-8.4 enemy claws, boss enrage, same-step player/boss death; 9.0-10.6
## 4x burst. Rows are synthetic: no simulation runs here.

const GEN: int = 1
const ATTEMPT: int = 1
const CHAR: StringName = &"preview"

var _view: ArenaView = ArenaView.new()
var _fx: FxLayer = FxLayer.new()
var _label: Label = Label.new()
var _t: float = 0.0
var _tick: int = 0
var _event_id: int = 0
var _fired: Dictionary = {}
var _pos: Dictionary = {}
var _stage: String = ""
var _burst_peak: int = 0


func _ready() -> void:
	var size: Vector2 = get_viewport_rect().size
	_view.position = size * 0.5
	_view.scale = Vector2.ONE * 1.5
	add_child(_view)
	_fx.name = "FxLayer"
	_view.add_child(_fx)
	var layer := CanvasLayer.new()
	add_child(layer)
	_label.position = Vector2(24.0, 18.0)
	_label.add_theme_font_size_override("font_size", 22)
	layer.add_child(_label)
	_set_stage_one()


func _process(delta: float) -> void:
	_t += delta
	_run(0.3, func() -> void: _volley_hit(2, 14))
	_run(0.5, func() -> void: _volley_hit(3, 9))
	_run(0.7, func() -> void: _volley_hit(2, 21))
	_run(0.9, func() -> void: _volley_hit(4, 33))
	_run(1.1, func() -> void: _emit([_hit(1, 3, 12), _hit(1, 2, 18), _death(3)]))
	_run(1.5, func() -> void: _emit([_hit(1, 2, 25), _death(2)]))
	_run(1.62, func() -> void: _fx.apply_reward({"type": "enemy_reward", "attempt_id": ATTEMPT, "session_generation": GEN, "character_id": String(CHAR), "spawn_id": "w1c1s0", "exp": 24, "loot_status": "admitted", "loot_template_id": "iron_sword"}))
	_run(2.2, func() -> void: _fx.apply_reward({"type": "level_up", "attempt_id": ATTEMPT, "session_generation": GEN, "character_id": String(CHAR), "level": 5}))
	_run(3.0, _set_stage_two)
	_run(3.3, func() -> void: _emit([_hit(1, 2, 17)]))
	_run(3.55, func() -> void: _emit([_hit(1, 3, 22)]))
	_run(3.8, func() -> void: _emit([_hit(1, 2, 31), _hit(1, 3, 12)]))
	_run(4.1, func() -> void: _emit([_hit(1, 3, 44), _death(3)]))
	_run(4.3, func() -> void: _fx.apply_reward({"type": "enemy_reward", "attempt_id": ATTEMPT, "session_generation": GEN, "character_id": String(CHAR), "spawn_id": "w1c1s1", "exp": 9, "loot_status": "rejected", "loot_template_id": "ember_ring"}))
	_run(5.0, _set_stage_three)
	_run(5.3, func() -> void: _emit([_hit(2, 1, 11)]))
	_run(5.5, func() -> void: _emit([_hit(3, 1, 7), _hit(1, 9, 40)]))
	_run(6.0, func() -> void: _fx.apply_reward({"type": "boss_enraged", "attempt_id": ATTEMPT, "session_generation": GEN, "character_id": String(CHAR), "event_id": 3, "tick": 90, "wave": 5, "cycle": 1, "identity": "preview"}))
	_run(6.4, func() -> void: _emit([_hit(1, 9, 58)]))
	_run(7.4, func() -> void: _emit([_hit(9, 1, 66), _death(9), _death(1)]))
	_run(9.0, _begin_burst)
	if _t >= 9.0 and _t < 10.6:
		_burst()
	_burst_peak = maxi(_burst_peak, _fx.live_count())
	_label.text = "%s   live=%d  cap=%d  peak=%d  t=%.2f" % [_stage, _fx.live_count(), _fx.effective_capacity(), _burst_peak, _t]


func _run(at: float, action: Callable) -> void:
	if _t >= at and not _fired.has(at):
		_fired[at] = true
		action.call()


func _snapshot(player_class: StringName, entries: Array[Array]) -> void:
	var snapshot := SimulationSnapshot.new()
	snapshot.generation = GEN
	snapshot.tick = _tick
	snapshot.running = true
	_pos.clear()
	for entry: Array in entries:
		var combatant := CombatantSnapshot.new()
		var id: int = entry[0]
		var definition: StringName = entry[1]
		var at: Vector2 = entry[2]
		combatant.team = Combatant.Team.PLAYER if id == 1 else Combatant.Team.ENEMY
		combatant.radius = 16.0
		var hp: int = 100
		combatant.actor = ActorSnapshot.create(ActorRef.create(GEN, id), player_class if id == 1 else definition, CHAR, at, hp, 100, 60.0)
		snapshot.actors.append(combatant)
		_pos[id] = at
	_view.render(snapshot)


func _set_stage_one() -> void:
	_stage = "WARRIOR melee"
	_fx.bind_player(1, &"warrior")
	_snapshot(&"warrior", [[1, &"warrior", Vector2(-330, 40)], [2, &"grunt", Vector2(-230, 40)], [3, &"swarmer", Vector2(-250, 120)], [4, &"brute", Vector2(-150, -40)]])


func _set_stage_two() -> void:
	_stage = "MAGE cast"
	_fx.clear()
	_fx.bind_player(1, &"mage")
	_snapshot(&"mage", [[1, &"mage", Vector2(-120, 40)], [2, &"grunt", Vector2(110, 10)], [3, &"swarmer", Vector2(150, 110)]])


func _set_stage_three() -> void:
	_stage = "ENEMY hits / BOSS enrage + deaths"
	_fx.clear()
	_fx.bind_player(1, &"warrior")
	_fx.bind_boss(9)
	_snapshot(&"warrior", [[1, &"warrior", Vector2(-200, 60)], [2, &"grunt", Vector2(-120, 60)], [3, &"swarmer", Vector2(-130, 130)], [9, &"hollow_warden", Vector2(200, 30)]])


func _begin_burst() -> void:
	_stage = "4x BURST (speed 4)"
	_fx.clear()
	_fx.bind_player(1, &"mage")
	_fx.bind_boss(9)
	_fx.set_presentation_clock(false, 4)
	_snapshot(&"mage", [[1, &"mage", Vector2(-260, 60)], [2, &"grunt", Vector2(-60, 0)], [3, &"swarmer", Vector2(0, 90)], [4, &"brute", Vector2(80, -30)], [9, &"hollow_warden", Vector2(220, 40)]])


func _burst() -> void:
	var rows: Array[Dictionary] = []
	for i: int in 20:
		rows.append(_hit(1, [2, 3, 4, 9][i % 4], 10 + i))
	rows.append(_death([2, 3, 4][_event_id % 3]))
	_emit(rows)


func _volley_hit(target: int, damage: int) -> void:
	_emit([_hit(1, target, damage)])


func _hit(actor: int, target: int, damage: int) -> Dictionary:
	_event_id += 1
	var row: Dictionary = {"type": SimEvent.ATTACK_HIT, "generation": GEN, "attempt_id": ATTEMPT, "character_id": CHAR, "event_id": _event_id, "tick": _tick, "actor_id": actor, "target_id": target, "formula_damage": damage}
	if _pos.has(actor):
		row["actor_position"] = _pos[actor]
		row["actor_position_source"] = &"resolved_snapshot"
	if _pos.has(target):
		row["target_position"] = _pos[target]
		row["target_position_source"] = &"resolved_snapshot"
	return row


func _death(actor: int) -> Dictionary:
	_event_id += 1
	var row: Dictionary = {"type": SimEvent.ACTOR_DIED, "generation": GEN, "attempt_id": ATTEMPT, "character_id": CHAR, "event_id": _event_id, "tick": _tick, "actor_id": actor}
	if _pos.has(actor):
		row["actor_position"] = _pos[actor]
		row["actor_position_source"] = &"last_known_snapshot"
	return row


func _emit(rows: Array) -> void:
	_tick += 1
	var typed: Array[Dictionary] = []
	for row: Variant in rows:
		typed.append(row)
	_fx.apply_events(typed)
