extends "res://tests/scenarios/V101_LOOP_WARRIOR/play_case.gd"
## Proof-only: production main + real mouse events, disposable promoted character.
## Only level / unspent points are staged; no UI model, row, or screenshot is faked.
const PACK := preload("res://game/presentation/screens/inventory/pack_popup.gd")
const LANG := preload("res://game/presentation/ui/shared/vietnamese.gd")
const ACTIVES := ["warrior_war_cry", "warrior_rending_slash"]

func test_w215_pack_stash_and_skills_framebuffers() -> void:
	if not _guard():
		return
	var size_text := OS.get_environment("VOID_W215_DIMS")
	var lang := OS.get_environment("VOID_W215_LANG")
	assert_true(size_text in ["1280x720", "1920x1080"])
	assert_true(lang in ["vi", "en"])
	if size_text not in ["1280x720", "1920x1080"] or lang not in ["vi", "en"]:
		return
	var parts := size_text.split("x")
	_view.size = Vector2i(int(parts[0]), int(parts[1]))
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_seed_base(&"warrior")
	if not await _mount():
		return
	await _promote_in_menu(&"warrior")
	await _unmount()
	_edit(func(row: Dictionary) -> void:
		row["level"] = 32
		row["skill_points"] = 2
		row["earned_attribute_points"] = AttributeAllocation.earned_for(32, AttributeAllocation.RANK_1)
		row["unspent_attribute_points"] = row["earned_attribute_points"])
	if not await _mount():
		return
	LANG.apply(1 if lang == "vi" else 0)
	await _settle()
	await _click("MenuInventory")
	var popup := _control("PackPopup")
	assert_not_null(popup)
	if popup == null:
		return
	var view: PACK.View = popup.get_meta("pack_view")
	assert_eq(view.pack_grid.get_child_count(), 50)
	assert_eq(view.slot_buttons.size(), 8)
	await _shot("01-pack")
	var cell := view.pack_grid.get_child(0) as BaseButton
	assert_not_null(cell)
	if cell == null:
		return
	var item_id := String(cell.name).trim_prefix("Item_")
	assert_true(view.packed.has(item_id))
	await _click(String(cell.name))
	assert_eq(view.card_id, item_id)
	assert_true(view.card_pinned)
	await _shot("02-pack-pinned")
	await _click("MoreActions")
	await _click("Deposit_" + item_id)
	popup = _control("PackPopup")
	assert_not_null(popup)
	if popup == null:
		return
	view = popup.get_meta("pack_view")
	assert_eq(view.card_id, item_id, "pin follows same real instance")
	assert_true(view.card_pinned and view.stashed.has(item_id) and view.stash_section.visible)
	assert_eq(view.grids[1].get_meta("slots"), 24)
	assert_eq(view.grids[1].get_child_count(), view.stashed.size(), "occupied stash controls plus drawn empty slots")
	await _shot("03-stash-pinned")
	await _escape()
	assert_false(view.card_pinned)
	await _shot("04-stash")
	await _click("PackSkills")
	assert_not_null(_screen())
	if _screen() == null:
		return
	for active: String in ACTIVES:
		await _click("Card_" + active)
		await _click("Upgrade")
		await get_tree().create_timer(0.45).timeout # distinct UI purchase, not a double click
		await _settle()
	assert_eq(_hero_row()["learned_skills"], {"warrior_war_cry": 1, "warrior_rending_slash": 1})
	await _shot("05-skills")
	await _click("EditLoadout")
	await _click("Card_" + ACTIVES[0])
	await _click("SetSlot1")
	await _click("Card_" + ACTIVES[1])
	await _click("SetSlot2")
	assert_eq(_hero_row()["skill_loadout"], [], "draft not yet saved")
	await _shot("06-skill-loadout")
	await _click("ApplyLoadout")
	assert_eq(_hero_row()["skill_loadout"], ACTIVES)
	await _unmount()
	if not await _mount():
		return
	assert_eq(_hero_row()["skill_loadout"], ACTIVES, "order persists through reopen")

func _shot(stage: String) -> void:
	# A headless logic preflight produces zero PNGs, never visual certification.
	if OS.get_environment("VOID_W215_LOGIC_ONLY") == "1":
		print("W215_LOGIC_ONLY ", stage)
		return
	var dir := OS.get_environment("VOID_W215_CAPTURE_DIR")
	var valid_out := dir.is_absolute_path() and DirAccess.dir_exists_absolute(dir)
	assert_true(valid_out)
	assert_ne(DisplayServer.get_name(), "headless", "renderer required")
	if DisplayServer.get_name() == "headless" or not valid_out:
		return
	await _settle(3)
	await RenderingServer.frame_post_draw
	var im := _view.get_texture().get_image()
	assert_not_null(im)
	if im == null:
		return
	assert_eq(im.get_size(), _view.size)
	assert_eq(DisplayServer.window_get_size(), _view.size, "no resize of either physical or output size")
	assert_eq(TranslationServer.get_locale(), OS.get_environment("VOID_W215_LANG"))
	assert_false(im.is_invisible())
	assert_eq(im.save_png(dir.path_join(stage + ".png")), OK)
	print("W215_FRAMEBUFFER ", stage, " ", im.get_size(), " ", TranslationServer.get_locale())
# Temporary Linux framebuffer CI baseline; production tree and assertions unchanged.
