extends Node2D
const V1 = preload("res://game/presentation/characters/production_lab/weapon_silhouette/weapon_rig.gd")
const V2 = preload("res://game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2/gauntlet_rig.gd")
const Art = preload("res://game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2/gauntlet_art.gd")
const Library = preload("res://game/presentation/characters/production_lab/equipment_v08/equipment_library.gd")
var _library := Library.new()
var _rigs: Array[V1] = []
var _clip := "fists_ready"
var _time := 0.0
var _playing := false
var _heated := false
var _mirror := false
var _body_only := false
var _dark := false
var _status: Label
var _ready_ok := false

func _ready() -> void:
    if not _library.load_library():
        push_error(_library.error)
        get_tree().quit(1)
        return
    for column: int in 2:
        for row: int in 2:
            var rig: V1 = V1.new() if column==0 else V2.new()
            rig.position = Vector2(340+620*column,700 if row==0 else 938)
            rig.scale = Vector2.ONE*(1.35 if row==0 else 0.32)
            add_child(rig)
            _rigs.append(rig)
    _label("VOID REBIRTH / GAUNTLET V2 / GODOT PROCEDURAL ART",Vector2(48,22),34,Color("eef1f7"))
    _label("Original stickman and authored fist motion / identical poses / no gameplay changes",Vector2(48,70),20,Color("a6adbd"))
    _label("V1 / BASELINE",Vector2(48,128),28,Color("a6adbd"))
    _label("V2 / SOLAR FORGE",Vector2(668,128),28,Color("ffbc25"))
    _label("V2 / DETAIL",Vector2(1288,128),28,Color("ffbc25"))
    _label("Cold steel + crystal",Vector2(1288,208),19,Color("a6adbd"))
    _label("Heated / optional flame geometry",Vector2(1288,480),19,Color("a6adbd"))
    for i: int in 2:
        var art := Art.new()
        art.position = Vector2(1570,365+270*i)
        art.scale = Vector2.ONE*3.15
        art.set_heat(i==1)
        add_child(art)
        _label("GAME SCALE / 0.32x",Vector2(48+620*i,784),18,Color("a6adbd"))
    _label("Space play/pause | R ready | P punch | H heat | M mirror | B body only | D dark backdrop | S save PNG",Vector2(48,1008),19,Color("d4d6df"))
    _status = _label("",Vector2(1288,840),19,Color("d4d6df"))
    _ready_ok = true
    _sample()
    if "--capture" in OS.get_cmdline_user_args():
        _capture_set.call_deferred()

func _label(value: String,pos: Vector2,font_size: int,color: Color) -> Label:
    var label := Label.new()
    label.text = value
    label.position = pos
    label.add_theme_font_size_override("font_size",font_size)
    label.add_theme_color_override("font_color",color)
    add_child(label)
    return label

func _sample() -> void:
    var pose := _library.sample_pose(_clip,_time)
    for rig: V1 in _rigs:
        rig.set_facing_left(_mirror)
        rig.sample_equipment(pose,"gauntlets")
        rig.set_body_only(_body_only)
        if rig is V2:
            var v2 := rig as V2
            v2.set_heat(_heated)
    _status.text = "%s / %.3f s\nHeat: %s / Facing: %s\nBody only: %s" % [_clip,_time,"ON" if _heated else "OFF","LEFT" if _mirror else "RIGHT",str(_body_only)]
    queue_redraw()

func _process(delta: float) -> void:
    if not _ready_ok or not _playing:
        return
    _time = fposmod(_time+delta,_library.duration(_clip))
    _sample()

func _unhandled_key_input(event: InputEvent) -> void:
    if not _ready_ok or not event is InputEventKey or not event.pressed or event.echo:
        return
    match event.keycode:
        KEY_SPACE: _playing = not _playing
        KEY_R:
            _clip = "fists_ready"
            _time = 0.0
        KEY_P:
            _clip = "fist_punch"
            _time = 0.0
        KEY_H: _heated = not _heated
        KEY_M: _mirror = not _mirror
        KEY_B: _body_only = not _body_only
        KEY_D: _dark = not _dark
        KEY_S: _capture_one("user://gauntlet_v2_manual.png")
    _sample()

func _capture_one(path: String) -> Error:
    await RenderingServer.frame_post_draw
    var img := get_viewport().get_texture().get_image()
    if img == null or img.is_empty():
        return ERR_UNAVAILABLE
    var result := img.save_png(path)
    print("Gauntlet V2 framebuffer: ",ProjectSettings.globalize_path(path)," ",img.get_size()," result=",result)
    return result

func _capture_set() -> void:
    if DisplayServer.get_name()=="headless":
        push_error("Rendered display required for evidence.")
        get_tree().quit(1)
        return
    _playing = false
    var ok := true
    for mirror: bool in [false,true]:
        _mirror = mirror
        _body_only = false
        _dark = false
        var suffix := "left" if mirror else "right"
        _clip = "fists_ready"
        _time = 0.0
        _heated = false
        _sample()
        var result := await _capture_one("user://gauntlet_v2_ready_"+suffix+".png")
        ok = ok and result==OK
        _clip = "fist_punch"
        _time = 0.18
        _heated = true
        _sample()
        result = await _capture_one("user://gauntlet_v2_punch_"+suffix+".png")
        ok = ok and result==OK
        _dark = true
        _sample()
        result = await _capture_one("user://gauntlet_v2_dark_"+suffix+".png")
        ok = ok and result==OK
    get_tree().quit(0 if ok else 1)

func _draw() -> void:
    draw_rect(Rect2(0,0,1920,1080),Color("151923"))
    var background := Color("393b48") if _dark else Color("aeb2bb")
    for i: int in 2:
        var x := 48.0+620.0*i
        draw_rect(Rect2(x,178,584,560),background)
        draw_rect(Rect2(x,815,584,170),background)
        draw_line(Vector2(x+12,700),Vector2(x+572,700),Color("747a86"),2.0)
        draw_line(Vector2(x+12,938),Vector2(x+572,938),Color("747a86"),1.0)
    draw_rect(Rect2(1288,240,584,218),Color("222936"))
    draw_rect(Rect2(1288,512,584,250),Color("222936"))
