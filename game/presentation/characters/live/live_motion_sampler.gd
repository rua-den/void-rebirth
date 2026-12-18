extends RefCounted
## Original control interpolation plus the locked IK solver; no world movement
## or animation callbacks into combat. Blend controls before solving so limb
## lengths are never interpolated as arbitrary independent joint positions.
const Source = preload("res://game/presentation/characters/runtime/motion/locked_motion.gd")
const Solver = preload("res://game/presentation/characters/runtime/motion/motion_library.gd")
const ACTION_FADE := Vector2(0.05,0.12)
const HURT_FADE := Vector2(0.025,0.09)
var library := Source.new()

func load_library() -> bool:
    return library.load_locked_library()

func idle_id(gear: String) -> String:
    return "mage_idle" if gear=="staff" else "combat_idle"

func attack_id(gear: String) -> String:
    return "cast" if gear=="staff" else "slash_1"

## Sample the existing clip against the resolved integer action interval. The
## same authored contact key is used at release regardless of frame/playback rate.
static func resolved_action_time(tick: int, start: int, release: int, end: int,
        contact_s: float, duration_s: float) -> float:
    if start < 0 or release < start or end < release or tick < start or tick > end:
        return -1.0
    if tick == release:
        return contact_s
    if tick == end:
        return -1.0
    if tick < release:
        return lerpf(0.0, contact_s, float(tick-start)/float(release-start))
    return lerpf(contact_s, duration_s, float(tick-release)/float(end-release))

func duration(id: String) -> float:
    return library.duration(id)

func stride() -> float:
    return library.belt_speed("run")*library.duration("run")

static func mix(a: Dictionary,b: Dictionary,weight: float) -> Dictionary:
    if weight<=0.0:
        return a
    if weight>=1.0:
        return b
    var p: Dictionary = {}
    for id: String in Solver.KEYS:
        p[id] = lerpf(float(a[id]),float(b[id]),weight)
    return p

static func envelope(t: float,duration_s: float,fade: Vector2) -> float:
    return smoothstep(0.0,fade.x,t)*(1.0-smoothstep(duration_s-fade.y,duration_s,t))

func sample(gear: String,clock: float,phase: float,run_weight: float,clip: String,time: float,
        idle_override: Dictionary = {}) -> Dictionary:
    var p := library.sample_controls(idle_id(gear),clock) if idle_override.is_empty() else idle_override
    if run_weight>0.0:
        var gait := library.sample_controls("run",phase*duration("run"),gear)
        if gear=="gloves" and not idle_override.is_empty():
            # Keep the same runnable legs/weight transfer, with paired fists in guard.
            for key: String in ["ru","rlow","lu","llow","sword"]:
                gait[key] = idle_override[key]
        p = mix(p,gait,run_weight)
    match clip:
        "death":
            p = mix(p,library.sample_controls("death",time),smoothstep(0.0,0.05,time))
        "hit":
            p = mix(p,library.sample_controls("hit",time),envelope(time,duration("hit"),HURT_FADE))
        "slash_1", "cast":
            p = mix(p,library.sample_controls(clip,time),envelope(time,duration(clip),ACTION_FADE))
        "dash":
            p = library.sample_controls("dash",time)
    return Solver.solve_controls(p)
