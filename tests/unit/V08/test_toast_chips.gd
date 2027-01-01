extends GutTest
## V08: reward feedback is a calm, fixed-size chip strip. Rapid events coalesce, chips have fixed
## slots so none moves another, and the plain-text fallback is always kept.

const Chips = preload("res://game/presentation/hud/toast_chips.gd")
const Strip = preload("res://game/presentation/hud/toast_strip.gd")


func _item(id: String, family: String = "sword") -> Dictionary:
	return {"id": id, "family": family, "name": "Trial " + family.capitalize()}


func test_rapid_rewards_coalesce_into_one_set() -> void:
	var model := Chips.new()
	model.push_reward(1000, 100, 100, {}, 0, 0)
	model.push_reward(1400, 150, 100, {}, 2, 0)
	model.push_reward(1900, 100, 100, _item("item_1"), 0, 1)
	var view := model.view(2000)
	assert_eq(view["exp"]["text"], "+3.5", "100 + 150 + 100 points at x100 scale")
	assert_eq(view["gold"]["text"], "+2")
	assert_eq(view["cogs"]["text"], "+1")
	assert_true(view.has("item0"))
	assert_false(view.has("item1"))
	assert_eq(model.plain_text(), "EXP +3.5  ·  Found Trial Sword  ·  Gold +2  ·  Cogs +1")


func test_a_pause_longer_than_the_window_starts_a_fresh_set() -> void:
	var model := Chips.new()
	model.push_reward(0, 200, 100, {}, 5, 0)
	model.push_reward(Chips.WINDOW_MSEC + 10, 100, 100, {}, 0, 0)
	var view := model.view(Chips.WINDOW_MSEC + 20)
	assert_eq(view["exp"]["text"], "+1")
	assert_false(view.has("gold"), "the earlier gold belongs to the previous set")


func test_totals_never_accumulate_beyond_the_span() -> void:
	var model := Chips.new()
	var now := 0
	for index: int in 30:
		model.push_reward(now, 100, 100, {}, 0, 0)
		now += 700
	var view := model.view(now)
	var text: String = view["exp"]["text"]
	assert_lt(float(text.trim_prefix("+")), 10.0, "a long fight keeps a recent summary, not an ever-growing total: " + text)


func test_item_chips_are_capped_with_an_overflow_count_and_dedupe() -> void:
	var model := Chips.new()
	for index: int in 5:
		model.push_reward(100 * index, 100, 100, _item("item_%d" % index, ["sword", "wand", "gloves", "dagger", "slingshot"][index]), 0, 0)
	model.push_reward(600, 100, 100, _item("item_4", "slingshot"), 0, 0)
	var view := model.view(700)
	assert_true(view.has("item0") and view.has("item1"))
	assert_eq(view["more"]["text"], "+3")
	assert_eq(view["item1"]["icon_id"], "weapon_slingshot", "the found weapon's own icon")
	assert_eq(view["item0"]["icon_id"], "weapon_dagger")


func test_non_weapon_loot_uses_the_generic_item_icon() -> void:
	var model := Chips.new()
	model.push_reward(0, 100, 100, {"id": "item_9", "family": "", "name": "Patched Hide"}, 0, 0)
	assert_eq(model.view(1)["item0"]["icon_id"], "item")


func test_full_pack_shows_a_notice_chip_and_no_item_chip() -> void:
	var model := Chips.new()
	model.push_reward(0, 100, 100, _item("item_1"), 0, 0, Chips.WARN_FULL)
	var view := model.view(1)
	assert_false(view.has("item0"), "the lost item is not shown as found")
	# The card and the steady Pack note carry the loss; a warning chip would repeat it.
	assert_false(view.has("warn"))
	assert_eq(view["card"]["line"], "Pack full, lost")
	assert_eq(model.pack_loss_text(), "Pack full  ·  1 item lost")
	assert_string_contains(model.plain_text(), "Pack full")


## The full-Pack card expires inside a chip set that is still running: the item found before the
## loss must not come back as a card for the rest of that set.
func test_an_older_found_card_never_returns_after_the_full_pack_card() -> void:
	var model := Chips.new()
	model.push_reward(0, 100, 100, _item("item_1"), 0, 0)
	model.push_reward(200, 100, 100, _item("item_2", "wand"), 0, 0, Chips.WARN_FULL)
	for now: int in [1500, 3000, 3900]:
		model.push_reward(now, 100, 100, {}, 0, 0)
	var view := model.view(3900)
	assert_true(view.has("item0"), "the same chip set is still running")
	assert_false(view.has("card"), "no older Found card after the loss card")


func test_an_item_found_after_the_loss_still_gets_its_card() -> void:
	var model := Chips.new()
	model.push_reward(0, 100, 100, _item("item_2", "wand"), 0, 0, Chips.WARN_FULL)
	model.note_room()
	model.push_reward(500, 100, 100, _item("item_3"), 0, 0)
	assert_eq(model.view(501)["card"]["line"], "Found")


## A held loss whose card was shown after all (for example on the next run) is named, not owed.
func test_a_loss_named_on_a_card_is_not_named_again_on_release() -> void:
	var model := Chips.new()
	model.push_reward(0, 100, 100, _item("item_1", "wand"), 0, 0, Chips.WARN_FULL)
	model.hold_loss()
	assert_eq(model.view(1)["card"]["line"], "Pack full, lost")
	assert_false(model.release_loss(10000), "named once")


func test_chips_expire_after_the_hold_time() -> void:
	var model := Chips.new()
	model.push_reward(0, 100, 100, {}, 0, 0)
	assert_true(model.active(Chips.HOLD_MSEC))
	assert_false(model.active(Chips.HOLD_MSEC + 1))
	assert_true(model.view(Chips.HOLD_MSEC + 1).is_empty())


