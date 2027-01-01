extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
## P1-WP12 on the real scene and launch route: the chip in the combat status row and the menu at
## 1920x1080 and 1280x720 (nothing overlaps, the fight zone stays clear), and the toasts for a
## milestone paid by a kill, the automatic claim on Return to Menu and a claim on the board.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const GoalModel = preload("res://game/presentation/hud/next_goal_model.gd")
const CANVAS := Vector2i(1920, 1080)
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 720)]


class RouteMain extends "res://game/presentation/mvp/mvp_main.gd":
	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray()

	func _launch_engine_args() -> PackedStringArray:
		return PackedStringArray()


var _main: Control
var _view: SubViewport
var _game: MvpGame
var _quit_policy: bool


func before_each() -> void:
	super()
	_quit_policy = get_tree().auto_accept_quit


func after_each() -> void:
	var bounties := _view.get_node_or_null("BountyLayer") if is_instance_valid(_view) else null
	if bounties != null:
		(bounties.get_child(0) as Node).call("close")
	if is_instance_valid(_main):
		_main.free()
	if is_instance_valid(_view):
		_view.free()
	get_tree().auto_accept_quit = _quit_policy
	super()


## Prepares the profile (`edit` receives the character row), then opens the shipped scene on it.
func _launch(edit: Callable = Callable(), level: int = 1) -> void:
	_close(_fresh(AreaCatalog.live(), level, edit))
	_view = SubViewport.new()
	_view.size = CANVAS
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child_autofree(_view)
	_main = MAIN.instantiate() as Control
	_main.set_script(RouteMain)
	_view.add_child(_main)
	_game = _main.get("_game")
	_main.set_process(false)
	_game.clock().set_process(false)
	_game.event_published.connect(func(event: Dictionary): _events.append(event))
	await _settle()


func _settle() -> void:
	await wait_process_frames(3)
	_main.call("_update_loop_toast") # Placement only: `_process` would redraw the live model.
	await wait_process_frames(2)


## The shipped stretch: a 1920x1080 canvas drawn at the window's pixel size.
func _resize(pixels: Vector2i) -> void:
	_view.size = pixels
	_view.size_2d_override = CANVAS
	_view.size_2d_override_stretch = true
	await _settle()


func _node(node_name: String) -> Control:
	for node: Node in _view.find_children(node_name, "Control", true, false):
		if not node.is_queued_for_deletion() and (node as Control).is_visible_in_tree():
			return node as Control
	return null


func _rect(node_name: String) -> Rect2:
	var node := _node(node_name)
	assert_not_null(node, node_name + " is shown")
	return Rect2() if node == null else node.get_global_rect()


func _chip_text() -> Array:
	var chip := _node("NextGoal")
	if chip == null:
		return []
	return [(chip.find_child("GoalTitle", true, false) as Label).text,
		(chip.find_child("GoalDetail", true, false) as Label).text]


func _toast() -> Control:
	return _main.get("_loop_toast")


func _toast_text(slot: String) -> String:
	return _toast().call("slot_text", slot)


## A running model with exactly the given goals, drawn through the shell's own state path.
func _feed(facts: Dictionary, board: Dictionary, over: Dictionary = {}) -> void:
	var model: Dictionary = (_main.get("_last_model") as Dictionary).duplicate(true)
	var all := {"xp_total_x100": 0, "level": {}, "mastery": {}, "area_gate": {}}
	all.merge(facts, true)
	var goals := {"best_bounty": {}, "claimable_bounty": {}, "unopened_chests": 0}
	goals.merge(board, true)
	model.merge({"goal_facts": all, "loop_goals": goals}, true)
	model.merge(over, true)
	_main.set("_goals", GoalModel.new())
	_main.call("_on_state_changed", model)
	await _settle()


## A plain conquest: the loop has nothing to say.
func _quiet() -> Dictionary:
	var quiet := _banner()
	quiet["loop"].merge({"mode": "CONQUEST", "go_available": false}, true)
	return quiet


