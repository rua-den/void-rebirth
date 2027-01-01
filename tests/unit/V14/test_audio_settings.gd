extends GutTest
## V14 settings card: preferences file, card behaviour and the one-per-run victory fanfare.

const AudioPanel = preload("res://game/presentation/hud/audio_panel.gd")
const Enemies = preload("res://tests/unit/V04/enemy_test_support.gd")
const PATH: String = "user://test_v14_audio_settings.cfg"

var _a: AudioDirector
var _panel: AudioPanel


func before_each() -> void:
	DirAccess.remove_absolute(PATH)
	_a = AudioDirector.new()
	add_child_autofree(_a)
	_panel = AudioPanel.new(_a, AudioPrefs.load_from(PATH))
	add_child_autofree(_panel)


func after_each() -> void:
	DirAccess.remove_absolute(PATH)
	_a.set_master_volume(1.0)
	_a.set_music_volume(1.0)
	_a.set_sfx_volume(1.0)
	_a.set_muted(false)


func _slider(key: String) -> HSlider:
	return _panel.find_child("Audio_" + key, true, false) as HSlider


func _write(text: String) -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _is_default(prefs: AudioPrefs) -> bool:
	return prefs.master == 1.0 and prefs.music == 0.6 and prefs.sfx == 1.0 and not prefs.muted and not prefs.reduced_effects


func test_missing_damaged_and_out_of_range_files_give_defaults() -> void:
	assert_true(_is_default(AudioPrefs.load_from(PATH)), "missing")
	for text: String in ["", "\u00e9\u00ff garbage", "[audio\nmaster=", "[audio]\nmaster=7\nmusic=-1\nsfx=nan\nmuted=3\n",
			"[audio]\nmaster=Object(Node,\"a\":1)\n", "[other]\nmaster=0.1\n", "x".repeat(9000)]:
		_write(text)
		assert_true(_is_default(AudioPrefs.load_from(PATH)), text.left(30))
	_write("[audio]\nmaster=0.5\nmusic=2\n")
	var partial := AudioPrefs.load_from(PATH)
	assert_eq(partial.master, 0.5)
	assert_eq(partial.music, 0.6)


func test_slider_applies_live_and_persists_across_a_reload() -> void:
	_panel.open()
	_slider("music").value = 25.0
	_slider("master").value = 80.0
	_slider("sfx").value = 0.0
	assert_almost_eq(_a.music_volume(), 0.25, 0.001, "live, before closing")
	assert_almost_eq(_a.bus_volume_db(&"Music"), linear_to_db(0.25), 0.01)
	_panel.close()
	var prefs := AudioPrefs.load_from(PATH)
	assert_almost_eq(prefs.music, 0.25, 0.001)
	assert_almost_eq(prefs.master, 0.8, 0.001)
	assert_eq(prefs.sfx, 0.0)


class RetryPrefs extends AudioPrefs:
	var attempts := 0

	func save() -> Error:
		attempts += 1
		return ERR_CANT_CREATE if attempts == 1 else super.save()


func test_failed_save_reports_once_and_retries_without_another_edit() -> void:
	var prefs := RetryPrefs.new()
	prefs.path = PATH
	var panel := AudioPanel.new(_a, prefs)
	add_child_autofree(panel)
	watch_signals(panel)
	panel.open()
	(panel.find_child("Audio_music", true, false) as HSlider).value = 35.0
	panel.close()
	assert_signal_emit_count(panel, "save_failed", 1)
	assert_almost_eq(_a.music_volume(), 0.35, 0.001)
	assert_false(FileAccess.file_exists(PATH))
	panel.open()
	panel.close()
	assert_almost_eq(AudioPrefs.load_from(PATH).music, 0.35, 0.001)
	panel.open()
	panel.close()
	assert_eq(prefs.attempts, 2)
	assert_signal_emit_count(panel, "save_failed", 1)


