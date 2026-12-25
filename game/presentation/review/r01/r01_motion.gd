extends RefCounted
## Discrete ImageGen pose keys. Samples existing presentation clocks only:
## no actor motion, action requests, damage, effects, or collision changes.
const ROOT := "res://assets/review/r01/motion/"
const IDS := [&"grunt", &"swarmer", &"brute", &"spitter", &"shieldbearer", &"hollow_warden", &"mire_matron", &"quarry_colossus"]
## Largest authored living body top from each verified atlas, relative to the feet pivot.
const LIVING_HEAD_TOP := {&"swarmer":55.0,&"grunt":86.0,&"brute":169.0,&"spitter":94.0,&"shieldbearer":112.0,&"hollow_warden":197.0,&"mire_matron":143.0,&"quarry_colossus":253.0}
static var _scenes: Dictionary[StringName, PackedScene] = {}

static func create(id: StringName) -> AnimatedSprite2D:
	if id not in IDS:
		return null
	var scene: PackedScene = _scenes.get(id)
	if scene == null:
		var path := ROOT + String(id) + "/candidate.tscn"
		if not ResourceLoader.exists(path):
			return null
		scene = load(path) as PackedScene
		if scene == null:
			return null
		_scenes[id] = scene
	var sprite := scene.instantiate() as AnimatedSprite2D
	if sprite != null:
		sprite.name = "R01Art"
		sprite.stop()
	return sprite

static func apply(s: AnimatedSprite2D, idle_phase: float, stride_phase: float, moving: float, attack: float, hurt: float, burst: float, death: float, windup: float, preparing: bool) -> void:
	var clip: StringName = &"idle"
	var frame: int = int(fposmod(idle_phase, 1.0) * 2.0)
	if death >= 0.0:
		clip = &"death"
		frame = 0 if death < 0.10 else (1 if death < 0.52 else 2)
	elif burst >= 0.0 and s.sprite_frames.has_animation(&"enrage"):
		clip = &"enrage"
		frame = 0 if burst < 0.10 else 1
	elif hurt >= 0.0:
		clip = &"hurt"
		frame = 1 if hurt < 0.72 else 2
	elif windup >= 0.0 and s.sprite_frames.has_animation(&"windup"):
		clip = &"windup"
		frame = 0 if windup < 0.15 else 1
	elif attack >= 0.0:
		# The existing hit or windup release starts the contact, not an independent
		# SpriteFrames timer. Legacy hit-only actors cannot show a pre-impact load.
		clip = &"attack"
		frame = 1 if attack < 0.55 else 2
	elif preparing:
		clip = &"attack"
		frame = 0
	elif moving > 0.15:
		clip = &"walk"
		frame = mini(3, int(fposmod(stride_phase, 1.0) * 4.0))
	s.animation = clip
	s.set_frame_and_progress(frame, 0.0)
