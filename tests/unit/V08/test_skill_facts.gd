extends GutTest
## V08: skill icon numbers and tooltips come from the authored W2 content, in short English.

const Facts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")


func test_every_base_family_has_numbers_from_authored_content() -> void:
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var facts := Facts.for_family(family)
		var diag := ValidationResult.new()
		var normal := V101W2BaseWeaponContent.normal_action(family, diag)
		var active := V101W2BaseWeaponContent.active_spec(family, diag)
		assert_not_null(normal, diag.summary())
		assert_not_null(active, diag.summary())
		assert_eq(facts["normal"]["number"], Facts.percent_text(normal.coefficient_bps), String(family))
		assert_eq(int(facts["active"]["cooldown_ticks"]), active.cooldown_ticks, String(family))
		assert_eq(facts["active"]["number"], Facts.seconds_text(active.cooldown_ticks))
		assert_false(String(facts["passive"]["number"]).is_empty(), "%s passive has a short number" % family)
		for role: String in ["normal", "active", "passive"]:
			assert_eq(facts[role]["icon_id"], "skill_%s_%s" % [family, role])
			assert_false(String(facts[role]["tip"]).is_empty())


func test_known_authored_values_render_as_expected() -> void:
	assert_eq(Facts.for_family(&"slingshot")["normal"]["number"], "95%")
	assert_eq(Facts.for_family(&"gloves")["active"]["number"], "4s")
	assert_eq(Facts.for_family(&"wand")["active"]["number"], "2.5s")
	assert_eq(Facts.for_family(&"gloves")["passive"]["number"], "+5% VIT")
	assert_eq(Facts.for_family(&"dagger")["passive"]["number"], "+5% AGI")
	assert_eq(Facts.for_family(&"slingshot")["passive"]["number"], "+5% ASPD")
	assert_string_contains(Facts.for_family(&"dagger")["active"]["tip"], "total over 3 hits")
	assert_string_contains(Facts.for_family(&"slingshot")["active"]["tip"], "×3")


func test_text_is_ascii_english_without_vietnamese_marks() -> void:
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var facts := Facts.for_family(family)
		for role: String in ["normal", "active", "passive"]:
			for value: String in [String(facts[role]["tip"]), String(facts[role]["number"])]:
				for index: int in value.length():
					var code := value.unicode_at(index)
					assert_true(code < 0x250 or code == 0x00B7, "no Vietnamese or odd glyph in '%s'" % value)


func test_unknown_family_yields_a_placeholder_not_an_invention() -> void:
	var facts := Facts.for_family(&"halberd")
	assert_eq(facts["normal"]["number"], "")
	assert_eq(int(facts["active"]["cooldown_ticks"]), 0)
	assert_eq(facts["normal"]["icon_id"], "skill_halberd_normal")


func test_number_formats() -> void:
	assert_eq(Facts.percent_text(8500), "85%")
	assert_eq(Facts.percent_text(12050), "120.5%")
	assert_eq(Facts.percent_text(12005), "120.05%")
	assert_eq(Facts.seconds_text(0), "")
	assert_eq(Facts.seconds_text(150), "2.5s")
	assert_eq(Facts.seconds_text(180), "3s")


func test_archer_chips_leave_the_full_qualifier_in_the_tooltip() -> void:
	var bow: Dictionary = Facts.for_family(&"bow")["passive"]
	assert_eq(bow["number"], "+5%")
	assert_string_contains(bow["tip"], "PROJECTILE SPEED")
	assert_string_contains(bow["tip"], "+3% ATK")
	var crossbow: Dictionary = Facts.for_family(&"crossbow")["passive"]
	assert_eq(crossbow["number"], "+10%")
	assert_string_contains(crossbow["tip"], "large enemies and bosses")
