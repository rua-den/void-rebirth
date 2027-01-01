extends GutTest
## V03/V01 scenario through the real ArenaView: snapshot-driven locomotion, resolved events,
## stale-event rejection, retry/generation boundaries and presentation-clock pause.

const LiveRig = preload("res://game/presentation/characters/live/live_player_rig.gd")
const LiveBody = preload("res://game/presentation/characters/live/live_equipment_rig.gd")
const Source = preload("res://game/presentation/characters/runtime/motion/locked_motion.gd")
const Support = preload("res://tests/unit/V01/rig_support.gd")


func _snapshot(generation: int, tick: int, at: Vector2, class_id: StringName = &"warrior") -> SimulationSnapshot:
	var snapshot := SimulationSnapshot.new()
	snapshot.generation = generation
	snapshot.tick = tick
	snapshot.running = true
	var player := CombatantSnapshot.new()
	player.team = Combatant.Team.PLAYER
	player.actor = ActorSnapshot.create(ActorRef.create(generation, 1), class_id, &"player", at, 20, 20, 150.0)
	snapshot.actors.append(player)
	return snapshot


func _rig(view: ArenaView) -> StickmanRig:
	return view.get_node("PlayerStickmanRig") as StickmanRig


func test_snapshots_drive_distance_based_running_and_events_drive_actions() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	var at: Vector2 = Vector2(-200, 40)
	view.render(_snapshot(1, 1, at))
	var rig: StickmanRig = _rig(view)
	assert_almost_eq(rig.display_scale, 2.0, 0.0001, "ArenaView keeps the documented rig scale")
	for tick: int in range(2, 62):
		at.x += 2.5
		view.render(_snapshot(1, tick, at))
		rig._process(Support.DT)
	assert_eq(rig.current_pose, PlayerRig.Pose.RUN)
	assert_almost_eq(rig.stride_length_world(), 2.0 * 0.2 * 520.0 * 0.64, 0.0001, "locked run stride in world units")
	assert_almost_eq(rig.stride_phase(), fposmod(150.0 / (2.0 * 0.2 * 520.0 * 0.64), 1.0), 0.001, "60 ticks of travel = distance / locked stride length")
	assert_eq(rig.position, at)

	assert_true(view.play_combat_action(ActorRef.create(1, 1)), "the resolved event of the live player animates the rig")
	assert_eq(rig.current_pose, PlayerRig.Pose.ATTACK)
	assert_false(view.play_combat_action(ActorRef.create(2, 1)), "an event of a previous generation is rejected")
	assert_false(view.play_combat_action(ActorRef.create(1, 99)), "an event of another actor is rejected")
	Support.frames(rig, RigPoseSolver.ATTACK_DURATION + 0.1)
	assert_ne(rig.current_pose, PlayerRig.Pose.ATTACK)

	assert_true(rig.play_hurt(ActorRef.create(1, 1)))
	assert_eq(rig.current_pose, PlayerRig.Pose.HURT)
	assert_true(rig.play_death(ActorRef.create(1, 1)))
	Support.frames(rig, 1.5)
	assert_eq(rig.current_pose, PlayerRig.Pose.DEATH)
	assert_eq(rig.position, at, "death never moves the actor")


func test_retry_generation_boundary_replaces_the_dead_rig_with_a_fresh_one() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	view.render(_snapshot(1, 5, Vector2(30, 30)))
	var first: StickmanRig = _rig(view)
	first.play_death(ActorRef.create(1, 1))
	Support.frames(first, 1.5)
	assert_true(first.is_dead())
	view.render(_snapshot(2, 1, Vector2(0, 0)))
	var fresh: StickmanRig = _rig(view)
	assert_false(fresh.is_dead(), "retry starts alive: no old pose or effect survives the boundary")
	assert_eq(fresh.actor_ref.generation, 2)
	assert_eq(fresh.current_pose, PlayerRig.Pose.IDLE)
	assert_false(fresh.play_death(ActorRef.create(1, 1)), "the previous run's death event is stale now")
	assert_false(fresh.is_dead())


func test_class_switch_rebuilds_with_the_same_rig_script() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	view.render(_snapshot(1, 1, Vector2.ZERO, &"warrior"))
	var script: Script = _rig(view).get_script()
	assert_eq(_rig(view).class_id, &"warrior")
	view.render(_snapshot(2, 1, Vector2.ZERO, &"mage"))
	assert_eq(_rig(view).class_id, &"mage")
	assert_eq(_rig(view).get_script(), script, "Warrior and Mage share the same rig script")
	assert_true(view.play_combat_action(ActorRef.create(2, 1)))
	assert_eq(_rig(view).current_pose, PlayerRig.Pose.CAST, "the mage casts instead of swinging")


