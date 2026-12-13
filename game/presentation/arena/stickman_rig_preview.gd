extends Node2D
## Visual QA board for the shared rig's pose set; this is not part of the game loop.

const POSES: Array[Array] = [
	["Idle", &"idle"], ["Run", &"run"], ["Attack", &"attack"], ["Dash", &"dash"], ["Cast", &"cast"],
]
const CLASSES: Array[StringName] = [&"warrior", &"mage"]
const X_CENTERS: Array[float] = [190.0, 570.0, 950.0, 1330.0, 1710.0]
const ROW_GROUND: Array[float] = [380.0, 840.0]


func _ready() -> void:
	for row: int in CLASSES.size():
		var class_id: StringName = CLASSES[row]
		for col: int in POSES.size():
			var pose: Array = POSES[col]
			var rig := StickmanRig.new()
			rig.name = "%s_%s" % [String(class_id), String(pose[1])]
			rig.position = Vector2(X_CENTERS[col], ROW_GROUND[row])
			rig.configure(ActorRef.create(row + 1, col + 1), class_id)
			rig.set_display_scale(2.0)
			rig.preview_pose(pose[1])
			add_child(rig)
			var label := Label.new()
			label.text = "%s  |  %s" % [String(class_id).capitalize(), String(pose[0])]
			label.position = Vector2(X_CENTERS[col] - 88.0, ROW_GROUND[row] + 18.0)
			label.size = Vector2(176.0, 30.0)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_color_override("font_color", Color("e8e4dc"))
			add_child(label)
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, Vector2(1920.0, 1080.0))
	draw_rect(rect, Color("1d212b"))
	draw_rect(Rect2(Vector2(20.0, ROW_GROUND[0]), Vector2(1880.0, 2.0)), Color("2c3240"))
	draw_rect(Rect2(Vector2(20.0, ROW_GROUND[1]), Vector2(1880.0, 2.0)), Color("2c3240"))
