extends "res://tests/scenarios/V101_LOOP_WARRIOR/play_case.gd"
## W3-14: how the main scene owns the skill screen: refusals, focus, Esc, the Pack and the
## boundaries that close it. Also the promotion text.

const CRY: StringName = &"warrior_war_cry"


## A Lv.31 Warrior with one point, the skill screen open from the menu button.
func _open_screen() -> bool:
	if not _guard():
		return false
	_seed_base(&"warrior")
	if not await _mount():
		return false
	await _promote_in_menu(&"warrior")
	await _unmount()
	_edit(func(row: Dictionary) -> void:
		row["level"] = 31
		row["skill_points"] = 1
		row["earned_attribute_points"] = AttributeAllocation.earned_for(31, AttributeAllocation.RANK_1)
		row["unspent_attribute_points"] = row["earned_attribute_points"])
	if not await _mount():
		return false
	await _click("OpenSkillTree")
	assert_not_null(_screen())
	return _screen() != null


func test_the_menu_tooltip_is_true_per_profession() -> void:
	if not _guard():
		return
	for profession: StringName in CAREERS:
		if DirAccess.dir_exists_absolute(DIRECTORY):
			_wipe() # Not there before the first profile is written.
		_seed_base(profession)
		if not await _mount():
			return
		await _promote_in_menu(profession)
		var opener := _control("OpenSkillTree") as Button
		assert_eq(opener.text, "SKILL BUILD  ·  0 SP", String(profession))
		assert_eq(opener.tooltip_text, "Learn and slot class skills", String(profession))
		await _unmount()


func test_a_refused_command_shows_its_notice_and_changes_nothing() -> void:
	if not await _open_screen():
		return
	await _click("Card_%s" % CRY)
	var revision := _game._v101.revision()
	_game.profile_store.fault_hook = func(at: String) -> bool: return at == "after_temp_write"
	await _click("Upgrade")
	_game.profile_store.fault_hook = Callable()
	assert_eq(_text("CommandNotice"), "Could not save the skill change. Nothing changed.")
	assert_eq([_game._v101.revision(), _hero_row()["learned_skills"]], [revision, {}])
	await _refresh_hud()
	assert_eq(_text("CommandNotice"), "Could not save the skill change. Nothing changed.", "a refresh keeps it")
	assert_false((_main.get("_status") as Label).text.contains("REJECTED"), "no code in the footer")
	await _click("Upgrade")
	assert_eq(_hero_row()["learned_skills"], {String(CRY): 1}, "the retry spends once")
	assert_eq(_text("CommandNotice"), "", "a new revision clears it")


## While another command is in flight the facade refuses as busy (`run_transition_busy`).
func test_a_busy_refusal_changes_nothing_and_a_retry_works() -> void:
	if not await _open_screen():
		return
	await _click("Card_%s" % CRY)
	var before: Array = [_game._v101.revision(), _hero_row()]
	_game._v101_run_command_in_progress = true
	await _click("Upgrade")
	_game._v101_run_command_in_progress = false
	assert_eq(_text("CommandNotice"), "Could not change skills right now. Nothing changed; try again.")
	assert_eq([_game._v101.revision(), _hero_row()], before)
	await _click("Upgrade")
	assert_eq(_hero_row()["learned_skills"], {String(CRY): 1}, "the retry is accepted")
	assert_eq(_text("CommandNotice"), "")


