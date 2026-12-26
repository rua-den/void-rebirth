extends SceneTree
## Staged visual regression sheet. Synthetic geometry and timing using the real
## skill layer. Run with a native renderer in a scratchpad and pass -- <out-dir>.

const Layer = preload("res://game/presentation/fx/skill/skill_fx_layer.gd")
const Table = preload("res://game/presentation/fx/skill/skill_fx_table.gd")
const Model = preload("res://game/presentation/screens/skill_build/skill_build_model.gd")
const CELL := Vector2(320, 180)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless" or not ProjectSettings.globalize_path("user://").contains("scratchpad"):
		quit(2)
		return
	var out := args[0]
	DirAccess.make_dir_recursive_absolute(out)
	for mode in ["full", "reduced", "fast"]:
		var sheet := Control.new()
		root.add_child(sheet)
		var index := 0
		for id: StringName in Table.LOOKS:
			_stage(sheet, index, id, mode)
			index += 1
		await process_frame
		await RenderingServer.frame_post_draw
		var path := out.path_join("fx-%s-%d.png" % [mode, root.size.x])
		if root.get_texture().get_image().save_png(path) != OK:
			quit(1)
			return
		print("W11_STAGE ", mode, " ", index, " ", path)
		sheet.free()
	quit(0)


func _stage(sheet: Control, index: int, id: StringName, mode: String) -> void:
	var panel := ColorRect.new()
	panel.color = Color("#141f2e")
	panel.position = Vector2(index % 6, floori(index / 6.0)) * CELL
	panel.size = CELL - Vector2(3, 3)
	panel.clip_contents = true
	sheet.add_child(panel)
	var title := Label.new()
	var skill := V101SkillCombatCatalog.has_definition(id)
	title.text = Model.skill_name(id) if skill else String(id).substr(3).capitalize()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(CELL.x, 30)
	title.position.y = 144
	title.add_theme_font_size_override("font_size", 19)
	panel.add_child(title)
	var fx := Layer.new()
	for plane in [fx.floor_plane, fx.body_plane]:
		panel.add_child(plane)
		plane.position = Vector2(157, 81)
		plane.scale = Vector2.ONE * 0.52
	fx.set_mode(4 if mode == "fast" else 1, 1.0, mode == "reduced")
	var source := Vector2.ZERO
	var target := Vector2(120, 0)
	var row := {"action_instance_id": 1, "action_def_id": id, "event_id": 42,
		"action_category": ActionDef.CLASS_ACTIVE if skill else ActionDef.WEAPON_ACTIVE,
		"tick": 0, "release_tick": 12, "end_tick": 42, "target_position": target,
		"area_shape": {"kind": ImpactShape.Kind.CIRCLE, "center": source, "facing": Vector2.RIGHT,
			"radius": 83.0, "range_units": 112.0, "half_angle_radians": 0.5}}
	var sample_tick := 17.0
	for spec: Dictionary in Table.look(id)["parts"]:
		if spec["on"] == &"zone":
			row["area_zone_duration_ticks"] = 180
			row["area_zone_pulse_interval_ticks"] = 30
		if spec["on"] == &"launch":
			if not spec.has("fan"):
				source = Vector2(-105, 0)
				row.area_shape.center = target
			sample_tick = 8.0
		if spec["k"] == &"lane":
			row.area_shape.kind = ImpactShape.Kind.LINE
			row.area_shape.center = Vector2(-90, 0)
			row.area_shape.range_units = 180.0
		if spec["on"] == &"path":
			source = Vector2(-105, 0)
	fx.begin(row, source, 91.0, Table.look(id)["tint"])
	if sample_tick >= 12.0:
		row["tick"] = 12
		fx.strike(row, target, 91.0, source)
	fx.sample(sample_tick)
