extends GutTest
## Standalone read-only projection and actual Godot GUI geometry/control routing.
## No mounted game screen, disk access or advancement command in this fixture.

const Model = preload("res://game/presentation/mvp/rank_progression/v101_rank_progression_status_model.gd")
const RankPanelScript = preload("res://game/presentation/mvp/rank_progression/v101_rank_progression_status.gd")
const SCENE = preload("res://game/presentation/mvp/rank_progression/v101_rank_progression_status.tscn")
const HERO: StringName = &"char_1"
const REVISION: int = 34


func _read(reason: Model.Reason = Model.Reason.ELIGIBLE) -> Model.Read:
	var input := Model.Read.new()
	input.character_id = HERO
	input.profile_revision = REVISION
	input.class_id = &"base"
	input.rank_id = &"base"
	input.level = 30
	input.reason = reason
	input.reserve_x100 = 123499
	input.foundation = Model.FoundationRead.new()
	input.foundation.character_id = HERO
	input.foundation.state = Model.Foundation.DURABLE_CLEAR
	input.foundation.durable_revision = 24
	match reason:
		Model.Reason.LEVEL_INSUFFICIENT:
			input.level = 29
		Model.Reason.ALREADY_SPECIALIZED:
			input.class_id = &"assassin"
			input.rank_id = &"rank_1"
			input.level = 80
	return input


func _preview(amount: int, revision: int = REVISION, character: StringName = HERO) -> Model.ReleaseRead:
	var reading := Model.ReleaseRead.new()
	reading.character_id = character
	reading.profile_revision = revision
	reading.amount_x100 = amount
	return reading


