extends Node
## Shows FxLayer's kick on the arena without moving it: only the drawn transform of the parent
## canvas item is offset, so its `position`, the camera fit and every hit area stay where they are.
## Put back exactly when the kick ends, is paused or turned off.

var fx: FxLayer
var _shown: Vector2 = Vector2.ZERO


func _process(_delta: float) -> void:
	var parent := get_parent() as Node2D
	if parent == null or fx == null:
		return
	var offset: Vector2 = fx.current_shake() if parent.visible else Vector2.ZERO
	if offset == Vector2.ZERO and _shown == Vector2.ZERO:
		return
	_shown = offset
	RenderingServer.canvas_item_set_transform(parent.get_canvas_item(), parent.transform.translated(offset))


func shown() -> Vector2:
	return _shown
