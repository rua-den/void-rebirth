extends "res://tools/visual/main_character_r01/capture_kit.gd"
## Single Warrior Sword T2 review. Candidate body mounted only for a captured
## native frame on the real live rig, using its already committed gear, actual
## solved control pose, original wrist/weapon transforms and normal camera.
## Original rig remains the event/trail owner; no runtime integration.
const LabBody := preload("res://tools/visual/main_character_r01/lab_a/review_body.gd")
var fit: Dictionary
var source_pixels: Image
var manifest_sha: String
var atlas_sha: String
var mixed_boot: StringName
var is_local_diagnostic: bool
var guards: Dictionary
var guard_pixels: Image
var guard_manifest_sha: String
var guard_atlas_sha: String
var control_only: bool
var authority_rows: Array= []
var receipts: Array[Dictionary]= []

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<3 or args[1]!="sword" or args[2]!="2":
		_fail("Only Warrior Sword Tier II Lab A.")
		return
	var mpath:=OS.get_environment("VOID_MC_LAB_A_MANIFEST")
	var apath:=OS.get_environment("VOID_MC_LAB_A_ATLAS")
	manifest_sha=OS.get_environment("VOID_MC_LAB_A_MANIFEST_SHA")
	atlas_sha=OS.get_environment("VOID_MC_LAB_A_ATLAS_SHA")
	var pin:=RegEx.create_from_string("^[a-f0-9]{64}$")
	if pin.search(manifest_sha)==null or pin.search(atlas_sha)==null or not FileAccess.file_exists(mpath) or not FileAccess.file_exists(apath) or FileAccess.get_sha256(mpath)!=manifest_sha or FileAccess.get_sha256(apath)!=atlas_sha:
		_fail("Lab A requires externally reviewed original source digests.")
		return
	var m: Variant=JSON.parse_string(FileAccess.get_file_as_string(mpath))
	if not m is Dictionary or m.get("schema")!="main-character-r05-source-articulated-boots-review-only-v1" or m.get("R05_atlas_sha256")!=atlas_sha:
		_fail("Unsupported or mismatched R05 source.")
		return
	fit=m
	source_pixels=Image.load_from_file(apath)
	if source_pixels==null or source_pixels.is_empty():
		_fail("Invalid R05 source atlas.")
		return
	var gpath:=OS.get_environment("VOID_MC_LAB_A_GUARD_MANIFEST")
	var gapath:=OS.get_environment("VOID_MC_LAB_A_GUARD_ATLAS")
	if not gpath.is_empty() or not gapath.is_empty():
		guard_manifest_sha=OS.get_environment("VOID_MC_LAB_A_GUARD_MANIFEST_SHA")
		guard_atlas_sha=OS.get_environment("VOID_MC_LAB_A_GUARD_ATLAS_SHA")
		if pin.search(guard_manifest_sha)==null or pin.search(guard_atlas_sha)==null or not FileAccess.file_exists(gpath) or not FileAccess.file_exists(gapath) or FileAccess.get_sha256(gpath)!=guard_manifest_sha or FileAccess.get_sha256(gapath)!=guard_atlas_sha:
			_fail("R06 source candidate requires its own independent pins.")
			return
		var g: Variant=JSON.parse_string(FileAccess.get_file_as_string(gpath))
		if not g is Dictionary or g.get("R05_source_atlas_sha256")!=atlas_sha or g.get("R06_guard_atlas_sha256")!=guard_atlas_sha:
			_fail("Incorrect R06 lineage.")
			return
		guards=g
		guard_pixels=Image.load_from_file(gapath)
		if guard_pixels==null or guard_pixels.is_empty():
			_fail("Invalid R06 source atlas.")
			return
	is_local_diagnostic=OS.get_environment("VOID_MC_LAB_A_LOCAL_DIAGNOSTIC")=="1"
	control_only=OS.get_environment("VOID_MC_LAB_A_CONTROL_ONLY")=="1"
	if is_local_diagnostic and not args.has("--logic-only"):
		_fail("Uncommitted local diagnostic cannot produce native proof.")
		return
	await super._run()

