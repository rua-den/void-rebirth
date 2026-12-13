extends Node2D
## Isolated visual rig. Animation keys and asset geometry are data, never combat timing.
const ASSET_ROOT := "res://assets/characters/production_core/"
const PREVIEW_ATLAS: Texture2D = preload("res://assets/characters/production_core/core_atlas.webp")
const PROFILE_HEAD: Texture2D = preload("res://assets/characters/production_core/profile_head.webp")
const SUPPORT_ALPHA := 0.12
const POSES: Array[StringName] = [&"idle", &"run", &"attack", &"dash", &"hit", &"death"]

var player: AnimationPlayer
var _skeleton: Skeleton2D
var _bones: Dictionary = {}
var _sprites: Dictionary = {}
var _supports: Dictionary = {}
var _source_joints: Dictionary = {}
var _markers: Dictionary = {}
var _layout: Dictionary
var _parts: Dictionary
var _clips: Dictionary
var _atlas: Texture2D
var _atlas_scale := 1.0
var _atlas_image: Image
var _profile_support: PackedVector2Array
var _front_head: Texture2D
var _profile_active := false
var _pelvis: Vector2
var _ground: Vector2
var _debug_overlay: Node2D

func _ready() -> void:
    # AnimationPlayer uses its default idle processing priority. Apply the
    # visual contact projection after its tracks, before the lab's fit pass.
    process_priority = 100
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASSET_ROOT + "core_layout.json"))
    var motion: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASSET_ROOT + "core_motion.json"))
    assert(parsed is Dictionary and motion is Dictionary, "Missing rig or motion manifest")
    _layout = parsed
    assert(int(_layout["schema_version"]) == 2 and int(motion["schema_version"]) == 1)
    _parts = _layout["parts"]
    _clips = motion["clips"]
    _pelvis = _vec(_layout["root"]["joint"])
    _ground = _vec(_layout["root"]["ground"])
    _atlas = PREVIEW_ATLAS
    var optional_path := ASSET_ROOT + "core_atlas.png"
    if FileAccess.file_exists(optional_path):
        var variant: Dictionary = _layout["variants"]["core_atlas.png"]
        if FileAccess.get_sha256(optional_path) == String(variant["sha256"]):
            var candidate := load(optional_path) as Texture2D
            if candidate != null and candidate.get_size() == _vec(variant["size"]):
                _atlas = candidate
        if _atlas == PREVIEW_ATLAS:
            push_warning("Ignored unrecognized optional core_atlas.png; using pinned WebP.")
    _atlas_scale = float(_atlas.get_width()) / float(_layout["atlas_size"][0])
    _atlas_image = _atlas.get_image()
    _skeleton = Skeleton2D.new()
    _skeleton.name = "Skeleton"
    add_child(_skeleton)
    _source_joints["pelvis"] = _pelvis
    _new_bone("pelvis", _skeleton, _pelvis - _ground)
    for id: String in _layout["part_order"]:
        var part: Dictionary = _parts[id]
        _part(id, String(part["parent"]), int(part["layer"]))
    var head: Sprite2D = _sprites["head"]
    _front_head = head.texture
    var profile_image := PROFILE_HEAD.get_image()
    _profile_support = _alpha_hull(profile_image, Rect2(Vector2.ZERO, Vector2(profile_image.get_size())))
    _set_bone_gizmos()
    for id: String in _layout["slots"]:
        var slot: Dictionary = _layout["slots"][id]
        _marker(id, String(slot["parent"]), _vec(slot["offset"]))
    _debug_overlay = Node2D.new()
    _debug_overlay.name = "JointOverlay"
    _debug_overlay.z_index = 100
    add_child(_debug_overlay)
    _debug_overlay.draw.connect(_draw_joints)
    _debug_overlay.hide()
    player = AnimationPlayer.new()
    player.name = "AnimationPlayer"
    player.root_node = NodePath("..")
    add_child(player)
    _install_animations()
    play_pose(&"idle")

func _vec(a: Array) -> Vector2:
    return Vector2(float(a[0]), float(a[1]))

func _new_bone(id: String, parent: Node, local_pos: Vector2) -> Bone2D:
    var bone := Bone2D.new()
    bone.name = id
    bone.position = local_pos
    bone.set_autocalculate_length_and_angle(false)
    bone.set_length(12.0)
    bone.set_bone_angle(PI / 2.0)
    parent.add_child(bone)
    bone.rest = bone.transform
    _bones[id] = bone
    return bone

