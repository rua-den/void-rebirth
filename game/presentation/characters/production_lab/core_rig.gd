extends Node2D
## Visual-only cutout prototype. No gameplay state, hitboxes, timers or save access.

const ASSET_ROOT := "res://assets/characters/production_core/"
const PREVIEW_ATLAS: Texture2D = preload("res://assets/characters/production_core/core_atlas.webp")
const GROUND := Vector2(105, 337)
const PELVIS := Vector2(105, 216)
const POSES: Array[StringName] = [&"idle", &"run", &"attack", &"dash", &"hit", &"death"]

var player: AnimationPlayer
var _skeleton: Skeleton2D
var _bones: Dictionary = {}
var _source_joints: Dictionary = {}
var _markers: Array[Marker2D] = []
var _parts: Dictionary = {}
var _atlas: Texture2D
var _atlas_scale := 1.0
var _debug_overlay: Node2D

func _ready() -> void:
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASSET_ROOT + "core_layout.json"))
    assert(parsed is Dictionary, "Missing or invalid core_layout.json")
    _parts = parsed["parts"]
    _atlas = PREVIEW_ATLAS
    # Optional exact-resolution RGBA override for local owner evaluation.
    if FileAccess.file_exists(ASSET_ROOT + "core_atlas.png"):
        var override := load(ASSET_ROOT + "core_atlas.png") as Texture2D
        if override != null and override.get_size() == Vector2(256, 340):
            _atlas = override
    _atlas_scale = float(_atlas.get_width()) / 256.0
    _skeleton = Skeleton2D.new()
    _skeleton.name = "Skeleton"
    add_child(_skeleton)
    _source_joints["pelvis"] = PELVIS
    _new_bone("pelvis", _skeleton, PELVIS - GROUND)
    _part("body", "pelvis", 4)
    _part("head", "body", 6)
    for side: String in ["l", "r"]:
        _part("upper_arm_" + side, "body", 2)
        _part("forearm_" + side, "upper_arm_" + side, 3)
        _part("hand_" + side, "forearm_" + side, 5)
        _part("upper_leg_" + side, "pelvis", 1)
        _part("shin_" + side, "upper_leg_" + side, 2)
        _part("foot_" + side, "shin_" + side, 3)
    _set_bone_gizmos()
    _marker("head_slot", "head", Vector2(0, -100))
    _marker("shoulder_l", "upper_arm_l", Vector2.ZERO)
    _marker("shoulder_r", "upper_arm_r", Vector2.ZERO)
    _marker("main_hand", "hand_r", Vector2(9, 26))
    _marker("off_hand", "hand_l", Vector2(-9, 26))
    _marker("back_slot", "body", Vector2(0, -70))
    _marker("vfx_body", "body", Vector2(0, -53))
    _marker("vfx_feet", "pelvis", GROUND - PELVIS)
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

func _vec(a: Array) -> Vector2:
    return Vector2(float(a[0]), float(a[1]))

func _part(id: String, parent_id: String, layer: int) -> void:
    var part: Dictionary = _parts[id]
    var joint := _vec(part["joint"])
    var parent_joint: Vector2 = _source_joints[parent_id]
    var parent_bone: Bone2D = _bones[parent_id]
    var bone := _new_bone(id, parent_bone, joint - parent_joint)
    _source_joints[id] = joint
    var rect: Array = part["rect"]
    var region := Rect2(
        Vector2(float(rect[0]), float(rect[1])) * _atlas_scale,
        Vector2(float(rect[2]), float(rect[3])) * _atlas_scale
    )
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
    var bone: Bone2D = _bones[parent_id]
    bone.add_child(marker)
    _markers.append(marker)

func _key(t: float, offset: Vector2 = Vector2.ZERO, rotations: Dictionary = {}) -> Dictionary:
    return {"t": t, "p": offset, "r": rotations}

func _clip(library: AnimationLibrary, id: StringName, frames: Array, loops: bool = true) -> void:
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
        var offset: Vector2 = frame["p"]
        animation.track_insert_key(position_track, float(frame["t"]), PELVIS - GROUND + offset)
    library.add_animation(id, animation)

