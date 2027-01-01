extends GutTest
## V08: the icon skill button is a real Button that only presses when ready, follows the cooldown view,
## keeps keyboard focus across busy/ready changes, and the skill bar re-skins itself from content facts.

const Model = preload("res://game/presentation/hud/skill_cooldown_model.gd")
const Cluster = preload("res://game/presentation/hud/skill_cluster.gd")
const Facts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")
const Tile = preload("res://game/presentation/hud/skill_tile.gd")
const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")
const SkillBtn = preload("res://game/presentation/hud/skill_button.gd")

var _presses: int = 0


func _count() -> void:
	_presses += 1


func _view(state: int, remaining: int = 0, total: int = 0) -> Dictionary:
	return {"state": state, "remaining_ticks": remaining, "total_ticks": total,
		"fraction": float(remaining) / float(total) if total > 0 else 0.0,
		"seconds_text": Model.seconds_text(remaining), "family": &"sword", "action_id": &"w1_sword_active"}


func _build() -> Dictionary:
	_presses = 0
	var host := Control.new()
	host.size = Vector2(600.0, 200.0)
	add_child_autofree(host)
	var controls := Cluster.build(host, &"sword", _count)
	await wait_process_frames(2)
	return controls


## V101-D111/D119: the bar holds the one skill that is used; normal and passive left the fight.
func test_the_bar_holds_a_square_active_button_and_no_passive_tiles() -> void:
	var controls: Dictionary = await _build()
	var button := controls["active"] as Button
	assert_not_null(button)
	assert_eq(button.name, &"W2WeaponActive")
	assert_eq(button.custom_minimum_size, Vector2(SkillBtn.DIAMETER, SkillBtn.DIAMETER))
	assert_eq(button.text, "", "icon button: no caption text")
	var root := controls["root"] as Node
	assert_eq(root.name, &"SkillCluster")
	assert_eq((controls["row"] as Node).get_child_count(), 1, "the weapon skill, before any class strip docks")
	assert_null(root.find_child("SkillNormal", true, false))
	assert_null(root.find_child("SkillPassive", true, false))
	assert_eq(SkillBtn.DIAMETER, 72.0, "the same square as a class slot")


func test_only_ready_state_is_pressable_and_press_reaches_the_same_callable() -> void:
	var controls: Dictionary = await _build()
	var button := controls["active"] as SkillBtn
	button.apply_view(_view(Model.State.READY), "tip", 60.0)
	assert_false(button.disabled)
	button.pressed.emit()
	assert_eq(_presses, 1)
	for state: int in [Model.State.COOLDOWN, Model.State.BUSY, Model.State.UNAVAILABLE]:
		button.apply_view(_view(state, 90 if state == Model.State.COOLDOWN else 0, 180), "tip", 60.0)
		assert_true(button.disabled, "state %d is inert" % state)
	button.apply_view(_view(Model.State.READY), "tip", 60.0)
	assert_false(button.disabled)


func test_busy_flapping_keeps_keyboard_focus_and_the_same_node() -> void:
	var controls: Dictionary = await _build()
	var button := controls["active"] as SkillBtn
	button.apply_view(_view(Model.State.READY), "tip", 60.0)
	button.grab_focus()
	assert_true(button.has_focus())
	for index: int in 12:
		button.apply_view(_view(Model.State.READY if index % 2 == 0 else Model.State.BUSY), "tip", 60.0)
		assert_true(button.has_focus(), "a busy dim never drops focus")
	assert_same(controls["active"], button)


func test_cooldown_view_exposes_remaining_and_extrapolates_without_exceeding_it() -> void:
	var controls: Dictionary = await _build()
	var button := controls["active"] as SkillBtn
	button.apply_view(_view(Model.State.COOLDOWN, 120, 180), "tip", 240.0)
	assert_eq(int(button.view["remaining_ticks"]), 120)
	var shown := button.displayed_ticks()
	assert_lte(shown, 120.0)
	assert_gte(shown, 0.0)
	button.apply_view(_view(Model.State.COOLDOWN, 120, 180), "tip", 0.0)
	assert_eq(button.displayed_ticks(), 120.0, "paused: no extrapolation")
	button.apply_view(_view(Model.State.READY), "tip", 60.0)
	assert_eq(button.displayed_ticks(), 0.0)


func test_cooldown_never_displays_below_one_tick_before_ready() -> void:
	var controls: Dictionary = await _build()
	var button := controls["active"] as SkillBtn
	button.apply_view(_view(Model.State.COOLDOWN, 2, 180), "tip", 100000.0)
	await wait_seconds(0.05)
	assert_eq(button.displayed_ticks(), 1.0, "extrapolation holds at 1 tick until the authority says ready")
	button.apply_view(_view(Model.State.READY), "tip", 60.0)
	assert_eq(button.displayed_ticks(), 0.0)


func test_q_shortcut_is_ignored_while_the_pack_is_open() -> void:
	var controls: Dictionary = await _build()
	var button := controls["active"] as SkillBtn
	button.apply_view(_view(Model.State.READY), "tip", 60.0)
	var q := InputEventKey.new()
	q.physical_keycode = KEY_Q
	q.pressed = true
	assert_true(button.shortcut.matches_event(q), "Q fires the skill normally")
	button.set_shortcut_blocked(true)
	assert_true(button.is_shortcut_blocked())
	assert_null(button.shortcut, "no shortcut while the Pack is open")
	button.set_shortcut_blocked(false)
	assert_false(button.is_shortcut_blocked())
	assert_true(button.shortcut.matches_event(q), "Q is restored when the Pack closes")


