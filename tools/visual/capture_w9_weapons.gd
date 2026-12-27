extends "res://tools/visual/capture_campaign.gd"
## Native W9 captures on the product scene and headful renderer. Use a fresh
## XDG_DATA_HOME containing "scratchpad" for every invocation.

const CAPSTONE := &"warrior_maelstrom"
const RANK_I := AttributeAllocation.RANK_1
const CLEARS := ["area_04", "area_05", "area_06"]
const LiveRig := preload("res://game/presentation/characters/live/live_player_rig.gd")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var user_root := ProjectSettings.globalize_path("user://")
	if args.size() not in [1, 2] or DisplayServer.get_name() == "headless" or not user_root.contains("scratchpad"):
		_fail("Requires a native renderer, an output directory, an optional family and a scratchpad data home.")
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
	var families := V101ItemTemplate.RANK_I_WEAPON_FAMILIES.duplicate()
	if args.size() == 2:
		var selected := StringName(args[1])
		if not families.has(selected):
			_fail("Unknown Rank I family.")
			return
		families.assign([selected])
	for family: StringName in families:
		for tier: int in [2, 3]:
			if not _stage_build(family, tier):
				_fail("Could not stage %s Tier %d through the item and save contracts." % [family, tier])
				return
			if family == &"saber" and tier == 2 and not await _capture_capstone():
				_fail("Could not render and learn Maelstrom on the live Skill Tree.")
				return
			if not await _capture_weapon(family, tier):
				_fail("Could not render %s Tier %d with a resolved weapon active." % [family, tier])
				return
			if not game.return_to_menu().accepted:
				_fail("Could not leave the test run.")
				return
	_close()
	print("W9_CAPTURE_OK ", DisplayServer.window_get_size(), " ", captures)
	quit(0)


func _stage_build(family: StringName, tier: int) -> bool:
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	var data := game._v101.snapshot()
	var items := V101ItemWireCodec.decode(data, catalog, diag)
	var hero := game._v101.selected_id()
	var row: Dictionary = data.characters[String(hero)]
	var profession: StringName = V101ItemTemplate.FAMILY_CLASSES[family]
	var template_id := V101RustEquipmentContent.template_id(family, false, tier)
	var item: V101ItemTemplate = catalog.get(template_id)
	if items == null or item == null:
		return false
	var main_rolls: Array[ItemRolledValue] = []
	for rule: ItemRollRule in item.main_roll_rules:
		if rule.quality_id == &"bronze":
			main_rolls.append(ItemRolledValue.create(&"", rule.stat_id, rule.kind, rule.minimum))
	items = items.stage_admit(hero, template_id, &"bronze", main_rolls, [], diag)
	if items == null:
		return false
	items = items.stage_equip(hero, items.inventory(hero).back(), profession, RANK_I, 60, true, diag)
	if items == null:
		return false
	row.class_id = String(profession)
	row.rank_id = String(RANK_I)
	row.level = 60
	row.exp = 0
	row.run_seed = 11
	row.earned_attribute_points = AttributeAllocation.earned_for(60, RANK_I)
	row.attribute_allocations = {"str": 40, "agi": 40, "int": 0, "vit": 40}
	row.unspent_attribute_points = row.earned_attribute_points - 120
	row.mastery_by_family = {}
	row.known_capstones = []
	row.learned_skills = {}
	if family == &"saber" and tier == 2:
		row.learned_skills = {"warrior_war_cry": 4, "warrior_iron_skin": 3, "warrior_whirl": 1}
	row.skill_loadout = ["warrior_whirl"] if not row.learned_skills.is_empty() else []
	var spent := SkillPointLedger.spent_for(V101SkillCatalog.for_class(profession), row.learned_skills)
	row.skill_points = SkillPointLedger.earned_for(60, RANK_I, CLEARS) - spent
	row.world_progress.foundation_complete = true
	row.world_progress.area_unlocks = ["area_01", "area_02", "area_03", "area_04", "area_05", "area_06"]
	for id: String in row.world_progress.area_unlocks:
		row.world_progress.areas[id] = {"next_wave": 30 if id == "area_01" else 21,
			"cleared": true, "boss_clears": 1}
	data.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	row.merge(V101ItemWireCodec.encode_location(items, hero), true)
	return diag.is_valid() and _reload(data)


func _capture_capstone() -> bool:
	await _frames(4)
	var opener := main.find_child("OpenSkillTree", true, false) as Button
	if opener == null or opener.disabled:
		push_error("Skill Tree menu button unavailable after save reload.")
		return false
	opener.pressed.emit()
	await _frames(3)
	var screen: Control = main.call("_skill_screen")
	if screen == null:
		push_error("Skill Tree did not open its live Rank I build.")
		return false
	screen.call("select", CAPSTONE)
	var learn: Button = screen.get("_upgrade")
	if learn.disabled or game._v101.skill_build().get("skill_books") != 1:
		var reason: Label = screen.get("_upgrade_reason")
		push_error("Maelstrom requirement: %s" % reason.text)
		return false
	await _shot("maelstrom-available")
	learn.pressed.emit()
	await _frames(3)
	var build := game._v101.skill_build()
	if String(CAPSTONE) not in build.get("known_capstones", []) or int(build.get("skill_books", -1)) != 0:
		return false
	await _shot("maelstrom-learned")
	screen.call("close")
	return "maelstrom-available" in captures and "maelstrom-learned" in captures


func _capture_weapon(family: StringName, tier: int) -> bool:
	if not game.select_area(&"area_04").accepted or not game.start_run(game._v101.revision()).accepted:
		return false
	game.clock().set_process(false)
	var action_id := V101W2TrialWeaponDefinitions.active_id(family)
	var view = main.get("_arena_view")
	for ignored: int in 800:
		var result := game.step()
		if result == null:
			return false
		view.present_frame(1.0)
		for event: SimEvent in result.events:
			if event.type != SimEvent.ATTACK_HIT or event.action_def_id != action_id:
				continue
			var rig := view.get("_player_rig") as LiveRig
			var gear := rig.gear_entry(&"weapon") if rig != null else null
			if gear == null or gear.weapon_family != family or V101TierArt.weapon(gear.template_id).get("tier") != tier:
				return false
			var body := rig.body_renderer()
			var sprites: Array[Sprite2D] = body.registered_glove_sprites()
			if family not in V101W2WeaponVisuals.PAIRED_FAMILIES:
				sprites.assign([body.registered_weapon_sprite()])
			if sprites.size() != (2 if family in V101W2WeaponVisuals.PAIRED_FAMILIES else 1) or sprites.any(
					func(sprite: Sprite2D) -> bool:
						return sprite == null or sprite.texture == null or not sprite.is_visible_in_tree()):
				push_error("The expected registered weapon mount is not visible.")
				return false
			var label := "%s-t%d-active" % [family, tier]
			print("W9_WEAPON_CAPTURE ", String(family), " tier=", tier, " action=", action_id, " tick=", result.tick)
			await _shot(label)
			return label in captures
		if ignored % 20 == 0:
			await process_frame
	return false
