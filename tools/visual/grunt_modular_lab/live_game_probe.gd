extends SceneTree
## Review-only full MvpMain route. The only D intervention is a presentation
## child for actual Grunt EnemyViews, after their existing update. No damage,
## spawn, HP, gameplay/reward or production script overrides.
const Mounted := preload("res://tools/visual/grunt_modular_lab/r01_mounted_body.gd")
const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const NAMESPACE := "void-rebirth-test-a03ca4e4a202"
const LEVEL := 29
const SEED := 11
const AREA := &"area_01"
# Qualification only: actual exact W24 registry, not the historical vector detail count.
const W24_RANK_IDS := [&"splitter", &"splitter_child", &"totem", &"charger", &"caster", &"phaser", &"cinder_bomber", &"ash_caller", &"coal_warden", &"ember_khan", &"bell_ringer", &"undertow", &"drowned_prior", &"abbess_of_tides", &"riveter", &"vent_keeper", &"turret", &"iron_bailiff", &"gearwright", &"briar_hart", &"weeping_stag", &"rift_keeper", &"lesson_rift", &"herald_of_the_void", &"encounter_rift"]
const W24_BASE_IDS := [&"grunt", &"swarmer", &"brute", &"spitter", &"shieldbearer", &"hollow_warden", &"mire_matron", &"quarry_colossus"]
const W24_ALIASES := {&"hollow_warden": "warden", &"mire_matron": "matron", &"quarry_colossus": "colossus"}

static func _w24_texture_path(profile: StringName) -> String:
	var stem := String(W24_ALIASES.get(profile, profile))
	return "res://assets/characters/%s_part_atlas/%s_parts.png" % [stem, stem]

static func _w24_registered() -> bool:
	if EnemyView.RANK_PART_ATLASES.size() != W24_RANK_IDS.size():
		return false
	for profile: StringName in W24_RANK_IDS + W24_BASE_IDS:
		if profile in W24_RANK_IDS and not EnemyView.RANK_PART_ATLASES.has(profile):
			return false
		if profile == &"grunt":
			if not ResourceLoader.exists("res://assets/enemies/clarity/grunt.png") or not ResourceLoader.exists("res://assets/enemies/clarity/cleaver.png"):
				return false
		elif not ResourceLoader.exists(_w24_texture_path(profile)):
			return false
	return true
var game: MvpGame
var main: Control
var arena: ArenaView
var hook: MountObserver
var out := ""
var use_d := false
var use_e := false
var integrated := false
var w24_exact := false
var wave := 29
var area_id := AREA
var fixture_level := LEVEL
var contact_start := 610
var use_contact_sequence := false
var extended_clocks := false
var boss_profile := &""
var observed_boss := false
var fixture_str_percent := 50
var contact_segments: Array[Vector2i] = []
var failed := false
var receipts: Array[Dictionary] = []
var progression: Array[Dictionary] = []