func test_pause_through_the_view_freezes_motion_and_resume_continues() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	view.render(_snapshot(1, 1, Vector2(0, 0)))
	var rig: StickmanRig = _rig(view)
	view.play_combat_action(ActorRef.create(1, 1))
	Support.frames(rig, 0.1)
	var elapsed: float = rig.action_elapsed()
	view.set_presentation_clock(true, 2)
	Support.frames(rig, 1.0)
	assert_eq(rig.action_elapsed(), elapsed, "manual or minimize pause freezes combat motion")
	view.set_presentation_clock(false, 2)
	rig._process(0.05)
	assert_almost_eq(rig.action_elapsed(), elapsed + 0.1, 0.0001, "2x scales the presentation clock only")


func test_normal_entry_projects_committed_gear_and_holds_terminal_death_until_boundary() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	view.set_player_equipment({"weapon": {"template_id": "warden_edge"}})
	view.render(_snapshot(7, 4, Vector2(12, 18)))
	var rig: StickmanRig = _rig(view)
	assert_eq(rig.gear_entry(&"weapon").template_id, &"warden_edge")
	view.retain_terminal_presentation()
	var terminal := _snapshot(7, 5, Vector2(12, 18))
	terminal.running = false
	terminal.actors.clear()
	view.render(terminal)

	var death: Dictionary = {
		"type": SimEvent.ACTOR_DIED, "generation": 7, "attempt_id": 3,
		"character_id": "player_warrior", "event_id": 9, "tick": 5,
		"actor_id": 1, "actor_position": Vector2(120, 180),
	}
	view.apply_combat_events([death])
	assert_true(rig.is_dead(), "resolved player death reaches the live arena rig")
	assert_eq(rig.position, Vector2(120, 180), "terminal death uses resolved anchor rather than stale interpolated position")
	assert_true(is_instance_valid(_rig(view)), "terminal empty snapshot does not erase the death presentation")
	assert_true(_rig(view).is_dead())
	view.clear_presentation()
	assert_eq(view.get_node_or_null("PlayerStickmanRig"), null, "retry/leave boundary clears terminal rig")


## V0.9 regression: a newly observed actor must exist before the resolved
## event delivered immediately after render(snapshot, true), not next frame.
func test_interpolated_snapshot_binds_player_before_event() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	var ref := ActorRef.create(7, 1)
	view.render(_snapshot(7, 1, Vector2(25, 30), &"mage"), true)
	assert_true(view.play_combat_action(ref), "same-tick resolved cast reaches the freshly bound player")
	view.present_frame(0.5)
	var rig: StickmanRig = _rig(view)
	assert_eq(rig.actor_ref.generation, 7)
	assert_eq(rig.current_pose, PlayerRig.Pose.CAST)
	# The next generation must receive its own action immediately, too.
	view.render(_snapshot(8, 1, Vector2(5, 10)), true)
	assert_false(view.play_combat_action(ref), "old generation cannot animate a replacement")
	assert_true(view.play_combat_action(ActorRef.create(8, 1)))
	view.present_frame(0.5)
	assert_eq(_rig(view).actor_ref.generation, 8)
	assert_eq(_rig(view).current_pose, PlayerRig.Pose.ATTACK)


## Equal start/end positions do not mean zero path length. At 2x/4x the
## clock can emit several completed snapshots before one frame interpolation.
func test_batched_snapshots_preserve_gait_distance_across_reversal() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	view.render(_snapshot(1, 1, Vector2.ZERO))
	var rig: StickmanRig = _rig(view)
	var initial_phase: float = rig.stride_phase()
	view.render(_snapshot(1, 2, Vector2(2.5, 0)), true)
	view.render(_snapshot(1, 3, Vector2.ZERO), true)
	view.present_frame(0.5)
	var expected := fposmod(initial_phase + 5.0 / (rig.display_scale * 0.2 * 520.0 * 0.64), 1.0)
	assert_almost_eq(rig.stride_phase(), expected, 0.001, "both simulation segments contribute, not just net displacement")
	assert_almost_eq(rig.position.x, 1.25, 0.001, "display still blends the last two completed positions")
	var phase_after := rig.stride_phase()
	view.present_frame(0.75)
	assert_almost_eq(rig.stride_phase(), phase_after, 0.000001, "display-only interpolation does not advance gait a second time")


func test_stale_death_row_cannot_move_replacement_player() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	var at := Vector2(12, 18)
	view.render(_snapshot(8, 1, at))
	var rig: StickmanRig = _rig(view)
	var stale: Dictionary = {
		"type": SimEvent.ACTOR_DIED, "generation": 7, "attempt_id": 3,
		"character_id": "player_warrior", "event_id": 9, "tick": 5,
		"actor_id": 1, "actor_position": Vector2(120, 180),
	}
	view.apply_combat_events([stale])
	assert_false(rig.is_dead(), "stale event cannot kill a new generation")
	assert_eq(rig.position, at, "stale event must not move its visual anchor either")


