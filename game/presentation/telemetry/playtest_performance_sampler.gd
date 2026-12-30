class_name PlaytestPerformanceSampler
extends RefCounted
## Bounded diagnostic observer; no authority over gameplay or UI lifecycle.
## Preserve the existing PERF/PERF_WORK log format for the Windows QA pipeline.

# Bounded, low-rate diagnostic summaries; frame intervals are CPU/wall
# observations, not GPU timings. F5 and exported builds use the same logger.
const _PERF_WINDOW_US: int = 10000000
const _PERF_MAX_SAMPLES: int = 20000
var _perf_samples := PackedFloat32Array()
var _perf_last_us: int = 0
var _perf_start_us: int = 0
var _perf_scope: String = ""
var _perf_visual_mode := "normal"
var _perf_window_size: Vector2i = Vector2i.ZERO
var _perf_viewport_size: Vector2 = Vector2.ZERO
var _perf_steps: int = 0
var _perf_step_us_total: int = 0
var _perf_step_us_max: int = 0
var _perf_draw_calls_total: int = 0
var _perf_draw_calls_peak: int = 0
var _perf_ui_rebuilds: int = 0



func sample(model: Dictionary, running: bool, speed: int, clock: SimulationClockAdapter, view: ArenaView, viewport_size: Vector2, visual_mode: String = "normal") -> void:
	var now: int = Time.get_ticks_usec()
	var scope: String = "%s:%d:%s:g%d:a%d" % [String(model.get("selected_character_id", "")), speed, String(model.get("run_mode", "")), int(model.get("generation", 0)), int(model.get("attempt_id", 0))]
	var window_size: Vector2i = DisplayServer.window_get_size()
	if not running or scope != _perf_scope or visual_mode != _perf_visual_mode or window_size != _perf_window_size or viewport_size != _perf_viewport_size:
		# Never label a mixed-size interval as a native 1080p benchmark.
		flush(model, view)
		_perf_scope = scope if running else ""
		_perf_visual_mode = visual_mode
		_perf_window_size = window_size
		_perf_viewport_size = viewport_size
		_perf_start_us = now if running else 0
		_perf_last_us = now if running else 0
		return
	if _perf_last_us > 0 and _perf_samples.size() < _PERF_MAX_SAMPLES:
		_perf_samples.append(float(now - _perf_last_us) / 1000.0)
		# The clock is a child processed after this root: these are the
		# previous frame's measured step pipeline and render-monitor values.
		_perf_steps += clock.last_frame_steps()
		_perf_step_us_total += clock.last_frame_work_us()
		_perf_step_us_max = maxi(_perf_step_us_max, clock.last_frame_work_us())
		var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_perf_draw_calls_total += draw_calls
		_perf_draw_calls_peak = maxi(_perf_draw_calls_peak, draw_calls)
	_perf_last_us = now
	if now - _perf_start_us >= _PERF_WINDOW_US or _perf_samples.size() >= _PERF_MAX_SAMPLES:
		flush(model, view)
		_perf_start_us = now


func _reset_perf_window() -> void:
	_perf_samples.clear()
	_perf_steps = 0
	_perf_step_us_total = 0
	_perf_step_us_max = 0
	_perf_draw_calls_total = 0
	_perf_draw_calls_peak = 0
	_perf_ui_rebuilds = 0


func flush(model: Dictionary, view: ArenaView) -> void:
	if _perf_samples.size() < 2:
		_reset_perf_window()
		return
	var elapsed_ms: float = 0.0
	var hitches: int = 0
	for ms: float in _perf_samples:
		elapsed_ms += ms
		if ms > 33.333:
			hitches += 1
	_perf_samples.sort()
	var n: int = _perf_samples.size()
	var p95: float = _perf_samples[clampi(ceili(0.95 * n) - 1, 0, n - 1)]
	var p99: float = _perf_samples[clampi(ceili(0.99 * n) - 1, 0, n - 1)]
	var window_size: Vector2i = _perf_window_size
	print("[PERF] scope=%s window=%dx%d viewport=%s end_wave=%d end_tick=%d frames=%d seconds=%.2f mean_fps=%.2f p95_ms=%.2f p99_ms=%.2f max_ms=%.2f hitches_over_33ms=%d draw_calls=%d nodes=%d enemies=%d dying=%d fx=%d contact_queue=%d contact_fallbacks=%d visual_mode=%s" % [
		_perf_scope, window_size.x, window_size.y, str(_perf_viewport_size), int(model.get("wave", 0)), int(model.get("tick", 0)), n, elapsed_ms / 1000.0, 1000.0 * n / maxf(0.001, elapsed_ms),
		p95, p99, _perf_samples[n - 1], hitches, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), view.enemy_layer().live_count(),
		view.enemy_layer().dying_count(), view.fx_layer().live_count(), view.live_contact_count(), view.live_contact_fallbacks(), _perf_visual_mode
	])
	print("[PERF_WORK] scope=%s frames=%d step_pipeline_mean_ms=%.3f step_pipeline_peak_ms=%.3f steps=%d steps_per_sec=%.2f draw_calls_mean=%.1f draw_calls_peak=%d ui_rebuilds=%d cache_active=%s cache_revision=%d direct_environment_ops_est=%d texture_mem_monitor_bytes=%d visual_mode=%s" % [
		_perf_scope, n, float(_perf_step_us_total) / n / 1000.0, float(_perf_step_us_max) / 1000.0, _perf_steps,
		1000.0 * _perf_steps / maxf(0.001, elapsed_ms), float(_perf_draw_calls_total) / n, _perf_draw_calls_peak, _perf_ui_rebuilds,
		str(view.static_environment_cache_active()), view.static_environment_cache_revision(), view.environment_draw_op_estimate(),
		int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)), _perf_visual_mode
	])
	_reset_perf_window()



func note_ui_rebuild() -> void:
	_perf_ui_rebuilds += 1


## Flush first, then start a new mode window without borrowing the previous
## frame interval or visual rebuild counts.
func reset_mode() -> void:
	_reset_perf_window()
	_perf_scope = ""
	_perf_last_us = 0
	_perf_start_us = 0
