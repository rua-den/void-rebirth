extends RefCounted
## Diagnostic event log. One JSON object per line, prefixed [PLAYTEST][TRACE], written through
## stdout so F5 (--log-file) and exported builds (user://logs/godot.log) capture the same text.
## It has no authority over gameplay, UI or saves, and must never be read back by game code.

const HITCH_MS: float = 50.0
const SUMMARY_SECONDS: float = 5.0

var _frame_max_ms: float = 0.0
var _frame_count: int = 0
var _since_summary: float = 0.0
var _hitches: int = 0


## Rows are queued and written with ONE print per frame (a stdout write costs ~2 ms each on
## Windows consoles, which dominated the per-kill presentation cost). Row content and order are
## unchanged; `t_ms`/`frame` are stamped when the row is queued.
const FLUSH_ROWS: int = 64

static var _pending: PackedStringArray = PackedStringArray()
static var _prints: int = 0


static func event(kind: String, data: Dictionary = {}) -> void:
	var row: Dictionary = {"t_ms": Time.get_ticks_msec(), "frame": Engine.get_process_frames(), "kind": kind}
	row.merge(data)
	_pending.append("[PLAYTEST][TRACE] " + JSON.stringify(row))
	if _pending.size() >= FLUSH_ROWS:
		flush()
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		flush()
		return
	if not tree.process_frame.is_connected(flush):
		tree.process_frame.connect(flush, CONNECT_ONE_SHOT)


## Writes every queued row in one print. Safe to call at any time (scene exit, quit).
static func flush() -> void:
	if _pending.is_empty():
		return
	var text := "\n".join(_pending)
	_pending.clear()
	_prints += 1
	print(text)


static func queued_rows() -> int:
	return _pending.size()


static func print_calls() -> int:
	return _prints


## Only non-text control keys are logged (never letters, digits or punctuation).
static func is_loggable_key(keycode: Key) -> bool:
	if keycode >= KEY_F1 and keycode <= KEY_F12:
		return true
	return keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_TAB, KEY_SPACE, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_Q]


static func session_data(extra: Dictionary = {}) -> Dictionary:
	var data: Dictionary = {
		"engine": Engine.get_version_info().get("string", ""),
		"os": OS.get_name(), "os_version": OS.get_version(),
		"gpu": RenderingServer.get_video_adapter_name(), "renderer": String(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")),
		"window": DisplayServer.window_get_size(), "screen": DisplayServer.screen_get_size(),
		"vsync": DisplayServer.window_get_vsync_mode(), "editor": OS.has_feature("editor"),
		"exported": OS.has_feature("template"),
		# Constant user:// forms only: globalized paths and cmdline args can carry the OS account name.
		"user_dir": "user://", "log_file": "user://logs/godot.log",
	}
	data.merge(extra)
	return data


static func session_header(extra: Dictionary = {}) -> void:
	event("session", session_data(extra))


## Call once per rendered frame. Logs every frame over HITCH_MS and a periodic summary.
func frame(delta: float, context: Dictionary) -> void:
	var ms := delta * 1000.0
	_frame_count += 1
	_since_summary += delta
	_frame_max_ms = maxf(_frame_max_ms, ms)
	if ms >= HITCH_MS:
		_hitches += 1
		var hitch := _runtime_counters()
		hitch.merge(context)
		hitch["frame_ms"] = snappedf(ms, 0.1)
		event("hitch", hitch)
	if _since_summary >= SUMMARY_SECONDS:
		var summary := _runtime_counters()
		summary.merge(context)
		summary["avg_fps"] = snappedf(float(_frame_count) / _since_summary, 0.1)
		summary["max_frame_ms"] = snappedf(_frame_max_ms, 0.1)
		summary["hitches"] = _hitches
		event("summary", summary)
		_frame_count = 0
		_since_summary = 0.0
		_frame_max_ms = 0.0
		_hitches = 0


static func _runtime_counters() -> Dictionary:
	return {
		"fps": Engine.get_frames_per_second(),
		"draw_calls": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
		"objects": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"mem_mb": snappedf(float(OS.get_static_memory_usage()) / 1048576.0, 0.1),
	}