## V0.9 live character adoption. Prove actual node/pose, not a preview
## screenshot or a hidden second rig with the old player still rendering.
func test_normal_arena_instantiates_one_locked_body_for_both_classes() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	for i: int in 2:
		var class_id: StringName = &"warrior" if i==0 else &"mage"
		view.render(_snapshot(i+1,1,Vector2(12,18),class_id))
		var rig := _rig(view) as LiveRig
		assert_not_null(rig, "normal ArenaView uses the locked adapter")
		if rig==null:
			return
		var body := rig.body_renderer()
		assert_not_null(body)
		assert_eq(rig.get_child_count(),1,"one renderer, no hidden legacy scene")
		assert_eq(body.get_bone_count(),15)
		assert_eq(body.get_mount_ids().size(),17)
		assert_eq(body.get_body_palette()["primary"],Color("17171c"))
		assert_eq(body.get_body_palette()["far_limb"],Color("29292f"))
		assert_eq(LiveBody.LIVE_RIM, Color("6b6078"), "live-only contrast tint")
		assert_almost_eq(LiveBody.LIVE_RIM_WIDTH, 3.3, 0.00001, "unchanged V0.9.7 diagnostic baseline rim")
		assert_almost_eq(LiveBody.READABLE_RIM_WIDTH, 5.5, 0.00001, "bounded live rim, not a fill width change")
		assert_almost_eq(body.body_stroke_width(21.0), 22.575, 0.00001, "shared seven and a half percent torso stroke")
		assert_almost_eq(body.body_stroke_width(16.0), 17.2, 0.00001, "shared shin stroke")
		for side: String in ["l","r"]:
			var tip := body.bare_tip(side)
			var draw_tip := body.bare_draw_tip(side)
			assert_almost_eq(draw_tip.x, tip.x, 0.00001)
			assert_almost_eq(draw_tip.y + body.body_stroke_width(16.0)*0.5, tip.y + 8.0, 0.00001, "same rounded bare-sole envelope")
		assert_true(rig.is_processing(), "actual arena rig remains animated")
		assert_eq(body.equipped_armor_tier(),0,"no baked armor")
		assert_eq(body.get_loadout(),"sword" if i==0 else "staff")
		var polygons: Array[Node] = body.find_children("*","Polygon2D",true,false)
		assert_gt(polygons.size(),10,"existing sword/staff and gear geometry")
		var default_aa: bool = not OS.get_cmdline_user_args().has(LiveBody.EQUIPMENT_AA_OPT_OUT)
		var vertices: Dictionary = {}
		var transforms: Dictionary = {}
		var colors: Dictionary = {}
		var visibility: Dictionary = {}
		for node: Node in polygons:
			var poly := node as Polygon2D
			assert_eq(poly.antialiased,default_aa)
			vertices[poly] = poly.polygon
			transforms[poly] = poly.transform
			colors[poly] = poly.color
			visibility[poly] = poly.visible
		for enabled: bool in [false,true,default_aa]:
			body.set_equipment_antialiasing(enabled)
			for node: Node in polygons:
				var poly := node as Polygon2D
				assert_eq(poly.antialiased,enabled)
				assert_eq(poly.polygon,vertices[poly])
				assert_eq(poly.transform,transforms[poly])
				assert_eq(poly.color,colors[poly])
				assert_eq(poly.visible,visibility[poly])
			assert_eq(body.find_children("*","Polygon2D",true,false).size(),polygons.size(),"AA adds no nodes")
		var default_ink: bool = not OS.get_cmdline_user_args().has(LiveBody.PLAYER_INK_OPT_OUT)
		assert_eq(body.player_ink_enabled(),default_ink)
		var ink_lines: Array[Line2D] = body.gear_ink_lines()
		assert_gt(ink_lines.size(),10,"live equipment outlines and armor bevels exist")
		var visible_edges: int = 0
		for line: Line2D in ink_lines:
			assert_true(line.get_parent() is Polygon2D,"ink inherits the original fill transform and visibility")
			assert_true(line.antialiased)
			assert_eq(line.visible,default_ink)
			if line.closed:
				assert_eq(line.default_color,VoidTokens.OUTLINE)
				assert_eq(line.points,(line.get_parent() as Polygon2D).polygon)
				assert_gte(line.width,LiveBody.GEAR_INK_MIN)
				assert_lte(line.width,LiveBody.GEAR_INK_MAX)
				if default_ink and line.is_visible_in_tree():
					visible_edges += 1
			else:
				assert_eq(line.points.size(),2)
				assert_almost_eq(line.width,LiveBody.GEAR_HIGHLIGHT_WIDTH,0.00001)
		if default_ink:
			assert_eq(visible_edges,2,"only active bare sword/staff outer edges are visible")
		for enabled: bool in [false,true,default_ink]:
			body.set_player_ink_enabled(enabled)
			assert_eq(body.player_ink_enabled(),enabled)
			assert_almost_eq(body.live_rim_width(),5.5 if enabled else 3.3,0.00001)
			for line: Line2D in ink_lines:
				assert_eq(line.visible,enabled)
			for node: Node in polygons:
				var poly := node as Polygon2D
				assert_eq(poly.polygon,vertices[poly])
				assert_eq(poly.transform,transforms[poly])
				assert_eq(poly.color,colors[poly])
				assert_eq(poly.visible,visibility[poly])
			assert_eq(body.gear_ink_lines().size(),ink_lines.size(),"toggling never allocates more ink")
		assert_eq(rig.rendered_motion_id(),"combat_idle" if i==0 else "mage_idle")
		assert_not_null(rig.anchor(&"WeaponAnchor"))
		assert_eq(rig.position,Vector2(12,18))


