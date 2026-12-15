extends GutTest
## V02 scenario: the rig mirrors only the committed facade read-model equipment. A queued (paused)
## equip command never changes the appearance; completion, unequip and reload do.

const LiveRig = preload("res://game/presentation/characters/live/live_player_rig.gd")
const Support = preload("res://tests/unit/V01/rig_support.gd")

var _game: MvpGame
var _save_dir: String


func before_each() -> void:
	_save_dir = "user://v02_%d" % Time.get_ticks_usec()
	_game = MvpGame.new(ProfileSaveStore.create(_save_dir))
	assert_eq(_game.initialize().status, SaveLoadResult.STATUS_NEW_PROFILE)


func after_each() -> void:
	_game.session.dispose()


func test_equip_applies_only_after_the_authoritative_step_and_unequip_restores_defaults() -> void:
	assert_true(_game.select_character(&"warrior").accepted)
	var weapon: InventoryAdmitResult = _game._inventory.admit(&"warden_edge")
	var armor: InventoryAdmitResult = _game._inventory.admit(&"ironbound_mail")
	assert_true(_game.start_run().accepted)
	var rig: PlayerRig = autofree(Support.make(&"warrior"))
	rig.apply_equipment(_game.get_read_model()["equipment"])
	assert_eq(rig.gear_entry(&"weapon").tier, 0, "starts with the default class look")

	assert_true(_game.set_paused(true).accepted)
	assert_true(_game.equip(weapon.item_instance_id).accepted)
	assert_true(_game.equip(armor.item_instance_id).accepted)
	rig.apply_equipment(_game.get_read_model()["equipment"])
	assert_eq(rig.gear_entry(&"weapon").tier, 0, "a queued equip does not change the appearance")
	assert_eq(rig.gear_entry(&"armor").tier, 0)

	assert_true(_game.set_paused(false).accepted)
	assert_true(_game.step().ran)
	var committed: Dictionary = _game.get_read_model()["equipment"]
	assert_eq(committed["weapon"]["template_id"], "warden_edge", "the read model carries template ids")
	rig.apply_equipment(committed)
	assert_eq(rig.gear_entry(&"weapon").template_id, &"warden_edge")
	assert_eq(rig.gear_entry(&"armor").template_id, &"ironbound_mail")
	assert_eq(rig.gear_entry(&"trinket").tier, 0)

	assert_true(_game.unequip(&"weapon").accepted)
	assert_true(_game.step().ran)
	rig.apply_equipment(_game.get_read_model()["equipment"])
	assert_eq(rig.gear_entry(&"weapon").tier, 0, "unequip shows the default weapon again")
	assert_eq(rig.gear_entry(&"armor").template_id, &"ironbound_mail", "the armor layer is untouched")


func test_a_reloaded_profile_restores_the_same_look_for_a_fresh_rig() -> void:
	assert_true(_game.select_character(&"mage").accepted)
	var item: InventoryAdmitResult = _game._inventory.admit(&"iron_falchion")
	assert_true(_game.start_run().accepted)
	assert_true(_game.equip(item.item_instance_id).accepted)
	assert_true(_game.step().ran)
	assert_true(_game.request_focus_checkpoint().succeeded())
	var reloaded := MvpGame.new(ProfileSaveStore.create(_save_dir))
	assert_eq(reloaded.initialize().status, SaveLoadResult.STATUS_LOADED)
	var rig: PlayerRig = autofree(Support.make(&"mage"))
	rig.apply_equipment(reloaded.get_read_model()["equipment"])
	assert_eq(rig.gear_entry(&"weapon").template_id, &"iron_falchion")
	assert_eq(rig.find_child("WeaponGear", true, false).look.form_for(&"mage"), "iron-forked crystal staff", "the mage keeps a staff for the shared weapon id")
	reloaded.session.dispose()


func test_committed_equipment_changes_actual_locked_renderer_and_unequip_clears_it() -> void:
	assert_true(_game.select_character(&"mage").accepted)
	var weapon: InventoryAdmitResult = _game._inventory.admit(&"iron_falchion")
	var armor: InventoryAdmitResult = _game._inventory.admit(&"ironbound_mail")
	var charm: InventoryAdmitResult = _game._inventory.admit(&"ember_sigil")
	assert_true(_game.start_run().accepted)
	var rig := LiveRig.new()
	rig.configure(ActorRef.create(1,1),&"mage")
	add_child_autofree(rig)
	rig.apply_equipment(_game.get_read_model()["equipment"])
	var body := rig.body_renderer()
	assert_eq(body.get_loadout(),"staff")
	assert_eq(body.equipped_armor_tier(),0)
	assert_eq(body.equipped_trinket_key(),&"")
	var staff: Node2D = body.get("_staff")
	var shaft := staff.get_child(0) as Polygon2D
	var default_color := shaft.color
	assert_true(_game.set_paused(true).accepted)
	for item: InventoryAdmitResult in [weapon,armor,charm]:
		assert_true(_game.equip(item.item_instance_id).accepted)
	rig.apply_equipment(_game.get_read_model()["equipment"])
	assert_eq(shaft.color,default_color,"uncommitted gear must not recolor")
	assert_eq(body.equipped_armor_tier(),0)
	assert_true(_game.set_paused(false).accepted)
	assert_true(_game.step().ran)
	rig.apply_equipment(_game.get_read_model()["equipment"])
	assert_eq(rig.gear_entry(&"weapon").template_id,&"iron_falchion")
	assert_eq(body.get_loadout(),"staff","same item ID remains class-correct staff")
	assert_eq(shaft.color,GearDisplay.describe(&"iron_falchion").secondary.darkened(0.25))
	assert_eq(body.equipped_armor_tier(),2)
	assert_eq(body.equipped_trinket_key(),&"trinket_ember")
	var parts: Array = body.get("_armor_parts")
	var visible_count := 0
	for part: Node2D in parts:
		if part.is_visible_in_tree():
			visible_count+=1
	assert_gt(visible_count,0,"armor is a real equipped layer")
	assert_eq(body.get_body_palette()["primary"],Color("17171c"))
	for slot: StringName in [&"weapon",&"armor",&"trinket"]:
		assert_true(_game.unequip(slot).accepted)
	assert_true(_game.step().ran)
	rig.apply_equipment(_game.get_read_model()["equipment"])
	assert_eq(shaft.color,default_color,"default prop restored")
	assert_eq(body.equipped_armor_tier(),0)
	assert_eq(body.equipped_trinket_key(),&"")
	for part: Node2D in parts:
		assert_false(part.is_visible_in_tree(),"no permanent outfit after unequip")
