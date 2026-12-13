extends Node2D
## Three-way reference lab. New rig works from a fresh clone without PNGs.
const Motion = preload("res://game/presentation/characters/production_lab/motion_v05/motion.gd")
const Stick = preload("res://game/presentation/characters/production_lab/motion_v05/stickman.gd")
const CoreRig = preload("res://game/presentation/characters/production_lab/core_rig.gd")
const CoreScene: PackedScene = preload("res://game/presentation/characters/production_lab/core_rig.tscn")
const OPTIONAL_ATLAS := "res://assets/characters/production_core/run_v04/run_atlas.png"
const OPTIONAL_SHA := "9c4ea0dd04a849c9587bd8e6cc55d4cd64ab0b591db6d4621919ab159bc9b6ff"
const CLOSE := 1.05
const COMPACT := 0.32
var _old: Array[CoreRig] = []
var _new: Array[Stick] = []
var _sprite: Array[Sprite2D] = []
var _cells: Array[AtlasTexture] = []
var _ui: Control
var _time := 0.0
var _speed := 1.0
var _paused := false
var _left := false
var _armed := false
var _action := false
var _belt := true
var _pause: CheckButton
var _weapon: CheckButton
var _scrub: HSlider
var _status: Label

func _ready() -> void:
    var imported: Texture2D
    if FileAccess.file_exists(OPTIONAL_ATLAS) and FileAccess.get_sha256(OPTIONAL_ATLAS) == OPTIONAL_SHA and ResourceLoader.exists(OPTIONAL_ATLAS):
        imported = load(OPTIONAL_ATLAS) as Texture2D
    if imported != null and imported.get_size() == Vector2(1536,1152):
        for i: int in 12:
            var cell := AtlasTexture.new()
            cell.atlas = imported
            cell.region = Rect2((i%4)*384, floori(float(i)/4.0)*384,384,384)
            cell.filter_clip = true
            _cells.append(cell)
    for i: int in 2:
        var y := 705.0 if i == 0 else 950.0
        var size := CLOSE if i == 0 else COMPACT
        var old := CoreScene.instantiate() as CoreRig
        old.position = Vector2(320.0,y)
        old.scale = Vector2.ONE*size
        add_child(old)
        old.play_pose(&"run")
        old.player.pause()
        _old.append(old)
        var stick := Stick.new()
        stick.position = Vector2(1600.0,y)
        stick.scale = Vector2.ONE*size
        add_child(stick)
        _new.append(stick)
        if _cells.size() == 12:
            var sprite := Sprite2D.new()
            sprite.centered = false
            sprite.offset = Vector2(-192,-356)
            sprite.position = Vector2(960.0,y)
            sprite.scale = Vector2.ONE*size
            sprite.texture = _cells[0]
            add_child(sprite)
            _sprite.append(sprite)
    var layer := CanvasLayer.new()
    add_child(layer)
    _ui = Control.new()
    _ui.size = Vector2(1920,1080)
    _ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(_ui)
    _label("VOID REBIRTH  /  MOTION FIRST  V0.5",Vector2(40,20),36)
    _label("V0.3  /  CUTOUT",Vector2(45,171),25)
    _label("V0.4  /  SPRITE REFERENCE",Vector2(685,171),25)
    _label("V0.5  /  TRUE STICKMAN",Vector2(1325,171),25)
    _label("Reference runs only",Vector2(45,210),17)
    _label("Reference playback; prior V0.4 loader unchanged",Vector2(685,210),17)
    if _sprite.is_empty():
        _label("Optional exact-hash V0.4 PNG absent.",Vector2(690,450),21)
        _label("New rig has no external art dependency.",Vector2(690,480),17)
    for x: int in [45,685,1325]:
        _label("GAME SCALE  /  0.32x",Vector2(x,756),19)
    _pause = _check("Pause",Vector2(45,84))
    _pause.toggled.connect(_set_pause)
    _check("Mirror",Vector2(195,84)).toggled.connect(_set_mirror)
    _weapon = _check("Sword",Vector2(345,84))
    _weapon.toggled.connect(_set_weapon)
    _check("Joints",Vector2(490,84)).toggled.connect(_set_joints)
    var belt := _check("Run belt",Vector2(635,84))
    belt.set_pressed_no_signal(true)
    belt.toggled.connect(_set_belt)
    _check("Action sequence",Vector2(810,84)).toggled.connect(_set_action)
    var speed := OptionButton.new()
    speed.position = Vector2(1065,80)
    speed.size = Vector2(115,44)
    for item: String in ["0.25x","0.5x","1x","2x","4x"]:
        speed.add_item(item)
    speed.select(2)
    speed.item_selected.connect(_set_speed)
    _ui.add_child(speed)
    _button("Step -",Vector2(1200,80),-1)
    _button("Step +",Vector2(1300,80),1)
    _scrub = HSlider.new()
    _scrub.position = Vector2(1420,94)
    _scrub.size = Vector2(440,24)
    _scrub.min_value = 0.0
    _scrub.max_value = Motion.CYCLE
    _scrub.step = 0.0
    _scrub.value_changed.connect(_seek)
    _ui.add_child(_scrub)
    _status = _label("",Vector2(45,1008),21)
    _sample()

