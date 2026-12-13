extends SceneTree
## Run after editor import: godot --headless --path . -s res://game/presentation/characters/production_lab/smoke_test.gd
const CoreRig = preload("res://game/presentation/characters/production_lab/core_rig.gd")

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var rig := CoreRig.new()
    root.add_child(rig)
    await process_frame
    if rig.get_joint_count() != 15 or rig.get_attachment_count() != 8 or rig.player == null:
        push_error("Unexpected rig hierarchy or missing AnimationPlayer")
        quit(1)
        return
    for pose: StringName in CoreRig.POSES:
        if not rig.player.has_animation(pose):
            push_error("Missing animation: " + String(pose))
            quit(1)
            return
        rig.play_pose(pose)
        var clip: Animation = rig.player.get_animation(pose)
        if clip.get_track_count() != 16:
            push_error("Unexpected keyed channel count: " + String(pose))
            quit(1)
            return
        for track: int in clip.get_track_count():
            var target_path := String(clip.track_get_path(track)).get_slice(":", 0)
            if rig.get_node_or_null(NodePath(target_path)) == null:
                push_error("Broken animation target: " + target_path)
                quit(1)
                return
        rig.player.seek(0.12, true)
    print("CORE LAB SMOKE PASS: 15 bones, 8 markers, 6 clips, 16 tracks each")
    quit(0)