## The widest notice strip of the loop, for the overlap checks.
func _banner(ticks: int = 180) -> Dictionary:
	return {"loop": {"mode": "ADVANCE_BANNER", "target_name": "Hollow Marsh", "banner_ticks_left": ticks,
		"go_requested": false, "go_available": true, "scope": {}, "death_streak": 0,
		"settings": {"auto_advance": true, "auto_retry": true, "retry_limit": 2,
			"fallback_mode": "best_farm", "resume_on_launch": false}}}


static func _luminance(color: Color) -> float:
	var linear := color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b


## Contrast of opaque text on a panel composited over the screen background.
static func _contrast(text: Color, panel: Color) -> float:
	var under := VoidTokens.STONE_DEEP.lerp(Color(panel.r, panel.g, panel.b), panel.a)
	return (_luminance(text) + 0.05) / (_luminance(under) + 0.05)


func test_each_goal_kind_fits_the_status_row_at_both_resolutions() -> void:
	if not _guard():
		return
	await _launch(Callable(self, "_three_cards"))
	_start(_game)
	await _settle()
	var cases := {
		"BOUNTY  20 / 40": [{}, {"best_bounty": {"id": "bty_1", "progress": 20, "target": 40,
			"fraction": 0.5, "text": "Complete 5 Farm cycles in The Ashen Outskirts"}}],
		"SWORD MASTERY 8": [{"mastery": {"family": "sword", "milestone": 8, "points_x100": 0,
			"target_x100": 52000}}, {}],
		"LEVEL 12": [{"level": {"level": 12, "remaining_x100": 34000}}, {}],
		"OPEN HOLLOW MARSH": [{"area_gate": {"area_id": "area_02", "display_name": "Hollow Marsh",
			"min_level": 10, "levels_left": 9, "boss_name": "Hollow Warden", "xp_left_x100": 100}}, {}]}
	for pixels: Vector2i in SIZES:
		await _resize(pixels)
		for title: String in cases:
			var at := "%s %s" % [pixels, title]
			_toast().call("reset")
			var quiet := _quiet()
			quiet["last_message"] = ""
			await _feed(cases[title][0], cases[title][1], quiet)
			assert_eq(_chip_text()[0], title, at)
			_assert_in_row("chip", _rect("NextGoal"), at)
			await _assert_one_notice(at)
		for ticks: int in [180, 600]: # "3 s" and the wider "10 s".
			var at := "%s offer %d" % [pixels, ticks]
			_toast().call("reset")
			await _feed(cases["LEVEL 12"][0], cases["LEVEL 12"][1], _banner(ticks))
			_assert_in_row("strip", _rect("LoopStrip"), at)
			assert_null(_node("NextGoal"), at + ": the offer is the one notice")
	var quiet := _quiet()
	quiet["last_message"] = ""
	await _feed(cases["LEVEL 12"][0], cases["LEVEL 12"][1], quiet)
	var chip := _node("NextGoal")
	var panel := (chip.get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	for label_name: String in ["GoalTitle", "GoalDetail"]:
		var label := chip.find_child(label_name, true, false) as Label
		assert_gte(_contrast(label.get_theme_color("font_color"), panel), 4.5, label_name)


## V101-D112: the advance banner never hides that something was lost, and an offer stays visible
## while its buttons can be pressed, save notice or not.
func test_a_loss_and_an_offer_are_never_hidden_by_each_other() -> void:
	if not _guard():
		return
	await _launch(Callable(self, "_three_cards"))
	_start(_game)
	await _settle()
	await _feed({}, {}, _banner())
	var strip: Control = _main.get("_toast_strip")
	var footer: Control = _main.get("_status_toast")
	var holder := (_node("LoopStrip") as Control).get_parent() as Control
	strip.call("set_pack_loss", "", false)
	strip.call("show_text", "")
	_main.call("_arbitrate_notices", 0.0)
	assert_eq(footer.modulate.a, 0.0, "nothing lost: the offer is the one notice")
	strip.call("set_pack_loss", "Pack full  ·  1 oldest lost", false)
	_main.call("_arbitrate_notices", 0.0)
	assert_eq(footer.modulate.a, 1.0, "the loss is read beside the offer")
	assert_eq(holder.modulate.a, 1.0)
	var alarmed: Dictionary = (_main.get("_last_model") as Dictionary).duplicate()
	alarmed["save_notice"] = "The save could not be written."
	_main.set("_last_model", alarmed)
	_main.call("_arbitrate_notices", 0.0)
	assert_eq(holder.modulate.a, 1.0, "GO and STAY stay visible beside a save notice")


## Inside the status row, clear of the plates and the fight zone.
func _assert_in_row(what: String, rect: Rect2, at: String) -> void:
	var row := _rect("HudStatusRow")
	assert_eq(row.size.y, 60.0, at + ": the row does not grow into the arena")
	assert_true(row.grow(0.5).encloses(rect), "%s: %s %s in row %s" % [at, what, rect, row])
	var fight: Rect2 = (_main.get("_content") as Control).get_global_rect()
	assert_false(fight.intersects(rect), "%s: %s over the fight zone" % [at, what])
	for id: String in ["PlayerPlate", "WavePlate", "InventoryPlate"]:
		assert_false(_rect(id).intersects(rect), "%s: %s over %s" % [at, what, id])


## V101-D119: a claim toast takes the goal chip's turn, and the chip comes back after it.
func _assert_one_notice(at: String) -> void:
	_main.call("_on_event", {"type": "milestone_unlocked", "id": "ms.x", "label": "Commit a Rank I profession",
		"reward": {"gold": 1500, "cogs": 250, "sp": 0, "title": ""}})
	await wait_process_frames(2)
	_main.call("_arbitrate_notices", 0.0)
	_main.call("_update_loop_toast")
	await wait_process_frames(1)
	assert_true(_toast().visible, at)
	assert_null(_node("NextGoal"), at + ": one notice")
	_assert_in_row("toast", _toast().get_global_rect(), at)
	_toast().call("reset")
	_main.call("_arbitrate_notices", 0.0)
	assert_not_null(_node("NextGoal"), at + ": the chip is back")


## Clipped labels keep the toast's size fixed, so every text it can be given has to fit.
func _assert_unclipped(slot: String, at: String) -> void:
	var label := (_toast().call("slot_node", slot) as Control).find_children("*", "Label", true, false)[0] as Label
	var needed := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		label.get_theme_font_size("font_size")).x
	assert_lte(needed, label.size.x, "%s: %s '%s' needs %.0f of %.0f" % [at, slot, label.text, needed, label.size.x])