func _part(id: String, parent_id: String, layer: int) -> void:
    var part: Dictionary = _parts[id]
    var joint := _vec(part["joint"])
    var parent_joint: Vector2 = _source_joints[parent_id]
    var parent_bone: Bone2D = _bones[parent_id]
    var bone := _new_bone(id, parent_bone, joint - parent_joint)
    _source_joints[id] = joint
    var rect: Array = part["rect"]
    var region := Rect2(Vector2(float(rect[0]), float(rect[1])) * _atlas_scale, Vector2(float(rect[2]), float(rect[3])) * _atlas_scale)
    var tex := AtlasTexture.new()
    tex.atlas = _atlas
    tex.region = region
    tex.filter_clip = true
    var sprite := Sprite2D.new()
    sprite.name = "Artwork"
    sprite.texture = tex
    sprite.centered = false
    sprite.position = -_vec(part["pivot"])
    sprite.scale = Vector2.ONE / _atlas_scale
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    sprite.z_index = layer
    sprite.z_as_relative = false
    bone.add_child(sprite)
    _sprites[id] = sprite
    _supports[id] = _alpha_hull(_atlas_image, region)

func _alpha_hull(img: Image, region: Rect2) -> PackedVector2Array:
    # Convex hull of visible texel extents. This is a cheap silhouette support
    # oracle, not a collision shape. Include texel corners, not just centers.
    var points := PackedVector2Array()
    var min_x := maxi(0, floori(region.position.x))
    var max_x := mini(img.get_width(), ceili(region.end.x))
    var min_y := maxi(0, floori(region.position.y))
    var max_y := mini(img.get_height(), ceili(region.end.y))
    for y: int in range(min_y, max_y):
        var first := -1
        var last := -1
        for x: int in range(min_x, max_x):
            if img.get_pixel(x, y).a >= SUPPORT_ALPHA:
                if first < 0:
                    first = x
                last = x
        if first >= 0:
            var left := maxf(float(first), region.position.x)
            var right := minf(float(last + 1), region.end.x)
            var top := maxf(float(y), region.position.y)
            var bottom := minf(float(y + 1), region.end.y)
            points.append(Vector2(left, top) - region.position)
            points.append(Vector2(right, top) - region.position)
            points.append(Vector2(left, bottom) - region.position)
            points.append(Vector2(right, bottom) - region.position)
    assert(points.size() > 2, "Art region has no visible support")
    return Geometry2D.convex_hull(points)

func _set_bone_gizmos() -> void:
    for id: String in _bones:
        var bone: Bone2D = _bones[id]
        for child: Node in bone.get_children():
            if child is Bone2D:
                var delta: Vector2 = (child as Bone2D).position
                if delta.length() > 0.01:
                    bone.set_length(delta.length())
                    bone.set_bone_angle(delta.angle())
                    break

func _marker(id: String, parent_id: String, offset: Vector2) -> void:
    var marker := Marker2D.new()
    marker.name = id
    marker.position = offset
    if parent_id == "rig":
        add_child(marker)
    else:
        var bone: Bone2D = _bones[parent_id]
        bone.add_child(marker)
    _markers[id] = marker

func _set_profile_mode(value: bool) -> void:
    _profile_active = value
    var head: Sprite2D = _sprites["head"]
    var profile: Dictionary = _layout["profile_head"]
    head.texture = PROFILE_HEAD if value else _front_head
    head.scale = _vec(profile["logical_size"]) / _vec(profile["size"]) if value else Vector2.ONE / _atlas_scale
    head.position = -_vec(profile["pivot"]) if value else -_vec(_parts["head"]["pivot"])
    for id: String in _sprites:
        var sprite: Sprite2D = _sprites[id]
        var part: Dictionary = _parts[id]
        sprite.z_index = int(part["profile_layer"]) if value else int(part["layer"])
        sprite.flip_h = value and bool(part["profile_flip_h"])
        if id != "head":
            var pivot := _vec(part["pivot"])
            if sprite.flip_h:
                pivot.x = float(part["rect"][2]) - pivot.x
            sprite.position = -pivot

func get_visual_bounds(feet_only: bool = false, part_id: String = "") -> Rect2:
    var low := Vector2(INF, INF)
    var high := Vector2(-INF, -INF)
    for id: String in _sprites:
        if not part_id.is_empty() and id != part_id:
            continue
        if feet_only and not id.begins_with("foot_"):
            continue
        var sprite: Sprite2D = _sprites[id]
        var hull: PackedVector2Array = _profile_support if _profile_active and id == "head" else _supports[id]
        for source_point: Vector2 in hull:
            var point := source_point
            if sprite.flip_h:
                point.x = float(_parts[id]["rect"][2]) * _atlas_scale - point.x
            point = to_local(sprite.to_global(point))
            low = Vector2(minf(low.x, point.x), minf(low.y, point.y))
            high = Vector2(maxf(high.x, point.x), maxf(high.y, point.y))
    return Rect2(low, high - low)

