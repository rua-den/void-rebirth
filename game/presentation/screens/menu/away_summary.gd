extends CanvasLayer
## Acknowledgement only. The balance has already been checkpointed.
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Offline = preload("res://game/application/composition/v101_offline.gd")


static func progress(measured: Dictionary) -> String:
	if measured.area == "":
		return "%d of 5 Farm cycles measured" % measured.count
	return "Away rewards · " + AreaCatalog.shared().find(StringName(measured.area)).display_name


func setup(report: Dictionary, widgets: Widgets, done: Callable, retry := false) -> void:
	layer = 105
	var shade := ColorRect.new()
	shade.color = Color("040812ed")
	shade.theme = load("res://assets/ui/theme/void_theme.tres")
	shade.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := widgets._panel()
	panel.custom_minimum_size.x = 610
	center.add_child(panel)
	widgets.section_header(panel, "WHILE YOU WERE AWAY")
	if report.has("warning"):
		var warning := widgets.styled_label(report.warning, &"BodyLabel")
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		panel.add_child(warning)
	else:
		var area := AreaCatalog.shared().find(StringName(report.area))
		var heading := widgets.styled_label(area.display_name, &"HeadingLabel")
		heading.add_theme_color_override("font_color", VoidTokens.GOLD_BRIGHT)
		panel.add_child(heading)
		panel.add_child(widgets.styled_label("%d min credited · 50%% of best Farm rate · %d h cap" % [
			int(report.seconds / 60.0), int(Offline.CAP_SECONDS / 3600.0)], &"MutedLabel"))
		for key: String in ["xp", "gold", "cogs"]:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			panel.add_child(row)
			row.add_child(widgets.icon_rect("exp" if key == "xp" else "currency_" + key, 28))
			var unit := "XP" if key == "xp" else key.capitalize()
			var scale := 100 if key == "xp" else 1
			var text := "+%s %s" % [Widgets.progression_points(report[key], scale), unit]
			if report.overflow[key] > 0:
				text += "   ·   %s over cap" % Widgets.progression_points(report.overflow[key], scale)
			var value := widgets.styled_label(text, &"BodyLabel")
			value.name = "Away_" + key
			row.add_child(value)
		panel.add_child(widgets.styled_label("Levels gained · %d" % report.levels, &"BodyLabel"))
		if not report.milestones.is_empty():
			var gold := 0
			var cogs := 0
			for event: Dictionary in report.milestones:
				gold += int(event.reward.gold)
				cogs += int(event.reward.cogs)
			panel.add_child(widgets.styled_label("Milestones · +%d gold · +%d cogs" % [gold, cogs], &"BodyLabel"))
	var button := widgets._button("RETRY SAVE" if retry else "CONTINUE", func():
		if not is_queued_for_deletion():
			queue_free()
			done.call(), true)
	button.name = "RetryAway" if retry else "CloseAway"
	panel.add_child(button)
	button.grab_focus()