## Every template with every area, enemy, boss and family the build can name, in the chip's
## narrowest state (badge shown): nothing is cut off, with or without "Claim: ".
func test_every_bounty_line_fits_the_chip() -> void:
	if not _guard():
		return
	await _launch()
	_start(_game)
	await _settle()
	var chip := _node("NextGoal")
	chip.call("show_goal", {"id": "x", "title": "BOUNTY  999 / 999", "eta_text": "", "detail": "x",
		"icon": "chest", "badge": true, "tooltip": ""})
	await wait_process_frames(2)
	var label := chip.find_child("GoalDetail", true, false) as Label
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var seen := {}
	for area: AreaDefinition in AreaCatalog.shared().areas:
		if not area.populated:
			continue
		for template: String in BountyCatalog.TEMPLATES:
			var params: Array = [{}]
			if template in ["hunt_archetype", "newcomer"]:
				params = area.roster.map(func(id: StringName) -> Dictionary: return {"archetype": String(id)})
			elif template == "mastery_drill":
				params = V101ItemTemplate.TRIAL_FAMILIES.map(func(id: StringName) -> Dictionary:
					return {"family": String(id)})
			elif template == "swift_cycle":
				params = [{"seconds": BountyCatalog.SWIFT_SECONDS}]
			elif template == "frontier":
				params = [{"wave": area.final_wave}]
			var target := 999999 if template in ["experience", "mastery_drill"] else 999
			for each: Dictionary in params:
				var line := BountyService.chip_text({"template": template, "area": String(area.id),
					"params": each, "target": target})
				seen[template] = true
				for text: String in [line, "Claim: " + line]:
					var needed := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
					assert_lte(needed, label.size.x, "'%s' needs %.0f of %.0f" % [text, needed, label.size.x])
	assert_eq(seen.size(), BountyCatalog.TEMPLATES.size())