func _stage_inventory() -> bool:
	if not super._stage_inventory():
		return false
	# One legal Tier I boot pair to demonstrate fallback/mixed gear, not
	# a candidate applied to the wrong tier. Same admitted inventory owner.
	var diag:=ValidationResult.new()
	var catalog:=V101W2PlaytestPolicy.create_reward_kit(diag,true).catalog(diag)
	var data:=game._v101.snapshot()
	var owner:=V101ItemWireCodec.decode(data,catalog,diag)
	var hero:=game._v101.selected_id()
	if owner==null:
		return false
	var id:=V101W2WearableContent.template_id(&"boots")
	var template: V101ItemTemplate=catalog.get(id)
	var rolls: Array[ItemRolledValue]=[]
	for rule: ItemRollRule in template.main_roll_rules:
		if rule.quality_id==&"bronze":
			rolls.append(ItemRolledValue.create(&"",rule.stat_id,rule.kind,rule.minimum))
	owner=owner.stage_admit(hero,id,&"bronze",rolls,[],diag)
	if owner==null:
		return false
	mixed_boot=owner.inventory(hero).back()
	data.merge(V101ItemWireCodec.encode_item_fields(owner,diag),true)
	data.characters[String(hero)].merge(V101ItemWireCodec.encode_location(owner,hero),true)
	return diag.is_valid() and _reload(data)

func _preview(label: String,worn: Array,side: int) -> bool:
	if not await super._preview(label,worn,side):
		return false
	if label.begins_with("full-"):
		# Exact sampled authored run cycle, not simulated gameplay movement.
		kit.show()
		main.hide()
		kit.preview_pose(&"run")
		for i: int in 12:
			kit._process(1.0/60.0)
		for phase: int in 12:
			kit.set("_phase",float(phase)/12.0)
			kit.call("_apply_pose")
			var evidence:=_audit(kit,worn)
			if evidence.is_empty():
				return false
			evidence.kind="PRESENTATION_ONLY"
			evidence.run_phase=float(phase)/12.0
			evidence.sample_note="Actual stock lock run-phase sample, no gameplay event"
			if not await _record("%s-run-phase-%02d" % [label,phase],evidence):
				return false
		# Reference display scale .32 (1.6 * original 0.2 logical renderer).
		kit.set_display_scale(1.6)
		kit.preview_pose(&"idle")
		for i: int in 12:
			kit._process(1.0/60.0)
		var ref:=_audit(kit,worn)
		if ref.is_empty():
			return false
		ref.kind="PRESENTATION_ONLY"
		ref.reference_scale=0.32
		if not await _record(label+"-reference-032",ref):
			return false
		kit.set_display_scale(3.0)
		kit.hide()
		main.show()
	if label=="full-right":
		if not game.unequip(&"boots",game._v101.revision()).accepted:
			return false
		var no_boots:=worn.duplicate()
		no_boots.erase(&"boots")
		if not await super._preview("boots-removed",no_boots,1):
			return false
		if not game.equip(String(mixed_boot),game._v101.revision()).accepted:
			return false
		if not await _mixed_preview():
			return false
		if not _equip(&"boots"):
			return false
	return true

func _mixed_preview() -> bool:
	var equipment: Dictionary=game.get_read_model().equipment
	kit.apply_equipment(equipment)
	kit.show()
	main.hide()
	kit.preview_pose(&"idle")
	for i: int in 12:
		kit._process(1.0/60.0)
	var entry:=kit.gear_entry(&"boots")
	var body:=kit.body_renderer()
	var parts:=Wearables.parts(entry.template_id,1,&"boots")
	var sprites:=body.wearable_sprites(&"boots")
	if entry.tier!=1 or String(equipment.boots.item_instance_id)!=String(mixed_boot) or parts.size()!=sprites.size():
		return false
	var nodes: Array[Dictionary]=[]
	for i: int in parts.size():
		var sprite: Sprite2D=sprites[i]
		if sprite.get_parent()!=body.mount_node(parts[i].mount) or not sprite.visible or sprite.texture.atlas!=parts[i].atlas or sprite.texture.region!=parts[i].region:
			return false
		nodes.append(_sprite(sprite))
	var evidence: Dictionary={"kind":"PRESENTATION_ONLY","equipment":equipment,"mixed_tier":true,"stock_boot_nodes":nodes,"motion":kit.rendered_motion_id(),"actor_id":kit.actor_ref.actor_id,"facing":kit.facing_direction()}
	var ok:=await _record("mixed-tier1-boots",evidence)
	kit.hide()
	main.show()
	return ok

func _ref(r: ActorRef) -> Array:
	return [r.generation,r.actor_id]

func _xy(p: Vector2) -> Array:
	return [p.x,p.y]

