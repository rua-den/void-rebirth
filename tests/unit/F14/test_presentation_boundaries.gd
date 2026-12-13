extends GutTest
## Presentation extraction contract; existing F14 behavior tests remain unchanged.
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Classes = preload("res://game/presentation/screens/classes/class_picker.gd")
const Areas = preload("res://game/presentation/screens/world/area_picker.gd")
const InventoryScreen = preload("res://game/presentation/screens/inventory/inventory_screen.gd")
const Hud = preload("res://game/presentation/hud/combat_hud.gd")

var _selected_class: StringName = &""
var _selected_area: StringName = &""


func _record_class(id: StringName) -> void:
	_selected_class = id


func _record_area(id: StringName) -> void:
	_selected_area = id


func test_class_and_area_builders_only_need_models_and_callbacks() -> void:
	var panel := VBoxContainer.new()
	var widgets := Widgets.new()
	var model := {"class_id": "warrior", "available_characters": [{"class_id": "warrior", "level": 3}, {"class_id": "mage", "level": 2}], "area_id": "area_01", "areas": [{"area_id": "area_01", "selectable": true, "unlocked": true, "display_name": "The Hollow Reach"}, {"area_id": "area_02", "selectable": false, "unlocked": false}]}
	Classes.add_choices(panel, model, true, widgets, _record_class)
	Areas.add_choices(panel, model, true, widgets, _record_area)
	var mage := panel.find_child("Select_mage", true, false) as Button
	var first := panel.find_child("Area_area_01", true, false) as Button
	var locked := panel.find_child("Area_area_02", true, false) as Button
	assert_not_null(mage)
	assert_not_null(first)
	assert_not_null(locked)
	if mage != null and first != null and locked != null:
		assert_false(mage.disabled)
		assert_true(locked.disabled)
		mage.pressed.emit()
		first.pressed.emit()
		assert_eq(_selected_class, &"mage")
		assert_eq(_selected_area, &"area_01")
	panel.free()


func test_resolved_observer_projection_preserves_order_and_scope() -> void:
	var result := StepResult.new()
	result.generation = 9
	result.attempt_id = 2
	result.character_id = &"player_mage"
	result.tick = 42
	var attacker := ActorRef.create(9, 1)
	var target := ActorRef.create(9, 2)
	result.events.append(SimEvent.create(SimEvent.ATTACK_HIT, 1, 42, attacker, target, 17, 2, &"player_mage"))
	result.events.append(SimEvent.create(SimEvent.ACTOR_DIED, 2, 42, target, ActorRef.none(), 0, 2, &"player_mage"))
	result.events.append(SimEvent.create(SimEvent.ATTACK_HIT, 3, 42, ActorRef.create(8, 1), target, 99, 2, &"player_mage"))
	result.events.append(SimEvent.create(SimEvent.ATTACK_HIT, 4, 42, attacker, target, 99, 2, &"player_warrior"))
	var rows: Array[Dictionary] = MvpGame._resolved_visual_events(result)
	assert_eq(rows.size(), 2)
	if rows.size() == 2:
		assert_eq(rows[0]["event_id"], 1)
		assert_eq(rows[0]["formula_damage"], 17)
		assert_eq(rows[0]["target_id"], 2)
		assert_false(rows[0].has("applied_damage"))
		assert_eq(rows[1]["type"], SimEvent.ACTOR_DIED)
		assert_false(rows[1].has("formula_damage"))
		rows[0]["formula_damage"] = 0
		assert_eq(result.events[0].amount, 17)


func test_legacy_rig_uses_same_anchors_and_rejects_stale_ref() -> void:
	var rig := StickmanRig.new()
	var actor := ActorRef.create(9, 1)
	rig.configure(actor, &"warrior")
	rig.set_display_scale(2.0)
	assert_true(rig.body_height() > 0.0)
	assert_not_null(rig.find_child("WeaponGear", true, false))
	assert_false(rig.play_combat_action(ActorRef.create(8, 1)))
	assert_true(rig.play_combat_action(actor))
	assert_eq(rig.current_pose, StickmanRig.Pose.ATTACK)
	rig.free()
