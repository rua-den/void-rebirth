extends RefCounted
## The original Emberguard-ready / forward-punch pose keys.
## RELEASE controls anticipation only; a real primary HIT admits contact.
const Library = preload("res://game/presentation/characters/runtime/motion/motion_library.gd")
const SOURCE := "res://game/presentation/characters/runtime/data/emberguard_fists.json"
const CONTACT_S := 0.18 # Pose key, not a simulation time or an impact.
const ANTICIPATION_CAP := 0.78
const READY := "fists_ready"
const PUNCH := "fist_punch"

static var _poses: Library
static var _tried := false


static func is_available() -> bool:
	if not _tried:
		_tried = true
		var authored := Library.new()
		if authored.load_library(SOURCE) and authored.get_ids().has(READY) and authored.get_ids().has(PUNCH):
			_poses = authored
		else:
			push_error("Emberguard pose library refused: " + authored.error)
	return _poses != null


static func rest(time: float) -> Dictionary:
	return _poses.sample_controls(READY, time) if is_available() else {}


static func punch(time: float) -> Dictionary:
	return _poses.sample_controls(PUNCH, time) if is_available() else {}


static func phase_at(tick: int, start: int, release: int, end: int, hit: bool) -> float:
	if not is_available() or start < 0 or release < start or end <= release or tick < start or tick >= end:
		return -1.0
	if not hit:
		var leading := clampf(float(tick - start) / float(maxi(1, release - start)), 0.0, 1.0)
		return CONTACT_S * ANTICIPATION_CAP * leading
	return lerpf(CONTACT_S, _poses.duration(PUNCH),
		clampf(float(tick - release) / float(end - release), 0.0, 1.0))
