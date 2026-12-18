extends SceneTree
## Historical-only replay. The old literal product lane is retired on W2.
## For that historical positive check, use the frozen commit below unchanged.


func _initialize() -> void:
	push_error("The retired --w2-playtest replay is not a current product test. "
		+ "Replay at 45ceac24eb0f52824f28c028fc5f343b936c0f39; start the current product without a mode flag.")
	quit(2)