func test_mute_applies_persists_and_reopens_as_set() -> void:
	_panel.open()
	var mute := _panel.find_child("AudioMute", true, false) as Button
	mute.button_pressed = true
	assert_true(_a.is_muted())
	assert_true(AudioPrefs.load_from(PATH).muted)
	_panel.close()
	_panel.open()
	assert_eq(mute.text, "ON")


func test_reduced_effects_saves_signals_and_obeys_the_launch_option() -> void:
	_panel.open()
	watch_signals(_panel)
	var toggle := _panel.find_child("ReducedEffects", true, false) as Button
	assert_false(toggle.button_pressed, "default off")
	toggle.button_pressed = true
	assert_signal_emitted_with_parameters(_panel, "reduced_effects_changed", [true])
	assert_true(AudioPrefs.load_from(PATH).reduced_effects)
	var forced := AudioPanel.new(_a, AudioPrefs.load_from(PATH + ".none"), true)
	add_child_autofree(forced)
	forced.open()
	var locked := forced.find_child("ReducedEffects", true, false) as Button
	assert_true(locked.button_pressed and locked.disabled)


func test_stop_on_full_pack_default_off_and_retains_other_display_preferences() -> void:
	_write("[display]\nreduced_effects=true\nfloor_items=false\nauto_pickup=false\nloot_tier=2\n")
	var prefs := AudioPrefs.load_from(PATH)
	assert_ne(prefs.get("stop_on_full_pack"), true, "Old settings default to continuing.")
	var panel := AudioPanel.new(_a, prefs)
	add_child_autofree(panel)
	panel.open()
	var toggle := panel.find_child("stop_on_full_pack", true, false) as Button
	assert_not_null(toggle, "Settings exposes the Farm stop option.")
	if toggle == null:
		return
	assert_false(toggle.button_pressed)
	watch_signals(panel)
	toggle.button_pressed = true
	assert_signal_emitted(panel, "display_changed")
	var reopened := AudioPrefs.load_from(PATH)
	assert_true(bool(reopened.get("stop_on_full_pack")))
	assert_true(reopened.reduced_effects)
	assert_false(reopened.floor_items)
	assert_false(reopened.auto_pickup)
	assert_eq(reopened.loot_tier, 2)
	toggle.button_pressed = false
	assert_false(bool(AudioPrefs.load_from(PATH).get("stop_on_full_pack")))


func test_the_shell_applies_the_saved_choice_at_launch_and_on_toggle() -> void:
	var prefs := AudioPrefs.load_from(PATH)
	prefs.reduced_effects = true
	prefs.save()
	var shell: Node = load("res://game/presentation/mvp/mvp_main.tscn").instantiate()
	shell.set_script(load("res://tests/support/v101_mvp_scene_fixture.gd"))
	assert_true(bool(shell.call("inject_fixture",
		ProfileSaveStore.create("user://v14_settings_%d" % Time.get_ticks_usec()), null)))
	shell.set("audio_prefs_path", PATH)
	add_child_autofree(shell)
	var arena := shell.get("_arena_view") as ArenaView
	assert_true(arena.fx_layer().is_reduced())
	var toggle := shell.find_child("ReducedEffects", true, false) as Button
	(shell.get("_audio_panel") as AudioPanel).open()
	toggle.button_pressed = false
	assert_false(arena.fx_layer().is_reduced())


func test_master_and_effects_play_a_test_sound_and_music_does_not() -> void:
	_panel.open()
	_slider("music").value = 30.0
	assert_eq(_a.recent_requests().size(), 0)
	_slider("sfx").value = 50.0
	assert_eq(_a.recent_requests().size(), 1)


