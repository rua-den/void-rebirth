extends GutTest
## P1-WP12: which goal the chip shows (each kind and the choice between them) from read-model
## values only, the read-only facts behind it, and the claim / milestone toast queue. Mockup data.

const Model = preload("res://game/presentation/hud/next_goal_model.gd")
const Facts = preload("res://game/application/projection/next_goal_facts.gd")
const ToastModel = preload("res://game/presentation/hud/loop_toast_model.gd")

const BOUNTY := {"id": "bty_1", "text": "Kill 40 Grunt in Ashen Outskirts", "fraction": 0.5,
	"progress": 20, "target": 40}
const CLAIM := {"id": "bty_2", "text": "Salvage 3 items"}


func _facts(over: Dictionary = {}) -> Dictionary:
	var facts := {"xp_total_x100": 100000,
		"level": {"level": 12, "remaining_x100": 34000},
		"mastery": {"family": "sword", "milestone": 8, "points_x100": 40000, "target_x100": 52000},
		"area_gate": {"area_id": "area_03", "display_name": "Bone Quarry", "min_level": 20,
			"levels_left": 9, "boss_name": "", "xp_left_x100": 900000}}
	facts.merge(over, true)
	return facts


func _model(facts: Dictionary, board: Dictionary = {"best_bounty": BOUNTY, "claimable_bounty": {}},
		over: Dictionary = {}) -> Dictionary:
	var model := {"app_state": "RUNNING", "selected_character_id": "char_1", "level": 11,
		"weapon_family": "sword", "generation": 1, "attempt_id": 1, "tick": 0, "time_scale": 1,
		"profile_revision": 3, "goal_facts": facts, "loop_goals": board}
	model.merge(over, true)
	return model


func _only(kind: String) -> Dictionary:
	var empty := {"level": {}, "mastery": {}, "area_gate": {}}
	var board := {"best_bounty": {}, "claimable_bounty": {}}
	if kind == "bounty":
		board["best_bounty"] = BOUNTY
	else:
		empty[kind] = _facts()[kind]
	return _model(_facts(empty), board)


func _ids(goals: Array[Dictionary]) -> Array:
	return goals.map(func(goal: Dictionary) -> String: return goal["kind"])


## Two samples 600 ticks apart, so each named metric has a rate.
func _rated(goals: RefCounted, start: Dictionary, finish: Dictionary) -> void:
	goals.observe(start)
	var later := finish.duplicate(true)
	later["tick"] = 600
	goals.observe(later)


func test_each_goal_kind_shows_its_own_line() -> void:
	var expected := {
		"level": ["level.12", "LEVEL 12", "340 XP to go", "exp"],
		"mastery": ["mastery.sword.8", "SWORD MASTERY 8", "120 mastery XP to go", "weapon_sword"],
		"area_gate": ["gate.area_03", "OPEN BONE QUARRY", "Reach Lv.20  (9 levels)", "lock"],
		"bounty": ["bounty.bty_1", "BOUNTY  20 / 40", "Kill 40 Grunt in Ashen Outskirts", "chest"]}
	for kind: String in expected:
		var view: Dictionary = Model.new().view(_only(kind))
		assert_eq([view["id"], view["title"], view["detail"], view["icon"]], expected[kind], kind)
		assert_eq(view["eta_text"], "", kind + ": no rate, no estimate")
		assert_false(view["badge"], kind)


func test_gate_line_names_what_is_missing() -> void:
	var gate := {"area_id": "area_02", "display_name": "Hollow Marsh", "min_level": 10,
		"levels_left": 1, "boss_name": "Hollow Warden", "xp_left_x100": 100}
	var view: Dictionary = Model.new().view(_model(
		_facts({"level": {}, "mastery": {}, "area_gate": gate}), {}))
	assert_eq(view["detail"], "Defeat Hollow Warden  ·  Reach Lv.10  (1 level)")
	gate = gate.merged({"levels_left": 0, "xp_left_x100": 0}, true)
	view = Model.new().view(_model(_facts({"level": {}, "mastery": {}, "area_gate": gate}), {}))
	assert_eq(view["detail"], "Defeat Hollow Warden")


