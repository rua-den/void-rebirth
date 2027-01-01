extends GutTest
## W3-13: the resource bar and the two class-skill tiles.

const Strip = preload("res://game/presentation/hud/class_skill_strip.gd")
const CombatHud = preload("res://game/presentation/hud/combat_hud.gd")
const Glyphs = preload("res://game/presentation/ui/icons/skill_glyphs.gd")
const TacticsScreen = preload("res://game/presentation/screens/tactics/tactics_screen.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")


func _rage(amount: int) -> Dictionary:
	return {"id": "rage", "amount_x100": amount, "capacity_x100": 10000}


func _slot(id: String, cost: int, remaining: int = 0, ready: bool = true) -> Dictionary:
	return {"skill_id": id, "cost_x100": cost, "cooldown_remaining": remaining,
		"cooldown_total": 480, "ready": ready}


func test_amount_is_floored() -> void:
	assert_eq(Strip.view(_rage(3050), [])["amount"], 30)
	assert_eq(Strip.view(_rage(3099), [])["amount"], 30)
	assert_eq(Strip.view(_rage(3050), [])["capacity"], 100)


func test_cost_3000_is_ready_at_3000_and_not_at_2999() -> void:
	var slots := [_slot("warrior_rending_slash", 3000)]
	var enough: Dictionary = Strip.view(_rage(3000), slots)["slots"][0]
	assert_eq(enough["state"], Strip.READY)
	assert_true(enough["affordable"])
	var short: Dictionary = Strip.view(_rage(2999), slots)["slots"][0]
	assert_eq(short["state"], Strip.NO_RESOURCE)
	assert_eq(short["detail"], "Not enough Rage")


func test_cooldown_waiting_and_empty_states() -> void:
	var view := Strip.view(_rage(0), [_slot("warrior_whirl", 4000, 240, false)])
	assert_eq(view["slots"][0]["state"], Strip.COOLDOWN)
	assert_eq(view["slots"][0]["detail"], "")
	assert_eq(view["slots"][0]["fraction"], 0.5)
	assert_false(view["slots"][0]["affordable"])
	assert_eq(view["slots"][1]["state"], Strip.EMPTY)
	assert_eq(view["slots"][1]["detail"], "Empty")
	var waiting := Strip.view(_rage(9000), [_slot("warrior_whirl", 4000, 0, false)])
	assert_eq(waiting["slots"][0]["state"], Strip.WAITING)
	for slot: Dictionary in Strip.view(_rage(0), [])["slots"]:
		assert_eq(slot["state"], Strip.EMPTY)


func test_control_follows_the_read_model_and_hides_without_a_pool() -> void:
	var strip: Strip = autofree(Strip.new())
	add_child(strip)
	assert_false(strip.visible)
	strip.show_state(_rage(3050), [_slot("warrior_war_cry", 3000)])
	assert_true(strip.visible)
	assert_eq(strip.amount_label.text, "30 / 100")
	assert_eq(strip.name_label.text, "RAGE  ·  AUTO")
	assert_eq(strip.bar.value, 3050.0)
	assert_eq(strip.tiles[0].view["name"], "War Cry")
	assert_eq(strip.tiles[1].view["detail"], "Empty")
	assert_eq(strip.tiles[1].view["cost"], "Menu › Skill Build")
	assert_string_contains(strip.tiles[0].tooltip_text, "Auto-cast")
	assert_eq(strip.focus_mode, Control.FOCUS_NONE)
	strip.show_state({}, [])
	assert_false(strip.visible)


func test_equal_inputs_return_before_any_work() -> void:
	var strip: Strip = autofree(Strip.new())
	add_child(strip)
	var resource := _rage(3050)
	var slots := [_slot("warrior_war_cry", 3000)]
	strip.show_state(resource, slots)
	strip.amount_label.text = "untouched"
	strip.show_state(resource.duplicate(), slots.duplicate(true))
	assert_eq(strip.amount_label.text, "untouched")
	resource["amount_x100"] = 4000
	strip.show_state(resource, slots)
	assert_eq(strip.amount_label.text, "40 / 100", "an in-place change is still seen")
	slots[0]["cooldown_remaining"] = 60
	strip.show_state(resource, slots)
	assert_eq(strip.tiles[0].view["state"], Strip.COOLDOWN)