## V101-D74 through the main scene: one confirmed refund is paid once.
func test_a_confirmed_refund_spends_the_price_once() -> void:
	if not await _open_screen():
		return
	await _unmount()
	_edit(func(row: Dictionary) -> void: row["wallet"]["gold"] = "4000")
	if not await _mount():
		return
	assert_eq((_control("OpenSkillTree") as Button).text, "SKILL BUILD  ·  1 SP")
	await _click("OpenSkillTree")
	await _click("Card_%s" % CRY)
	await _click("Upgrade")
	await _unmount()
	if not await _mount():
		return
	assert_eq((_control("OpenSkillTree") as Button).text, "SKILL BUILD  ·  0 SP")
	await _click("OpenSkillTree")
	var now: Array = [1000]
	_screen().set("clock_msec", func() -> int: return now[0])
	await _click("Respec")
	await _click("ConfirmRespec") # Inside the wait.
	assert_eq(_hero_row()["wallet"]["gold"], "4000")
	now[0] += 400
	await _click("ConfirmRespec")
	assert_eq([_hero_row()["wallet"]["gold"], _hero_row()["learned_skills"], _hero_row()["skill_points"]],
		["2450", {}, 1])
	assert_true((_control("Respec") as Button).disabled, "nothing left to refund")
	assert_null(_control("ConfirmRespec"))
	assert_eq(_text("CommandNotice"), "")
	await _unmount()
	if not await _mount():
		return
	assert_eq((_control("OpenSkillTree") as Button).text, "SKILL BUILD  ·  1 SP")


## Through the main scene, which answers inside the press: the second click of a double click,
## on the button that now says Rank up, buys nothing.
func test_a_double_click_on_learn_buys_one_rank() -> void:
	if not await _open_screen():
		return
	await _unmount()
	_edit(func(row: Dictionary) -> void:
		row["level"] = 33
		row["skill_points"] = 3
		row["earned_attribute_points"] = AttributeAllocation.earned_for(33, AttributeAllocation.RANK_1)
		row["unspent_attribute_points"] = row["earned_attribute_points"])
	if not await _mount():
		return
	await _click("OpenSkillTree")
	var now: Array = [1000] # The screen's own clock, so a slow machine cannot outrun the wait.
	_screen().set("clock_msec", func() -> int: return now[0])
	await _click("Card_%s" % CRY)
	await _click("Upgrade")
	await _click("Upgrade")
	assert_eq([_hero_row()["learned_skills"], _hero_row()["skill_points"]], [{String(CRY): 1}, 2])
	now[0] += 400
	await _click("Upgrade")
	assert_eq(_hero_row()["learned_skills"], {String(CRY): 2}, "the wait is over")


## The screen's scope is the model it shows: after the profile moved under it, it is fed the
## new one and the next press is accepted.
func test_every_new_model_reaches_the_screen() -> void:
	if not await _open_screen():
		return
	var shown: Array = _main.get("_skill_scope").values()
	assert_true(_game.skill_command(&"learn", CRY, -1, _main.get("_skill_scope").duplicate()).accepted)
	await _settle()
	assert_ne(_main.get("_skill_scope").values(), shown)
	assert_eq(_screen().projection()["points"], 0)
	await _click("EditLoadout")
	await _click("Card_%s" % CRY)
	await _click("SetSlot1")
	assert_eq(_hero_row()["skill_loadout"], [], "the draft is local until Apply")
	await _click("ApplyLoadout")
	assert_eq(_hero_row()["skill_loadout"], [String(CRY)])


func test_failed_apply_can_retry_and_signal_keeps_the_captured_revision() -> void:
	if not await _open_screen():
		return
	await _click("Card_%s" % CRY)
	await _click("Upgrade")
	var revision := _game._v101.revision()
	_screen().loadout_apply.emit([CRY], revision - 1)
	await _settle()
	assert_eq([_game._v101.revision(), _hero_row()["skill_loadout"]], [revision, []])
	await _click("EditLoadout")
	await _click("Card_%s" % CRY)
	await _click("SetSlot1")
	_game.profile_store.fault_hook = func(at: String) -> bool: return at == "after_temp_write"
	await _click("ApplyLoadout")
	_game.profile_store.fault_hook = Callable()
	assert_eq([_game._v101.revision(), _hero_row()["skill_loadout"]], [revision, []])
	assert_eq(_text("CommandNotice"), "Could not save the skill change. Nothing changed.")
	await _click("ApplyLoadout")
	assert_eq([_game._v101.revision(), _hero_row()["skill_loadout"]], [revision + 1, [String(CRY)]])
	assert_null(_control("ApplyLoadout"))


