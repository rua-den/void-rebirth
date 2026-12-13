extends RefCounted
## Original authored controls and procedural locomotion. No vendor motion,
## artwork, importer, root-motion authority, or gameplay event dependency.
const M = preload("res://game/presentation/characters/production_lab/motion_v05/motion.gd")
const DATA := "res://game/presentation/characters/production_lab/motion_v07/library.json"
const KEYS := ["h","lean","head","rx","rl","rf","lx","ll","lf","ru","rlow","lu","llow","sword","x","rise"]
const ANGLES := ["lean","head","rf","lf","ru","rlow","lu","llow","sword"]
var _clips: Dictionary = {}
var _drills: Dictionary = {}
var error := ""

static func _num(v: Variant) -> bool:
    return (v is float or v is int) and is_finite(float(v))

func _fail(reason: String) -> bool:
    error = reason
    _clips.clear()
    _drills.clear()
    return false

func load_library(source_path: String = DATA) -> bool:
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(source_path))
    if not raw is Dictionary or int(raw.get("schema_version",0)) != 1 or raw.get("controls") != KEYS:
        return _fail("Invalid original motion schema")
    var clips: Variant = raw.get("clips")
    var drills: Variant = raw.get("drills")
    if not clips is Dictionary or clips.is_empty() or not drills is Dictionary:
        return _fail("Missing authored clips or drills")
    for id: String in clips:
        var c: Variant = clips[id]
        if not c is Dictionary or not _num(c.get("duration")) or float(c["duration"]) <= 0.0 or not c.get("loop") is bool:
            return _fail("Invalid duration or loop: "+id)
        if not (String(c.get("gear","")) in ["none","sword","staff"]):
            return _fail("Invalid gear: "+id)
        if c.has("weight_shift"):
            var weight: Variant = c["weight_shift"]
            if id!="run" or not c.has("gait") or not weight is Array or weight.size()!=3:
                return _fail("Invalid run weight profile")
            for n: Variant in weight:
                if not _num(n) or absf(float(n))>12.0:
                    return _fail("Invalid run weight coefficient")
        if c.has("gait"):
            var g: Variant = c["gait"]
            if not g is Array or g.size()!=9:
                return _fail("Invalid gait controls: "+id)
            for n: Variant in g:
                if not _num(n):
                    return _fail("Invalid gait number: "+id)
            if float(g[0])<=0.0 or float(g[0])>=float(c["duration"]) or not bool(c["loop"]):
                return _fail("Invalid gait phase: "+id)
        else:
            var rows: Variant = c.get("keys")
            if not rows is Array or rows.size()<2:
                return _fail("Missing keys: "+id)
            var last := -1.0
            for row: Variant in rows:
                if not row is Array or row.size()!=2 or not _num(row[0]) or float(row[0])<=last:
                    return _fail("Unordered keys: "+id)
                if not row[1] is Array or row[1].size()!=KEYS.size():
                    return _fail("Invalid pose size: "+id)
                for n: Variant in row[1]:
                    if not _num(n):
                        return _fail("Invalid pose number: "+id)
                last = float(row[0])
            if float(rows[0][0])!=0.0 or absf(last-float(c["duration"]))>0.000001:
                return _fail("Key extent: "+id)
            if bool(c["loop"]) and rows[0][1]!=rows[-1][1]:
                return _fail("Loop endpoint: "+id)
    for id: String in drills:
        var d: Variant = drills[id]
        if clips.has(id) or not d is Dictionary or not d.get("ids") is Array or d["ids"].size()<2 or not _num(d.get("bridge")) or float(d["bridge"])<=0.0 or not _num(d.get("duration")):
            return _fail("Invalid drill: "+id)
        if not (String(d.get("gear","")) in ["sword","staff"]):
            return _fail("Invalid drill gear: "+id)
        var total := float(d["bridge"])*float(d["ids"].size()-1)
        for child: String in d["ids"]:
            if not clips.has(child):
                return _fail("Unknown drill clip: "+child)
            var c: Dictionary = clips[child]
            if c["group"]!="Locomotion" and c["gear"]!=d["gear"]:
                return _fail("Incompatible drill equipment: "+child)
            total += float(c["duration"])
        if absf(total-float(d["duration"]))>0.000001:
            return _fail("Drill duration: "+id)
    _clips = clips
    _drills = drills
    error = ""
    return true

