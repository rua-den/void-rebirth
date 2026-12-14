class_name DesktopInputAdapter
extends RefCounted
## Device mapping only. UI/application decides what Cancel means in context.
## A future touch/back or gamepad adapter can dispatch the same semantic action.

static func is_cancel_pressed(event: InputEvent) -> bool:
	if not event is InputEventKey:
		return false
	var key := event as InputEventKey
	return key.pressed and not key.echo and key.keycode == KEY_ESCAPE