func test_keyboard_focus_moves_within_the_card_and_arrows_change_the_slider() -> void:
	_panel.open()
	assert_eq(get_viewport().gui_get_focus_owner(), _slider("master"))
	var seen: Array[String] = []
	for step: int in 16:
		var owner := get_viewport().gui_get_focus_owner()
		seen.append(String(owner.name))
		owner.find_valid_focus_neighbor(SIDE_BOTTOM).grab_focus()
	assert_eq(seen, ["Audio_master", "Audio_music", "Audio_sfx", "AudioMute", "ReducedEffects", "floor_items", "show_fps", "kill_streak",
		"stop_on_full_pack", "AutoPickup", "loot_grade", "loot_tier", "loot_slot", "ResetLoot", "AudioClose", "language"] as Array[String])
	assert_eq(get_viewport().gui_get_focus_owner(), _slider("master"), "wraps")
	var press := InputEventKey.new()
	press.keycode = KEY_LEFT
	press.physical_keycode = KEY_LEFT
	press.pressed = true
	get_viewport().push_input(press)
	assert_eq(_slider("master").value, 95.0)


func test_cancel_closes_and_saves() -> void:
	_panel.open()
	_slider("music").value = 40.0
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	get_viewport().push_input(cancel)
	assert_false(_panel.is_open())
	assert_almost_eq(AudioPrefs.load_from(PATH).music, 0.4, 0.001)


func test_victory_fanfare_plays_for_the_first_boss_kill_of_a_run_only() -> void:
	_a.bind_player(1, &"warrior")
	_a.set_scene_mode(&"combat")
	_a.bind_boss(9)
	_a.apply_events(AudioTestRows.rows([AudioTestRows.death(1, 9)]))
	assert_eq(_a.ambient_state()["stinger"], &"victory")
	for i: int in 140:
		_a.advance(0.1)
	_a.bind_boss(11)
	_a.apply_events(AudioTestRows.rows([AudioTestRows.death(2, 11)]))
	assert_eq(_a.ambient_state()["stinger"], &"", "later kill of the same run")
	_a.clear()
	_a.bind_player(1, &"warrior")
	_a.bind_boss(9)
	_a.apply_events(AudioTestRows.rows([AudioTestRows.death(1, 9)]))
	assert_eq(_a.ambient_state()["stinger"], &"victory", "next run")


func test_enemy_art_has_no_setting_and_old_saved_choices_are_ignored() -> void:
	_panel.open()
	for key: String in ["enemy_motion", "enemy_clarity"]:
		assert_null(_panel.find_child(key, true, false), key)
	for label: Node in _panel.find_children("*", "Label", true, false):
		assert_false("R01" in (label as Label).text or "High-detail" in (label as Label).text)
	_panel.close()
	_write("[display]\nlanguage=1\nenemy_motion=true\nenemy_clarity=false\nenemy_clarity_v2=false\n")
	var prefs := AudioPrefs.load_from(PATH)
	assert_eq(prefs.language, 1, "the rest of an old file still loads")
	assert_null(prefs.get("enemy_motion"))
	assert_null(prefs.get("enemy_clarity"))
	assert_eq(prefs.save(), OK)
	assert_false(FileAccess.get_file_as_string(PATH).contains("enemy_"))


func test_display_options_persist_independently() -> void:
	_panel.open()
	for key: String in AudioPrefs.DISPLAY_FLAGS:
		var toggle := _panel.find_child(key, true, false) as Button
		assert_not_null(toggle)
		var was_on := toggle.button_pressed
		toggle.button_pressed = not was_on
		assert_eq(AudioPrefs.load_from(PATH).get(key), not was_on)
	_panel.close()
	var saved := AudioPrefs.load_from(PATH)
	assert_false(saved.floor_items)
	assert_true(saved.show_fps)
	assert_false(saved.kill_streak)


