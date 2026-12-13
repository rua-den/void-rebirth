extends SceneTree
const Clip = preload("res://game/presentation/characters/production_lab/motion_v06/external_clip.gd")
const Rig = preload("res://game/presentation/characters/production_lab/motion_v06/retarget_rig.gd")
const M = preload("res://game/presentation/characters/production_lab/motion_v05/motion.gd")
const LAB: PackedScene = preload("res://game/presentation/characters/production_lab/motion_v06/external_lab.tscn")
var failures := 0
var samples := 0

func _initialize() -> void:
    call_deferred("_run")

func _expect(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        if failures <= 20:
            push_error(message)

func _check(rig: Rig, p: Dictionary, mirror: bool) -> void:
    rig.set_facing_left(mirror)
    rig.sample_external(p,true)
    _expect(rig.get_bone_count()==15 and rig.get_slot_count()==8,"Rig contract")
    var hip: Vector2 = p["hip"]
    var shoulder: Vector2 = p["shoulder"]
    for s: String in ["r","l"]:
        var knee: Vector2 = p[s+"_knee"]
        var ankle: Vector2 = p[s+"_ankle"]
        var elbow: Vector2 = p[s+"_elbow"]
        var wrist: Vector2 = p[s+"_wrist"]
        _expect(absf(hip.distance_to(knee)-M.LEG)<0.03 and absf(knee.distance_to(ankle)-M.LEG)<0.03,"Leg lengths")
        _expect(absf(shoulder.distance_to(elbow)-M.UPPER_ARM)<0.03 and absf(elbow.distance_to(wrist)-M.FOREARM)<0.03,"Arm lengths")
        _expect(rig.get_joint(s+"_wrist").distance_to(Vector2(-wrist.x if mirror else wrist.x,wrist.y))<0.05,"Actual bone endpoint")
    _expect(rig.get_slot("main_hand").distance_to(rig.get_joint("r_wrist"))<0.03,"Handle socket")
    var wrist: Vector2 = p["r_wrist"]
    var axis: Vector2 = p["sword"]
    var tip := wrist+axis*124.0
    if mirror:
        tip.x = -tip.x
    _expect(rig.get_weapon_tip().distance_to(tip)<0.05,"Sword orientation")
    samples += 1

func _run() -> void:
    var clip := Clip.new()
    var a: Array = [-PI/2.0,-PI/2.0,1.4,1.8,0.0,1.1,0.3,1.8,1.4,0.0,2.0,0.8]
    var b := a.duplicate()
    b[3] = 1.5
    b[6] = 0.8
    var fixture := {"schema_version":1,"clip":"synthetic unit fixture","fps":60,"duration":2.0/60.0,"loop":true,"frames":[{"root":[0,-140],"angles":a},{"root":[3,-138],"angles":b}]}
    _expect(clip.configure(fixture),"Fixture configuration")
    var rig := Rig.new()
    root.add_child(rig)
    await process_frame
    for mirror: bool in [false,true]:
        for i: int in 8:
            _check(rig,clip.sample(float(i)/240.0),mirror)
    var start: Dictionary = clip.sample(0.0)
    var wrap: Dictionary = clip.sample(clip.duration)
    var start_wrist: Vector2 = start["r_wrist"]
    _expect(start_wrist.distance_to(wrap["r_wrist"])<0.03,"Loop wrap")
    var invalid := fixture.duplicate(true)
    invalid["frames"][0]["angles"] = []
    _expect(not clip.configure(invalid),"Malformed angle array must reject")
    var real := Clip.new()
    if real.load_local():
        for mirror: bool in [false,true]:
            for n: int in range(ceili(real.duration*120.0)+1):
                _check(rig,real.sample(minf(float(n)/120.0,real.duration)),mirror)
        print("Prepared motion sampled: ",real.data["clip"])
    else:
        print("PREPARED SOURCE NOT_RUN: ",real.error)
        if "--require-source" in OS.get_cmdline_user_args():
            _expect(false,"Prepared source required")
    rig.queue_free()
    await process_frame
    var lab := LAB.instantiate()
    root.add_child(lab)
    # Runtime importer yields while building each source rig.
    for i: int in 12:
        await process_frame
    _expect(bool(lab.get("_started")),"Lab startup")
    if real.duration>0.0:
        _expect(bool(lab.get("_available")),"Prepared clip in lab")
        var native: Array = lab.get("_native")
        if real.data.has("native_atlas"):
            _expect(native.size()==2,"Native source reference not loaded")
    print("EXTERNAL MOTION SMOKE samples=",samples," failures=",failures)
    quit(0 if failures==0 else 1)
