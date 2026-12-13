extends SceneTree
const Library = preload("res://game/presentation/characters/production_lab/motion_v07/motion_library.gd")
const Rig = preload("res://game/presentation/characters/production_lab/motion_v07/original_rig.gd")
const M = preload("res://game/presentation/characters/production_lab/motion_v05/motion.gd")
const LAB: PackedScene = preload("res://game/presentation/characters/production_lab/motion_v07/original_lab.tscn")
var failures := 0
var samples := 0

func _initialize() -> void:
    call_deferred("_run")

func _expect(ok: bool,detail: String) -> void:
    if not ok:
        failures+=1
        if failures<=24:
            push_error(detail)

func _equal_pose(a: Dictionary,b: Dictionary,epsilon: float) -> bool:
    for id: String in a:
        if a[id] is Vector2:
            var point: Vector2 = a[id]
            if point.distance_to(b[id])>epsilon:
                return false
    return true

func _check_pose(rig: Rig,p: Dictionary,gear: String,left: bool,id: String) -> void:
    rig.sample_original(p,gear)
    var hip: Vector2 = p["hip"]
    var shoulder: Vector2 = p["shoulder"]
    var head: Vector2 = p["head"]
    _expect(head.y+M.HEAD_RADIUS<=0.06 and hip.y+10.5<=0.06,"Body floor "+id)
    for s: String in ["r","l"]:
        var knee: Vector2 = p[s+"_knee"]
        var ankle: Vector2 = p[s+"_ankle"]
        var elbow: Vector2 = p[s+"_elbow"]
        var wrist: Vector2 = p[s+"_wrist"]
        var heel: Vector2 = p[s+"_heel"]
        var toe: Vector2 = p[s+"_toe"]
        _expect(absf(hip.distance_to(knee)-M.LEG)<0.04 and absf(knee.distance_to(ankle)-M.LEG)<0.04,"Leg length "+id)
        _expect(absf(shoulder.distance_to(elbow)-M.UPPER_ARM)<0.04 and absf(elbow.distance_to(wrist)-M.FOREARM)<0.04,"Arm length "+id)
        _expect(float(p[s+"_reach"])<2.0*M.LEG,"Reach "+id)
        _expect(maxf(heel.y,toe.y)+M.FOOT_RADIUS<=0.06 and knee.y+9.0<=0.06 and wrist.y+9.0<=0.06,"Limb floor "+id)
        for joint: String in ["knee","ankle","elbow","wrist"]:
            var point: Vector2 = p[s+"_"+joint]
            if left:
                point.x=-point.x
            _expect(rig.get_joint(s+"_"+joint).distance_to(point)<0.06,"Actual "+joint+" "+id)
    _expect(rig.get_slot("main_hand").distance_to(rig.get_joint("r_wrist"))<0.04,"Main socket "+id)
    _expect(rig.get_slot("off_hand").distance_to(rig.get_joint("l_wrist"))<0.04,"Off socket "+id)
    _expect(rig.get_slot("vfx_feet").length()<0.04,"Floor socket "+id)
    _expect(rig.get_equipment()==gear and rig.is_armed()==(gear!="none"),"Gear visibility "+id)
    if gear!="none":
        var direction: Vector2 = p["sword"]
        var wrist: Vector2 = p["r_wrist"]
        var tip := wrist+direction*(120.0 if gear=="staff" else 124.0)
        if left:
            tip.x=-tip.x
        _expect(rig.get_weapon_tip().distance_to(tip)<0.07,"Weapon socket and axis "+id)
        _expect(rig.visible_weapon_floor_y()<=0.06,"Visible weapon vertices cross floor "+id)
    samples+=1

