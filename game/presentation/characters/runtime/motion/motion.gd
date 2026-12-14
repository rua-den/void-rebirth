extends RefCounted
## Pure preview pose math. Coordinates in logical pixels, +Y down, +X forward.
## No combat timing, actor root motion, textures or scene dependencies.
const CYCLE := 0.72
const HALF := 0.36
const STANCE := 0.22
const BELT_SPEED := 460.0
const SEQUENCE := 3.0
const LEG := 76.0
const UPPER_ARM := 56.0
const FOREARM := 50.0
const TORSO := 86.0
const NECK_HEAD := 41.0
const HEAD_RADIUS := 40.0
const FOOT_RADIUS := 8.0

static func smooth(u: float) -> float:
    u = clampf(u, 0.0, 1.0)
    return u * u * (3.0 - 2.0 * u)

static func _roll_offset(pitch: float) -> float:
    # Pivot about the currently supporting end of the sole. The heel/toe
    # contact's X follows the belt even while the foot rocks onto its toe.
    var support_end := -12.0 if pitch < 0.0 else 18.0
    return -support_end * (cos(pitch) - 1.0)

static func gait_foot(time: float) -> Vector3:
    # x = ankle travel with sole-roll compensation, y = sole clearance,
    # z = foot pitch. Continuous position and tangent at the loop boundary.
    var q := fposmod(time, CYCLE)
    if q <= STANCE:
        var pitch := lerpf(-0.22, 0.0, smooth(q / 0.06)) if q < 0.06 else lerpf(0.0, 0.55, smooth((q - 0.14) / 0.08))
        return Vector3(50.0 - BELT_SPEED * q + _roll_offset(pitch), 0.0, pitch)
    var u := (q - STANCE) / (CYCLE - STANCE)
    var u2 := u * u
    var u3 := u2 * u
    var tangent := -BELT_SPEED * (CYCLE - STANCE)
    var takeoff := 50.0-BELT_SPEED*STANCE+_roll_offset(0.55)
    var touchdown := 50.0+_roll_offset(-0.22)
    var x := (2.0*u3-3.0*u2+1.0)*takeoff + (u3-2.0*u2+u)*tangent + (-2.0*u3+3.0*u2)*touchdown + (u3-u2)*tangent
    var arc := pow(sin(PI * u), 2.0)
    return Vector3(x, 60.0 * arc, lerpf(0.55, -0.22, smooth(u)) - 0.42 * arc)

static func run(time: float, armed: bool = false) -> Dictionary:
    var t := fposmod(time, CYCLE)
    var r := gait_foot(t)
    var l := gait_foot(t + HALF)
    var wave := cos(TAU * (t - 0.03) / CYCLE)
    var phase := TAU * t / CYCLE
    return {
        "h": 137.0 + 7.0 * cos(2.0*TAU*(t-0.29)/CYCLE),
        "lean": 0.29 + 0.035 * cos(2.0*phase),
        "head": 0.10 + 0.018 * sin(2.0*phase),
        "rx": r.x, "rl": r.y, "rf": r.z,
        "lx": l.x, "ll": l.y, "lf": l.z,
        "ru": 0.07 + 0.24*sin(phase) if armed else 0.06 - 0.68*wave,
        "rlow": 1.28 + 0.14*sin(phase) if armed else 1.17 - 0.61*wave,
        "lu": 0.06 + 0.68*wave, "llow": 1.17 + 0.61*wave,
        "sword": 0.65 + 0.12*sin(phase)
    }

static func _stance(h: float, lean: float, head: float, ru: float, rlow: float, lu: float, llow: float, sword: float) -> Dictionary:
    # Enter from right touchdown. Keep the same front/rear foot identities
    # through the strike, and resume the corresponding gait phase.
    return {"h":h, "lean":lean, "head":head, "rx":50.0, "rl":0.0, "rf":0.0,
        "lx":-52.0, "ll":0.0, "lf":0.0, "ru":ru, "rlow":rlow, "lu":lu, "llow":llow, "sword":sword}