class MountObserver extends Node:
	var layer: EnemyLayer
	var candidate := false
	var integrated := false
	var detailed_clocks := false
	var boss_clocks := false
	var bound: Dictionary = {}
	var problem := ""
	var seen := {}
	var mounted_total := 0
	var drawn := {}
	var max_anchor_error := 0.0
	var w24_exact := false
	var w24_bound: Dictionary = {}
	var w24_counts: Dictionary = {}

	# Only the opt-in W24 qualification observes exact texture identity. Hidden
	# superseded painters alone are not a mount. This uses the existing scan.
	func _w24_binding(view: EnemyView) -> bool:
		var profile := view.profile_id
		if profile not in W24_RANK_IDS and profile not in W24_BASE_IDS:
			problem = "unknown W24 runtime profile: " + String(profile)
			return false
		var art := view.get_node_or_null("GruntClarity")
		if profile == &"grunt":
			if art == null:
				return false
			var sheet := art.get("_sheet") as Texture2D
			var blade := art.get("_blade") as Texture2D
			return sheet != null and sheet.resource_path == "res://assets/enemies/clarity/grunt.png" and blade != null and blade.resource_path == "res://assets/enemies/clarity/cleaver.png" and not view.rig().visible and art.get("_anchors").size() == 17
		var mounted := false
		var stem := String(W24_ALIASES.get(profile, profile))
		var texture_path := "res://assets/characters/%s_part_atlas/%s_parts.png" % [stem, stem]
		for part: EnemyPart in view.rig().parts():
			var texture := part.get("_part_atlas") as Texture2D
			if texture != null:
				if texture.resource_path != texture_path:
					problem = "wrong exact W24 texture: " + String(profile)
					return false
				mounted = true
		return mounted

	func _w24_observe(view: EnemyView, dying: bool) -> void:
		var key := String(view.profile_id)
		if not w24_counts.has(key):
			w24_counts[key] = {"live": 0, "dying": 0, "atlas_live": 0, "atlas_dying": 0, "windup": 0, "attack": 0, "guard": 0, "elite": 0, "enraged": 0}
		var row: Dictionary = w24_counts[key]
		var id := view.get_instance_id()
		if not w24_bound.has(id):
			problem = "W24 profile not observed in current scan: " + key
			return
		row["dying" if dying else "live"] += 1
		if w24_bound[id][1]:
			row["atlas_dying" if dying else "atlas_live"] += 1
		row.windup += int(view.is_winding_up())
		row.attack += int(view.is_attacking())
		row.guard += int(view.guard_visible())
		row.elite += int(not view.elite_affix.is_empty())
		row.enraged += int(view.enraged)

	func _process(_delta: float) -> void:
		scan(false)

	func scan(explicit_pose: bool) -> void:
		if not is_instance_valid(layer):
			return
		var present := {}
		var w24_present := {}
		for child: Node in layer.get_children():
			var view := child as EnemyView
			if view==null or view.is_queued_for_deletion():
				continue
			if explicit_pose:
				view.set_process(false)
			if explicit_pose:
				view.advance(CombatConstants.DT)
			var id := view.get_instance_id()
			if w24_exact:
				# Fixed art selection for this native leg. Verify exact resources once
				# at first observation/rig replacement, retain bounded per-view
				# binding receipt. Legacy checks below still guard selection/pose.
				var rig_id := view.rig().get_instance_id()
				if not w24_bound.has(id) or w24_bound[id][0] != rig_id:
					w24_bound[id] = [rig_id, _w24_binding(view)]
				var exact_bound: bool = w24_bound[id][1]
				if not problem.is_empty() or exact_bound != integrated:
					if problem.is_empty():
						problem = "W24 selected mode does not bind its exact texture: " + String(view.profile_id)
					return
				w24_present[id] = true
			var variant := view.rig().has_meta(&"_roster_original_paint")
			var expected_variant := integrated and EnemyView.RosterClarity.supports(view.profile_id)
			if EnemyView.RANK_PART_ATLASES.has(view.profile_id):
				var mounted := view.rig().parts().any(func(part: EnemyPart) -> bool:
					return part.has_part_atlas())
				if mounted != integrated:
					problem = "Rank Part Atlas selection mismatch: " + String(view.profile_id)
					return
				expected_variant = false
			if variant != expected_variant:
				problem = "missing or stray roster paint: " + String(view.profile_id)
				return
			if integrated:
				var equipped := view.has_node("GruntClarity") and not view.rig().visible
				var painted := false
				if view.profile_id == &"swarmer":
					var claw := view.rig().find_child("FrontClaw", true, false) as EnemyPart
					painted = claw != null and claw.has_part_atlas()
				var forged := _has_brute_atlas(view)
				var spitter := _has_atlas(view, &"spitter", "Gland")
				var shield := _has_shieldbearer_atlas(view)
				var warden := _has_atlas(view, &"hollow_warden", "Steel")
				var matron := _has_atlas(view, &"mire_matron", "JawBone")
				var colossus := false
				if view.profile_id == &"quarry_colossus":
					var fist := view.rig().find_child("NearFist", true, false) as EnemyPart
					colossus = fist != null and fist.has_part_atlas()
				if equipped != (view.profile_id == &"grunt") or painted != (view.profile_id == &"swarmer") or forged != (view.profile_id == &"brute") or spitter != (view.profile_id == &"spitter") or shield != (view.profile_id == &"shieldbearer") or warden != (view.profile_id == &"hollow_warden") or matron != (view.profile_id == &"mire_matron") or colossus != (view.profile_id == &"quarry_colossus"):
					problem = "integrated enemy art coverage mismatch"
					return
				if equipped:
					present[id] = true
					if not seen.has(id):
						mounted_total += 1
						var paint := view.get_node("GruntClarity") as Node2D
						bound[id] = paint
						paint.draw.connect(_mark_drawn.bind(id), CONNECT_ONE_SHOT)
			if view.profile_id!=&"grunt":
				if view.get_node_or_null("R01ModularLabBody")!=null:
					problem="non-Grunt art changed"
				continue
			present[id]=true
			seen[id]=true
			if candidate:
				if not bound.has(id):
					var body:=Mounted.new()
					if not body.bind(view):
						problem="mount refusal: "+Mounted._error
						body.free()
						return
					bound[id]=body
					mounted_total+=1
				var body: Mounted=bound[id]
				body.sync_pose()
				if explicit_pose:
					var info:=body.inspect_pose()
					max_anchor_error=maxf(max_anchor_error,float(info.anchor_error))
					if info.parts!=17 or not info.stock_hidden or info.anchor_error>=0.001:
						problem="invalid full candidate mount"
			elif view.get_node_or_null("R01ModularLabBody")!=null:
				problem="A gained candidate art"
		if w24_exact:
			for id: int in w24_bound.keys():
				if not w24_present.has(id):
					w24_bound.erase(id)
		for id: int in bound.keys():
			if not present.has(id):
				bound.erase(id)
				drawn.erase(id)

	func _mark_drawn(id: int) -> void:
		drawn[id] = true

	func animation_clock_rows() -> Dictionary:
		var rows := {}
		for child: Node in layer.get_children():
			var view := child as EnemyView
			if view == null or view.is_queued_for_deletion():
				continue
			rows[String.num_int64(view.actor_ref.actor_id)] = [view.clock_time(),
				view.death_waiting_for_contact(), view.is_attacking(), view.is_dying(),
				view.hurt_amount(), view.modulate.a, String(view.profile_id)]
			if detailed_clocks:
				rows[String.num_int64(view.actor_ref.actor_id)].append([view.is_winding_up(),
					view.windup_progress(), view.guard_visible(),
					view.guard_angle() if view.is_guarded_kind() else null, view.hp_fraction])
			if boss_clocks:
				rows[String.num_int64(view.actor_ref.actor_id)].append([view.enrage_amount(),view.enraged])
		return rows

	func exact_profile_rows() -> Array:
		var rows := []
		for view: EnemyView in layer.get("_views").values():
			var point := view.get_global_transform_with_canvas().origin
			rows.append([String(view.profile_id), view.actor_ref.actor_id, point.x, point.y,
				_has_atlas(view, &"spitter", "Gland"),
				_has_shieldbearer_atlas(view), view.guard_visible()])
		return rows

	func _has_atlas(view: EnemyView, profile: StringName, joint: String) -> bool:
		if view.profile_id != profile:
			return false
		var part := view.rig().find_child(joint, true, false) as EnemyPart
		return part != null and part.has_part_atlas()

	func _has_shieldbearer_atlas(view: EnemyView) -> bool:
		if view.profile_id != &"shieldbearer":
			return false
		var slab := view.rig().find_child("Slab", true, false) as EnemyPart
		return slab != null and slab.has_part_atlas()

	func _has_brute_atlas(view: EnemyView) -> bool:
		if view.profile_id != &"brute":
			return false
		var fist := view.rig().find_child("NearFist", true, false) as EnemyPart
		return fist != null and fist.has_part_atlas()

	func profile_screen_rows() -> Array:
		# Renderer-projected anchors on the actual game canvas, not lab sheet positions.
		var rows := []
		for view: EnemyView in layer.get("_views").values():
			var point := view.get_global_transform_with_canvas().origin
			rows.append([String(view.profile_id), view.actor_ref.actor_id, point.x, point.y,
				_has_brute_atlas(view)])
		return rows

	func counts() -> Array:
		var live: int=layer.live_count()
		var grunt:=0
		var dying: int=layer.dying_count()
		var dying_grunt:=0
		var max_detail:=0
		var mounted_live:=0
		var drawn_live:=0
		if w24_exact:
			w24_counts = {}
		for entry: EnemyView in layer.get("_views").values():
			max_detail=maxi(max_detail,entry.rig().detail)
			if w24_exact:
				_w24_observe(entry, false)
			if entry.profile_id==&"grunt":
				grunt+=1
				if integrated:
					var id := entry.get_instance_id()
					if bound.has(id) and not entry.rig().visible:
						mounted_live += 1
						if drawn.has(id):
							drawn_live += 1
					continue
				var body:=entry.get_node_or_null("R01ModularLabBody") as Mounted
				if body!=null and not entry.rig().visible:
					mounted_live+=1
					if body._draw_count==17:
						drawn_live+=1
		for entry: EnemyView in layer.get("_dying"):
			if w24_exact:
				_w24_observe(entry, true)
			if entry.profile_id==&"grunt":
				dying_grunt+=1
		return [live,grunt,dying,dying_grunt,bound.size(),int(layer.get("_lod")),max_detail,mounted_live,drawn_live]