func test_bag_skills_opens_base_preview_and_rank_build_with_return_tabs() -> void:
	if not _guard():
		return
	_seed_base(&"warrior")
	if not await _mount():
		return
	var revision := _game._v101.revision()
	await _click("MenuInventory")
	await _click("PackSkills")
	assert_not_null(_view.get_node_or_null("SkillTreeLayer"), "Base uses its regular read-only preview")
	assert_null(_screen())
	assert_null(_main.get("_pack_popup"))
	assert_eq(_game._v101.revision(), revision)
	await _escape()
	assert_null(_view.get_node_or_null("SkillTreeLayer"))
	await _promote_in_menu(&"warrior")
	revision = _game._v101.revision()
	await _click("MenuInventory")
	await _click("PackSkills")
	assert_not_null(_screen(), "Rank I uses the normal editable build")
	assert_null(_main.get("_pack_popup"))
	assert_eq(_screen().projection()["loadout"], [], "no free class active at promotion")
	assert_eq(_screen().projection()["weapon_family"], &"sword")
	await _click("SkillTab_stash")
	assert_null(_screen())
	assert_true((_control("StashTab") as Button).button_pressed)
	await _click("PackSkills")
	await _click("SkillTab_pack")
	assert_null(_screen())
	assert_true((_control("BagTab") as Button).button_pressed)
	assert_eq(_game._v101.revision(), revision, "navigation only")


func test_focus_returns_to_the_rebuilt_button() -> void:
	if not await _open_screen():
		return
	var opener := _control("OpenSkillTree")
	await _click("Card_%s" % CRY)
	await _click("Upgrade")
	assert_false(is_instance_valid(opener), "the command rebuilt the menu")
	assert_true(_screen().is_ancestor_of(_view.gui_get_focus_owner()), "focus stays in the overlay")
	await _escape() # From an action back to the card.
	await _escape()
	assert_null(_screen())
	assert_eq(_focused(), "OpenSkillTree")


func test_escape_closes_only_the_top_overlay() -> void:
	if not await _open_screen():
		return
	await _escape()
	var panel: Object = _main.get("_loop_panel")
	await _click("OpenLoopSettings")
	assert_true(panel.call("is_open"))
	_control("OpenSkillTree").pressed.emit() # The settings card may cover the button.
	await _settle()
	assert_not_null(_screen())
	await _escape()
	assert_null(_screen())
	assert_true(panel.call("is_open"), "what was under the screen stays")
	await _escape()
	assert_false(panel.call("is_open"))


func test_the_pack_stays_shut_under_the_screen() -> void:
	if not await _open_screen():
		return
	_control("MenuInventory").pressed.emit()
	await _settle()
	assert_false(_main.get("_menu_inventory_open"), "no Pack while the screen is up")
	assert_null(_main.get("_pack_popup"))
	# Should a Pack ever be up as well, only one of the two may pull the focus.
	var pack := Control.new()
	var close := Button.new()
	close.name = "PackClose"
	pack.add_child(close)
	_main.add_child(pack)
	var pulls: Array = [0]
	close.focus_entered.connect(func() -> void:
		pulls[0] += 1
		if pulls[0] > 3:
			close.focus_mode = Control.FOCUS_NONE) # Ends the fight a missing guard would start.
	_main.set("_pack_popup", pack)
	_control("Card_warrior_whirl").grab_focus() # A focus move under the pretended Pack.
	await _settle()
	assert_eq(pulls[0], 0)
	assert_true(_screen().is_ancestor_of(_view.gui_get_focus_owner()))
	_main.set("_pack_popup", null)
	pack.free()


func test_an_open_pack_refuses_the_screen() -> void:
	if not await _open_screen():
		return
	await _escape()
	await _click("MenuInventory")
	assert_not_null(_main.get("_pack_popup"))
	(_control("OpenSkillTree") as Button).pressed.emit()
	await _settle()
	assert_null(_screen())


