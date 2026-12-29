extends SceneTree
## Native Rank I encounter review on the real main scene, stock actors and real combat events.
## Use a new XDG_DATA_HOME containing "scratchpad"; never opens a player's existing profile.
## Usage: godot --path . --resolution 1280x720 -s tools/visual/capture_campaign.gd -- <out>
## The fixture seeds cleared maps and wave checkpoints, applies one phase-II hit and
## refills player health during that staged boss shot so both attacks can be inspected.
## It does not demonstrate progression, natural damage, or boss balance.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
var area := &"area_04"
var abbey: bool = false
var rust: bool = false
var main: Control
var game: MvpGame
var out: String
var captures: Array[String] = []


class NativeRoute extends "res://game/presentation/mvp/mvp_main.gd":
	# Tool flags/output are not player launch arguments. Use the normal native route.
	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray()
	func _launch_engine_args() -> PackedStringArray:
		return PackedStringArray()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var user_root := ProjectSettings.globalize_path("user://")
	if args.size() not in [1, 2] or DisplayServer.get_name() == "headless" or not user_root.contains("scratchpad"):
		_fail("Requires native renderer, output directory and isolated scratchpad data home.")
		return
	if DirAccess.dir_exists_absolute(V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY):
		_fail("Use a new scratchpad profile.")
		return
	if args.size() == 2:
		if args[1] not in ["area_04","area_05","area_06"]:
			_fail("Unknown capture destination.")
			return
		area = StringName(args[1])
	abbey = area == &"area_05"
	rust = area == &"area_06"
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	AudioServer.set_bus_mute(0, true)
	if not _open():
		_fail("Product entry failed.")
		return
	var family := &"slingshot" if abbey or rust else &"sword"
	var target_template := "w2_trial_v2_" + String(family)
	var starter := &""
	for key: String in game._v101.snapshot()["item_instances"]:
		var owned := game._v101.item(StringName(key))
		if owned != null and String(owned.template_id()) == target_template:
			starter = StringName(key)
			break
	if starter == &"" or not game.equip(starter, game._v101.revision()).accepted:
		_fail("Requested trial family could not be equipped.")
		return
	var data := game._v101.snapshot()
	var row: Dictionary = data.characters[String(game._v101.selected_id())]
	row.level = 30
	row.run_seed = 11
	row.earned_attribute_points = AttributeAllocation.earned_for(30, AttributeAllocation.BASE)
	row.attribute_allocations = {"str": 72, "agi": 0, "int": 0, "vit": 73}
	row.unspent_attribute_points = 0
	var world: Dictionary = row.world_progress
	world.foundation_complete = true
	world.area_unlocks = ["area_01", "area_02", "area_03"]
	for id: String in world.area_unlocks:
		world.areas[id] = {"next_wave": 30 if id == "area_01" else 21, "cleared": true, "boss_clears": 1}
	if not _reload(data):
		_fail("Could not materialize prior-area fixture.")
		return
	var offer := game.request_first_advancement(game._v101.selected_id(), &"archer" if abbey or rust else &"warrior", game._v101.revision())
	if not offer.accepted or not game.confirm_first_advancement(int(offer.action_id)).accepted:
		_fail("Promotion rejected.")
		return
	if abbey or rust:
		data = game._v101.snapshot()
		row = data.characters[String(game._v101.selected_id())]
		row.level = 55 if rust else 40
		row.exp = 0
		row.earned_attribute_points = AttributeAllocation.earned_for(int(row.level), AttributeAllocation.RANK_1)
		row.attribute_allocations = {"str": 0, "agi": 107, "int": 0, "vit": int(row.earned_attribute_points)-107}
		row.unspent_attribute_points = 0
		row.world_progress.areas.area_04 = {"next_wave": 21, "cleared": true, "boss_clears": 1}
		row.skill_points = SkillPointLedger.earned_for(40, AttributeAllocation.RANK_1, ["area_04"])
		if not row.world_progress.area_unlocks.has("area_05"):
			row.world_progress.area_unlocks.append("area_05")
		if rust:
			row.world_progress.areas.area_05 = {"next_wave":21,"cleared":true,"boss_clears":1}
			row.skill_points = SkillPointLedger.earned_for(55,AttributeAllocation.RANK_1,["area_04","area_05"])
			if not row.world_progress.area_unlocks.has("area_06"):
				row.world_progress.area_unlocks.append("area_06")
			if not _stage_rust_gear(data,row):
				_fail("Rust armor/weapon preview rejected by the real item rules.")
				return
		if not _reload(data):
			_fail("Could not materialize preceding area clear(s).")
			return
	if rust:
		var equipped: Dictionary = game.get_read_model().get("equipment",{})
		for key: String in ["weapon","ring"]:
			if int(equipped.get(key,{}).get("tier",-1)) != 3:
				_fail("Cold reload did not restore Tier III to " + key)
				return
		print("RUST_CAPTURE_GEAR ",equipped.weapon.template_id," + ",equipped.ring.template_id)
	if not game.select_area(area).accepted:
		_fail("Requested destination not selectable.")
		return
	await _frames(4)
	var scroll := main.find_child("WorldScroll", true, false) as ScrollContainer
	var card := main.find_child("Area_" + String(area), true, false) as Button
	if card == null or card.disabled:
		_fail("No enabled card for the selected destination.")
		return
	if scroll != null:
		scroll.ensure_control_visible(card)
	await _shot("picker")
	var ordinary := 14 if rust else (8 if abbey else 4)
	for wave: int in [ordinary, 10, 21]:
		data = game._v101.snapshot()
		data.characters[String(game._v101.selected_id())].world_progress.areas[String(area)].next_wave = wave
		if not _reload(data) or not game.select_area(area).accepted:
			_fail("Could not stage wave %d." % wave)
			return
		if not game.start_run(game._v101.revision()).accepted or game.director.run.wave != wave:
			_fail("Wave mismatch: %d." % wave)
			return
		game.clock().set_process(false)
		var shot_at := -1
		var stage := ""
		var phase_hit := false
		var orb_sequence := -1
		var rivet_sequence := -1
		for i in 5000:
			if wave == 21 and (phase_hit or abbey or rust) and i % 20 == 0:
				var hero := game.session.host().actor_state(game.director.player)
				if hero != null and hero.is_alive():
					hero.heal(hero.max_hp())
			var result := game.step()
			if result == null:
				break
			main.get("_arena_view").present_frame(1.0)
			var stock_ordinary := not abbey and not rust and wave == 4 and i > 180 and result.tick % 30 == 0 and game.snapshot().actors.size() >= 3
			var abbey_ordinary := abbey and wave == ordinary and i > 110 and result.tick % 6 == 0 and game.director.run.wave == ordinary and _has_formation()
			var rust_ordinary := rust and wave == ordinary and game.director.run.wave == ordinary and i > 90 and _has_live(&"turret") and (_has_live(&"charger") or _has_live(&"riveter") or _has_live(&"vent_keeper") or _has_live(&"brute"))
			if stock_ordinary or abbey_ordinary or rust_ordinary:
				await _shot("ordinary")
				break
			for event: SimEvent in result.events:
				if rust and stage == "phase1" and rivet_sequence >= 0 and event.action_sequence == rivet_sequence and event.type in [SimEvent.ATTACK_HIT,SimEvent.ACTION_MISSED]:
					# If the caster retires or the shot lands, wait for another real flight.
					shot_at = -1
					stage = ""
					rivet_sequence = -1
				if rust and wave == 21 and shot_at < 0 and game.director.boss_driver.phase() == 1 \
						and event.type == SimEvent.PROJECTILE_RELEASED and event.action_def_id == &"v101_turret_attack" \
						and not "phase1" in captures and _has_live(&"gearwright") and _has_live(&"turret"):
					stage = "phase1"
					rivet_sequence = event.action_sequence
					shot_at = result.tick + 22 # At 240 units/s the rivet clears the turret silhouette.
				if abbey and wave == 21 and event.type == SimEvent.PROJECTILE_RELEASED and event.action_def_id == &"v101_abbess_of_tides_attack" and not "phase1" in captures and _has_live(&"totem"):
					# The current authoritative projectile + the summoned healing source both matter.
					orb_sequence = event.action_sequence
					break
				if event.type != SimEvent.ACTION_STARTED or event.area_shape == null or shot_at >= 0:
					continue
				match String(event.action_def_id):
					"v101_coal_warden_ash_strike", "v101_drowned_prior_bell", "v101_iron_bailiff_vent":
						if not "miniboss" in captures:
							stage = "miniboss"
					"v101_iron_bailiff_charge":
						if rust and wave == 10 and "miniboss" in captures:
							stage = "charge"
					"v101_ember_khan_charge":
						if not "phase1" in captures:
							stage = "phase1"
					"v101_ember_khan_storm", "v101_abbess_of_tides_tidal_wave", "v101_gearwright_overheat":
						stage = "phase2"
				if stage != "":
					shot_at = result.tick + 18
			if abbey and wave == 21 and orb_sequence >= 0 and not "phase1" in captures:
				var frame_state := game.session.snapshot(true)
				var segment := frame_state.guided_projectiles.get(orb_sequence, PackedVector2Array()) as PackedVector2Array
				if segment.size() == 2:
					for body: CombatantSnapshot in frame_state.actors:
						if body.actor.definition_id == &"abbess_of_tides" and segment[1].distance_to(body.actor.position) >= 96.0:
							stage = "phase1"
							shot_at = result.tick
							orb_sequence = -1
							break
			if rust and "phase2" in captures and not "exposed" in captures and bool(game.get_read_model().get("boss",{}).get("exposed",false)):
				stage = "exposed"
				shot_at = result.tick
			if shot_at >= 0 and result.tick >= shot_at:
				print("CAMPAIGN_CAPTURE area=", String(area), " wave=", wave, " tick=", result.tick, " stage=", stage)
				await _shot(stage)
				if stage != "phase1" and not (rust and stage in ["phase2", "miniboss"]):
					break
				shot_at = -1
				stage = ""
			if rust and wave == 10 and "miniboss" in captures and (game.director.run.wave != 10 or i > 900):
				break # An optional real charge view never substitutes for the named miniboss.
			if wave == 21 and "phase1" in captures and not phase_hit:
				for unit: CombatantSnapshot in game.snapshot().actors:
					if unit.actor.definition_id == (&"gearwright" if rust else (&"abbess_of_tides" if abbey else &"ember_khan")):
						var ref := unit.actor.actor
						var state := game.session.host().actor_state(ref)
						state.apply_damage(DamageRequest.create_v101(game.director.player, ref,
							StatBlock.create(1, int(state.max_hp() * 0.46), 0), DamageRequest.PHYSICAL, StatRegistry.BPS))
						phase_hit = true
			if i % 50 == 0:
				await process_frame
		if not game.return_to_menu().accepted:
			_fail("Menu return rejected after wave %d." % wave)
			return
	_close()
	var expected := ["picker", "ordinary", "miniboss", "phase1", "phase2"]
	if rust:
		expected.append("exposed")
	var required_captures := captures.duplicate()
	required_captures.erase("charge")
	if required_captures != expected:
		_fail("Missing expected capture(s): %s" % str(captures))
		return
	print("CAMPAIGN_CAPTURE_OK ", DisplayServer.window_get_size(), " ", captures)
	quit(0)


