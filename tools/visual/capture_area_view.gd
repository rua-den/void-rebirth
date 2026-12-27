extends SceneTree
## Offline tool for the Area 02/03 visuals. Boss telegraphs are driven by the real simulation
## (tests/integration/V101_LOOP_AREA_RUNTIME/area_rig.gd) through the real projection and
## ArenaView; lineups and crowds use synthetic snapshots. Run with APPDATA/LOCALAPPDATA pointed
## at a throwaway folder whose path contains "scratchpad" (the rig writes a profile there).
## Usage: godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##   -s res://tools/visual/capture_area_view.gd -- <out-dir> [lineup|boss|spit|shapes|edge|crowd|cards|bench|frontier ...]

# Loaded at run time: the tool must not compile test or game scripts before autoload-free startup.
var _rig_script: GDScript
var _support: GDScript

var _out: String = ""
var _view: ArenaView
var _size: Vector2 = Vector2.ZERO
var _tag: String = ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		push_error("capture_area_view: needs <out-dir> and a native window")
		quit(2)
		return
	if not ProjectSettings.globalize_path("user://").contains("scratchpad"):
		push_error("capture_area_view: user:// is not a throwaway folder")
		quit(2)
		return
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_rig_script = load("res://tests/integration/V101_LOOP_AREA_RUNTIME/area_rig.gd")
	_support = load("res://tests/unit/V04/enemy_test_support.gd")
	RenderingServer.set_default_clear_color(VoidTokens.STONE_DEEP)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _frames(5)
	_size = root.get_visible_rect().size
	_tag = "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y]
	var modes: PackedStringArray = args.slice(1)
	if modes.is_empty():
		modes = PackedStringArray(["lineup", "boss", "spit", "shapes", "edge", "crowd", "cards", "bench"])
	for mode: String in modes:
		match mode:
			"lineup":
				await _lineup()
			"boss":
				await _boss(&"area_02")
				await _boss(&"area_03")
			"spit":
				await _spit()
			"shapes":
				await _shapes()
			"edge":
				await _edge(&"area_03", &"quarry_colossus", &"v101_quarry_colossus_slam_wide")
				await _edge(&"area_02", &"mire_matron", &"v101_mire_matron_lob_five")
				await _edge(&"area_03", &"quarry_colossus", &"v101_quarry_colossus_slam_wide", 1.0)
			"crowd":
				for area: StringName in [&"area_01", &"area_02", &"area_03"]:
					await _crowd(area, true)
			"cards":
				await _cards()
			"bench":
				await _bench()
			"frontier":
				await _frontier()
	quit(0)


