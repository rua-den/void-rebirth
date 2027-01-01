extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
## Evidence only. A real production scene is rendered at the requested pixel
## dimensions; deterministic *manual* ticks stage the wanted live state. This is
## not the real-clock measurement harness and never claims hardware performance.
const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const LANG := preload("res://game/presentation/ui/shared/vietnamese.gd")
const Widgets := preload("res://game/presentation/ui/shared/ui_widgets.gd")
const CombatHudScript := preload("res://game/presentation/hud/combat_hud.gd")
const LONG_WALLET_GOLD := 123456789012
const LONG_WALLET_COGS := 98765432109
const DASHBOARD_FIELDS := [
	"character","level","class","area","wave","cycle","hp","resource","sim","wall","kills","deaths",
	"gross_xp","xp_applied","xp_reserve","xp_capped","xp_unknown_gross","direct_gold","direct_cogs",
	"clear","filtered","capped","rift_cogs","rift_silver","rift_pending",
	"wallet","pack","save","admitted","floor_pending","floor_lost","loot_rejected","filtered_count"]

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
const STAG_DEFER := "Too many active threats to restore safely."
const PACK_REASON := "Farm paused after a full Pack"
const PACK_DASHBOARD_REASON := "Farm paused after a full Pack. Return to Normal to make room."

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
	# A large *existing* legal wallet is a layout stress input, not a session
	# earning. Session XP/kills are still earned by actual controller actions.
	if _route == "reward":
		row.wallet.gold = str(LONG_WALLET_GOLD)
		row.wallet.cogs = str(LONG_WALLET_COGS)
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


## Use the physical rectangle the real SubViewport renders, including the
## SurfaceStack paint bleed (the layout rectangle is only the inner content).
func _physical_rect(control: Control, bleed: Vector2 = Vector2.ZERO) -> Rect2:
	var logical := control.get_global_rect().grow_individual(bleed.x,bleed.y,bleed.x,bleed.y)
	var stretch := _view.get_stretch_transform()
	var origin := stretch * logical.position
	var end := stretch * logical.end
	return Rect2(origin,end-origin)


func _rect_data(rect: Rect2) -> Array[float]:
	return [rect.position.x,rect.position.y,rect.size.x,rect.size.y]


func _inside(inner: Rect2, outer: Rect2, context: String) -> void:
	assert_true(outer.grow(0.5).encloses(inner),context+" actual physical bounds "+str(inner)+" within "+str(outer))


func _disjoint(a: Rect2, b: Rect2, context: String) -> void:
	var overlap := a.intersection(b)
	assert_true(overlap.size.x <= 0.5 or overlap.size.y <= 0.5,
		context+" real overlap "+str(overlap)+" between "+str(a)+" and "+str(b))