func test_revision_changes_on_every_push() -> void:
	var model := Chips.new()
	var before := model.revision()
	model.push_reward(0, 100, 100, {}, 0, 0)
	assert_ne(model.revision(), before)


func _strip() -> Control:
	var host := Control.new()
	host.size = Vector2(900.0, 120.0)
	add_child_autofree(host)
	var strip: Control = Strip.new()
	host.add_child(strip)
	await wait_process_frames(2)
	return strip


func test_strip_never_changes_size_or_slot_positions() -> void:
	var strip: Control = await _strip()
	var size_before := strip.size
	var minimum_before := strip.get_combined_minimum_size()
	var rects: Dictionary = {}
	for slot: String in Chips.SLOTS:
		rects[slot] = strip.slot_node(slot).get_global_rect()
	var model := Chips.new()
	var variants: Array[Dictionary] = [
		{}, {"exp": 1},
		{"exp": 123456, "gold": 99999, "cogs": 12345, "item": true, "warn": Chips.WARN_WALLET},
	]
	var now := 0
	for variant: Dictionary in variants:
		model.push_reward(now, int(variant.get("exp", 0)) * 100, 100,
			{"id": "i%d" % now, "family": "wand", "name": "Trial Wand"} if variant.has("item") else {},
			int(variant.get("gold", 0)), int(variant.get("cogs", 0)), variant.get("warn", &""))
		strip.show_chips(model.view(now), model.plain_text(), 1.0)
		await wait_process_frames(2)
		assert_eq(strip.size, size_before, "toast size is fixed")
		assert_eq(strip.get_combined_minimum_size(), minimum_before, "no content can resize the slot")
		for slot: String in Chips.SLOTS:
			assert_eq(strip.slot_node(slot).get_global_rect(), rects[slot], "slot %s does not move" % slot)
		now += 10000
	strip.show_text("A long plain message that would previously have wrapped and resized the footer and made everything jump")
	await wait_process_frames(2)
	assert_eq(strip.size, size_before)
	assert_eq(strip.get_combined_minimum_size(), minimum_before)
	assert_true(strip.text_label.clip_text, "plain text is one clipped line")


func test_strip_modes_and_plain_fallback() -> void:
	var strip: Control = await _strip()
	var model := Chips.new()
	model.push_reward(0, 200, 100, _item("item_1", "gloves"), 3, 0)
	strip.show_chips(model.view(0), model.plain_text(), 1.0)
	assert_eq(strip.mode(), &"chips")
	assert_false(strip.text_label.visible)
	assert_true(strip.slot_shown("exp"))
	assert_eq(strip.slot_text("exp"), "+2")
	assert_true(strip.slot_shown("item0"))
	assert_false(strip.slot_shown("cogs"))
	assert_eq(strip.tooltip_text, "EXP +2  ·  Found Trial Gloves  ·  Gold +3", "plain-text tooltip fallback")
	strip.show_text("Equipment updated")
	assert_eq(strip.mode(), &"text")
	assert_true(strip.text_label.visible)
	assert_eq((strip.find_child("ToastChips", false, false) as Control).modulate.a, 0.0, "plain text hides the chip row")
	strip.show_text("")
	assert_eq(strip.mode(), &"empty")
	assert_false(strip.text_label.visible)


## UIB-T1/T2: every slot is wide enough for its longest text, so the label never clips. The width
## is measured on the real label box; 8% headroom covers glyph rounding at the 720p scale.
func test_each_slot_fits_its_longest_text() -> void:
	# The project theme supplies the chip margins and fonts that decide the real label box.
	var host := Control.new()
	host.theme = load("res://assets/ui/theme/void_theme.tres") as Theme
	host.size = Vector2(900.0, 120.0)
	add_child_autofree(host)
	var strip: Control = Strip.new()
	host.add_child(strip)
	await wait_process_frames(2)
	var longest := {
		"exp": "+999.5", "gold": "+99999", "cogs": "+9999", "item0": "", "item1": "",
		"more": "+9", "warn": "Wallet max",
	}
	for warn_text: String in ["Pack full", "Not stored", "Wallet max"]:
		if warn_text.length() > String(longest["warn"]).length():
			longest["warn"] = warn_text
	var chips := {}
	for slot: String in Chips.SLOTS:
		chips[slot] = {"icon_id": "" if slot == "more" else "exp", "text": longest[slot], "tint": Color.WHITE}
	strip.show_chips(chips, "all", 5.0)
	await wait_process_frames(3)
	var slots: Dictionary = strip.get("_slots")
	for slot: String in Chips.SLOTS:
		var text: String = longest[slot]
		if text.is_empty():
			continue
		var label: Label = slots[slot]["label"]
		var font := label.get_theme_font("font")
		var needed := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label.get_theme_font_size("font_size")).x * 1.08
		assert_gte(label.size.x, needed, "slot %s label box %.1f fits %.1f" % [slot, label.size.x, needed])


## V101-D119: one notice at a time. The standing lost note waits for the short notices; a message
## or a warning card does not.
func test_the_standing_lost_note_ranks_below_a_message() -> void:
	var strip: Control = await _strip()
	await wait_process_frames(2)
	assert_eq(strip.call("notice_rank"), 0, "nothing shown")
	strip.call("set_pack_loss", "Pack full  ·  3 oldest lost", false)
	assert_eq(strip.call("notice_rank"), 2, "the standing note")
	strip.call("show_text", "Save failed")
	assert_eq(strip.call("notice_rank"), 4, "a message outranks it")
	strip.call("show_text", "")
	strip.call("set_pack_loss", "", false)
	assert_eq(strip.call("notice_rank"), 0, "gone")
