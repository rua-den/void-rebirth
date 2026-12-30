extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
## Real-clock measurement leg. Run one fresh process per A/B/B/A leg at each
## speed. The actual production clock is the only step driver, including during
## measurement. Never use headless, fixed FPS, modified step budgets, or test
## stepping here. This is software-renderer evidence, not a hardware/power test.
const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const SEED := 20261230

class MeasurementMain extends "res://game/presentation/mvp/mvp_main.gd":
	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray()
	func _launch_engine_args() -> PackedStringArray:
		return PackedStringArray()

var _main: Control

func after_each() -> void:
	await _close_measurement()
	super.after_each()


func _close_measurement() -> void:
	if is_instance_valid(_main):
		var game: MvpGame = _main.get("_game")
		if game != null and game._v101 != null:
			game._v101.bound_store().wait_async()
		_main.set("_quit_checkpointed",true)
		_main.free()
		_main = null
	await wait_process_frames(2)


func _open_measurement() -> MvpGame:
	_main = MAIN.instantiate() as Control
	_main.set_script(MeasurementMain)
	_main.set("audio_prefs_path","user://idle-measurement-audio.json")
	# Actual root native framebuffer (no second SubViewport or offscreen copy).
	get_tree().root.add_child(_main)
	await wait_process_frames(3)
	var game: MvpGame = _main.get("_game")
	assert_true(_main.get("_product_composed_runtime"))
	assert_true(game._v101.is_ready())
	assert_true(game.clock().is_processing())
	return game


func _button(name: String) -> Button:
	for node: Node in _main.find_children(name,"Button",true,false):
		if not node.is_queued_for_deletion() and node.is_visible_in_tree():
			return node as Button
	return null


func _button_now(name: String) -> bool:
	var control := _button(name)
	assert_not_null(control,name)
	if control == null or control.disabled:
		assert_true(false,"Unusable product control "+name)
		return false
	# Semantic activation here avoids host-window pointer scheduling as a source
	# of differing measured start ticks. The capture harness separately tests pointer.
	control.pressed.emit()
	return true


func _prepare_farm() -> MvpGame:
	var game := await _open_measurement()
	assert_true(game.equip(&"item_1",game._v101.revision()).accepted)
	var candidate := game._v101.snapshot()
	var row: Dictionary = candidate.characters[String(game._v101.selected_id())]
	_area_01_cleared(row)
	row.level = 30
	row.run_seed = SEED
	row.earned_attribute_points = AttributeAllocation.earned_for(30,AttributeAllocation.BASE)
	row.unspent_attribute_points = row.earned_attribute_points
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	await _close_measurement()
	game = await _open_measurement()
	assert_true(game.select_area(&"area_01").accepted)
	await wait_process_frames(4)
	assert_true(_button_now("StartRun"))
	assert_eq(game.app_state,MvpGame.AppState.RUNNING)
	# Same real product pause before yielding: no step can slip into warming.
	assert_true(game.set_paused(true).accepted)
	assert_eq(game.session.host().tick(),0)
	assert_true(game.director.run.farm)
	return game


func _scope(game: MvpGame) -> Dictionary:
	var facts := game.get_simulation_dashboard_model()
	return {"character_id": facts.selected_character_id,"generation": facts.generation,
		"attempt_id":facts.attempt_id,"area_id":facts.area_id,"wave":facts.wave,
		"run_mode":facts.run_mode,"tick":facts.tick,"speed":facts.time_scale}


func _process_counters() -> Dictionary:
	# Linux counters are optional, measured not estimates. No assumed USER_HZ;
	# the orchestrator may convert ticks using the actual machine's getconf CLK_TCK.
	var result := {"cpu_user_ticks":-1,"cpu_system_ticks":-1,"rss_kib":-1}
	var cpu := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if cpu != null:
		var stat := cpu.get_line()
		cpu.close()
		var close := stat.rfind(")")
		if close >= 0:
			var fields := stat.substr(close+1).strip_edges().split(" ",false)
			if fields.size() > 12 and fields[11].is_valid_int() and fields[12].is_valid_int():
				result.cpu_user_ticks = int(fields[11])
				result.cpu_system_ticks = int(fields[12])
	var memory := FileAccess.open("/proc/self/status",FileAccess.READ)
	if memory != null:
		for ignored: int in 128:
			var line := memory.get_line()
			if line.begins_with("VmRSS:"):
				var numeric := line.replace("VmRSS:","").strip_edges().split(" ",false)
				if numeric.size() > 0 and numeric[0].is_valid_int():
					result.rss_kib = int(numeric[0])
				break
			if memory.eof_reached():
				break
		memory.close()
	return result


