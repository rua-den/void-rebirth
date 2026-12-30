extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
## Evidence only. A real production scene is rendered at the requested pixel
## dimensions; deterministic *manual* ticks stage the wanted live state. This is
## not the real-clock measurement harness and never claims hardware performance.
const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const LANG := preload("res://game/presentation/ui/shared/vietnamese.gd")
const SEED := 20261230

class ProofMain extends "res://game/presentation/mvp/mvp_main.gd":
	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray()
	func _launch_engine_args() -> PackedStringArray:
		return PackedStringArray()

var _main: Control
var _view: SubViewport
var _dims: Vector2i
var _locale: String
var _dir: String
var _route: String

func after_each() -> void:
	await _close_view()
	super.after_each()


func _close_view() -> void:
	if is_instance_valid(_main):
		var game: MvpGame = _main.get("_game")
		if game != null and game._v101 != null:
			game._v101.bound_store().wait_async()
		_main.set("_quit_checkpointed", true)
		_main.free()
		_main = null
	if is_instance_valid(_view):
		_view.free()
		_view = null
	await wait_process_frames(2)


func _mount_proof() -> MvpGame:
	_view = SubViewport.new()
	_view.size = _dims
	_view.size_2d_override = Vector2i(1920,1080)
	_view.size_2d_override_stretch = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_main = MAIN.instantiate() as Control
	_main.set_script(ProofMain)
	_main.set("audio_prefs_path", "user://idle-evidence-audio.json")
	_view.add_child(_main)
	var game: MvpGame = _main.get("_game")
	game.clock().set_process(false)
	await wait_process_frames(3)
	assert_true(_main.get("_product_composed_runtime"))
	assert_true(game._v101.is_ready())
	LANG.apply(1 if _locale == "vi" else 0)
	await wait_process_frames(3)
	return game


func _click_proof(name: String) -> bool:
	await wait_process_frames(2)
	var control: Button
	for node: Node in _main.find_children(name, "Button", true, false):
		if not node.is_queued_for_deletion() and node.is_visible_in_tree():
			control = node as Button
			break
	assert_not_null(control, name)
	if control == null:
		return false
	assert_false(control.disabled, name)
	if control.disabled:
		return false
	var center := control.get_global_rect().get_center()
	assert_true(Rect2(Vector2.ZERO,Vector2(_dims)).has_point(_view.get_stretch_transform()*center))
	var hover := InputEventMouseMotion.new()
	hover.position = center
	hover.global_position = center
	_view.push_input(hover,true)
	await wait_process_frames(1)
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = center
		event.global_position = center
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		_view.push_input(event,true)
		await wait_process_frames(2)
	return true


func _prepare(wave: int) -> MvpGame:
	var game := await _mount_proof()
	assert_true(game.equip(&"item_1",game._v101.revision()).accepted)
	var candidate := game._v101.snapshot()
	var row: Dictionary = candidate.characters[String(game._v101.selected_id())]
	_area_01_cleared(row)
	row.level = 30
	row.run_seed = SEED
	row.earned_attribute_points = AttributeAllocation.earned_for(30,AttributeAllocation.BASE)
	row.unspent_attribute_points = row.earned_attribute_points
	row.world_progress.areas.area_02.next_wave = wave
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	await _close_view()
	game = await _mount_proof()
	assert_true(game.select_area(&"area_02").accepted)
	assert_true(await _click_proof("StartRun"))
	assert_eq(game.app_state,MvpGame.AppState.RUNNING)
	assert_eq(game.get_simulation_dashboard_model().wave,wave)
	return game


func _scope(game: MvpGame) -> Dictionary:
	var model := game.get_simulation_dashboard_model()
	return {"generation": model.generation, "attempt_id":model.attempt_id, "tick":model.tick,
		"character_id": model.selected_character_id, "area_id":model.area_id, "wave":model.wave,
		"speed": model.time_scale}