func _new_view(area: StringName) -> void:
	if _view != null:
		_view.free()
	_view = ArenaView.new()
	root.add_child(_view)
	_view.set_static_environment_cache(true)
	_view.set_area(area)
	var extent := _view.arena.half_extents * 2.0
	var zone := Rect2(0.0, 90.0, _size.x, _size.y - 140.0)
	var bounds := Rect2(-extent * 0.5, extent)
	var factor: float = ArenaCameraFit.fit_scale(zone, bounds, 0.5)
	_view.scale = Vector2.ONE * factor
	_view.position = ArenaCameraFit.fit_position(zone, bounds, factor)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _shot(name: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var path := "%s/%s-%s.png" % [_out, name, _tag]
	root.get_texture().get_image().save_png(path)
	print("saved ", path)


func _actor(id: int, profile: StringName, at: Vector2, facing: Vector2 = Vector2.RIGHT, hp: int = 70) -> CombatantSnapshot:
	var c: CombatantSnapshot = _support.actor(id, profile, at, hp, 100)
	c.facing = facing
	return c


func _player(at: Vector2) -> CombatantSnapshot:
	var c: CombatantSnapshot = _support.actor(900, &"warrior", at, 100, 100)
	c.team = Combatant.Team.PLAYER
	return c


func _lineup() -> void:
	for area: StringName in [&"area_01", &"area_02", &"area_03"]:
		_new_view(area)
		var actors: Array[CombatantSnapshot] = [_player(Vector2(-520, 180))]
		var row: Array = [[&"swarmer", -470, -120], [&"grunt", -360, -120], [&"brute", -230, -120],
			[&"spitter", -80, -120], [&"shieldbearer", 60, -120], [&"shieldbearer", 190, -120],
			[&"hollow_warden", -340, 180], [&"mire_matron", 0, 180], [&"quarry_colossus", 340, 180]]
		var id := 1
		for entry: Array in row:
			var facing := Vector2.LEFT if id == 6 else Vector2.RIGHT
			actors.append(_actor(id, entry[0], Vector2(entry[1], entry[2]), facing))
			id += 1
		_view.render(_support.snapshot(actors, 2))
		await _frames(20)
		await _shot("lineup-%s" % area)


func _boss(area: StringName) -> void:
	_rig_script.clean()
	var rig: RefCounted = _rig_script.new(area, 18 if area == &"area_02" else 29, {&"str": 50, &"vit": 50}, 11, 21)
	if not rig.errors.is_empty():
		push_error(str(rig.errors))
		quit(1)
		return
	_new_view(area)
	_view.set_typed_player_family(&"sword")
	var projection := CombatVisualProjection.new()
	var state := {"rows": [], "warning": -1, "impact": -1, "action": "", "seen": {}}
	rig.session.stepped.connect(func(result: StepResult) -> void:
		var snapshot: SimulationSnapshot = rig.session.host().snapshot(true)
		_view.render(snapshot, true)
		var rows := projection.prepare(result, false, snapshot)
		_view.apply_typed_combat_events(rows)
		_view.present_frame(1.0)
		for row: Dictionary in rows:
			if row.has("area_shape") and state["warning"] < 0 and not state["seen"].has(row["action_def_id"]):
				state["seen"][row["action_def_id"]] = true
				state["warning"] = row["area_warning_tick"]
				state["impact"] = row["area_impact_tick"]
				state["action"] = String(row["action_def_id"]))
	var captured := 0
	var limit := 60 * 240
	while captured < 2 and rig.session.host().tick() < limit and rig.errors.is_empty() and not rig.director.is_failed():
		rig.session.step()
		if state["warning"] < 0:
			if rig.session.host().tick() % 4 == 0:
				await process_frame
			continue
		var action: String = state["action"]
		var warning: int = state["warning"]
		var impact: int = state["impact"]
		for mark: Array in [["start", warning + 6], ["middle", (warning + impact) / 2], ["impact", impact + 2], ["after", impact + 70]]:
			while rig.session.host().tick() - 1 < int(mark[1]):
				rig.session.step()
				await process_frame
			await _shot("boss-%s-%s-%s" % [area, action, mark[0]])
		captured += 1
		state["warning"] = -1
	print("boss ", area, " tick ", rig.session.host().tick(), " failed ", rig.director.is_failed(), " captured ", captured, " errors ", rig.errors)
	rig.dispose()
	_rig_script.clean()


## A real Area 02 wave: the first frame with a spitter glob in the air.
func _spit() -> void:
	_rig_script.clean()
	var rig: RefCounted = _rig_script.new(&"area_02", 18, {&"str": 50, &"vit": 50}, 11, 14)
	_new_view(&"area_02")
	_view.set_typed_player_family(&"sword")
	var projection := CombatVisualProjection.new()
	var state := {"release": -1}
	rig.session.stepped.connect(func(result: StepResult) -> void:
		var snapshot: SimulationSnapshot = rig.session.host().snapshot(true)
		_view.render(snapshot, true)
		var rows := projection.prepare(result, false, snapshot)
		_view.apply_typed_combat_events(rows)
		_view.present_frame(1.0)
		for row: Dictionary in rows:
			if row.get("type") == SimEvent.PROJECTILE_RELEASED and row.get("origin_family_id") == &"spitter" and state["release"] < 0 and result.tick > 500:
				state["release"] = result.tick)
	while state["release"] < 0 and rig.session.host().tick() < 6000 and not rig.director.is_failed():
		rig.session.step()
		if rig.session.host().tick() % 4 == 0:
			await process_frame
	for i: int in 16:
		rig.session.step()
		await process_frame
	await _shot("spitter-globs-area_02")
	print("spit release tick ", state["release"])
	rig.dispose()
	_rig_script.clean()


## Every published shape kind through the real projection, mid-warning. No current boss uses
## the cone, line or ring, so these rows are synthetic.
func _shapes() -> void:
	for area: StringName in [&"area_02", &"area_03"]:
		_new_view(area)
		var actors: Array[CombatantSnapshot] = [_player(Vector2(0, 250)), _actor(1, &"mire_matron", Vector2(-20, 290))]
		_view.render(_support.snapshot(actors, 101))
		var shapes: Array[ImpactShape] = [ImpactShape.circle(Vector2(-420, -130), 90.0),
			ImpactShape.circle(Vector2(-150, -130), 40.0).repeated(PackedVector2Array([Vector2.ZERO, Vector2(0, 60), Vector2(0, -60)])),
			ImpactShape.cone(Vector2(-20, -130), Vector2.RIGHT, 170.0, 90.0),
			ImpactShape.line(Vector2(-460, 90), Vector2(1.0, 0.18), 340.0, 46.0),
			ImpactShape.ring(Vector2(330, 40), 70.0, 140.0)]
		var rows: Array[Dictionary] = []
		for i: int in shapes.size():
			var event := SimEvent.create(SimEvent.ACTION_STARTED, i + 1, 100, ActorRef.create(3, 1), ActorRef.create(3, 900), 0, 1, &"c")
			event.typed = true
			event.action_sequence = i + 1
			event.area_shape = shapes[i]
			event.area_warning_tick = 100
			event.area_impact_tick = 160
			var result := StepResult.new()
			result.tick = 100
			result.generation = 3
			result.attempt_id = 1
			result.character_id = &"c"
			result.events.append(event)
			rows.append_array(CombatVisualProjection.resolved_events(result))
		_view.apply_typed_combat_events(rows)
		_view.render(_support.snapshot(actors, 136))
		_view.present_frame(0.0)
		await _frames(4)
		await _shot("shapes-%s" % area)


## The real combat screen (MvpMain, HUD and boss-safe fit) with an area boss against the top
## (side -1) or bottom (1) spawn edge. The live menu cannot enter these areas, so the model and actors are synthetic.
func _edge(area: StringName, boss_id: StringName, action_id: StringName, side: float = -1.0) -> void:
	if _view != null:
		_view.free()
		_view = null
	var route := GDScript.new()
	route.source_code = """extends "res://game/presentation/mvp/mvp_main.gd"
func _launch_user_args() -> PackedStringArray:
	return PackedStringArray()
func _launch_engine_args() -> PackedStringArray:
	return PackedStringArray()
"""
	route.reload()
	var main: Control = (load("res://game/presentation/mvp/mvp_main.tscn") as PackedScene).instantiate()
	main.set_script(route)
	root.add_child(main)
	var game: Object = main.get("_game")
	main.set_process(false)
	game.call("clock").set_process(false)
	await _frames(3)
	var row: Dictionary = AreaBossContent.record(boss_id)
	var at := Vector2(0, side * (330.0 - float(row["radius"])))
	var model: Dictionary = (game.call("get_read_model") as Dictionary).duplicate(true)
	model.merge({"app_state": "RUNNING", "area_id": String(area), "area_name": load("res://game/presentation/environment/area_theme.gd").display_name(area), "run_mode": "CONQUEST", "wave": 21,
		"wave_total": 21, "generation": 3, "attempt_id": 1, "player": {"hp": 700, "max_hp": 900},
		"boss": {"present": true, "definition_id": String(boss_id), "display_name": "",
			"hp": int(row["max_hp"]) * 7 / 10, "max_hp": row["max_hp"], "enraged": false, "position": at}}, true)
	main.call("_on_state_changed", model)
	await _frames(8)
	var view: ArenaView = main.get("_arena_view")
	var actors: Array[CombatantSnapshot] = [_player(at + Vector2(30, -70 * side)), _actor(1, boss_id, at)]
	view.render(_support.snapshot(actors, 101))
	var action: Dictionary = row["actions"][action_id]
	var center: Vector2 = at if action["center_source"] else at + Vector2(30, -70 * side)
	var shape := ImpactShape.circle(center, action["radius"])
	if not (action["offsets"] as Array).is_empty():
		shape = shape.repeated(PackedVector2Array(action["offsets"]))
		shape.facing = Vector2(0, -side)
	var event := SimEvent.create(SimEvent.ACTION_STARTED, 1, 100, ActorRef.create(3, 1), ActorRef.create(3, 900), 0, 1, &"c")
	event.typed = true
	event.action_sequence = 1
	event.action_def_id = action_id
	event.start_tick = 100
	event.release_tick = 160
	event.area_shape = shape
	event.area_warning_tick = 100
	event.area_impact_tick = 160
	var result := StepResult.new()
	result.tick = 100
	result.generation = 3
	result.attempt_id = 1
	result.character_id = &"c"
	result.events.append(event)
	view.apply_typed_combat_events(CombatVisualProjection.resolved_events(result))
	view.render(_support.snapshot(actors, 136))
	view.present_frame(0.0)
	await _frames(4)
	await _shot("edge-%s-%s-%s" % [area, boss_id, "top" if side < 0.0 else "bottom"])
	main.free()


func _crowd_actors(area: StringName, count: int, shift: float) -> Array[CombatantSnapshot]:
	var kinds: Array = {&"area_01": [&"grunt", &"swarmer", &"grunt", &"brute"],
		&"area_02": [&"grunt", &"spitter", &"swarmer", &"brute", &"spitter"],
		&"area_03": [&"grunt", &"shieldbearer", &"swarmer", &"spitter", &"brute", &"shieldbearer"]}[area]
	var actors: Array[CombatantSnapshot] = [_player(Vector2.ZERO)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in count:
		var at := Vector2.from_angle(i * 2.399) * Vector2(1.0, 0.56) * (110.0 + 470.0 * sqrt((i + 1.0) / count))
		actors.append(_actor(i + 1, kinds[i % kinds.size()], at + Vector2(shift, 0.0), -at.normalized(), 40 + rng.randi() % 60))
	return actors


func _crowd(area: StringName, capture: bool) -> void:
	_new_view(area)
	_view.render(_support.snapshot(_crowd_actors(area, 40, 0.0), 1))
	await _frames(20)
	if capture:
		await _shot("crowd-%s" % area)


func _bench() -> void:
	for pass_index: int in 2:
		for area: StringName in [&"area_01", &"area_02", &"area_03"]:
			await _crowd(area, false)
			var tick := 2
			var times: Array[float] = []
			var draws := 0.0
			var last := Time.get_ticks_usec()
			for frame: int in 600:
				if frame % 2 == 0:
					_view.render(_support.snapshot(_crowd_actors(area, 40, 14.0 * sin(tick * 0.08)), tick), true)
					tick += 1
				_view.present_frame(0.5 * (frame % 2))
				await process_frame
				var now := Time.get_ticks_usec()
				times.append((now - last) / 1000.0)
				last = now
				draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			times.sort()
			var total := 0.0
			for value: float in times:
				total += value
			print("bench %s pass %d %s mean_ms %.2f p50_ms %.2f p95_ms %.2f draw_calls %.0f" % [
				_tag, pass_index, area, total / times.size(), times[times.size() / 2], times[int(times.size() * 0.95)], draws / times.size()])


func _frontier() -> void:
	var projections: GDScript = load("res://tests/scenarios/V101_LOOP_AREA_VIEW/support.gd")
	_new_view(&"area_07")
	var canopy: SimulationSnapshot = projections.world(101, [[1, &"weeping_stag", Vector2(120, -150)],
		[2, &"caster", Vector2(240, 80)], [3, &"briar_hart", Vector2(-290, -150)],
		[4, &"charger", Vector2(-195, 90)], [5, &"grunt", Vector2(100, 155)]])
	_view.render(canopy)
	_view.apply_typed_combat_events(projections.started(ImpactShape.outside_circle(Vector2(-350, 115), 80.0),
		1, &"v101_weeping_stag_lament", 100, 160))
	_view.apply_typed_combat_events(projections.started(ImpactShape.circle(Vector2(170, 65), 50.0),
		2, &"v101_caster_sigil", 100, 145, 2))
	canopy.tick = 120
	_view.render(canopy)
	await _shot("canopy-staged-warnings")
	_view.set_reduced_effects(true)
	await _shot("canopy-staged-reduced")

	_new_view(&"area_08")
	var threshold: SimulationSnapshot = projections.world(121, [[1, &"herald_of_the_void", Vector2(100, -104)],
		[2, &"encounter_rift", Vector2(350, 145)], [3, &"rift_keeper", Vector2(-295, 70)],
		[4, &"phaser", Vector2(240, 120)], [5, &"caster", Vector2(290, -150)]])
	threshold.actors[2].summon_due_tick = 338
	threshold.collapse_shape = ImpactShape.outside_rect(Vector2(540, 270))
	threshold.collapse_future_shape = ImpactShape.outside_rect(Vector2(480, 210))
	_view.render(threshold)
	_view.apply_typed_combat_events(projections.started(ImpactShape.circle(Vector2(18, 49), 55),
		1, &"v101_herald_blink", 100, 145))
	_view.present_frame(0.5)
	await _shot("threshold-staged-warnings")
	_view.set_reduced_effects(true)
	await _shot("threshold-staged-reduced")
	await _cards(["area_07", "area_08"])


func _cards(ids: Array[String] = ["area_02", "area_03"]) -> void:
	if _view != null:
		_view.free()
		_view = null
	var picker: GDScript = load("res://game/presentation/screens/world/area_picker.gd")
	var widgets: RefCounted = load("res://game/presentation/ui/shared/ui_widgets.gd").new()
	var column := VBoxContainer.new()
	column.theme = load("res://game/presentation/ui/shared/void_theme.tres") if ResourceLoader.exists("res://game/presentation/ui/shared/void_theme.tres") else null
	column.add_theme_constant_override("separation", 8)
	column.position = Vector2(20, 20)
	column.size = Vector2(460, _size.y - 40)
	root.add_child(column)
	var other := column.duplicate() as VBoxContainer
	other.position = Vector2(500, 20)
	root.add_child(other)
	for id: String in ids:
		var definition := AreaCatalog.shared().find(StringName(id))
		var locked := {"area_id": id, "display_name": "Coming soon", "unlocked": false, "selectable": false, "playable": false}
		if id in ["area_07", "area_08"]:
			var prior := AreaCatalog.shared().find(definition.unlock_requires_area_id)
			locked["lock_reason"] = "Rank I Lv.%d · Defeat %s" % [definition.unlock_min_level, AreaCatalog.boss_display_name(prior.boss_id)]
		column.add_child(picker.build_card(locked, {}, true, widgets, func(_id: StringName) -> void: pass))
		var open := {"area_id": id, "display_name": "Coming soon", "unlocked": true, "selectable": true, "playable": true}
		other.add_child(picker.build_card(open, {"area_id": id, "wave_total": 21}, true, widgets, func(_id: StringName) -> void: pass))
	await _frames(10)
	await _shot("cards")
	column.free()
	other.free()