## Its layer is above the screen's, so it would cover the lowest cards.
func test_loop_toasts_wait_under_the_screen() -> void:
	if not await _open_screen():
		return
	var toast: Control = _main.get("_loop_toast")
	_main.call("_on_event", {"type": "milestone_unlocked", "label": "Mockup milestone",
		"reward": {"gold": 5}})
	await _settle()
	assert_false(toast.visible)
	await _escape()
	await _settle()
	assert_true(toast.visible, "it waited for the screen")


func test_a_run_closes_the_screen() -> void:
	if not await _open_screen():
		return
	assert_true(_game.start_run(_game._v101.revision()).accepted, _game.last_message)
	await _settle()
	assert_null(_screen())
	assert_not_null(_control("ClassSkillStrip"))


## The reward profile has one playable character, so the change is made on the model.
func test_another_character_closes_the_screen() -> void:
	if not await _open_screen():
		return
	var model := _game.get_read_model()
	model["selected_character_id"] = "char_2"
	_main.call("_refresh", model)
	await _settle()
	assert_null(_screen())


func test_an_empty_build_closes_the_screen() -> void:
	if not await _open_screen():
		return
	var model := _game.get_read_model()
	model["skill_build"] = {}
	_main.call("_refresh", model)
	await _settle()
	assert_null(_screen())


func test_closing_the_scene_takes_the_screen_with_it() -> void:
	if not await _open_screen():
		return
	await _unmount()
	assert_null(_screen())


## V101-D75: the target dies before the pressed active starts.
func test_a_dropped_weapon_active_says_it_was_not_cast() -> void:
	if not _guard():
		return
	_seed_base(&"warrior")
	if not await _mount():
		return
	await _click("StartRun")
	_game.loop = null
	var button: Button = _main.get("_hud_controls")["w2_active_button"]
	for drop: bool in [true, false]:
		assert_true(_step_until(func(_r: StepResult) -> bool:
			return bool(_game.get_read_model()["w2_weapon_active"].get("ready", false))), "never ready")
		await _refresh_hud()
		button.pressed.emit()
		var status := func() -> String: return (_main.get("_status") as Label).text
		assert_eq(status.call(), "Skill queued")
		if drop:
			for entry: CombatantSnapshot in _game.snapshot().actors:
				if entry.team == Combatant.Team.ENEMY:
					_game.session.host().actor_state(entry.actor.actor).apply_damage(DamageRequest.create_v101(
						_game.director.player, entry.actor.actor, StatBlock.create(1, 100000, 0),
						DamageRequest.PHYSICAL, StatRegistry.BPS))
		# Ready permits a press while the previous action is still finishing.
		# Inspect the first resolved tick, never a later automatic cast.
		assert_true(_step_until(func(_result: StepResult) -> bool:
			return not bool(_game.get_read_model()["w2_weapon_active"]["queued"]), 120),
			"the manual request must resolve within two seconds")
		await _refresh_hud()
		if drop:
			assert_eq(int(_game.get_read_model()["w2_weapon_active"]["remaining_ticks"]), 0)
			assert_eq(status.call(), "Skill not cast")
		else:
			assert_gt(int(_game.get_read_model()["w2_weapon_active"]["remaining_ticks"]), 0, "it started")
			assert_ne(status.call(), "Skill queued")
			assert_ne(status.call(), "Skill not cast")


func test_the_promotion_text_is_true_per_profession() -> void:
	for profession: StringName in CAREERS:
		var dialog := V101RankProfessionConfirmation.create(profession, 145, Rect2(),
			func() -> void: pass, func() -> void: pass)
		add_child_autofree(dialog)
		var text: String = (dialog.find_child("FirstAdvancementWarning", true, false) as Label).text
		var name := V101RankProgressionMenu.profession_label(profession)
		assert_true(text.begins_with("Rank I can use its class weapons and unlock more areas through progression."), text)
		assert_true(text.contains("Skill points can be refunded for gold in Skill Build."), text)
		assert_true(text.contains("Some %s skills work now." % name), text)
		assert_false(text.contains("skill points are banked"), text)
