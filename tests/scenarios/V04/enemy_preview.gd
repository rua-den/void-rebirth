extends Node2D
## V04 preview harness. Drives a real EnemyLayer with synthetic snapshots and resolved rows at
## 20 ticks per second. Mode comes from the first user argument after `--`:
## showcase (default), enrage, crowd. Add `plain` to use the flat VoidTokens.STONE_FLOOR.
## Debug fixture only: not normal progression evidence.

const FloorArt = preload("res://game/presentation/environment/arena_floor_art.gd")
const TICK: float = 0.05
const GEN: int = 1

var _layer: EnemyLayer
var _rig: StickmanRig
var _mode: String = "showcase"
var _plain: bool = false
var _time: float = 0.0
var _tick: int = 0
var _accum: float = 0.0
var _actors: Dictionary = {}
var _prev_actor_pos: Dictionary = {}
var _plan: Array[Dictionary] = []
var _enraged_sent: bool = false


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_mode = args[0]
	_plain = args.has("plain")
	RenderingServer.set_default_clear_color(VoidTokens.STONE_DEEP)
	var world := Node2D.new()
	world.position = Vector2(960.0, 640.0)
	add_child(world)
	var bounds := Rect2(-940.0, -520.0, 1880.0, 780.0)
	if _plain:
		var rect := ColorRect.new()
		rect.color = VoidTokens.STONE_FLOOR
		rect.position = bounds.position
		rect.size = bounds.size
		world.add_child(rect)
	else:
		var floor_art: Node2D = FloorArt.new()
		world.add_child(floor_art)
		floor_art.call("set_bounds", bounds)
	_layer = EnemyLayer.new()
	world.add_child(_layer)
	_rig = StickmanRig.new()
	_rig.configure(ActorRef.create(GEN, 900), &"warrior")
	_rig.set_display_scale(2.0)
	_rig.position = Vector2(-860.0, 0.0)
	world.add_child(_rig)
	match _mode:
		"enrage":
			_build_enrage()
		"crowd":
			_build_crowd()
		_:
			_build_showcase()
	_step_sim()


func layer() -> EnemyLayer:
	return _layer


func _spawn(id: int, profile: StringName, pos: Vector2, hp: int = 100) -> void:
	_actors[id] = {"profile": profile, "pos": pos, "hp": hp, "vel": Vector2.ZERO}


func _build_showcase() -> void:
	var slots: Array = [[&"swarmer", -600.0, 160.0], [&"grunt", -330.0, 80.0], [&"brute", 0.0, 50.0], [&"hollow_warden", 360.0, 45.0]]
	var id: int = 1
	for s: Array in slots:
		_spawn(id, s[0], Vector2(s[1], 0.0))
		_actors[id]["speed"] = s[2]
		id += 1
	for i in 4:
		var n: int = i + 1
		_plan.append({"t": 2.0, "do": "vel", "id": n, "dir": 1.0})
		_plan.append({"t": 6.0, "do": "vel", "id": n, "dir": -1.0})
		_plan.append({"t": 10.0, "do": "vel", "id": n, "dir": 0.0})
		_plan.append({"t": 10.5, "do": "attack", "id": n})
		_plan.append({"t": 12.0, "do": "attack", "id": n})
		_plan.append({"t": 13.5, "do": "hurt", "id": n})
		_plan.append({"t": 15.0, "do": "hurt", "id": n})
		_plan.append({"t": 16.0, "do": "die", "id": n})


func _build_enrage() -> void:
	_spawn(1, &"hollow_warden", Vector2(-80.0, 0.0))
	_actors[1]["speed"] = 45.0
	_plan.append({"t": 2.0, "do": "enrage"})
	_plan.append({"t": 4.5, "do": "attack", "id": 1})
	_plan.append({"t": 6.5, "do": "vel", "id": 1, "dir": 1.0})
	_plan.append({"t": 8.5, "do": "vel", "id": 1, "dir": 0.0})
	_plan.append({"t": 9.0, "do": "hurt", "id": 1})
	_plan.append({"t": 10.0, "do": "die", "id": 1})
	# The four ordinary adds arrive after the transformation.
	for i in 4:
		_plan.append({"t": 3.0, "do": "spawn", "id": 2 + i, "profile": &"swarmer", "x": -420.0 - i * 40.0, "y": 90.0 * (i - 1.5)})