func _initialize() -> void:
	call_deferred("run")

func need(ok: bool, why: String) -> bool:
	if not ok:
		push_error("GRUNT_LIVE_FAIL "+why)
		failed=true
	return ok

func write_json(name: String, data: Variant) -> void:
	var f:=FileAccess.open(out.path_join(name),FileAccess.WRITE)
	if need(f!=null,"write "+name):
		f.store_string(JSON.stringify(data,"\t",true,true))
		f.close()

func disposable() -> bool:
	var actual:=ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected:=OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	if not need(expected.is_absolute_path() and actual==expected and actual.get_file()==NAMESPACE and bool(ProjectSettings.get_setting("application/config/use_custom_user_dir",false)), "require exact disposable save namespace"):
		return false
	for path: String in [V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY,V101W2PlaytestPolicy.SAVE_DIRECTORY,ProfileSaveStore.V101_DIRECTORY,"user://saves/"]:
		if not need(not DirAccess.dir_exists_absolute(path) or DirAccess.get_files_at(path).is_empty(),"existing save in disposable path "+path):
			return false
	return true

func open_main() -> bool:
	main=MAIN.instantiate() as Control
	root.add_child(main)
	game=main.get("_game") as MvpGame
	if not need(game!=null and game._v101!=null and bool(main.get("_profile_ready")), "actual typed MvpMain profile"):
		return false
	arena=main.get("_arena_view") as ArenaView
	main.set_process(false)
	game.clock().set_process(false)
	if game._v101.offline!=null:
		game._v101.offline.utc_now=func():return 1700000000
	return true

