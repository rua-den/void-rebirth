extends SceneTree
## Independently project the actual pinned registrations into the receipt
## verifier. Never reads a capture receipt or instantiates a fake equip event.
const Wearables := preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	var entries := {}
	for tier: int in [1,2,3]:
		for family: StringName in V101ItemTemplate.weapon_families():
			if tier == 1 and not V101ItemTemplate.TRIAL_FAMILIES.has(family):
				continue
			var id := V101W2TrialWeaponDefinitions.schema2_template_id(family) if tier == 1 else V101RustEquipmentContent.template_id(family, false, tier)
			var look := V101W2WeaponVisuals.registered_trial(V101W2WeaponVisuals.find_trial_look(id,family,&"weapon"))
			if look.is_empty():
				quit(2)
				return
			var weapons: Array[Dictionary] = []
			if family in V101W2WeaponVisuals.PAIRED_FAMILIES:
				for part: Dictionary in look.parts:
					weapons.append({"name":"EmberguardFront" if part.mount == "main_hand" else "EmberguardFar", "parent":part.mount, "atlas":look.atlas.resource_path, "region":str(part.region), "z":part.z})
			elif family == &"slingshot":
				var part: Dictionary = look.parts[0] if look.has("parts") else {"region":Rect2(0,0,104,164)}
				weapons.append({"name":"SlingshotForkR01","parent":"main_hand","atlas":look.atlas.resource_path,"region":str(part.region),"z":5})
			else:
				var ranged: bool = look.loadout == "slingshot"
				weapons.append({"name":"RegisteredWeapon","parent":"main_hand" if ranged else "WeaponForeground","atlas":look.atlas.resource_path,"region":str(look.region),"z":5 if ranged else 0})
			var wear := {}
			var templates := {"weapon":id}
			for slot: StringName in Wearables.SLOTS:
				var template := V101W2WearableContent.template_id(slot) if tier == 1 else V101RustEquipmentContent.template_id(slot,true,tier)
				templates[slot] = template
				if not Wearables.WORN_SLOTS.has(slot):
					continue
				var parts: Array[Dictionary] = []
				for part: Dictionary in Wearables.parts(template,tier,slot):
					parts.append({"name":"Wearable_"+String(part.part_id), "parent":part.mount,"atlas":part.atlas.resource_path,"region":str(part.region),"z":part.z,
						"offset":str(-Vector2(part.pivot)),"scale":str(Vector2.ONE*float(part.scale)),"rotation":part.rotation_degrees,
						"visible": not (part.part_id=="bracer_l" and family in V101W2WeaponVisuals.PAIRED_FAMILIES)})
				if parts.is_empty():
					quit(2)
					return
				wear[slot] = parts
			var diag := ValidationResult.new()
			var bundle := V101W2PlaytestPolicy.actions_for_family(family, diag)
			if not diag.is_valid() or bundle.size() != 2:
				quit(2)
				return
			var actions: Array[StringName] = []
			for action: ActionDef in bundle:
				actions.append(action.action_id)
			entries["%s-t%d" % [family,tier]] = {"weapon_nodes":weapons,"wear_nodes":wear,"templates":templates,"actions":actions}
	var file := FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"source_commit":OS.get_environment("VOID_MC_SOURCE_COMMIT"),"source_tree":OS.get_environment("VOID_MC_SOURCE_TREE"),"entries":entries},"\t"))
	quit(0)
