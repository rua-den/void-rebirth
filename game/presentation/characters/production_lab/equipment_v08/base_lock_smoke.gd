extends SceneTree
const Lib = preload("res://game/presentation/characters/production_lab/equipment_v08/equipment_library.gd")
const Rig = preload("res://game/presentation/characters/production_lab/equipment_v08/equipment_rig.gd")
const Rate = preload("res://game/presentation/characters/production_lab/equipment_v08/motion_rate.gd")
const LOCK := "res://game/presentation/characters/production_lab/equipment_v08/character_lock.json"
const REVISED := ["cast_release","combo_3","heavy_slash","mage_drill","warrior_drill"]
var failures := 0
var samples := 0

func _initialize() -> void:
    call_deferred("_run")

func _expect(ok: bool,detail: String) -> void:
    if not ok:
        failures += 1
        if failures<=24:
            push_error(detail)

func _equal(a: Dictionary,b: Dictionary) -> bool:
    if a.is_empty() or b.is_empty():
        return false
    for id: String in a:
        if a[id] is Vector2:
            var point: Vector2 = a[id]
            if point.distance_to(b[id])>0.03:
                return false
    return true

func _head_clearance(rig: Rig) -> float:
    var root_prop: Node2D = rig.get("_weapon")
    var part: Node2D = rig.get("_staff") if rig.get_equipment()=="staff" else root_prop
    var head := rig.get_joint("head")
    var distance := INF
    for child: Node in part.get_children():
        if child is Polygon2D and child.is_visible_in_tree():
            var poly := child as Polygon2D
            var points := PackedVector2Array()
            for v: Vector2 in poly.polygon:
                points.append(rig.to_local(poly.to_global(v)))
            if Geometry2D.is_point_in_polygon(head,points):
                return -40.0
            for i: int in points.size():
                distance = minf(distance,Geometry2D.get_closest_point_to_segment(head,points[i],points[(i+1)%points.size()]).distance_to(head))
    return distance-40.0

func _run() -> void:
    var lib := Lib.new()
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(LOCK))
    if not lib.load_library() or not raw is Dictionary:
        push_error("Lock load: "+lib.error)
        quit(1)
        return
    var manifest: Dictionary = raw["motion"]["clips"]
    _expect(manifest.size()==41 and lib.get_ids().size()==41,"Exact motion inventory")
    var rig := Rig.new()
    root.add_child(rig)
    await process_frame
    _expect(rig.get_bone_count()==15 and rig.get_slot_count()==8 and rig.get_mount_ids().size()==17,"Rig contract")
    for id: String in raw["rig"]["mount_ids"]:
        _expect(rig.get_mount_ids().has(id),"Mount "+id)
    var palette := rig.get_body_palette()
    _expect(palette["primary"]==Color("17171c") and palette["far_limb"]==Color("29292f"),"Body palette")
    _expect(palette["primary"]==Color(String(raw["body"]["primary"])) and palette["far_limb"]==Color(String(raw["body"]["far_limb"])),"Manifest palette")
    var body_contract: Dictionary = raw["body"]
    for spec: Array in [[21.0,"torso_width_px"],[15.0,"upper_arm_width_px"],[14.0,"forearm_width_px"],[18.0,"thigh_width_px"],[16.0,"shin_width_px"],[15.0,"neck_width_px"]]:
        _expect(absf(rig.body_stroke_width(float(spec[0]))-float(body_contract[spec[1]]))<0.00001,"Rendered stroke width "+String(spec[1]))
    _expect(absf(Rig.BODY_WIDTH_SCALE-float(body_contract["body_width_scale"]))<0.00001,"Shared width scale")
    var armor: Array = rig.get("_armor_parts")
    for part: Node2D in armor:
        _expect(not part.is_visible_in_tree(),"Armor default OFF")
    for id: String in lib.get_ids():
        var s := lib.get_animation_stats(id)
        var m: Dictionary = manifest[id]
        _expect(absf(float(s["duration"])-float(m["duration"]))<0.000001 and s["loop"]==m["loop"] and s["gear"]==m["gear"] and s["channel"]==m["channel"],"Motion metadata "+id)
        _expect(absf(float(s["reference_stride_px"])-float(m["reference_stride_px"]))<0.001,"Stride metadata "+id)
        for phase: float in [0.0,0.25,0.5,0.75,1.0]:
            _expect(_equal(lib.sample_phase(id,phase),lib.sample_pose(id,phase*lib.duration(id))),"Phase sampling "+id)
    _expect(absf(Rate.preview_duration(0.52,"attack_speed",1.25,3.0,4.0)-0.416)<0.000001,"Attack isolated rate")
    _expect(absf(Rate.preview_duration(0.72,"cast_speed",4.0,1.5,3.0)-0.48)<0.000001,"Cast isolated rate")
    _expect(absf(Rate.preview_duration(0.64,"move_speed",4.0,3.0,2.0)-0.32)<0.000001,"Move isolated rate")
    _expect(absf(Rate.preview_duration(0.35,"fixed",4.0,3.0,2.0)-0.35)<0.000001,"Fixed independent")
    _expect(Rate.preview_duration(0.52,"attack_speed",0.0)==-1.0 and Rate.preview_duration(0.52,"unknown")==-1.0,"Reject invalid rate/channel")
    _expect(Rate.phase_from_elapsed(0.1,0.0,false)==-1.0 and Rate.phase_from_elapsed(-0.1,1.0,false)==-1.0,"Reject invalid timing")
    _expect(absf(Rate.phase_from_elapsed(0.208,0.416,false)-0.5)<0.000001,"Authoritative normalized phase")
    _expect(absf(Rate.phase_from_distance(150.0,100.0)-0.5)<0.000001,"Distance-driven gait")
    _expect(lib.sample_phase("run",-1.0).is_empty() and lib.sample_phase("missing",0.5).is_empty(),"Invalid phase or ID")
    var min_clear := INF
    for left: bool in [false,true]:
        rig.set_facing_left(left)
        _expect(rig.get_body_palette()==palette,"Mirror invariant palette")
        for id: String in lib.get_ids():
            var dur := lib.duration(id)
            var gear := lib.get_gear(id)
            for i: int in range(ceili(dur*240.0)+1):
                var t := minf(float(i)/240.0,dur)
                var p := lib.sample_pose(id,t)
                rig.sample_equipment(p,gear,lib.draw_weight(id,t))
                for side: String in ["r","l"]:
                    var tip := rig.bare_tip(side)
                    var ankle: Vector2 = p[side+"_ankle"]
                    var heel: Vector2 = p[side+"_heel"]
                    var toe: Vector2 = p[side+"_toe"]
                    _expect(absf(tip.x-ankle.x)<0.001,"No horizontal bare foot")
                    _expect(absf(tip.y-maxf(ankle.y,maxf(heel.y,toe.y)))<0.001 and tip.y+8.0<=0.06,"Bare sole envelope "+id)
                    var draw_tip := rig.bare_draw_tip(side)
                    _expect(absf(draw_tip.x-tip.x)<0.001 and absf(draw_tip.y+rig.body_stroke_width(16.0)*0.5-(tip.y+8.0))<0.001,"Wider visible cap preserves the solved sole envelope "+id)
                if id in REVISED:
                    var clear := _head_clearance(rig)
                    min_clear = minf(min_clear,clear)
                    _expect(clear>1.0,"Revised weapon/head clearance "+id)
                    _expect(rig.visible_weapon_floor_y()<=0.06,"Revised weapon floor "+id)
                samples += 1
    print("BASE LOCK samples=",samples," min_head_clearance=",min_clear," failures=",failures)
    quit(0 if failures==0 else 1)
