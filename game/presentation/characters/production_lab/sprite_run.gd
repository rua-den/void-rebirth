extends Node2D
## V0.4 isolated full-body sprite renderer. A shared lab clock owns phase.
## Never advances combat, transforms a gameplay actor, or changes hitboxes.
const ROOT_PATH := "res://assets/characters/production_core/run_v04/"
const MANIFEST_PATH := ROOT_PATH + "run_manifest.json"
const ATLAS_PATH := ROOT_PATH + "run_atlas.png"
const WEAPON: Texture2D = preload("res://assets/characters/production_core/run_v04/weapon_preview.svg")
const CYCLE := 0.72
const COUNT := 12
const WEAPON_PIVOT := Vector2(40, 166)
const EXPECTED_ATLAS_SHA := "9c4ea0dd04a849c9587bd8e6cc55d4cd64ab0b591db6d4621919ab159bc9b6ff"

var available := false
var load_status := "Run atlas missing. Extract the owner asset bundle at repo root."
var _view: Node2D
var _sprite: AnimatedSprite2D
var _weapon: Sprite2D
var _frames: Array = []
var _root := Vector2(192, 356)
var _show_weapon := false
var _index := 0

func _ready() -> void:
    if not FileAccess.file_exists(ATLAS_PATH):
        return
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
    if not raw is Dictionary or int(raw.get("schema_version", 0)) != 1:
        load_status = "Invalid run manifest."
        return
    if String(raw.get("atlas_sha256", "")) != EXPECTED_ATLAS_SHA or FileAccess.get_sha256(ATLAS_PATH) != EXPECTED_ATLAS_SHA:
        load_status = "Run atlas SHA-256 mismatch. Use the exact supplied bundle."
        return
    _frames = raw.get("frames", [])
    if _frames.size() != COUNT or absf(float(raw.get("cycle_seconds", 0)) - CYCLE) > 0.00001:
        load_status = "Invalid frame count or cycle length."
        return
    # Read exact local source PNG; no imported compression or missing preload.
    # This is an editor/lab experiment, not an export packaging contract.
    var image := Image.load_from_file(ATLAS_PATH)
    if image == null or image.is_empty() or image.get_size() != Vector2i(1536, 1152):
        load_status = "Invalid run atlas dimensions."
        return
    var texture := ImageTexture.create_from_image(image)
    var library := SpriteFrames.new()
    library.add_animation(&"run")
    library.set_animation_loop(&"run", true)
    library.set_animation_speed(&"run", COUNT / CYCLE)
    for i: int in COUNT:
        var data: Dictionary = _frames[i]
        var rect: Array = data["rect"]
        if int(data["index"]) != i or rect != [i % 4 * 384, floori(float(i) / 4.0) * 384, 384, 384]:
            load_status = "Frame order or rect mismatch."
            return
        var cell := AtlasTexture.new()
        cell.atlas = texture
        cell.region = Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3]))
        cell.filter_clip = true
        library.add_frame(&"run", cell)
    _view = Node2D.new()
    _view.name = "Facing"
    add_child(_view)
    _sprite = AnimatedSprite2D.new()
    _sprite.name = "FullBody"
    _sprite.sprite_frames = library
    _sprite.animation = &"run"
    _sprite.centered = false
    _sprite.position = -_root
    _sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    _view.add_child(_sprite)
    _weapon = Sprite2D.new()
    _weapon.name = "ForegroundWeaponTrial"
    _weapon.texture = WEAPON
    _weapon.centered = false
    _weapon.offset = -WEAPON_PIVOT
    _weapon.z_index = 5
    _view.add_child(_weapon)
    available = true
    load_status = "12 full-body frames / exact owner atlas"
    sample(0.0)

func sample(seconds: float) -> void:
    if not available:
        return
    var phase := fposmod(seconds, CYCLE)
    if CYCLE - phase < 0.000001:
        phase = 0.0
    _index = mini(COUNT - 1, floori(phase / CYCLE * COUNT + 0.000001))
    _sprite.set_frame_and_progress(_index, 0.0)
    var frame: Dictionary = _frames[_index]
    var hand: Array = frame["main_hand"]
    _weapon.position = Vector2(float(hand[0]), float(hand[1])) - _root
    _weapon.rotation = deg_to_rad(float(frame["grip_angle_deg"]))
    _weapon.visible = _show_weapon and frame["weapon_layer"] == "foreground"

func set_facing_left(left: bool) -> void:
    if available:
        _view.scale = Vector2(-1.0 if left else 1.0, 1.0)

func set_weapon_preview(enabled: bool) -> void:
    _show_weapon = enabled
    if available:
        _weapon.visible = enabled

func get_frame_index() -> int:
    return _index

func get_grip_position() -> Vector2:
    return to_local(_weapon.global_position) if available else Vector2.ZERO

func get_frame_count() -> int:
    return _sprite.sprite_frames.get_frame_count(&"run") if available else 0

func is_weapon_visible() -> bool:
    return available and _weapon.visible
