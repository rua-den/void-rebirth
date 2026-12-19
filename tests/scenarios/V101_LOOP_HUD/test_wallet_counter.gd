extends GutTest
## P0-WP05: the wallet counter shows only the committed read-model wallet, updates in place and
## never follows a reward toast or an uncommitted credit.

const Fx = preload("res://tests/unit/V06/ui_fixtures.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Hud = preload("res://game/presentation/hud/combat_hud.gd")


func _build(model: Dictionary) -> Dictionary:
	var host: Control = Fx.host()
	add_child_autofree(host)
	var top := HBoxContainer.new()
	host.get_node("Margin/Column").add_child(top)
	var controls: Dictionary = Hud.build_status(top, model, true, false, Widgets.new(), func(): pass)
	await wait_process_frames(2)
	return {"host": host, "controls": controls}


func _ids(root: Node, into: Array[int] = []) -> Array[int]:
	into.append(root.get_instance_id())
	for child: Node in root.get_children():
		_ids(child, into)
	return into


func test_counter_shows_committed_wallet_icon_first() -> void:
	var built: Dictionary = await _build(Fx.combat_model({"wallet": {"gold": 120, "cogs": 7}}))
	var c: Dictionary = built["controls"]
	assert_true((c["wallet_row"] as Control).visible)
	assert_eq((c["wallet_gold"] as Label).text, "120")
	assert_eq((c["wallet_cogs"] as Label).text, "7")
	var pair := (c["wallet_gold"] as Label).get_parent()
	assert_true(pair.get_child(0) is TextureRect, "icon precedes the number")
	assert_not_null(((pair.get_child(0)) as TextureRect).texture)
	assert_not_null((((c["wallet_cogs"] as Label).get_parent().get_child(0)) as TextureRect).texture)


func test_missing_wallet_key_hides_row_not_zero() -> void:
	var built: Dictionary = await _build(Fx.combat_model())
	assert_false((built["controls"]["wallet_row"] as Control).visible, "no committed wallet means no fabricated zero")


func test_updates_only_after_the_committed_model_changes() -> void:
	var model: Dictionary = Fx.combat_model({"wallet": {"gold": 10, "cogs": 1}})
	var built: Dictionary = await _build(model)
	var c: Dictionary = built["controls"]
	var ids := _ids(built["host"])
	# A reward event/toast payload that is not yet committed must not move the counter.
	model["last_reward_event"] = {"wallet_credit": {"gold": 99, "cogs": 9}}
	Hud.update(model, c, null, false, false)
	assert_eq((c["wallet_gold"] as Label).text, "10")
	assert_eq((c["wallet_cogs"] as Label).text, "1")
	# The commit publishes a new wallet in the read model.
	model["wallet"] = {"gold": 109, "cogs": 10}
	Hud.update(model, c, null, false, false)
	assert_eq((c["wallet_gold"] as Label).text, "109")
	assert_eq((c["wallet_cogs"] as Label).text, "10")
	for tick: int in range(30):
		Hud.update(model, c, null, false, false)
	assert_eq(_ids(built["host"]), ids, "no per-frame rebuild: node set identical after updates")