func test_nothing_to_say_draws_nothing() -> void:
	assert_eq(Model.new().view({"app_state": "RUNNING"}), {}, "a route without loop rewards")
	assert_eq(Model.new().view(_model(_facts({"level": {}, "mastery": {}, "area_gate": {}}), {})), {})


func test_without_rates_session_goals_lead_long_ones_in_a_fixed_order() -> void:
	var goals := Model.new()
	assert_eq(_ids(goals.goals(_model(_facts()))), ["bounty", "mastery", "level", "gate"])
	var view: Dictionary = goals.view(_model(_facts()))
	assert_eq(view["kind"], "bounty")
	assert_eq(view["tooltip"].split("\n").size(), 3, "the top three on hover")


func test_an_imminent_goal_beats_a_session_one() -> void:
	var goals := Model.new()
	# 3000 x100 XP in 10 s of combat: 340 XP is about 114 s away.
	var later := _facts({"xp_total_x100": 103000, "level": {"level": 12, "remaining_x100": 34000}})
	_rated(goals, _model(_facts()), _model(later))
	var view: Dictionary = goals.view(_model(later, {"best_bounty": BOUNTY}, {"tick": 600}))
	assert_eq(view["kind"], "level")
	assert_eq(view["class"], Model.Class.IMMINENT)
	assert_eq(view["eta_text"], "~2 min")
	var close := _facts({"xp_total_x100": 103000, "level": {"level": 12, "remaining_x100": 1500}})
	assert_eq(goals.view(_model(close))["eta_text"], "~5 s")


func test_session_goals_are_ordered_by_estimate() -> void:
	var goals := Model.new()
	# Bounty: 1 kill in 10 s, 19 left (190 s). Mastery: 500 x100 in 10 s, 11500 left (230 s).
	var first := _model(_facts({"level": {}, "area_gate": {}}))
	var later := _facts({"level": {}, "area_gate": {}})
	later["mastery"] = later["mastery"].merged({"points_x100": 40500}, true)
	var board := {"best_bounty": BOUNTY.merged({"progress": 21}, true)}
	_rated(goals, first, _model(later, board))
	assert_eq(_ids(goals.goals(_model(later, board))), ["bounty", "mastery"])
	var faster := later.duplicate(true)
	faster["mastery"]["points_x100"] = 43000
	var fresh := Model.new()
	_rated(fresh, first, _model(faster, board))
	var ordered := fresh.goals(_model(faster, board))
	assert_eq(_ids(ordered), ["mastery", "bounty"], "3000 x100 in 10 s is about 30 s away")
	assert_eq(ordered[0]["class"], Model.Class.IMMINENT)


func test_long_goals_are_ordered_by_estimate_and_a_standing_boss_has_none() -> void:
	var goals := Model.new()
	var facts := _facts({"mastery": {}, "level": {"level": 12, "remaining_x100": 800000},
		"area_gate": _facts()["area_gate"].merged({"xp_left_x100": 700000}, true)})
	var later := facts.duplicate(true)
	later["xp_total_x100"] = 101000
	_rated(goals, _model(facts, {}), _model(later, {}))
	assert_eq(_ids(goals.goals(_model(later, {}))), ["gate", "level"])
	later["area_gate"]["boss_name"] = "Mire Matron"
	var ordered := goals.goals(_model(later, {}))
	assert_eq(_ids(ordered), ["level", "gate"])
	assert_true(is_inf(ordered[1]["eta"]))


