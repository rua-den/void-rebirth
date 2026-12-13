extends Node2D
## Asset-independent audition lab; no authoritative simulation or state changes.
const Library = preload("res://game/presentation/characters/production_lab/equipment_v08/equipment_library.gd")
const Rig = preload("res://game/presentation/characters/production_lab/equipment_v08/equipment_rig.gd")
const CLOSE := 1.30
const GAME := 0.32
var _library := Library.new()
var _rigs: Array[Rig] = []
var _ids: Array[String] = []
var _id := "run"
var _time := 0.0
var _speed := 1.0
var _paused := false
var _left := false
var _belt := true
var _armor := false
var _body_only := false
var _override := "auto"
var _started := false
var _ui: Control
var _picker: OptionButton
var _gear: OptionButton
var _pause: CheckButton
var _scrub: HSlider
var _status: Label

func _ready() -> void:
    var canvas := CanvasLayer.new()
    add_child(canvas)
    _ui = Control.new()
    _ui.size = Vector2(1920,1080)
    _ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    canvas.add_child(_ui)
    _label("VOID REBIRTH / V0.8.1 CHARACTER BASE / ANIMATION LOCK",Vector2(42,20),35)
    if not _library.load_library():
        _label(_library.error,Vector2(42,100),24)
        return
    _ids = _library.get_ids()
    for i: int in 2:
        var rig := Rig.new()
        rig.position = Vector2(600,835) if i==0 else Vector2(1540,650)
        rig.scale = Vector2.ONE*(CLOSE if i==0 else GAME)
        add_child(rig)
        _rigs.append(rig)
    _picker = OptionButton.new()
    _picker.position = Vector2(42,80)
    _picker.size = Vector2(530,48)
    for id: String in _ids:
        _picker.add_item("%s / %s" % [_library.get_group(id),_library.get_label(id)])
    _picker.item_selected.connect(_select_index)
    _ui.add_child(_picker)
    _gear = OptionButton.new()
    _gear.position = Vector2(585,80)
    _gear.size = Vector2(190,48)
    for item: String in ["Auto gear","Unarmed","Sword","Staff","Sword + Shield","Bow","Gauntlets"]:
        _gear.add_item(item)
    _gear.item_selected.connect(_set_gear)
    _ui.add_child(_gear)
    var speed := OptionButton.new()
    speed.position = Vector2(790,80)
    speed.size = Vector2(118,48)
    for item: String in ["0.25x","0.5x","1x","2x","4x"]:
        speed.add_item(item)
    speed.select(2)
    speed.item_selected.connect(_set_speed)
    _ui.add_child(speed)
    _pause = _check("Pause",Vector2(930,87))
    _pause.toggled.connect(_set_pause)
    _check("Mirror",Vector2(1080,87)).toggled.connect(_set_mirror)
    _check("Joints",Vector2(1230,87)).toggled.connect(_set_joints)
    var belt := _check("Gait belt",Vector2(1380,87))
    belt.set_pressed_no_signal(true)
    belt.toggled.connect(_set_belt)
    _button("Replay",Vector2(1580,80),Vector2(130,48),_replay)
    _check("Armor fit",Vector2(1208,870)).toggled.connect(_set_armor)
    _check("Body only",Vector2(1450,870)).toggled.connect(_set_body_only)
    _button("Step -",Vector2(42,145),Vector2(105,44),_step.bind(-1))
    _button("Step +",Vector2(157,145),Vector2(105,44),_step.bind(1))
    _scrub = HSlider.new()
    _scrub.position = Vector2(285,155)
    _scrub.size = Vector2(1500,26)
    _scrub.min_value = 0.0
    _scrub.step = 0.0
    _scrub.value_changed.connect(_seek)
    _ui.add_child(_scrub)
    _label("CLOSE-UP / ORIGINAL PROCEDURAL BODY",Vector2(48,215),24)
    _label("GAME SCALE / 0.32x",Vector2(1208,215),24)
    _label("39 individual clips + 2 action drills",Vector2(1208,730),22)
    _label("Bare body default / armor fit optional",Vector2(1208,765),18)
    _label("17 attachment points / 5 weapon loadouts",Vector2(1208,798),18)
    _label("Space: pause or replay. Use timeline to inspect a pose.",Vector2(1208,831),18)
    _label("Preview speed only / item rates will consume authoritative phase.",Vector2(48,950),20)
    _status = _label("",Vector2(48,1006),22)
    _started = true
    _select_clip("run")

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

func _button(value: String,pos: Vector2,size: Vector2,callback: Callable) -> void:
    var b := Button.new()
    b.text = value
    b.position = pos
    b.size = size
    b.pressed.connect(callback)
    _ui.add_child(b)

