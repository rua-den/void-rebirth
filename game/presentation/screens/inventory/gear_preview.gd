extends RefCounted
## The quoted values are read-only. The command receives the exact snapshot shown.
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")


static func open(root: Control, widgets: Widgets, title: String, quote: Dictionary,
		lines: PackedStringArray, commit: Callable, cancel: Callable) -> Control:
	var shade := ColorRect.new()
	shade.name = "GearPreview"
	shade.color = Color(0.02, 0.03, 0.05, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Chip"
	panel.custom_minimum_size.x = 490
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	panel.add_child(content)
	var heading := widgets.styled_label(title, &"HeadingLabel")
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(heading)
	var level := int(quote["level"])
	var capped := level >= int(quote["cap"])
	var step := "Max +%d" % level if capped else "+%d → +%d   ·   Max +%d" % [level, level + 1, quote["cap"]]
	content.add_child(widgets.styled_label(step, &"BodyLabel"))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 108
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.name = "GearStatsScroll"
	scroll.focus_mode = Control.FOCUS_ALL
	scroll.get_v_scroll_bar().focus_mode = Control.FOCUS_NONE
	var stats := widgets.styled_label("\n".join(lines), &"BodyLabel")
	stats.name = "GearContributions"
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(stats)
	content.add_child(scroll)
	if not capped:
		for key: String in ["gold", "cogs"]:
			var cost := int(quote[key])
			var wallet := int(quote["wallet_" + key])
			var row := HBoxContainer.new()
			var icon := TextureRect.new()
			icon.texture = Widgets.icon("currency_" + key)
			icon.custom_minimum_size = Vector2(26, 26)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(icon)
			var balance := "%d left" % (wallet - cost) if wallet >= cost else "%d short" % (cost - wallet)
			var label := widgets.styled_label("%d %s   ·   %d owned   ·   %s" % [cost, key, wallet, balance], &"BodyLabel")
			label.name = "GearCost_" + key
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
			content.add_child(row)
	var reason := String(quote["reason"])
	if not reason.is_empty() and not capped:
		var warning := widgets.styled_label(reason, &"BodyLabel")
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		warning.add_theme_color_override("font_color", VoidTokens.DANGER)
		content.add_child(warning)
	var buttons := HBoxContainer.new()
	content.add_child(buttons)
	var back := widgets._button("CANCEL", cancel)
	back.name = "CancelEnhance"
	buttons.add_child(back)
	var confirm := widgets._button("ENHANCE +%d" % (level + 1) if not capped else "MAX", commit)
	confirm.name = "ConfirmEnhance"
	Widgets.set_disabled(confirm, capped or not reason.is_empty())
	buttons.add_child(confirm)
	for button: Button in [back, confirm]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(shade)
	return shade