func _build_crowd() -> void:
	var profiles: Array[StringName] = [&"grunt", &"grunt", &"swarmer", &"swarmer", &"swarmer", &"brute", &"grunt", &"swarmer", &"grunt", &"brute", &"swarmer", &"grunt"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4004
	for i in profiles.size():
		var p := Vector2(rng.randf_range(-130.0, 130.0), rng.randf_range(-110.0, 90.0))
		_spawn(i + 1, profiles[i], p, rng.randi_range(25, 100))
		_actors[i + 1]["speed"] = 60.0
		_plan.append({"t": 1.0, "do": "goto", "id": i + 1, "to": Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-90.0, 70.0))})
	for i in 12:
		_plan.append({"t": 3.5 + i * 0.2, "do": "hurt", "id": i + 1})
		_plan.append({"t": 4.0 + i * 0.3, "do": "attack", "id": i + 1})
	_plan.append({"t": 7.0, "do": "die", "id": 6})
	_plan.append({"t": 7.0, "do": "die", "id": 2})


func _process(delta: float) -> void:
	_accum += delta
	while _accum >= TICK:
		_accum -= TICK
		_time += TICK
		var rows: Array[Dictionary] = _run_plan()
		_step_sim()
		if not rows.is_empty():
			_layer.apply_events(rows)
	_layer.present_frame(_accum / TICK)


func _run_plan() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for item: Dictionary in _plan:
		if item.get("fired", false) or _time < float(item["t"]):
			continue
		item["fired"] = true
		var id: int = int(item.get("id", 0))
		match String(item["do"]):
			"vel":
				_actors[id]["vel"] = Vector2(float(item["dir"]) * float(_actors[id]["speed"]), 0.0)
			"goto":
				var to: Vector2 = item["to"]
				var d: Vector2 = to - Vector2(_actors[id]["pos"])
				_actors[id]["vel"] = d.normalized() * float(_actors[id]["speed"])
				_actors[id]["stop_at"] = to
			"spawn":
				_spawn(id, item["profile"], Vector2(float(item["x"]), float(item["y"])))
			"attack":
				rows.append(_row(SimEvent.ATTACK_HIT, id, 900))
			"hurt":
				rows.append(_row(SimEvent.ATTACK_HIT, 900, id))
			"die":
				var pos: Vector2 = _actors[id]["pos"]
				_actors.erase(id)
				var row: Dictionary = {"type": SimEvent.ACTOR_DIED, "generation": GEN, "actor_id": id, "actor_position": pos}
				rows.append(row)
			"enrage":
				_layer.set_boss_enraged(true)
	return rows


func _row(kind: StringName, actor_id: int, target_id: int) -> Dictionary:
	var row: Dictionary = {"type": kind, "generation": GEN, "actor_id": actor_id, "target_id": target_id}
	if _actors.has(target_id):
		row["target_position"] = _actors[target_id]["pos"]
	elif target_id == 900:
		row["target_position"] = _rig.position
	return row


func _step_sim() -> void:
	_tick += 1
	var snap := SimulationSnapshot.new()
	snap.generation = GEN
	snap.tick = _tick
	snap.running = true
	for id: int in _actors:
		var a: Dictionary = _actors[id]
		var pos: Vector2 = a["pos"] + Vector2(a["vel"]) * TICK if _time > 0.0 else a["pos"]
		if a.has("stop_at") and pos.distance_to(a["stop_at"]) < float(a.get("speed", 60.0)) * TICK:
			pos = a["stop_at"]
			a["vel"] = Vector2.ZERO
			a.erase("stop_at")
		a["pos"] = pos
		var c := CombatantSnapshot.new()
		c.team = Combatant.Team.ENEMY
		c.actor = ActorSnapshot.create(ActorRef.create(GEN, id), a["profile"], &"", pos, int(a["hp"]), 100, 0.0)
		snap.actors.append(c)
	_layer.render(snap, true)
