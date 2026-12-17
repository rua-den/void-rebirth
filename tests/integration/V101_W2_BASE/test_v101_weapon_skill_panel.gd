extends GutTest
## Isolated viewport tests; no HUD/normal launch binding or user save access.

const Model = preload("res://game/presentation/mvp/skills/v101_weapon_skill_panel_model.gd")
const PANEL = preload("res://game/presentation/mvp/skills/v101_weapon_skill_panel.tscn")


func _clock(id: StringName, ticks: int) -> Model.CooldownRead:
	var clock := Model.CooldownRead.new()
	clock.family_id = id
	clock.remaining_ticks = ticks
	return clock


func _row(snapshot: V101WeaponSkillPanelModel, family: StringName) -> Model.Row:
	for item: Model.Row in snapshot.rows():
		if item.family_id == family:
			return item
	return null


func _states(panel: Control, family: String) -> Label:
	var container := panel.find_child("Family_" + family, true, false)
	return container.find_child("LiveCooldown", true, false) as Label


func _contains(outer: Rect2, content: Rect2) -> bool:
	return outer.grow(0.1).encloses(content)


func _assert_passive_tree(node: Node) -> void:
	if node is Control:
		var part: Control = node
		assert_eq(part.focus_mode, Control.FOCUS_NONE, str(part.name))
		assert_eq(part.mouse_filter, Control.MOUSE_FILTER_IGNORE, str(part.name))
		assert_false(part is BaseButton)
	for child: Node in node.get_children():
		_assert_passive_tree(child)