func _install_animations() -> void:
    var library := AnimationLibrary.new()
    # Every clip keys all rotations and pelvis translation so state changes reset cleanly.
    _clip(library, &"idle", [
        _key(0.0),
        _key(0.75, Vector2(0, -3), {"body": 1.5, "head": -1.5, "upper_arm_l": -2, "upper_arm_r": 2}),
        _key(1.5),
    ])
    _clip(library, &"run", [
        _key(0.0, Vector2(0, -4), {"body": 11, "head": -6, "upper_arm_l": -55, "forearm_l": -20, "upper_arm_r": 50, "forearm_r": 42, "upper_leg_l": 25, "shin_l": 30, "upper_leg_r": -50, "shin_r": 34}),
        _key(0.16, Vector2(0, -12), {"body": 14, "head": -8, "upper_arm_l": -10, "forearm_l": -36, "upper_arm_r": 5, "forearm_r": 36, "upper_leg_l": -9, "shin_l": 40, "upper_leg_r": 10, "shin_r": -25}),
        _key(0.32, Vector2(0, -4), {"body": 11, "head": -6, "upper_arm_l": 50, "forearm_l": -45, "upper_arm_r": -55, "forearm_r": 20, "upper_leg_l": -35, "shin_l": 32, "upper_leg_r": 30, "shin_r": -32}),
        _key(0.48, Vector2(0, -12), {"body": 14, "head": -8, "upper_arm_l": 5, "forearm_l": -36, "upper_arm_r": -10, "forearm_r": 36, "upper_leg_l": 10, "shin_l": 35, "upper_leg_r": -9, "shin_r": -25}),
        _key(0.64, Vector2(0, -4), {"body": 11, "head": -6, "upper_arm_l": -55, "forearm_l": -20, "upper_arm_r": 50, "forearm_r": 42, "upper_leg_l": 25, "shin_l": 30, "upper_leg_r": -50, "shin_r": 34}),
    ])
    _clip(library, &"attack", [
        _key(0.0),
        _key(0.22, Vector2(-7, 7), {"body": -15, "head": 9, "upper_arm_r": -120, "forearm_r": -48, "upper_arm_l": 18, "forearm_l": -30, "upper_leg_l": 9, "shin_l": -10, "upper_leg_r": -8, "shin_r": 10}),
        _key(0.34, Vector2(20, 1), {"body": 19, "head": -12, "upper_arm_r": -68, "forearm_r": 8, "hand_r": -4, "upper_arm_l": 35, "forearm_l": -15, "upper_leg_l": 18, "upper_leg_r": -14, "shin_r": 11}),
        _key(0.48, Vector2(13, 3), {"body": 11, "head": -7, "upper_arm_r": -55, "forearm_r": 18, "upper_arm_l": 20, "upper_leg_l": 12, "upper_leg_r": -10}),
        _key(0.82),
        _key(1.15),
    ])
    _clip(library, &"dash", [
        _key(0.0),
        _key(0.12, Vector2(-8, 9), {"body": 18, "head": -11, "upper_arm_l": 27, "upper_arm_r": 38, "upper_leg_l": 17, "shin_l": -18, "upper_leg_r": -22, "shin_r": 27}),
        _key(0.28, Vector2(32, -9), {"body": 34, "head": -23, "upper_arm_l": 48, "forearm_l": -12, "upper_arm_r": 66, "forearm_r": 15, "upper_leg_l": 37, "shin_l": 10, "upper_leg_r": -28, "shin_r": 35}),
        _key(0.45, Vector2(55, 0), {"body": 19, "head": -13, "upper_arm_l": 22, "upper_arm_r": 32, "upper_leg_l": 18, "upper_leg_r": -15}),
        _key(0.72, Vector2(55, 0)),
        _key(0.95),
    ])
    _clip(library, &"hit", [
        _key(0.0),
        _key(0.1, Vector2(-12, 2), {"body": -23, "head": -13, "upper_arm_l": 25, "upper_arm_r": -35, "forearm_l": -15, "forearm_r": 23, "upper_leg_l": 10, "upper_leg_r": -10}),
        _key(0.25, Vector2(-6, 4), {"body": -9, "head": 6, "upper_arm_l": 10, "upper_arm_r": -15}),
        _key(0.55),
        _key(0.9),
    ])
    _clip(library, &"death", [
        _key(0.0),
        _key(0.18, Vector2(-7, 5), {"body": -20, "head": -10, "upper_arm_l": 25, "upper_arm_r": -30}),
        _key(0.55, Vector2(-20, 74), {"pelvis": -65, "body": -8, "head": 12, "upper_arm_l": 25, "upper_arm_r": -20, "upper_leg_l": -10, "upper_leg_r": 10, "shin_l": 20, "shin_r": -20}),
        _key(0.82, Vector2(-24, 90), {"pelvis": -90, "head": 8, "upper_arm_l": 25, "upper_arm_r": -20, "upper_leg_l": -8, "upper_leg_r": 8, "shin_l": 10, "shin_r": -10}),
        _key(1.25, Vector2(-24, 90), {"pelvis": -90, "head": 8, "upper_arm_l": 25, "upper_arm_r": -20, "upper_leg_l": -8, "upper_leg_r": 8, "shin_l": 10, "shin_r": -10}),
    ], false)
    player.add_animation_library(&"", library)

func play_pose(id: StringName) -> void:
    if not POSES.has(id):
        return
    player.stop()
    player.play(id)
    player.seek(0.0, true)

func set_facing_left(value: bool) -> void:
    _skeleton.scale = Vector2(-1.0 if value else 1.0, 1.0)

func set_show_joints(value: bool) -> void:
    _debug_overlay.visible = value
    _debug_overlay.queue_redraw()

func get_joint_count() -> int:
    return _bones.size()

func get_attachment_count() -> int:
    return _markers.size()

func _process(_delta: float) -> void:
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
    for marker: Marker2D in _markers:
        var point := _debug_overlay.to_local(marker.global_position)
        _debug_overlay.draw_circle(point, 4.0, Color("ffbc72"), false, 1.3, true)