## Inspect the actual rendered control's screen-space bounds, not the authored
## minimum size. Text metadata supplements the PNG's independent visual review.
func _geometry(control: Control) -> Dictionary:
	assert_not_null(control)
	if control == null:
		return {}
	var rect := control.get_global_rect()
	var transform := _view.get_stretch_transform()
	var pixel_origin := transform * rect.position
	var pixel_end := transform * rect.end
	var physical := Rect2(pixel_origin,pixel_end-pixel_origin)
	assert_true(control.is_visible_in_tree(),String(control.name)+" visible")
	assert_true(physical.size.x > 0.0 and physical.size.y > 0.0)
	assert_true(Rect2(Vector2.ZERO,Vector2(_dims)).grow(0.5).encloses(physical),
		String(control.name)+" inside physical viewport: "+str(physical))
	var raw := ""
	var translated := ""
	var source := ""
	if control is Label or control is Button:
		raw = String(control.get("text"))
		if control.has_method("get_auto_translated_text"):
			translated = String(control.call("get_auto_translated_text"))
			source = "actual control translation"
		else:
			translated = String(TranslationServer.translate(StringName(raw)))
			source = "active translation lookup from raw control caption"
	var row := {"name":String(control.name),"pixel_rect":[physical.position.x,physical.position.y,
		physical.size.x,physical.size.y],"raw_text":raw,"translated_text":translated,"translation_source":source}
	if control is Label:
		row["line_count"] = control.get_line_count()
		row["visible_line_count"] = control.get_visible_line_count()
		assert_eq(row.line_count,row.visible_line_count,String(control.name)+" visible text lines")
	return row


func _named_visible(name: String) -> Control:
	for node: Node in _main.find_children(name,"Control",true,false):
		if not node.is_queued_for_deletion() and (node as Control).is_visible_in_tree():
			return node as Control
	return null


func _capture_controls() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if not bool(_main.get("_simulation_active")):
		rows.append(_geometry(_named_visible("EnterSimulation")))
		return rows
	for name: String in ["SimulationDashboard","SimulationReturnNormal","SimulationCycleSpeed",
			"SimulationReturnToMenu","SimulationRunStatus"]:
		rows.append(_geometry(_named_visible(name)))
	for key: String in ["gross_xp","hp","sim","wall","wallet"]:
		var label := _named_visible("SimulationValue_"+key)
		rows.append(_geometry(label))
		if label != null:
			var caption := label.get_parent().get_child(0) as Label
			var row := _geometry(caption)
			row["caption_for"] = key
			rows.append(row)
	return rows


func _frame(game: MvpGame, stage: String, facts: Dictionary = {}) -> void:
	if OS.get_environment("VOID_IDLE_LOGIC_ONLY") == "1":
		print("IDLE_LOGIC_ONLY ",stage," ",JSON.stringify(_scope(game)))
		return
	assert_ne(DisplayServer.get_name(),"headless")
	if DisplayServer.get_name() == "headless":
		return
	assert_eq(DisplayServer.window_get_size(),_dims,"Genuine matching physical framebuffer dimensions")
	assert_eq(TranslationServer.get_locale(),_locale)
	await wait_process_frames(3)
	await RenderingServer.frame_post_draw
	var controls := _capture_controls()
	# Final VI/EN exact tree only. Dynamic numeric statuses are identical across
	# locale; explicitly required human-language captions must really translate.
	for control: Dictionary in controls:
		if control.get("name") in ["EnterSimulation","SimulationReturnNormal","SimulationReturnToMenu"] \
				or control.get("caption_for","") in ["gross_xp","sim","wall","wallet"]:
			assert_false(String(control.get("translated_text","")).is_empty())
			if _locale == "vi":
				assert_ne(control.get("translated_text"),control.get("raw_text"),"VI caption translated")
	var image := _view.get_texture().get_image()
	assert_not_null(image)
	if image == null:
		return
	assert_eq(image.get_size(),_dims)
	assert_false(image.is_invisible())
	var path := _dir.path_join(stage+".png")
	assert_false(FileAccess.file_exists(path),"Never overwrite proof")
	if FileAccess.file_exists(path):
		return
	assert_eq(image.save_png(path),OK)
	var row := {"stage":stage,"scope":_scope(game),"locale":_locale,
		"dimensions":[image.get_width(),image.get_height()],"sha256":FileAccess.get_sha256(path),
		"route":_route,"seed":SEED,"kind":"real Godot framebuffer; deterministic staged manual ticks",
		"simulation":bool(_main.get("_simulation_active")),"facts":facts,"controls":controls}
	var report := FileAccess.open(_dir.path_join(stage+".json"),FileAccess.WRITE)
	assert_not_null(report)
	if report != null:
		report.store_string(JSON.stringify(row,"  "))
		report.close()
	print("IDLE_FRAMEBUFFER ",JSON.stringify(row))


