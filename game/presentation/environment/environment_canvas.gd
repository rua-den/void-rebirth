class_name EnvironmentCanvas
extends Node2D
## A layer that draws through an injected Callable(CanvasItem), keeping drawing code out of the node.

var painter: Callable = Callable()


func _draw() -> void:
	if painter.is_valid():
		painter.call(self)