func _assert_locked_pose(actual: Dictionary,expected: Dictionary,label: String) -> void:
	assert_false(actual.is_empty(),label)
	for id: String in expected:
		if expected[id] is Vector2:
			var point: Vector2 = actual[id]
			assert_almost_eq(point.distance_to(expected[id]),0.0,0.03,label+" "+id)


func test_resolved_hit_drives_exact_locked_slash_and_cast_and_target_facing() -> void:
	var source := Source.new()
	assert_true(source.load_locked_library())
	var view: ArenaView = add_child_autofree(ArenaView.new())
	for i: int in 2:
		var class_id: StringName = &"warrior" if i==0 else &"mage"
		var clip := "slash_1" if i==0 else "cast"
		var moment := 0.225 if i==0 else 0.320
		var generation := i+1
		var at := Vector2(20,10)
		view.render(_snapshot(generation,1,at,class_id))
		var rig := _rig(view) as LiveRig
		assert_not_null(rig)
		if rig==null:
			return
		assert_false(view.play_combat_action(ActorRef.create(generation+1,1),Vector2(-200,10)),"stale event must not animate or turn")
		assert_true(view.play_combat_action(ActorRef.create(generation,1),Vector2(-200,10)))
		rig._process(moment)
		assert_eq(rig.rendered_motion_id(),clip)
		var expected := source.sample_pose(clip,moment)
		_assert_locked_pose(rig.rendered_pose(),expected,clip)
		var body := rig.body_renderer()
		_assert_locked_pose(body.get_pose_data(),expected,"actual renderer "+clip)
		var wrist: Vector2 = expected["r_wrist"]
		assert_almost_eq(body.get_slot("main_hand").distance_to(Vector2(-wrist.x,wrist.y)),0.0,0.04,"resolved left-facing real grip")
		assert_eq(rig.position,at,"presentation never moves authoritative actor")
		view.set_presentation_clock(true,4)
		var held := rig.rendered_pose()
		rig._process(0.25)
		_assert_locked_pose(rig.rendered_pose(),held,"paused actual pose")
		view.set_presentation_clock(false,1)


func test_locked_death_holds_pose_and_retry_restores_bare_live_body() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	view.render(_snapshot(3,1,Vector2(20,10),&"mage"))
	var rig := _rig(view) as LiveRig
	assert_not_null(rig)
	if rig==null:
		return
	assert_true(rig.play_death(ActorRef.create(3,1)))
	rig._process(1.0)
	assert_eq(rig.rendered_motion_id(),"death")
	assert_false(rig.body_renderer().is_armed(),"authored death has no held prop")
	var held := rig.rendered_pose()
	rig._process(1.0)
	_assert_locked_pose(rig.rendered_pose(),held,"terminal pose")
	assert_eq(rig.position,Vector2(20,10))
	view.render(_snapshot(4,1,Vector2(0,0),&"mage"))
	var fresh := _rig(view) as LiveRig
	assert_not_null(fresh)
	if fresh==null:
		return
	assert_false(fresh.is_dead())
	assert_eq(fresh.rendered_motion_id(),"mage_idle")
	assert_true(fresh.body_renderer().is_armed())
	assert_eq(fresh.body_renderer().equipped_armor_tier(),0)


# V09-LIVE-01: two resolved presentation cues must not mirror the active pose.
# Assert actual mirrored socket as well as facing, preserving the original queue/TTL policy.
func _assert_live_facing(rig: LiveRig, direction: float, label: String) -> void:
	assert_eq(rig.facing_direction(), direction, label)
	var wrist: Vector2 = rig.rendered_pose()["r_wrist"]
	assert_almost_eq(rig.body_renderer().get_slot("main_hand").distance_to(Vector2(direction * wrist.x, wrist.y)), 0.0, 0.04, label + " actual grip")