func test_locale_and_loot_filters_persist_and_reset_independently() -> void:
	var language = preload("res://game/presentation/ui/shared/vietnamese.gd")
	_write("[display]\nlanguage=4\nloot_slot=19\n")
	var defaults := AudioPrefs.load_from(PATH)
	assert_eq(defaults.language, 0)
	assert_eq(defaults.loot_slot, 0)
	_panel.open()
	for key: String in ["language", "loot_grade", "loot_tier", "loot_slot"]:
		var option := _panel.find_child(key, true, false) as OptionButton
		option.select(1)
		option.item_selected.emit(1)
	var saved := AudioPrefs.load_from(PATH)
	assert_eq(saved.language, 1)
	assert_eq(saved.pickup_rules(), {"enabled": true, "grade": 1, "tier": 2, "slot": &"weapon"})
	_panel._reset_filters()
	var reset := AudioPrefs.load_from(PATH)
	assert_eq(reset.language, 1)
	assert_eq(reset.pickup_rules(), defaults.pickup_rules())
	var previous := TranslationServer.get_locale()
	language.apply(saved.language)
	assert_eq(tr("SETTINGS"), "CÀI ĐẶT")
	assert_eq(tr("Sword\nEmpty slot"), "Kiếm\nÔ trống")
	assert_eq(tr("Arcane Nova"), "Bùng nổ phép")
	assert_eq(tr("Kane"), "Kane")
	language.apply(0)
	assert_eq(tr("SETTINGS"), "SETTINGS")
	TranslationServer.set_locale(previous)


func test_vietnamese_dynamic_labels_and_tooltips_follow_live_locale() -> void:
	var language = preload("res://game/presentation/ui/shared/vietnamese.gd")
	var previous := TranslationServer.get_locale()
	language.apply(1)
	assert_eq(tr("Rank I progress"), "Tiến độ bậc I")
	assert_eq(tr("Weapon   /   Inactive · Empty slot"), "Vũ khí   /   Chưa dùng · Ô trống")
	assert_eq(tr("Arcane Nova is still cooling down."), "Bùng nổ phép đang hồi chiêu.")
	assert_eq(tr("Tier 2 · Tideward Helm and Drowned Rosary favored"),
		"Bậc 2 · Ưu tiên Mũ Hộ Triều và Tràng hạt Đắm Chìm")
	assert_eq(tr("LEVEL 2  ·  24 XP to go\nOPEN HOLLOW MARSH"),
		"CẤP 2  ·  Còn thiếu 24 KN\nMỞ ĐẦM LẦY HOANG")
	assert_eq(tr("Salvage for 17 Gold and 2 Cogs."), "Phân giải để nhận 17 vàng và 2 bánh răng.")
	assert_eq(tr("Slot %d / %d") % [2, 5], "Ô 2 / 5")
	assert_eq(tr("1 point to spend"), "Còn 1 điểm chưa dùng")
	assert_eq(tr("3 points to spend"), "Còn 3 điểm chưa dùng")
	assert_eq(tr("AUTO"), "TỰ ĐỘNG")
	assert_eq(tr("Hollow leaf · shelter inside"), "Nấp trong lá rỗng")
	language.apply(0)
	assert_eq(tr("Rank I progress"), "Rank I progress")
	assert_eq(tr("Arcane Nova is still cooling down."), "Arcane Nova is still cooling down.")
	TranslationServer.set_locale(previous)


func test_localized_combat_plates_and_mastered_codex_percentages() -> void:
	var language = preload("res://game/presentation/ui/shared/vietnamese.gd")
	var codex = preload("res://game/application/composition/v101_codex.gd")
	var previous := TranslationServer.get_locale()
	var row := {"economy": codex.initial(), "equipment": {}, "world_progress": {"area_unlocks": []}}
	row.economy.kills.grunt = 500
	var page_text := ""
	for page: Dictionary in codex.project(row, null, {}, "").pages:
		if page.id == "grunt":
			page_text = page.detail
	language.apply(1)
	assert_true(tr(page_text).begins_with("Quái · Đã tinh thông"))
	assert_true(tr(page_text).contains("Tỉ lệ rơi cơ bản"))
	assert_true(tr(page_text).contains("Tiền tuyến"))
	assert_eq(tr(page_text).count("%"), 2)
	assert_eq(tr("Hasted Grunt"), "Lính nhanh nhẹn")
	assert_eq(tr("PACK  50 / 50  ·  +3 on floor"), "%s  ·  +3 trên sân" % tr("PACK  50 / 50"))
	assert_eq(tr("Pack full: Sword lost"), "Túi đầy, mất Kiếm")
	assert_eq(tr("LAMENT · SHELTER INSIDE"), "AI OÁN · NẤP BÊN TRONG")
	assert_eq(tr("area_02"), "area_02")
	language.apply(0)
	assert_eq(tr(page_text), page_text)
	assert_eq(tr("Hasted Grunt"), "Hasted Grunt")
	TranslationServer.set_locale(previous)