func test_estimates_need_observed_time_follow_speed_and_reset_with_the_attempt() -> void:
	var goals := Model.new()
	goals.observe(_model(_facts()))
	goals.observe(_model(_facts({"xp_total_x100": 103000}), {}, {"tick": Model.MIN_SPAN_TICKS - 1}))
	assert_true(is_inf(goals.eta("xp", 3000, 1)), "too little observed time")
	goals.observe(_model(_facts({"xp_total_x100": 103000}), {}, {"tick": 600}))
	assert_almost_eq(goals.eta("xp", 3000, 1), 10.0, 0.01)
	assert_almost_eq(goals.eta("xp", 3000, 4), 2.5, 0.01, "wall time at 4x")
	# Past the window the old gain no longer counts.
	for tick: int in [900, 1200, 1500]:
		goals.observe(_model(_facts({"xp_total_x100": 103000}), {}, {"tick": tick}))
	assert_true(is_inf(goals.eta("xp", 3000, 1)), "a rate of zero is no estimate")
	goals.observe(_model(_facts(), {}, {"attempt_id": 2}))
	assert_true(is_inf(goals.eta("xp", 3000, 1)), "a new attempt starts over")


func test_a_claimable_bounty_leads_the_menu_and_is_a_badge_in_a_fight() -> void:
	var board := {"best_bounty": BOUNTY, "claimable_bounty": CLAIM}
	var goals := Model.new()
	var menu: Dictionary = goals.view(_model(_facts(), board, {"app_state": "MENU"}))
	assert_eq(menu["id"], "claim.bty_2")
	assert_eq(menu["detail"], "Claim: Salvage 3 items")
	assert_false(menu["badge"])
	var fight: Dictionary = goals.view(_model(_facts(), board))
	assert_eq(fight["id"], "bounty.bty_1")
	assert_true(fight["badge"])
	var alone: Dictionary = goals.view(_model(_facts({"level": {}, "mastery": {}, "area_gate": {}}),
		{"claimable_bounty": CLAIM}))
	assert_eq(alone["id"], "claim.bty_2", "it is the line when there is nothing else")
	assert_false(alone["badge"])


const ALL_ACTIONS := {"attribute_points": 3, "promotion_ready": true,
	"new_area": {"area_id": "area_02", "display_name": "Hollow Marsh"}}


func test_every_waiting_action_has_its_line_in_a_fixed_order() -> void:
	var board := {"best_bounty": BOUNTY, "claimable_bounty": CLAIM, "unopened_chests": 2}
	var menu_model := _model(_facts(ALL_ACTIONS), board, {"app_state": "MENU"})
	var goals := Model.new().goals(menu_model)
	assert_eq(_ids(goals).slice(0, 5), ["promotion", "claim", "chest", "area", "points"])
	assert_eq(goals.slice(0, 5).map(func(goal: Dictionary) -> Array:
		return [goal["title"], goal["detail"], goal["eta_text"]]), [
		["RANK UP READY", "Choose your Rank I class", ""],
		["BOUNTY READY", "Claim: Salvage 3 items", ""],
		["2 CHESTS WAITING", "Open them on the Bounty Board", ""],
		["NEW AREA", "Enter Hollow Marsh", ""],
		["ATTRIBUTE POINTS", "3 points to spend", ""]])
	var menu := Model.new().view(menu_model)
	assert_eq(menu["id"], "promotion.rank1")
	assert_false(menu["badge"])
	assert_eq(menu["tooltip"].split("\n").size(), 3)
	var fight := Model.new().view(_model(_facts(ALL_ACTIONS), board))
	assert_eq(fight["id"], "bounty.bty_1", "no action leads a fight")
	assert_true(fight["badge"])
	var idle := _facts(ALL_ACTIONS.merged({"level": {}, "mastery": {}, "area_gate": {}}, true))
	var alone := Model.new().view(_model(idle, {"unopened_chests": 1}))
	assert_eq(alone["id"], "promotion.rank1")
	assert_false(alone["badge"])


func test_the_new_area_is_not_announced_while_fighting_in_it() -> void:
	var facts := _facts({"new_area": ALL_ACTIONS["new_area"]})
	var goals := Model.new()
	assert_true(goals.view(_model(facts, {}, {"area_id": "area_01"}))["badge"])
	assert_false(goals.view(_model(facts, {}, {"area_id": "area_02"}))["badge"], "already there")
	assert_true(_ids(goals.goals(_model(facts, {}, {"area_id": "area_02", "app_state": "MENU"}))).has("area"),
		"selecting it in the menu is not entering it")