func get_ids() -> Array[String]:
    var ids: Array[String] = []
    for id: String in _clips:
        ids.append(id)
    for id: String in _drills:
        ids.append(id)
    return ids

func get_label(id: String) -> String:
    return String(_drills[id]["label"] if _drills.has(id) else _clips[id]["label"])

func get_group(id: String) -> String:
    return "Action drills" if _drills.has(id) else String(_clips[id]["group"])

func duration(id: String) -> float:
    return float(_drills[id]["duration"] if _drills.has(id) else _clips[id]["duration"])

func loops(id: String) -> bool:
    return not _drills.has(id) and bool(_clips[id]["loop"])

func is_gait(id: String) -> bool:
    return _clips.has(id) and _clips[id].has("gait")

func belt_speed(id: String) -> float:
    return float(_clips[id]["gait"][1]) if is_gait(id) else 0.0

func supports_gear_override(id: String) -> bool:
    return get_group(id)=="Locomotion"

func get_gear(id: String, override: String = "auto") -> String:
    if _drills.has(id):
        return String(_drills[id]["gear"])
    if supports_gear_override(id) and override in ["none","sword","staff"]:
        return override
    return String(_clips[id]["gear"])

static func _smooth(u: float) -> float:
    u = clampf(u,0.0,1.0)
    return u*u*(3.0-2.0*u)

static func _roll(pitch: float) -> float:
    return -(-12.0 if pitch<0.0 else 18.0)*(cos(deg_to_rad(pitch))-1.0)

static func _foot(t: float, period: float, g: Array) -> Vector3:
    var s := float(g[0])
    var v := float(g[1])
    var front := float(g[2])
    var lift := float(g[3])
    var q := fposmod(t,period)
    var pitch: float
    if q<=s:
        pitch = lerpf(-13.0,0.0,_smooth(q/(s*0.28))) if q<s*0.28 else lerpf(0.0,32.0,_smooth((q-s*0.65)/(s*0.35)))
        return Vector3(front-v*q+_roll(pitch),0.0,pitch)
    var u := (q-s)/(period-s)
    var u2 := u*u
    var u3 := u2*u
    var tangent := -v*(period-s)
    var off := front-v*s+_roll(32.0)
    var touch := front+_roll(-13.0)
    var arc := pow(sin(PI*u),2.0)
    var x := (2.0*u3-3.0*u2+1.0)*off+(u3-2.0*u2+u)*tangent+(-2.0*u3+3.0*u2)*touch+(u3-u2)*tangent
    pitch = lerpf(32.0,-13.0,_smooth(u))-24.0*arc
    return Vector3(x,lift*arc,pitch)

static func _gait(c: Dictionary,t: float) -> Dictionary:
    var period := float(c["duration"])
    var g: Array = c["gait"]
    var phase := TAU*t/period
    var r := _foot(t,period,g)
    var l := _foot(t+period*0.5,period,g)
    var wave := cos(phase-0.25)
    var pose := {"h":float(g[4])+float(g[5])*cos(2.0*phase+1.0),"lean":float(g[6])+2.5*cos(2.0*phase),"head":4.0+1.5*sin(2.0*phase),
        "rx":r.x,"rl":r.y,"rf":r.z,"lx":l.x,"ll":l.y,"lf":l.z,
        "ru":-2.0-float(g[7])*wave,"rlow":79.0-float(g[8])*wave,"lu":-2.0+float(g[7])*wave,"llow":79.0+float(g[8])*wave,
        "sword":22.0,"x":0.0,"rise":0.0}
    # Run-only authored correction: preserve foot paths and exact phase-zero
    # pose; use a C1 periodic pelvis shift and counter-lean rather than bobbing
    # the head. Walk/Sprint and the archived reference have no correction.
    if c.has("weight_shift"):
        var weight: Array = c["weight_shift"]
        pose["h"] = float(pose["h"])+float(weight[0])*(1.0-cos(2.0*phase))
        pose["x"] = float(weight[1])*sin(2.0*phase)
        pose["lean"] = float(pose["lean"])+float(weight[2])*sin(2.0*phase)
    return pose

static func _slope(a: float,b: float,dt1: float,dt2: float) -> float:
    # Weighted harmonic slope. Flat/reversing segments do not overshoot.
    if a*b<=0.0:
        return 0.0
    var w1 := 2.0*dt2+dt1
    var w2 := dt2+2.0*dt1
    return (w1+w2)/(w1/a+w2/b)