func test_rank_panel_allows_translation_of_its_readout() -> void:
	var scene := preload("res://game/presentation/mvp/rank_progression/v101_rank_progression_status.tscn")
	var panel := scene.instantiate()
	add_child_autofree(panel)
	assert_true(panel.get_node("Readout/Title").can_auto_translate())
	assert_true(panel.get_node("Readout/StatusLine").can_auto_translate())


func test_vi_runtime_combat_tips_and_bounty_controls_round_trip() -> void:
	var language = preload("res://game/presentation/ui/shared/vietnamese.gd")
	var facts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")
	var screen = autofree(preload("res://game/presentation/screens/bounty/bounty_screen.gd").new())
	screen._widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd").new()
	screen._body = VBoxContainer.new()
	screen.add_child(screen._body)
	var chests: Array = []
	for i: int in 17:
		chests.append({"chest_id": str(i), "label": ""})
	screen._render_bounties({}, {"cards": [], "chests": chests, "claimed_total": 0,
		"pack_full": false, "first_clear_waiting": [], "pending_chests": 0})
	var prior := TranslationServer.get_locale()
	var expected := {
		"gloves": ["passive", "Nội tại Găng · +5% VIT, +3% STR khi trang bị"],
		"bow": ["passive", "Nội tại Cung · +5% TỐC ĐỘ ĐẠN, +3% Công khi trang bị"],
		"curved_sword": ["passive", "Nội tại Kiếm cong · +5% AGI, +4 TỐC CHẠY khi trang bị"],
		"claws": ["normal", "Đòn thường của vuốt · 35% sát thương × 3 đòn"],
		"knuckle_dusters": ["normal", "Đòn thường của tay gấu · 36% sát thương × 2 đòn"],
		"dual_blades": ["normal", "Đòn thường của song đao · 30% sát thương × 2 đòn"],
		"spellbook": ["normal", "Đòn thường của sách phép · 60% sát thương × 2 đòn"],
		"dagger": ["active", "Chiêu chủ động của dao găm · Tổng 160% qua 3 đòn + 10% AGI sát thương · hồi chiêu 4s"],
		"rod": ["normal", "Đòn thường của trượng · 95% sát thương + 47.5% lên tối đa 3 mục tiêu khác"],
	}
	var toast = preload("res://game/presentation/hud/toast_chips.gd").new()
	toast.push_reward(0, 0, 1, {}, 0, 0, toast.WARN_FULL)
	var single: String = toast.pack_loss_text()
	toast.push_reward(1, 0, 1, {}, 0, 0, toast.WARN_FULL)
	var multiple: String = toast.pack_loss_text()
	for choice: int in [1, 0]:
		language.apply(choice)
		for family: StringName in [&"saber", &"claws"]:
			var passive_tip: String = facts.for_family(family)["passive"].tip
			var vi_tip := "Nội tại Đao · +10% công vật lý lên mục tiêu đầy máu khi trang bị" if family == &"saber" else "Nội tại Vuốt · +2% hút máu theo sát thương gây ra khi trang bị"
			assert_eq(tr(passive_tip), vi_tip if choice == 1 else passive_tip)
		for id: String in expected:
			var tip: String = facts.for_family(StringName(id))[expected[id][0]].tip
			assert_eq(tr(tip), expected[id][1] if choice == 1 else tip, id)
		for index: int in [0, 16]:
			var button := screen._body.get_node("ChestQueue/Chest_%s" % index) as Button
			var expected_text := ("MỞ RƯƠNG %d" if choice == 1 else "OPEN CHEST %d") % (index + 1)
			assert_eq(tr(button.text), expected_text)
		assert_eq(tr("Chest"), "Áo" if choice == 1 else "Chest")
		assert_eq(tr("Picked up 3. Pack full: 2 left on the floor."),
			"Đã nhặt 3. Túi đầy, còn 2 món trên sân." if choice == 1 else "Picked up 3. Pack full: 2 left on the floor.")
		assert_eq(tr("Swap weapons in battle."), "Trong trận, hãy đổi sang vũ khí khác." if choice == 1 else "Swap weapons in battle.")
		assert_eq(tr(single), "Túi đầy  ·  Mất 1 món" if choice == 1 else single)
		assert_eq(tr(multiple), "Túi đầy  ·  Mất 2 món" if choice == 1 else multiple)
	TranslationServer.set_locale(prior)