func test_queued_resolved_action_does_not_mirror_active_pose_or_bypass_pause() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	var source := Source.new()
	assert_true(source.load_locked_library())
	var generation := 0
	for class_id: StringName in [&"warrior", &"mage"]:
		for direction: float in [1.0, -1.0]:
			generation += 1
			var ref := ActorRef.create(generation, 1)
			view.render(_snapshot(generation, 1, Vector2.ZERO, class_id))
			var rig := _rig(view) as LiveRig
			var clip: String = "slash_1" if class_id == &"warrior" else "cast"
			var duration: float = source.duration(clip)
			assert_true(view.play_combat_action(ref, Vector2(direction * 100.0, 0)))
			rig._process(0.17)
			var early_pose := rig.rendered_pose()
			assert_true(view.play_combat_action(ref, Vector2(-direction * 100.0, 0)))
			assert_true(rig.has_pending_action())
			assert_almost_eq(rig.action_elapsed(), 0.17, 0.0001)
			_assert_locked_pose(rig.rendered_pose(), early_pose, "Milo's 0.17-second reproduction")
			_assert_live_facing(rig, direction, "early queued cue does not turn")
			rig._process(duration * 0.54 - 0.17)
			var elapsed := rig.action_elapsed()
			var held := rig.rendered_pose()
			assert_true(view.play_combat_action(ref, Vector2(-direction * 100.0, 0)))
			assert_true(rig.has_pending_action())
			assert_eq(rig.action_elapsed(), elapsed, "queued cue does not restart the active animation")
			_assert_locked_pose(rig.rendered_pose(), held, "queued cue preserves pose")
			_assert_live_facing(rig, direction, "queued action retains facing")
			view.render(_snapshot(generation, 2, Vector2(-direction * 2.5, 0), class_id))
			_assert_live_facing(rig, direction, "movement cannot turn active action")
			assert_false(view.play_combat_action(ActorRef.create(generation + 1, 1), Vector2(direction * 100.0, 0)))
			view.set_presentation_clock(true, 4)
			rig._process(1.0)
			assert_eq(rig.action_elapsed(), elapsed)
			assert_true(rig.has_pending_action())
			_assert_live_facing(rig, direction, "pause freezes facing and pending timer")
			view.set_presentation_clock(false, 1)
			# Warrior's remaining 0.2392 s fits the original 0.3 s queue TTL.
			# Mage's remaining 0.3312 s does not; expiry must not turn the pose.
			rig._process(duration - elapsed + 0.001)
			assert_false(rig.has_pending_action())
			if class_id == &"warrior":
				assert_eq(rig.current_pose, PlayerRig.Pose.ATTACK)
				_assert_live_facing(rig, -direction, "queued sword action starts in its own direction")
			else:
				assert_ne(rig.current_pose, PlayerRig.Pose.CAST)
				_assert_live_facing(rig, direction, "expired cast cue cannot turn the character")


func test_hurt_latches_facing_until_newest_pending_action_begins() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	var source := Source.new()
	assert_true(source.load_locked_library())
	var generation := 0
	for class_id: StringName in [&"warrior", &"mage"]:
		for direction: float in [1.0, -1.0]:
			generation += 1
			var ref := ActorRef.create(generation, 1)
			view.render(_snapshot(generation, 1, Vector2.ZERO, class_id))
			var rig := _rig(view) as LiveRig
			assert_true(view.play_combat_action(ref, Vector2(direction * 100.0, 0)))
			rig._process(0.17)
			assert_true(rig.play_hurt(ref))
			rig._process(source.duration("hit") - 0.05)
			var elapsed := rig.hurt_elapsed()
			assert_true(view.play_combat_action(ref, Vector2(direction * 100.0, 0)))
			assert_true(view.play_combat_action(ref, Vector2(-direction * 100.0, 0)))
			assert_true(rig.has_pending_action())
			assert_eq(rig.hurt_elapsed(), elapsed)
			_assert_live_facing(rig, direction, "pending cue does not mirror hurt")
			view.render(_snapshot(generation, 2, Vector2(-direction * 2.5, 0), class_id))
			_assert_live_facing(rig, direction, "movement does not mirror hurt")
			rig._process(0.06)
			assert_false(rig.has_pending_action())
			assert_eq(rig.current_pose, PlayerRig.Pose.CAST if class_id == &"mage" else PlayerRig.Pose.ATTACK)
			_assert_live_facing(rig, -direction, "newest queued direction applies at transition")
			# Death clears a new pending cue, including its direction.
			rig._process(0.05)
			assert_true(view.play_combat_action(ref, Vector2(direction * 100.0, 0)))
			assert_true(rig.has_pending_action())
			assert_true(rig.play_death(ref))
			assert_false(rig.has_pending_action())
			rig._process(1.0)
			_assert_live_facing(rig, -direction, "death holds facing and discards pending action")
			assert_false(view.play_combat_action(ref, Vector2(direction * 100.0, 0)))


