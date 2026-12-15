extends SceneTree
const SpriteRun = preload("res://game/presentation/characters/production_lab/sprite_run.gd")
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _expect(ok: bool, detail: String) -> void:
    if not ok:
        failures += 1
        push_error(detail)

func _run() -> void:
    var candidate := SpriteRun.new()
    root.add_child(candidate)
    await process_frame
    if not candidate.available:
        push_error(candidate.load_status)
        quit(1)
        return
    _expect(candidate.get_frame_count() == 12, "SpriteFrames count")
    _expect(not candidate.is_weapon_visible(), "Weapon must start disabled")
    for i: int in 12:
        candidate.set_facing_left(false)
        candidate.sample(float(i) * 0.06 + 0.001)
        _expect(candidate.get_frame_index() == i, "Frame order")
        var grip := candidate.get_grip_position()
        _expect(grip.x > 0 and grip.y < 0, "Leading grip anchor")
        candidate.set_facing_left(true)
        _expect(candidate.get_grip_position().is_equal_approx(Vector2(-grip.x, grip.y)), "Mirror grip")
        candidate.set_weapon_preview(true)
        _expect(candidate.is_weapon_visible(), "Foreground weapon toggle")
        candidate.set_weapon_preview(false)
        _expect(not candidate.is_weapon_visible(), "Foreground weapon hide")
    candidate.sample(0.719)
    _expect(candidate.get_frame_index() == 11, "Terminal frame")
    candidate.sample(0.72)
    _expect(candidate.get_frame_index() == 0, "Cycle wrap")
    candidate.sample(0.781)
    _expect(candidate.get_frame_index() == 1, "Repeated cycle")
    print("SPRITE RUN SMOKE: failures=", failures)
    quit(0 if failures == 0 else 1)