func test_equipped_icons_follow_the_skill_across_slot_changes_and_cooldown() -> void:
	var strip: Strip = autofree(Strip.new())
	add_child(strip)
	var war_cry := _slot("warrior_war_cry", 3000)
	var whirl := _slot("warrior_whirl", 4000)
	strip.show_state(_rage(5000), [war_cry, whirl])
	var first := strip.tiles[0].icon
	var second := strip.tiles[1].icon
	assert_not_null(first)
	assert_not_null(second)
	assert_eq(first, Glyphs.texture(&"warrior_war_cry"))
	assert_eq(second, Glyphs.texture(&"warrior_whirl"))
	assert_ne(first, second)
	war_cry["cooldown_remaining"] = 60
	strip.show_state(_rage(1500), [war_cry, whirl])
	assert_eq(strip.tiles[0].view["state"], Strip.COOLDOWN)
	assert_eq(strip.tiles[0].icon, first)
	assert_eq(strip.tiles[1].view["state"], Strip.NO_RESOURCE)
	assert_eq(strip.tiles[1].icon, second)
	strip.show_state(_rage(5000), [whirl])
	assert_eq(strip.tiles[0].icon, second)
	assert_null(strip.tiles[1].icon)


func test_the_bar_has_one_colour_per_resource() -> void:
	var strip: Strip = autofree(Strip.new())
	add_child(strip)
	var seen: Array[Color] = []
	for row: Array in [["rage", VoidTokens.DANGER], ["focus", Strip.FILL["focus"]], ["mana", VoidTokens.MAGE_ACCENT],
			["chi", VoidTokens.MAGE_GLOW], ["energy", Strip.FILL["energy"]]]:
		strip.show_state({"id": row[0], "amount_x100": 5000, "capacity_x100": 10000}, [])
		var color: Color = (strip.bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color
		assert_eq(color, row[1], row[0])
		assert_does_not_have(seen, color, row[0])
		seen.append(color)


func test_no_resource_but_rage_looks_like_health() -> void:
	for id: String in ["focus", "energy"]:
		var hue: float = (Strip.FILL[id] as Color).h
		for health: Color in [VoidTokens.HP_GOOD, VoidTokens.HP_LOW, VoidTokens.HP_CRITICAL]:
			var apart := absf(hue - health.h)
			assert_gt(minf(apart, 1.0 - apart) * 360.0, 30.0, "%s %s" % [id, health])


func test_pool_and_slot_updates_are_independent_including_in_place_mutation() -> void:
	var strip: Strip = autofree(Strip.new())
	add_child(strip)
	var pool := _rage(3200)
	var slots := [_slot("warrior_war_cry", 3000), _slot("warrior_whirl", 4000)]
	strip.show_state(pool, slots)
	var untouched := strip.tiles[0].view
	pool["amount_x100"] = 3300
	strip.show_state(pool, slots)
	assert_same(strip.tiles[0].view, untouched)
	assert_eq(strip.amount_label.text, "33 / 100")
	strip.amount_label.text = "unchanged"
	slots[1]["cooldown_remaining"] = 120
	strip.show_state(pool, slots)
	assert_eq(strip.amount_label.text, "unchanged")
	assert_same(strip.tiles[0].view, untouched)
	assert_eq(strip.tiles[1].view["fraction"], 0.25)
	pool["amount_x100"] = 2999
	strip.show_state(pool, slots)
	assert_eq(strip.tiles[0].view["state"], Strip.NO_RESOURCE)
	strip.show_state({}, [])
	strip.show_state(_rage(5000), slots)
	assert_eq(strip.tiles[0].view["state"], Strip.READY)


## V101-D119: an empty class slot is a small "+"; the words are in its tooltip.
func test_an_empty_slot_is_a_small_plus_with_the_words_in_its_tooltip() -> void:
	var strip: Strip = autofree(Strip.new())
	add_child(strip)
	strip.show_state(_rage(0), [])
	await wait_process_frames(2)
	assert_null(strip.find_child("EmptyClassSkills", true, false))
	for tile: Control in strip.tiles:
		assert_true(tile.visible)
		assert_eq(tile.size, Strip.EMPTY_SIZE)
		assert_string_contains(tile.tooltip_text, "Menu › Skill Build")
	strip.show_state(_rage(0), [_slot("warrior_whirl", 4000)])
	await wait_process_frames(2)
	assert_eq(strip.tiles[0].size, Strip.TILE_SIZE, "an equipped slot is a full square")
	assert_eq(strip.tiles[1].size, Strip.EMPTY_SIZE)
	strip.show_state(_rage(0), [])
	assert_null(strip.tiles[0].icon)


## V101-D97: the combat strip shows as many tiles as the rank has slots, in slot order.
func test_rank_two_and_three_show_every_class_slot() -> void:
	for count: int in [2, 3, 4]:
		var strip: CombatHud.RankSkillStrip = autofree(CombatHud.RankSkillStrip.new())
		add_child(strip)
		var slots := [_slot("warrior_war_cry", 3000), _slot("warrior_whirl", 4000),
			_slot("warrior_rending_slash", 2500, 240, false)].slice(0, mini(count, 3))
		strip.show_ranked(_rage(3500), slots, count)
		assert_eq(strip.tiles.size(), count)
		assert_lt(strip.get_combined_minimum_size().x, 450.0, "the footer keeps its width at %d slots" % count)
		if count > 2:
			assert_eq(strip.tiles[2].view["name"], "Rending Slash")
			assert_eq(strip.tiles[2].view["state"], Strip.COOLDOWN)
		if count > 3:
			assert_eq([strip.tiles[3].view["name"], strip.tiles[3].view["state"]], ["Slot 4", Strip.EMPTY])
		strip.show_ranked(_rage(3500), [], count)
		assert_eq(strip.tiles.filter(func(tile: Control) -> bool: return tile.visible).size(), count)
		assert_eq(strip.tiles.map(func(tile: Control) -> Vector2: return tile.custom_minimum_size).count(Strip.EMPTY_SIZE), count)
		strip.show_ranked({}, [], count)
		assert_false(strip.visible)
		strip.show_ranked(_rage(3500), slots, count)
		assert_true(strip.tiles[count - 1].visible)


## M4: a class slot the rank has opened shows the HUD's "+" square while empty; the lock stays for
## a slot the rank has not opened.
func test_tactics_shows_an_open_class_slot_empty_and_a_locked_one_with_the_lock() -> void:
	for case: Array in [["rank_1", ["warrior_war_cry"], 1, 0], ["rank_1", [], 2, 0], ["base", [], 0, 2]]:
		var screen: CanvasLayer = add_child_autofree(TacticsScreen.new())
		screen.setup({"rank_id": case[0], "weapon_family": "sword", "tactics": {"profession": "warrior",
			"draft": {"auto": true, "preference": "balanced", "custom_rules": []}, "counts": {},
			"slots": case[1]}}, Widgets.new(), Callable())
		var empty := screen.find_children("*", "Control", true, false).filter(
			func(node: Node) -> bool: return node is Strip.Tile and node.view.state == Strip.EMPTY)
		var locks := screen.find_children("*", "TextureRect", true, false).filter(
			func(node: Node) -> bool: return (node as TextureRect).texture == Widgets.icon("lock"))
		assert_eq([empty.size(), locks.size()], [case[2], case[3]], str(case))
