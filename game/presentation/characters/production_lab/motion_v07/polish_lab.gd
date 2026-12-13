extends Node2D
## Same renderer, same scale, same clock, no new animation state.
const Library = preload("res://game/presentation/characters/production_lab/motion_v07/motion_library.gd")
const Rig = preload("res://game/presentation/characters/production_lab/motion_v07/original_rig.gd")
const BEFORE := "res://game/presentation/characters/production_lab/motion_v07/heroic_baseline.json"
const IDS := ["run","slash_1","cast"]
const GEARS := ["auto","none","sword","staff"]
const SPEEDS := [0.25,0.5,1.0,2.0,4.0]
const CLOSE := 1.05
const GAME := 0.32
var _before := Library.new()
var _after := Library.new()
var _rigs: Array[Rig] = []
var _id := "run"
var _override := "auto"
var _elapsed := 0.0
var _speed := 1.0
var _paused := false
var _left := false
var _belt := true
var _body_only := false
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
    _label("VOID REBIRTH / V0.7.2 HEROIC SLASH A/B",Vector2(44,20),34)
    if not _before.load_library(BEFORE) or not _after.load_library():
        _label("Load failed: "+_before.error+" "+_after.error,Vector2(44,100),22)
        return
    for id: String in IDS:
        if absf(_before.duration(id)-_after.duration(id))>0.000001:
            _label("Duration mismatch: "+id,Vector2(44,100),22)
            return
    for column: int in 2:
        for row: int in 2:
            var rig := Rig.new()
            rig.position = Vector2(480.0+960.0*column,710.0 if row==0 else 952.0)
            rig.scale = Vector2.ONE*(CLOSE if row==0 else GAME)
            add_child(rig)
            _rigs.append(rig)
    _label("BEFORE / V0.7.1 (89941f0)",Vector2(48,205),25)
    _label("AFTER / V0.7.2",Vector2(1008,205),25)
    for x: int in [48,1008]:
        _label("GAME SCALE / 0.32x",Vector2(x,758),20)
    _picker = _option(Vector2(44,78),300.0,["Run","Slash I","Cast"],0,_select_index)
    _gear = _option(Vector2(360,78),175.0,["Auto gear","Unarmed","Sword","Staff"],0,_set_gear)
    _option(Vector2(550,78),115.0,["0.25x","0.5x","1x","2x","4x"],2,_set_speed)
    _pause = _check("Pause",Vector2(690,87),_set_pause)
    _check("Mirror",Vector2(835,87),_set_mirror)
    _check("Joints",Vector2(990,87),_set_joints)
    var belt := _check("Gait belt",Vector2(1140,87),_set_belt)
    belt.set_pressed_no_signal(true)
    _button("Replay",Vector2(1340,78),120.0,_replay)
    _check("Body only",Vector2(1480,87),_set_body_only)
    _button("Step -",Vector2(44,143),105.0,_step.bind(-1))
    _button("Step +",Vector2(162,143),105.0,_step.bind(1))
    _scrub = HSlider.new()
    _scrub.position = Vector2(290,153)
    _scrub.size = Vector2(1540,26)
    _scrub.min_value = 0.0
    _scrub.step = 0.0
    _scrub.value_changed.connect(_seek)
    _ui.add_child(_scrub)
    _status = _label("",Vector2(48,1008),22)
    _started = true
    _select_index(0)

func _label(value: String,pos: Vector2,size: int) -> Label:
    var l := Label.new()
    l.text = value
    l.position = pos
    l.add_theme_font_size_override("font_size",size)
    l.add_theme_color_override("font_color",Color("ede8f4"))
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _ui.add_child(l)
    return l

func _option(pos: Vector2,width: float,items: Array[String],selected: int,callback: Callable) -> OptionButton:
    var control := OptionButton.new()
    control.position = pos
    control.size = Vector2(width,48)
    for item: String in items:
        control.add_item(item)
    control.select(selected)
    control.item_selected.connect(callback)
    _ui.add_child(control)
    return control

func _check(value: String,pos: Vector2,callback: Callable) -> CheckButton:
    var c := CheckButton.new()
    c.text = value
    c.position = pos
    c.add_theme_font_size_override("font_size",19)
    c.toggled.connect(callback)
    _ui.add_child(c)
    return c