func _until(game: MvpGame, key: String, matches: Callable, limit: int) -> Dictionary:
	for ignored: int in limit:
		var cues := game.snapshot_visual_state()
		if cues.status == &"ok":
			for row: Dictionary in cues[key]:
				if matches.call(row,cues.resolved_tick):
					return row
		if game.app_state != MvpGame.AppState.RUNNING:
			break
		game.step()
	return {}


func _visible_bolts(arena: ArenaView, cue: Dictionary) -> Array:
	return arena.fx_layer().live_effects().filter(func(effect: Dictionary) -> bool:
		return effect.kind == FxEffect.Kind.BOLT and effect.get("action_instance_id") == cue.action_instance_id \
			and maxi(0,int(effect.get("impact_index",0))) == maxi(0,int(cue.impact_index)))


func _cue_facts(game: MvpGame, row: Dictionary) -> Dictionary:
	var cues := game.snapshot_visual_state()
	return {"actor_id":row.actor_id,"action_def_id":row.action_def_id,"action_instance_id":row.action_instance_id,
		"impact_index":row.impact_index,"fan_index":row.fan_index,"resolved_tick":cues.resolved_tick,
		"release_tick":row.release_tick,"age_ticks":cues.resolved_tick-row.release_tick,
		"kind":row.get("kind","flight"),"warning_tick":row.get("area_warning_tick",-1),
		"area_impact_tick":row.get("area_impact_tick",-1),"zone_start_tick":row.get("zone_start_tick",-1)}


func _reward_route(game: MvpGame) -> void:
	for ignored: int in 3600:
		if int(game.get_simulation_dashboard_model().session.get("gross_xp",0)) > 0:
			break
		game.step()
	var session: Dictionary = game.get_simulation_dashboard_model().session
	assert_gt(int(session.get("gross_xp",0)),0,"Actual natural receipt")
	if int(session.get("gross_xp",0)) <= 0:
		return
	await _frame(game,"01-normal-earned",{"gross_xp":session.gross_xp,"kills":session.kills})
	var before := _scope(game)
	assert_true(await _click_proof("EnterSimulation"))
	assert_eq(_scope(game),before)
	assert_true(bool(_main.get("_simulation_active")))
	await _frame(game,"02-dashboard-earned",{"gross_xp":session.gross_xp,"kills":session.kills})
	assert_true(await _click_proof("SimulationReturnNormal"))
	assert_false(bool(_main.get("_simulation_active")))
	assert_eq(_scope(game),before)
	await _frame(game,"03-normal-restored",{"gross_xp":session.gross_xp,"kills":session.kills})


