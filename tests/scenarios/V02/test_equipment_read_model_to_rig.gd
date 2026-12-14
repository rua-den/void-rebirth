extends GutTest
## V02 scenario: the rig mirrors only the committed facade read-model equipment. A queued (paused)
## equip command never changes the appearance; completion, unequip and reload do.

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