func _button(value: String,pos: Vector2,width: float,callback: Callable) -> void:
    var b := Button.new()
    b.text = value
    b.position = pos
    b.size = Vector2(width,44)
    b.pressed.connect(callback)
    _ui.add_child(b)

func _period() -> float:
    return _after.duration(_id)

func _phase() -> float:
    return fposmod(_elapsed,_period()) if _after.loops(_id) else minf(_elapsed,_period())

func _select_index(index: int) -> void:
    _id = IDS[index]
    _picker.select(index)
    _override = "auto"
    _gear.select(0)
    _gear.disabled = not _after.supports_gear_override(_id)
    _scrub.set_value_no_signal(0.0)
    _scrub.max_value = _period()
    _replay()

func _set_gear(index: int) -> void:
    if _after.supports_gear_override(_id):
        _override = GEARS[index]
        _sample()

func _set_speed(index: int) -> void:
    _speed = SPEEDS[index]
    _sample()

func _set_pause(value: bool) -> void:
    if not value and not _after.loops(_id) and _elapsed>=_period():
        _elapsed = 0.0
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

func _set_body_only(value: bool) -> void:
    _body_only = value
    _sample()

func _set_belt(value: bool) -> void:
    _belt = value
    queue_redraw()

func _replay() -> void:
    _elapsed = 0.0
    _paused = false
    _pause.set_pressed_no_signal(false)
    _sample()

func _seek(value: float) -> void:
    _elapsed = clampf(value,0.0,_period())
    _paused = true
    _pause.set_pressed_no_signal(true)
    _sample()

func _step(direction: int) -> void:
    var t := _phase()+float(direction)/60.0
    _seek(fposmod(t,_period()) if _after.loops(_id) else t)

func _sample() -> void:
    var t := _phase()
    var a := _before.sample_pose(_id,t,_override)
    var b := _after.sample_pose(_id,t,_override)
    var gear := _after.get_gear(_id,_override)
    for i: int in _rigs.size():
        _rigs[i].sample_original(a if i<2 else b,gear)
        # Hide only the prop after posing; identical body and grip transforms.
        if _body_only:
            var prop: Node2D = _rigs[i].get("_weapon")
            prop.visible = false
    _scrub.set_value_no_signal(t)
    var cycles := ""
    if _after.loops(_id):
        cycles = " | complete loops %d" % floori(_elapsed/_period())
    elif _elapsed>=_period():
        cycles = " | terminal pose held"
    _status.text = "%s | phase %.3f / %.3f s | %.2fx | %s%s" % [_id,t,_period(),_speed,gear.to_upper(),cycles]
    queue_redraw()

func _process(delta: float) -> void:
    if not _started or _paused:
        return
    _elapsed += delta*_speed
    if not _after.loops(_id) and _elapsed>=_period():
        _elapsed = _period()
        _paused = true
        _pause.set_pressed_no_signal(true)
    _sample()

func _input(event: InputEvent) -> void:
    if not _started or not event is InputEventKey or event.keycode!=KEY_SPACE:
        return
    if event.pressed and not event.echo:
        _pause.button_pressed = not _pause.button_pressed
    get_viewport().set_input_as_handled()

func _draw_belt(center: float,y: float,size: float) -> void:
    var velocity := _after.belt_speed(_id)
    var spacing := velocity*_period()*size/4.0
    if spacing<=0.0:
        return
    var direction := -1.0 if _left else 1.0
    var offset := fposmod(-direction*velocity*_phase()*size,spacing)
    var x := center-410.0+offset-spacing
    while x<center+410.0:
        var a := maxf(center-410.0,x)
        var b := minf(center+410.0,x+spacing*0.2)
        if a<b:
            draw_line(Vector2(a,y+5.0),Vector2(b,y+5.0),Color("587b8b"),2.0)
        x+=spacing

func _draw() -> void:
    draw_rect(Rect2(0,0,1920,1080),Color("16151c"))
    for i: int in 2:
        var x := 42.0+960.0*i
        draw_rect(Rect2(x,250,876,460),Color("b8b8bd"))
        draw_rect(Rect2(x,790,876,162),Color("b8b8bd"))
        for y: int in [710,952]:
            draw_line(Vector2(x,y),Vector2(x+876.0,y),Color("67616f"),2.0)
        if _started and _belt and _id=="run":
            _draw_belt(x+438.0,710.0,CLOSE)
            _draw_belt(x+438.0,952.0,GAME)