func test_every_milestone_and_the_largest_sums_fit_the_toast() -> void:
	if not _guard():
		return
	await _launch()
	for entry: Dictionary in MilestoneCatalog.rows():
		if not entry["available"]:
			continue
		_toast().call("reset")
		_main.call("_on_event", {"type": "milestone_unlocked", "id": entry["id"], "label": entry["label"],
			"reward": {"gold": 1500, "cogs": 1500, "sp": entry["sp"], "title": entry["title"]}})
		await wait_process_frames(1)
		for slot: String in ["title", "gold", "cogs"]:
			_assert_unclipped(slot, entry["id"])
		if String(entry["title"]).is_empty() and int(entry["sp"]) == 0:
			continue
		_toast().call("tick", Time.get_ticks_msec() + 4000) # The toast that names SP and title.
		await wait_process_frames(1)
		assert_string_contains(_toast_text("title"), String(entry["title"]), entry["id"])
		assert_false((_toast().call("slot_node", "gold") as Control).visible, entry["id"])
		assert_eq(_toast().size.x, _toast().custom_minimum_size.x, entry["id"] + ": the toast keeps its size")
		_assert_unclipped("title", entry["id"])
	for slot: String in ["title", "gold", "cogs"]:
		var panel := _toast().call("slot_node", slot) as Control
		var fill := (panel.get_theme_stylebox("panel") as StyleBoxFlat).bg_color
		var label := panel.find_children("*", "Label", true, false)[0] as Label
		assert_gte(_contrast(label.get_theme_color("font_color"), fill), 4.5, slot + " contrast")


func _three_cards(row: Dictionary) -> void:
	var block: Dictionary = row["loop"]["bounties"]
	block["serial"] = 9
	block["active"] = [_card(1, "salvager", 3, 3), _card(2, "unbroken", 5, 5), _card(3, "prospector", 900, 30)]


func _card(serial: int, template: String, target: int, progress: int) -> Dictionary:
	return {"bounty_id": "bty_%d" % serial, "template": template, "area": "area_01", "params": {},
		"progress": progress, "target": target, "state": "complete" if progress == target else "active",
		"reward": {"gold": 100, "cogs": 20}}