func test_one_chest_one_point_and_a_full_pack() -> void:
	var nothing := {"level": {}, "mastery": {}, "area_gate": {}, "attribute_points": 1}
	var pack: Array = []
	pack.resize(50)
	var menu := _model(_facts(nothing), {"unopened_chests": 1}, {"app_state": "MENU", "inventory": pack})
	var goals := Model.new().goals(menu)
	assert_eq([goals[0]["title"], goals[0]["detail"]], ["CHEST WAITING", "Pack full: free a slot first"])
	assert_eq(goals[1]["detail"], "1 point to spend")
	menu["app_state"] = "RUNNING"
	assert_eq(Model.new().goals(menu)[0]["detail"], "Open it on the Bounty Board")


func test_the_menu_takes_the_verified_rank_gate() -> void:
	var menu := _model(_facts({"promotion_ready": true}), {}, {"app_state": "MENU", "level": 30,
		"rank1_gate_met": false})
	assert_false(_ids(Model.new().goals(menu)).has("promotion"))
	menu["rank1_gate_met"] = true
	menu["goal_facts"]["promotion_ready"] = false
	assert_eq(_ids(Model.new().goals(menu))[0], "promotion")


func test_a_new_chest_or_point_redraws_the_chip_at_once() -> void:
	var goals := Model.new()
	var facts := _facts({"level": {}, "mastery": {}, "area_gate": {}})
	assert_false(goals.current(_model(facts), 0)["badge"])
	assert_true(goals.current(_model(facts, {"best_bounty": BOUNTY, "unopened_chests": 1}), 10)["badge"])
	assert_eq(goals.current(_model(facts), 20)["badge"], false)
	var pointed := facts.merged({"attribute_points": 2}, true)
	assert_true(goals.current(_model(pointed), 30)["badge"])


func test_the_chip_line_is_short_and_the_board_keeps_the_full_one() -> void:
	var entry := {"template": "hunt_area", "area": "area_01", "params": {}, "target": 125}
	assert_eq(BountyService.chip_text(entry), "Kill 125 enemies · Ashen Outskirts")
	assert_eq(BountyService.description(entry), "Kill 125 enemies in Ashen Outskirts")
	var spent := {"template": BountyBoard.SPENT, "area": "area_01", "params": {}, "target": 1}
	assert_eq(BountyService.chip_text(spent), BountyService.description(spent))


func test_facts_name_the_actions_waiting_in_the_menu() -> void:
	var fresh := _build(_row(1), [])
	assert_eq([fresh["attribute_points"], fresh["new_area"], fresh["promotion_ready"]], [0, {}, false])
	var world := {"foundation_complete": true, "areas": {}}
	var open := _build(_row(30, {"unspent_attribute_points": 4, "world_progress": world}), ["area_01"])
	assert_eq([open["attribute_points"], open["new_area"], open["promotion_ready"]],
		[4, {"area_id": "area_02", "display_name": "Hollow Marsh"}, true])
	world["areas"] = {"area_02": {"next_wave": 2}}
	assert_eq(_build(_row(30, {"world_progress": world}), ["area_01"])["new_area"], {}, "already entered")
	assert_eq(_build(_row(1), ["area_01"])["new_area"], {}, "level too low")
	assert_false(_build(_row(29, {"world_progress": world}), ["area_01"])["promotion_ready"])


func test_the_chip_recomputes_at_most_once_a_second_unless_its_subject_changes() -> void:
	var goals := Model.new()
	assert_eq(goals.current(_model(_facts()), 1000)["title"], "BOUNTY  20 / 40")
	var moved := {"best_bounty": BOUNTY.merged({"progress": 21}, true)}
	assert_eq(goals.current(_model(_facts(), moved), 1500)["title"], "BOUNTY  20 / 40")
	assert_eq(goals.current(_model(_facts(), moved), 2000)["title"], "BOUNTY  21 / 40")
	var next := {"best_bounty": BOUNTY.merged({"id": "bty_9", "progress": 0}, true)}
	assert_eq(goals.current(_model(_facts(), next), 2100)["title"], "BOUNTY  0 / 40")
	assert_eq(goals.current(_model(_facts(), next, {"app_state": "MENU"}), 2200)["id"], "bounty.bty_9")


