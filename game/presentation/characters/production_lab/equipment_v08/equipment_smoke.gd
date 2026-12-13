extends SceneTree
const Lib = preload("res://game/presentation/characters/production_lab/equipment_v08/equipment_library.gd")
const Rig = preload("res://game/presentation/characters/production_lab/equipment_v08/equipment_rig.gd")
const Base = preload("res://game/presentation/characters/production_lab/motion_v07/motion_library.gd")
const LAB: PackedScene = preload("res://game/presentation/characters/production_lab/equipment_v08/equipment_lab.tscn")
const LEGACY := ["main_hand","off_hand","shoulder_r","shoulder_l","head_slot","back_slot","vfx_body","vfx_feet"]
const REVISED := ["cast_release","combo_3","heavy_slash","mage_drill","warrior_drill"]
const EXTRA := ["chest","waist","helmet_center","forearm_r","forearm_l","leg_r","leg_l","boot_r","boot_l"]
var failures := 0
var samples := 0
var cases := 0
var armor_floor_max := -INF

func _initialize() -> void:
    call_deferred("_run")

func _expect(ok: bool,detail: String) -> void:
    if not ok:
        failures += 1
        if failures<=24:
            push_error(detail)

func _equal(a: Dictionary,b: Dictionary) -> bool:
    for k: String in a:
        if a[k] is Vector2:
            var p: Vector2 = a[k]
            if p.distance_to(b[k])>0.03:
                return false
    return true

func _visible(part: Node2D,expected: bool,detail: String) -> void:
    _expect(part.is_visible_in_tree()==expected,detail)

func _check_mounts(rig: Rig,p: Dictionary,left: bool) -> void:
    var bones: Dictionary = rig.get("_bones")
    var expected := {
        "chest":["torso",Vector2(43,0)],
        "waist":["pelvis",Vector2.ZERO],
        "helmet_center":["head",Vector2(41,0)],
        "forearm_r":["forearm_r",Vector2(32,0)],
        "forearm_l":["forearm_l",Vector2(32,0)],
        "leg_r":["thigh_r",Vector2(36,0)],
        "leg_l":["thigh_l",Vector2(36,0)],
        "boot_r":["foot_r",Vector2.ZERO],
        "boot_l":["foot_l",Vector2.ZERO]
    }
    for id: String in expected:
        var bone: Bone2D = bones[expected[id][0]]
        var offset: Vector2 = expected[id][1]
        _expect(rig.get_mount(id).distance_to(rig.to_local(bone.to_global(offset)))<0.04,"Mount transform "+id)
    for id: String in LEGACY:
        _expect(rig.get_mount(id).distance_to(rig.get_slot(id))<0.04,"Legacy slot parity "+id)
    for s: String in ["r","l"]:
        var wrist: Vector2 = p[s+"_wrist"]
        var ankle: Vector2 = p[s+"_ankle"]
        if left:
            wrist.x = -wrist.x
            ankle.x = -ankle.x
        _expect(rig.get_mount("main_hand" if s=="r" else "off_hand").distance_to(wrist)<0.04,"Hand anchor")
        _expect(rig.get_mount("boot_"+s).distance_to(ankle)<0.04,"Boot anchor")