func test_real_run_shows_a_goal_and_pays_a_milestone_with_a_toast() -> void:
	if not _guard():
		return
	await _launch()
	var menu_chip := _node("NextGoal")
	assert_not_null(menu_chip, "the menu slot holds the chip")
	assert_eq(_chip_text(), ["SWORD MASTERY 8", "%s mastery XP to go" % str(
		V101WeaponMasteryRules.threshold_x100(8) / ProgressionRecord.POINTS_X100_SCALE)])
	_start(_game)
	await _settle()
	assert_eq(_chip_text()[0].substr(0, 6), "BOUNTY", "the first run draws the board")
	assert_eq(_game.get_read_model()["goal_facts"]["area_gate"]["area_id"], "area_02")
	assert_true(_win_until(_game, func() -> bool: return _count_events("milestone_unlocked") >= 1))
	_main.call("_process", 0.0)
	assert_true(_toast().visible)
	assert_eq(_toast_text("title"), "First kill: Grunt")
	assert_eq(_toast_text("gold"), "+20")
	assert_string_contains(_toast().tooltip_text, "Milestone: First kill: Grunt  ·  +20 gold")
	assert_eq(_toast().mouse_filter, Control.MOUSE_FILTER_IGNORE)
	var chips := _toast().find_child("ToastChips", false, false)
	for slot: Node in chips.get_children():
		assert_eq((slot as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, slot.name)


func test_the_automatic_claim_on_return_to_menu_is_announced_in_the_menu() -> void:
	if not _guard():
		return
	await _launch(Callable(self, "_three_cards"))
	assert_eq(_chip_text(), ["BOUNTY READY", "Claim: Salvage 3 items"])
	for pixels: Vector2i in SIZES:
		await _resize(pixels)
		var hero := (_node("StartRun").get_parent() as Control).get_global_rect()
		assert_true(hero.grow(0.5).encloses(_rect("NextGoal")), "%s chip in the hero column" % pixels)
	_start(_game)
	await _settle()
	assert_true((_node("NextGoal").find_child("GoalClaimBadge", true, false) as Control).visible,
		"in a fight the claim is a badge")
	assert_false(_toast().visible)
	var gold := int(_main.get("_last_model")["wallet"]["gold"])
	(_node("ReturnToMenu") as Button).pressed.emit()
	assert_eq(_game.app_state, MvpGame.AppState.MENU)
	await _settle()
	assert_eq(int(_game.get_read_model()["wallet"]["gold"]), gold + 200)
	assert_true(_toast().visible, "the wallet never changes without a notice")
	assert_eq([_toast_text("title"), _toast_text("gold"), _toast_text("cogs")],
		["2 bounties claimed", "+200", "+40"])
	for pixels: Vector2i in SIZES:
		await _resize(pixels)
		var toast := _toast().get_global_rect()
		assert_true(Rect2(Vector2.ZERO, Vector2(CANVAS)).encloses(toast), "%s %s" % [pixels, toast])
		for id: String in ["StartRun", "MenuInventory", "OpenSkillTree", "OpenBounties", "NextGoal",
				"QuitButton", "OpenLoopSettings"]:
			assert_false(_rect(id).intersects(toast), "%s toast %s over %s %s" % [pixels, toast, id, _rect(id)])
			assert_true(Rect2(Vector2.ZERO, Vector2(CANVAS)).encloses(_rect(id)), "%s %s on screen" % [pixels, id])


## The claim is announced when it is applied; a failed save keeps it for the retry to write.
func test_a_failed_return_keeps_the_claim_and_the_retry_saves_it_once() -> void:
	if not _guard():
		return
	await _launch(Callable(self, "_three_cards"))
	_start(_game)
	await _settle()
	var gold := int(_game.get_read_model()["wallet"]["gold"])
	_game.profile_store.fault_hook = func(_phase: String) -> bool: return true
	(_node("ReturnToMenu") as Button).pressed.emit()
	await _settle()
	_game.profile_store.fault_hook = Callable()
	assert_ne(_game.app_state, MvpGame.AppState.MENU, "stays in the run")
	assert_string_contains(_game.last_message, "Save failed")
	assert_string_contains(_game.last_message, "Try Return to Menu again.")
	assert_string_contains((_main.get("_status") as Label).text, "Save failed")
	assert_eq(int(_game.get_read_model()["wallet"]["gold"]), gold + 200)
	assert_eq(_count_events("bounty_claimed"), 2)
	assert_eq(_toast_text("title"), "2 bounties claimed")
	(_node("ReturnToMenu") as Button).pressed.emit()
	await _settle()
	assert_eq(_game.app_state, MvpGame.AppState.MENU)
	assert_eq(_count_events("bounty_claimed"), 2, "not claimed again")
	assert_eq([_toast_text("title"), _toast_text("gold")], ["2 bounties claimed", "+200"], "not toasted again")
	_toast().call("tick", Time.get_ticks_msec() + 4000)
	assert_false(_toast().visible)
	_main.free()
	_game.session.dispose()
	assert_eq(int(_open(AreaCatalog.live()).get_read_model()["wallet"]["gold"]), gold + 200, "saved by the retry")


func test_a_claim_on_the_board_is_announced_above_it_and_the_toast_ends() -> void:
	if not _guard():
		return
	await _launch(Callable(self, "_three_cards"))
	(_node("OpenBounties") as Button).pressed.emit()
	await _settle()
	assert_true(_game.bounty_command(&"claim", "bty_1", _game._v101.selected_id(), _game._v101.revision()).accepted)
	await _settle()
	assert_true(_toast().visible)
	assert_eq(_toast_text("title"), "Bounty claimed")
	var layer := _toast().get_parent() as CanvasLayer
	assert_gt(layer.layer, (_view.get_node("BountyLayer") as CanvasLayer).layer)
	for pixels: Vector2i in SIZES:
		await _resize(pixels)
		assert_false(_rect("CloseBounties").intersects(_toast().get_global_rect()), str(pixels))
	_toast().tick(Time.get_ticks_msec() + 60000)
	assert_false(_toast().visible, "it is a short notice")


## First salvage pays its milestone from inside the Pack modal: the toast covers none of it.
func test_the_toast_covers_no_control_of_the_open_pack() -> void:
	if not _guard():
		return
	await _launch()
	(_node("MenuInventory") as Button).pressed.emit()
	await _settle()
	_main.call("_on_event", {"type": "milestone_unlocked", "id": "ms.first_salvage", "label": "First salvage",
		"reward": {"gold": 20, "cogs": 0, "sp": 0, "title": ""}})
	for pixels: Vector2i in SIZES:
		await _resize(pixels)
		assert_true(_toast().visible)
		var toast := _toast().get_global_rect()
		var popup: Control = _main.get("_pack_popup")
		assert_not_null(popup, "the Pack is open")
		for node: Node in popup.find_children("*", "BaseButton", true, false):
			var button := node as BaseButton
			if button.is_visible_in_tree():
				assert_false(button.get_global_rect().intersects(toast),
					"%s toast %s over %s %s" % [pixels, toast, button.name, button.get_global_rect()])


## The combat Pack covers the right end of the status row: toasts wait for it to close.
func test_toasts_wait_while_the_combat_pack_is_open_and_none_is_lost() -> void:
	if not _guard():
		return
	await _launch()
	_start(_game)
	await _settle()
	_main.call("_on_event", {"type": "milestone_unlocked", "id": "ms.first_salvage", "label": "First salvage",
		"reward": {"gold": 20, "cogs": 0, "sp": 0, "title": ""}})
	assert_true(_toast().visible)
	_main.call("_toggle_inventory")
	await _settle()
	assert_not_null(_main.get("_pack_popup"), "the combat Pack is open")
	assert_false(_toast().visible, "a toast that was up leaves the Pack clear")
	_main.call("_on_event", {"type": "milestone_unlocked", "id": "ms.first_gold", "label": "First Gold item",
		"reward": {"gold": 0, "cogs": 50, "sp": 0, "title": ""}})
	_toast().call("tick", Time.get_ticks_msec() + 60000)
	assert_false(_toast().visible, "nothing shows or expires while the Pack is open")
	_main.call("_toggle_inventory")
	await _settle()
	assert_true(_toast().visible)
	assert_eq(_toast_text("title"), "First salvage")
	_toast().call("tick", Time.get_ticks_msec() + 4000)
	assert_eq(_toast_text("title"), "First Gold item")


func test_another_character_does_not_inherit_the_toast() -> void:
	if not _guard():
		return
	await _launch()
	_main.call("_on_event", {"type": "bounty_claimed", "id": "bty_1", "label": "Mockup",
		"reward": {"gold": 1, "cogs": 1}})
	assert_true(_toast().visible)
	var model: Dictionary = (_main.get("_last_model") as Dictionary).duplicate(true)
	model["selected_character_id"] = "char_2"
	_main.call("_on_state_changed", model)
	assert_false(_toast().visible)
