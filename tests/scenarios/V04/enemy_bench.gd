extends Node2D
## Enemy render benchmark and capture harness (windowed, real renderer). Debug fixture only.
## Args after `--`: out=<dir> tag=<label> counts=30,60,100 frames=180 shots=1
## Writes <out>/<tag>_perf.json and PNG captures of each enemy type plus a crowd.

const TICK: float = 0.05
const GEN: int = 1
const TYPES: Array[StringName] = [&"swarmer", &"grunt", &"brute", &"hollow_warden"]

var _layer: EnemyLayer
var _world: Node2D
var _actors: Dictionary = {}
var _tick: int = 0
var _out: String = ""
var _tag: String = "run"
var _counts: Array[int] = [30, 60, 100]
var _frames: int = 180
var _shots: bool = true
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		if kv.size() < 2:
			continue
		match kv[0]:
			"out": _out = kv[1]
			"tag": _tag = kv[1]
			"frames": _frames = int(kv[1])
			"shots": _shots = kv[1] == "1"
			"counts":
				_counts.clear()
				for c: String in kv[1].split(","):
					_counts.append(int(c))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.set_default_clear_color(VoidTokens.STONE_DEEP)
	_world = Node2D.new()
	add_child(_world)
	_run.call_deferred()


func _fresh_layer(world_pos: Vector2, zoom: float) -> void:
	if _layer != null:
		_layer.queue_free()
		await get_tree().process_frame
	_actors.clear()
	_world.position = world_pos
	_world.scale = Vector2(zoom, zoom)
	_layer = EnemyLayer.new()
	_world.add_child(_layer)
	_tick = 0


func _spawn(id: int, profile: StringName, pos: Vector2) -> void:
	_actors[id] = {"profile": profile, "pos": pos, "vel": Vector2.ZERO}


func _step(move: bool) -> void:
	_tick += 1
	var snap := SimulationSnapshot.new()
	snap.generation = GEN
	snap.tick = _tick
	snap.running = true
	for id: int in _actors:
		var a: Dictionary = _actors[id]
		if move:
			if _tick % 40 == 1:
				a["vel"] = Vector2.from_angle(_rng.randf() * TAU) * 55.0
			a["pos"] = a["pos"] + Vector2(a["vel"]) * TICK
		var c := CombatantSnapshot.new()
		c.team = Combatant.Team.ENEMY
		c.actor = ActorSnapshot.create(ActorRef.create(GEN, id), a["profile"], &"", a["pos"], 80, 100, 0.0)
		snap.actors.append(c)
	_layer.render(snap, true)


func _frame(move: bool, accum_ref: Array) -> void:
	accum_ref[0] += get_process_delta_time()
	while accum_ref[0] >= TICK:
		accum_ref[0] -= TICK
		_step(move)
	_layer.present_frame(accum_ref[0] / TICK)


func _count_nodes(n: Node) -> int:
	var total: int = 1
	for c: Node in n.get_children():
		total += _count_nodes(c)
	return total


func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var size: Vector2i = img.get_size()
	img.save_png("%s/%s_%s_%dx%d.png" % [_out, _tag, name, size.x, size.y])


func _run() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var report: Dictionary = {"tag": _tag, "viewport": [size.x, size.y], "renderer": RenderingServer.get_video_adapter_name(), "runs": []}
	var acc: Array = [0.0]
	if _shots and _out != "":
		var zoom: float = size.y / 300.0
		# Single type close-ups: all four types on one board, idle then mid-attack/hurt.
		await _fresh_layer(Vector2(size.x * 0.5, size.y * 0.72), zoom)
		for i in TYPES.size():
			_spawn(i + 1, TYPES[i], Vector2((i - 1.5) * 105.0, 0.0))
		_step(false)
		await get_tree().create_timer(0.8).timeout
		await _shot("types_idle")
		_layer.apply_events([
			{"type": SimEvent.ATTACK_HIT, "generation": GEN, "actor_id": 2, "target_id": 3, "target_position": Vector2(0.0, 0.0)},
			{"type": SimEvent.ATTACK_HIT, "generation": GEN, "actor_id": 4, "target_id": 1, "target_position": Vector2(-157.0, 0.0)}])
		await get_tree().create_timer(0.12).timeout
		await _shot("types_combat")
		_layer.set_boss_enraged(true)
		await get_tree().create_timer(1.2).timeout
		await _shot("types_enrage")
		# Crowd at normal game scale.
		await _fresh_layer(Vector2(size.x * 0.5, size.y * 0.55), size.y / 720.0)
		_rng.seed = 77
		for i in 40:
			_spawn(i + 1, [&"swarmer", &"grunt", &"swarmer", &"brute"][i % 4], Vector2(_rng.randf_range(-380.0, 380.0), _rng.randf_range(-170.0, 170.0)))
		_step(false)
		for k in 30:
			await get_tree().process_frame
			_frame(true, acc)
		await _shot("crowd40")
	for n: int in _counts:
		await _fresh_layer(Vector2(size.x * 0.5, size.y * 0.55), size.y / 720.0)
		_rng.seed = 9
		for i in n:
			var t: StringName = &"grunt"
			var r: int = i % 10
			if r < 5: t = &"swarmer"
			elif r < 8: t = &"grunt"
			elif r < 10: t = &"brute"
			_spawn(i + 1, t, Vector2(_rng.randf_range(-420.0, 420.0), _rng.randf_range(-200.0, 200.0)))
		_step(false)
		for k in 40:
			await get_tree().process_frame
			_frame(true, acc)
		var frame_t: Array[float] = []
		var proc_t: Array[float] = []
		var calls: float = 0.0
		var prims: float = 0.0
		var views: Array[EnemyView] = []
		for c: Node in _layer.get_children():
			if c is EnemyView:
				views.append(c)
				c.set_process(false)
		var cpu_t: Array[float] = []
		var last: int = Time.get_ticks_usec()
		for k in _frames:
			await get_tree().process_frame
			var now: int = Time.get_ticks_usec()
			frame_t.append(float(now - last) / 1000.0)
			last = now
			var c0: int = Time.get_ticks_usec()
			_frame(true, acc)
			var dt: float = get_process_delta_time()
			for v: EnemyView in views:
				v._process(dt)
			cpu_t.append(float(Time.get_ticks_usec() - c0) / 1000.0)
			proc_t.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		var f: float = float(_frames)
		report["runs"].append({
			"enemies": n, "nodes": _count_nodes(_layer), "frame_ms_median": snappedf(_median(frame_t), 0.01),
			"frame_ms_p95": snappedf(_pct(frame_t, 0.95), 0.01), "enemy_cpu_ms_median": snappedf(_median(cpu_t), 0.01),
			"draw_calls": snappedf(calls / f, 0.1), "primitives": snappedf(prims / f, 1.0)})
	if _out != "":
		var file := FileAccess.open("%s/%s_perf.json" % [_out, _tag], FileAccess.WRITE)
		file.store_string(JSON.stringify(report, "  "))
		file.close()
	print("BENCH ", JSON.stringify(report))
	get_tree().quit()


func _pct(values: Array[float], q: float) -> float:
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	return sorted[clampi(int(float(sorted.size() - 1) * q), 0, sorted.size() - 1)]


func _median(values: Array[float]) -> float:
	return _pct(values, 0.5)
