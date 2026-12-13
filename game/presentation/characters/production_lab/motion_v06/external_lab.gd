extends Node2D
## Native AATTAAI clip vs the same motion retargeted onto V0.5.
## Fresh clones start in a labelled no-source state; no licensed data is tracked.
const Clip = preload("res://game/presentation/characters/production_lab/motion_v06/external_clip.gd")
const Stick = preload("res://game/presentation/characters/production_lab/motion_v05/stickman.gd")
const Retarget = preload("res://game/presentation/characters/production_lab/motion_v06/retarget_rig.gd")
const M = preload("res://game/presentation/characters/production_lab/motion_v05/motion.gd")
const LOCAL := "res://game/presentation/characters/production_lab/motion_v06/local/"
const RUNTIME := "res://addons/AATTAAI/AATTAI_runtime.gd"
const CLOSE := 0.95
const SMALL := 0.32
var _clip := Clip.new()
var _baseline: Array[Stick] = []
var _retarget: Array[Retarget] = []
var _native: Array[AnimationPlayer] = []
var _native_facing: Array[Node2D] = []
var _available := false
var _started := false
var _time := 0.0
# Separate bounded clock: source loop boundaries must not reset V0.5 gait.
var _reference_phase := 0.0
var _speed := 1.0
var _paused := false
var _armed := false
var _left := false
var _ui: Control
var _pause: CheckButton
var _scrub: HSlider
var _status: Label
var _native_status: Label
var _source_status: Label

func _ready() -> void:
    # A preconfigured clip supports deterministic, license-free lab fixtures.
    _available = _clip.duration > 0.0 or _clip.load_local()
    for i: int in 2:
        var y := 710.0 if i == 0 else 952.0
        var s := CLOSE if i == 0 else SMALL
        var old := Stick.new()
        old.position = Vector2(320.0,y)
        old.scale = Vector2.ONE*s
        add_child(old)
        _baseline.append(old)
        var rig := Retarget.new()
        rig.position = Vector2(1600.0,y)
        rig.scale = Vector2.ONE*s
        add_child(rig)
        rig.visible = _available
        _retarget.append(rig)
    var canvas := CanvasLayer.new()
    add_child(canvas)
    _ui = Control.new()
    _ui.size = Vector2(1920,1080)
    _ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    canvas.add_child(_ui)
    _label("VOID REBIRTH  /  V0.6 EXTERNAL MOTION LAB",Vector2(42,24),34)
    _label("V0.5  /  PROCEDURAL RUN",Vector2(44,172),23)
    _label("AATTAAI  /  ORIGINAL IMPORT",Vector2(684,172),23)
    _label("V0.6  /  RETARGETED STICKMAN",Vector2(1324,172),23)
    _label("Independent Run clock / 0.72 s cycle",Vector2(44,210),17)
    _native_status = _label("Native import unavailable",Vector2(684,210),17)
    _source_status = _label("No source prepared",Vector2(1324,210),17)
    for x: int in [44,684,1324]:
        _label("GAME SCALE  /  0.32x",Vector2(x,756),19)
    _pause = _check("Pause",Vector2(44,85))
    _pause.toggled.connect(_set_pause)
    _check("Mirror",Vector2(190,85)).toggled.connect(_set_mirror)
    var sword := _check("Sword socket trial",Vector2(340,85))
    sword.disabled = not _available
    sword.toggled.connect(_set_armed)
    _check("Joints",Vector2(610,85)).toggled.connect(_set_joints)
    var speed := OptionButton.new()
    speed.position = Vector2(775,81)
    speed.size = Vector2(120,45)
    for item: String in ["0.25x","0.5x","1x","2x","4x"]:
        speed.add_item(item)
    speed.select(2)
    speed.item_selected.connect(_set_speed)
    _ui.add_child(speed)
    _button("Step -",Vector2(920,81),-1)
    _button("Step +",Vector2(1030,81),1)
    _scrub = HSlider.new()
    _scrub.position = Vector2(1150,94)
    _scrub.size = Vector2(700,26)
    _scrub.min_value = 0.0
    _scrub.max_value = _period()
    _scrub.step = 0.0
    _scrub.value_changed.connect(_seek)
    _ui.add_child(_scrub)
    _status = _label("",Vector2(44,1008),20)
    if _available:
        _source_status.text = "%s | %.1f fps" % [String(_clip.data["clip"]),_clip.fps]
        await _build_native()
    else:
        _label("Prepare an upstream sample or your local licensed pack.",Vector2(1325,430),17)
        _label("See motion_v06/README.md. No body source committed.",Vector2(1325,458),17)
    _started = true
    _sample()

