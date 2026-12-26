extends "res://tools/visual/capture_w9_weapons.gd"
## Native W10 captures on the product scene and headful renderer. Use a fresh
## XDG_DATA_HOME containing "scratchpad" for every invocation.

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var user_root := ProjectSettings.globalize_path("user://")
	if args.size() != 1 or DisplayServer.get_name() == "headless" or not user_root.contains("scratchpad"):
		_fail("Requires a native renderer, one output directory and a scratchpad data home.")
		return
	if DirAccess.dir_exists_absolute(V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY):
		_fail("Use a new scratchpad profile.")
		return
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	AudioServer.set_bus_mute(0, true)
	if not _open():
		_fail("Product entry failed.")
		return
	if not _stage_build(&"slingshot", 3):
		_fail("Could not stage Archer.")
		return
	var data := game._v101.snapshot()
	var row: Dictionary = data.characters[String(game._v101.selected_id())]
	row.learned_skills = {"archer_heavy_bolt": 4, "archer_scatter_bolts": 3,
		"archer_piercing_shot": 3, "archer_eagle_eye": 3}
	row.skill_loadout = ["archer_scatter_bolts", "archer_piercing_shot"]
	row.skill_points -= SkillPointLedger.spent_for(V101SkillCatalog.for_class(&"archer"), row.learned_skills)
	row.attribute_allocations = {"str": 0, "agi": 177, "int": 0, "vit": 178}
	row.unspent_attribute_points = 0
	if not _reload(data):
		_fail("Archer build rejected.")
		return
	await _frames(4)
	var opener := main.find_child("OpenSkillTree", true, false) as Button
	if opener == null or opener.disabled:
		_fail("Skill Build unavailable.")
		return
	opener.pressed.emit()
	await _frames(3)
	var screen: Control = main.call("_skill_screen")
	for id: StringName in [&"archer_eagle_eye", &"archer_scatter_bolts"]:
		screen.call("select", id)
		await _shot(String(id))
	screen.call("close")
	if not game.select_area(&"area_06").accepted or not game.start_run(game._v101.revision()).accepted:
		_fail("Could not enter Rust Farm.")
		return
	game.clock().set_process(false)
	var view = main.get("_arena_view")
	var shot_at := -1
	for i: int in 2600:
		var frame := game.step()
		if frame == null:
			break
		view.present_frame(1.0)
		for event: SimEvent in frame.events:
			if event.type == SimEvent.ACTION_STARTED and event.action_def_id == &"archer_scatter_bolts":
				shot_at = frame.tick + 10
		if frame.tick == shot_at:
			await _shot("scatter")
			break
		if i % 24 == 0:
			await process_frame
	if not "scatter" in captures:
		_fail("No Scatter Bolts cast observed.")
		return
	_close()
	print("W10_CAPTURE_OK ", captures)
	quit(0)
