extends Control
## Bounded scene-level check for the normal MVP menu. This is headless launch evidence only;
## it does not claim rendered readability or gameplay balance.


func _ready() -> void:
	await get_tree().process_frame
	var main_scene: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if main_scene != "res://game/presentation/mvp/mvp_main.tscn":
		push_error("F14_SMOKE_FAILED: project default is not the normal MVP launch")
		get_tree().quit(1)
		return
	var root: Node = get_node_or_null("MvpMain")
	if root == null:
		push_error("F14_SMOKE_FAILED: MVP root was not instantiated")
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