func _matron(game: MvpGame) -> void:
	assert_true(await _click_proof("EnterSimulation"))
	var warning := _until(game,"areas",func(row: Dictionary, now: int) -> bool:
		return row.source_team == Combatant.Team.ENEMY and row.kind == &"warning" \
			and row.action_def_id == &"v101_mire_matron_lob" and now > row.area_warning_tick+5,1200)
	assert_false(warning.is_empty(),"Actual Matron warning")
	if warning.is_empty():
		return
	var scope := _scope(game)
	var arena: ArenaView = _main.get("_arena_view")
	assert_true(await _click_proof("SimulationReturnNormal"))
	assert_eq(_scope(game),scope)
	assert_true(arena.visible)
	var slots := arena.telegraph_layer().active_slots()
	assert_true(slots.any(func(slot): return slot.progress > 0.0 and not slot.zone_live))
	assert_eq(arena.fx_layer().count_kind(FxEffect.Kind.CAST),0)
	await _frame(game,"01-matron-restored-warning",_cue_facts(game,warning))
	assert_true(await _click_proof("EnterSimulation"))
	var zone := _until(game,"areas",func(row: Dictionary, now: int) -> bool:
		return row.source_team == Combatant.Team.ENEMY and row.kind == &"zone" \
			and row.action_def_id == &"v101_mire_matron_lob" and now > row.zone_start_tick+5,500)
	assert_false(zone.is_empty(),"Actual Matron zone")
	if zone.is_empty():
		return
	scope = _scope(game)
	assert_true(await _click_proof("SimulationReturnNormal"))
	assert_eq(_scope(game),scope)
	assert_true(arena.telegraph_layer().active_slots().any(func(slot): return slot.zone_live))
	assert_eq(arena.fx_layer().count_kind(FxEffect.Kind.CAST),0)
	await _frame(game,"02-matron-restored-zone",_cue_facts(game,zone))


func _spitter(game: MvpGame) -> void:
	var shot := _until(game,"flights",func(row: Dictionary, now: int) -> bool:
		return row.source_team == Combatant.Team.ENEMY and now > row.release_tick+2,2400)
	assert_false(shot.is_empty(),"Actual hostile projectile")
	if shot.is_empty():
		return
	var arena: ArenaView = _main.get("_arena_view")
	assert_gt(_visible_bolts(arena,shot).size(),0)
	var scope := _scope(game)
	await _frame(game,"01-spitter-normal",_cue_facts(game,shot))
	assert_true(await _click_proof("EnterSimulation"))
	assert_true(await _click_proof("SimulationReturnNormal"))
	assert_eq(_scope(game),scope)
	var visible := _visible_bolts(arena,shot)
	assert_gt(visible.size(),0)
	for bolt: Dictionary in visible:
		assert_gt(float(bolt.age),0.0)
	assert_eq(arena.fx_layer().count_kind(FxEffect.Kind.CAST),0)
	await _frame(game,"02-spitter-restored",_cue_facts(game,shot))


func test_idle_dashboard_real_framebuffers() -> void:
	if not _guard():
		return
	var dim := OS.get_environment("VOID_IDLE_DIMS")
	_locale = OS.get_environment("VOID_IDLE_LANG")
	_dir = OS.get_environment("VOID_IDLE_CAPTURE_DIR")
	_route = OS.get_environment("VOID_IDLE_CAPTURE_ROUTE")
	var valid := dim in ["1280x720","1920x1080"] and _locale in ["en","vi"] and _route in ["reward","matron","spitter"]
	assert_true(valid,"Explicit capture leg required")
	if not valid:
		return
	var parts := dim.split("x")
	_dims = Vector2i(int(parts[0]),int(parts[1]))
	if OS.get_environment("VOID_IDLE_LOGIC_ONLY") != "1":
		assert_true(_dir.is_absolute_path() and DirAccess.dir_exists_absolute(_dir))
		if not _dir.is_absolute_path() or not DirAccess.dir_exists_absolute(_dir):
			return
	var game := await _prepare(21 if _route == "matron" else 3)
	match _route:
		"reward": await _reward_route(game)
		"matron": await _matron(game)
		"spitter": await _spitter(game)