static func blend(a: Dictionary, b: Dictionary, u: float) -> Dictionary:
    # Interpolate controls, then solve lengths. Never blend disconnected limbs.
    var out: Dictionary = {}
    var w := smooth(u)
    for key: String in a:
        out[key] = lerpf(float(a[key]), float(b[key]), w)
    return out

static func sequence(time: float) -> Dictionary:
    var t := fposmod(time, SEQUENCE)
    var wind := _stance(128.0, -0.16, -0.05, -1.30, -2.05, 0.75, 1.52, -0.85)
    var strike := _stance(133.0, 0.43, 0.12, 1.18, 1.66, -0.68, 0.44, 1.63)
    var follow := _stance(126.0, 0.30, 0.12, 0.90, 1.00, -0.50, 0.52, 2.22)
    var ready := _stance(134.0, 0.23, 0.08, 0.15, 1.27, -0.15, 0.85, 0.65)
    if t < 1.44:
        return run(t, true)
    if t < 1.62:
        return blend(run(0.0, true), wind, (t-1.44)/0.18)
    if t < 1.82:
        return blend(wind, strike, (t-1.62)/0.20)
    if t < 1.94:
        return blend(strike, follow, (t-1.82)/0.12)
    if t < 2.10:
        return blend(follow, ready, (t-1.94)/0.16)
    if t < 2.28:
        return blend(ready, run(0.0, true), (t-2.10)/0.18)
    return run(t-2.28, true)

static func sequence_phase(time: float) -> String:
    var t := fposmod(time, SEQUENCE)
    if t < 1.44 or t >= 2.28: return "RUN"
    if t < 1.62: return "ANTICIPATION"
    if t < 1.82: return "STRIKE"
    if t < 1.94: return "FOLLOW THROUGH"
    if t < 2.10: return "RECOVERY"
    return "RETURN TO RUN"

static func _down(angle: float) -> Vector2:
    return Vector2(sin(angle), cos(angle))

static func _up(angle: float) -> Vector2:
    return Vector2(sin(angle), -cos(angle))

static func _leg(hip: Vector2, x: float, lift: float, pitch: float) -> Dictionary:
    # Round heel/toe capsules. Lowest sole point is -lift, without
    # translating the entire character. Equal-length two-link IK.
    var axis := Vector2(cos(pitch), sin(pitch))
    var ankle := Vector2(x, -FOOT_RADIUS-maxf(-12.0*axis.y, 18.0*axis.y)-lift)
    var delta := ankle - hip
    var d := delta.length()
    var direction := delta.normalized()
    var bend := Vector2(direction.y, -direction.x)
    var knee := hip + direction*(d*0.5) + bend*sqrt(maxf(0.0, LEG*LEG-d*d*0.25))
    return {"knee":knee, "ankle":ankle, "heel":ankle-axis*12.0, "toe":ankle+axis*18.0, "reach":d}

static func solve(controls: Dictionary) -> Dictionary:
    var p := controls
    var hip := Vector2(0.0, -float(p["h"]))
    var neck := hip + _up(float(p["lean"])) * TORSO
    var head := neck + _up(float(p["head"])) * NECK_HEAD
    var shoulder := hip.lerp(neck, 0.88)
    var out: Dictionary = {"hip":hip, "neck":neck, "head":head, "shoulder":shoulder, "sword":_up(float(p["sword"]))}
    for s: String in ["r", "l"]:
        var leg := _leg(hip, float(p[s+"x"]), float(p[s+"l"]), float(p[s+"f"]))
        var elbow := shoulder + _down(float(p[s+"u"])) * UPPER_ARM
        var wrist := elbow + _down(float(p[s+"low"])) * FOREARM
        for key: String in leg:
            out[s+"_"+key] = leg[key]
        out[s+"_elbow"] = elbow
        out[s+"_wrist"] = wrist
    return out
