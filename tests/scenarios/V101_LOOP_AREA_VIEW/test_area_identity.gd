extends GutTest
## Areas 02 and 03 dress the same arena; Area 01 is byte for byte the stock layout.

const AreaTheme = preload("res://game/presentation/environment/area_theme.gd")
const Picker = preload("res://game/presentation/screens/world/area_picker.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")


func _environment(view: ArenaView) -> ArenaEnvironment:
	for child: Node in view.get_children():
		if child is ArenaEnvironment:
			return child as ArenaEnvironment
	return null


func test_area_01_keeps_the_stock_layout_and_others_differ_within_bounds() -> void:
	var view := ArenaView.new()
	add_child_autofree(view)
	var art := _environment(view)
	var bounds := art.bounds()
	var stock := EnvironmentLayout.build(bounds, ArenaEnvironment.DEFAULT_SEED, false).signature()
	assert_eq(art.layout_signature(), stock)
	view.set_area(&"area_01")
	assert_eq(art.layout_signature(), stock)
	var seen := {stock: true}
	for area: StringName in [AreaTheme.MARSH, AreaTheme.QUARRY, AreaTheme.CINDER, AreaTheme.ABBEY, AreaTheme.RUST, AreaTheme.CANOPY, AreaTheme.THRESHOLD]:
		view.set_area(area)
		assert_eq(art.bounds(), bounds)
		seen[art.layout_signature()] = true
		assert_gt(art.layout().props.size(), 6 if area == AreaTheme.RUST else 10)
		if area == AreaTheme.RUST:
			assert_gt(art.layout().decals.size(),100,"Industrial steel and bolted slats are drawn in the existing floor.")
			assert_eq(art.layout().props.filter(func(p: EnvironmentLayout.Prop) -> bool: return p.kind == EnvironmentLayout.Kind.FORGE_DRUM).size(),8)
		if area == AreaTheme.CINDER:
			assert_true(art.layout().stones.is_empty(), "Ash beds do not reuse the paved courtyard.")
			assert_gt(art.layout().decals.size(), 30)
		if area == AreaTheme.ABBEY:
			assert_gt(art.layout().decals.size(), 28, "Flood lanes and broken reflections are baked into the floor.")
			assert_eq(art.layout().props.filter(func(p: EnvironmentLayout.Prop) -> bool: return p.kind == EnvironmentLayout.Kind.BELL_ARCH).size(), 13)
		if area == AreaTheme.CANOPY:
			assert_true(art.layout().props.all(func(p: EnvironmentLayout.Prop) -> bool:
				return p.kind == EnvironmentLayout.Kind.DEAD_TREE and p.tint.v > 0.55))
		if area == AreaTheme.THRESHOLD:
			assert_true(art.layout().props.all(func(p: EnvironmentLayout.Prop) -> bool:
				return p.kind == EnvironmentLayout.Kind.FLOATING_SHARD))
		for prop: EnvironmentLayout.Prop in art.layout().props + art.layout().front_props:
			assert_false(prop.rect.intersects(bounds), "%s prop inside the playfield" % area)
		assert_ne(art.layout().mortar_color, VoidTokens.STONE_MORTAR)
	assert_eq(seen.size(), 8)
	view.set_area(&"area_01")
	assert_eq(art.layout_signature(), stock)
	assert_eq(art.layout().mortar_color, VoidTokens.STONE_MORTAR)


func test_menu_cards_name_the_new_areas() -> void:
	var widgets := Widgets.new()
	for entry: Array in [["area_02", "HOLLOW MARSH"], ["area_03", "BONE QUARRY"], ["area_04", "CINDER STEPPE"], ["area_05", "DROWNED ABBEY"], ["area_06", "RUST LABYRINTH"],
			["area_07", "PALE CANOPY"], ["area_08", "VOID THRESHOLD"]]:
		var card: Button = Picker.build_card({"area_id": entry[0], "display_name": "Coming soon",
			"selectable": false}, {}, true, widgets, func(_id: StringName) -> void: pass)
		add_child_autofree(card)
		var titles: Array = card.find_children("*", "Label", true, false).map(func(n: Node) -> String: return (n as Label).text)
		assert_has(titles, entry[1])


func test_picker_drop_targets_match_the_shipped_tier_two_favored_slots() -> void:
	assert_eq(Picker.favored_drop_names(&"area_04"), "Cinderforged Plate / Ashguard Greaves")
	assert_eq(Picker.favored_drop_names(&"area_05"), "Tideward Helm / Drowned Rosary")
	assert_eq(Picker.favored_drop_names(&"area_06", &"dagger", 2), "Gearforged Dagger / Ironheart Ring")
	assert_eq(Picker.favored_drop_names(&"area_06", &"wand", 3), "Overforged Wand / Forgeheart Ring")
	assert_eq(Picker.favored_drop_names(&"area_07"), "Forgeheart Ring / Overforged Pendant")
	assert_eq(Picker.favored_drop_names(&"area_08"), "Overforged Boots / Overforged Greaves")


func test_frontier_picker_retains_gate_and_lists_tier_three() -> void:
	var widgets := Widgets.new()
	var blocked := {"area_id": "area_08", "selectable": false, "lock_reason": "Defeat the Weeping Stag"}
	var card := Picker.build_card(blocked, {}, true, widgets, func(_id: StringName) -> void: pass)
	add_child_autofree(card)
	assert_true(card.disabled)
	assert_string_contains(card.tooltip_text, "Defeat the Weeping Stag")
	assert_string_contains(card.tooltip_text, "Tier III")
	var open := {"area_id": "area_08", "selectable": true, "next_wave": 5, "final_wave": 21}
	var selected := Picker.build_card(open, {"area_id": "area_08"}, true, widgets, func(_id: StringName) -> void: pass)
	add_child_autofree(selected)
	assert_false(selected.disabled)
	assert_string_contains((selected.get_node("TargetDrop") as Label).text, "T3")
	assert_string_contains((selected.get_node("AreaFacts") as Label).text, "NEXT WAVE 5 / 21")