func _geometry(control: Control) -> Dictionary:
	assert_not_null(control)
	if control == null:
		return {}
	var physical := _physical_rect(control)
	assert_true(control.is_visible_in_tree(),String(control.name)+" visible")
	assert_true(physical.size.x > 0.0 and physical.size.y > 0.0)
	_inside(physical,Rect2(Vector2.ZERO,Vector2(_dims)),String(control.name)+" viewport")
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
	var minimum := control.get_combined_minimum_size()
	var row := {"name":String(control.name),"node_path":str(_main.get_path_to(control)),
		"pixel_rect":_rect_data(physical),"raw_text":raw,"translated_text":translated,"translation_source":source,
		"logical_minimum_size":[minimum.x,minimum.y],"logical_size":[control.size.x,control.size.y]}
	if control is Label or control is Button:
		assert_true(control.size.x+0.5 >= minimum.x and control.size.y+0.5 >= minimum.y,
			String(control.name)+" text/icon fits actual allocated size")
	if control is Label:
		row["line_count"] = control.get_line_count()
		row["visible_line_count"] = control.get_visible_line_count()
		assert_eq(row.line_count,row.visible_line_count,String(control.name)+" visible text lines")
	elif control is Button:
		row["logical_hit_size"] = [control.size.x,control.size.y]
		row["icon_max_width"] = control.get_theme_constant("icon_max_width")
		row["has_icon"] = control.icon != null
		assert_true(control.size.x >= 44.0 and control.size.y >= 44.0,String(control.name)+" usable hit area")
		if control.name == &"EnterSimulation":
			row["raw_tooltip"] = control.tooltip_text
			row["translated_tooltip"] = control.tr(control.tooltip_text)
			row["raw_accessibility_name"] = control.accessibility_name
			row["translated_accessibility_name"] = control.tr(control.accessibility_name)
			row["enabled"] = not control.disabled
			var expected := "Mô phỏng" if _locale == "vi" else "Simulation"
			assert_eq(raw, "")
			assert_eq(translated, "")
			assert_eq(row.raw_tooltip, "Simulation")
			assert_eq(row.translated_tooltip, expected)
			assert_eq(row.raw_accessibility_name, expected)
			assert_eq(row.translated_accessibility_name, expected)
			assert_true(row.enabled)
			var glyphs: Array[Control] = []
			for child: Node in control.get_children():
				if child is CombatHudScript.ChartGlyph:
					glyphs.append(child)
			row["glyph_count"] = glyphs.size()
			assert_eq(glyphs.size(), 1)
			if glyphs.size() == 1:
				var glyph := glyphs[0]
				row["glyph_visible"] = glyph.is_visible_in_tree()
				row["glyph_mouse_ignore"] = glyph.mouse_filter == Control.MOUSE_FILTER_IGNORE
				row["glyph_pixel_rect"] = _rect_data(_physical_rect(glyph))
				assert_true(row.glyph_visible)
				assert_true(row.glyph_mouse_ignore)
				assert_true(glyph.size.x > 0 and glyph.size.y > 0)
				_inside(_physical_rect(glyph), physical, "ChartGlyph inside EnterSimulation")
	return row


func _named_visible(name: String) -> Control:
	for node: Node in _main.find_children(name,"Control",true,false):
		if not node.is_queued_for_deletion() and (node as Control).is_visible_in_tree():
			return node as Control
	return null


func _visible_label_text(caption: String) -> Label:
	for node: Node in _main.find_children("*","Label",true,false):
		if not node.is_queued_for_deletion() and node.is_visible_in_tree() and node.text == caption:
			return node as Label
	return null


func _own_card(control: Control) -> Control:
	var cursor: Node = control.get_parent()
	while cursor != null and cursor != _main:
		# SurfaceStack uses an expanded paint rectangle: tests on just the VBox
		# global rect would miss the actual cover over a neighbor's value text.
		if cursor is Widgets.SurfaceStack:
			return cursor as Control
		cursor = cursor.get_parent()
	return null