func free_main() -> void:
	if is_instance_valid(main):
		main.set("_quit_checkpointed",true)
		game.profile_store.wait_async()
		game.session.dispose()
		root.remove_child(main)
		main.free()

# Late-wave checkpoint uses normal item ownership and legal rolls from Area 06.
func equip_frontier(candidate: Dictionary, hero: StringName, row: Dictionary) -> bool:
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	var items := V101ItemWireCodec.decode(candidate, catalog, diag)
	if items == null:
		return need(false, diag.summary())
	for slot: StringName in [&"sword", &"helmet", &"chest", &"pants", &"gloves", &"boots", &"necklace", &"ring"]:
		var template := V101RustEquipmentContent.template_id(slot, slot != &"sword")
		var item: V101ItemTemplate = catalog[template]
		var rolls: Array[ItemRolledValue] = []
		for rule: ItemRollRule in item.main_roll_rules:
			if rule.quality_id == &"bronze":
				rolls.append(ItemRolledValue.create(&"", rule.stat_id, rule.kind, rule.maximum))
		items = items.stage_admit(hero, template, &"bronze", rolls, [], diag)
		if items == null:
			return need(false, diag.summary())
		items = items.stage_equip(hero, items.inventory(hero).back(), &"warrior", AttributeAllocation.RANK_1, fixture_level, true, diag)
		if items == null:
			return need(false, diag.summary())
	candidate.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	row.merge(V101ItemWireCodec.encode_location(items, hero), true)
	row.learned_skills = {"warrior_war_cry": 5, "warrior_iron_skin": 5, "warrior_whirl": 5}
	row.skill_loadout = ["warrior_whirl", "warrior_war_cry"]
	row.skill_points -= SkillPointLedger.spent_for(V101SkillCatalog.for_class(&"warrior"), row.learned_skills)
	return need(diag.is_valid(), diag.summary())

func setup() -> bool:
	if not open_main():
		return false
	var runtime:=game._v101
	var ids:=runtime.inventory_ids()
	if not need(not ids.is_empty(),"actual starter inventory"):
		return false
	if not need(game.equip(ids[0],runtime.revision()).accepted and runtime.weapon_family()==&"sword","equip actual starter Sword"):
		return false
	var candidate:=runtime.snapshot()
	var row: Dictionary=candidate.characters[String(runtime.selected_id())]
	row.level=fixture_level
	row.exp=0
	row.run_seed=SEED
	var rank := AttributeAllocation.RANK_1 if fixture_level > AttributeAllocation.BASE_CAP else AttributeAllocation.BASE
	if rank == AttributeAllocation.RANK_1:
		row.rank_id = String(rank)
		row.class_id = "warrior"
	var points:=AttributeAllocation.earned_for(fixture_level,rank)
	var strength:=floori(float(points)*fixture_str_percent/100.0)
	var vitality:=floori(float(points)*(100-fixture_str_percent)/100.0)
	row.earned_attribute_points=points
	row.attribute_allocations={"str":strength,"agi":0,"vit":vitality,"int":0}
	row.unspent_attribute_points=points-strength-vitality
	# A typed saved-game fixture may resume a reached authored wave. Prior
	# completion values seed only the disposable checkpoint, not live actors,
	# kills, items or rewards. Preserve the original W29 save byte-for-byte.
	var catalog := AreaCatalog.live()
	var selected_area := catalog.find(area_id)
	if not need(selected_area != null and selected_area.populated and selected_area.meets_rank_gate(rank) and fixture_level >= selected_area.unlock_min_level, "valid checkpoint area and rank"):
		return false
	if area_id != AREA:
		var state := WorldProgressionState.initial()
		state.ensure_catalog(catalog)
		for index in selected_area.order:
			var prior := catalog.find(AreaCatalog.AREA_IDS[index])
			if not need(state.record_boss_clear(prior.id, prior.boss_wave, catalog), "legal prerequisite checkpoint"):
				return false
			state.unlock_eligible(catalog, fixture_level, rank)
		if not need(state.contains(area_id), "checkpoint unlocked exact area"):
			return false
		row.world_progress = state.wire_snapshot(catalog)
		if rank == AttributeAllocation.RANK_1:
			row.skill_points = SkillPointLedger.earned_for(fixture_level, rank, AreaCatalog.AREA_IDS.slice(0, selected_area.order))
	var use_rust_gear := area_id in [&"area_07", &"area_08"] or (area_id == &"area_06" and wave > 10)
	if use_rust_gear and not equip_frontier(candidate, runtime.selected_id(), row):
		return false
	row.world_progress.areas[String(area_id)].next_wave=wave
	var saved:=game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	if not need(saved.succeeded(),"typed fixture checkpoint "+saved.diagnostics.summary()):
		return false
	# Cold reopen the genuine saved fixture, no live stat or HP mutations.
	free_main()
	await process_frame
	if not open_main():
		return false
	runtime=game._v101
	var selected:=runtime.selected_row()
	if not need(int(selected.level)==fixture_level and int(selected.run_seed)==SEED and runtime.weapon_family()==&"sword","cold fixture identity"):
		return false
	if not need(game.select_area(area_id).accepted,"select legal authored area"):
		return false
	game.event_published.connect(func(event: Dictionary):
		if event.get("type","")=="enemy_reward":
			receipts.append(event.duplicate(true))
		elif event.get("type","") in ["wave_completed","conquest_completed","run_failed"]:
			progression.append(event.duplicate(true)))
	# Both modes use the stock actor art preference, unmodified player, default
	# speed and auto-cast, and the same typed save + deterministic seed.
	hook=MountObserver.new()
	hook.layer=arena.enemy_layer()
	hook.candidate=use_d
	hook.integrated=integrated
	hook.w24_exact=w24_exact
	hook.detailed_clocks=extended_clocks
	hook.boss_clocks=boss_profile!=&""
	hook.process_priority=1000
	root.add_child(hook)
	hook.set_process(false)
	if not need(game.start_run(runtime.revision()).accepted and game.director.run.wave==wave and game.director.run.area_id==area_id and not game.director.run.farm,"actual saved area wave start"):
		return false
	game.clock().set_process(false)
	write_json("start.json",{"level":fixture_level,"seed":SEED,"wave":wave,"area":String(area_id),"profile":runtime.snapshot(),"time_scale":game.time_scale})
	for i in 5:
		await process_frame
	hook.scan(false)
	return need(hook.problem.is_empty(),hook.problem)

