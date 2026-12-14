extends Node2D
## Visual QA board for the shared player rig (PREVIEW ONLY, not part of the game loop).
## Boards (pass after `--`): board=motion (default), board=gear. Rigs are driven through the same
## public API the game uses: observe_snapshot positions for locomotion, play_* for events.

const GEAR_COLUMNS: Array[Dictionary] = [
	{"label": "default", "equipment": {}},
	{"label": "rusted_blade", "equipment": {"weapon": {"template_id": "rusted_blade"}}},
	{"label": "iron_falchion", "equipment": {"weapon": {"template_id": "iron_falchion"}}},
	{"label": "warden_edge", "equipment": {"weapon": {"template_id": "warden_edge"}}},
	{"label": "patched_hide", "equipment": {"armor": {"template_id": "patched_hide"}}},
	{"label": "ironbound_mail", "equipment": {"armor": {"template_id": "ironbound_mail"}}},
	{"label": "hollow_plate", "equipment": {"armor": {"template_id": "hollow_plate"}}},
	{"label": "bone_charm", "equipment": {"trinket": {"template_id": "bone_charm"}}},
	{"label": "ember_sigil", "equipment": {"trinket": {"template_id": "ember_sigil"}}},
	{"label": "void_shard", "equipment": {"trinket": {"template_id": "void_shard"}}},
]
const FULL_SETS: Array[Dictionary] = [
	{"label": "tier 1 set", "equipment": {"weapon": {"template_id": "rusted_blade"}, "armor": {"template_id": "patched_hide"}, "trinket": {"template_id": "bone_charm"}}},
	{"label": "tier 2 set", "equipment": {"weapon": {"template_id": "iron_falchion"}, "armor": {"template_id": "ironbound_mail"}, "trinket": {"template_id": "ember_sigil"}}},
	{"label": "tier 3 set", "equipment": {"weapon": {"template_id": "warden_edge"}, "armor": {"template_id": "hollow_plate"}, "trinket": {"template_id": "void_shard"}}},
]
const TICKS_PER_SECOND: float = 60.0
const VIEW_SCALE: float = 2.6

var _board: String = "motion"
var _stations: Array[Dictionary] = []
var _time: float = 0.0
var _tick: int = 0
var _travel: float = 0.0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("board="):
			_board = arg.substr(6)
	if _board == "gear":
		_build_gear_board()
	elif _board == "portrait":
		_build_portrait_board()
	else:
		_build_motion_board()
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	_tick += maxi(1, roundi(delta * TICKS_PER_SECOND))
	for station: Dictionary in _stations:
		_drive(station, delta)
	queue_redraw()


func _drive(station: Dictionary, delta: float) -> void:
	var rig: PlayerRig = station.rig
	var kind: String = station.kind
	match kind:
		"run":
			var speed: float = 120.0 if rig.class_id == &"mage" else 150.0
			var direction: float = station.direction
			station.world += Vector2(direction * speed * delta, 0.0)
			var snapshot := ActorSnapshot.create(rig.actor_ref, rig.class_id, &"", station.world, 100, 100, speed)
			rig.observe_snapshot(snapshot, 1, _tick)
			rig.position = station.home
		"attack", "cast":
			station.timer -= delta
			if station.timer <= 0.0:
				station.timer = 1.15
				rig.play_combat_action(rig.actor_ref)
		"hurt":
			station.timer -= delta
			if station.timer <= 0.0:
				station.timer = 1.0
				rig.play_hurt(rig.actor_ref)
		"death":
			station.timer -= delta
			if station.timer <= 0.0:
				station.timer = 3.0
				rig.configure(rig.actor_ref, rig.class_id)
				rig.apply_equipment(station.equipment)
				rig.play_death(rig.actor_ref)
		"dash":
			pass


func _add_station(class_id: StringName, kind: String, label: String, at: Vector2, equipment: Dictionary = {}, direction: float = 1.0, scale_factor: float = VIEW_SCALE) -> PlayerRig:
	var rig := PlayerRig.new()
	var ref: ActorRef = ActorRef.create(1, _stations.size() + 1)
	rig.name = "%s_%s_%d" % [String(class_id), kind, _stations.size()]
	rig.position = at
	rig.configure(ref, class_id)
	rig.set_display_scale(scale_factor)
	rig.apply_equipment(equipment)
	add_child(rig)
	if kind == "dash":
		rig.preview_pose(&"dash")
	if direction < 0.0:
		# Face left from the first frame by observing one leftward step.
		var first := ActorSnapshot.create(ref, class_id, &"", Vector2(1000.0, 0.0), 100, 100, 150.0)
		rig.observe_snapshot(first, 1, 0)
		rig.observe_snapshot(ActorSnapshot.create(ref, class_id, &"", Vector2(999.0, 0.0), 100, 100, 150.0), 1, 1)
		rig.position = at
	var text := Label.new()
	text.text = label
	text.position = at + Vector2(-95.0, 14.0)
	text.size = Vector2(190.0, 24.0)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_theme_color_override("font_color", VoidTokens.INK_MUTED)
	text.add_theme_font_size_override("font_size", VoidTokens.FONT_MIN)
	add_child(text)
	_stations.append({
		"rig": rig, "kind": kind, "home": at, "direction": direction, "timer": 0.1,
		"world": Vector2(1000.0, 0.0), "equipment": equipment,
	})
	return rig


