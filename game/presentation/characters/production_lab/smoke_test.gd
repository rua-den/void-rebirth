extends SceneTree
## Engine regression: actual imported textures, actual keyed transforms and GUI input.
const CoreRig = preload("res://game/presentation/characters/production_lab/core_rig.gd")
const LabScene: PackedScene = preload("res://game/presentation/characters/production_lab/character_lab.tscn")
var _failures: Array[String] = []

func _initialize() -> void:
    call_deferred("_run")

func _expect(ok: bool, message: String) -> void:
    if not ok:
        _failures.append(message)
        push_error(message)

func _run() -> void:
    var rig := CoreRig.new()
    root.add_child(rig)
    await process_frame
    _expect(rig.get_joint_count() == 15 and rig.get_attachment_count() == 8, "Rig hierarchy")
    var sampled := 0
    var max_flight := 0.0
    var max_contact_slip := 0.0
    for pose: StringName in CoreRig.POSES:
        _expect(rig.player.has_animation(pose), "Missing animation " + String(pose))
        if not rig.player.has_animation(pose):
            continue
        var clip: Animation = rig.player.get_animation(pose)
        _expect(clip.get_track_count() == 16, "Track count " + String(pose))
        for track: int in clip.get_track_count():
            var target := String(clip.track_get_path(track)).get_slice(":", 0)
            _expect(rig.get_node_or_null(NodePath(target)) != null, "Missing track target " + target)
        rig.play_pose(pose)
        var expected_profile := pose in [&"run", &"attack", &"dash"]
        _expect(rig.is_profile_active() == expected_profile, "Facing artwork " + String(pose))
        for mirror: bool in [false, true]:
            rig.set_facing_left(mirror)
            # Sample all clips at 60 Hz, including the terminal death pose.
            for n: int in range(ceili(clip.length * 60.0) + 1):
                var t := minf(float(n) / 60.0, clip.length)
                rig.sample_pose(t)
                var bounds := rig.get_visual_bounds()
                _expect(rig.get_slot_position("vfx_feet").length() <= 0.01, "Ground marker moved")
                if pose != &"run":
                    _expect(absf(bounds.end.y) <= 0.15, "Ground projection %s %.3f" % [pose, t])
                else:
                    # Test against the authored contract, not only the rig's
                    # own support decision. Mirror changes X, not foot ID.
                    var run_t := fposmod(t, 0.72)
                    if 0.72 - run_t < 0.00001:
                        run_t = 0.0
                    if absf(run_t - 0.36) < 0.00001:
                        run_t = 0.36
                    var phase := fposmod(run_t, 0.36)
                    var side := "r" if run_t < 0.36 else "l"
                    _expect(bounds.end.y <= 0.15, "Run penetrates floor %.3f" % t)
                    if phase <= 0.220001:
                        _expect(rig.get_run_contact_side() == side, "Wrong support foot %.3f" % t)
                        _expect(absf(rig.get_visual_bounds(false, "foot_" + side).end.y) <= 0.15, "Declared foot not grounded %.3f" % t)
                        var signed_x := rig.get_bone_position("foot_" + side).x * (-1.0 if mirror else 1.0)
                        var expected_x := (53.5 if side == "r" else 23.5) - 350.0 * phase
                        var slip := absf(signed_x - expected_x)
                        max_contact_slip = maxf(max_contact_slip, slip)
                        _expect(slip <= 0.3, "Run virtual belt ankle drift %.3f: %.3f" % [t, slip])
                    else:
                        _expect(rig.get_run_contact_side().is_empty(), "Flight incorrectly grounded %.3f" % t)
                        max_flight = maxf(max_flight, -bounds.end.y)
                        if phase > 0.255 and phase < 0.32:
                            _expect(bounds.end.y < -2.0, "Missing visible flight %.3f" % t)
                sampled += 1
    _expect(max_flight >= 7.0 and max_flight <= 14.0, "Run flight envelope")
    print("RUN belt ankle drift %.4f logical px; flight peak %.4f" % [max_contact_slip, max_flight])
    rig.set_facing_left(false)
    rig.play_pose(&"attack")
    rig.sample_pose(0.22)
    var windup := rig.get_slot_position("main_hand")
    rig.sample_pose(0.34)
    var strike := rig.get_slot_position("main_hand")
    _expect(strike.x - windup.x > 75.0, "Main-hand strike does not travel forward")
    _expect(strike.x - rig.get_slot_position("off_hand").x > 30.0, "Off hand is not tucked")
    rig.set_facing_left(true)
    _expect(absf(rig.get_slot_position("main_hand").x + strike.x) < 0.1, "Mirror marker X")
    rig.set_facing_left(false)
    rig.play_pose(&"run")
    rig.sample_pose(0.0)
    _expect(rig.get_bone_position("foot_r").x - rig.get_bone_position("foot_l").x > 45.0, "Run contact A")
    rig.sample_pose(0.36)
    _expect(rig.get_bone_position("foot_l").x - rig.get_bone_position("foot_r").x > 25.0, "Run contact B")
    rig.play_pose(&"death")
    rig.player.advance(1.5)
    _expect(not rig.player.is_playing(), "Death must stop")
    rig.play_pose(&"idle")
    rig.player.advance(0.12)
    _expect(rig.player.current_animation_position > 0.0, "Playback must advance")
    rig.queue_free()
    await process_frame

    var lab := LabScene.instantiate()
    root.add_child(lab)
    await process_frame
    var hero: CoreRig = lab.get("_hero")
    var pause: CheckButton = lab.get("_pause")
    var ui: Control = lab.get("_ui")
    var run_button: Button
    for node: Node in ui.get_children():
        if node is Button and node.text == "Run":
            run_button = node
    _expect(run_button != null, "Run button not found")
    if run_button != null:
        run_button.grab_focus()
        await process_frame
        _expect(root.gui_get_focus_owner() == run_button, "Cannot establish focused-control precondition")
        _space()
        await process_frame
        _expect(pause.button_pressed and not hero.player.is_playing() and hero.player.assigned_animation == &"idle", "Focused Space activated Run instead of Pause")
        _space()
        await process_frame
        _expect(not pause.button_pressed and hero.player.is_playing(), "Focused Space did not resume")
        run_button.release_focus()
        _space()
        await process_frame
        _expect(pause.button_pressed and not hero.player.is_playing(), "Unfocused Space did not pause")
    lab.call("_set_zoom", 2.1)
    lab.call("_set_pose", &"death")
    hero.sample_pose(0.82)
    lab.call("_fit_closeup")
    var closeup := hero.get_visual_bounds()
    _expect(hero.position.y + closeup.end.y * hero.scale.y <= 850.5, "Death crosses stage floor")
    _expect(hero.position.y + closeup.position.y * hero.scale.y >= 250.0, "Close-up overlaps header")
    _expect(hero.position.x + closeup.position.x * hero.scale.x >= 100.0 and hero.position.x + closeup.end.x * hero.scale.x <= 1160.0, "Close-up exceeds stage sides")
    print("CORE LAB sampled %d poses; failures=%d" % [sampled, _failures.size()])
    if _failures.is_empty():
        print("CORE LAB SMOKE PASS: hierarchy, directional movement, ground, focus and stage fit")
    quit(0 if _failures.is_empty() else 1)

func _space() -> void:
    var pressed := InputEventKey.new()
    pressed.keycode = KEY_SPACE
    pressed.pressed = true
    root.push_input(pressed)
    var released := InputEventKey.new()
    released.keycode = KEY_SPACE
    released.pressed = false
    root.push_input(released)