func test_expired_pending_direction_is_not_reused_by_next_action() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	view.render(_snapshot(1, 1, Vector2.ZERO))
	var rig := _rig(view) as LiveRig
	var ref := ActorRef.create(1, 1)
	assert_true(view.play_combat_action(ref, Vector2(100, 0)))
	rig._process(0.05)
	assert_true(view.play_combat_action(ref, Vector2(-100, 0)))
	assert_true(rig.has_pending_action())
	rig._process(0.31)
	assert_false(rig.has_pending_action())
	_assert_live_facing(rig, 1.0, "expiry does not turn active pose")
	rig._process(0.18)
	assert_ne(rig.current_pose, PlayerRig.Pose.ATTACK)
	view.render(_snapshot(1, 2, Vector2(-2.5, 0)))
	_assert_live_facing(rig, -1.0, "locomotion may face again after the action")
	assert_true(view.play_combat_action(ref, Vector2(100, 0)))
	_assert_live_facing(rig, 1.0, "new cue uses its own direction")


func test_live_contact_retains_removed_enemy_and_releases_only_at_visible_key() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var view: ArenaView = add_child_autofree(ArenaView.new())
		var player_ref := ActorRef.create(1, 1)
		var enemy_ref := ActorRef.create(1, 2)
		var snap := _snapshot(1, 1, Vector2.ZERO, class_id)
		var enemy := CombatantSnapshot.new()
		enemy.team = Combatant.Team.ENEMY
		enemy.actor = ActorSnapshot.create(enemy_ref, &"grunt", &"enemy", Vector2(60, 0), 10, 10, 30.0)
		snap.actors.append(enemy)
		view.render(snap)
		var victim: EnemyView = view.enemy_layer().view_for(enemy_ref)
		assert_not_null(victim)
		view.render(_snapshot(1, 2, Vector2.ZERO, class_id))
		var rows: Array[Dictionary] = [
			{"type": SimEvent.ATTACK_HIT, "generation": 1, "attempt_id": 1, "character_id": "p", "event_id": 1, "tick": 2, "actor_id": 1, "target_id": 2, "actor_position": Vector2.ZERO, "target_position": Vector2(60, 0), "formula_damage": 10},
			{"type": SimEvent.ACTOR_DIED, "generation": 1, "attempt_id": 1, "character_id": "p", "event_id": 2, "tick": 2, "actor_id": 2, "actor_position": Vector2(60, 0)}
		]
		view.apply_live_combat_events(rows)
		var player := _rig(view) as LiveRig
		assert_eq(view.enemy_layer().live_count(), 0, "authoritative death is never delayed")
		assert_true(victim.death_waiting_for_contact())
		assert_eq(view.live_contact_count(), 1)
		assert_eq(view.fx_layer().live_count(), 0, "hit and death feedback wait for the visible contact")
		assert_true(player.actor_ref.equals(player_ref))
		assert_lt(player.action_elapsed(), player.live_contact_time())
		victim.advance(1.0)
		assert_false(victim.death_finished(), "held body cannot fade before strike")
		view.set_presentation_clock(true, 4)
		view.advance_live_contacts(1.0)
		player._process(1.0)
		assert_true(victim.death_waiting_for_contact(), "pause freezes the choreography")
		view.set_presentation_clock(false, 4)
		view.advance_live_contacts(0.8)
		assert_true(victim.death_waiting_for_contact(), "a hitch cannot expire an already-started strike before its contact frame")
		player._process(0.016)
		player._process(0.1)
		assert_true(player.live_contact_ready(), "slow frame clamps to the authored contact key")
		assert_almost_eq(player.action_elapsed(), player.live_contact_time(), 0.00001)
		view.advance_live_contacts(0.016)
		assert_false(victim.death_waiting_for_contact())
		assert_eq(view.live_contact_count(), 0)
		assert_eq(view.live_contact_fallbacks(), 0)
		assert_eq(view.fx_layer().count_kind(FxEffect.Kind.DEATH_BURST), 1)
		assert_eq(view.fx_layer().count_kind(FxEffect.Kind.CAST if class_id==&"mage" else FxEffect.Kind.SLASH), 1)
		view.clear_presentation()
		assert_eq(view.live_contact_count(), 0)