func _build_motion_board() -> void:
	var row1: float = 320.0
	_add_station(&"warrior", "run", "Warrior run (right)", Vector2(300, row1))
	_add_station(&"warrior", "run", "Warrior run (left)", Vector2(700, row1), {}, -1.0)
	_add_station(&"mage", "run", "Mage run (right)", Vector2(1120, row1))
	_add_station(&"mage", "run", "Mage run (left)", Vector2(1520, row1), {}, -1.0)
	var row2: float = 680.0
	_add_station(&"warrior", "attack", "Warrior attack", Vector2(200, row2))
	_add_station(&"mage", "cast", "Mage cast", Vector2(520, row2))
	_add_station(&"warrior", "hurt", "Warrior hurt", Vector2(840, row2))
	_add_station(&"mage", "hurt", "Mage hurt", Vector2(1160, row2))
	_add_station(&"warrior", "death", "Warrior death", Vector2(1480, row2))
	_add_station(&"mage", "death", "Mage death", Vector2(1780, row2))
	var row3: float = 1000.0
	_add_station(&"warrior", "idle", "Warrior idle", Vector2(200, row3))
	_add_station(&"mage", "idle", "Mage idle", Vector2(520, row3))
	_add_station(&"warrior", "dash", "Warrior dash (preview)", Vector2(840, row3))
	_add_station(&"mage", "dash", "Mage dash (preview)", Vector2(1160, row3))


func _build_portrait_board() -> void:
	_add_station(&"warrior", "idle", "Warrior (x5)", Vector2(320, 900), {}, 1.0, 5.0)
	_add_station(&"mage", "idle", "Mage (x5)", Vector2(800, 900), {}, 1.0, 5.0)
	_add_station(&"warrior", "idle", "Warrior tier 3 (x5)", Vector2(1280, 900), FULL_SETS[2].equipment, 1.0, 5.0)
	_add_station(&"mage", "idle", "Mage tier 3 (x5)", Vector2(1700, 900), FULL_SETS[2].equipment, 1.0, 5.0)


func _build_gear_board() -> void:
	var rows := PackedFloat32Array([270.0, 560.0, 850.0])
	var classes: Array[StringName] = [&"warrior", &"mage"]
	for r: int in classes.size():
		for c: int in GEAR_COLUMNS.size():
			var entry: Dictionary = GEAR_COLUMNS[c]
			_add_station(classes[r], "idle", String(entry.label), Vector2(110.0 + 188.0 * c, rows[r]), entry.equipment, 1.0, 2.2)
	for c: int in FULL_SETS.size():
		var entry: Dictionary = FULL_SETS[c]
		_add_station(&"warrior", "attack", String(entry.label), Vector2(190.0 + 360.0 * c, rows[2]), entry.equipment, 1.0, 2.2)
		_add_station(&"mage", "cast", String(entry.label), Vector2(370.0 + 360.0 * c, rows[2]), entry.equipment, 1.0, 2.2)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1920.0, 1080.0)), VoidTokens.STONE_FLOOR)
	var grounds: PackedFloat32Array = PackedFloat32Array([320.0, 680.0, 1000.0])
	if _board == "gear":
		grounds = PackedFloat32Array([270.0, 560.0, 850.0])
	elif _board == "portrait":
		grounds = PackedFloat32Array([900.0])
	var is_run_row: bool = _board == "motion"
	for ground: float in grounds:
		draw_rect(Rect2(Vector2(20.0, ground), Vector2(1880.0, 2.0)), VoidTokens.PANEL_EDGE)
	if is_run_row:
		# Treadmill marks: scroll with the ground speed so a planted foot visibly stays on its mark.
		for station: Dictionary in _stations:
			if station.kind != "run":
				continue
			var spacing: float = 60.0
			var direction: float = station.direction
			var offset: float = fposmod(-(station.world.x - 1000.0), spacing)
			var home: Vector2 = station.home
			for i: int in range(-6, 7):
				var x: float = home.x + float(i) * spacing + offset
				draw_rect(Rect2(Vector2(x, home.y + 3.0), Vector2(3.0, 9.0)), VoidTokens.PANEL_HOVER)
