extends GutTest
## V101-D91/D102: the real menu offers the promotion, lists what is missing, promotes on a press
## and names the new rank in both languages. Mockup fixture data only.

const Fixture := preload("res://tests/support/v101_rank_fixture.gd")
const SceneFixture := preload("res://tests/support/v101_mvp_scene_fixture.gd")
const Translations := preload("res://game/presentation/ui/shared/vietnamese.gd")
const Confirmation := preload("res://game/presentation/mvp/rank_progression/v101_rank_profession_confirmation.gd")
const SkillBuild := preload("res://game/presentation/screens/skill_build/skill_build_model.gd")
const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY

var _owns := false
var _view: SubViewport
var _main: Control
var _games: Array[MvpGame] = []
var _quit_policy := true


func _guard() -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and expected.is_absolute_path() and actual == expected
	assert_true(safe, "Use only the pinned runner's disposable user root.")
	if not safe or (DirAccess.dir_exists_absolute(DIRECTORY) and not DirAccess.get_files_at(DIRECTORY).is_empty()):
		assert_false(safe, "Existing prepared profile directory.")
		return false
	_owns = true
	_quit_policy = get_tree().auto_accept_quit
	return true


func after_each() -> void:
	await _unmount()
	Translations.apply(0)
	for game: MvpGame in _games:
		game.session.dispose()
	_games.clear()
	if not _owns:
		return
	for name: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + name)
	get_tree().auto_accept_quit = _quit_policy
	_owns = false


func _runtime() -> V101ProfileRuntime:
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(diag)
	assert_not_null(runtime, diag.summary())
	return runtime


func _write(kind: StringName) -> void:
	var runtime := _runtime()
	var game := MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(game)
	game.host_loop()
	runtime.offline.utc_now = func(): return 1900000000
	assert_true(game.initialize().has_profile())
	var diag := ValidationResult.new()
	assert_true(Fixture.write(game, kind, diag), diag.summary())


func _mount() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	_view.size_2d_override = Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))
	_view.size_2d_override_stretch = true
	add_child(_view)
	_main = MAIN.instantiate() as Control
	_main.set_script(SceneFixture)
	assert_true(bool(_main.call("inject_fixture", null, _runtime())))
	_main.set("_product_composed_runtime", true) # The player's eight areas, not the fixture's two.
	_view.add_child(_main)
	await _settle()


func _unmount() -> void:
	if is_instance_valid(_main):
		var game: MvpGame = _main.get("_game")
		_main.set("_quit_checkpointed", true)
		_main.queue_free()
		await _settle()
		if game != null:
			game.session.dispose()
	_main = null
	if is_instance_valid(_view):
		_view.free()
	_view = null


func _settle() -> void:
	for ignored: int in 3:
		await get_tree().process_frame


func _node(node_name: String) -> Control:
	for node: Node in _main.find_children(node_name, "Control", true, false):
		if not node.is_queued_for_deletion() and (node as Control).is_visible_in_tree():
			return node as Control
	return null


func _press(node_name: String) -> bool:
	var button := _node(node_name) as Button
	assert_not_null(button, node_name)
	if button == null:
		return false
	var screen := Rect2(Vector2.ZERO, _view.size_2d_override)
	assert_true(screen.encloses(button.get_global_rect()), "%s inside the screen: %s" % [node_name,
		button.get_global_rect()])
	assert_false(button.disabled, node_name)
	if button.disabled:
		return false
	button.pressed.emit()
	await _settle()
	return true


func _vi(node_name: String) -> String:
	var node := _node(node_name)
	assert_not_null(node, node_name)
	if node == null:
		return ""
	return String(TranslationServer.translate(node.get("text")))


func test_a_missing_requirement_is_shown_and_cannot_be_confirmed() -> void:
	if not _guard():
		return
	_write(&"lv79")
	await _mount()
	assert_eq((_node("OpenRankUp") as Button).text, "RANK II  ·  2 missing")
	assert_null(_node("RankGateNote"), "a ranked character is not told Rank I is locked")
	if not await _press("OpenRankUp"):
		return
	assert_eq((_node("Requirement_level") as Label).text, "Level 79 / 80  ·  Missing")
	assert_eq((_node("Requirement_area_clear") as Label).text, "Defeat Herald of the Void  ·  Met")
	assert_eq((_node("Requirement_class_fragments") as Label).text, "Class Fragments 2 / 3  ·  Missing")
	assert_string_contains((_node("Requirement_gear_score") as Label).text, "Met")
	assert_null(_node("Requirement_rift_floor"), "Rank II asks for no Rift floor")
	assert_true((_node("ConfirmRankUp") as Button).disabled)
	Translations.apply(1)
	assert_eq(_vi("Requirement_level"), "Cấp 79 / 80  ·  Thiếu")
	assert_eq(_vi("Requirement_area_clear"), "Hạ Sứ Giả Hư Không  ·  Đạt")
	assert_eq(_vi("Requirement_class_fragments"), "Mảnh nghề 2 / 3  ·  Thiếu")
	assert_eq(_vi("RankUpNote"), "Đạt đủ mọi yêu cầu để thăng bậc.")
	assert_eq(_vi("ConfirmRankUp"), "Thăng bậc")
	assert_eq(_vi("OpenRankUp"), "BẬC II  ·  Còn thiếu 2")
	Translations.apply(0)
	await _press("CancelRankUp")
	assert_null(_node("RankUpConfirmation"))
	assert_eq((_main.get("_game") as MvpGame).get_read_model()["rank_id"], "rank_1")


