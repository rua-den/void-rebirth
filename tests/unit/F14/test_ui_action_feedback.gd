extends GutTest
## F14 only reports effects after the application facade completes them.

const UI_SCRIPT: Script = preload("res://game/presentation/mvp/mvp_main.gd")

class ActionSource extends RefCounted:
	var result: Dictionary = {}
	var calls: int = 0
	func issue() -> Dictionary:
		calls += 1
		return result.duplicate(true)


func test_queued_action_stays_pending_until_completion() -> void:
	var ui: Control = UI_SCRIPT.new() as Control
	var status := Label.new()
	ui.set("_profile_ready", true)
	ui.set("_status", status)
	var source := ActionSource.new()
	source.result = {"action_id": 41, "accepted": true, "reason": &"queued_for_step"}
	ui.call("_dispatch", Callable(source, "issue"), "Equipment updated")
	assert_true(String(ui.get("_feedback")).contains("PENDING"))
	assert_false(String(ui.get("_feedback")).contains("Equipment updated"))
	assert_eq((ui.get("_pending_actions") as Dictionary).size(), 1)
	ui.call("_on_action_completed", 41, &"equip", true, &"ok")
	assert_eq(String(ui.get("_feedback")), "Equipment updated")
	assert_true((ui.get("_pending_actions") as Dictionary).is_empty())
	ui.free()
	status.free()


func test_queued_rejection_and_checkpoint_failure_never_show_success() -> void:
	var ui: Control = UI_SCRIPT.new() as Control
	var status := Label.new()
	ui.set("_profile_ready", true)
	ui.set("_status", status)
	var source := ActionSource.new()
	source.result = {"action_id": 42, "accepted": true, "reason": &"queued_for_step"}
	ui.call("_dispatch", Callable(source, "issue"), "Equipment updated")
	ui.call("_on_rejected", 42, &"equip", &"inventory_full")
	ui.call("_on_action_completed", 42, &"equip", false, &"inventory_full")
	assert_true(String(ui.get("_feedback")).contains("Pack is full. Free a slot first."))
	assert_false(String(ui.get("_feedback")).contains("Equipment updated"))
	source.result = {"action_id": 43, "accepted": true, "reason": &"ok"}
	ui.set("_last_model", {"save_notice": "Save failed: disk full"})
	ui.call("_dispatch", Callable(source, "issue"), "Returned to menu · progress saved")
	assert_true(String(ui.get("_feedback")).contains("Save failed"))
	assert_false(String(ui.get("_feedback")).contains("progress saved"))
	ui.free()
	status.free()


func test_failed_profile_blocks_actions_and_shows_unavailable_message() -> void:
	var ui: Control = UI_SCRIPT.new() as Control
	var status := Label.new()
	ui.set("_status", status)
	var source := ActionSource.new()
	source.result = {"action_id": 44, "accepted": true, "reason": &"ok"}
	ui.call("_dispatch", Callable(source, "issue"), "Run started")
	assert_eq(source.calls, 0)
	assert_true(String(ui.get("_feedback")).contains("PROFILE UNAVAILABLE"))
	ui.free()
	status.free()


func test_normal_ui_disables_scene_tree_auto_accept_quit() -> void:
	var ui: Control = UI_SCRIPT.new() as Control
	var tree: SceneTree = get_tree()
	tree.auto_accept_quit = true
	ui.call("_configure_quit_policy", tree)
	assert_false(tree.auto_accept_quit, "native close must reach the checkpoint handler")
	tree.auto_accept_quit = true
	ui.free()


func test_run_lifecycle_state_refresh_renders_authoritative_snapshot_immediately() -> void:
	var ui: Control = UI_SCRIPT.new() as Control
	var status := Label.new()
	var arena_view := ArenaView.new()
	var game := MvpGame.new(ProfileSaveStore.create("user://f14_lifecycle_%d" % Time.get_ticks_usec()))
	assert_true(game.initialize().has_profile())
	ui.set("_game", game)
	ui.set("_arena_view", arena_view)
	ui.set("_status", status)
	ui.set("_profile_ready", true)
	var menu: Dictionary = game.get_read_model()
	ui.set("_last_model", menu.duplicate(true))
	assert_true(game.start_run().accepted)
	var running: Dictionary = game.get_read_model()
	ui.set("_layout_signature", ui.call("_make_layout_signature", running))
	ui.call("_on_state_changed", running)
	assert_eq(arena_view.drawn_actor_count(), game.snapshot().actors.size(), "start displays the new player before the first step")
	assert_true(arena_view.drawn_actor_count() > 0)
	assert_true(game.stop_run().accepted)
	var stopped: Dictionary = game.get_read_model()
	ui.set("_layout_signature", ui.call("_make_layout_signature", stopped))
	ui.call("_on_state_changed", stopped)
	assert_eq(arena_view.drawn_actor_count(), game.snapshot().actors.size(), "stop clears the prior run from the arena immediately")
	game.session.dispose()
	ui.free()
	status.free()
	arena_view.free()


func test_closed_combat_inventory_loot_does_not_rebuild_hud_signature() -> void:
	var ui: Control = UI_SCRIPT.new() as Control
	var before: Dictionary = {"app_state": "RUNNING", "class_id": "warrior", "inventory": [], "stats": {"attack": 10}, "equipment": {}}
	var after: Dictionary = before.duplicate(true)
	after["inventory"] = [{"id": "earned"}]
	after["stats"] = {"attack": 11}
	after["available_characters"] = [{"class_id": "warrior", "level": 2}]
	assert_eq(ui.call("_make_layout_signature", before), ui.call("_make_layout_signature", after))
	ui.set("_inventory_open", true)
	assert_ne(ui.call("_make_layout_signature", before), ui.call("_make_layout_signature", after), "visible inventory still refreshes")
	ui.free()