func xy(p:Vector2)->Array:
	return [p.x,p.y]

func ref_row(r:ActorRef)->Array:
	return [r.generation,r.actor_id]

func snap_row(s:SimulationSnapshot)->Array:
	var actors: Array=[]
	for e: CombatantSnapshot in s.actors:
		var a:=e.actor
		actors.append([ref_row(a.actor),String(a.definition_id),String(a.character_id),xy(a.position),
			a.hp,a.max_hp,a.move_speed_units_per_second,int(e.team),e.radius,e.attack_range,
			e.attack_interval_ticks,e.cooldown_ticks,ref_row(e.target),xy(e.facing),String(e.elite_affix),
			e.summon_due_tick,e.mark_until,e.charge_until,e.refund_tick,e.blink_tick,xy(e.blink_from),
			e.travel_tick,xy(e.travel_from)])
	return [s.generation,s.tick,s.running,actors]

func event_row(e:SimEvent)->Array:
	return [e.attempt_id,String(e.character_id),e.event_id,e.tick,String(e.type),ref_row(e.actor),ref_row(e.other_actor),
		e.amount,e.applied_damage,e.killed,e.critical,xy(e.death_position),e.typed,e.action_sequence,e.impact_index,
		String(e.action_def_id),String(e.origin_family_id),String(e.action_category),String(e.delivery_kind),
		e.start_tick,e.release_tick,e.end_tick,e.planned_impact_ticks,String(e.miss_reason),
		e.mastery_secondary,e.rampage_extensions,e.frenzy_fork,e.projectile_continues]

func settled_frame() -> void:
	main.call("_refresh",game.get_read_model())
	for i in 4:
		await process_frame
	main.call("_fit_arena")
	hook.scan(false)

func wants_contact_frame(tick: int) -> bool:
	if contact_segments.is_empty():
		return tick>=contact_start
	for segment in contact_segments:
		if tick>=segment.x and tick<=segment.y:
			return true
	return false

func terminal_summary() -> Dictionary:
	var runtime:=game._v101
	game.profile_store.wait_async()
	var row:=runtime.selected_row()
	var prof:=runtime.snapshot()
	# Keep raw canonical actual reward/item/level/progression data; omit real
	# wall clock bookkeeping (e.g. offline checkpoint timestamp).
	var selected:={}
	for field:String in ["character_id","class_id","rank_id","level","exp","wallet","world_progress","reward_claim_ids","attribute_allocations","earned_attribute_points","unspent_attribute_points","equipment","inventory","collection","skill_points","learned_skills","skill_loadout"]:
		if row.has(field):
			selected[field]=row[field]
	return {"row":selected,"item_instances":prof.get("item_instances",{}),"receipts":receipts,
		"progression":progression,"wave":game.director.run.wave,"phase":int(game.director.run.phase),
		"attempt":game.director.run.attempt_id,"state":int(game.app_state),"tick":game.snapshot().tick}

