extends RefCounted
## The one centred skill bar of combat (V101-D119): rage above, then equal squares for the class
## slots and the equipped weapon's active. The weapon's normal and passive tiles are not in combat
## (V101-D111; the Pack shows them). The cluster owns no state: `refresh` pushes the current family
## and one cooldown view into the same nodes.

const SkillBtn = preload("res://game/presentation/hud/skill_button.gd")
const Model = preload("res://game/presentation/hud/skill_cooldown_model.gd")
const Facts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")
const Plate = preload("res://game/presentation/hud/hud_plate.gd")

const KEY_NAME: String = "Q"
const GAP: int = 8


## The framed look of the skill bar and the utility row: the HUD plate, without its bleed, so the
## layout rectangle is the visible box.
static func chrome_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Plate.FILL
	box.border_color = Plate.EDGE
	box.set_border_width_all(1)
	box.set_corner_radius_all(10)
	box.content_margin_left = 8.0
	box.content_margin_right = 8.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 6.0
	return box


static func build(parent: Control, family: StringName, pressed: Callable) -> Dictionary:
	var root := PanelContainer.new()
	root.name = "SkillCluster"
	root.add_theme_stylebox_override("panel", chrome_box())
	root.size_flags_vertical = Control.SIZE_SHRINK_END
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(root)
	var stack := VBoxContainer.new()
	stack.name = "SkillStack"
	stack.add_theme_constant_override("separation", 4)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stack)
	var row := HBoxContainer.new()
	row.name = "SkillRow"
	row.add_theme_constant_override("separation", GAP)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(row)
	var active: Button = SkillBtn.new()
	active.name = "W2WeaponActive"
	active.pressed.connect(pressed)
	row.add_child(active)
	var controls := {"root": root, "stack": stack, "row": row, "active": active}
	set_family(controls, family)
	return controls


## Puts the class slots before the weapon skill and their resource bar above the whole bar.
static func dock_strip(controls: Dictionary, strip: Control) -> void:
	var row: HBoxContainer = controls["row"]
	row.add_child(strip)
	row.move_child(strip, 0)
	var resource: Control = strip.get("resource_row")
	resource.reparent(controls["stack"])
	(controls["stack"] as VBoxContainer).move_child(resource, 0)


## Re-skins the button when the equipped family changes; cheap and idempotent.
static func set_family(controls: Dictionary, family: StringName, mastery_level: int = 0) -> void:
	(controls["active"] as Button).call("set_family", family)
	controls["family"] = family
	controls["mastery_level"] = mastery_level


static func active_tooltip(family: StringName, view: Dictionary, mastery_level: int = 0) -> String:
	var active: Dictionary = Facts.for_family(family, mastery_level)["active"]
	# The key stays on the first line, so the evolution line keeps its own translation.
	var lines := String(active["tip"]).split("\n")
	lines[0] = "%s  [%s]" % [lines[0], KEY_NAME]
	var tip := "\n".join(lines)
	match int(view.get("state", Model.State.UNAVAILABLE)):
		Model.State.COOLDOWN:
			return "%s\nReady in %ss" % [tip, view.get("seconds_text", "")]
		Model.State.BUSY:
			return tip + "\nWaiting for the current action"
		Model.State.UNAVAILABLE:
			return tip + "\nNot available right now"
		_:
			return tip