func test_promote_from_the_menu_and_read_the_new_rank_in_both_languages() -> void:
	if not _guard():
		return
	_write(&"lv80_ready")
	await _mount()
	assert_eq((_node("HeroSubline") as Label).text, "WARRIOR · RANK I  ·  LV 80")
	assert_eq((_node("OpenRankUp") as Button).text, "PROMOTE TO RANK II")
	if not await _press("OpenRankUp") or not await _press("CancelRankUp"):
		return
	if not await _press("OpenRankUp") or not await _press("ConfirmRankUp"):
		return
	var game: MvpGame = _main.get("_game")
	assert_eq(game.get_read_model()["rank_id"], "rank_2")
	assert_null(_node("RankUpConfirmation"))
	assert_eq((_node("HeroSubline") as Label).text, "WARRIOR · RANK II  ·  LV 81")
	assert_eq((_node("OpenRankUp") as Button).text, "RANK III  ·  4 missing")
	assert_null(_node("RankGateNote"))
	assert_not_null(_node("OpenSkillTree"))
	assert_true(SkillBuild.project(game.get_read_model()["skill_build"])["valid"])
	Translations.apply(1)
	assert_eq(_vi("HeroSubline"), "CHIẾN BINH · BẬC II  ·  CẤP 81")
	assert_eq(_vi("OpenRankUp"), "BẬC III  ·  Còn thiếu 4")
	Translations.apply(0)
	if not await _press("OpenRankUp"):
		return
	assert_eq((_node("Requirement_rift_floor") as Label).text, "Void Rift floor 0 / 20  ·  Missing")
	Translations.apply(1)
	assert_eq(_vi("Requirement_rift_floor"), "Tầng khe nứt hư không 0 / 20  ·  Thiếu")


func test_rank_labels_translate_for_every_rank() -> void:
	Translations.apply(1)
	var picker := load("res://game/presentation/screens/classes/class_picker.gd")
	for case: Array in [["rank_2", "CHIẾN BINH · BẬC II"], ["rank_3", "CHIẾN BINH · BẬC III"]]:
		assert_eq(String(TranslationServer.translate(picker.label_of("base", case[0], "warrior"))), case[1])
	for text: String in ["Promote to Rank III", "PROMOTE TO RANK II", "PROMOTE TO RANK III", "The promotion is permanent.",
			"Waiting for the save. Try again shortly.", "Could not save. Nothing changed.",
			"Cannot promote yet. Check the requirements.", "2 missing",
			"Promoted to Rank II. 495 attribute points refunded.",
			"Class, gear and skills are kept. Banked EXP buys at most 5 levels.",
			"Each Herald of the Void clear counts as one Class Fragment."]:
		assert_ne(String(TranslationServer.translate(text)), text, text)
	assert_eq(Confirmation.requirement_text({"id": &"gear_score", "have": 1, "need": 172, "met": false}),
		"Gear Score 1 / 172  ·  Missing")


## M1 playtest defects: the dashboard button and its character row.
func test_the_dashboard_names_the_menu_button_and_the_character() -> void:
	Translations.apply(1)
	assert_eq(String(TranslationServer.translate("Return to menu")), "Về trình đơn")
	var dashboard := load("res://game/presentation/hud/simulation_dashboard.gd")
	assert_eq([dashboard._character_name("char_1"), dashboard._character_name("char_3")],
		["Kane", "Character 3"])


## A refused promotion is named as such; only a failed write says the save failed.
func test_a_stale_quote_is_not_reported_as_a_failed_save() -> void:
	if not _guard():
		return
	_write(&"lv80_ready")
	await _mount()
	if not await _press("OpenRankUp"):
		return
	var game: MvpGame = _main.get("_game")
	game._clear_first_advancement() # The quote behind the open question is gone.
	if not await _press("ConfirmRankUp"):
		return
	assert_eq(String(_main.get("_feedback")),
		"Promotion not applied: this request is out of date. Nothing changed.")
	assert_eq(game.get_read_model()["rank_id"], "rank_1")
	var shown := load("res://game/presentation/mvp/mvp_main.gd")
	assert_eq(shown._rank_up_refusal(&"advancement_requirement_missing"),
		"Cannot promote yet. Check the requirements.")
	assert_eq(shown._rank_up_refusal(&"profile_command_failed"), "Could not save. Nothing changed.")