func explicit_pass(mode:String,limit:int) -> void:
	var f:=FileAccess.open(out.path_join("ticks.jsonl"),FileAccess.WRITE)
	if not need(f!=null,"fixed tick trace"):
		return
	var peak:=0
	var peak_tick:=0
	var peak_all:=0
	var completed:=false
	var contact_clip := mode in ["capture", "contact-clock"] and use_contact_sequence
	var clocks: FileAccess
	var boss_states: FileAccess
	if boss_profile != &"":
		boss_states = FileAccess.open(out.path_join("boss-state.jsonl"), FileAccess.WRITE)
		if not need(boss_states != null, "boss phase trace"):
			return
	if contact_clip:
		clocks = FileAccess.open(out.path_join("contact-clock.jsonl"), FileAccess.WRITE)
		if not need(clocks!=null, "capture clock trace"):
			return
		# Fit once before the sequence. No extra settling frames inside the shot.
		main.call("_refresh",game.get_read_model())
		main.call("_fit_arena")
		# setup() returns from process_frame (before process callbacks);
		# start the first explicit step at the completed frame boundary.
		await create_timer(0.0).timeout
		if mode=="capture":
			await RenderingServer.frame_post_draw
	for i in limit:
		if game.app_state!=MvpGame.AppState.RUNNING:
			break
		var before_frame := Engine.get_process_frames()
		var result:=game.step()
		if not need(result!=null and result.ran,"explicit legal step"):
			break
		arena.present_frame(1.0)
		# Contact sequence uses the actual game presentation clock, not the
		# explicit pose stepping used by the long deterministic replay.
		hook.scan(not contact_clip)
		if not need(hook.problem.is_empty(),hook.problem):
			break
		var s:=game.snapshot()
		var count:=hook.counts()
		var authoritative_grunts:=0
		var authoritative_enemies:=0
		for e: CombatantSnapshot in s.actors:
			if e.team==Combatant.Team.ENEMY:
				authoritative_enemies+=1
				if e.actor.definition_id==&"grunt":
					authoritative_grunts+=1
		if authoritative_grunts>peak:
			peak=authoritative_grunts
			peak_tick=s.tick
		peak_all=maxi(peak_all,authoritative_enemies)
		if boss_states != null:
			var body := []
			var adds := []
			var area_events := []
			for e: CombatantSnapshot in s.actors:
				if e.actor.definition_id == boss_profile:
					# Read the live damage-reduction values as well as the
					# detached snapshot. Never call a setter on combat state.
					var actor_state := game.session.host().actor_state(e.actor.actor)
					var live: Combatant = game.session.host().get("_combatants").get(e.actor.actor.actor_id)
					body = [ref_row(e.actor.actor),e.actor.hp,e.actor.max_hp,
						int(actor_state.get("_frontal_reduction_bps")),live.damage_taken_bps]
					observed_boss = true
				elif e.team == Combatant.Team.ENEMY:
					adds.append([ref_row(e.actor.actor), String(e.actor.definition_id)])
			for event: SimEvent in result.events:
				if event.area_shape != null:
					area_events.append([String(event.type),ref_row(event.actor),String(event.action_def_id),
						event.area_warning_tick,event.area_impact_tick,event.area_shape.radius,event.area_shape.offsets.size()])
			boss_states.store_line(JSON.stringify([s.tick,body,adds,game.director.run.enraged,
				game.director.boss_driver.phase(),game.director.boss_driver.exposed_remaining(s.tick),area_events],"",true,true))
		var event_rows:=result.events.map(event_row)
		f.store_line(JSON.stringify([result.tick,snap_row(s),event_rows,game.director.run.wave,int(game.director.run.phase),authoritative_enemies,authoritative_grunts], "",true,true))
		if game.director.run.wave> wave or (game.director.run.wave==wave and game.director.run.phase==ConquestRun.Phase.INTERMISSION):
			completed=true
			if mode!="capture":
				break
		# This is deterministic explicit tick parity, not a timed workload.
		# Let UI/deferred frees settle periodically; capture itself is isolated.
		if contact_clip:
			# The scene is already in the correct authoritative state. Let
			# exactly one production presentation frame run at fixed 60 FPS.
			# In headless mode the zero timer fires after node _process callbacks.
			var before := hook.animation_clock_rows()
			var hero: Node = arena.get("_player_rig")
			var hero_before: float = hero.get("_clock")
			await process_frame
			await create_timer(0.0).timeout
			if mode=="capture":
				await RenderingServer.frame_post_draw
			var after := hook.animation_clock_rows()
			var elapsed_frames := Engine.get_process_frames()-before_frame
			var dt := arena.get_process_delta_time()
			if not need(elapsed_frames==1 and absf(dt-CombatConstants.DT)<0.000001 and game.snapshot().tick==s.tick, "one fixed process frame per step"):
				break
			for id: String in after:
				if not before.has(id):
					need(false, "untracked presentation spawn within a render frame")
					continue
				var delta: float = after[id][0]-before[id][0]
				var held: bool = before[id][1] or after[id][1]
				need(absf(delta-CombatConstants.DT)<0.000001 or (held and absf(delta)<0.000001),
					"enemy %s advanced by %.8f instead of one tick" % [id,delta])
			var hero_after: float = hero.get("_clock")
			var hero_delta := hero_after-hero_before
			need(hero_delta>=-0.000001 and hero_delta<=CombatConstants.DT+0.000001, "hero advanced beyond one fixed tick")
			if failed:
				break
			clocks.store_line(JSON.stringify([s.tick, elapsed_frames, dt, before, after,
				hero_before, hero_after, arena.scale.x, xy(arena.position)], "",true,true))
			if mode=="capture" and wants_contact_frame(s.tick):
				var shot:=root.get_texture().get_image()
				if not need(shot.get_size()==Vector2i(1920,1080) and shot.save_png(out.path_join("%05d.png" % s.tick))==OK,"native encounter clip"):
					break
		elif i%20==19:
			await process_frame
	if clocks!=null:
		clocks.close()
	if boss_states!=null:
		boss_states.close()

	f.close()
	var final:=terminal_summary()
	write_json("final.json",final)
	write_json("route.json",{"integrated":integrated,"clarity":use_e,"start_wave":wave,"completed":completed,"tick":game.snapshot().tick,"peak_grunts":peak,
		"peak_grunt_tick":peak_tick,"peak_all_enemies":peak_all,"reward_count":receipts.size(),"seen_grunt_views":hook.seen.size(),
		"mounted_total":hook.mounted_total,"max_anchor_error":null if integrated else hook.max_anchor_error,
		"failure":game.app_state==MvpGame.AppState.FAILED,"camera_scale":arena.scale.x})
	print("GRUNT_LIVE_ROUTE mode=",mode," wave=",wave," completed=",completed," tick=",game.snapshot().tick," peak_grunt=",peak," peak_tick=",peak_tick," peak_all=",peak_all," rewards=",receipts.size()," mounted=",hook.mounted_total)
	if mode=="capture":
		if not need(DisplayServer.get_name()!="headless","native full-scene capture only"):
			return
		if not contact_clip:
			await settled_frame()
			await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		need(img.get_size()==Vector2i(1920,1080) and DisplayServer.window_get_size()==Vector2i(1920,1080),"actual 1080p framebuffer/client")
		need(img.save_png(out.path_join("dense-gameplay.png"))==OK,"actual full scene PNG")
		var c:=hook.counts()
		need(c[7]==(c[1] if use_d or integrated else 0) and c[8]==c[7],"all live Grunts use correct actual draw mode")
		write_json("capture.json",{"integrated":integrated,"clarity":use_e,"tick":game.snapshot().tick,"counts":c,"views":hook.profile_screen_rows(),"exact_profile_views":hook.exact_profile_rows(),"camera_scale":arena.scale.x,"physical":str(DisplayServer.window_get_size()),"content":str(img.get_size())})
	elif not contact_clip:
		need(completed and receipts.size()>0,"real completed wave with real reward receipts")
		if boss_profile != &"":
			need(observed_boss and game.director.run.completed_event()!=null,"actual boss observed and defeated")
		else:
			need(peak>0,"actual Grunts observed")
		if use_d:
			need(hook.mounted_total>0 and hook.max_anchor_error<.001,"candidate actual mounts")

