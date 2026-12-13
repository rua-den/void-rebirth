extends SceneTree
## Runtime geometry, actual bone hierarchy, grip, mirror and transitions.
const M = preload("res://game/presentation/characters/production_lab/motion_v05/motion.gd")
const Stick = preload("res://game/presentation/characters/production_lab/motion_v05/stickman.gd")
const LabScene: PackedScene = preload("res://game/presentation/characters/production_lab/motion_v05/motion_lab.tscn")
var _failures := 0
var _samples := 0

func _initialize() -> void:
    call_deferred("_run")

func _expect(ok: bool, detail: String) -> void:
    if not ok:
        _failures += 1
        if _failures <= 20:
            push_error(detail)

func _near(a: float,b: float,eps: float = 0.03) -> bool:
    return absf(a-b)<=eps

func _point(rig: Stick, id: String, p: Vector2, left: bool) -> void:
    var expected := Vector2(-p.x if left else p.x,p.y)
    _expect(rig.get_joint(id).distance_to(expected)<0.03,"Bone endpoint "+id)

func _check_pose(rig: Stick, left: bool) -> void:
    var p := rig.get_pose_data()
    _point(rig,"hip",p["hip"],left)
    _point(rig,"neck",p["neck"],left)
    _point(rig,"head",p["head"],left)
    for s: String in ["r","l"]:
        var hip: Vector2 = p["hip"]
        var shoulder: Vector2 = p["shoulder"]
        var knee: Vector2 = p[s+"_knee"]
        var ankle: Vector2 = p[s+"_ankle"]
        var elbow: Vector2 = p[s+"_elbow"]
        var wrist: Vector2 = p[s+"_wrist"]
        var heel: Vector2 = p[s+"_heel"]
        var toe: Vector2 = p[s+"_toe"]
        _expect(_near(hip.distance_to(knee),M.LEG) and _near(knee.distance_to(ankle),M.LEG),"Leg length")
        _expect(_near(shoulder.distance_to(elbow),M.UPPER_ARM) and _near(elbow.distance_to(wrist),M.FOREARM),"Arm length")
        _expect(float(p[s+"_reach"]) < 2.0*M.LEG,"Reach")
        _expect(maxf(heel.y,toe.y)+M.FOOT_RADIUS <= 0.03,"Sole floor")
        _point(rig,s+"_shoulder",shoulder,left)
        _point(rig,s+"_elbow",elbow,left)
        _point(rig,s+"_wrist",wrist,left)
        _point(rig,s+"_knee",knee,left)
        _point(rig,s+"_ankle",ankle,left)
    _expect(rig.get_slot("main_hand").distance_to(rig.get_joint("r_wrist"))<0.03,"Main hand attachment")
    _expect(rig.get_slot("off_hand").distance_to(rig.get_joint("l_wrist"))<0.03,"Off hand attachment")
    _expect(rig.get_slot("vfx_feet").length()<0.03,"Ground origin")
    if rig.is_armed():
        var direction: Vector2 = p["sword"]
        var wrist: Vector2 = p["r_wrist"]
        var tip := wrist+direction*124.0
        if left: tip.x = -tip.x
        _expect(rig.get_weapon_tip().distance_to(tip)<0.04,"Sword follows actual grip and angle")
        _expect(tip.y<=0.03,"Sword tip floor")
    _samples += 1

func _run() -> void:
    var rig := Stick.new()
    root.add_child(rig)
    await process_frame
    _expect(rig.get_bone_count()==15 and rig.get_slot_count()==8,"Hierarchy/slots")
    var peak := 0.0
    for left: bool in [false,true]:
        rig.set_facing_left(left)
        for armed: bool in [false,true]:
            for i: int in 721:
                var t := float(i)/1000.0
                rig.sample_run(t,armed)
                _check_pose(rig,left)
                var p := rig.get_pose_data()
                var a := M.gait_foot(t)
                var b := M.gait_foot(t+M.HALF)
                var r: Vector2 = p["r_ankle"]
                var l: Vector2 = p["l_ankle"]
                _expect(_near(r.x,a.x) and _near(l.x,b.x),"Ankle trajectory")
                peak = maxf(peak,minf(a.y,b.y))
                for side: String in ["r","l"]:
                    var phase := fposmod(t+(0.0 if side=="r" else M.HALF),M.CYCLE)
                    if phase <= M.STANCE:
                        var pitch := a.z if side=="r" else b.z
                        var is_heel := pitch < 0.0
                        var end_name := "_heel" if is_heel else "_toe"
                        var support: Vector2 = p[side+end_name]
                        var expected_x := 50.0-M.BELT_SPEED*phase+(-12.0 if is_heel else 18.0)
                        _expect(_near(support.x,expected_x) and _near(support.y+M.FOOT_RADIUS,0.0),"Rolling sole support belt lock")
                if not armed:
                    var q := M.solve(M.run(t+M.HALF,false))
                    var other: Vector2 = q["l_ankle"]
                    var other_wrist: Vector2 = q["l_wrist"]
                    var wrist: Vector2 = p["r_wrist"]
                    _expect(r.distance_to(other)<0.03 and wrist.distance_to(other_wrist)<0.03,"Half-cycle symmetry")
        for i: int in 361:
            rig.sample_sequence(float(i)/120.0)
            _check_pose(rig,left)
    _expect(peak>=8.0 and peak<=13.0,"Flight envelope")
    # Position continuity across every authored transition, including wrap.
    for t: float in [0.0,1.44,1.62,1.82,1.94,2.10,2.28,3.0]:
        var a := M.solve(M.sequence(t-0.0001))
        var b := M.solve(M.sequence(t+0.0001))
        for id: String in ["hip","head","r_ankle","l_ankle","r_wrist","l_wrist"]:
            var pa: Vector2 = a[id]
            var pb: Vector2 = b[id]
            _expect(pa.distance_to(pb)<1.0,"Transition position "+id)
    var before := M.solve(M.sequence(1.62))
    var strike := M.solve(M.sequence(1.82))
    var a: Vector2 = before["r_wrist"]
    var b: Vector2 = strike["r_wrist"]
    _expect(b.x-a.x>120.0,"Directional strike")
    rig.queue_free()
    await process_frame
    # Instantiate the actual comparison scene; no V0.4 ZIP needed.
    var lab := LabScene.instantiate()
    root.add_child(lab)
    await process_frame
    var variants: Array = lab.get("_new")
    _expect(variants.size()==2,"Close and game-scale V0.5")
    if variants.size()==2:
        var close: Stick = variants[0]
        lab.call("_set_weapon",true)
        _expect(close.is_armed(),"Lab equipment toggle")
        lab.call("_set_action",true)
        lab.call("_seek",1.82)
        _expect(close.is_armed() and bool(lab.get("_paused")),"Action sequence seek")
        var before_mirror := close.get_slot("main_hand")
        lab.call("_set_mirror",true)
        _expect(close.get_slot("main_hand").distance_to(Vector2(-before_mirror.x,before_mirror.y))<0.03,"Lab mirror")
        lab.call("_set_action",false)
        lab.call("_set_weapon",false)
        _expect(not close.is_armed(),"Return to unarmed run")
    print("MOTION V0.5 samples=",_samples," flight=",peak," failures=",_failures)
    quit(0 if _failures==0 else 1)
