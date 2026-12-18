extends Control
## Historical stock scene regression, not the configured W2 product launch.
## The production scene is kept intact; only this test supplies a stock V1 store.

const StockFixture := preload("res://tests/support/v101_mvp_scene_fixture.gd")
var _stock_fixture_installed := false


func _enter_tree() -> void:
	var main: Node = get_node_or_null("MvpMain")
	if main == null:
		return
	# The parent enters first. The child fixture must bind before it enters.
	main.set_script(StockFixture)
	if main.get_script() == StockFixture:
		_stock_fixture_installed = bool(main.call("inject_fixture",
			ProfileSaveStore.create("user://f14_smoke_%d" % Time.get_ticks_usec()), null))


func _ready() -> void:
	await get_tree().process_frame
	var main_scene: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if main_scene != "res://game/presentation/mvp/mvp_main.tscn":
		push_error("F14_SMOKE_FAILED: project default is not the normal MVP launch")
		get_tree().quit(1)
		return
	var root: Node = get_node_or_null("MvpMain")
	if root == null or not _stock_fixture_installed or not bool(root.get("_profile_ready")):
		push_error("F14_SMOKE_FAILED: stock fixture was not initialized in the disposable test root")
		get_tree().quit(1)
		return
	var warrior_found: bool = _has_button_text(root, "WARRIOR")
	var mage_found: bool = _has_button_text(root, "MAGE")
	var start_found: bool = _has_button_text(root, "CONTINUE  /  START")
	var area_one: Button = _find_area_button(root, "area_01")
	var area_two: Button = _find_area_button(root, "area_02")
	var arena: Node2D = root.get("_arena_view") as Node2D
	var content: HBoxContainer = root.get("_content") as HBoxContainer
	var menu_inventory: Button = root.find_child("MenuInventory", true, false) as Button
	if not warrior_found or not mage_found or not start_found or area_one == null or area_two == null or area_one.disabled or not area_two.disabled or not String(area_two.text).contains("LOCKED"):
		push_error("F14_SMOKE_FAILED: class, playable area, or locked placeholder missing")
		get_tree().quit(1)
		return
	if arena == null or arena.visible or content == null or content.alignment != BoxContainer.ALIGNMENT_CENTER or bool(root.get("_inventory_open")) or menu_inventory == null:
		push_error("F14_SMOKE_FAILED: menu layout, hidden arena, or inventory access is incorrect")
		get_tree().quit(1)
		return
	var game: MvpGame = root.get("_game") as MvpGame
	if game == null or game.profile_store.wire_version() != ProfileSaveCodec.SAVE_VERSION:
		push_error("F14_SMOKE_FAILED: expected the explicit stock V1 facade")
		get_tree().quit(1)
		return
	if not game.start_run().accepted:
		push_error("F14_SMOKE_FAILED: stock facade route did not start")
		get_tree().quit(1)
		return
	var admitted: InventoryAdmitResult = game._inventory.admit(&"warden_edge")
	if not admitted.is_accepted() or not game.equip(admitted.item_instance_id).accepted:
		push_error("F14_SMOKE_FAILED: normal facade route did not accept committed equipment")
		get_tree().quit(1)
		return
	game.step()
	await get_tree().process_frame
	var rig: PlayerRig = (arena.get_node_or_null("PlayerStickmanRig") as PlayerRig)
	if rig == null or rig.get_node_or_null("LockedCharacterBody") == null or rig.gear_entry(&"weapon").template_id != &"warden_edge":
		push_error("F14_SMOKE_FAILED: committed equipment did not reach live arena rig")
		get_tree().quit(1)
		return
	var current_model: Dictionary = game.get_read_model()
	var active_hit: Array[Dictionary] = [{"type": SimEvent.ATTACK_HIT, "generation": int(current_model.get("generation", -1)), "attempt_id": int(current_model.get("attempt_id", -1)), "character_id": String(current_model.get("selected_character_id", "")), "event_id": 77, "tick": int(current_model.get("tick", 0)), "actor_id": 1, "target_id": 1, "actor_position": rig.position, "target_position": rig.position, "formula_damage": 1}]
	root.call("_on_combat_events_resolved", active_hit)
	if arena.fx_layer().live_count() <= 0:
		push_error("F14_SMOKE_FAILED: active scoped resolved hit did not create FX")
		get_tree().quit(1)
		return
	var old_generation: int = int(game.get_read_model().get("generation", -1))
	var old_attempt: int = int(game.get_read_model().get("attempt_id", -1))
	if not game.stop_run().accepted:
		push_error("F14_SMOKE_FAILED: normal facade stop rejected")
		get_tree().quit(1)
		return
	root.call("_on_event", {"type": "enemy_reward", "session_generation": old_generation, "attempt_id": old_attempt, "character_id": "player_warrior", "spawn_id": "stale", "exp": 99, "loot_status": "admitted", "loot_template_id": "warden_edge"})
	var stale_events: Array[Dictionary] = [{"type": SimEvent.ACTOR_DIED, "generation": old_generation, "attempt_id": old_attempt, "character_id": "player_warrior", "event_id": 999, "tick": 9, "actor_id": 1, "actor_position": Vector2(321, 123)}]
	root.call("_on_combat_events_resolved", stale_events)
	if arena.fx_layer().live_count() != 0:
		push_error("F14_SMOKE_FAILED: stale reward survived MENU cleanup")
		get_tree().quit(1)
		return
	print("F14_MVP_LAUNCH_READY classes=warrior,mage area=area_01")
	get_tree().quit(0)


func _has_button_text(node: Node, token: String) -> bool:
	if node is Button and String((node as Button).text).contains(token):
		return true
	for child: Node in node.get_children():
		if _has_button_text(child, token): return true
	return false


func _find_button(node: Node, token: String) -> Button:
	if node is Button and String((node as Button).text).contains(token):
		return node as Button
	for child: Node in node.get_children():
		var result: Button = _find_button(child, token)
		if result != null: return result
	return null


func _find_area_button(node: Node, area_id: String) -> Button:
	if node is Button and String((node as Button).get_meta("area_id", "")) == area_id:
		return node as Button
	for child: Node in node.get_children():
		var result: Button = _find_area_button(child, area_id)
		if result != null: return result
	return null