func _period() -> float:
    return _clip.duration if _available else M.CYCLE

func _build_native() -> void:
    # Use local files only; importer is the exact pinned MIT runtime, not the editor plugin.
    var info: Variant = _clip.data.get("native_atlas")
    if not info is Dictionary:
        return
    for name: String in ["spritemap1.json","spritemap1.png","native_animation.json"]:
        if not FileAccess.file_exists(LOCAL+name):
            _native_status.text = "Native files absent; retarget still usable"
            return
    if FileAccess.get_sha256(LOCAL+"spritemap1.json") != String(info.get("json_sha256","")) or FileAccess.get_sha256(LOCAL+"spritemap1.png") != String(info.get("png_sha256","")) or FileAccess.get_sha256(LOCAL+"native_animation.json") != String(info.get("animation_sha256","")):
        _native_status.text = "Native files do not match prepared hashes"
        return
    var script := load(RUNTIME) as Script
    if script == null:
        _native_status.text = "Pinned runtime unavailable"
        return
    for key: String in ["source_scale","source_floor_estimate","source_center_x"]:
        if not Clip._numeric(_clip.data.get(key)):
            _native_status.text = "Missing native reference calibration"
            return
    var source_scale := float(_clip.data["source_scale"])
    if source_scale <= 0.0 or source_scale >= 100.0:
        return
    for i: int in 2:
        var y := 710.0 if i == 0 else 952.0
        var s := (CLOSE if i == 0 else SMALL)*source_scale
        var face := Node2D.new()
        face.position = Vector2(960.0,y)
        face.scale = Vector2(-1.0 if _left else 1.0,1.0)
        add_child(face)
        var native: Node2D = script.new()
        native.position = Vector2(-float(_clip.data["source_center_x"]),-float(_clip.data["source_floor_estimate"]))*s
        native.scale = Vector2.ONE*s
        face.add_child(native)
        # Runtime supports a single animation JSON. Explicit FPS prevents
        # loss of the master's metadata. Native floor is an estimate.
        native.set("fps_override",roundi(_clip.fps))
        # Pinned runtime sets AnimationPlayer.autoplay after scene entry
        # only when auto_play is empty. Opt out; the lab owns playback.
        # No paths or player existed at native._ready(), so this is not
        # a request to play an animation with this sentinel name.
        native.set("auto_play","__external_lab_manual_clock__")
        await native.call("build",LOCAL+"spritemap1.json",LOCAL+"native_animation.json",LOCAL+"spritemap1.png","",true,false,"Linear","Linear")
        var player := native.get_node_or_null("AnimationPlayer") as AnimationPlayer
        if player == null or player.get_animation_list().is_empty():
            face.queue_free()
            _native_status.text = "Native importer failed; inspect Godot logs"
            return
        var names := player.get_animation_list()
        if names.size() != 1:
            face.queue_free()
            _native_status.text = "Unexpected native animation count"
            return
        var animation := player.get_animation(names[0])
        if absf(animation.length-_clip.duration)>0.001:
            face.queue_free()
            _native_status.text = "Native duration mismatch"
            return
        animation.loop_mode = Animation.LOOP_LINEAR if _clip.loops else Animation.LOOP_NONE
        player.play(names[0])
        player.pause()
        _native.append(player)
        _native_facing.append(face)
        face.scale = Vector2(-1.0 if _left else 1.0,1.0)
    _native_status.text = "Pinned runtime / estimated source floor"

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

func _button(value: String,pos: Vector2,direction: int) -> void:
    var b := Button.new()
    b.text = value
    b.position = pos
    b.size = Vector2(96,44)
    b.pressed.connect(_step.bind(direction))
    _ui.add_child(b)