## Validate and mount two real Rust Tier III templates through the inventory rules.
## These two staged pickups are for the native illustration, not earned-refit evidence.
func _stage_rust_gear(data: Dictionary, row: Dictionary) -> bool:
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag,true).catalog(diag)
	var items := V101ItemWireCodec.decode(data,catalog,diag)
	var hero := game._v101.selected_id()
	for id: StringName in [V101RustEquipmentContent.template_id(&"slingshot",false,3), V101RustEquipmentContent.template_id(&"ring",true,3)]:
		if not catalog.has(id):
			return false
		var rolls: Array[ItemRolledValue] = []
		for rule: ItemRollRule in (catalog[id] as V101ItemTemplate).main_roll_rules:
			if rule.quality_id == &"bronze":
				rolls.append(ItemRolledValue.create(&"",rule.stat_id,rule.kind,floori((rule.minimum+rule.maximum)*0.5)))
		items = items.stage_admit(hero,id,&"bronze",rolls,[],diag)
		if items == null:
			return false
		items = items.stage_equip(hero,items.inventory(hero).back(),&"archer",AttributeAllocation.RANK_1,55,true,diag)
		if items == null:
			return false
	data.merge(V101ItemWireCodec.encode_item_fields(items,diag),true)
	row.merge(V101ItemWireCodec.encode_location(items,hero),true)
	return diag.is_valid()


