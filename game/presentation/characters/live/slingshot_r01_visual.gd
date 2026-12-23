extends Node2D
## Two-arm visual fit from the approved-preview proof dd4231d. One existing
## mirrored skeleton owns all mounts; the painted cells never drive combat.
const Ratios = preload("res://game/presentation/characters/runtime/motion/motion.gd")
const PART_SCALE := 0.38
const FORK_PIVOT := Vector2(52, 119)
const FORK_TIPS := [Vector2(21, 27), Vector2(83, 27)]
const BAND_START := Vector2(12, 13)
const BAND_END := Vector2(68, 13)

var _fork: Sprite2D
var _pouch: Sprite2D
var _bands: Array[Sprite2D] = []
# The Tier I cells above, unless a registered tier row supplies its own.
var _tips: Array = FORK_TIPS
var _band_start := BAND_START
var _band_end := BAND_END


## `parts` is a registered fork, elastic, pouch row; empty keeps the Tier I registration.
func bind(atlas: Texture2D, main_hand: Node2D, off_hand: Node2D, parts: Array = []) -> void:
    var fork := {"region": Rect2(0, 0, 104, 164), "pivot": FORK_PIVOT, "scale": Vector2.ONE * PART_SCALE}
    var elastic := {"region": Rect2(104, 0, 80, 26), "pivot": BAND_START, "scale": Vector2.ONE * PART_SCALE}
    var pouch := {"region": Rect2(184, 0, 50, 38), "pivot": Vector2(24, 18), "scale": Vector2.ONE * PART_SCALE}
    if not parts.is_empty():
        fork = parts[0]
        elastic = parts[1]
        pouch = parts[2]
        _tips = fork["endpoints"]
        _band_start = elastic["endpoints"][0]
        _band_end = elastic["endpoints"][1]
    _fork = _sprite("SlingshotForkR01", main_hand, atlas, fork, 5)
    _pouch = _sprite("SlingshotPouchR01", off_hand, atlas, pouch, 5)
    # Reuse one authored elastic cell in two reactive segments, under fork and pouch.
    # Mount to main hand so the entire assembled visual reflects exactly once.
    for id: String in ["SlingshotElasticNear", "SlingshotElasticFar"]:
        _bands.append(_sprite(id, main_hand, atlas, elastic, 4))


func _sprite(id: String, parent: Node2D, atlas: Texture2D, part: Dictionary, layer: int) -> Sprite2D:
    var cell := AtlasTexture.new()
    cell.atlas = atlas
    cell.region = part["region"]
    cell.filter_clip = true
    var sprite := Sprite2D.new()
    sprite.name = id
    sprite.texture = cell
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    sprite.centered = false
    sprite.offset = -Vector2(part["pivot"])
    sprite.scale = part["scale"]
    sprite.z_index = layer
    sprite.hide()
    parent.add_child(sprite)
    return sprite


## The sprites live on the rig's mounts, so removing this node alone would leave them.
func release() -> void:
    for sprite: Sprite2D in [_fork, _pouch] + _bands:
        sprite.get_parent().remove_child(sprite)
        sprite.queue_free()
    _bands.clear()


## No taut band in the stock relaxed/run pose: those wrists do not meet the
## candidate's unstretched registration. Only a real approved-trial action
## supplies the two-arm pose; idle/run retain the unchanged fork/grip.
func show_pose(held: bool, drawing: bool) -> void:
    _fork.visible = held
    _pouch.visible = held and drawing
    for i: int in _bands.size():
        var band := _bands[i]
        band.visible = _pouch.visible
        if band.visible:
            var mount := band.get_parent() as Node2D
            var tip := mount.to_local(_fork.to_global(_tips[i] + _fork.offset))
            var span := mount.to_local(_pouch.global_position) - tip
            band.position = tip
            band.rotation = span.angle()
            band.scale.x = span.length() / (_band_end.x - _band_start.x)


func fork() -> Sprite2D:
    return _fork


## Apply exactly the prior R01 ready and pull geometry, with the original
## upper/lower lengths and original stock head, torso, legs and foot contact.
static func pose_draw(pose: Dictionary, draw: float) -> bool:
    var shoulder: Vector2 = pose["shoulder"]
    var upper: float = Ratios.UPPER_ARM
    var lower: float = Ratios.FOREARM
    var upper_angle := deg_to_rad(40.0)
    var elbow_r := shoulder + Vector2(sin(upper_angle), cos(upper_angle)) * upper
    var wrist_r := elbow_r + Vector2.RIGHT * lower
    var half_gap: float = (FORK_TIPS[1].x - FORK_TIPS[0].x) * PART_SCALE * 0.5
    # Tiny margin preserves nominal elastic length at rest after float transforms.
    var nominal: float = (BAND_END.x - BAND_START.x) * PART_SCALE - 0.005
    var wrist_l := wrist_r + Vector2(0.0, (FORK_TIPS[0].y - FORK_PIVOT.y) * PART_SCALE
        - sqrt(nominal * nominal - half_gap * half_gap)) + Vector2(-38.0, 8.0) * draw
    var reach := wrist_l.distance_to(shoulder)
    if reach <= absf(upper - lower) or reach >= upper + lower:
        return false
    var axis := (wrist_l - shoulder) / reach
    var along := (upper * upper - lower * lower + reach * reach) / (2.0 * reach)
    pose["r_elbow"] = elbow_r
    pose["r_wrist"] = wrist_r
    pose["l_elbow"] = shoulder + axis * along + Vector2(-axis.y, axis.x) * sqrt(upper * upper - along * along)
    pose["l_wrist"] = wrist_l
    return true