func _capture(input: Model.Read, character: StringName = HERO, revision: int = REVISION) -> V101RankProgressionStatusModel:
	var diag := ValidationResult.new()
	var model := Model.create(character, revision, input, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(model)
	return model


func test_distinct_authoritative_reasons_and_foundation_states_use_clear_vietnamese_copy() -> void:
	var expected := {
		Model.Reason.UNAVAILABLE: "Requirements unconfirmed",
		Model.Reason.PENDING: "Checking requirements",
		Model.Reason.LEVEL_INSUFFICIENT: "Reach Lv.30 first",
		Model.Reason.EQUIPMENT_INCOMPATIBLE: "Some gear does not fit this class",
		Model.Reason.ELIGIBLE: "Ready to choose a class",
		Model.Reason.ALREADY_SPECIALIZED: "Rank I class chosen",
		Model.Reason.RECOVERY_ONLY: "Recovery mode, view only",
	}
	for reason: Model.Reason in expected:
		var fixture := _read(reason)
		var projected := _capture(fixture)
		assert_eq(projected.reason(), reason)
		assert_eq(projected.copy_vi().status_line, expected[reason])
		assert_eq(projected.copy_vi().release_line, "No EXP released")
	var pending := _read(Model.Reason.PENDING)
	pending.foundation.state = Model.Foundation.PENDING_SAVE
	pending.foundation.durable_revision = 0
	assert_eq(_capture(pending).copy_vi().status_line, "Saving Foundation Boss win")
	assert_eq(_capture(pending).copy_vi().foundation_line, "Foundation Boss: result saving")
	pending.foundation.state = Model.Foundation.NOT_CLEARED
	assert_eq(_capture(pending).copy_vi().status_line, "Clear the Foundation Boss")
	assert_eq(_capture(pending).copy_vi().foundation_line, "Foundation Boss: not cleared")
	pending.foundation = null
	assert_eq(_capture(pending).copy_vi().foundation_line, "Foundation Boss: no saved result")


func test_character_line_never_repeats_base_and_names_the_rank_one_class() -> void:
	assert_eq(_capture(_read()).copy_vi().character_line, "Lv.30 · Base")
	assert_eq(_capture(_read(Model.Reason.ALREADY_SPECIALIZED)).copy_vi().character_line, "Lv.80 · Rank I · Assassin")


func test_stale_or_mismatched_scope_never_leaks_character_eligibility_reserve_or_clear() -> void:
	var old_read := _read()
	old_read.release = _preview(100)
	for row: Array in [[&"char_2", REVISION], [HERO, REVISION + 2], [HERO, REVISION - 1], [&"", REVISION]]:
		var model := _capture(old_read, row[0], row[1])
		assert_eq(model.reason(), Model.Reason.UNAVAILABLE)
		var lines := model.copy_vi()
		assert_eq(lines.character_line, "No character info")
		assert_eq(lines.foundation_line, "Foundation Boss: no saved result")
		assert_eq(lines.reserve_line, "Reserve EXP: no data")
		assert_eq(lines.release_line, "No EXP released")
	# Valid detached lookup can rely on an older durable revision for the same
	# hero; the projection itself must still match the exact current selection.
	var fresh := _read()
	fresh.profile_revision = REVISION + 2
	fresh.release = _preview(25, REVISION + 2)
	var model := _capture(fresh, HERO, REVISION + 2)
	assert_eq(model.reason(), Model.Reason.ELIGIBLE)
	assert_eq(model.copy_vi().foundation_line, "Foundation Boss: cleared and saved")
	assert_eq(model.copy_vi().release_line, "Expected release: 0.25 EXP")


func test_cannot_infer_eligibility_or_upgrade_an_inconsistent_committed_read() -> void:
	# Level 30 plus a good Foundation reading is still only pending until the
	# actual application explicitly reports eligibility.
	var pending := _capture(_read(Model.Reason.PENDING))
	assert_eq(pending.reason(), Model.Reason.PENDING)
	assert_ne(pending.copy_vi().status_line, "Ready to choose a class")
	for problem: String in ["wrong_foundation_hero", "future_foundation", "zero_durable_revision",
			"uncommitted", "below_level", "wrong_rank", "bad_profession", "unsafe_reserve"]:
		var input := _read()
		match problem:
			"wrong_foundation_hero": input.foundation.character_id = &"char_2"
			"future_foundation": input.foundation.durable_revision = REVISION + 1
			"zero_durable_revision": input.foundation.durable_revision = 0
			"uncommitted": input.foundation.state = Model.Foundation.PENDING_SAVE
			"below_level": input.level = 29
			"wrong_rank": input.rank_id = &"rank_2"
			"bad_profession": input.class_id = &"mage"
			"unsafe_reserve": input.reserve_x100 = Model.MAX_X100 + 1
		input.release = _preview(100)
		var diag := ValidationResult.new()
		var actual := Model.create(HERO, REVISION, input, diag)
		assert_eq(actual.reason(), Model.Reason.UNAVAILABLE, problem)
		assert_true(diag.has_code(Model.CODE_BAD_PROJECTION), problem)
		assert_eq(actual.copy_vi().release_line, "No EXP released", problem)
	var preserved := Model.Read.new()
	preserved.character_id = HERO
	preserved.profile_revision = REVISION
	preserved.reason = Model.Reason.RECOVERY_ONLY
	assert_eq(_capture(preserved).copy_vi().status_line, "Recovery mode, view only")


func test_nullable_release_known_zero_exact_x100_and_output_are_detached() -> void:
	var raw := _read()
	raw.reserve_x100 = Model.MAX_X100
	assert_eq(_capture(raw).copy_vi().reserve_line, "Reserve EXP: 90,071,992,547,409.91 EXP")
	assert_eq(_capture(raw).copy_vi().release_line, "No EXP released")
	raw.release = _preview(0)
	assert_eq(_capture(raw).copy_vi().release_line, "Expected release: 0 EXP")
	raw.release = _preview(Model.MAX_X100)
	var model := _capture(raw)
	raw.reserve_x100 = 0
	raw.foundation.state = Model.Foundation.NOT_CLEARED
	raw.release.amount_x100 = 0
	var external_copy := model.copy_vi()
	external_copy.release_line = "changed"
	assert_eq(model.copy_vi().release_line, "Expected release: 90,071,992,547,409.91 EXP")
	assert_eq(model.copy_vi().foundation_line, "Foundation Boss: cleared and saved")
	for invalid: Model.ReleaseRead in [_preview(1), _preview(-1), _preview(0, REVISION - 1), _preview(0, REVISION, &"char_2")]:
		var fresh := _read()
		fresh.reserve_x100 = 0
		fresh.release = invalid
		assert_eq(_capture(fresh).copy_vi().release_line, "No EXP released")
	var held := _read(Model.Reason.EQUIPMENT_INCOMPATIBLE)
	held.release = _preview(100)
	assert_eq(_capture(held).copy_vi().release_line, "No EXP released")


func _view(resolution: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = resolution
	add_child_autofree(vp)
	return vp


func _labels(panel: RankPanelScript) -> Array[Label]:
	var labels: Array[Label] = []
	for child: Node in panel.find_children("*", "Label", true, false):
		labels.append(child as Label)
	return labels


func _assert_passive_tree(panel: RankPanelScript) -> void:
	var controls: Array[Node] = panel.find_children("*", "Control", true, false)
	controls.append(panel)
	for node: Control in controls:
		assert_eq(node.mouse_filter, Control.MOUSE_FILTER_IGNORE, node.name)
		assert_eq(node.focus_mode, Control.FOCUS_NONE, node.name)
	assert_true(panel.find_children("*", "BaseButton", true, false).is_empty())
	assert_true(panel.find_children("*", "Timer", true, false).is_empty())


func test_all_copy_is_visible_without_scroll_or_ellipsis_at_720_and_1080() -> void:
	for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var vp := _view(resolution)
		var panel := SCENE.instantiate() as RankPanelScript
		panel.position = Vector2(24, 24)
		vp.add_child(panel)
		for reason: Model.Reason in [Model.Reason.UNAVAILABLE, Model.Reason.PENDING, Model.Reason.LEVEL_INSUFFICIENT,
				Model.Reason.EQUIPMENT_INCOMPATIBLE, Model.Reason.ELIGIBLE, Model.Reason.ALREADY_SPECIALIZED,
				Model.Reason.RECOVERY_ONLY]:
			var input := _read(reason)
			input.reserve_x100 = Model.MAX_X100
			input.release = _preview(Model.MAX_X100)
			var model := _capture(input)
			panel.show_snapshot(model)
			await get_tree().process_frame
			await get_tree().process_frame
			var expected := model.copy_vi()
			var labels := _labels(panel)
			assert_eq(labels.size(), 6)
			assert_eq(labels.map(func(l: Label) -> String: return l.text),
				["Rank I progress", expected.character_line, expected.status_line, expected.foundation_line,
					expected.reserve_line, expected.release_line])
			assert_true(Rect2(Vector2.ZERO, Vector2(resolution)).encloses(panel.get_global_rect()))
			assert_lt(panel.size.y, 270.0, "Readout must stay compact in both layouts.")
			for l: Label in labels:
				assert_true(l.is_visible_in_tree())
				assert_true(panel.get_global_rect().encloses(l.get_global_rect()))
				assert_eq(l.get_visible_line_count(), l.get_line_count())
				assert_eq(l.text_overrun_behavior, TextServer.OVERRUN_NO_TRIMMING)
			_assert_passive_tree(panel)
		panel.show_snapshot(null)
		assert_eq((panel.get_node("%ReleaseLine") as Label).text, "No EXP released")
		assert_eq((panel.get_node("%CharacterLine") as Label).text, "No character info")


func test_pointer_and_focus_pass_through_real_panel_and_no_default_scene_mount_exists() -> void:
	var vp := _view(Vector2i(1280, 720))
	var receiver := Button.new()
	receiver.position = Vector2(44, 45)
	receiver.size = Vector2(130, 38)
	receiver.text = "Receiver"
	vp.add_child(receiver)
	var presses := [0]
	receiver.pressed.connect(func() -> void: presses[0] += 1)
	var panel := SCENE.instantiate() as RankPanelScript
	panel.position = Vector2(24, 24)
	panel.show_snapshot(_capture(_read()))
	vp.add_child(panel)
	await get_tree().process_frame
	await get_tree().process_frame
	var hit := receiver.get_global_rect().get_center()
	assert_true(panel.get_global_rect().has_point(hit))
	receiver.grab_focus()
	assert_eq(vp.gui_get_focus_owner(), receiver)
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = hit
		click.global_position = hit
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		click.pressed = down
		vp.push_input(click, true)
		await get_tree().process_frame
	assert_eq(presses[0], 1)
	assert_eq(vp.gui_get_focus_owner(), receiver)
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), "res://game/presentation/mvp/mvp_main.tscn")