func _percentile(sorted: Array[float], p: float) -> float:
	if sorted.is_empty():
		return 0.0
	return sorted[clampi(ceili(p*sorted.size())-1,0,sorted.size()-1)]


func test_real_clock_dashboard_measurement_leg() -> void:
	if not _guard():
		return
	var mode := OS.get_environment("VOID_IDLE_MEASURE_MODE")
	var leg := OS.get_environment("VOID_IDLE_MEASURE_LEG")
	var speed := int(OS.get_environment("VOID_IDLE_MEASURE_SPEED"))
	var requested := int(OS.get_environment("VOID_IDLE_MEASURE_TICKS"))
	var out := OS.get_environment("VOID_IDLE_MEASURE_OUTPUT")
	var logic_only := OS.get_environment("VOID_IDLE_MEASURE_LOGIC_ONLY") == "1"
	var valid := mode in ["normal","simulation"] and leg in ["A1","B1","B2","A2"] and speed in [1,4] \
		and requested >= 120 and requested <= 3600 and out.is_absolute_path() and not FileAccess.file_exists(out)
	assert_true(valid,"Explicit one-leg output/mode/speed and bounded actual tick target.")
	if not logic_only:
		assert_ne(DisplayServer.get_name(),"headless")
		assert_eq(DisplayServer.window_get_size(),Vector2i(1920,1080))
	for arg: String in OS.get_cmdline_args():
		assert_false(arg.begins_with("--fixed-fps"),"Measurement requires real engine frame delta.")
		if arg.begins_with("--fixed-fps"):
			return
	if not valid or (DisplayServer.get_name() == "headless" and not logic_only):
		return
	var game := await _prepare_farm()
	var prefs: AudioPrefs = _main.get("_display_prefs")
	assert_true(prefs.enemy_clarity)
	assert_false(prefs.enemy_motion)
	assert_false(prefs.reduced_effects)
	var build := game._v101.snapshot()
	var build_hash := JSON.stringify({"characters":build.characters,"item_instances":build.item_instances}).sha256_text()
	assert_true(game.set_time_scale(speed).accepted)
	if logic_only:
		if mode == "simulation":
			assert_true(_button_now("EnterSimulation"))
		await wait_process_frames(4)
		assert_eq(bool(_main.get("_simulation_active")),mode=="simulation")
		assert_eq(game.session.host().tick(),0)
		assert_true(game.clock().is_paused())
		assert_eq(game.clock().time_scale(),speed)
		print("IDLE_MEAS_LOGIC_ONLY ",JSON.stringify({"mode":mode,"leg":leg,"scope":_scope(game),
			"build_hash":build_hash,"measurement":"NOT_RUN"}))
		assert_false(FileAccess.file_exists(out))
		return
	# Warm the actual same rendered Normal scene for 2 real seconds while legally
	# paused at tick0, then warm the selected mode for a second 2s plus 4 post-draw frames.
	var warm_start := Time.get_ticks_usec()
	while Time.get_ticks_usec()-warm_start < 2000000:
		await RenderingServer.frame_post_draw
	assert_eq(game.session.host().tick(),0)
	if mode == "simulation":
		assert_true(_button_now("EnterSimulation"))
	warm_start = Time.get_ticks_usec()
	while Time.get_ticks_usec()-warm_start < 2000000:
		await RenderingServer.frame_post_draw
	for ignored: int in 4:
		await RenderingServer.frame_post_draw
	assert_eq(bool(_main.get("_simulation_active")),mode=="simulation")
	assert_eq(game.session.host().tick(),0)
	var initial := _scope(game)
	var clock := game.clock()
	var arena: ArenaView = _main.get("_arena_view")
	var baseline_flags := {"enemy_clarity":prefs.enemy_clarity,"enemy_motion":prefs.enemy_motion,
		"reduced_effects":prefs.reduced_effects,"show_floor_items":prefs.floor_items,
		"clock_budget_us":clock.get("_frame_step_budget_us"),
		"static_environment_cache":arena.static_environment_cache_active(),
		"max_fps":Engine.max_fps,"vsync":int(DisplayServer.window_get_vsync_mode()),
		"renderer":RenderingServer.get_video_adapter_name(),"renderer_vendor":RenderingServer.get_video_adapter_vendor(),
		"language":TranslationServer.get_locale()}
	# One matched boundary, no manual stepping. No full per-frame model read.
	assert_true(game.set_paused(false).accepted)
	var cpu_start := _process_counters()
	var begin := Time.get_ticks_usec()
	var prev := begin
	var frames: Array[float] = []
	var raw_steps: Array[int] = []
	var raw_deferred: Array[int] = []
	var raw_work_us: Array[int] = []
	var raw_draws: Array[int] = []
	var ticks_start: int = game.session.host().tick()
	var reason := "target"
	while game.session.host().tick()-ticks_start < requested:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frames.append(float(now-prev)/1000.0)
		prev = now
		raw_steps.append(clock.last_frame_steps())
		raw_deferred.append(clock.last_frame_deferred_steps())
		raw_work_us.append(clock.last_frame_work_us())
		raw_draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		if game.app_state != MvpGame.AppState.RUNNING or game.session.attempt_id() != initial.attempt_id \
				or game.session.generation() != initial.generation or clock.is_paused() \
				or clock.time_scale() != speed or bool(_main.get("_simulation_active")) != (mode=="simulation"):
			reason = "scope changed"
			break
		if now-begin > 90000000 or frames.size() >= 20000:
			reason = "bounded wall/sample limit"
			break
	var finish_us := Time.get_ticks_usec()
	var end_tick: int = game.session.host().tick()
	var cpu_end := _process_counters()
	var final_scope := _scope(game)
	# Pause only AFTER the measured segment. PERF logger flushes same actual
	# production mode before the process exits; our independent per-frame series
	# is the authoritative leg window, not a blend of warmup/start/menu frames.
	if game.app_state == MvpGame.AppState.RUNNING:
		game.set_paused(true)
	_main.call("_flush_performance")
	var delivered := end_tick-ticks_start
	var clock_sum := 0
	var deferred_sum := 0
	var work_sum := 0
	var draws_sum := 0
	var hitches := 0
	for i: int in frames.size():
		clock_sum += raw_steps[i]
		deferred_sum += raw_deferred[i]
		work_sum += raw_work_us[i]
		draws_sum += raw_draws[i]
		if frames[i] > 33.333:
			hitches += 1
	var sorted: Array[float] = frames.duplicate()
	sorted.sort()
	var wall := float(finish_us-begin)/1000000.0
	var result := {"leg":leg,"mode":mode,"speed":speed,"seed":SEED,"complete":reason=="target" and delivered>=requested,
		"reason":reason,"target_ticks":requested,"actual_start_tick":ticks_start,"actual_end_tick":end_tick,
		"start_scope":initial,"end_scope":final_scope,"build_hash":build_hash,"flags":baseline_flags,
		"wall_seconds":wall,"frames":frames.size(),"delivered_ticks":delivered,"clock_steps_sum":clock_sum,
		"deferred_steps_sum":deferred_sum,"step_pipeline_us_sum":work_sum,
		"step_pipeline_us_per_delivered_tick":float(work_sum)/maxi(1,delivered),
		"ticks_per_wall_second":float(delivered)/maxf(wall,0.000001),
		"frame_p95_ms":_percentile(sorted,0.95),"frame_p99_ms":_percentile(sorted,0.99),
		"hitches_over_33ms":hitches,"mean_draw_calls":float(draws_sum)/maxi(1,frames.size()),
		"process_start":cpu_start,"process_end":cpu_end,"raw_frame_ms":frames,
		"raw_clock_steps":raw_steps,"raw_deferred_steps":raw_deferred,"raw_pipeline_us":raw_work_us,
		"raw_draw_calls":raw_draws,"hardware_qualification":"NOT_RUN",
		"window":[DisplayServer.window_get_size().x,DisplayServer.window_get_size().y]}
	var stream := FileAccess.open(out,FileAccess.WRITE)
	assert_not_null(stream)
	if stream != null:
		stream.store_string(JSON.stringify(result))
		stream.close()
	print("IDLE_MEASURE ",JSON.stringify({"leg":leg,"complete":result.complete,"reason":reason,
		"delivered_ticks":delivered,"clock_steps_sum":clock_sum,"wall_seconds":wall,"sha256":FileAccess.get_sha256(out)}))
	assert_true(result.complete,reason)
	assert_eq(delivered,clock_sum,"Same measured frame boundary and actual clock deliveries.")
	assert_gt(frames.size(),1)
	assert_eq(ticks_start,0)