func test_live_contact_queue_is_bounded_and_terminal_death_clears_pending() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	view.render(_snapshot(2, 1, Vector2.ZERO, &"warrior"))
	for i: int in range(ArenaView.LIVE_CONTACT_QUEUE_CAP + 3):
		var hit: Array[Dictionary] = [{"type": SimEvent.ATTACK_HIT, "generation": 2, "attempt_id": 1, "character_id": "p", "event_id": i+1, "tick": i+1, "actor_id": 1, "target_id": 2+i, "actor_position": Vector2.ZERO, "target_position": Vector2(60, 0), "formula_damage": 10}]
		view.apply_live_combat_events(hit)
	assert_lte(view.live_contact_count(), ArenaView.LIVE_CONTACT_QUEUE_CAP)
	assert_gt(view.live_contact_fallbacks(), 0, "overflow is explicit, never unbounded")
	var terminal: Array[Dictionary] = [{"type": SimEvent.ACTOR_DIED, "generation": 2, "attempt_id": 1, "character_id": "p", "event_id": 99, "tick": 99, "actor_id": 1, "actor_position": Vector2.ZERO}]
	view.apply_live_combat_events(terminal)
	assert_true(_rig(view).is_dead())
	assert_eq(view.live_contact_count(), 0, "terminal death never waits for the visual queue")


func test_live_contact_protects_the_short_strike_from_same_frame_hurt() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	view.render(_snapshot(1, 1, Vector2.ZERO, &"warrior"))
	var rows: Array[Dictionary] = [
		{"type": SimEvent.ATTACK_HIT, "generation": 1, "attempt_id": 1, "character_id": "p", "event_id": 1, "tick": 1, "actor_id": 1, "target_id": 2, "actor_position": Vector2.ZERO, "target_position": Vector2(60, 0), "formula_damage": 10},
		{"type": SimEvent.ATTACK_HIT, "generation": 1, "attempt_id": 1, "character_id": "p", "event_id": 2, "tick": 1, "actor_id": 3, "target_id": 1, "actor_position": Vector2(-20, 0), "target_position": Vector2.ZERO, "formula_damage": 5}
	]
	view.apply_live_combat_events(rows)
	var player := _rig(view) as LiveRig
	assert_eq(player.current_pose, PlayerRig.Pose.ATTACK, "confirmed contact is not cancelled before its lead frame")
	player._process(0.016)
	player._process(0.12)
	assert_true(player.live_contact_ready())
	view.advance_live_contacts(0.016)
	assert_eq(view.live_contact_count(), 0)
	assert_eq(player.current_pose, PlayerRig.Pose.HURT, "deferred cosmetic flinch plays after contact")


## V101-D118: the hero bar is a fixed screen size above bodies, loot and enemy bars, and floor
## items are drawn under the ring, the warnings and every actor.
func test_hero_bar_is_readable_and_floor_items_lie_under_the_actors() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	var snapshot := _snapshot(1, 1, Vector2(40, 60))
	view.render(snapshot)
	var bar := view.get_node("PlayerHealthBar") as ArenaView.HeroBar
	var rig := _rig(view)
	assert_true(bar.visible)
	assert_eq(ArenaView.HeroBar.SIZE, Vector2(64, 7))
	assert_gt(bar.z_index, (view.enemy_layer().get_node("Bars") as Node2D).z_index)
	assert_gt(bar.z_index, view.fx_layer().z_index)
	assert_eq(bar.position.x, 40.0)
	assert_lt(bar.position.y, 60.0 - rig.visual_height() + 0.5)
	view.scale = Vector2.ONE * 0.5
	assert_eq(bar.scale * view.scale, Vector2.ONE, "the camera never shrinks the bar")
	snapshot.actors[0].actor = ActorSnapshot.create(ActorRef.create(1, 1), &"warrior", &"player",
		Vector2(40, 60), 5, 20, 150.0)
	snapshot.tick = 2
	view.render(snapshot)
	assert_almost_eq(bar.fraction, 0.25, 0.001)
	var top := 60.0 - view.fx_layer().player_bar_top
	assert_lt(top, bar.position.y - ArenaView.HeroBar.SIZE.y, "the clearance covers the whole bar")
	view.fx_layer().apply_events([{"type": SimEvent.ATTACK_HIT, "generation": 1, "attempt_id": 1,
		"character_id": "player", "event_id": 7, "tick": 2, "actor_id": 2, "target_id": 1, "formula_damage": 9,
		"actor_position": Vector2(90, 60), "target_position": Vector2(40, 60)}] as Array[Dictionary])
	var numbers: Array = view.fx_layer().live_effects().filter(func(row: Dictionary) -> bool: return row["text"] == "9")
	assert_eq(numbers.size(), 1)
	if numbers.size() == 1:
		assert_lt((numbers[0]["pos"] as Vector2).y, top, "a number on the hero starts above its bar")
	var items: Node2D = view.ground_item_slot()
	assert_true(items.show_behind_parent)
	for over: Node in [view.get_node("PlayerGroundRing"), view.telegraph_layer(), view.enemy_layer(), rig]:
		assert_lt(items.get_index(), over.get_index(), "drawn under " + String(over.name))
	view.clear_presentation()
	assert_false(bar.visible)


