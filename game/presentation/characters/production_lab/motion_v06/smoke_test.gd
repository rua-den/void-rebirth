extends SceneTree
const Clip = preload("res://game/presentation/characters/production_lab/motion_v06/external_clip.gd")
const Rig = preload("res://game/presentation/characters/production_lab/motion_v06/retarget_rig.gd")
const Stick = preload("res://game/presentation/characters/production_lab/motion_v05/stickman.gd")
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

func _clock_fixture(loops: bool) -> Dictionary:
    # Original synthetic angles only, no licensed source data required.
    var angles: Array = [-PI/2.0,-PI/2.0,1.4,1.8,0.0,1.1,0.3,1.8,1.4,0.0,2.0,0.8]
    var frames: Array = []
    for i: int in (60 if loops else 120):
        frames.append({"root":[0,-140],"angles":angles.duplicate()})
    return {"schema_version":1,"clip":"synthetic clock fixture","fps":60,
        "duration":1.0 if loops else 2.0,"loop":loops,"frames":frames}

func _check_reference(lab: Node, expected_phase: float) -> void:
    var phase := float(lab.get("_reference_phase"))
    _expect(absf(phase-expected_phase)<0.00001,"Independent reference clock")
    var expected := M.solve(M.run(expected_phase,false))
    var old: Array = lab.get("_baseline")
    _expect(old.size()==2,"Two reference rigs")
    for rig: Stick in old:
        for side: String in ["r","l"]:
            var p: Vector2 = expected[side+"_ankle"]
            _expect(rig.get_joint(side+"_ankle").distance_to(p)<0.05,"Reference ankle follows independent phase")

func _test_comparison_clocks() -> void:
    # Exercise the actual lab with an intentionally mismatched 1-second
    # source period. This reproduces Milo's P1 on a fresh clone.
    var lab := LAB.instantiate()
    var source: Clip = lab.get("_clip")
    _expect(source.configure(_clock_fixture(true)),"Loop clock fixture")
    root.add_child(lab)
    lab.set_process(false)
    await process_frame
    _expect(bool(lab.get("_started")),"Synthetic lab startup")
    for speed_index: int in [0,1,2,3,4]:
        lab.call("_set_speed",speed_index)
        var speed: float = [0.25,0.5,1.0,2.0,4.0][speed_index]
        lab.call("_seek",0.999)
        _check_reference(lab,fposmod(0.999,M.CYCLE))
        var old: Array = lab.get("_baseline")
        var rig: Stick = old[0]
        var before_l := rig.get_joint("l_ankle")
        var before_r := rig.get_joint("r_ankle")
        lab.call("_set_pause",false)
        lab.call("_process",0.002/speed)
        _expect(absf(float(lab.get("_time"))-0.001)<0.00001,"Source wraps at its own period")
        _check_reference(lab,fposmod(1.001,M.CYCLE))
        _expect(before_l.distance_to(rig.get_joint("l_ankle"))<3.0 and before_r.distance_to(rig.get_joint("r_ankle"))<3.0,"No false ankle jump at source seam")
        # Multi-cycle delta and a subsequent manual step preserve phase.
        lab.call("_process",7.013/speed)
        _expect(absf(float(lab.get("_time"))-0.014)<0.00001,"Multiple source loops")
        _check_reference(lab,fposmod(8.014,M.CYCLE))
        lab.call("_step",1)
        _check_reference(lab,fposmod(8.014+1.0/60.0,M.CYCLE))
        var phase := float(lab.get("_reference_phase"))
        lab.call("_process",1.0)
        _check_reference(lab,phase)
        lab.call("_step",-1)
        _check_reference(lab,fposmod(8.014,M.CYCLE))
    lab.call("_seek",1.0)
    _check_reference(lab,fposmod(1.0,M.CYCLE))
    lab.call("_set_speed",2)
    lab.call("_set_pause",false)
    lab.call("_process",0.001)
    _check_reference(lab,fposmod(1.001,M.CYCLE))
    lab.queue_free()
    await process_frame

    var one := LAB.instantiate()
    var one_source: Clip = one.get("_clip")
    _expect(one_source.configure(_clock_fixture(false)),"One-shot clock fixture")
    root.add_child(one)
    one.set_process(false)
    await process_frame
    one.call("_seek",1.99)
    one.call("_set_pause",false)
    one.call("_process",0.5)
    _expect(absf(float(one.get("_time"))-2.0)<0.00001 and bool(one.get("_paused")),"One-shot terminal pause")
    _check_reference(one,fposmod(2.0,M.CYCLE))
    one.call("_process",1.0)
    _check_reference(one,fposmod(2.0,M.CYCLE))
    # A real pause toggle shares the same replay path as Space.
    var button: CheckButton = one.get("_pause")
    button.button_pressed = false
    _expect(absf(float(one.get("_time")))<0.00001 and not bool(one.get("_paused")),"One-shot button replay")
    _check_reference(one,0.0)
    one.call("_process",0.1)
    _check_reference(one,0.1)
    one.queue_free()
    await process_frame
    print("COMPARISON CLOCK regression: five speeds, mismatch seam, seek, step, pause, one-shot replay")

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
    lab.queue_free()
    await process_frame
    await _test_comparison_clocks()
    print("EXTERNAL MOTION SMOKE samples=",samples," failures=",failures)
    quit(0 if failures==0 else 1)