func _capture_controls(game: MvpGame) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if not bool(_main.get("_simulation_active")):
		rows.append(_geometry(_named_visible("EnterSimulation")))
		if _route == "full-pack":
			rows.append(_geometry(_named_visible("FarmPackResume")))
			rows.append(_geometry(_visible_label_text(PACK_REASON)))
		return rows
	var dashboard := _named_visible("SimulationDashboard")
	assert_not_null(dashboard)
	if dashboard == null:
		return rows
	rows.append(_geometry(dashboard))
	var viewport := Rect2(Vector2.ZERO,Vector2(_dims))
	var card_by_id: Dictionary = {}
	var value_keys: Dictionary = {}
	var caption_keys: Dictionary = {}
	for key: String in DASHBOARD_FIELDS:
		var value := _named_visible("SimulationValue_"+key)
		assert_not_null(value,"Required actual dashboard value "+key)
		if value == null:
			continue
		var card := _own_card(value)
		assert_not_null(card,"Own actual SurfaceStack for "+key)
		if card == null:
			continue
		card_by_id[card.get_instance_id()] = card
		var caption := value.get_parent().get_child(0) as Label
		assert_not_null(caption,"Required caption "+key)
		if caption == null:
			continue
		assert_true(caption != value and caption.is_visible_in_tree())
		value_keys[value.get_instance_id()] = key
		caption_keys[caption.get_instance_id()] = key
		var inner := _physical_rect(card)
		_inside(_physical_rect(caption),inner,key+" caption in own card content")
		_inside(_physical_rect(value),inner,key+" value in own card content")
		_disjoint(_physical_rect(caption),_physical_rect(value),key+" caption vs value")
	assert_eq(card_by_id.size(),3,"Three distinct actual dashboard plates")
	assert_eq(value_keys.size(),DASHBOARD_FIELDS.size(),"Every required field accounted for")
	var cards: Array = card_by_id.values()
	for i: int in cards.size():
		var card: Control = cards[i]
		var inner := _physical_rect(card)
		var painted := _physical_rect(card,Widgets.PANEL_BLEED)
		_inside(painted,viewport,String(card.name)+" actual painted plate")
		rows.append({"name":String(card.name),"node_path":str(_main.get_path_to(card)),
			"pixel_rect":_rect_data(inner),"painted_pixel_rect":_rect_data(painted),"kind":"card"})
		for j: int in range(i+1,cards.size()):
			var other: Control = cards[j]
			var peer := _physical_rect(other,Widgets.PANEL_BLEED)
			_disjoint(painted,peer,String(card.name)+" vs "+String(other.name)+" painted panels (including bleed)")
			if minf(painted.end.y,peer.end.y)-maxf(painted.position.y,peer.position.y) > 0.5:
				var gap := maxf(peer.position.x-painted.end.x,painted.position.x-peer.end.x)
				assert_gte(gap,2.0,"Actual adjacent painted cards retain a visible physical gap.")
	var leaves: Array[Control] = []
	for node: Node in dashboard.find_children("*","Control",true,false):
		if not (node is Label or node is Button) or node.is_queued_for_deletion() or not node.is_visible_in_tree():
			continue
		leaves.append(node as Control)
		var row := _geometry(node as Control)
		var id := node.get_instance_id()
		if value_keys.has(id):
			row["value_for"] = value_keys[id]
		if caption_keys.has(id):
			row["caption_for"] = caption_keys[id]
		var owner := _own_card(node as Control)
		if owner != null:
			row["card_name"] = String(owner.name)
			_inside(_physical_rect(node),_physical_rect(owner),str(node.name)+" inside card")
		for other: Control in cards:
			if other != owner:
				_disjoint(_physical_rect(node),_physical_rect(other,Widgets.PANEL_BLEED),
					str(node.name)+" not obscured by "+str(other.name))
		if node is Button:
			assert_true(node.icon != null,String(node.name)+" retains icon")
			var cap: int = node.get_theme_constant("icon_max_width")
			assert_true(cap > 0 and cap <= 28,String(node.name)+" icon cap without reducing hit rectangle")
		rows.append(row)
	# Titles, notices, footer buttons, every caption and every value are visible
	# leaf controls. No distinct leaf may occupy a neighbor's physical pixels.
	for i: int in leaves.size():
		for j: int in range(i+1,leaves.size()):
			_disjoint(_physical_rect(leaves[i]),_physical_rect(leaves[j]),
				str(leaves[i].name)+" vs "+str(leaves[j].name)+" actual leaf controls")
	for required: String in ["SimulationReturnNormal","SimulationCycleSpeed","SimulationReturnToMenu","SimulationRunStatus"]:
		assert_not_null(_named_visible(required),required)
	if _route == "reward":
		var wallet: Dictionary = game.get_simulation_dashboard_model().wallet
		assert_gte(int(wallet.gold),LONG_WALLET_GOLD,"Staged prior balance remains a live wallet.")
		assert_gte(int(wallet.cogs),LONG_WALLET_COGS)
		var wallet_label := _named_visible("SimulationValue_wallet") as Label
		assert_not_null(wallet_label)
		if wallet_label != null:
			assert_true(wallet_label.text.contains(str(int(wallet.gold))),"Exact long Gold value not truncated")
			assert_true(wallet_label.text.contains(str(int(wallet.cogs))),"Exact long Cogs value not truncated")
	return rows


