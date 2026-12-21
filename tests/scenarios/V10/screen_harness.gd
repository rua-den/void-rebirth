extends Control
## V10 visual-evidence harness (mockup fixtures only, isolated profile store).
## Use a disposable project with the bootstrap-style void-rebirth-test-<12 hex> user dir
## and matching absolute VOID_BOOTSTRAP_ISOLATED_USER. Launch from that isolated project:
## godot --path . res://tests/scenarios/V10/screen_harness.tscn -- mode=<name>
## Modes: empty, partial, full, rejected, confirm, combat_partial, combat_full

const StockFixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const IDS: Array[String] = ["rusted_blade", "iron_falchion", "warden_edge", "patched_hide", "ironbound_mail",
	"hollow_plate", "bone_charm", "ember_sigil", "void_shard"]

var _main: Control
var _mode: String = "partial"


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("mode="):
			_mode = arg.substr(5)
	var dir := "user://v10_%d" % Time.get_ticks_usec()
	var store := ProfileSaveStore.create(dir)
	if not StockFixture._isolated_store(store) or DirAccess.dir_exists_absolute(dir):
		_refuse("Use a fresh bootstrap-style disposable project and user root.")
		return
	var main := StockFixture.new()
	if not main.inject_fixture(store, null):
		main.free()
		_refuse("Could not bind the explicit stock fixture.")
		return
	_main = main
	_main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_main)
	await get_tree().process_frame
	var game: MvpGame = _main.get("_game")
	if game == null or not bool(_main.get("_profile_ready")):
		_refuse("The disposable stock profile did not open.")
		return
	var combat: bool = _mode.begins_with("combat")
	if combat:
		game.start_run()
		for i: int in range(40):
			game.step()
	var model: Dictionary = game.get_read_model()
	model.merge(fixture_model(_mode), true)
	_main.set_process(false)
	if combat:
		_main.set("_inventory_open", true)
	else:
		_main.set("_menu_inventory_open", true)
	if _mode == "confirm":
		_main.set("_confirm_action", 7)
	_main.call("_refresh", model, true)


func _refuse(detail: String) -> void:
	push_error("V10 screen harness: " + detail)
	get_tree().quit(2)


static func fixture_model(mode: String) -> Dictionary:
	var count: int = {"empty": 0, "partial": 5, "full": 24, "rejected": 24, "confirm": 5, "combat_partial": 6, "combat_full": 24}.get(mode, 5)
	var items: Array = []
	for i: int in range(count):
		items.append({"template_id": IDS[(i * 4 + i / 3) % IDS.size()], "item_instance_id": "player_warrior#%d" % (i + 1)})
	var equipment: Dictionary = {}
	if mode != "empty":
		equipment = {"weapon": {"template_id": "iron_falchion"}, "armor": {"template_id": "patched_hide"}}
	if mode == "full" or mode == "combat_full":
		equipment["trinket"] = {"template_id": "void_shard"}
	var model: Dictionary = {"inventory": items, "equipment": equipment,
		"stats": {"max_hp": 260, "attack": 31, "defense": 14} if mode != "empty" else {"max_hp": 200, "attack": 20, "defense": 8}}
	if mode == "rejected":
		model["last_message"] = "Inventory full; loot lost"
	return model