func _select_index(index: int) -> void:
    _select_clip(_ids[index])

func _select_clip(id: String) -> void:
    if not (id in _ids):
        return
    _id = id
    _picker.select(_ids.find(id))
    _override = "auto"
    _gear.select(0)
    _gear.disabled = not _library.supports_gear_override(id)
    _time = 0.0
    _scrub.set_value_no_signal(0.0)
    _scrub.max_value = _library.duration(id)
    _sample()

func _set_gear(index: int) -> void:
    if _library.supports_gear_override(_id):
        _override = Library.LOADOUTS[index]
        _sample()

func _set_speed(index: int) -> void:
    _speed = [0.25,0.5,1.0,2.0,4.0][index]
    _sample()

func _set_pause(value: bool) -> void:
    if not value and not _library.loops(_id) and _time>=_library.duration(_id):
        _time = 0.0
    _paused = value
    _sample()

func _set_mirror(value: bool) -> void:
    _left = value
    for rig: Rig in _rigs:
        rig.set_facing_left(value)
    queue_redraw()

func _set_joints(value: bool) -> void:
    for rig: Rig in _rigs:
        rig.set_debug(value)

func _set_armor(value: bool) -> void:
    _armor = value
    _sample()

func _set_body_only(value: bool) -> void:
    _body_only = value
    _sample()

func _set_belt(value: bool) -> void:
    _belt = value
    queue_redraw()

func _replay() -> void:
    _time = 0.0
    _paused = false
    _pause.set_pressed_no_signal(false)
    _sample()

func _seek(value: float) -> void:
    _paused = true
    _pause.set_pressed_no_signal(true)
    _time = clampf(value,0.0,_library.duration(_id))
    _sample()

func _step(direction: int) -> void:
    var t := _time+float(direction)/60.0
    if _library.loops(_id):
        t = fposmod(t,_library.duration(_id))
    _seek(t)

func _sample() -> void:
    var pose := _library.sample_pose(_id,_time,_override)
    var gear := _library.get_gear(_id,_override)
    for rig: Rig in _rigs:
        rig.sample_equipment(pose,gear,_library.draw_weight(_id,_time))
        rig.set_armor(_armor)
        rig.set_body_only(_body_only)
    _scrub.set_value_no_signal(_time)
    var stats := _library.get_animation_stats(_id,_override)
    _status.text = "%s | %.3f / %.3f s | %s | %.2fx | %s | %s" % [_library.get_label(_id),_time,_library.duration(_id),"LOOP" if _library.loops(_id) else "ONE SHOT",_speed,gear.to_upper(),String(stats["channel"])]
    queue_redraw()

func _process(delta: float) -> void:
    if not _started or _paused:
        return
    _time += delta*_speed
    var dur := _library.duration(_id)
    if _library.loops(_id):
        _time = fposmod(_time,dur)
    elif _time>=dur:
        _time = dur
        _paused = true
        _pause.set_pressed_no_signal(true)
    _sample()

func _input(event: InputEvent) -> void:
    if not _started or not event is InputEventKey or event.keycode!=KEY_SPACE:
        return
    if event.pressed and not event.echo:
        _pause.button_pressed = not _pause.button_pressed
    get_viewport().set_input_as_handled()

func _draw_belt(center: float,y: float,size: float,half_width: float) -> void:
    var velocity := _library.belt_speed(_id)
    var spacing := velocity*_library.duration(_id)*size/4.0
    if spacing<=0.0:
        return
    var direction := -1.0 if _left else 1.0
    var offset := fposmod(-direction*velocity*_time*size,spacing)
    var x := center-half_width+offset-spacing
    while x<center+half_width:
        var a := maxf(center-half_width,x)
        var b := minf(center+half_width,x+spacing*0.2)
        if a<b:
            draw_line(Vector2(a,y+5.0),Vector2(b,y+5.0),Color("587b8b"),2.0)
        x+=spacing

func _draw() -> void:
    draw_rect(Rect2(0,0,1920,1080),Color("16151c"))
    draw_rect(Rect2(42,250,1116,670),Color("b8b8bd"))
    draw_rect(Rect2(1200,250,680,460),Color("b8b8bd"))
    draw_line(Vector2(58,835),Vector2(1142,835),Color("67616f"),2.0)
    draw_line(Vector2(1216,650),Vector2(1864,650),Color("67616f"),2.0)
    if _started and _belt and _library.is_gait(_id):
        _draw_belt(600.0,835.0,CLOSE,540.0)
        _draw_belt(1540.0,650.0,GAME,320.0)
