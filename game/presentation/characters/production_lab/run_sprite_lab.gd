extends Node2D
## A/B comparison. Same period, same clock, same display scales. Preview only.
const CoreRig = preload("res://game/presentation/characters/production_lab/core_rig.gd")
const CoreScene: PackedScene = preload("res://game/presentation/characters/production_lab/core_rig.tscn")
const SpriteRun = preload("res://game/presentation/characters/production_lab/sprite_run.gd")
const CYCLE := 0.72
const CLOSE := 1.60
const GAME := 0.30
var _skeletons: Array[CoreRig] = []
var _sprites: Array[SpriteRun] = []
var _ui: Control
var _time := 0.0
var _speed := 1.0
var _paused := false
var _status: Label
var _pause_button: CheckButton
var _scrub: HSlider

func _ready() -> void:
    for i: int in 2:
        var large := i == 0
        var rig := CoreScene.instantiate() as CoreRig
        rig.position = Vector2(480, 720) if large else Vector2(480, 944)
        rig.scale = Vector2.ONE * (CLOSE if large else GAME)
        add_child(rig)
        rig.play_pose(&"run")
        rig.player.pause()
        _skeletons.append(rig)
        var candidate := SpriteRun.new()
        candidate.position = Vector2(1440, 720) if large else Vector2(1440, 944)
        candidate.scale = rig.scale
        add_child(candidate)
        _sprites.append(candidate)
    var layer := CanvasLayer.new()
    add_child(layer)
    _ui = Control.new()
    _ui.size = Vector2(1920, 1080)
    _ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(_ui)
    _label("VOID REBIRTH  /  RUN V0.4 SPRITE EXPERIMENT", Vector2(58, 20), 36)
    _label("SKELETAL V0.3  /  reference", Vector2(72, 156), 25)
    _label("SPRITE V0.4  /  owner sheet", Vector2(1032, 156), 25)
    _label("GAME SCALE  /  0.30x", Vector2(72, 790), 19)
    _label("GAME SCALE  /  0.30x", Vector2(1032, 790), 19)
    _status = _label(_sprites[0].load_status, Vector2(1032, 978), 18)
    _pause_button = _check("Pause", Vector2(62, 80))
    _pause_button.toggled.connect(_set_paused)
    _check("Mirror", Vector2(240, 80)).toggled.connect(_set_facing)
    var weapon := _check("Foreground sword (trial)", Vector2(420, 80))
    weapon.disabled = not _sprites[0].available
    weapon.toggled.connect(_set_weapon)
    _label("Speed", Vector2(825, 88), 18)
    var speed := OptionButton.new()
    speed.position = Vector2(905, 78)
    speed.size = Vector2(130, 46)
    for item: String in ["0.25x", "0.5x", "1x", "2x"]:
        speed.add_item(item)
    speed.select(2)
    speed.item_selected.connect(_set_speed)
    _ui.add_child(speed)
    _button("Prev frame", Vector2(1065, 78), -1)
    _button("Next frame", Vector2(1225, 78), 1)
    _scrub = HSlider.new()
    _scrub.position = Vector2(1400, 92)
    _scrub.size = Vector2(440, 24)
    _scrub.min_value = 0.0
    _scrub.max_value = CYCLE
    _scrub.step = 0.001
    _scrub.value_changed.connect(_seek)
    _ui.add_child(_scrub)
    _label("Same 0.72 s period; static ground; no gameplay integration.", Vector2(60, 1015), 20)
    _sample()

func _label(value: String, pos: Vector2, size: int) -> Label:
    var l := Label.new()
    l.text = value
    l.position = pos
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", Color("eee7f6"))
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _ui.add_child(l)
    return l

func _check(value: String, pos: Vector2) -> CheckButton:
    var c := CheckButton.new()
    c.text = value
    c.position = pos
    c.add_theme_font_size_override("font_size", 20)
    _ui.add_child(c)
    return c

func _button(value: String, pos: Vector2, direction: int) -> void:
    var b := Button.new()
    b.text = value
    b.position = pos
    b.size = Vector2(145, 46)
    b.pressed.connect(_step.bind(direction))
    _ui.add_child(b)

func _set_paused(paused: bool) -> void:
    _paused = paused

func _set_facing(left: bool) -> void:
    for rig: CoreRig in _skeletons:
        rig.set_facing_left(left)
    for candidate: SpriteRun in _sprites:
        candidate.set_facing_left(left)

func _set_weapon(enabled: bool) -> void:
    for candidate: SpriteRun in _sprites:
        candidate.set_weapon_preview(enabled)

func _set_speed(index: int) -> void:
    _speed = [0.25, 0.5, 1.0, 2.0][index]

func _seek(value: float) -> void:
    _pause_button.set_pressed_no_signal(true)
    _paused = true
    _time = minf(value, CYCLE - 0.000001)
    _sample()

func _step(direction: int) -> void:
    var index := floori(_time / CYCLE * 12.0 + 0.000001)
    _seek(float(posmod(index + direction, 12)) * CYCLE / 12.0)

func _sample() -> void:
    for rig: CoreRig in _skeletons:
        rig.sample_pose(_time)
    for candidate: SpriteRun in _sprites:
        candidate.sample(_time)
    _scrub.set_value_no_signal(_time)
    if _sprites[0].available:
        _status.text = "Frame %02d / 12  |  %.3f s  |  %.2fx" % [_sprites[0].get_frame_index() + 1, _time, _speed]
    else:
        _status.text = _sprites[0].load_status

func _process(delta: float) -> void:
    if not _paused:
        _time = fposmod(_time + delta * _speed, CYCLE)
        _sample()

func _input(event: InputEvent) -> void:
    if _pause_button == null or not event is InputEventKey or event.keycode != KEY_SPACE:
        return
    if event.pressed and not event.echo:
        _pause_button.button_pressed = not _pause_button.button_pressed
    get_viewport().set_input_as_handled()

func _draw() -> void:
    draw_rect(Rect2(0, 0, 1920, 1080), Color("15131c"))
    for x: int in [48, 1008]:
        draw_rect(Rect2(x, 140, 864, 850), Color("252130"))
        draw_rect(Rect2(x, 140, 864, 850), Color("504260"), false, 2.0)
        draw_line(Vector2(x + 24, 720), Vector2(x + 840, 720), Color("916db7"), 2.0)
        draw_line(Vector2(x + 24, 944), Vector2(x + 840, 944), Color("916db7"), 2.0)
        for y: int in range(220, 720, 64):
            draw_line(Vector2(x + 24, y), Vector2(x + 840, y), Color("332d40"))
