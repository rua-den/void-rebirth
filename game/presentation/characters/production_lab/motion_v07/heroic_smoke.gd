extends SceneTree
## Heroic-pose scope, exact ready/contact parity, silhouette proxies and A/B.
const Lib = preload("res://game/presentation/characters/production_lab/motion_v07/motion_library.gd")
const Rig = preload("res://game/presentation/characters/production_lab/motion_v07/original_rig.gd")
const LAB: PackedScene = preload("res://game/presentation/characters/production_lab/motion_v07/polish_lab.tscn")
const BASE := "res://game/presentation/characters/production_lab/motion_v07/heroic_baseline.json"
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _expect(ok: bool,detail: String) -> void:
    if not ok:
        failures+=1
        if failures<=20:
            push_error(detail)

func _pose_equal(a: Dictionary,b: Dictionary,eps: float=0.03) -> bool:
    for key: String in a:
        if a[key] is Vector2:
            var point: Vector2 = a[key]
            if point.distance_to(b[key])>eps:
                return false
    return true

func _knee(p: Dictionary,side: String) -> float:
    return rad_to_deg(2.0*asin(clampf(float(p[side+"_reach"])/152.0,0.0,1.0)))

func _run() -> void:
    var a := Lib.new()
    var b := Lib.new()
    if not a.load_library(BASE) or not b.load_library():
        push_error(a.error+" "+b.error)
        quit(1)
        return
    _expect(absf(b.duration("slash_1")-0.52)<0.000001,"Slash duration")
    # V0.7.3 intentionally revises Cast. Retain the historical V0.7.2
    # Cast-parity assertion against its frozen checkpoint; the new
    # cast_smoke checks current Cast and current Slash parity separately.
    var checkpoint := Lib.new()
    if not checkpoint.load_library("res://game/presentation/characters/production_lab/motion_v07/cast_baseline.json"):
        push_error(checkpoint.error)
        quit(1)
        return
    for id: String in ["run","cast"]:
        var reference := b if id=="run" else checkpoint
        var period := reference.duration(id)
        for i: int in range(ceili(period*1000.0)+1):
            var t := minf(float(i)/1000.0,period)
            _expect(_pose_equal(a.sample_pose(id,t),reference.sample_pose(id,t)),id+" V0.7.2 control parity")
    for t: float in [0.0,0.52]:
        _expect(_pose_equal(a.sample_pose("slash_1",t),b.sample_pose("slash_1",t)),"Ready endpoints")
    for i: int in 521:
        var t := float(i)/1000.0
        var old := a.sample_pose("slash_1",t)
        var current := b.sample_pose("slash_1",t)
        for joint: String in ["r_heel","r_toe","l_heel","l_toe","r_ankle","l_ankle"]:
            var point: Vector2 = old[joint]
            _expect(point.distance_to(current[joint])<0.03,"Ground anchors")
        var controls := b.sample_controls("slash_1",t)
        for side: String in ["r","l"]:
            _expect(float(controls[side+"low"])-float(controls[side+"u"])>=0.0,"Elbow reversal")
    var load := b.sample_pose("slash_1",0.125)
    var extension := b.sample_pose("slash_1",0.225)
    var settle := b.sample_pose("slash_1",0.340)
    _expect(_knee(load,"r")-_knee(load,"l")>15.0,"Load weight contrast")
    _expect(_knee(extension,"l")-_knee(extension,"r")>20.0,"Extension weight contrast")
    var wrist: Vector2 = load["r_wrist"]
    _expect(wrist.distance_to(load["l_wrist"])>120.0,"Open load silhouette")
    var ext_wrist: Vector2 = extension["r_wrist"]
    _expect(ext_wrist.distance_to(extension["l_wrist"])>120.0,"Open extension silhouette")
    _expect(float(settle["l_reach"])<float(extension["l_reach"]),"Settle compression")
    var lab := LAB.instantiate()
    root.add_child(lab)
    lab.set_process(false)
    await process_frame
    _expect(bool(lab.get("_started")),"A/B startup")
    lab.call("_select_index",1)
    lab.call("_seek",0.225)
    var rigs: Array = lab.get("_rigs")
    _expect(rigs.size()==4,"Four synchronized views")
    if rigs.size()==4:
        var grip: Array[Vector2] = []
        for rig: Rig in rigs:
            grip.append(rig.get_slot("main_hand"))
            _expect(rig.is_armed(),"Props visible")
        lab.call("_set_body_only",true)
        for i: int in rigs.size():
            var rig: Rig = rigs[i]
            _expect(not rig.is_armed(),"Body-only prop hidden")
            _expect(rig.get_slot("main_hand").distance_to(grip[i])<0.03,"Grip pose unchanged by hide")
        lab.call("_set_body_only",false)
        for rig: Rig in rigs:
            _expect(rig.is_armed(),"Props restored")
        lab.call("_set_mirror",true)
        for i: int in rigs.size():
            var rig: Rig = rigs[i]
            _expect(rig.get_slot("main_hand").distance_to(Vector2(-grip[i].x,grip[i].y))<0.05,"Mirrored grip")
    print("HEROIC SLASH V0.7.2 failures=",failures)
    quit(0 if failures==0 else 1)