func _snapshot_row() -> Array:
	var snapshot:=game.snapshot()
	var actors: Array=[]
	for e: CombatantSnapshot in snapshot.actors:
		var a:=e.actor
		actors.append([_ref(a.actor),String(a.definition_id),String(a.character_id),_xy(a.position),a.hp,a.max_hp,a.move_speed_units_per_second,int(e.team),e.radius,e.attack_range,e.attack_interval_ticks,e.cooldown_ticks,_ref(e.target),_xy(e.facing),String(e.elite_affix),e.summon_due_tick,e.mark_until,e.charge_until,e.refund_tick,e.blink_tick,_xy(e.blink_from),e.travel_tick,_xy(e.travel_from)])
	return [snapshot.generation,snapshot.tick,snapshot.running,actors]

func _event_row(e: SimEvent) -> Array:
	return [e.attempt_id,String(e.character_id),e.event_id,e.tick,String(e.type),_ref(e.actor),_ref(e.other_actor),e.amount,e.applied_damage,e.killed,e.critical,_xy(e.death_position),e.typed,e.action_sequence,e.impact_index,String(e.action_def_id),String(e.origin_family_id),String(e.action_category),String(e.delivery_kind),e.start_tick,e.release_tick,e.end_tick,e.planned_impact_ticks,String(e.miss_reason),e.mastery_secondary,e.rampage_extensions,e.frenzy_fork,e.projectile_continues]

func _combat() -> bool:
	# Same real fixture/route and stock view authorities as capture_kit,
	# with an explicit bounded recovery witness and read-only trace.
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.get("type") in ["enemy_reward","wave_completed","conquest_completed","run_failed","level_up"]:
			receipts.append(event.duplicate(true)))
	if not game.select_area(&"area_04").accepted or not game.start_run(game._v101.revision()).accepted:
		return false
	game.clock().set_process(false)
	var view=main.get("_arena_view")
	var seen: Dictionary={}
	var contact_tick: int=-1
	for i: int in 1800:
		var result:=game.step()
		if result==null:
			return false
		authority_rows.append([result.tick,_snapshot_row(),result.events.map(_event_row),game.director.run.wave,int(game.director.run.phase),str(game.get("_loot_rng").state)])
		view.present_frame(1.0)
		var rig:=view.get("_player_rig") as LiveRig
		if rig==null:
			continue
		rig.set_process(false)
		rig._process(1.0/60.0)
		if not seen.has("idle") and rig.current_pose==PlayerRig.Pose.IDLE:
			if not await _game_record("idle",rig,result.tick,null):
				return false
			seen.idle=true
		if not seen.has("run") and rig.run_weight()>0.5:
			if not await _game_record("run",rig,result.tick,null):
				return false
			seen.run=true
		for event: SimEvent in result.events:
			if event.actor.equals(rig.actor_ref) and event.origin_family_id==family and event.type==SimEvent.ATTACK_HIT and not seen.has("contact"):
				if not await _game_record("contact",rig,result.tick,event):
					return false
				seen.contact=true
				contact_tick=result.tick
		if seen.has("idle") and seen.has("run") and seen.has("contact") and result.tick>=contact_tick+8 and rig.current_pose in [PlayerRig.Pose.RUN,PlayerRig.Pose.IDLE] and rig.resolved_action_pose_time()<0.0:
			if not await _game_record("recovery",rig,result.tick,null):
				return false
			var runtime:=game._v101
			game.profile_store.wait_async()
			var row:=runtime.selected_row()
			var selected: Dictionary={}
			for field: String in ["character_id","class_id","rank_id","level","exp","wallet","world_progress","reward_claim_ids","attribute_allocations","earned_attribute_points","unspent_attribute_points","equipment","inventory","collection","skill_points","learned_skills","skill_loadout"]:
				if row.has(field):
					selected[field]=row[field]
			var summary: Dictionary={"selected":selected,"item_instances":runtime.snapshot().get("item_instances",{}),"receipts":receipts,"wave":game.director.run.wave,"phase":int(game.director.run.phase),"attempt":game.director.run.attempt_id,"tick":game.snapshot().tick,"loot_rng":str(game.get("_loot_rng").state),"ticks":authority_rows}
			var file:=FileAccess.open(out.path_join("authority.json"),FileAccess.WRITE)
			file.store_string(JSON.stringify(summary,"",true,true))
			return true
		if i%30==0:
			await process_frame
	return false

func _matrix_equal(a: Transform2D,b: Transform2D) -> bool:
	return a.origin.distance_to(b.origin)<=0.0001 and a.x.distance_to(b.x)<=0.00001 and a.y.distance_to(b.y)<=0.00001

