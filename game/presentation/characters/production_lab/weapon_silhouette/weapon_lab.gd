extends Node2D
const Rig = preload("res://game/presentation/characters/production_lab/weapon_silhouette/weapon_rig.gd")
const Library = preload("res://game/presentation/characters/production_lab/equipment_v08/equipment_library.gd")
const GEARS := ["gauntlets","bow","scythe"]
const COLORS := [Color("ffbf35"),Color("32a9ef"),Color("ec466c")]
var _library := Library.new()
var _rigs: Array[Rig] = []
var _time := 0.0
var _motion := false
var _left := false
var _body_only := false
var _ready_ok := false

func _ready() -> void:
    if not _library.load_library():
        push_error(_library.error)
        get_tree().quit(1)
        return
    for i: int in 3:
        for j: int in 2:
            var rig := Rig.new()
            rig.position = Vector2(340+620*i,665 if j==0 else 930)
            rig.scale = Vector2.ONE*(1.35 if j==0 else 0.32)
            add_child(rig)
            _rigs.append(rig)
    _label("VOID REBIRTH   /   WEAPON SILHOUETTE LAB",Vector2(50,28),34,Color("eae9f3"))
    _label("Same V0.8 procedural skeleton   |   visual prototype only",Vector2(52,77),21,Color("a8adbc"))
    for i: int in 3:
        var x := 48+620*i
        _label(["GAUNTLETS","BOW","SCYTHE"][i],Vector2(x,130),30,COLORS[i])
        _label(["Dual wrist mounts / Brawler","Off-hand grip / Archer","Main-hand carry / class TBD"][i],Vector2(x,176),19,Color("a8adbc"))
        _label("GAME SCALE 0.32x",Vector2(x,770),18,Color("a8adbc"))
    _label("SPACE: play/pause    M: mirror    B: body only    S: save PNG",Vector2(50,1008),21,Color("c7c8d4"))
    _ready_ok = true
    _sample()
    if "--capture" in OS.get_cmdline_user_args():
        _capture_set.call_deferred()

func _label(value: String,pos: Vector2,font_size: int,color: Color) -> void:
    var label := Label.new()
    label.text = value
    label.position = pos
    label.add_theme_font_size_override("font_size",font_size)
    label.add_theme_color_override("font_color",color)
    add_child(label)

func _sample() -> void:
    for i: int in 3:
        var gear: String = GEARS[i]
        var id := "fists_ready" if i==0 else ("bow_ready" if i==1 else "idle")
        if _motion:
            id = "fist_punch" if i==0 else ("bow_shot" if i==1 else "walk")
        var t := fposmod(_time,_library.duration(id)) if _motion else 0.0
        var pose := _library.sample_pose(id,t,"staff" if i==2 else "auto")
        for j: int in 2:
            var rig := _rigs[i*2+j]
            rig.set_facing_left(_left)
            rig.sample_equipment(pose,gear,_library.draw_weight(id,t))
            rig.set_body_only(_body_only)

func _process(delta: float) -> void:
    if _ready_ok and _motion:
        _time += delta
        _sample()

func _unhandled_key_input(event: InputEvent) -> void:
    if not _ready_ok or not event is InputEventKey or not event.pressed or event.echo:
        return
    match event.keycode:
        KEY_SPACE:
            _motion = not _motion
            _time = 0.0
        KEY_M:
            _left = not _left
        KEY_B:
            _body_only = not _body_only
        KEY_S:
            _capture_one("user://weapon_preview.png")
    _sample()

func _capture_one(path: String) -> Error:
    await RenderingServer.frame_post_draw
    var img := get_viewport().get_texture().get_image()
    if img == null or img.is_empty():
        push_error("Framebuffer unavailable; use a rendered display, not --headless.")
        return ERR_UNAVAILABLE
    var result := img.save_png(path)
    print("Weapon screenshot: ",ProjectSettings.globalize_path(path)," ",img.get_size()," result=",result)
    return result

func _capture_set() -> void:
    if DisplayServer.get_name()=="headless":
        push_error("Real framebuffer capture requires a display.")
        get_tree().quit(1)
        return
    var ok := true
    for mirror: bool in [false,true]:
        _left = mirror
        _motion = false
        _body_only = false
        _sample()
        var suffix := "left" if mirror else "right"
        var result := await _capture_one("user://weapon_ready_"+suffix+".png")
        ok = ok and result==OK
        _motion = true
        _time = 0.32
        _sample()
        _motion = false
        result = await _capture_one("user://weapon_action_"+suffix+".png")
        ok = ok and result==OK
    get_tree().quit(0 if ok else 1)

func _draw() -> void:
    draw_rect(Rect2(0,0,1920,1080),Color("151923"))
    for i: int in 3:
        var x := 48.0+620.0*i
        draw_rect(Rect2(x,214,584,504),Color("aeb2bb"))
        draw_rect(Rect2(x,805,584,170),Color("aeb2bb"))
        draw_line(Vector2(x+12,665),Vector2(x+572,665),Color("747a86"),2.0)
        draw_line(Vector2(x+12,930),Vector2(x+572,930),Color("747a86"),1.0)
        draw_rect(Rect2(x,214,584,504),COLORS[i],false,2.0)