static func _keys(c: Dictionary,t: float) -> Dictionary:
    var rows: Array = c["keys"]
    var i := 0
    while i<rows.size()-2 and t>=float(rows[i+1][0]):
        i+=1
    var a: Array = rows[i]
    var b: Array = rows[i+1]
    var d := float(b[0])-float(a[0])
    var u := clampf((t-float(a[0]))/d,0.0,1.0)
    var u2 := u*u
    var u3 := u2*u
    var out: Dictionary = {}
    for j: int in KEYS.size():
        var x := float(a[1][j])
        var y := float(b[1][j])
        var sec := (y-x)/d
        var m0 := 0.0
        var m1 := 0.0
        if i>0:
            var prev: Array = rows[i-1]
            var dt := float(a[0])-float(prev[0])
            m0 = _slope((x-float(prev[1][j]))/dt,sec,dt,d)
        elif bool(c["loop"]) and rows.size()>2:
            var prev: Array = rows[rows.size()-2]
            var dt := float(c["duration"])-float(prev[0])
            m0 = _slope((x-float(prev[1][j]))/dt,sec,dt,d)
        if i+2<rows.size():
            var nxt: Array = rows[i+2]
            var dt := float(nxt[0])-float(b[0])
            m1 = _slope(sec,(float(nxt[1][j])-y)/dt,d,dt)
        elif bool(c["loop"]) and rows.size()>2:
            var nxt: Array = rows[1]
            var dt := float(nxt[0])
            m1 = _slope(sec,(float(nxt[1][j])-y)/dt,d,dt)
        out[KEYS[j]] = (2.0*u3-3.0*u2+1.0)*x+(u3-2.0*u2+u)*d*m0+(-2.0*u3+3.0*u2)*y+(u3-u2)*d*m1
    return out

func _sample_clip(id: String,time: float,override: String) -> Dictionary:
    var c: Dictionary = _clips[id]
    var period := float(c["duration"])
    var t := fposmod(time,period) if bool(c["loop"]) else clampf(time,0.0,period)
    var p := _gait(c,t) if c.has("gait") else _keys(c,t)
    var gear := get_gear(id,override)
    if c["group"]=="Locomotion" and gear!="none":
        if gear=="staff":
            p["ru"] = 31.0+5.0*sin(TAU*t/period)
            p["rlow"] = 99.0
            p["sword"] = 5.0
        else:
            p["ru"] = 10.0+10.0*sin(TAU*t/period)
            p["rlow"] = 95.0
            p["sword"] = 25.0
    return p

func _sample_drill(id: String,time: float) -> Dictionary:
    var d: Dictionary = _drills[id]
    var t := clampf(time,0.0,float(d["duration"]))
    var ids: Array = d["ids"]
    var bridge := float(d["bridge"])
    var gear := String(d["gear"])
    for i: int in ids.size():
        var child := String(ids[i])
        var dur := duration(child)
        if t<=dur or i==ids.size()-1:
            return _sample_clip(child,t,gear)
        t-=dur
        if t<=bridge:
            var a := _sample_clip(child,dur,gear)
            var b := _sample_clip(String(ids[i+1]),0.0,gear)
            var w := _smooth(t/bridge)
            var p: Dictionary = {}
            for k: String in KEYS:
                p[k] = lerpf(float(a[k]),float(b[k]),w)
            return p
        t-=bridge
    return {}

func sample_controls(id: String,time: float,override: String="auto") -> Dictionary:
    return _sample_drill(id,time) if _drills.has(id) else _sample_clip(id,time,override)

static func solve_controls(controls: Dictionary) -> Dictionary:
    # Author feet in preview-floor space; apply pelvis X shift relative to
    # planted feet, then preserve the existing V0.5 fixed-length IK solver.
    # Rise is visual elevation only, never actor movement or collision.
    var p := controls.duplicate()
    var shift := Vector2(float(p["x"]),-float(p["rise"]))
    p["rx"] = float(p["rx"])-shift.x
    p["lx"] = float(p["lx"])-shift.x
    for k: String in ANGLES:
        p[k] = deg_to_rad(float(p[k]))
    var pose := M.solve(p)
    for k: String in pose:
        if k!="sword" and pose[k] is Vector2:
            var point: Vector2 = pose[k]
            pose[k] = point+shift
    return pose

func sample_pose(id: String,time: float,override: String="auto") -> Dictionary:
    return solve_controls(sample_controls(id,time,override))