func _capture_localized_controls(game: MvpGame) -> Array[Dictionary]:
	var controls := _capture_controls(game)
	# Final VI/EN exact tree only. Dynamic numeric statuses are identical across
	# locale; explicitly required human-language captions must really translate.
	for control: Dictionary in controls:
		if control.get("name") in ["SimulationReturnNormal","SimulationReturnToMenu","SimulationResume","FarmPackResume"] \
				or control.get("caption_for","") in ["gross_xp","sim","wall","wallet"] \
				or control.get("raw_text") in [STAG_DEFER, PACK_REASON, PACK_DASHBOARD_REASON]:
			assert_false(String(control.get("translated_text","")).is_empty())
			if _locale == "vi":
				assert_ne(control.get("translated_text"),control.get("raw_text"),"VI caption translated")
	return controls


func _frame(game: MvpGame, stage: String, facts: Dictionary = {}) -> void:
	if OS.get_environment("VOID_IDLE_LOGIC_ONLY") == "1":
		print("IDLE_LOGIC_ONLY ",stage," ",JSON.stringify(_scope(game)))
		# Optional preflight of real layout geometry (no pixels or native
		# framebuffer claim). Reproduces old panel-bleed bugs independently.
		if OS.get_environment("VOID_IDLE_GEOMETRY_ONLY") == "1":
			await wait_process_frames(3)
			var measured := _capture_localized_controls(game)
			print("IDLE_LAYOUT_ONLY ",stage," ",JSON.stringify(measured))
		return
	assert_ne(DisplayServer.get_name(),"headless")
	if DisplayServer.get_name() == "headless":
		return
	assert_eq(DisplayServer.window_get_size(),_dims,"Genuine matching physical framebuffer dimensions")
	assert_eq(TranslationServer.get_locale(),_locale)
	await wait_process_frames(3)
	await RenderingServer.frame_post_draw
	var controls := _capture_localized_controls(game)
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
		"route":_route,"seed":game._v101.selected_row().run_seed,"kind":"real Godot framebuffer; deterministic staged manual ticks",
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
	await _frame(game,"01-normal-earned",{"gross_xp":session.gross_xp,"kills":session.kills,"seeded_prior_wallet":{"gold":LONG_WALLET_GOLD,"cogs":LONG_WALLET_COGS},"actual_wallet":game.get_simulation_dashboard_model().wallet})
	var before := _scope(game)
	assert_true(await _click_proof("EnterSimulation"))
	assert_eq(_scope(game),before)
	assert_true(bool(_main.get("_simulation_active")))
	await _frame(game,"02-dashboard-earned",{"gross_xp":session.gross_xp,"kills":session.kills,"seeded_prior_wallet":{"gold":LONG_WALLET_GOLD,"cogs":LONG_WALLET_COGS},"actual_wallet":game.get_simulation_dashboard_model().wallet})
	assert_true(await _click_proof("SimulationReturnNormal"))
	assert_false(bool(_main.get("_simulation_active")))
	assert_eq(_scope(game),before)
	await _frame(game,"03-normal-restored",{"gross_xp":session.gross_xp,"kills":session.kills,"seeded_prior_wallet":{"gold":LONG_WALLET_GOLD,"cogs":LONG_WALLET_COGS},"actual_wallet":game.get_simulation_dashboard_model().wallet})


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


func _stag_frontier() -> MvpGame:
	var game := await _mount_proof()
	assert_true(game.equip(&"item_1",game._v101.revision()).accepted)
	var candidate := game._v101.snapshot()
	var row: Dictionary = candidate.characters[String(game._v101.selected_id())]
	_both_cleared(row)
	for i: int in range(3,9):
		var area := "area_%02d" % i
		row.world_progress.area_unlocks.append(area)
		row.world_progress.areas[area] = {"next_wave":21,"cleared":true,"boss_clears":1}
	row.class_id = "warrior"
	row.rank_id = "rank_1"
	row.level = 70
	row.earned_attribute_points = AttributeAllocation.earned_for(70,AttributeAllocation.RANK_1)
	row.unspent_attribute_points = row.earned_attribute_points
	row.skill_points = SkillPointLedger.earned_for(70,AttributeAllocation.RANK_1,
		V101ProfileSaveCodec.cleared_area_ids(row.world_progress))
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	await _close_view()
	game = await _mount_proof()
	assert_true(game.select_area(&"area_07").accepted)
	assert_true(game.start_boss_rematch(game._v101.revision()).accepted)
	return game


