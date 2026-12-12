extends Control
## Bounded startup fixture only; it does not advance a gameplay simulation.

const DEFAULT_SMOKE_SECONDS: float = 5.0
const MAX_SMOKE_SECONDS: float = 30.0

var _smoke_seconds: float = DEFAULT_SMOKE_SECONDS

@onready var _details: Label = $Content/Stack/Details


func _ready() -> void:
	if not _parse_arguments(OS.get_cmdline_user_args()):
		get_tree().quit(2)
		return

	var environment: Dictionary = {
		"engine": Engine.get_version_info().get("string", "unknown"),
		"os": OS.get_name(),
		"display_server": DisplayServer.get_name(),
		"configured_renderer": ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		"active_rendering_method": RenderingServer.get_current_rendering_method(),
		"active_rendering_driver": RenderingServer.get_current_rendering_driver_name(),
		"adapter_name": RenderingServer.get_video_adapter_name(),
		"adapter_vendor": RenderingServer.get_video_adapter_vendor(),
		"adapter_api_version": RenderingServer.get_video_adapter_api_version(),
		"smoke_seconds": _smoke_seconds,
	}
	_details.text = "Display: %s  |  Renderer: %s\nAdapter: %s\nAutomatic exit after %.2f seconds." % [
		_reported(str(environment["display_server"])),
		_reported(str(environment["active_rendering_method"])),
		_reported(str(environment["adapter_name"])),
		_smoke_seconds,
	]

	# Start the marker and timer only after the scene has entered its first frame.
	await get_tree().process_frame
	print("F00_ENVIRONMENT " + JSON.stringify(environment))
	print("F00_SMOKE_READY")
	var started_msec: int = Time.get_ticks_msec()
	# Process while paused and ignore time scale, so this fixture remains bounded.
	await get_tree().create_timer(_smoke_seconds, true, false, true).timeout
	print("F00_SMOKE_COMPLETE elapsed_seconds=%.3f" % (
		float(Time.get_ticks_msec() - started_msec) / 1000.0
	))
	get_tree().quit(0)


func _parse_arguments(arguments: PackedStringArray) -> bool:
	var duration_seen: bool = false
	for argument: String in arguments:
		if not argument.begins_with("--smoke-seconds=") or duration_seen:
			push_error("F00_SMOKE_ARGUMENT_ERROR: expected at most one --smoke-seconds=<positive float <= 30>.")
			return false
		duration_seen = true
		var raw_value: String = argument.trim_prefix("--smoke-seconds=")
		if not raw_value.is_valid_float():
			push_error("F00_SMOKE_ARGUMENT_ERROR: smoke duration must be a finite positive number <= 30.")
			return false
		var duration: float = raw_value.to_float()
		if not is_finite(duration) or duration <= 0.0 or duration > MAX_SMOKE_SECONDS:
			push_error("F00_SMOKE_ARGUMENT_ERROR: smoke duration must be greater than 0 and at most 30 seconds.")
			return false
		_smoke_seconds = duration
	return true


func _reported(value: String) -> String:
	return value if not value.is_empty() else "unavailable (headless or unsupported)"