func _set_pause(value: bool) -> void:
    # Both button and Space replay an ended one-shot from its initial pose.
    if not value and _available and not _clip.loops and _time >= _period():
        _time = 0.0
        _reference_phase = 0.0
        if _started:
            _sample()
    _paused = value

func _set_mirror(value: bool) -> void:
    _left = value
    for stick: Stick in _baseline:
        stick.set_facing_left(value)
    for stick: Retarget in _retarget:
        stick.set_facing_left(value)
    for face: Node2D in _native_facing:
        face.scale = Vector2(-1.0 if value else 1.0,1.0)

func _set_armed(value: bool) -> void:
    _armed = value
    if _started:
        _sample()

func _set_joints(value: bool) -> void:
    for stick: Retarget in _retarget:
        stick.set_debug(value)

func _set_speed(index: int) -> void:
    _speed = [0.25,0.5,1.0,2.0,4.0][index]

func _seek(value: float) -> void:
    _paused = true
    _pause.set_pressed_no_signal(true)
    _time = clampf(value,0.0,_period())
    # Explicit absolute scrub deliberately realigns both previews to the
    # selected source-local elapsed time. Normal playback never realigns.
    _reference_phase = fposmod(_time,M.CYCLE)
    if _started:
        _sample()

func _step(direction: int) -> void:
    _paused = true
    _pause.set_pressed_no_signal(true)
    var target := clampf(_time+float(direction)/(_clip.fps if _available else 60.0),0.0,_period())
    # Relative steps preserve the current independent reference phase,
    # including after multiple source cycles. Keep the old endpoint clamp.
    _reference_phase = fposmod(_reference_phase+target-_time,M.CYCLE)
    _time = target
    if _started:
        _sample()

func _sample() -> void:
    for stick: Stick in _baseline:
        stick.sample_run(_reference_phase,false)
    if _available:
        var pose := _clip.sample(_time)
        for stick: Retarget in _retarget:
            stick.sample_external(pose,_armed)
        var source_time := fposmod(_time,_clip.duration) if _clip.loops else minf(_time,_clip.duration-0.000001)
        for player: AnimationPlayer in _native:
            player.seek(source_time,true)
        _status.text = "%s | source %.3f / %.3f s | reference %.3f / %.2f s | %.2fx | sword socket trial" % [String(_clip.data["clip"]),_time,_period(),_reference_phase,M.CYCLE,_speed]
    else:
        _status.text = _clip.error+"   |   V0.5 reference remains available"
    _scrub.set_value_no_signal(_time)

func _advance_preview(delta: float) -> void:
    var amount := maxf(0.0,delta)*_speed
    var looping := not _available or _clip.loops
    if not looping:
        amount = minf(amount,maxf(0.0,_period()-_time))
    # Advance by the SAME elapsed interval, not the source's wrapped phase.
    # Separate modulo keeps both clocks bounded without long-run precision loss.
    _reference_phase = fposmod(_reference_phase+amount,M.CYCLE)
    _time += amount
    if looping:
        _time = fposmod(_time,_period())
    elif _time >= _period():
        _time = _period()
        _paused = true
        _pause.set_pressed_no_signal(true)
    _sample()

func _process(delta: float) -> void:
    if not _started or _paused:
        return
    _advance_preview(delta)

func _input(event: InputEvent) -> void:
    if not _started or not event is InputEventKey or event.keycode != KEY_SPACE:
        return
    if event.pressed and not event.echo:
        _pause.button_pressed = not _pause.button_pressed
    get_viewport().set_input_as_handled()

func _draw() -> void:
    draw_rect(Rect2(0,0,1920,1080),Color("16151c"))
    for i: int in 3:
        var x := float(i)*640.0+20.0
        var stage := Color("b8b8bd")
        draw_rect(Rect2(x,246,600,464),stage)
        draw_rect(Rect2(x,790,600,162),stage)
        for y: int in [710,952]:
            draw_line(Vector2(x,y),Vector2(x+600.0,y),Color("67616f"),2.0)