func _stag_fan(cues: Dictionary) -> Array:
	return cues.get("flights",[]).filter(func(row: Dictionary) -> bool:
		return row.source_team == Combatant.Team.ENEMY and row.action_def_id == &"v101_weeping_stag_volley")


func _stag() -> void:
	var game := await _stag_frontier()
	var volley: Dictionary = {}
	for ignored: int in 1500:
		var cues := game.snapshot_visual_state()
		if cues.status == &"ok" and _stag_fan(cues).size() == 5:
			volley = cues
			break
		if game.step() == null:
			break
	assert_false(volley.is_empty(),"Actual simultaneous authored Stag volley")
	if volley.is_empty():
		return
	var arena: ArenaView = _main.get("_arena_view")
	assert_true(game.set_time_scale(4).accepted)
	arena.set_reduced_effects(true)
	assert_true(game.set_paused(true).accepted)
	assert_true(await _click_proof("EnterSimulation"))
	var before := _scope(game)
	assert_true(await _click_proof("SimulationReturnNormal"))
	assert_eq(_scope(game),before)
	assert_true(bool(_main.get("_simulation_active")))
	assert_false(arena.visible)
	assert_true(game.presentation_paused())
	assert_null(game.step())
	assert_eq(int(arena.current_restore_capacity(volley,game.time_scale).bolt_cap),2)
	var feedback := _visible_label_text(STAG_DEFER)
	assert_not_null(feedback)
	await _frame(game,"01-stag-deferred",{"paused":true,"hostile_fan":5,"bolt_cap":2})
	if not await _click_proof("SimulationResume"):
		return
	assert_false(game.presentation_paused())
	var current: Dictionary = {}
	for ignored: int in 150:
		if game.step() == null:
			break
		var cues := game.snapshot_visual_state()
		if arena.can_restore_current(cues,game.time_scale):
			current = cues
			break
	assert_false(current.is_empty(),"Genuine stepped clearance")
	if current.is_empty():
		return
	var after_steps := _scope(game)
	assert_gt(int(after_steps.tick),int(before.tick))
	assert_eq(after_steps.attempt_id,before.attempt_id)
	assert_eq(after_steps.generation,before.generation)
	assert_true(bool(_main.get("_simulation_active")))
	assert_true(game.set_paused(true).accepted)
	assert_true(await _click_proof("SimulationReturnNormal"))
	assert_eq(_scope(game),after_steps)
	assert_false(bool(_main.get("_simulation_active")))
	assert_true(arena.visible)
	var cap := arena.current_restore_capacity(current,game.time_scale)
	var ground := arena.telegraph_layer().active_slots()
	assert_gt(ground.size(),0,"Current ground danger still restored")
	assert_eq(ground.size(),int(cap.required_ground_slots))
	var hostile: Array = current.flights.filter(func(row: Dictionary) -> bool:
		return row.source_team == Combatant.Team.ENEMY)
	for cue: Dictionary in hostile:
		assert_eq(_visible_bolts(arena,cue).size(),1,"Every current hostile tuple is visible")
	assert_eq(arena.fx_layer().count_kind(FxEffect.Kind.CAST),0)
	await _frame(game,"02-stag-restored",{"paused":game.presentation_paused(),
		"current_hostile":hostile.size(),"ground":ground.size(),"bolt_cap":int(cap.bolt_cap)})