func _run() -> void:
    var lib := Library.new()
    if not lib.load_library():
        push_error(lib.error)
        quit(1)
        return
    _expect(lib.get_ids().size()==35,"33 clips + 2 drills")
    var rig := Rig.new()
    root.add_child(rig)
    await process_frame
    _expect(rig.get_bone_count()==15 and rig.get_slot_count()==8,"Existing rig contract")
    for left: bool in [false,true]:
        rig.set_facing_left(left)
        for id: String in lib.get_ids():
            var gears: Array[String] = ["auto"]
            if lib.supports_gear_override(id):
                gears = ["none","sword","staff"]
            for override: String in gears:
                var gear := lib.get_gear(id,override)
                var dur := lib.duration(id)
                for n: int in range(ceili(dur*120.0)+1):
                    var t := minf(float(n)/120.0,dur)
                    _check_pose(rig,lib.sample_pose(id,t,override),gear,left,id)
                if lib.loops(id):
                    _expect(_equal_pose(lib.sample_pose(id,0.0,override),lib.sample_pose(id,dur,override),0.01),"Loop closure "+id)
                    _expect(_equal_pose(lib.sample_pose(id,0.0,override),lib.sample_pose(id,dur-0.0001,override),0.5),"Near loop seam "+id)
                else:
                    _expect(_equal_pose(lib.sample_pose(id,dur,override),lib.sample_pose(id,dur+1.0,override),0.01),"One-shot hold "+id)
    _expect(_equal_pose(lib.sample_pose("run_start",lib.duration("run_start")),lib.sample_pose("run",0.0),0.01),"Start/run join")
    _expect(_equal_pose(lib.sample_pose("run_stop",0.0),lib.sample_pose("run",0.0),0.01),"Run/stop join")
    _expect(_equal_pose(lib.sample_pose("knockdown",lib.duration("knockdown")),lib.sample_pose("get_up",0.0),0.01),"Knockdown/get-up join")
    _expect(_equal_pose(lib.sample_pose("death",lib.duration("death")),lib.sample_pose("dead_hold",0.0),0.01),"Death hold join")
    var air := lib.sample_pose("jump",0.49)
    var heel: Vector2 = air["r_heel"]
    var toe: Vector2 = air["l_toe"]
    _expect(maxf(heel.y,toe.y)<-100.0,"Jump apex is airborne")
    # Drill boundaries are position joins, not a claim of velocity/foot lock.
    var seams := {"warrior_drill":[0.64,0.82,2.08,2.26],"mage_drill":[1.6,1.76,2.66,2.82,3.55,3.71]}
    for id: String in seams:
        for t: float in seams[id]:
            _expect(_equal_pose(lib.sample_pose(id,t-0.0001),lib.sample_pose(id,t+0.0001),1.0),"Drill position join "+id)
    rig.queue_free()
    await process_frame

    var lab := LAB.instantiate()
    root.add_child(lab)
    lab.set_process(false)
    await process_frame
    _expect(bool(lab.get("_started")),"Lab startup")
    var variants: Array = lab.get("_rigs")
    _expect(variants.size()==2,"Close-up and gameplay-scale")
    if variants.size()==2:
        var close: Rig = variants[0]
        lab.call("_select_clip","run")
        lab.call("_set_gear",2)
        _expect(close.get_equipment()=="sword","Locomotion sword selection")
        lab.call("_set_gear",3)
        _expect(close.get_equipment()=="staff","Locomotion staff selection")
        lab.call("_select_clip","cast")
        _expect(close.get_equipment()=="staff","Automatic Mage gear")
        lab.call("_seek",0.34)
        _expect(bool(lab.get("_paused")),"Scrub pauses")
        var grip := close.get_slot("main_hand")
        lab.call("_set_mirror",true)
        _expect(close.get_slot("main_hand").distance_to(Vector2(-grip.x,grip.y))<0.05,"Lab mirror")
        lab.call("_step",1)
        _expect(absf(float(lab.get("_time"))-(0.34+1.0/60.0))<0.0001,"Frame stepping")
        lab.call("_select_clip","warrior_drill")
        _expect(close.get_equipment()=="sword","Warrior drill gear")
        lab.call("_replay")
        lab.call("_set_speed",4)
        lab.call("_process",2.0)
        _expect(bool(lab.get("_paused")),"One-shot terminal hold")
        lab.call("_replay")
        _expect(absf(float(lab.get("_time")))<0.0001 and not bool(lab.get("_paused")),"Replay")
    print("ORIGINAL MOTION V0.7 samples=",samples," failures=",failures)
    quit(0 if failures==0 else 1)
