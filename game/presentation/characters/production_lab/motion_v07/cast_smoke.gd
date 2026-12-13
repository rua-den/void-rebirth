extends SceneTree
## Cast-specific independent runtime assertions. No gameplay speed changes.
const Lib = preload("res://game/presentation/characters/production_lab/motion_v07/motion_library.gd")
const Rig = preload("res://game/presentation/characters/production_lab/motion_v07/original_rig.gd")
const LAB: PackedScene = preload("res://game/presentation/characters/production_lab/motion_v07/polish_lab.tscn")
const BASE := "res://game/presentation/characters/production_lab/motion_v07/cast_baseline.json"
var failures := 0
var samples := 0

func _initialize() -> void:
    call_deferred("_run")

func _expect(ok: bool,detail: String) -> void:
    if not ok:
        failures+=1
        if failures<=24:
            push_error(detail)

func _pose_equal(a: Dictionary,b: Dictionary) -> bool:
    for id: String in a:
        if a[id] is Vector2:
            var point: Vector2 = a[id]
            if point.distance_to(b[id])>0.03:
                return false
    return true

func _staff_distance(rig: Rig,point: Vector2) -> float:
    var parent: Node2D = rig.get("_staff")
    var distance := INF
    for child: Node in parent.get_children():
        if child is Polygon2D and child.is_visible_in_tree():
            var poly := child as Polygon2D
            var points := PackedVector2Array()
            for vertex: Vector2 in poly.polygon:
                points.append(rig.to_local(poly.to_global(vertex)))
            if Geometry2D.is_point_in_polygon(point,points):
                return 0.0
            for i: int in points.size():
                var nearest := Geometry2D.get_closest_point_to_segment(point,points[i],points[(i+1)%points.size()])
                distance = minf(distance,nearest.distance_to(point))
    return distance

func _run() -> void:
    var a := Lib.new()
    var b := Lib.new()
    if not a.load_library(BASE) or not b.load_library():
        push_error(a.error+" "+b.error)
        quit(1)
        return
    _expect(absf(b.duration("cast")-0.72)<0.000001,"Cast duration")
    for id: String in ["run","slash_1"]:
        var gears: Array[String] = ["auto"]
        if id=="run":
            gears = ["none","sword","staff"]
        for gear: String in gears:
            var duration := b.duration(id)
            for i: int in range(ceili(duration*1000.0)+1):
                var t := minf(float(i)/1000.0,duration)
                _expect(_pose_equal(a.sample_pose(id,t,gear),b.sample_pose(id,t,gear)),id+" unchanged")
    for t: float in [0.0,0.72]:
        _expect(_pose_equal(a.sample_pose("cast",t),b.sample_pose("cast",t)),"Cast ready endpoints")
    var rig := Rig.new()
    root.add_child(rig)
    await process_frame
    var min_free := INF
    var min_release := INF
    for left: bool in [false,true]:
        rig.set_facing_left(left)
        for i: int in 721:
            var t := float(i)/1000.0
            var old := a.sample_pose("cast",t)
            var p := b.sample_pose("cast",t)
            for joint: String in ["r_heel","r_toe","l_heel","l_toe","r_ankle","l_ankle"]:
                var point: Vector2 = old[joint]
                _expect(point.distance_to(p[joint])<0.03,"Cast foot anchors")
            var controls := b.sample_controls("cast",t)
            for side: String in ["r","l"]:
                _expect(float(controls[side+"low"])-float(controls[side+"u"])>=0.0,"Elbow reversal")
            rig.sample_original(p,"staff")
            var grip := rig.get_joint("r_wrist")
            var free := rig.get_joint("l_wrist")
            var head := rig.get_joint("head")
            _expect(rig.get_slot("main_hand").distance_to(grip)<0.04,"Staff grip")
            _expect(rig.visible_weapon_floor_y()<=0.06,"Staff floor")
            _expect(_staff_distance(rig,head)-40.0>0.0,"Staff/head clearance")
            var free_clearance := _staff_distance(rig,free)-9.0
            min_free = minf(min_free,free_clearance)
            _expect(free_clearance>2.0,"Free wrist/staff clearance")
            _expect(free.distance_to(head)>49.0,"Free wrist/head clearance")
            if i>=317 and i<=350:
                min_release = minf(min_release,grip.distance_to(free))
                _expect(grip.distance_to(free)>100.0 and free_clearance>40.0,"Release silhouette")
            samples+=1
    rig.queue_free()
    await process_frame
    var lab := LAB.instantiate()
    root.add_child(lab)
    lab.set_process(false)
    await process_frame
    _expect(bool(lab.get("_started")),"A/B startup")
    lab.call("_select_index",2)
    lab.call("_seek",0.32)
    var rigs: Array = lab.get("_rigs")
    _expect(rigs.size()==4,"Four synchronized views")
    if rigs.size()==4:
        var grips: Array[Vector2] = []
        for character: Rig in rigs:
            _expect(character.get_equipment()=="staff" and character.is_armed(),"Cast equipment")
            grips.append(character.get_slot("main_hand"))
        lab.call("_set_body_only",true)
        for i: int in rigs.size():
            var character: Rig = rigs[i]
            _expect(not character.is_armed(),"Body-only staff hidden")
            _expect(character.get_slot("main_hand").distance_to(grips[i])<0.04,"Hide preserves pose")
        lab.call("_set_body_only",false)
        for character: Rig in rigs:
            _expect(character.is_armed(),"Staff restored")
        lab.call("_set_mirror",true)
        for i: int in rigs.size():
            var character: Rig = rigs[i]
            _expect(character.get_slot("main_hand").distance_to(Vector2(-grips[i].x,grips[i].y))<0.05,"Mirror grip")
        lab.call("_replay")
        lab.call("_set_speed",0)
        lab.call("_process",2.88)
        _expect(bool(lab.get("_paused")) and absf(float(lab.get("_elapsed"))-0.72)<0.0001,"Quarter-speed terminal hold")
    print("HEROIC CAST samples=",samples," min_free=",min_free," release_gap=",min_release," failures=",failures)
    quit(0 if failures==0 else 1)