func test_key_shortcut_is_q_and_matches_the_hint() -> void:
	var controls: Dictionary = await _build()
	var button := controls["active"] as SkillBtn
	assert_not_null(button.shortcut)
	var key := button.shortcut.events[0] as InputEventKey
	assert_eq(key.physical_keycode, KEY_Q)
	assert_eq(SkillBtn.KEY_HINT, "Q")


func test_family_change_reskins_the_button_and_the_tiles_read_authored_content() -> void:
	var controls: Dictionary = await _build()
	Cluster.set_family(controls, &"dagger")
	var facts := Facts.for_family(&"dagger")
	assert_eq((controls["active"] as SkillBtn).family(), &"dagger")
	# The menu still draws these tiles from the same facts.
	for role: String in ["normal", "passive"]:
		var tile: Tile = autofree(Tile.new())
		tile.show_skill(StringName("skill_dagger_" + role), role, facts[role]["number"], facts[role]["tip"])
		assert_eq(tile.number_text, facts[role]["number"])
		assert_string_contains(tile.tooltip_text, "Dagger")


func test_tooltip_reports_state_without_a_wall_of_text() -> void:
	var ready_tip := Cluster.active_tooltip(&"sword", _view(Model.State.READY))
	assert_string_contains(ready_tip, "[Q]")
	var cooling_tip := Cluster.active_tooltip(&"sword", _view(Model.State.COOLDOWN, 90, 180))
	assert_string_contains(cooling_tip, "Ready in 1.5s")
	assert_lt(cooling_tip.length(), 160)
	assert_string_contains(Cluster.active_tooltip(&"sword", _view(Model.State.BUSY)), "Waiting")

func test_all_present_skill_numbers_fit_clear_of_glyph_after_layout() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var tiles := {}
	for role: String in ["normal", "passive"]:
		tiles[role] = Tile.new()
		host.add_child(tiles[role])
	await wait_process_frames(2)
	for family: String in Registry.FAMILIES:
		for role: String in ["normal", "passive"]:
			var tile: Tile = tiles[role]
			var fact: Dictionary = Facts.for_family(StringName(family))[role]
			tile.show_skill(StringName("skill_%s_%s" % [family, role]), role, fact["number"], fact["tip"])
			if tile.number_text.is_empty():
				assert_true(tile.number_layout().is_empty(), "%s %s has no pill" % [family, role])
				continue
			var number := tile.number_layout()
			var rect: Rect2 = number["rect"]
			assert_true(Rect2(Vector2.ZERO, tile.size).encloses(rect), "%s %s pill stays inside its tile" % [family, role])
			assert_false(rect.intersects(tile.icon_rect()), "%s %s pill leaves glyph fully visible" % [family, role])
			var measured := tile.get_theme_default_font().get_string_size(tile.number_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, number["font_size"]).x
			assert_lte(measured, rect.size.x - 2.0 * Tile.PILL_PAD, "%s %s does not truncate" % [family, role])
	var passive: Tile = tiles["passive"]
	passive.show_skill(&"skill_dagger_passive", "passive", Facts.for_family(&"dagger")["passive"]["number"], "")
	assert_eq(passive.number_text, "+5% AGI")


func test_cooling_keeps_full_icon_and_has_no_number_plate() -> void:
	var extent := Vector2.ONE * SkillBtn.DIAMETER
	assert_eq(SkillBtn.layout(extent, true), SkillBtn.layout(extent, false))
	assert_false(SkillBtn.layout(extent, true).has("number"))


func test_auto_mark_stays_clear_of_glyph_number_and_key() -> void:
	var extent := Vector2.ONE * SkillBtn.DIAMETER
	for cooling: bool in [false, true]:
		var parts := SkillBtn.layout(extent, cooling)
		var auto: Rect2 = parts["auto"]
		assert_true(Rect2(Vector2.ZERO, extent).encloses(auto))
		for part: String in ["icon", "key"]:
			assert_false(auto.intersects(parts[part]), "%s cooling=%s" % [part, cooling])
	var cooling_parts := SkillBtn.layout(extent, true)
	for part: String in ["icon"]:
		assert_false((cooling_parts["key"] as Rect2).intersects(cooling_parts[part]), part)


func test_active_art_and_key_fit_inside_the_button_at_the_shipped_size() -> void:
	var extent := Vector2.ONE * SkillBtn.DIAMETER
	var parts := SkillBtn.layout(extent, true)
	var button := Rect2(Vector2.ZERO, extent)
	for key: String in ["key", "auto", "icon"]:
		assert_true(button.encloses(parts[key]), key)
	assert_false(parts["key"].intersects(parts["icon"]))
	assert_false(parts["auto"].intersects(parts["icon"]))


func test_a_cooldown_rate_change_keeps_the_same_sweep_bucket_and_pauses() -> void:
	var controls: Dictionary = await _build()
	var button := controls["active"] as SkillBtn
	button.apply_view(_view(Model.State.COOLDOWN, 358, 720), "cooling", 0.0)
	var first := button._current_sweep()
	button.apply_view(_view(Model.State.COOLDOWN, 357, 720), "cooling", 0.0)
	assert_eq(button._current_sweep(), first)
	button.apply_view(_view(Model.State.COOLDOWN, 351, 720), "cooling", 0.0)
	assert_lt(button._current_sweep(), first)
	assert_false(button.is_processing())
	button.apply_view(_view(Model.State.COOLDOWN, 351, 720), "cooling", 240.0)
	assert_true(button.is_processing())
	button.apply_view(_view(Model.State.COOLDOWN, 351, 720), "paused", 0.0)
	assert_false(button.is_processing())
	assert_eq(button.displayed_ticks(), 351.0)
	assert_eq(button.tooltip_text, "paused")
