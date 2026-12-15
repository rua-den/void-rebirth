extends RefCounted
## Presentation contract only. A domain timing snapshot supplies phase or
## effective duration; these methods never grant attacks or movement.
const ATTACK_IDS := ["slash_1","slash_2","slash_3","heavy_slash","thrust","combo_3","shield_bash","bow_shot","fist_punch"]
const CAST_IDS := ["cast","cast_release"]
const MOVE_IDS := ["walk","run","sprint"]
const NEUTRAL_RATE := 1.0

static func channel(id: String) -> String:
    if id in ATTACK_IDS:
        return "attack_speed"
    if id in CAST_IDS:
        return "cast_speed"
    if id in MOVE_IDS:
        return "move_speed"
    return "fixed"

static func phase_from_elapsed(elapsed: float,effective_duration: float,loop: bool) -> float:
    if not is_finite(elapsed) or elapsed<0.0 or not is_finite(effective_duration) or effective_duration<=0.0:
        return -1.0
    # Clamp/wrap before division to keep extremely long elapsed finite.
    if loop:
        return fposmod(elapsed,effective_duration)/effective_duration
    return minf(elapsed,effective_duration)/effective_duration

static func phase_from_distance(distance: float,reference_stride: float) -> float:
    if not is_finite(distance) or distance<0.0 or not is_finite(reference_stride) or reference_stride<=0.0:
        return -1.0
    return fposmod(distance,reference_stride)/reference_stride

static func preview_duration(base_duration: float,speed_channel: String,attack_rate: float=1.0,cast_rate: float=1.0,move_rate: float=1.0) -> float:
    # Illustrative independent rate scaling, NOT authoritative attack interval.
    # Fixed reaction/lifecycle/hold/drill timings do not inherit item speed.
    if not is_finite(base_duration) or base_duration<=0.0:
        return -1.0
    var rate := NEUTRAL_RATE
    match speed_channel:
        "attack_speed":
            rate = attack_rate
        "cast_speed":
            rate = cast_rate
        "move_speed":
            rate = move_rate
        "fixed":
            rate = NEUTRAL_RATE
        _:
            return -1.0
    if not is_finite(rate) or rate<=0.0:
        return -1.0
    var result := base_duration/rate
    return result if is_finite(result) and result>0.0 else -1.0