func timed_pass(target_tick:int) -> void:
	if not need(DisplayServer.get_name()!="headless","native timed run"):
		return
	Engine.max_fps=60
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	main.set_process(true)
	hook.set_process(true)
	game.clock().set_process(true)
	var rows:=PackedStringArray(["wall_us,tick,wave,live,grunt_live,dying,grunt_dying,bound,lod,max_detail,mounted_live,drawn_live,draws,nodes,texture_bytes,video_bytes,pipeline_us,steps,deferred_steps"])
	var w24_samples: Array[Dictionary] = []
	var previous:=Time.get_ticks_usec()
	var deadline:=previous+180_000_000
	var started:=false
	var first_tick:=-1
	while game.app_state==MvpGame.AppState.RUNNING and game.snapshot().tick<target_tick and Time.get_ticks_usec()<deadline:
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		var tick:=game.snapshot().tick
		if tick>=30:
			if not started:
				first_tick=tick
				started=true
			var c:=hook.counts()
			var clock:=game.clock()
			need(c[7]==(c[1] if use_d or integrated else 0) and c[8]==c[7],"all real live Grunts use same selected mode after actual native draw")
			rows.append("%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d"%[now-previous,tick,game.director.run.wave,c[0],c[1],c[2],c[3],c[4],c[5],c[6],c[7],c[8],
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
				clock.last_frame_work_us(),clock.last_frame_steps(),clock.last_frame_deferred_steps()])
			if w24_exact:
				w24_samples.append({"frame": w24_samples.size(), "tick": tick, "wave": game.director.run.wave, "profiles": hook.w24_counts})
		previous=now
		if not need(hook.problem.is_empty(),hook.problem):
			break
	game.clock().set_process(false)
	main.set_process(false)
	hook.set_process(false)
	var f:=FileAccess.open(out.path_join("frames.csv"),FileAccess.WRITE)
	if need(f!=null,"timed CSV"):
		f.store_string("\n".join(rows)+"\n")
		f.close()
	var meta := {"start_tick":first_tick,"last_tick":game.snapshot().tick,"target_tick":target_tick,
		"clarity":use_e,"speed":game.time_scale,"integrated":integrated,"candidate":use_d or integrated,"frames":rows.size()-1,"window":str(DisplayServer.window_get_size()),
		"renderer":RenderingServer.get_video_adapter_name(),"fps_cap":Engine.max_fps,"vsync":DisplayServer.window_get_vsync_mode(),
		"arena_scale":arena.scale.x,"cache":arena.static_environment_cache_active(),"mounted_total":hook.mounted_total,
		"reward_count":receipts.size(),"state":int(game.app_state)}
	if w24_exact:
		meta.merge({"w24_instrumentation": "exact-profile-v1", "display": DisplayServer.get_name(),
			"render_method": RenderingServer.get_current_rendering_method(), "renderer_vendor": RenderingServer.get_video_adapter_vendor(), "renderer_api_version": RenderingServer.get_video_adapter_api_version()})
		need(Vector2i(root.get_visible_rect().size) == Vector2i(1920, 1080) and DisplayServer.window_get_size() == Vector2i(1920, 1080), "W24 native viewport/client 1080p")
		var profile_file := FileAccess.open(out.path_join("profiles.jsonl"), FileAccess.WRITE)
		if need(profile_file != null, "W24 profile evidence file"):
			for sample: Dictionary in w24_samples:
				profile_file.store_line(JSON.stringify(sample, "", true, true))
			profile_file.close()
	write_json("perf-meta.json", meta)
	need(rows.size()>10 and game.snapshot().tick>=target_tick,"same real-clock tick interval achieved")
	need(not use_d or hook.mounted_total>0,"D mounted actual Grunt")
	print("GRUNT_LIVE_TIMED ",use_d," samples=",rows.size()-1," tick=",game.snapshot().tick)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	integrated = args.has("--enemy-clarity")
	if args.size()<4 or integrated == args.has("--stock-actor-art") or (integrated and (args.has("--r01-mounted") or args.has("--r01-clarity"))):
		push_error("Usage: -- output [scout|fixed|capture|timed] wave tick_limit (--enemy-clarity | --stock-actor-art) [--r01-mounted|--r01-clarity] [--r01-speed4]")
		quit(2)
		return
	w24_exact = args.has("--w24-exact-profile-evidence")
	if w24_exact and not need(args[1] == "timed" and not args.has("--r01-mounted") and not args.has("--r01-clarity") and _w24_registered() and OS.get_environment("VOID_W24_READY_PLAN_SHA256").length() == 64, "W24 requires readiness-approved complete 33-profile runtime and actual timed mode"):
		quit(2)
		return
	out=args[0]
	wave=int(args[2])
	var limit:=int(args[3])
	use_contact_sequence = args.has("--brute-contact")
	for arg in args:
		if arg.begins_with("--area="):
			area_id = StringName(arg.trim_prefix("--area="))
		elif arg.begins_with("--level="):
			fixture_level = int(arg.trim_prefix("--level="))
		elif arg.begins_with("--strength-percent="):
			fixture_str_percent = int(arg.trim_prefix("--strength-percent="))
		elif arg.begins_with("--contact-start="):
			use_contact_sequence = true
			extended_clocks = true
			contact_start = int(arg.trim_prefix("--contact-start="))
		elif arg.begins_with("--contact-segments="):
			use_contact_sequence = true
			extended_clocks = true
			var prior := 0
			for segment in arg.trim_prefix("--contact-segments=").split(",",false):
				var bounds := segment.split(":",false)
				if not need(bounds.size()==2 and bounds[0].is_valid_int() and bounds[1].is_valid_int(),
					"invalid capture segment "+segment):
					quit(2)
					return
				var first := int(bounds[0])
				var last := int(bounds[1])
				if not need(first>prior and first<=last and last<=limit,"overlapping/out-of-range segment"):
					quit(2)
					return
				contact_segments.append(Vector2i(first,last))
				prior = last
			if not need(not contact_segments.is_empty(),"empty capture segment list"):
				quit(2)
				return
			contact_start = contact_segments[0].x
	var authored := AreaCatalog.live().find(area_id)
	if not need(authored != null and authored.populated and fixture_level > 0 and fixture_str_percent>=0 and fixture_str_percent<=100 and wave <= authored.final_wave and (not use_contact_sequence or contact_start > 0 and contact_start <= limit), "known authored area/wave/clip range"):
		quit(2)
		return
	if wave==authored.boss_wave:
		boss_profile=authored.boss_id
	use_e=args.has("--r01-clarity")
	use_d=use_e or args.has("--r01-mounted")
	DirAccess.make_dir_recursive_absolute(out)
	if not disposable() or not need(wave>=1 and limit>0,"legal fixture parameters"):
		quit(2)
		return
	if use_d and not need(Mounted.load_candidate(),Mounted._error):
		quit(2)
		return
	if not await setup():
		quit(2)
		return
	if args[1]=="timed":
		if args.has("--r01-speed4"):
			need(game.set_time_scale(4).accepted,"game accepted 4x")
		await timed_pass(limit)
	elif args[1] in ["scout","fixed","capture","contact-clock"]:
		await explicit_pass(args[1],limit)
	else:
		need(false,"unknown mode")
	hook.queue_free()
	free_main()
	await process_frame
	print("GRUNT_LIVE_RESULT ", "FAIL" if failed else "PASS")
	quit(2 if failed else 0)
