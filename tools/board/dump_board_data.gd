extends SceneTree
## Offline tool for the design board (docs/board): writes the authored content as JSON and
## renders every enemy form and weapon pose to transparent PNGs. Reads content only.
## Usage (native window): godot --path . --rendering-driver opengl3
##   -s res://tools/board/dump_board_data.gd -- <repo>/docs/board

const EnemyViewScript := preload("res://game/presentation/enemies/enemy_view.gd")
const LiveRig := preload("res://game/presentation/characters/live/live_player_rig.gd")
const R01Motion := preload("res://game/presentation/review/r01/r01_motion.gd")
const SkillModel := preload("res://game/presentation/screens/skill_build/skill_build_model.gd")

const BOSS_ADDS: Array[StringName] = [&"turret", &"totem", &"splitter_child", &"encounter_rift", &"lesson_rift"]
const CANVAS: int = 720

var _out: String = ""
var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		push_error("dump_board_data: needs <out-dir> and a native window")
		quit(2)
		return
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out.path_join("img/enemies"))
	DirAccess.make_dir_recursive_absolute(_out.path_join("img/heroes"))
	var data := {"areas": _areas(), "elites": _elites(), "skills": _skills(), "weapons": _weapons()}
	data["enemies"] = await _enemies(data["areas"])
	await _heroes(data["weapons"])
	var file := FileAccess.open(_out.path_join("data.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_plain(data), " "))
	file.close()
	print("BOARD_DATA areas=", data["areas"].size(), " enemies=", data["enemies"].size(), " skills=", data["skills"].size(), " failures=", _failures.size())
	for line: String in _failures:
		print("BOARD_DATA_FAIL ", line)
	quit(1 if not _failures.is_empty() else 0)


func _areas() -> Array:
	var rows: Array = []
	var catalog := AreaCatalog.shared()
	for area: AreaDefinition in catalog.areas:
		var waves: Array = []
		for wave: int in range(1, area.final_wave + 1):
			var counts: Dictionary = catalog.wave_counts(area.id, wave)
			if area.id == &"area_01" and wave == area.boss_wave:
				counts = {area.boss_id: 1, &"grunt": WaveFixture.BOSS_ESCORT_COUNT}
			if not counts.is_empty():
				waves.append({"wave": wave, "counts": counts})
		rows.append({"id": area.id, "order": area.order + 1, "name": area.display_name, "rank": area.rank_gate,
			"level_min": area.level_min, "level_max": area.level_max, "unlock_level": area.unlock_min_level,
			"final_wave": area.final_wave, "boss_wave": area.boss_wave, "farm_wave": area.farm_wave,
			"miniboss_id": area.miniboss_id, "miniboss_wave": area.miniboss_wave, "enemy_cap": area.enemy_cap,
			"hp_mult_bps": area.hp_mult_bps, "atk_mult_bps": area.atk_mult_bps, "def_add": area.def_add,
			"xp_mult_bps": area.xp_mult_bps, "boss_id": area.boss_id, "boss_name": area.boss_display_name,
			"roster": area.roster, "waves": waves})
	return rows


## Level-1 rows come from the same builder the live run uses, so the numbers are the real ones.
func _enemies(areas: Array) -> Dictionary:
	var stats: Dictionary = {}
	for row: Dictionary in areas:
		var content := AreaRunContent.for_area(row["id"])
		var ids: Array = (row["roster"] as Array).duplicate()
		ids.append(row["boss_id"])
		if row["miniboss_id"] != &"":
			ids.append(row["miniboss_id"])
		ids.append_array(BOSS_ADDS)
		for id: StringName in ids:
			var spawn: ActorSpawn = content.enemy_builder.call(id, Vector2.ZERO, 1)
			if spawn == null:
				continue
			var base: StatBlock = spawn.profile.base
			if not stats.has(id):
				stats[id] = {}
			stats[id][row["id"]] = {"hp": base.max_hp, "atk": base.attack, "matk": base.magic_atk,
				"def": base.defense, "mdef": base.magic_def, "speed": spawn.move_speed, "radius": spawn.radius,
				"range": spawn.attack_range, "interval_ticks": spawn.attack_interval_ticks}
	var result: Dictionary = {}
	for id: StringName in stats:
		var role := "enemy"
		for row: Dictionary in areas:
			if row["boss_id"] == id:
				role = "boss"
			elif row["miniboss_id"] == id:
				role = "miniboss"
		var forms: Array[String] = []
		if await _shot_enemy(id, R01Motion.Mode.STOCK, false, "stock"):
			forms.append("stock")
		if EnemyViewScript.supports_enemy_clarity(id) and await _shot_enemy(id, R01Motion.Mode.STOCK, true, "clarity"):
			forms.append("clarity")
		if id in R01Motion.IDS and await _shot_enemy(id, R01Motion.Mode.MOTION, false, "r01"):
			forms.append("r01")
		result[id] = {"role": role, "forms": forms, "stats": stats[id]}
	return result


func _stage() -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(CANVAS, CANVAS)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	return viewport


func _save_cropped(viewport: SubViewport, path: String) -> bool:
	for _i in 4:
		await process_frame
	var image := viewport.get_texture().get_image()
	var used := image.get_used_rect()
	viewport.queue_free()
	if not used.has_area():
		_failures.append("empty image: " + path)
		return false
	return image.get_region(used.grow(6).intersection(Rect2i(Vector2i.ZERO, image.get_size()))).save_png(path) == OK


func _shot_enemy(id: StringName, mode: R01Motion.Mode, clarity: bool, label: String) -> bool:
	var viewport := _stage()
	var view: Node2D = EnemyViewScript.new()
	view.position = Vector2(CANVAS * 0.5, CANVAS * 0.88)
	view.scale = Vector2.ONE * 2.0
	viewport.add_child(view)
	view.configure(ActorRef.create(1, 4), id, mode, clarity)
	return await _save_cropped(viewport, _out.path_join("img/enemies/%s_%s.png" % [id, label]))


func _heroes(weapons: Array) -> void:
	for row: Dictionary in weapons:
		var viewport := _stage()
		var rig: Node2D = LiveRig.new()
		rig.configure(ActorRef.create(1, 1), &"base")
		rig.position = Vector2(CANVAS * 0.5, CANVAS * 0.88)
		rig.scale = Vector2.ONE * 3.0
		viewport.add_child(rig)
		rig.set_typed_weapon_family(row["family"])
		await _save_cropped(viewport, _out.path_join("img/heroes/%s.png" % row["family"]))


func _elites() -> Array:
	var rows: Array = []
	for id: StringName in [&"hasted", &"armored", &"vampiric", &"volatile", &"rust_skirmisher", &"forge_breaker"]:
		rows.append({"id": id, "name": EliteAffixes.display_name(id)})
	return rows


func _weapons() -> Array:
	var rows: Array = []
	for class_id: StringName in V101SkillCatalog.class_ids():
		for branch: Array in V101SkillCatalog.TREES[class_id]["branches"]:
			rows.append({"class": class_id, "branch": branch[0], "family": branch[1]})
	return rows


func _skills() -> Array:
	var rows: Array = []
	for class_id: StringName in V101SkillCatalog.class_ids():
		var family_of: Dictionary = {}
		for branch: Array in V101SkillCatalog.TREES[class_id]["branches"]:
			family_of[branch[0]] = branch[1]
		for node: SkillNodeDef in V101SkillCatalog.for_class(class_id):
			var texts: Array[String] = []
			for rank: int in [1, 5]:
				texts.append(SkillModel.effect_text(node.skill_id, rank))
			rows.append({"id": node.skill_id, "name": SkillModel.skill_name(node.skill_id), "class": class_id,
				"kind": node.kind, "branch": node.branch_id, "row": node.row, "family": node.synergy_family_id,
				"cost": node.resource_cost / 100.0, "cooldown_ticks": node.cooldown_ticks, "rank1": texts[0], "rank5": texts[1]})
	return rows


static func _plain(value: Variant) -> Variant:
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			out[str(key)] = _plain(value[key])
		return out
	if value is Array:
		return (value as Array).map(func(item: Variant) -> Variant: return _plain(item))
	if value is StringName:
		return String(value)
	return value
