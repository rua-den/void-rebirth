extends SceneTree
## Native W6 encounter review on the real main scene, stock actors and real combat events.
## Use a new XDG_DATA_HOME containing "scratchpad"; never opens a player's existing profile.
## Usage: godot --path . --resolution 1280x720 -s tools/visual/capture_campaign.gd -- <out>
## The fixture seeds cleared maps and wave checkpoints, applies one phase-II hit and
## refills player health during that staged boss shot so both attacks can be inspected.
## It does not demonstrate progression, natural damage, or boss balance.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const AREA := &"area_04"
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
	if args.size() != 1 or DisplayServer.get_name() == "headless" or not user_root.contains("scratchpad"):
		_fail("Requires native renderer, output directory and isolated scratchpad data home.")
		return
	if DirAccess.dir_exists_absolute(V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY):
		_fail("Use a new scratchpad profile.")
		return
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	AudioServer.set_bus_mute(0, true)
	if not _open():
		_fail("Product entry failed.")
		return
	if not game.equip(&"item_1", game._v101.revision()).accepted:
		_fail("Trial sword could not be equipped.")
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
	var offer := game.request_first_advancement(game._v101.selected_id(), &"warrior", game._v101.revision())
	if not offer.accepted or not game.confirm_first_advancement(int(offer.action_id)).accepted:
		_fail("Promotion rejected.")
		return
	if not game.select_area(AREA).accepted:
		_fail("Cinder not selectable.")
		return
	await _frames(4)
	var scroll := main.find_child("WorldScroll", true, false) as ScrollContainer
	var card := main.find_child("Area_area_04", true, false) as Button
	if card == null or card.disabled:
		_fail("No enabled Cinder picker card.")
		return
	if scroll != null:
		scroll.ensure_control_visible(card)
	await _shot("picker")
	for wave: int in [4, 10, 21]:
		data = game._v101.snapshot()
		data.characters[String(game._v101.selected_id())].world_progress.areas.area_04.next_wave = wave
		if not _reload(data) or not game.select_area(AREA).accepted:
			_fail("Could not stage wave %d." % wave)
			return
		if not game.start_run(game._v101.revision()).accepted or game.director.run.wave != wave:
			_fail("Wave mismatch: %d." % wave)
			return
		game.clock().set_process(false)
		var shot_at := -1
		var stage := ""
		var phase_hit := false
		for i in 5000:
			if wave == 21 and phase_hit and i % 20 == 0:
				var hero := game.session.host().actor_state(game.director.player)
				if hero != null and hero.is_alive():
					hero.heal(hero.max_hp())
			var result := game.step()
			if result == null:
				break
			main.get("_arena_view").present_frame(1.0)
			if wave == 4 and i > 180 and result.tick % 30 == 0 and game.snapshot().actors.size() >= 3:
				await _shot("ordinary")
				break
			for event: SimEvent in result.events:
				if event.type != SimEvent.ACTION_STARTED or event.area_shape == null or shot_at >= 0:
					continue
				match String(event.action_def_id):
					"v101_coal_warden_ash_strike":
						stage = "miniboss"
					"v101_ember_khan_charge":
						if not "phase1" in captures:
							stage = "phase1"
					"v101_ember_khan_storm":
						stage = "phase2"
				if stage != "":
					shot_at = result.tick + 18
			if shot_at >= 0 and result.tick >= shot_at:
				print("CAMPAIGN_CAPTURE wave=", wave, " tick=", result.tick, " stage=", stage)
				await _shot(stage)
				if stage != "phase1":
					break
				shot_at = -1
				stage = ""
			if wave == 21 and "phase1" in captures and not phase_hit:
				for unit: CombatantSnapshot in game.snapshot().actors:
					if unit.actor.definition_id == &"ember_khan":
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
	if captures != ["picker", "ordinary", "miniboss", "phase1", "phase2"]:
		_fail("Missing expected capture(s): %s" % str(captures))
		return
	print("CAMPAIGN_CAPTURE_OK ", DisplayServer.window_get_size(), " ", captures)
	quit(0)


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
	if label in ["phase1", "phase2"]:
		var boss_label: Label = main.get("_hud_controls").get("boss_hp_label")
		var wanted := "WAR CHARGE" if label == "phase1" else "EMBER STORM"
		if boss_label == null or not boss_label.text.contains(wanted):
			push_error("Missing live boss warning: " + wanted)
			return
	if label == "miniboss":
		var bars: Array = main.get("_arena_view").enemy_layer().bar_layout()
		if not bars.any(func(b: Dictionary) -> bool: return b.get("label") == "Coal Warden" and not b.has("elite")):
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