## A boss facing left is drawn mirrored, so its reach to the left is the measured reach to the right.
func test_hero_bar_avoids_the_mirrored_body_of_a_boss_facing_left() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	var boss_ref := ActorRef.create(1, 2)
	var frame := func(tick: int, hero_at: Vector2) -> void:
		var snapshot := _snapshot(1, tick, hero_at)
		var boss := CombatantSnapshot.new()
		boss.team = Combatant.Team.ENEMY
		boss.actor = ActorSnapshot.create(boss_ref, &"hollow_warden", &"", Vector2.ZERO, 200, 500, 30.0)
		snapshot.actors.append(boss)
		view.render(snapshot)
	frame.call(1, Vector2(0, 600))
	var bar := view.get_node("PlayerHealthBar") as ArenaView.HeroBar
	var boss_view: EnemyView = view.enemy_layer().view_for(boss_ref)
	boss_view.facing = 1.0
	var right: Rect2 = boss_view.body_rect()
	var half_bar := ArenaView.HeroBar.SIZE.x * 0.5 + 3.0
	assert_gt(right.end.x + right.position.x, half_bar, "the second form reaches further to one side")
	var height := maxf(140.0, _rig(view).visual_height())
	# Beyond the unmirrored left edge, inside the mirrored one.
	var at := Vector2(-right.end.x, right.end.y - 2.0 + ArenaView.HeroBar.SIZE.y + 7.0 + height)
	frame.call(2, at)
	assert_lt(bar.position.y, at.y, "facing right: nothing to the left, overhead")
	boss_view.facing = -1.0
	frame.call(3, at)
	assert_almost_eq(boss_view.body_rect().position.x, -right.end.x, 0.001)
	assert_almost_eq(boss_view.body_rect().end.x, -right.position.x, 0.001)
	assert_gt(bar.position.y, at.y, "facing left: the mirrored body is there, under the feet")


## The overhead bar moves under the feet only while it would lie across a boss body, and does not
## flicker back until it clears the body by a margin.
func test_hero_bar_drops_under_the_feet_while_it_would_cross_a_boss_body() -> void:
	var view: ArenaView = add_child_autofree(ArenaView.new())
	var boss_ref := ActorRef.create(1, 2)
	var frame := func(tick: int, hero_at: Vector2) -> void:
		var snapshot := _snapshot(1, tick, hero_at)
		var boss := CombatantSnapshot.new()
		boss.team = Combatant.Team.ENEMY
		boss.actor = ActorSnapshot.create(boss_ref, &"quarry_colossus", &"", Vector2.ZERO, 500, 500, 30.0)
		snapshot.actors.append(boss)
		view.render(snapshot)
	frame.call(1, Vector2(0, 600))
	var bar := view.get_node("PlayerHealthBar") as ArenaView.HeroBar
	var height := maxf(140.0, _rig(view).visual_height())
	assert_lt(bar.position.y, 600.0 - height + 0.5, "clear of the boss: overhead, as before")
	var body: Rect2 = view.enemy_layer().view_for(boss_ref).body_rect()
	assert_gt(body.size.y, 40.0, "a boss has a measured body")
	# The hero position that puts the overhead bar's top edge `past` units below the body.
	var hero_for := func(past: float) -> Vector2:
		return Vector2(0.0, body.end.y + past + ArenaView.HeroBar.SIZE.y + 3.0 + 4.0 + height)
	var tick := 2
	for step: Array in [[-2.0, true, "crossing the body"], [6.0, true, "just clear: stays below"],
			[14.0, false, "clear by the margin: overhead again"], [6.0, false, "just clear: stays overhead"]]:
		var at: Vector2 = hero_for.call(step[0])
		frame.call(tick, at)
		tick += 1
		assert_eq(bar.position.y > at.y, step[1], step[2])
		assert_eq(bar.position.x, at.x)
	var under: Vector2 = hero_for.call(-2.0)
	frame.call(tick, under)
	var top := bar.position.y - (ArenaView.HeroBar.SIZE.y + 3.0)
	assert_gt(top, under.y + 15.0, "under the ground ring, not across the feet")
	assert_eq(ArenaView.HeroBar.SIZE, Vector2(64, 7))
	view.render(_snapshot(1, tick + 1, under))
	assert_lt(bar.position.y, under.y - height + 0.5, "no boss: overhead")
