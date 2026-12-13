extends Node2D
## V05 preview harness. Pass user args after `--`:
##   mode=empty|actors|enraged|low|hosted   (default empty)
##   scale=1.15                             arena fit scale (shell uses roughly 1.0-1.3)
## Example: Godot --path . res://game/presentation/environment/preview/environment_preview.tscn
##   --resolution 1920x1080 --write-movie <abs>/p.png --quit-after 12 -- mode=actors scale=1.0
## `actors` draws coloured markers at every spawn edge to prove they stay visible; `hosted`
## mounts the real ArenaView (which hosts ArenaFloorArt) to check ordering behind actors.

const HALF := Vector2(600.0, 330.0)

var _mode: String = "empty"
var _fit: float = 1.15
var _stage: Node2D
var _env: ArenaEnvironment
var _markers: Node2D


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("mode="):
			_mode = arg.substr(5)
		elif arg.begins_with("scale="):
			_fit = arg.substr(6).to_float()
	RenderingServer.set_default_clear_color(VoidTokens.STONE_DEEP)
	_stage = Node2D.new()
	_stage.position = get_viewport_rect().size * 0.5
	_stage.scale = Vector2(_fit, _fit)
	add_child(_stage)
	if _mode == "hosted":
		var view := ArenaView.new()
		_stage.add_child(view)
	else:
		_env = ArenaEnvironment.new()
		_stage.add_child(_env)
		_env.set_bounds(Rect2(-HALF, HALF * 2.0))
		if _mode == "low":
			_env.set_quality(ArenaEnvironment.Quality.LOW)
		if _mode == "enraged":
			_env.set_boss_enraged(true)
			_env.advance_presentation(2.0)
	if _mode != "empty":
		_markers = Node2D.new()
		_markers.draw.connect(_draw_markers)
		_stage.add_child(_markers)


func _draw_markers() -> void:
	var enemies: Array[Vector2] = []
	for t: float in [0.05, 0.3, 0.55, 0.8, 0.98]:
		enemies.append(Vector2(lerpf(-HALF.x, HALF.x, t), -HALF.y))
		enemies.append(Vector2(lerpf(-HALF.x, HALF.x, 1.0 - t), HALF.y))
		enemies.append(Vector2(-HALF.x, lerpf(-HALF.y, HALF.y, t)))
		enemies.append(Vector2(HALF.x, lerpf(-HALF.y, HALF.y, 1.0 - t)))
	for foot: Vector2 in enemies:
		_marker(foot, 70.0, VoidTokens.ENEMY_BODY, VoidTokens.ENEMY_EYE)
	_marker(Vector2.ZERO, 100.0, VoidTokens.GOLD, VoidTokens.INK)
	_marker(Vector2(-260.0, 80.0), 100.0, VoidTokens.MAGE_ACCENT, VoidTokens.MAGE_GLOW)


func _marker(foot: Vector2, height: float, body: Color, accent: Color) -> void:
	_markers.draw_set_transform(foot, 0.0, Vector2(1.0, 0.27))
	_markers.draw_circle(Vector2.ZERO, 19.0, Color(0.02, 0.02, 0.045, 0.56))
	_markers.draw_set_transform(Vector2.ZERO)
	_markers.draw_rect(Rect2(foot + Vector2(-14.0, -height), Vector2(28.0, height)), Color(VoidTokens.OUTLINE))
	_markers.draw_rect(Rect2(foot + Vector2(-11.0, -height + 3.0), Vector2(22.0, height - 6.0)), body)
	_markers.draw_circle(foot + Vector2(0.0, -height + 14.0), 5.0, accent)
	_markers.draw_rect(Rect2(foot + Vector2(-16.0, -height - 8.0), Vector2(32.0, 3.0)), Color(0.0, 0.0, 0.0, 0.7))
	_markers.draw_rect(Rect2(foot + Vector2(-16.0, -height - 8.0), Vector2(22.0, 3.0)), Color("ff5a4f"))