func _row(level: int, over: Dictionary = {}) -> Dictionary:
	var row := {"level": level, "exp": 0, "rank_id": "base", "mastery_by_family": {},
		"collection": {"milestones": []}}
	row.merge(over, true)
	return row


func _build(row: Dictionary, cleared: Array, family: StringName = &"sword") -> Dictionary:
	return Facts.build(row, AreaCatalog.live(), func(id: StringName) -> bool: return cleared.has(String(id)),
		ExpFixtureData.w1_table(), family)


func test_facts_of_a_new_character() -> void:
	var facts := _build(_row(1), [])
	var table := ExpFixtureData.w1_table()
	assert_eq(facts["xp_total_x100"], 0)
	assert_eq(facts["level"], {"level": 2, "remaining_x100": table.exp_to_next(1)})
	assert_eq(facts["mastery"], {"family": "sword", "milestone": 8, "points_x100": 0,
		"target_x100": V101WeaponMasteryRules.threshold_x100(8)})
	var gate: Dictionary = facts["area_gate"]
	assert_eq([gate["area_id"], gate["levels_left"], gate["boss_name"]], ["area_02", 9, "Hollow Warden"])
	var total := 0
	for level: int in range(1, 10):
		total += table.exp_to_next(level)
	assert_eq(gate["xp_left_x100"], total)


func test_facts_move_on_with_the_character() -> void:
	var table := ExpFixtureData.w1_table()
	var facts := _build(_row(12, {"exp": 500}), ["area_01"])
	assert_eq([facts["area_gate"]["area_id"], facts["area_gate"]["levels_left"],
		facts["area_gate"]["boss_name"]], ["area_03", 8, "Mire Matron"])
	assert_eq(facts["level"]["remaining_x100"], table.exp_to_next(12) - 500)
	assert_eq(facts["xp_total_x100"], _build(_row(11, {"exp": table.exp_to_next(11)}), [])["xp_total_x100"] + 500,
		"cumulative XP does not jump at a level up")
	var paid := _row(30, {"mastery_by_family": {"sword": V101WeaponMasteryRules.threshold_x100(8)}})
	var done := _build(paid, ["area_01", "area_02"])
	assert_eq(done["level"], {}, "Base stops at its cap")
	assert_eq(done["mastery"]["milestone"], 15)
	var gate: Dictionary = done["area_gate"]
	assert_eq([gate.get("area_id"), gate.get("levels_left"), gate.get("boss_name"), gate.get("rank_left")],
		["area_04", 0, "Quarry Colossus", true], "Cinder is next after the Base areas open")
	paid["mastery_by_family"]["sword"] = V101WeaponMasteryRules.threshold_x100(25)
	assert_eq(_build(paid, [])["mastery"], {})
	assert_eq(_build(paid, [], &"")["mastery"], {}, "no weapon, no mastery goal")


func test_cinder_requires_rank_one_even_after_quarry_and_level_thirty() -> void:
	var cleared := ["area_01", "area_02", "area_03"]
	var facts := _build(_row(30), cleared)
	assert_eq(facts["new_area"], {}, "never advertise Cinder as open to Base")
	var gate: Dictionary = facts["area_gate"]
	assert_eq([gate.get("area_id"), gate.get("levels_left"), gate.get("boss_name"), gate.get("rank_left")],
		["area_04", 0, "", true])
	var only_gate := facts.merged({"level": {}, "mastery": {}}, true)
	var no_rate_guess := Model.new()
	var later := only_gate.merged({"xp_total_x100": only_gate["xp_total_x100"] + 3000}, true)
	_rated(no_rate_guess, _model(only_gate, {}), _model(later, {}))
	var view: Dictionary = no_rate_guess.view(_model(later, {}))
	assert_eq([view.get("id"), view.get("detail"), view.get("eta_text")],
		["gate.area_04", "Reach Rank I", ""], "promotion is not time estimable from XP")


