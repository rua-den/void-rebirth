extends Node2D
## DEMO1 playable debug scene. Keys: 1 Warrior, 2 Mage (restart), R retry, Space pause,
## F speed x1/x2/x4, Esc quit. Logic lives in FirstCombatRun; this node only draws and routes input.
## User arg `--demo-quit-after=N` quits after N frames (rendered smoke) and prints DEMO1_SMOKE.

const VIEW_SCALE: float = 0.78
const SPEEDS: Array[int] = [1, 2, 4]

var run := FirstCombatRun.new()
var _view := ArenaView.new()
var _label := Label.new()
var _speed_index: int = 0
var _frames: int = 0
var _quit_after: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--demo-quit-after="):
			_quit_after = int(arg.get_slice("=", 1))
	_view.arena = run.session.arena().duplicate_definition()
	_view.position = Vector2(480.0, 280.0)
	_view.scale = Vector2(VIEW_SCALE, VIEW_SCALE)
	add_child(_view)
	add_child(run.session.clock())
	var layer := CanvasLayer.new()
	_label.position = Vector2(8.0, 4.0)
	layer.add_child(_label)
	add_child(layer)
	run.session.stepped.connect(_on_stepped)
	_begin(FirstCombatRun.CLASS_WARRIOR)


func _begin(class_id: StringName) -> void:
	run.begin(class_id)
	run.session.clock().set_manual_pause(false)
	run.session.clock().set_time_scale(SPEEDS[_speed_index])
	_refresh()


func _retry() -> void:
	run.retry()
	run.session.clock().set_manual_pause(false)
	run.session.clock().set_time_scale(SPEEDS[_speed_index])
	_refresh()


func _refresh() -> void:
	_view.render(run.session.snapshot())
	_view.set_boss_enraged(run.director.last_enrage_message)
	_label.text = run.overlay_text(SPEEDS[_speed_index], run.session.clock().is_paused())


func _on_stepped(result: StepResult) -> void:
	_refresh()
	if result == null:
		return
	for event: SimEvent in result.events:
		if event.type == SimEvent.ATTACK_HIT and _view.has_method("play_combat_action"):
			_view.call("play_combat_action", event.actor.duplicate_ref())


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_begin(FirstCombatRun.CLASS_WARRIOR)
		KEY_2:
			_begin(FirstCombatRun.CLASS_MAGE)
		KEY_R:
			_retry()
		KEY_SPACE:
			var clock: SimulationClockAdapter = run.session.clock()
			clock.set_manual_pause(not clock.is_paused())
			_refresh()
		KEY_F:
			_speed_index = (_speed_index + 1) % SPEEDS.size()
			run.session.clock().set_time_scale(SPEEDS[_speed_index])
			_refresh()
		KEY_ESCAPE:
			get_tree().quit()


func _process(_delta: float) -> void:
	_frames += 1
	_refresh()  # after the clock's steps, so DEAD/kills are never one step late
	if _quit_after > 0 and _frames >= _quit_after:
		get_tree().quit()


func _exit_tree() -> void:
	print("DEMO1_SMOKE class=%s frames=%d tick=%d kills=%d dead=%s max_dist=%.1f wave=%d" % [
		run.class_id, _frames, run.session.snapshot().tick, run.kills, run.dead, run.max_player_distance, run.director.run.wave
	])
	run.stop()
