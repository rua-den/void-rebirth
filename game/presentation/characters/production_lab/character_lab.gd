extends Node2D
## Isolated owner preview: no main scene override and no simulation dependency.

const CoreRig = preload("res://game/presentation/characters/production_lab/core_rig.gd")
const CoreScene: PackedScene = preload("res://game/presentation/characters/production_lab/core_rig.tscn")
const INK := Color("eae4f4")
const MUTED := Color("aaa0b9")
var _hero: CoreRig
var _small: CoreRig
var _ui: Control
var _state: Label
var _pause: CheckButton
var _pose: StringName = &"idle"
var _facing_left := false
var _requested_zoom := 1.9
const SAFE_CLOSEUP_ZOOM := 1.75
var _zoom_status: Label

func _ready() -> void:
    process_priority = 200
    _hero = CoreScene.instantiate() as CoreRig
    _hero.position = Vector2(610, 850)
    _hero.scale = Vector2.ONE * 1.9
    add_child(_hero)
    _small = CoreScene.instantiate() as CoreRig
    _small.position = Vector2(1530, 958)
    _small.scale = Vector2.ONE * 0.30
    add_child(_small)
    var layer := CanvasLayer.new()
    add_child(layer)
    _ui = Control.new()
    _ui.size = Vector2(1920, 1080)
    _ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(_ui)
    _label("VOID REBIRTH  /  CHARACTER LAB", Vector2(82, 35), 38, INK)
    _label("MAIN STICKMAN CORE  /  V0.3 RUN-ONLY TRIAL", Vector2(84, 91), 19, MUTED)
    _label("LIVE SKELETAL PREVIEW", Vector2(103, 175), 23, INK)
    _label("14 art parts  |  15 bones  |  8 attachment markers", Vector2(103, 208), 17, MUTED)
    _label("ANIMATION STATES", Vector2(1260, 170), 25, INK)
    _state = _label("STATE: IDLE", Vector2(103, 890), 23, Color("d6a2ff"))
    _label("Preview-only timing; no combat / physics / save connections.", Vector2(103, 927), 17, MUTED)
    for i: int in CoreRig.POSES.size():
        var pose: StringName = CoreRig.POSES[i]
        var button := Button.new()
        button.text = String(pose).capitalize()
        button.position = Vector2(1260 + (i % 2) * 270, 220 + floori(float(i) / 2.0) * 78)
        button.size = Vector2(250, 64)
        button.add_theme_font_size_override("font_size", 23)
        _ui.add_child(button)
        button.pressed.connect(_set_pose.bind(pose))
    var replay := Button.new()
    replay.text = "Replay selected clip"
    replay.position = Vector2(1260, 463)
    replay.size = Vector2(250, 55)
    _ui.add_child(replay)
    replay.pressed.connect(_replay)
    _pause = _check("Pause", Vector2(1530, 465))
    _pause.toggled.connect(_set_paused)
    var flip := _check("Mirror facing", Vector2(1260, 535))
    flip.toggled.connect(_set_facing)
    var joints := _check("Show joints / slots", Vector2(1510, 535))
    joints.toggled.connect(_hero.set_show_joints)
    _label("Speed (0.25x - 2x)", Vector2(1260, 605), 19, MUTED)
    _slider(Vector2(1260, 638), 0.25, 2.0, 0.25, 1.0).value_changed.connect(_set_speed)
    _label("Requested zoom (0.6x - 2.1x)", Vector2(1260, 690), 19, MUTED)
    _slider(Vector2(1260, 723), 0.6, 2.1, 0.1, 1.9).value_changed.connect(_set_zoom)
    _zoom_status = _label("Zoom: fixed safe fit", Vector2(1260, 756), 16, MUTED)
    _label("GAME-SCALE CHECK  /  ~98 PX", Vector2(1260, 792), 19, INK)
    _label("Profile head from owner sheet; body polish pending.", Vector2(1260, 1001), 17, MUTED)
    _set_pose(&"idle")

func _label(value: String, pos: Vector2, font: int, tint: Color) -> Label:
    var label := Label.new()
    label.text = value
    label.position = pos
    label.add_theme_font_size_override("font_size", font)
    label.add_theme_color_override("font_color", tint)
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _ui.add_child(label)
    return label

func _check(value: String, pos: Vector2) -> CheckButton:
    var check := CheckButton.new()
    check.text = value
    check.position = pos
    check.add_theme_font_size_override("font_size", 20)
    _ui.add_child(check)
    return check

