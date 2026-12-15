extends GutTest
## V07: live rig preview in the class picker and hero card. Presentation only.

const LiveRig = preload("res://game/presentation/characters/live/live_player_rig.gd")
const Fx = preload("res://tests/unit/V06/ui_fixtures.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const MenuScreen = preload("res://game/presentation/screens/menu/menu_screen.gd")
const Classes = preload("res://game/presentation/screens/classes/class_picker.gd")

var _log: Array[String] = []


func before_each() -> void:
	ClassPreview.force_live = true


func after_each() -> void:
	ClassPreview.force_live = false


func _gear() -> Dictionary:
	return {"weapon": {"item_instance_id": "i_1", "template_id": "iron_falchion"}, "armor": {"item_instance_id": "i_2", "template_id": "ironbound_mail"}}


func _menu(model: Dictionary) -> Control:
	_log.clear()
	var root: Control = Fx.host()
	add_child_autofree(root)
	var content := HBoxContainer.new()
	root.get_node("Margin/Column").add_child(content)
	MenuScreen.build(content, model, true, false, Widgets.new(), Fx.commands(_log))
	return root


func test_live_preview_instances_the_real_rig_idling_with_gear() -> void:
	var preview: ClassPreview = ClassPreview.create(&"warrior", _gear(), 200.0)
	add_child_autofree(preview)
	await wait_process_frames(2)
	assert_true(preview.live)
	assert_not_null(preview.rig)
	assert_true(preview.rig is LiveRig,"menu and arena use the same locked renderer")
	assert_eq(preview.rig.class_id, &"warrior")
	assert_eq(preview.rig.current_pose, PlayerRig.Pose.IDLE)
	assert_eq(preview.rig.gear_entry(&"weapon").template_id, &"iron_falchion", "gear applied from the read model")
	assert_true(preview.viewport.transparent_bg)
	assert_eq(preview.viewport.render_target_update_mode, SubViewport.UPDATE_ALWAYS)
	assert_true(preview.rig.is_processing(), "animated menu rig must still process")
	assert_eq(preview.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_gt(preview.rig.display_scale, 0.5, "rig is scaled to fill the frame")


func test_each_class_gets_its_own_rig_and_action_clip() -> void:
	var warrior: ClassPreview = ClassPreview.create(&"warrior", {}, 140.0)
	var mage: ClassPreview = ClassPreview.create(&"mage", {}, 140.0)
	add_child_autofree(warrior)
	add_child_autofree(mage)
	assert_eq(warrior.rig.action_clip(), &"attack")
	assert_eq(mage.rig.action_clip(), &"cast")
	warrior.play_action()
	mage.play_action()
	assert_eq(warrior.rig.current_pose, PlayerRig.Pose.ATTACK)
	assert_eq(mage.rig.current_pose, PlayerRig.Pose.CAST)
	await wait_seconds(1.5)
	assert_eq(warrior.rig.current_pose, PlayerRig.Pose.IDLE, "returns to idle after the swing")


func test_looping_preview_plays_actions_periodically() -> void:
	var preview: ClassPreview = ClassPreview.create(&"mage", {}, 140.0, true)
	add_child_autofree(preview)
	await wait_seconds(ClassPreview.FIRST_ACTION_DELAY + 0.3)
	assert_true(preview.is_processing(), "looping menu preview still drives actions")
	assert_true(preview.rig.is_processing(), "looping menu rig still animates")
	assert_eq(preview.rig.current_pose, PlayerRig.Pose.CAST)


func test_no_renderer_falls_back_to_the_static_portrait() -> void:
	ClassPreview.force_live = false
	if ClassPreview.can_render():
		pass_test("renderer present; fallback only applies headless")
		return
	var preview: ClassPreview = ClassPreview.create(&"mage", {}, 140.0)
	add_child_autofree(preview)
	assert_false(preview.live)
	assert_null(preview.rig)
	var image := preview.get_node("PreviewFallback") as TextureRect
	assert_not_null(image)
	assert_not_null(image.texture, "baked portrait PNG is the fallback")
	preview.play_action()


func test_menu_hero_and_cards_use_live_previews_without_commands() -> void:
	var root: Control = _menu(Fx.menu_model({"equipment": _gear()}))
	await wait_process_frames(3)
	var previews: Array[ClassPreview] = []
	for node: Node in root.find_children("*", "Control", true, false):
		if node is ClassPreview:
			previews.append(node)
	assert_eq(previews.size(), 3, "two class cards and the hero stage")
	var hero := root.find_child("HeroPortrait", true, false) as ClassPreview
	assert_not_null(hero)
	assert_true(hero.loop_actions)
	assert_eq(hero.class_id, &"warrior")
	assert_eq(hero.rig.gear_entry(&"weapon").template_id, &"iron_falchion")
	assert_eq(_log, [], "building the menu sends no command")


func test_class_switch_swaps_the_hero_rig_and_only_selected_class_wears_gear() -> void:
	var warrior_root: Control = _menu(Fx.menu_model({"equipment": _gear()}))
	var mage_root: Control = _menu(Fx.menu_model({"class_id": "mage", "selected_character_id": "player_mage", "equipment": {}}))
	assert_eq((warrior_root.find_child("HeroPortrait", true, false) as ClassPreview).class_id, &"warrior")
	assert_eq((mage_root.find_child("HeroPortrait", true, false) as ClassPreview).class_id, &"mage")
	var mage_card := warrior_root.find_child("Select_mage", true, false) as Button
	var card_preview := _first_preview(mage_card)
	assert_eq(card_preview.rig.gear_entry(&"weapon").template_id, GearDisplay.default_for(&"weapon").template_id, "unselected class shows the default look")


func _first_preview(node: Node) -> ClassPreview:
	for child: Node in node.get_children():
		if child is ClassPreview:
			return child
	return null


func test_hover_and_focus_play_the_action_without_selecting() -> void:
	var root: Control = _menu(Fx.menu_model())
	var mage_card := root.find_child("Select_mage", true, false) as Button
	var preview: ClassPreview = _first_preview(mage_card)
	assert_eq(preview.rig.current_pose, PlayerRig.Pose.IDLE)
	mage_card.mouse_entered.emit()
	assert_eq(preview.rig.current_pose, PlayerRig.Pose.CAST)
	var warrior_card := root.find_child("Select_warrior", true, false) as Button
	var warrior_preview: ClassPreview = _first_preview(warrior_card)
	warrior_card.focus_entered.emit()
	assert_eq(warrior_preview.rig.current_pose, PlayerRig.Pose.ATTACK)
	assert_eq(_log, [], "hover and focus never issue select_character")


func test_rebuild_frees_every_preview_node() -> void:
	var refs: Array[WeakRef] = []
	var root: Control = Fx.host()
	add_child(root)
	var content := HBoxContainer.new()
	root.get_node("Margin/Column").add_child(content)
	for round_index: int in range(3):
		for child: Node in content.get_children():
			content.remove_child(child)
			child.queue_free()
		MenuScreen.build(content, Fx.menu_model(), true, false, Widgets.new(), Fx.commands(_log))
		for node: Node in content.find_children("*", "Control", true, false):
			if node is ClassPreview:
				refs.append(weakref((node as ClassPreview).rig))
				refs.append(weakref((node as ClassPreview).viewport))
		await wait_process_frames(2)
	assert_eq(refs.size(), 18)
	for child: Node in content.get_children():
		content.remove_child(child)
		child.queue_free()
	await wait_process_frames(3)
	for ref: WeakRef in refs:
		assert_null(ref.get_ref(), "rig/viewport of a replaced menu must be freed")
	root.free()


func test_fixed_viewport_is_never_shared_with_the_main_world() -> void:
	var preview: ClassPreview = ClassPreview.create(&"warrior", {}, 140.0)
	add_child_autofree(preview)
	assert_ne(preview.viewport.world_2d, get_viewport().world_2d)


func test_hud_still_uses_locked_neutral_pose_without_continuous_rendering() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var preview: ClassPreview = ClassPreview.create(class_id, {}, 84.0, false, true)
		add_child_autofree(preview)
		await wait_process_frames(2)
		assert_true(preview.still)
		assert_true(preview.rig is LiveRig)
		assert_false(preview.is_processing(), "mounted HUD wrapper must not run a no-op process callback")
		assert_false(preview.rig.is_processing(), "mounted HUD rig must not run a paused no-op callback")
		assert_eq(preview.rig.current_pose, PlayerRig.Pose.IDLE)
		assert_true(preview.viewport.render_target_update_mode in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED])
		var rig := preview.rig as LiveRig
		var held := rig.rendered_pose()
		preview.play_action()
		rig._process(0.5)
		assert_eq(rig.current_pose, PlayerRig.Pose.IDLE)
		assert_eq(rig.rendered_pose(), held, "portrait remains the same neutral still")
		assert_eq(rig.body_renderer().get_loadout(), "staff" if class_id == &"mage" else "sword")