func test_rank_one_cinder_still_requires_quarry_and_level_thirty() -> void:
	var rank := {"rank_id": String(AttributeAllocation.RANK_1)}
	var cleared := ["area_01", "area_02", "area_03"]
	var short_level := _build(_row(29, rank), cleared)
	var gate: Dictionary = short_level["area_gate"]
	assert_eq([gate.get("area_id"), gate.get("levels_left"), gate.get("boss_name"), gate.get("rank_left")],
		["area_04", 1, "", false])
	assert_eq(short_level["new_area"], {})
	# An earlier map already entered is not a new area, even with its boss standing.
	var before_quarry := rank.merged({"world_progress": {"areas": {"area_03": {"next_wave": 21}}}})
	var short_boss := _build(_row(30, before_quarry), ["area_01", "area_02"])
	gate = short_boss["area_gate"]
	assert_eq([gate.get("area_id"), gate.get("levels_left"), gate.get("boss_name"), gate.get("rank_left")],
		["area_04", 0, "Quarry Colossus", false])
	assert_eq(short_boss["new_area"], {})
	var opened := _build(_row(30, rank), cleared)
	gate = opened["area_gate"]
	assert_eq([gate.get("area_id"), gate.get("levels_left"), gate.get("boss_name"), gate.get("rank_left")],
		["area_05", 10, "Ember Khan", false], "Cinder is open; Abbey is the next gate")
	assert_eq(opened["new_area"], {"area_id": "area_04", "display_name": "Cinder Steppe"})
	cleared.append("area_04")
	assert_eq(_build(_row(30, rank), cleared)["new_area"], {}, "already cleared")
	var abbey := _build(_row(39, rank), cleared)
	assert_eq([abbey["area_gate"]["area_id"], abbey["area_gate"]["levels_left"]], ["area_05", 1])
	assert_eq(abbey["new_area"], {})
	abbey = _build(_row(40, rank), cleared)
	gate = abbey["area_gate"]
	assert_eq([gate.get("area_id"), gate.get("levels_left"), gate.get("boss_name"), gate.get("rank_left")],
		["area_06", 10, "Abbess of Tides", false], "Abbey opens before Rust")
	assert_eq(abbey["new_area"], {"area_id": "area_05", "display_name": "Drowned Abbey"})
	cleared.append("area_05")
	var rust := _build(_row(49, rank), cleared)
	assert_eq([rust["area_gate"]["area_id"], rust["area_gate"]["levels_left"]], ["area_06", 1])
	assert_eq(rust["new_area"], {})
	rust = _build(_row(50, rank), cleared)
	assert_eq([rust["area_gate"]["area_id"], rust["area_gate"]["levels_left"]], ["area_07", 10])
	cleared.append("area_06")
	var canopy := _build(_row(60, rank), cleared)
	assert_eq([canopy["area_gate"]["area_id"], canopy["area_gate"]["levels_left"]], ["area_08", 10])
	cleared.append("area_07")
	assert_eq(_build(_row(70, rank), cleared)["area_gate"], {}, "final destination reached")
	assert_eq(rust["new_area"], {"area_id": "area_06", "display_name": "Rust Labyrinth"})


func _claim(label: String, gold: int = 100, cogs: int = 20) -> Dictionary:
	return {"type": "bounty_claimed", "id": "bty_1", "label": label, "reward": {"gold": gold, "cogs": cogs}}


func _milestone(label: String, gold: int = 20, title: String = "") -> Dictionary:
	return {"type": "milestone_unlocked", "id": "ms.x", "label": label,
		"reward": {"gold": gold, "cogs": 0, "sp": 0, "title": title}}


