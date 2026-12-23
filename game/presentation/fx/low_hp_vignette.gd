extends TextureRect
## Red screen edge while the player is critical. One cached texture, toggled on change only:
## no per-frame work. Reduced effects shows it at once instead of fading it in; a paused game
## holds it where it is.

const Glow = preload("res://game/presentation/ui/shared/ui_glow.gd")
const FADE_SECONDS: float = 0.35

var _on: bool = false
var _tween: Tween


func _init() -> void:
	name = "LowHpVignette"
	texture = Glow.vignette(Color(VoidTokens.HP_CRITICAL, 0.34), 0.78)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func is_active() -> bool:
	return _on


func set_state(on: bool, reduced: bool, held: bool) -> void:
	if on != _on:
		_on = on
		visible = on
		if _tween != null and _tween.is_valid():
			_tween.kill()
		modulate.a = 1.0
		if on and not reduced and is_inside_tree():
			modulate.a = 0.0
			_tween = create_tween()
			_tween.tween_property(self, "modulate:a", 1.0, FADE_SECONDS)
	if _tween != null and _tween.is_valid():
		if held:
			_tween.pause()
		else:
			_tween.play()