func get_run_preview_time() -> float:
    if player == null or player.assigned_animation != &"run":
        return 0.0
    var cycle := float(_clips["run"]["contact"]["cycle_seconds"])
    var t := fposmod(player.current_animation_position, cycle)
    # Animation resources may store their length at float precision.
    if cycle - t < 0.00001:
        return 0.0
    if absf(t - cycle * 0.5) < 0.00001:
        return cycle * 0.5
    return t

func get_run_preview_speed() -> float:
    return float(_clips["run"]["contact"]["preview_speed"])

func get_run_cycle_seconds() -> float:
    return float(_clips["run"]["contact"]["cycle_seconds"])

func get_run_contact_side() -> String:
    if player == null or player.assigned_animation != &"run":
        return ""
    var half := get_run_cycle_seconds() * 0.5
    var t := get_run_preview_time()
    if fposmod(t, half) > float(_clips["run"]["contact"]["stance_seconds"]) + 0.000001:
        return ""
    return "r" if t < half else "l"

func sync_ground() -> void:
    # Non-run clips retain their V0.2 grounding. Run has authored support
    # and flight intervals; do not pull airborne poses down to the floor.
    _skeleton.position = Vector2.ZERO
    var bounds := get_visual_bounds()
    if player != null and player.assigned_animation == &"run" and get_run_contact_side().is_empty():
        _skeleton.position.y = minf(0.0, -bounds.end.y)
    else:
        _skeleton.position.y = -bounds.end.y

func get_slot_position(id: String) -> Vector2:
    var marker: Marker2D = _markers[id]
    return to_local(marker.global_position)

func get_bone_position(id: String) -> Vector2:
    var bone: Bone2D = _bones[id]
    return to_local(bone.global_position)

func is_profile_active() -> bool:
    return _profile_active

func _clip(library: AnimationLibrary, id: StringName, frames: Array, loops: bool) -> void:
    var animation := Animation.new()
    animation.length = float(frames.back()["t"])
    animation.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
    for bone_id: String in _bones:
        var bone: Bone2D = _bones[bone_id]
        var track := animation.add_track(Animation.TYPE_VALUE)
        animation.track_set_path(track, NodePath(String(get_path_to(bone)) + ":rotation_degrees"))
        animation.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
        animation.value_track_set_update_mode(track, Animation.UPDATE_CONTINUOUS)
        for frame: Dictionary in frames:
            var rotations: Dictionary = frame["r"]
            animation.track_insert_key(track, float(frame["t"]), float(rotations.get(bone_id, 0.0)))
    var pelvis: Bone2D = _bones["pelvis"]
    var position_track := animation.add_track(Animation.TYPE_VALUE)
    animation.track_set_path(position_track, NodePath(String(get_path_to(pelvis)) + ":position"))
    animation.value_track_set_update_mode(position_track, Animation.UPDATE_CONTINUOUS)
    for frame: Dictionary in frames:
        animation.track_insert_key(position_track, float(frame["t"]), _pelvis - _ground + _vec(frame["p"]))
    library.add_animation(id, animation)

func _install_animations() -> void:
    var library := AnimationLibrary.new()
    for id: StringName in POSES:
        var clip: Dictionary = _clips[String(id)]
        _clip(library, id, clip["frames"], bool(clip["loops"]))
    player.add_animation_library(&"", library)

func play_pose(id: StringName) -> void:
    if not POSES.has(id):
        return
    _set_profile_mode(bool(_clips[String(id)]["profile"]))
    player.stop()
    player.play(id)
    sample_pose(0.0)

func sample_pose(time: float) -> void:
    player.seek(time, true)
    sync_ground()

func set_facing_left(value: bool) -> void:
    _skeleton.scale = Vector2(-1.0 if value else 1.0, 1.0)
    sync_ground()

func set_show_joints(value: bool) -> void:
    _debug_overlay.visible = value
    _debug_overlay.queue_redraw()

func get_joint_count() -> int:
    return _bones.size()

func get_attachment_count() -> int:
    return _markers.size()

func _process(_delta: float) -> void:
    if player != null:
        sync_ground()
    if _debug_overlay != null and _debug_overlay.visible:
        _debug_overlay.queue_redraw()

func _draw_joints() -> void:
    for id: String in _bones:
        var bone: Bone2D = _bones[id]
        var point := _debug_overlay.to_local(bone.global_position)
        var parent_bone := bone.get_parent() as Bone2D
        if parent_bone != null:
            _debug_overlay.draw_line(_debug_overlay.to_local(parent_bone.global_position), point, Color("bd83ff"), 1.4, true)
        _debug_overlay.draw_circle(point, 3.0, Color("e9d6ff"))
    for marker: Marker2D in _markers.values():
        var point := _debug_overlay.to_local(marker.global_position)
        _debug_overlay.draw_circle(point, 4.0, Color("ffbc72"), false, 1.3, true)
