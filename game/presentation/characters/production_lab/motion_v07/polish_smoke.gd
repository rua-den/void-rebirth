extends SceneTree
## Runtime assertions supplement the existing full V0.7 smoke; they do not
## replace the independent reviewer's continuous Godot footage.
const Lib = preload("res://game/presentation/characters/production_lab/motion_v07/motion_library.gd")
const Rig = preload("res://game/presentation/characters/production_lab/motion_v07/original_rig.gd")
const LAB: PackedScene = preload("res://game/presentation/characters/production_lab/motion_v07/polish_lab.tscn")
const BASE := "res://game/presentation/characters/production_lab/motion_v07/polish_baseline.json"
var failures := 0
var samples := 0

func _initialize() -> void:
    call_deferred("_run")

func _expect(ok: bool,detail: String) -> void:
    if not ok:
        failures+=1
        if failures<=24:
            push_error(detail)

func _weapon_head_clearance(rig: Rig) -> float:
    var weapon: Node2D = rig.get("_weapon")
    var parent: Node2D = rig.get("_staff") if rig.get_equipment()=="staff" else weapon
    var head := rig.get_joint("head")
    var distance := INF
    for child: Node in parent.get_children():
        if child is Polygon2D and child.is_visible_in_tree():
            var poly := child as Polygon2D
            var points := PackedVector2Array()
            for point: Vector2 in poly.polygon:
                points.append(rig.to_local(poly.to_global(point)))
            if Geometry2D.is_point_in_polygon(head,points):
                return -40.0
            for i: int in points.size():
                var nearest := Geometry2D.get_closest_point_to_segment(head,points[i],points[(i+1)%points.size()])
                distance = minf(distance,nearest.distance_to(head))
    return distance-40.0

func _run() -> void:
    var before := Lib.new()
    var after := Lib.new()
    if not before.load_library(BASE) or not after.load_library():
        push_error("Polish library failed: "+before.error+" "+after.error)
        quit(1)
        return
    _expect(after.get_ids().size()==35 and before.get_ids().size()==3,"Scope")
    _expect(absf(after.duration("run")-0.64)<0.000001,"Run cadence")
    var rig := Rig.new()
    root.add_child(rig)
    await process_frame
    var min_head := INF
    var max_head := -INF
    var old_min := INF
    var old_max := -INF
    for i: int in 641:
        var t := float(i)/1000.0
        var a := before.sample_pose("run",t)
        var b := after.sample_pose("run",t)
        var old_head: Vector2 = a["head"]
        var head: Vector2 = b["head"]
        old_min = minf(old_min,old_head.y)
        old_max = maxf(old_max,old_head.y)
        min_head = minf(min_head,head.y)
        max_head = maxf(max_head,head.y)
        for id: String in ["r_heel","r_toe","l_heel","l_toe","r_ankle","l_ankle"]:
            var point: Vector2 = a[id]
            _expect(point.distance_to(b[id])<0.03,"Run contact path changed: "+id)
    _expect(max_head-min_head<old_max-old_min,"Head bob must not increase")
    # Finite differences at each touchdown and takeoff, including the
    # loop seam. Small tolerance accounts for Vector2 float precision.
    for t: float in [0.0,0.20,0.32,0.52,0.64]:
        var eps := 0.0001
        var a := after.sample_pose("run",t-eps)
        var b := after.sample_pose("run",t)
        var c := after.sample_pose("run",t+eps)
        for id: String in ["hip","head","r_ankle","l_ankle"]:
            var p0: Vector2 = a[id]
            var p1: Vector2 = b[id]
            var p2: Vector2 = c[id]
            _expect(((p2-p1)/eps-(p1-p0)/eps).length()<8.0,"Run velocity seam "+id)
    for left: bool in [false,true]:
        rig.set_facing_left(left)
        for id: String in ["slash_1","cast"]:
            var gear := after.get_gear(id)
            var period := after.duration(id)
            _expect(absf(period-before.duration(id))<0.000001,"One-shot duration "+id)
            for n: int in range(ceili(period*1000.0)+1):
                var t := minf(float(n)/1000.0,period)
                rig.sample_original(after.sample_pose(id,t),gear)
                _expect(rig.get_slot("main_hand").distance_to(rig.get_joint("r_wrist"))<0.04,"Grip "+id)
                _expect(rig.visible_weapon_floor_y()<=0.06,"Weapon floor "+id)
                _expect(_weapon_head_clearance(rig)>0.0,"Weapon/head silhouette "+id)
                samples+=1
            var old_end := before.sample_pose(id,period)
            var end := after.sample_pose(id,period)
            for joint: String in ["hip","head","r_wrist","l_wrist","r_ankle","l_ankle","sword"]:
                var point: Vector2 = old_end[joint]
                _expect(point.distance_to(end[joint])<0.03,"Ready endpoint "+id)
    rig.queue_free()
    await process_frame
    var lab := LAB.instantiate()
    root.add_child(lab)
    lab.set_process(false)
    await process_frame
    _expect(bool(lab.get("_started")),"A/B lab startup")
    var variants: Array = lab.get("_rigs")
    _expect(variants.size()==4,"A/B close/game scale")
    if variants.size()==4:
        lab.call("_replay")
        lab.call("_process",6.41)
        _expect(absf(float(lab.get("_elapsed"))-6.41)<0.0001,"Ten loops on common clock")
        lab.call("_set_speed",0)
        lab.call("_process",0.4)
        _expect(absf(float(lab.get("_elapsed"))-6.51)<0.0001,"Quarter speed")
        lab.call("_select_index",1)
        lab.call("_set_speed",2)
        lab.call("_process",1.0)
        _expect(bool(lab.get("_paused")) and absf(float(lab.get("_elapsed"))-0.52)<0.0001,"Full slash terminal hold")
        lab.call("_replay")
        lab.call("_select_index",2)
        lab.call("_seek",0.32)
        _expect(bool(lab.get("_paused")),"Cast scrub")
        for i: int in 4:
            var character: Rig = variants[i]
            _expect(character.get_equipment()=="staff","Matched staff")
    print("POLISH smoke weapon samples=",samples," failures=",failures)
    quit(0 if failures==0 else 1)