func test_only_matching_committed_family_can_be_ready_or_cooling() -> void:
	var rows := Model.authored_vi({&"wand": 150, &"sword": 180})
	var diag := ValidationResult.new()
	var ready := Model.create(rows, &"wand", _clock(&"wand", 0), diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(_row(ready, &"wand").live_state, Model.State.READY)
	assert_eq(_row(ready, &"wand").remaining_ticks, 0)
	assert_eq(_row(ready, &"sword").live_state, Model.State.REFERENCE_ONLY)
	assert_eq(_row(ready, &"sword").remaining_ticks, -1)
	assert_eq(_row(ready, &"sword").base_cooldown_ticks, 180)

	for absent: Model.CooldownRead in [null, _clock(&"wand", 0), _clock(&"sword", -1), _clock(&"sword", Model.MAX_TICKS + 1)]:
		var snapshot := Model.create(rows, &"sword", absent, diag)
		assert_eq(_row(snapshot, &"sword").live_state, Model.State.UNAVAILABLE)
		assert_eq(_row(snapshot, &"sword").remaining_ticks, -1)
		assert_eq(_row(snapshot, &"wand").live_state, Model.State.REFERENCE_ONLY)
	# The lane can still be cooling after a cross-family swap from a longer skill.
	var carried := Model.create(rows, &"wand", _clock(&"wand", 205), diag)
	assert_eq(_row(carried, &"wand").live_state, Model.State.COOLING_DOWN)
	assert_eq(_row(carried, &"wand").remaining_ticks, 205)
	assert_eq(_row(carried, &"wand").base_cooldown_ticks, 150)
	var unequipped := Model.create(rows, &"", _clock(&"wand", 0), diag)
	for item: Model.Row in unequipped.rows():
		assert_eq(item.live_state, Model.State.REFERENCE_ONLY)
	var other_subset := Model.create([rows[0]], &"wand", _clock(&"wand", 0), diag)
	assert_eq(other_subset.rows().size(), 1)
	assert_eq(other_subset.rows()[0].live_state, Model.State.REFERENCE_ONLY)


func test_projection_is_detached_strict_bounded_and_in_canonical_order() -> void:
	var input := Model.authored_vi({&"sword": 0, &"wand": 150.0})
	input.reverse()
	var clock := _clock(&"sword", 8)
	var diag := ValidationResult.new()
	var snapshot := Model.create(input, &"sword", clock, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(snapshot.rows().map(func(row: Model.Row) -> StringName: return row.family_id),
		V101ItemTemplate.TRIAL_FAMILIES)
	input[-1].active_text = "mutated"
	clock.remaining_ticks = 0
	var copy := snapshot.rows()
	copy[0].normal_text = "mutated"
	assert_ne(snapshot.rows()[0].active_text, "mutated")
	assert_ne(snapshot.rows()[0].normal_text, "mutated")
	assert_eq(snapshot.rows()[0].remaining_ticks, 8)
	assert_eq(_row(snapshot, &"sword").base_cooldown_ticks, 0)
	assert_eq(_row(snapshot, &"wand").base_cooldown_ticks, -1, "A non-integer source cannot create a duration.")
	diag = ValidationResult.new()
	var original := Model.authored_vi()
	assert_null(Model.create([original[0], original[0]], &"", null, diag))
	assert_true(diag.has_code(ValidationResult.CODE_DUPLICATE_ID))
	diag = ValidationResult.new()
	original.append(original[0])
	assert_null(Model.create(original, &"", null, diag))
	diag = ValidationResult.new()
	original = Model.authored_vi()
	original[0].title = "B".repeat(Model.MAX_TITLE_LENGTH + 1)
	assert_null(Model.create(original, &"", null, diag))
	diag = ValidationResult.new()
	original = Model.authored_vi()
	original[0].normal_text = "bad\nline"
	assert_null(Model.create(original, &"", null, diag))
	diag = ValidationResult.new()
	original = Model.authored_vi()
	assert_null(Model.create(original, &"bow", null, diag))


func test_fixed_sixty_hz_display_ceil_never_claims_ready_at_one_remaining_tick() -> void:
	var pairs := {-1: "Chưa có dữ liệu", 0: "0 giây", 1: "0,1 giây", 6: "0,1 giây",
		7: "0,2 giây", 59: "1 giây", 60: "1 giây", 61: "1,1 giây", 150: "2,5 giây"}
	for ticks: int in pairs:
		assert_eq(Model.seconds_vi(ticks), pairs[ticks])


func test_scene_shows_only_equipped_live_clock_and_updates_without_rebuild_or_running_time() -> void:
	var panel := PANEL.instantiate() as V101WeaponSkillPanel
	var rows := Model.authored_vi({&"wand": 150})
	var diag := ValidationResult.new()
	panel.show_snapshot(Model.create(rows, &"wand", _clock(&"wand", 1), diag))
	add_child_autofree(panel)
	await get_tree().process_frame
	var cached := _states(panel, "wand")
	assert_eq(cached.text, "Đang hồi · 0,1 giây")
	assert_false(_states(panel, "sword").visible)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(cached.text, "Đang hồi · 0,1 giây", "No new clock projection means no movement.")
	panel.show_snapshot(Model.create(rows, &"sword", _clock(&"wand", 0), diag))
	assert_true(is_same(cached, _states(panel, "wand")), "Static widgets survive timer/equipment updates.")
	assert_false(cached.visible)
	assert_eq(_states(panel, "sword").text, "Chưa có dữ liệu hồi chiêu")
	panel.show_snapshot(Model.create(rows, &"sword", _clock(&"sword", 0), diag))
	assert_eq(_states(panel, "sword").text, "Sẵn sàng")
	_assert_passive_tree(panel)
	panel.show_snapshot(null)
	assert_null(panel.find_child("Family_sword", true, false))
	assert_true((panel.find_child("Empty") as Label).visible)
	await get_tree().process_frame


func test_long_plain_vietnamese_text_and_equipped_marker_fit_two_actual_viewports() -> void:
	var rows := Model.authored_vi({&"sword": 180, &"wand": 150})
	for item: Model.Row in rows:
		item.title = "Tên vũ khí dài bằng tiếng Việt " + item.title
		item.active_text = "[b] Chữ gốc phải giữ nguyên. [/b] " + item.active_text
		item.normal_text += " Đòn đánh chỉ mô tả nhịp và phạm vi để người chơi đối chiếu."
		item.passive_text += " Mô tả này không tự thay đổi chỉ số nhân vật đang lưu."
	for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var vp := SubViewport.new()
		vp.size = resolution
		add_child_autofree(vp)
		var panel := PANEL.instantiate() as V101WeaponSkillPanel
		panel.position = Vector2(24.0, 24.0)
		panel.size = Vector2(1080.0 if resolution.x == 1280 else 1300.0, 520.0)
		vp.add_child(panel)
		var diag := ValidationResult.new()
		panel.show_snapshot(Model.create(rows, &"sword", _clock(&"sword", 121), diag))
		assert_true(diag.is_valid(), diag.summary())
		await get_tree().process_frame
		await get_tree().process_frame
		var screen := Rect2(Vector2.ZERO, Vector2(resolution))
		var content := panel.get_global_rect()
		assert_eq(vp.size, resolution)
		assert_true(_contains(screen, content), "Whole panel within the unscaled viewport %s, got %s" % [resolution, content])
		var longest := 0
		for item: Model.Row in rows:
			var node := panel.find_child("Family_" + String(item.family_id), true, false) as Control
			assert_true(_contains(content, node.get_global_rect()), String(item.family_id))
			var normal := node.find_child("NormalText", true, false) as Label
			var active := node.find_child("ActiveText", true, false) as Label
			var passive := node.find_child("PassiveText", true, false) as Label
			assert_lt(normal.get_global_rect().end.x, active.get_global_rect().position.x)
			assert_lt(active.get_global_rect().end.x, passive.get_global_rect().position.x)
			longest = maxi(longest, active.get_line_count())
			assert_eq(active.text, item.active_text, "Plain text never interprets BBCode.")
			assert_true(_contains(node.get_global_rect(), active.get_global_rect()))
			assert_true(active.size.y >= active.get_minimum_size().y)
		assert_gt(longest, 1, "Long plain descriptions really wrap in the viewport.")
		print("skill panel viewport=", resolution, " rect=", content, " minimum_size=", panel.get_combined_minimum_size(), " wrapped_lines=", longest)
		assert_eq(_states(panel, "sword").text, "Đang hồi · 2,1 giây")