func _pack_farm() -> MvpGame:
	var game := await _mount_proof()
	assert_true(game.equip(&"item_1",game._v101.revision()).accepted)
	var candidate := game._v101.snapshot()
	var recipient := game._v101.selected_id()
	var row: Dictionary = candidate.characters[String(recipient)]
	_area_01_cleared(row)
	row.level = 30
	row.run_seed = SEED
	row.earned_attribute_points = AttributeAllocation.earned_for(30,AttributeAllocation.BASE)
	row.unspent_attribute_points = row.earned_attribute_points
	var diag := ValidationResult.new()
	var items := V101ItemWireCodec.decode(candidate,game._v101._catalog,diag)
	var template := items.item(&"item_2")
	while items.inventory(recipient).size() < V101ProfileItems.PACK_CAPACITY - 1:
		items = items.stage_admit(recipient,template.template_id(),template.quality_id(),
			template.main_stats(),template.affixes(),diag)
	assert_true(diag.is_valid(),diag.summary())
	candidate.merge(V101ItemWireCodec.encode_item_fields(items,diag),true)
	row.merge(V101ItemWireCodec.encode_location(items,recipient),true)
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	await _close_view()
	game = await _mount_proof()
	assert_true(game.select_area(&"area_01").accepted)
	game._v101.configure_pickup({"enabled":false})
	game.configure_stop_on_full_pack(true)
	assert_true(await _click_proof("StartRun"))
	assert_true(game.director.run.farm)
	return game


func _full_pack() -> void:
	var game := await _pack_farm()
	assert_true(await _click_proof("EnterSimulation"))
	assert_true(_win_until(game,func() -> bool: return not game._v101.floor_loot_rows().is_empty()))
	var drops := game._v101.floor_loot_rows()
	if drops.is_empty():
		return
	assert_eq(game.director.run.phase,ConquestRun.Phase.WAVE)
	assert_true(game.pick_up_floor_loot(drops[0].floor_id).accepted)
	assert_eq(game._v101.inventory_ids().size(),V101ProfileItems.PACK_CAPACITY)
	assert_false(game.get_simulation_dashboard_model().farm_pack_hold)
	assert_true(_win_until(game,func() -> bool: return game.get_simulation_dashboard_model().farm_pack_hold))
	game.profile_store.wait_async()
	game.poll_async_checkpoint()
	assert_eq(game.app_state,MvpGame.AppState.PAUSED)
	assert_eq(game.director.run.phase,ConquestRun.Phase.INTERMISSION)
	assert_eq(game._v101.durable_revision(),game._v101.revision())
	var held := _scope(game)
	var gross := int(game.get_simulation_dashboard_model().session.gross_xp)
	assert_gt(gross,0)
	assert_not_null(_visible_label_text(PACK_DASHBOARD_REASON))
	var facts := {"paused":true,"pack":game._v101.inventory_ids().size(),
		"gross_xp":gross,"intermission":game.director.run.intermission_left,"durable":true}
	await _frame(game,"01-full-pack-simulation",facts)
	assert_true(await _click_proof("SimulationReturnNormal"))
	assert_false(bool(_main.get("_simulation_active")))
	assert_eq(_scope(game),held)
	assert_true(game.get_read_model().farm_pack_hold)
	assert_not_null(_visible_label_text(PACK_REASON))
	await _frame(game,"02-full-pack-normal",facts)


func test_idle_dashboard_real_framebuffers() -> void:
	if not _guard():
		return
	var dim := OS.get_environment("VOID_IDLE_DIMS")
	_locale = OS.get_environment("VOID_IDLE_LANG")
	_dir = OS.get_environment("VOID_IDLE_CAPTURE_DIR")
	_route = OS.get_environment("VOID_IDLE_CAPTURE_ROUTE")
	var valid := dim in ["1280x720","1920x1080"] and _locale in ["en","vi"] and _route in ["reward","matron","spitter","stag","full-pack"]
	assert_true(valid,"Explicit capture leg required")
	if not valid:
		return
	var parts := dim.split("x")
	_dims = Vector2i(int(parts[0]),int(parts[1]))
	if OS.get_environment("VOID_IDLE_LOGIC_ONLY") != "1":
		assert_true(_dir.is_absolute_path() and DirAccess.dir_exists_absolute(_dir))
		if not _dir.is_absolute_path() or not DirAccess.dir_exists_absolute(_dir):
			return
	if _route == "stag":
		await _stag()
		return
	if _route == "full-pack":
		await _full_pack()
		return
	var game := await _prepare(21 if _route == "matron" else 3)
	match _route:
		"reward": await _reward_route(game)
		"matron": await _matron(game)
		"spitter": await _spitter(game)
