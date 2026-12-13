extends RefCounted
## Preview-only normalized clip. The Python/Node-independent renderer receives
## fixed length directions, not third-party NodePaths or combat events.
const M = preload("res://game/presentation/characters/production_lab/motion_v05/motion.gd")
const PATH := "res://game/presentation/characters/production_lab/motion_v06/local/motion.json"
const MAX_FRAMES := 36000

var data: Dictionary = {}
var error := ""
var duration := 0.0
var fps := 0.0
var loops := false
var _frames: Array = []

static func _numeric(value: Variant) -> bool:
    return (value is int or value is float) and is_finite(float(value))

func _reject(message: String) -> bool:
    error = message
    data.clear()
    _frames.clear()
    duration = 0.0
    fps = 0.0
    loops = false
    return false

func load_local() -> bool:
    if not FileAccess.file_exists(PATH):
        return _reject("No prepared motion. Run the documented prepare command.")
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
    return configure(raw)

func configure(raw: Variant) -> bool:
    if not raw is Dictionary or raw.get("schema_version") != 1:
        return _reject("Invalid motion schema")
    var f: Variant = raw.get("fps")
    var d: Variant = raw.get("duration")
    var keys: Variant = raw.get("frames")
    if not _numeric(f) or float(f) <= 0.0 or float(f) > 240.0 or not _numeric(d):
        return _reject("Invalid time metadata")
    if not keys is Array or keys.size() < 2 or keys.size() > MAX_FRAMES:
        return _reject("Invalid frame count")
    if absf(float(d) - float(keys.size()) / float(f)) > 0.00001 or not raw.get("loop") is bool:
        return _reject("Frame duration mismatch")
    if not raw.get("clip") is String or String(raw["clip"]).is_empty():
        return _reject("Missing clip name")
    for key: Variant in keys:
        if not key is Dictionary:
            return _reject("Invalid frame")
        var root: Variant = key.get("root")
        var angles: Variant = key.get("angles")
        if not root is Array or root.size() != 2 or not angles is Array or angles.size() != 12:
            return _reject("Invalid pose dimensions")
        for value: Variant in root + angles:
            if not _numeric(value) or absf(float(value)) > 1000000.0:
                return _reject("Invalid pose number")
    data = raw.duplicate(true)
    _frames = data["frames"]
    fps = float(f)
    duration = float(d)
    loops = bool(raw["loop"])
    error = ""
    return true

func sample(time: float) -> Dictionary:
    if _frames.is_empty():
        return {}
    var t := fposmod(time, duration) if loops else clampf(time, 0.0, duration)
    var index := mini(floori(t * fps), _frames.size() - 1)
    var next := (index + 1) % _frames.size() if loops else mini(index + 1, _frames.size() - 1)
    var u := clampf(t * fps - float(index), 0.0, 1.0)
    var a: Dictionary = _frames[index]
    var b: Dictionary = _frames[next]
    var ar: Array = a["root"]
    var br: Array = b["root"]
    var hip := Vector2(float(ar[0]), float(ar[1])).lerp(Vector2(float(br[0]), float(br[1])), u)
    var aa: Array = a["angles"]
    var ba: Array = b["angles"]
    var angles: Array[float] = []
    for i: int in 12:
        angles.append(lerp_angle(float(aa[i]), float(ba[i]), u))
    var neck := hip + Vector2.from_angle(angles[0]) * M.TORSO
    var head := neck + Vector2.from_angle(angles[1]) * M.NECK_HEAD
    var shoulder := hip.lerp(neck, 0.88)
    var p := {"hip":hip,"neck":neck,"head":head,"shoulder":shoulder}
    for side: String in ["r","l"]:
        var i := 2 if side == "r" else 7
        var knee := hip + Vector2.from_angle(angles[i]) * M.LEG
        var ankle := knee + Vector2.from_angle(angles[i+1]) * M.LEG
        var foot := Vector2.from_angle(angles[i+2])
        var elbow := shoulder + Vector2.from_angle(angles[i+3]) * M.UPPER_ARM
        var wrist := elbow + Vector2.from_angle(angles[i+4]) * M.FOREARM
        p[side+"_knee"] = knee
        p[side+"_ankle"] = ankle
        p[side+"_heel"] = ankle-foot*12.0
        p[side+"_toe"] = ankle+foot*18.0
        p[side+"_elbow"] = elbow
        p[side+"_wrist"] = wrist
        p[side+"_reach"] = hip.distance_to(ankle)
    # Demonstration only: extension of the imported forearm, not authored sword choreography.
    p["sword"] = Vector2.from_angle(angles[6])
    return p