## Every milestone title fits its toast in both languages: nothing is cut at the chip edge.
func test_every_milestone_title_fits_its_toast() -> void:
	var translations := load("res://game/presentation/ui/shared/vietnamese.gd")
	var toast: Control = load("res://game/presentation/hud/loop_toast.gd").new()
	toast.theme = load("res://assets/ui/theme/void_theme.tres")
	add_child_autofree(toast)
	var clipped: Array = []
	for language: int in [0, 1]:
		translations.apply(language)
		for row: Dictionary in MilestoneCatalog.rows():
			toast.reset()
			toast.push({"type": "milestone_unlocked", "id": row.id, "label": row.label,
				"reward": {"gold": row.gold, "cogs": row.cogs, "sp": 0, "title": ""}}, 0)
			await wait_process_frames(2)
			var label := toast.slot_node("title").find_children("*", "Label", true, false)[0] as Label
			var width := label.get_theme_font("font").get_string_size(String(TranslationServer.translate(label.text)),
				HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
			if width > label.size.x:
				clipped.append("%s %d > %d" % [TranslationServer.translate(label.text), width, label.size.x])
	translations.apply(0)
	assert_eq(clipped, [])


func test_toast_takes_only_claims_and_milestones() -> void:
	var toast := ToastModel.new()
	assert_false(toast.push({"type": "enemy_reward"}, 0))
	assert_eq(toast.current(0), {})


func test_claims_that_arrive_together_are_one_toast_and_milestones_wait_their_turn() -> void:
	var toast := ToastModel.new()
	assert_true(toast.push(_claim("Salvage 3 items"), 1000))
	assert_eq(toast.current(1000)["title"], "Bounty claimed")
	toast.push(_milestone("First kill: Grunt"), 1000)
	toast.push(_claim("Collect 30 gold", 50, 5), 1000)
	var shown := toast.current(1000)
	assert_eq([shown["title"], shown["gold"], shown["cogs"]], ["2 bounties claimed", 150, 25])
	assert_eq(shown["plain"], "Bounty claimed: Salvage 3 items, Collect 30 gold  ·  +150 gold  ·  +25 cogs")
	assert_eq(toast.current(1000 + ToastModel.HOLD_MSEC - 1)["title"], "2 bounties claimed")
	var next := toast.current(1000 + ToastModel.HOLD_MSEC)
	assert_eq([next["title"], next["gold"], next["cogs"], next["icon_id"]], ["First kill: Grunt", 20, 0, "points"])
	assert_eq(toast.current(1000 + 2 * ToastModel.HOLD_MSEC), {})


func test_a_late_claim_starts_a_new_toast_and_titles_are_kept() -> void:
	var toast := ToastModel.new()
	toast.push(_milestone("Reach level 30", 1500, "Foundation"), 0)
	assert_string_contains(toast.current(0)["plain"], "Title: Foundation")
	toast.push(_milestone("First salvage"), ToastModel.MERGE_MSEC)
	assert_eq(toast.current(ToastModel.MERGE_MSEC)["title"], "Reach level 30", "shown too long to change")
	assert_eq(toast.current(ToastModel.HOLD_MSEC)["title"], "New title: Foundation")
	assert_eq(toast.current(2 * ToastModel.HOLD_MSEC)["title"], "First salvage")
	toast.clear()
	assert_eq(toast.current(2 * ToastModel.HOLD_MSEC), {})


func test_toast_is_described_once_per_change() -> void:
	var toast := ToastModel.new()
	toast.push(_claim("Salvage 3 items"), 0)
	var first := toast.current(0)
	assert_true(is_same(toast.current(16), first))
	toast.push(_claim("Collect 30 gold"), 32)
	assert_eq(toast.current(32)["title"], "2 bounties claimed")


func test_every_merged_milestone_is_shown_by_name_with_its_sp_and_title() -> void:
	var toast := ToastModel.new()
	var clear := _milestone("First clear: Ashen Outskirts", 150, "Cleared: Ashen Outskirts")
	clear["reward"]["sp"] = 1
	toast.push(_milestone("First kill: Grunt", 20), 0)
	toast.push(clear, 0)
	var seen: Array = []
	for step: int in 4:
		var shown := toast.current(step * ToastModel.HOLD_MSEC)
		if not shown.is_empty():
			seen.append([shown["title"], shown["gold"], shown["wide"]])
	assert_eq(seen, [["First kill: Grunt", 20, false], ["First clear: Ashen Outskirts", 150, false],
		["+1 SP  ·  New title: Cleared: Ashen Outskirts", 0, true]])


# --- Rank II and III (V101-D91/D92) -----------------------------------------------------------


## A saved ranked character: `herald` is the Area 08 boss clears, `floor` the Rift best.
func _ranked_facts(rank: String, level: int, herald: int, floor_reached: int, gear: int) -> Dictionary:
	var row := _row(level, {"rank_id": rank, "world_progress": {"areas": {"area_08":
		{"cleared": herald > 0, "boss_clears": herald}}}, "rift": {"best_floor": floor_reached}})
	return Facts.build(row, AreaCatalog.live(), func(_id: StringName) -> bool: return true,
		ExpFixtureData.for_rank(ExpFixtureData.w1_table(), StringName(rank)), &"sword", gear)


func _rank_goal(facts: Dictionary, over: Dictionary = {}) -> Dictionary:
	for goal: Dictionary in Model.new().goals(_model(facts, {}, over)):
		if goal["kind"] in ["promotion", "rank"]:
			return goal
	return {}


func test_a_rank_one_character_is_told_what_rank_two_still_needs() -> void:
	var facts := _ranked_facts("rank_1", 75, 0, 0, GearScore.G2 - 1)
	assert_eq(facts["rank_up"]["missing"].map(func(entry: Dictionary) -> String: return entry["id"]),
		["level", "area_clear", "class_fragments", "gear_score"])
	var goal := _rank_goal(facts)
	assert_eq([goal["kind"], goal["title"], goal["detail"]],
		["rank", "RANK II", "Reach Lv.80  (5 levels)  ·  Defeat Herald of the Void"])
	assert_eq(_rank_goal(_ranked_facts("rank_1", 80, 1, 0, GearScore.G2))["detail"],
		"Class Fragments 1 / 3")


func test_a_ready_character_is_offered_the_next_rank() -> void:
	for row: Array in [["rank_1", 80, 3, 0, GearScore.G2, "rank_2", "Promote to Rank II"],
			["rank_2", 150, 10, 20, GearScore.G3, "rank_3", "Promote to Rank III"]]:
		var facts := _ranked_facts(row[0], row[1], row[2], row[3], row[4])
		var goal := _rank_goal(facts)
		assert_eq([goal["id"], goal["title"], goal["detail"]],
			["promotion." + row[5], "RANK UP READY", row[6]])
	assert_eq(_rank_goal(_ranked_facts("rank_2", 150, 10, 19, GearScore.G3))["detail"],
		"Void Rift floor 19 / 20")


func test_the_top_rank_and_the_menu_status_have_the_last_word() -> void:
	assert_eq(_rank_goal(_ranked_facts("rank_3", 151, 10, 20, GearScore.G3)), {})
	# The Rank I credit of the menu never offers a ranked character its class again.
	var menu := {"app_state": "MENU", "level": 80, "rank1_gate_met": true}
	assert_eq(_rank_goal(_ranked_facts("rank_3", 151, 10, 20, GearScore.G3), menu), {})
	var unsaved := menu.merged({"rank_up": {"ready": false}})
	assert_eq(_rank_goal(_ranked_facts("rank_1", 80, 3, 0, GearScore.G2), unsaved), {})


func test_the_rank_goal_reads_in_vietnamese() -> void:
	var translation: Translation = load("res://game/presentation/ui/shared/vietnamese.gd").new()
	for text: String in ["RANK II", "Reach Lv.80  (5 levels)  ·  Defeat Herald of the Void",
			"Class Fragments 1 / 3", "Gear Score 100 / 200", "Void Rift floor 19 / 20",
			"Promote to Rank III", "Auto-cast order: slot 1, slot 2, slot 3, slot 4, weapon skill.",
			"Clear Slot 3. Later skills move up one slot.", "Clear Slot 4.",
			"Promotion not applied: this request is out of date. Nothing changed.",
			"Refund 2 learned skills (3 SP) and empty all 4 slots? Costs 1750 of your 5000 gold."]:
		var shown := String(translation.get_message(text))
		assert_ne(shown, text)
		for word: String in ["slot", "Slot", "Reach", "Defeat", "Fragments", "Score", "floor", "Promot", "Nothing"]:
			assert_false(shown.contains(word), "%s -> %s" % [text, shown])