func _run() -> void:
    var lib := Lib.new()
    var old := Base.new()
    if not lib.load_library() or not old.load_library():
        push_error(lib.error+" "+old.error)
        quit(1)
        return
    _expect(lib.get_ids().size()==41,"39 clips + 2 drills")
    _expect(old.get_ids().size()==35,"Frozen baseline inventory")
    for id: String in old.get_ids():
        _expect(absf(lib.duration(id)-old.duration(id))<0.000001,"Frozen duration "+id)
        for i: int in range(ceili(old.duration(id)*120.0)+1):
            var t := minf(float(i)/120.0,old.duration(id))
            # Exact parity for all unchanged entries. Revised tracks/drills
            # retain their endpoint and duration contract.
            if not (id in REVISED) or i==0 or i==ceili(old.duration(id)*120.0):
                _expect(_equal(lib.sample_pose(id,t),old.sample_pose(id,t)),"Frozen default motion "+id)
    var rig := Rig.new()
    root.add_child(rig)
    await process_frame
    _expect(rig.get_bone_count()==15 and rig.get_slot_count()==8,"Legacy rig contract")
    _expect(rig.get_mount_ids().size()==17,"17 equipment mount IDs")
    for id: String in LEGACY+EXTRA:
        _expect(rig.get_mount_ids().has(id),"Named mount "+id)
    var shield: Node2D = rig.get("_shield")
    var bow: Node2D = rig.get("_bow")
    var gloves: Array = rig.get("_gloves")
    var armor: Array = rig.get("_armor_parts")
    for left: bool in [false,true]:
        rig.set_facing_left(left)
        for id: String in lib.get_ids():
            var options: Array[String] = ["auto"]
            if lib.supports_gear_override(id):
                options = ["none","sword","staff","sword_shield","bow","gauntlets"]
            for override: String in options:
                var gear := lib.get_gear(id,override)
                cases += 1
                for i: int in range(ceili(lib.duration(id)*120.0)+1):
                    var t := minf(float(i)/120.0,lib.duration(id))
                    var p := lib.sample_pose(id,t,override)
                    rig.sample_equipment(p,gear,lib.draw_weight(id,t))
                    rig.set_armor(true)
                    _check_mounts(rig,p,left)
                    _expect(rig.get_loadout()==gear,"Loadout parity")
                    _visible(shield,gear=="sword_shield","Shield visibility")
                    _visible(bow,gear=="bow","Bow visibility")
                    for glove: Node2D in gloves:
                        _visible(glove,gear=="gauntlets","Gauntlet visibility")
                    _expect(shield.position.length()<0.001 and bow.position.length()<0.001,"Off-hand prop origin")
                    _expect(rig.to_local(shield.global_position).distance_to(rig.get_mount("off_hand"))<0.04,"Shield actual grip")
                    _expect(rig.to_local(bow.global_position).distance_to(rig.get_mount("off_hand"))<0.04,"Bow actual grip")
                    for j: int in gloves.size():
                        var glove: Node2D = gloves[j]
                        _expect(rig.to_local(glove.global_position).distance_to(rig.get_mount("main_hand" if j==0 else "off_hand"))<0.04,"Glove actual mount")
                    if gear in ["sword","staff","sword_shield"]:
                        _expect(rig.is_armed(),"Main prop visible")
                        _expect(rig.visible_weapon_floor_y()<=0.06,"Main prop floor "+id+"/"+gear)
                    _expect(rig.visible_extra_floor_y()<=0.06,"Extra prop floor "+id+"/"+gear)
                    if id=="bow_shot" and t>=0.28 and t<=0.36:
                        _expect(rig.get_nock().distance_to(rig.get_mount("main_hand"))<0.04,"Draw-hand string contact")
                    # Record armor fit floor envelope, not a claim of final art
                    # acceptance. Any penetration is a review finding.
                    for part: Node2D in armor:
                        _visible(part,true,"Armor fit proxy visible")
                        for child: Node in part.get_children():
                            if child is Polygon2D:
                                for point: Vector2 in child.polygon:
                                    armor_floor_max = maxf(armor_floor_max,rig.to_local(child.to_global(point)).y)
                    samples += 1
                if lib.loops(id):
                    _expect(_equal(lib.sample_pose(id,0.0,override),lib.sample_pose(id,lib.duration(id),override)),"Loop closure "+id)
    rig.sample_equipment(lib.sample_pose("shield_ready",0.0),"sword_shield")
    var hand := rig.get_mount("off_hand")
    rig.set_body_only(true)
    _visible(shield,false,"Body-only shield")
    _expect(not rig.is_armed(),"Body-only sword")
    for part: Node2D in armor:
        _visible(part,false,"Body-only armor")
    _expect(rig.get_mount("off_hand").distance_to(hand)<0.03,"Body-only preserves pose")
    rig.set_body_only(false)
    _visible(shield,true,"Restore shield")
    rig.set_armor(false)
    for part: Node2D in armor:
        _visible(part,false,"Armor off")
    rig.queue_free()
    await process_frame
    var lab := LAB.instantiate()
    root.add_child(lab)
    lab.set_process(false)
    await process_frame
    _expect(bool(lab.get("_started")),"Lab startup")
    if bool(lab.get("_started")):
        lab.call("_select_clip","run")
        lab.call("_set_gear",4)
        lab.call("_set_armor",true)
        lab.call("_seek",0.2)
        var rigs: Array = lab.get("_rigs")
        _expect(rigs.size()==2,"Two scales")
        for character: Rig in rigs:
            _expect(character.get_loadout()=="sword_shield","Shield carry")
        lab.call("_set_gear",5)
        for character: Rig in rigs:
            _expect(character.get_loadout()=="bow","Bow carry")
        lab.call("_set_gear",6)
        for character: Rig in rigs:
            _expect(character.get_loadout()=="gauntlets","Glove carry")
        lab.call("_select_clip","bow_shot")
        lab.call("_seek",0.32)
        for character: Rig in rigs:
            _expect(character.get_nock().distance_to(character.get_mount("main_hand"))<0.05,"Lab bow string")
        lab.call("_set_body_only",true)
        for character: Rig in rigs:
            var part: Node2D = character.get("_bow")
            _visible(part,false,"Lab body only")
        lab.call("_set_body_only",false)
        lab.call("_replay")
        lab.call("_set_speed",0)
        lab.call("_process",4.0)
        _expect(bool(lab.get("_paused")) and absf(float(lab.get("_time"))-0.82)<0.0001,"Quarter-speed hold")
    print("EQUIPMENT V0.8.1 cases=",cases," samples=",samples," armor_floor_max=",armor_floor_max," failures=",failures)
    quit(0 if failures==0 else 1)