func _label(value: String,pos: Vector2,size: int) -> Label:
    var l := Label.new()
    l.text = value
    l.position = pos
    l.add_theme_font_size_override("font_size",size)
    l.add_theme_color_override("font_color",Color("ede8f4"))
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _ui.add_child(l)
    return l

func _check(value: String,pos: Vector2) -> CheckButton:
    var c := CheckButton.new()
    c.text = value
    c.position = pos
    c.add_theme_font_size_override("font_size",19)
    _ui.add_child(c)
    return c

func _button(value: String,pos: Vector2,dir: int) -> void:
    var b := Button.new()
    b.text = value
    b.position = pos
    b.size = Vector2(90,44)
    b.pressed.connect(_step.bind(dir))
    _ui.add_child(b)

func _period() -> float:
    return Motion.SEQUENCE if _action else Motion.CYCLE

func _set_pause(value: bool) -> void:
    _paused = value

func _set_mirror(value: bool) -> void:
    _left = value
    for old: CoreRig in _old:
        old.set_facing_left(value)
    for stick: Stick in _new:
        stick.set_facing_left(value)
    for sprite: Sprite2D in _sprite:
        sprite.scale.x = absf(sprite.scale.x)*(-1.0 if value else 1.0)
    queue_redraw()

func _set_weapon(value: bool) -> void:
    _armed = value
    _sample()

func _set_joints(value: bool) -> void:
    for stick: Stick in _new:
        stick.set_debug(value)

func _set_belt(value: bool) -> void:
    _belt = value
    queue_redraw()

func _set_action(value: bool) -> void:
    _action = value
    _weapon.disabled = value
    _weapon.set_pressed_no_signal(true if value else _armed)
    _time = 0.0
    _scrub.set_value_no_signal(0.0)
    _scrub.max_value = _period()
    _sample()

func _set_speed(index: int) -> void:
    _speed = [0.25,0.5,1.0,2.0,4.0][index]
    _sample()

func _seek(value: float) -> void:
    _paused = true
    _pause.set_pressed_no_signal(true)
    _time = minf(value,_period()-0.000001)
    _sample()

func _step(dir: int) -> void:
    _seek(fposmod(_time+float(dir)/60.0,_period()))

func _sample() -> void:
    var t := fposmod(_time, Motion.CYCLE)
    for old: CoreRig in _old:
        old.sample_pose(t)
    for sprite: Sprite2D in _sprite:
        sprite.texture = _cells[mini(11,floori(t/Motion.CYCLE*12.0))]
    for stick: Stick in _new:
        if _action:
            stick.sample_sequence(_time)
        else:
            stick.sample_run(t,_armed)
    _scrub.set_value_no_signal(_time)
    var phase := Motion.sequence_phase(_time) if _action else "RUN"
    _status.text = "%s  |  %.3f s  |  %.2fx  |  No body textures / no gameplay changes" % [phase,_time,_speed]
    queue_redraw()

func _process(delta: float) -> void:
    if not _paused:
        _time = fposmod(_time+delta*_speed,_period())
        _sample()

func _input(event: InputEvent) -> void:
    if _pause == null or not event is InputEventKey or event.keycode != KEY_SPACE:
        return
    if event.pressed and not event.echo:
        _pause.button_pressed = not _pause.button_pressed
    get_viewport().set_input_as_handled()

func _draw_belt(center: float,y: float,size: float) -> void:
    # Visual reference only, synchronized to continuous clip phase.
    var spacing := Motion.BELT_SPEED*Motion.CYCLE*size/4.0
    var sign_dir := -1.0 if _left else 1.0
    var offset := fposmod(-sign_dir*Motion.BELT_SPEED*_time*size,spacing)
    var x := center-300.0+offset-spacing
    while x < center+300.0:
        var a := maxf(center-300.0,x)
        var b := minf(center+300.0,x+spacing*0.20)
        if a < b:
            draw_line(Vector2(a,y+6.0),Vector2(b,y+6.0),Color("517b88"),2.0)
        x += spacing

func _draw() -> void:
    draw_rect(Rect2(0,0,1920,1080),Color("16151c"))
    for i: int in 3:
        var x := float(i)*640.0+20.0
        var stage := Color("b8b8bd") if i == 2 else Color("292632")
        draw_rect(Rect2(x,246,600,459),stage)
        draw_rect(Rect2(x,790,600,160),stage)
        for y: int in [705,950]:
            draw_line(Vector2(x,y),Vector2(x+600.0,y),Color("86818d"),2.0)
    if _belt and not _action:
        _draw_belt(1600.0,705.0,CLOSE)
        _draw_belt(1600.0,950.0,COMPACT)