func _slider(pos: Vector2, minimum: float, maximum: float, step_value: float, initial: float) -> HSlider:
    var slider := HSlider.new()
    slider.position = pos
    slider.size = Vector2(500, 28)
    slider.min_value = minimum
    slider.max_value = maximum
    slider.step = step_value
    slider.value = initial
    _ui.add_child(slider)
    return slider

func _set_pose(pose: StringName) -> void:
    _pose = pose
    _pause.set_pressed_no_signal(false)
    _hero.play_pose(pose)
    _small.play_pose(pose)
    _state.text = "STATE: " + String(pose).to_upper()
    _fit_closeup()
    queue_redraw()

func _replay() -> void:
    _set_pose(_pose)

func _set_paused(value: bool) -> void:
    for rig: CoreRig in [_hero, _small]:
        if value:
            rig.player.pause()
        else:
            rig.player.play()

func _set_facing(value: bool) -> void:
    _facing_left = value
    _hero.set_facing_left(value)
    _small.set_facing_left(value)
    queue_redraw()

func _set_speed(value: float) -> void:
    _hero.player.speed_scale = value
    _small.player.speed_scale = value

func _set_zoom(value: float) -> void:
    _requested_zoom = value
    _fit_closeup()

func _fit_closeup() -> void:
    if _hero == null or _zoom_status == null:
        return
    # Constant scale for the entire clip set. The offline opaque-pixel support
    # envelope was 326.38 high and 228.97 half-width on the committed atlas.
    # Leave margin for sampling, texture rounding and the optional RGBA atlas.
    var scale_limit := minf(_requested_zoom, SAFE_CLOSEUP_ZOOM)
    _hero.scale = Vector2.ONE * scale_limit
    _zoom_status.text = "Requested %.2fx | fitted %.2fx" % [_requested_zoom, scale_limit]

func _process(_delta: float) -> void:
    if _pose == &"run":
        queue_redraw()

func _draw_run_belt(rig: CoreRig, left: float, right: float) -> void:
    # Local in-place motion is judged against a virtual moving floor.
    # Four repeating marks per cycle keep the belt continuous at wrap.
    var spacing := rig.get_run_preview_speed() * rig.get_run_cycle_seconds() * rig.scale.x / 4.0
    var direction := -1.0 if _facing_left else 1.0
    var offset := fposmod(-direction * rig.get_run_preview_speed() * rig.get_run_preview_time() * rig.scale.x, spacing)
    var x := rig.position.x - floorf((rig.position.x - left) / spacing) * spacing + offset - spacing
    while x < right:
        var a := maxf(left, x)
        var b := minf(right, x + spacing * 0.22)
        if a < b:
            draw_line(Vector2(a, rig.position.y + 5.0), Vector2(b, rig.position.y + 5.0), Color("b18be3"), 2.0)
        x += spacing

func _input(event: InputEvent) -> void:
    # Reserve both edges of Space before GUI focus can turn it into ui_accept.
    # Enter, Tab and arrow keys retain normal UI navigation.
    if _pause == null or not event is InputEventKey:
        return
    if event.keycode == KEY_SPACE:
        if event.pressed and not event.echo:
            _pause.button_pressed = not _pause.button_pressed
        get_viewport().set_input_as_handled()
        return
    if event.pressed and not event.echo:
        var keys := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]
        var idx := keys.find(event.keycode)
        if idx >= 0:
            _set_pose(CoreRig.POSES[idx])
            get_viewport().set_input_as_handled()

func _draw() -> void:
    draw_rect(Rect2(0, 0, 1920, 1080), Color("15131c"))
    draw_rect(Rect2(72, 150, 1115, 830), Color("252130"))
    draw_rect(Rect2(1233, 150, 610, 830), Color("211e2b"))
    draw_rect(Rect2(72, 150, 1115, 830), Color("4b3c60"), false, 2.0)
    draw_rect(Rect2(1233, 150, 610, 830), Color("4b3c60"), false, 2.0)
    for x: int in range(120, 1160, 55):
        draw_line(Vector2(x, 250), Vector2(x, 850), Color("302a3b"))
    for y: int in range(250, 851, 55):
        draw_line(Vector2(100, y), Vector2(1160, y), Color("302a3b"))
    draw_line(Vector2(100, 850), Vector2(1160, 850), Color("8e68bc"), 2.0)
    draw_line(Vector2(1260, 958), Vector2(1810, 958), Color("8e68bc"), 2.0)

    if _pose == &"run" and is_instance_valid(_hero) and is_instance_valid(_small):
        _draw_run_belt(_hero, 100.0, 1160.0)
        _draw_run_belt(_small, 1260.0, 1810.0)
