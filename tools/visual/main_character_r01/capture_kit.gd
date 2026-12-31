extends "res://tools/visual/capture_campaign.gd"
## Exact legal items, real MvpGame equip commands and actual rendered kit.
## --logic-only permits headless structural checks, never emits PNGs.

const LiveRig := preload("res://game/presentation/characters/live/live_player_rig.gd")
const Wearables := preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")
const SLOT_ORDER := [&"helmet", &"chest", &"pants", &"gloves", &"boots", &"necklace", &"ring"]
const CLEARS := ["area_04", "area_05", "area_06"]
var family: StringName
var tier: int
var logic_only: bool
var ids: Dictionary = {}
var rows: Array[Dictionary] = []
var kit: LiveRig
var source_commit: String
var source_tree: String

func _run() -> void:
	source_commit = OS.get_environment("VOID_MC_SOURCE_COMMIT")
	source_tree = OS.get_environment("VOID_MC_SOURCE_TREE")
	var hex_re := RegEx.create_from_string("^[0-9a-f]{40}$")
	if hex_re.search(source_commit) == null or hex_re.search(source_tree) == null:
		_fail("Exact source commit/tree required from pinned runner.")
		return
	var args := OS.get_cmdline_user_args()
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	if args.size() not in [3,4] or not expected.is_absolute_path() or actual != expected or RegEx.create_from_string("^void-rebirth-test-[0-9a-f]{12}$").search(actual.get_file()) == null:
		_fail("Expected new isolated test namespace and OUT FAMILY TIER [--logic-only].")
		return
	logic_only = args.size() == 4 and args[3] == "--logic-only"
	if (args.size() == 4 and not logic_only) or (DisplayServer.get_name() == "headless" and not logic_only):
		_fail("Native framebuffer unavailable; explicit --logic-only required for headless.")
		return
	family = StringName(args[1])
	tier = int(args[2])
	if not V101ItemTemplate.weapon_families().has(family) or tier not in [1,2,3] or (tier == 1 and not V101ItemTemplate.TRIAL_FAMILIES.has(family)):
		_fail("Illegal family/tier.")
		return
	for path: String in [V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY, V101W2PlaytestPolicy.SAVE_DIRECTORY, ProfileSaveStore.V101_DIRECTORY, "user://saves/"]:
		if DirAccess.dir_exists_absolute(path) and not DirAccess.get_files_at(path).is_empty():
			_fail("Existing player save; refusing.")
			return
	out = args[0]
	if DirAccess.dir_exists_absolute(out) and not DirAccess.get_files_at(out).is_empty():
		_fail("Output must be empty.")
		return
	DirAccess.make_dir_recursive_absolute(out)
	if not _open() or not _stage_inventory():
		_fail("Legal catalog/save fixture failed.")
		return
	if not _equip(&"weapon") or not await _preview("bare", [], 1):
		_fail("Initial weapon or bare kit invalid.")
		return
	if not _equip(&"chest") or not await _preview("partial", [&"chest"], 1):
		_fail("Chest-only kit invalid.")
		return
	for slot: StringName in SLOT_ORDER:
		if slot != &"chest" and not _equip(slot):
			_fail("Equip rejected: " + String(slot))
			return
	for side: int in [1,-1]:
		if not await _preview("full-" + ("right" if side > 0 else "left"), SLOT_ORDER, side):
			_fail("Full kit mount mismatch.")
			return
	var before: Dictionary = game.get_read_model().equipment.duplicate(true)
	kit.free()
	kit = null
	_close()
	if not _open() or game.get_read_model().equipment != before or not await _preview("cold-reload", SLOT_ORDER, 1):
		_fail("Cold reload broke equipped identity/appearance.")
		return
	if not game.unequip(&"chest", game._v101.revision()).accepted:
		_fail("Chest unequip rejected.")
		return
	var remaining := SLOT_ORDER.duplicate()
	remaining.erase(&"chest")
	if not await _preview("chest-removed", remaining, 1):
		_fail("Stale chest on actual rig.")
		return
	kit.free()
	kit = null
	if not _equip(&"chest") or not await _combat():
		_fail("Actual combat/motion/contact gate failed.")
		return
	if not game.return_to_menu().accepted:
		_fail("Return to menu rejected.")
		return
	for slot: StringName in SLOT_ORDER:
		if not game.unequip(slot, game._v101.revision()).accepted:
			_fail("Unequip rejected: " + String(slot))
			return
	if not await _preview("all-wearables-removed", [], 1):
		_fail("Stale wearable on rebuilt rig.")
		return
	kit.free()
	kit = null
	_close()
	var file := FileAccess.open(out.path_join("evidence.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"source_commit":source_commit,"source_tree":source_tree,"family": family, "tier": tier, "mode": "LOGIC_ONLY" if logic_only else "NATIVE", "engine": Engine.get_version_info().string, "rows": rows}, "\t"))
	print("MAIN_CHARACTER_REVIEW_OK ", family, " T", tier, " ", rows.size())
	quit(0)

func _stage_inventory() -> bool:
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	var data := game._v101.snapshot()
	var items := V101ItemWireCodec.decode(data, catalog, diag)
	var hero := game._v101.selected_id()
	var row: Dictionary = data.characters[String(hero)]
	if items == null:
		return false
	if tier > 1:
		row.class_id = String(V101ItemTemplate.FAMILY_CLASSES[family])
		row.rank_id = "rank_1"
		row.level = 60
		row.exp = 0
		row.earned_attribute_points = AttributeAllocation.earned_for(60, AttributeAllocation.RANK_1)
		row.attribute_allocations = {"str": 40, "agi": 40, "int": 0, "vit": 40}
		row.unspent_attribute_points = row.earned_attribute_points - 120
		row.mastery_by_family = {}
		row.known_capstones = []
		row.learned_skills = {}
		row.skill_loadout = []
		row.skill_points = SkillPointLedger.earned_for(60, AttributeAllocation.RANK_1, CLEARS)
		row.world_progress.foundation_complete = true
		row.world_progress.area_unlocks = ["area_01","area_02","area_03","area_04","area_05","area_06"]
		for area_id: String in row.world_progress.area_unlocks:
			row.world_progress.areas[area_id] = {"next_wave": 30 if area_id == "area_01" else 21, "cleared": true, "boss_clears": 1}
	row.run_seed = 11
	# Admit fixtures only; all tested equip and unequip commands use MvpGame.
	var slots := SLOT_ORDER.duplicate()
	slots.push_front(&"weapon")
	for slot: StringName in slots:
		var template_id := V101RustEquipmentContent.template_id(family if slot == &"weapon" else slot, slot != &"weapon", tier)
		if tier == 1:
			template_id = V101W2TrialWeaponDefinitions.schema2_template_id(family) if slot == &"weapon" else V101W2WearableContent.template_id(slot)
		var template: V101ItemTemplate = catalog.get(template_id)
		if template == null:
			return false
		var main_rolls: Array[ItemRolledValue] = []
		for rule: ItemRollRule in template.main_roll_rules:
			if rule.quality_id == &"bronze":
				main_rolls.append(ItemRolledValue.create(&"", rule.stat_id, rule.kind, rule.minimum))
		items = items.stage_admit(hero, template_id, &"bronze", main_rolls, [], diag)
		if items == null:
			push_error(diag.summary())
			return false
		ids[slot] = items.inventory(hero).back()
	data.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	row.merge(V101ItemWireCodec.encode_location(items, hero), true)
	return diag.is_valid() and _reload(data)

func _equip(slot: StringName) -> bool:
	var accepted := game.equip(String(ids[slot]), game._v101.revision())
	return accepted.accepted and String(game.get_read_model().equipment.get(slot, {}).get("item_instance_id", "")) == String(ids[slot])

func _audit(rig: LiveRig, worn: Array) -> Dictionary:
	var equipment: Dictionary = game.get_read_model().equipment
	var body := rig.body_renderer()
	if rig.class_id != &"base" or rig.gear_entry(&"weapon").weapon_family != family:
		return {}
	var weapon_sprites: Array[Sprite2D] = []
	if family in V101W2WeaponVisuals.PAIRED_FAMILIES:
		weapon_sprites.assign(body.registered_glove_sprites())
	else:
		weapon_sprites.append(body.slingshot_fork() if family == &"slingshot" else body.registered_weapon_sprite())
	if weapon_sprites.size() != (2 if family in V101W2WeaponVisuals.PAIRED_FAMILIES else 1):
		return {}
	var registered := V101W2WeaponVisuals.registered_trial(V101W2WeaponVisuals.find_trial_look(rig.gear_entry(&"weapon").template_id, family, &"weapon"))
	if registered.is_empty():
		return {}
	var witness: Dictionary = {"equipment": equipment, "weapon_nodes": [], "wear_nodes": {}, "body_script": body.get_script().resource_path, "facing": rig.facing_direction(), "motion": rig.rendered_motion_id(), "actor_id":rig.actor_ref.actor_id, "generation":rig.actor_ref.generation,"pose":rig.current_pose,"run_weight":rig.run_weight()}
	for index: int in weapon_sprites.size():
		var sprite := weapon_sprites[index]
		if sprite == null or sprite.texture == null or not sprite.is_visible_in_tree():
			return {}
		var actual := sprite.texture as AtlasTexture
		var expected_region: Rect2 = registered.get("region", Rect2())
		if registered.has("parts"):
			expected_region = registered.parts[index].region
		elif family == &"slingshot":
			expected_region = Rect2(0,0,104,164)
		if actual == null or actual.atlas != registered.atlas or actual.region != expected_region:
			return {}
		witness.weapon_nodes.append(_sprite(sprite))
	for slot: StringName in SLOT_ORDER:
		var sprites := body.wearable_sprites(slot)
		var present := worn.has(slot)
		var visible_slot := Wearables.WORN_SLOTS.has(slot)
		if equipment.has(slot) != present:
			return {}
		if present and (String(equipment[slot].item_instance_id) != String(ids[slot]) or rig.gear_entry(slot).tier != tier):
			return {}
		var parts: Array = Wearables.parts(StringName(equipment[slot].template_id), tier, slot) if present and visible_slot else []
		if not present or not visible_slot:
			if sprites.any(func(s: Sprite2D) -> bool: return s.visible):
				return {}
			continue
		if sprites.size() != parts.size() or sprites.is_empty():
			return {}
		var observed: Array[Dictionary] = []
		for index: int in sprites.size():
			var sprite := sprites[index]
			var part: Dictionary = parts[index]
			if sprite.get_parent() != body.mount_node(part.mount) or not sprite.texture is AtlasTexture or sprite.texture.atlas != part.atlas or sprite.texture.region != part.region or sprite.offset != -Vector2(part.pivot) or sprite.z_index != int(part.z):
				return {}
			# The native far bracer uses a body-pass composition and is deliberately
			# occluded by paired weapon gauntlets. Record, never force its visibility.
			if not sprite.visible and not (part.part_id == "bracer_l" and family in V101W2WeaponVisuals.PAIRED_FAMILIES):
				return {}
			observed.append(_sprite(sprite))
		witness.wear_nodes[slot] = observed
	return witness

func _sprite(sprite: Sprite2D) -> Dictionary:
	var tex := sprite.texture as AtlasTexture
	return {"name": String(sprite.name), "parent": String(sprite.get_parent().name), "atlas": tex.atlas.resource_path if tex != null else sprite.texture.resource_path,
		"region": str(tex.region) if tex != null else "", "visible": sprite.visible, "position": str(sprite.position), "offset":str(sprite.offset), "scale": str(sprite.scale), "rotation": sprite.rotation_degrees, "z": sprite.z_index}

func _preview(label: String, worn: Array, side: int) -> bool:
	# Explicit presentation-only pose review against an authoritative menu read model.
	# No fake simulation event, no replacement body or weapon sprite.
	if not is_instance_valid(kit):
		kit = LiveRig.new()
		kit.configure(ActorRef.create(1,1), &"base")
		kit.set_typed_weapon_family(family)
		root.add_child(kit)
	kit.apply_equipment(game.get_read_model().equipment)
	kit.show()
	main.hide()
	kit.position = Vector2(960, 755)
	kit.set_display_scale(3.0)
	kit.restore_current_facing(Vector2(side,0))
	kit.preview_pose(&"idle")
	kit.set_process(false)
	for i: int in 12:
		kit._process(1.0/60.0)
	var proof := _audit(kit, worn)
	var ok := not proof.is_empty()
	if ok:
		proof.kind = "PRESENTATION_ONLY"
		ok = await _record(label, proof)
	if ok and label.begins_with("full-"):
		kit.preview_pose(&"run")
		for i: int in 12:
			kit._process(1.0/60.0)
		proof = _audit(kit, worn)
		ok = not proof.is_empty()
		if ok:
			proof.kind = "PRESENTATION_ONLY"
			ok = await _record(label + "-run", proof)
	kit.hide()
	main.show()
	return ok

func _combat() -> bool:
	var destination := &"area_01" if tier == 1 else &"area_04"
	if not game.select_area(destination).accepted or not game.start_run(game._v101.revision()).accepted:
		return false
	game.clock().set_process(false)
	var view = main.get("_arena_view")
	var seen: Dictionary = {}
	var release_required: bool = family in V101W2WeaponVisuals.SHOOTER_FAMILIES or V101ItemTemplate.FAMILY_CLASSES[family] == &"wizard"
	for i: int in 1800:
		var result := game.step()
		if result == null:
			return false
		view.present_frame(1.0)
		var rig := view.get("_player_rig") as LiveRig
		if rig == null:
			continue
		rig.set_process(false)
		rig._process(1.0/60.0)
		if not seen.has("idle") and rig.current_pose == PlayerRig.Pose.IDLE:
			if not await _game_record("idle", rig, result.tick, null):
				return false
			seen.idle = true
		if not seen.has("run") and rig.run_weight() > 0.5:
			if not await _game_record("run", rig, result.tick, null):
				return false
			seen.run = true
		for event: SimEvent in result.events:
			if not event.actor.equals(rig.actor_ref) or event.origin_family_id != family:
				continue
			var label := ""
			if event.type == SimEvent.ATTACK_HIT:
				label = "contact"
			elif event.type == SimEvent.PROJECTILE_RELEASED:
				label = "release"
			if not label.is_empty() and not seen.has(label):
				if not await _game_record(label, rig, result.tick, event):
					return false
				seen[label] = true
		if seen.has("idle") and seen.has("contact") and (not release_required or seen.has("release")):
			# Ranged AI can legitimately stand still in the selected real route. The
			# separate pose-only run witnesses remain explicit, never fake movement.
			if seen.has("run") or (release_required and i >= 600):
				if not seen.has("run"):
					rows.append({"stage": "actual-run", "kind": "NOT_OBSERVED", "reason": "No qualifying gait weight in natural ranged route", "tick": result.tick})
				return true
		if i % 30 == 0:
			await process_frame
	print("ACTUAL_COVERAGE ", family, " ", seen)
	return false

func _game_record(label: String, rig: LiveRig, tick: int, event: SimEvent) -> bool:
	var proof := _audit(rig, SLOT_ORDER)
	if proof.is_empty():
		return false
	proof.kind = "ACTUAL_GAME"
	proof.tick = tick
	proof.attempt = game.session.attempt_id()
	if event != null:
		proof.event = {"id": event.event_id, "tick": event.tick, "action": String(event.action_def_id), "family": String(event.origin_family_id), "type": String(event.type), "actor": event.actor.actor_id,"generation":event.actor.generation,"attempt":event.attempt_id,"sequence":event.action_sequence, "damage": event.applied_damage}
	return await _record("actual-" + label, proof)

func _record(label: String, proof: Dictionary) -> bool:
	proof.stage = label
	if not logic_only:
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.get_size() != Vector2i(1920,1080):
			return false
		var path := out.path_join(label + ".png")
		if image.save_png(path) != OK:
			return false
		proof.sha256 = FileAccess.get_sha256(path)
	rows.append(proof)
	return true
