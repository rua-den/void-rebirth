extends RefCounted
## Frozen V0.7.3 source plus validated visual-only V0.8.1 overrides. Extra trials have
## no authoritative state, damage, movement, save or item-stat integration.
const Base = preload("res://game/presentation/characters/production_lab/motion_v07/motion_library.gd")
const Locked = preload("res://game/presentation/characters/production_lab/equipment_v08/locked_motion.gd")
const Rate = preload("res://game/presentation/characters/production_lab/equipment_v08/motion_rate.gd")
const TRIALS := "res://game/presentation/characters/production_lab/equipment_v08/equipment_clips.json"
const LOADOUTS := ["auto","none","sword","staff","sword_shield","bow","gauntlets"]
const TRIAL_GEARS := {"shield_ready":"sword_shield","shield_bash":"sword_shield","bow_ready":"bow","bow_shot":"bow","fists_ready":"gauntlets","fist_punch":"gauntlets"}
var _base := Locked.new()
var _trials := Base.new()
var error := ""

func load_library() -> bool:
    if not _base.load_locked_library() or not _trials.load_library(TRIALS):
        error = _base.error+" "+_trials.error
        return false
    return true

func get_ids() -> Array[String]:
    var ids := _base.get_ids()
    ids.append_array(_trials.get_ids())
    return ids

func _source(id: String) -> Base:
    return _trials if TRIAL_GEARS.has(id) else _base

func get_label(id: String) -> String:
    return _source(id).get_label(id)

func get_group(id: String) -> String:
    return _source(id).get_group(id)

func duration(id: String) -> float:
    return _source(id).duration(id)

func loops(id: String) -> bool:
    return _source(id).loops(id)

func is_gait(id: String) -> bool:
    return _source(id).is_gait(id)

func belt_speed(id: String) -> float:
    return _source(id).belt_speed(id)

func supports_gear_override(id: String) -> bool:
    return _base.get_ids().has(id) and _base.supports_gear_override(id)

func get_gear(id: String,override: String="auto") -> String:
    if TRIAL_GEARS.has(id):
        return String(TRIAL_GEARS[id])
    if supports_gear_override(id) and override in LOADOUTS and override!="auto":
        return override
    return _base.get_gear(id)

func sample_pose(id: String,t: float,override: String="auto") -> Dictionary:
    var gear := get_gear(id,override)
    if TRIAL_GEARS.has(id):
        return _trials.sample_pose(id,t)
    if not supports_gear_override(id):
        return _base.sample_pose(id,t)
    if gear=="sword_shield":
        var p := _base.sample_controls(id,t,"sword")
        p["lu"] = 20.0
        p["llow"] = 84.0
        return Base.solve_controls(p)
    if gear=="bow":
        var p := _base.sample_controls(id,t,"none")
        p["lu"] = 43.0
        p["llow"] = 82.0
        p["ru"] = -15.0
        p["rlow"] = 55.0
        return Base.solve_controls(p)
    return _base.sample_pose(id,t,"none" if gear=="gauntlets" else gear)

func draw_weight(id: String,t: float) -> float:
    if id!="bow_shot":
        return 0.0
    # String follows the real draw hand only during the draw/release beat.
    if t<0.12 or t>0.44:
        return 0.0
    if t<0.28:
        return smoothstep(0.12,0.28,t)
    if t<=0.36:
        return 1.0
    return 1.0-smoothstep(0.36,0.44,t)

func get_animation_stats(id: String,override: String="auto") -> Dictionary:
    if not get_ids().has(id):
        return {}
    return {"id":id,"duration":duration(id),"loop":loops(id),"gear":get_gear(id,override),
        "channel":Rate.channel(id),"reference_stride_px":belt_speed(id)*duration(id) if is_gait(id) else 0.0}

func sample_phase(id: String,phase: float,override: String="auto") -> Dictionary:
    if not is_finite(phase) or phase<0.0 or not get_ids().has(id):
        return {}
    var t := fposmod(phase,1.0) if loops(id) else clampf(phase,0.0,1.0)
    return sample_pose(id,t*duration(id),override)