func test_the_shell_passes_the_stage_wave_before_it_draws_and_rift_stays_painted() -> void:
	var shell: Node = load("res://game/presentation/mvp/mvp_main.tscn").instantiate()
	shell.set_script(load("res://tests/support/v101_mvp_scene_fixture.gd"))
	assert_true(bool(shell.call("inject_fixture",
		ProfileSaveStore.create("user://v14_two_forms_%d" % Time.get_ticks_usec()), null)))
	shell.set("audio_prefs_path", PATH)
	add_child_autofree(shell)
	var game: MvpGame = shell.get("_game")
	var layer: EnemyLayer = (shell.get("_arena_view") as ArenaView).enemy_layer()
	var actors: Array[CombatantSnapshot] = []
	# [stage wave, run mode, expects R01]
	var cases: Array = [[10, "CONQUEST", false], [11, "CONQUEST", true], [15, "FARM", true], [15, "RIFT", false]]
	for i in cases.size():
		game.director.run.wave = cases[i][0]
		shell.set("_last_model", {"run_mode": cases[i][1]})
		actors.append(Enemies.actor(i + 1, &"grunt", Vector2(i * 100, 0), 100))
		shell.call("_on_simulation_advanced", Enemies.snapshot(actors, i + 1))
		var view := layer.view_for(ActorRef.create(Enemies.GEN, i + 1))
		assert_eq(view.has_node("R01Art"), cases[i][2], "%s wave %d" % [cases[i][1], cases[i][0]])
		assert_eq(view.has_node("GruntClarity"), not cases[i][2], "painted otherwise")


func test_away_summary_shows_four_hour_cap_in_live_both_languages() -> void:
	var language := preload("res://game/presentation/ui/shared/vietnamese.gd")
	var previous := TranslationServer.get_locale()
	language.apply(0)
	var summary := preload("res://game/presentation/screens/menu/away_summary.gd").new()
	add_child_autofree(summary)
	# Detached display fixture only; reward/cap arithmetic is covered by the real offline owner.
	summary.setup({"area": "area_01", "seconds": 14400, "xp": 2694384,
		"gold": 15120, "cogs": 3456, "overflow": {"xp": 0, "gold": 0, "cogs": 0},
		"levels": 0, "milestones": []}, preload("res://game/presentation/ui/shared/ui_widgets.gd").new(), func(): pass)
	await wait_frames(2)
	var cap: Label
	for node: Node in summary.find_children("*", "Label", true, false):
		var label := node as Label
		if "min credited" in label.text:
			cap = label
			break
	assert_not_null(cap, "actual summary cap label")
	if cap != null:
		assert_eq(cap.atr(cap.text), "240 min credited · 50% of best Farm rate · 4 h cap")
		language.apply(1)
		await wait_frames(2)
		assert_eq(cap.atr(cap.text), "Tính 240 phút · 50% tốc độ cày tốt nhất · Tối đa 4 giờ")
		language.apply(0)
		await wait_frames(2)
		assert_eq(cap.atr(cap.text), "240 min credited · 50% of best Farm rate · 4 h cap")
	TranslationServer.set_locale(previous)
