extends RefCounted
## Builds the compact skill cluster: normal tile, the large active button, passive tile. Only the
## equipped weapon's three skills appear, as icons with one short number each. The cluster owns no
## state: `refresh` pushes the current family and one cooldown view into the same nodes.

const SkillBtn = preload("res://game/presentation/hud/skill_button.gd")
const Tile = preload("res://game/presentation/hud/skill_tile.gd")
const Model = preload("res://game/presentation/hud/skill_cooldown_model.gd")
const Facts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")

const KEY_NAME: String = "Q"


static func build(parent: Control, family: StringName, pressed: Callable) -> Dictionary:
	var root := HBoxContainer.new()
	root.name = "SkillCluster"
	root.add_theme_constant_override("separation", 10)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(root)
	var normal: Control = Tile.new()
	normal.name = "SkillNormal"
	root.add_child(normal)
	var active: Button = SkillBtn.new()
	active.name = "W2WeaponActive"
	active.pressed.connect(pressed)
	root.add_child(active)
	var passive: Control = Tile.new()
	passive.name = "SkillPassive"
	root.add_child(passive)
	var controls := {"root": root, "normal": normal, "active": active, "passive": passive}
	set_family(controls, family)
	return controls


## Re-skins the three tiles when the equipped family changes; cheap and idempotent.
static func set_family(controls: Dictionary, family: StringName, mastery_level: int = 0) -> void:
	var active: Button = controls["active"]
	var facts := Facts.for_family(family, mastery_level)
	var normal: Dictionary = facts["normal"]
	var passive: Dictionary = facts["passive"]
	(controls["normal"] as Control).call("show_skill", normal["icon_id"], &"normal", normal["number"], normal["tip"])
	(controls["passive"] as Control).call("show_skill", passive["icon_id"], &"passive", passive["number"], passive["tip"])
	active.call("set_family", family)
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