func _record(label: String,proof: Dictionary) -> bool:
	var rig: LiveRig=kit if proof.kind=="PRESENTATION_ONLY" else main.get("_arena_view").get("_player_rig")
	if rig==null:
		return false
	var old:=rig.body_renderer()
	# Exact stock pose from the real live rig. Keep JSON values detached;
	# never set/modify this solved pose. Both arms compare these snapshots.
	proof.stock_pose=rig.rendered_pose().duplicate(true)
	proof.stock_height=rig.body_height()
	proof.stock_display_scale=rig.display_scale
	if control_only:
		proof.lab_a={"scope":"STOCK_CONTROL_SAME_FIXTURE", "stock_geometry":true}
		return await super._record(label,proof)
	var shell:=LabBody.new()
	if not shell.configure_fit(fit,source_pixels,proof.equipment):
		shell.free()
		return false
	if guard_pixels!=null and not shell.configure_guards(guards,guard_pixels):
		shell.free()
		return false
	# Same live parent/scale/pose/facing; no replacement of rig._body and
	# no second action recipient. The source renderer remains the real
	# authority, hidden only during this scoped native review frame.
	shell.transform=old.transform
	rig.add_child(shell)
	shell.apply_looks(rig.get("_gear"))
	shell.set_facing_left(bool(old.get("_left")))
	shell.sample_equipment(rig.rendered_pose(),String(rig.get("_render_gear")),0.0)
	var parity:=_parity(old,shell)
	if parity.is_empty():
		shell.free()
		return false
	var previously_visible:=old.visible
	old.hide()
	shell.show()
	proof.lab_a={"scope":"LOCAL_UNCOMMITTED_DIAGNOSTIC" if is_local_diagnostic else ("LOGIC_ONLY_REVIEW_STOCK_GEOMETRY" if logic_only else "NATIVE_REVIEW_ONLY_STOCK_GEOMETRY"),
		"manifest_sha":manifest_sha,"atlas_sha":atlas_sha,"guard_manifest_sha":guard_manifest_sha,"guard_atlas_sha":guard_atlas_sha,"stock_geometry":true,"candidate":shell.proof(),"parity":parity,
		"stock_height":rig.body_height(),"stock_display_scale":rig.display_scale,"stock_body_hidden":not old.visible,"candidate_visible":shell.visible}
	# All candidate slot/mask/fit data stays in an explicitly distinct lab
	# receipt; never call the stock matrix validator on these extra stages.
	var ok:=await super._record(label,proof)
	old.visible=previously_visible
	shell.free()
	proof.lab_a.restored=old.visible==previously_visible
	return ok and proof.lab_a.restored

func _parity(old: Node2D,shell: Node2D) -> Dictionary:
	var old_bones: Dictionary=old.get("_bones")
	var new_bones: Dictionary=shell.get("_bones")
	if old_bones.size()!=15 or new_bones.size()!=15 or old.get_mount_ids().size()!=17 or shell.get_mount_ids().size()!=17 or old.get_pose_data()!=shell.get_pose_data():
		return {}
	for key: String in old_bones:
		if not new_bones.has(key) or not _matrix_equal(old_bones[key].global_transform,new_bones[key].global_transform):
			return {}
	for key: String in old.get_mount_ids():
		var m_old: Node2D=old.mount_node(key)
		var m_new: Node2D=shell.mount_node(key)
		if m_old==null or m_new==null or not _matrix_equal(m_old.global_transform,m_new.global_transform):
			return {}
	var original: Sprite2D=old.registered_weapon_sprite()
	var copy: Sprite2D=shell.registered_weapon_sprite()
	if original==null or copy==null or not original.texture is AtlasTexture or not copy.texture is AtlasTexture:
		return {}
	if original.texture.atlas!=copy.texture.atlas or original.texture.region!=copy.texture.region or original.offset!=copy.offset or original.texture_filter!=copy.texture_filter or not _matrix_equal(original.global_transform,copy.global_transform):
		return {}
	if not _matrix_equal(old.weapon_node().global_transform,shell.weapon_node().global_transform):
		return {}
	var tip_old: Vector2=old.to_global(old.get_weapon_tip())
	var tip_new: Vector2=shell.to_global(shell.get_weapon_tip())
	if tip_old.distance_to(tip_new)>0.0001:
		return {}
	for at: Vector2 in [Vector2(118,0),Vector2(62,0)]:
		if old.weapon_node().to_global(at).distance_to(shell.weapon_node().to_global(at))>0.0001:
			return {}
	return {"all_15_bones":true,"all_17_mounts":true,"actual_solved_pose":true,"same_both_hands":true,
		"same_sprite_texture_region_offset_basis_filter":true,"same_tip":true,"same_trail_118_62":true}