## Require a live ordinary protected unit, not a lone shrine in a later wave.
func _has_formation() -> bool:
	var actors := game.snapshot().actors
	for body: CombatantSnapshot in actors:
		if body.actor.definition_id != &"totem" or body.actor.hp <= 0:
			continue
		for other: CombatantSnapshot in actors:
			if other.team != body.team or other.actor.definition_id == &"totem" or other.actor.hp <= 0:
				continue
			if TargetSelector.within_reach(body.actor.position, other.actor.position, AreaBossContent.heal_radius(&"totem")):
				return true
	return false


func _has_live(id: StringName) -> bool:
	for body: CombatantSnapshot in game.snapshot().actors:
		if body.actor.definition_id == id and body.actor.hp > 0:
			return true
	return false


func _open() -> bool:
	main = MAIN.instantiate()
	main.set_script(NativeRoute)
	root.add_child(main)
	game = main.get("_game")
	if game == null or not main.get("_profile_ready"):
		return false
	main.set_process(false)
	game.async_boundary_checkpoint = false
	game.clock().set_process(false)
	return true


func _reload(data: Dictionary) -> bool:
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(data))
	if not saved.succeeded():
		push_error(saved.diagnostics.summary())
		return false
	_close()
	return _open()


func _close() -> void:
	main.set("_quit_checkpointed", true)
	game.profile_store.wait_async()
	game.session.dispose()
	main.free()
	main = null
	game = null


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _shot(label: String) -> void:
	main.call("_update_dynamic_hud", game.get_read_model())
	if label in ["phase1", "phase2", "exposed"]:
		var boss_label: Label = main.get("_hud_controls").get("boss_hp_label")
		var wanted := "WAR CHARGE" if label == "phase1" else "EMBER STORM"
		if abbey:
			wanted = "ABBESS OF TIDES" if label == "phase1" else "TIDAL WAVE"
		if rust:
			wanted = "EXPOSED +30%" if label == "exposed" else ("OVERHEAT" if label == "phase2" else "GEARWRIGHT")
		var warning_label: Label = main.get("_hud_controls").get("boss_warning_label")
		if boss_label == null or not (boss_label.text.contains(wanted) or (warning_label != null and warning_label.text.contains(wanted))):
			push_error("Missing live boss warning: " + wanted)
			return
	if label == "miniboss":
		var bars: Array = main.get("_arena_view").enemy_layer().bar_layout()
		if not bars.any(func(b: Dictionary) -> bool: return b.get("label") == ("Iron Bailiff" if rust else ("Drowned Prior" if abbey else "Coal Warden")) and not b.has("elite")):
			push_error("Missing live miniboss name plate.")
			return
	await _frames(3)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := out.path_join("%s-%dx%d.png" % [label, image.get_width(), image.get_height()])
	if image.save_png(path) == OK:
		captures.append(label)


func _fail(reason: String) -> void:
	push_error(reason)
	quit(2)
