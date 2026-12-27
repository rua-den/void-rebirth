extends GutTest
## V101 W4-05 (V101-D76): a class active cast with Gloves animates and never draws a sword arc.

const Support = preload("res://tests/scenarios/V101_LOOP_BRAWLER_VIEW/support.gd")
const WarriorSupport = preload("res://tests/scenarios/V101_LOOP_WARRIOR_VIEW/support.gd")
const LiveRig = preload("res://game/presentation/characters/live/live_player_rig.gd")
const ActiveSkillArt = preload("res://game/presentation/fx/active_skill_art.gd")
const GlovesTrack = preload("res://game/presentation/characters/live/gloves_motion_track.gd")
const RigMotion = preload("res://game/presentation/characters/runtime/motion/motion_library.gd")
## The same cue set the strikes of one action produce, sampled after every tick.
const STRIKES: Array[StringName] = [Support.TWO, Support.THREE, Support.TWELVE]

var world: Support


func after_each() -> void:
	if world != null:
		world.close()
	world = null


func _open(id: StringName, positions: Array[Vector2] = [Vector2(24, 0)], attack_speed := 10000,
		foe_hp := Support.FOE_HP) -> void:
	after_each()
	world = Support.new(self)
	autofree(world.arena)
	world.open([id], positions, attack_speed, foe_hp)


func _fx() -> FxLayer:
	return world.arena.fx_layer()


func _contact_reach() -> float:
	var pose := RigMotion.solve_controls(GlovesTrack.punch(GlovesTrack.CONTACT_S))
	return (pose["r_wrist"] as Vector2).x - (pose["hip"] as Vector2).x


func _cuff_count() -> int:
	var n := 0
	for effect: Dictionary in _fx().live_effects():
		if effect.get("raster_cue", &"") == &"gloves_contact":
			n += 1
	return n


## Runs the accepted cast to its end and records what was shown on every tick.
func _run(start: Dictionary) -> Dictionary:
	var out := {"hit_ticks": [], "contact_ticks": [], "punches": 0, "slashes": 0, "peak": 0,
		"victims": {}, "cuffed": {}, "cuffs": 0}
	var extended := false
	while world.resolved_tick() < int(start["end_tick"]) - 1:
		var hit := false
		for row: Dictionary in world.step():
			if row["type"] == SimEvent.ATTACK_HIT:
				hit = true
				out.victims[row["target_id"]] = true
		var tick := world.resolved_tick()
		if hit:
			out.hit_ticks.append(tick)
			out.cuffed[tick] = _cuff_count()
		if world.rig.gloves_contact_now():
			out.contact_ticks.append(tick)
			assert_almost_eq(world.reach(), _contact_reach(), 0.001, "contact key at tick %d" % tick)
		var now := world.reach() > _contact_reach() - 1.0
		if now and not extended:
			out.punches += 1
		extended = now
		out.slashes = maxi(out.slashes, _fx().count_kind(FxEffect.Kind.SLASH))
		out.peak = maxi(out.peak, _fx().live_count())
		out.cuffs = maxi(out.cuffs, _cuff_count())
	return out


func test_one_cast_cue_per_accepted_start() -> void:
	for id: StringName in STRIKES + [Support.SELF_CAST]:
		_open(id)
		var start := world.cast(id)
		assert_false(start.is_empty(), "%s accepted" % id)
		assert_eq(_fx().count_kind(FxEffect.Kind.SKILL_CAST), 1, String(id))
		world.arena.apply_typed_combat_events([start] as Array[Dictionary])
		assert_eq(_fx().count_kind(FxEffect.Kind.SKILL_CAST), 1, "%s replay" % id)
		assert_eq(world.rig.rendered_motion_id(), "gloves_class", String(id))


func test_every_landed_impact_is_a_punch_contact_and_never_a_sword_arc() -> void:
	for id: StringName in STRIKES:
		_open(id)
		var seen := _run(world.cast(id))
		var impacts: int = Support.SHAPES[id][0].size()
		assert_eq(seen.hit_ticks.size(), impacts, "%s landed" % id)
		assert_eq(seen.contact_ticks, seen.hit_ticks, "%s contacts" % id)
		assert_eq(seen.punches, impacts, "%s: the arm draws back between strikes" % id)
		assert_eq(seen.slashes, 0, String(id))
		for tick: int in seen.hit_ticks:
			assert_gt(seen.cuffed[tick], 0, "%s punch effect at tick %d" % [id, tick])
		for i: int in 3:
			world.step()
		assert_eq(world.rig.rendered_motion_id(), "combat_idle", "%s settles" % id)


func test_four_targets_each_get_a_punch_effect_and_no_arc() -> void:
	_open(Support.THREE, [Vector2(24, 0), Vector2(30, 6), Vector2(30, -6), Vector2(40, 0)])
	var seen := _run(world.cast(Support.THREE))
	assert_eq(seen.victims.size(), 4)
	assert_eq(seen.hit_ticks.size(), 3)
	assert_eq(seen.slashes, 0)
	assert_gte(seen.cuffed[seen.hit_ticks[0]], 4)


func test_a_later_impact_on_another_victim_still_punches() -> void:
	_open(Support.TWELVE, [Vector2(24, 0), Vector2(30, 0)])
	var start := world.cast(Support.TWELVE)
	var removed := false
	var contacts := 0
	var victims := {}
	while world.resolved_tick() < int(start["end_tick"]) - 1:
		for row: Dictionary in world.step():
			if row["type"] == SimEvent.ATTACK_HIT:
				victims[row["target_id"]] = true
		contacts += 1 if world.rig.gloves_contact_now() else 0
		if not removed and contacts == 3:
			removed = world.host.remove_actor(world.foes[0])
	assert_true(removed)
	assert_eq(victims.size(), 2, "the original, then another")
	assert_eq(contacts, 12)


func test_a_cast_that_hits_nothing_recovers_from_the_release_tick() -> void:
	for id: StringName in STRIKES:
		_open(id)
		var start := world.cast(id)
		assert_true(world.host.remove_actor(world.foes[0]))
		var release := int(start["release_tick"])
		var at_release := {}
		var reaches: Array[float] = []
		while world.resolved_tick() < int(start["end_tick"]) - 1:
			world.step()
			assert_false(world.rig.gloves_contact_now())
			if world.resolved_tick() == release:
				at_release = world.rig.rendered_pose()
			elif world.resolved_tick() > release:
				reaches.append((world.rig.rendered_pose()["neck"] as Vector2).x)
		assert_false(at_release.is_empty())
		assert_ne(world.rig.rendered_pose(), at_release, "%s does not freeze" % id)
		assert_gt(absf(reaches[-1] - (at_release["neck"] as Vector2).x), 1.0, "%s moved on" % id)
		world.step()
		world.step()
		assert_eq(world.rig.rendered_motion_id(), "combat_idle", String(id))
		assert_eq(_fx().count_kind(FxEffect.Kind.SLASH), 0)


func test_a_self_cast_is_one_punch_without_turning_or_victim_effects() -> void:
	_open(Support.SELF_CAST, [Vector2(-24, 0)])
	var start: Dictionary = world.cast(Support.SELF_CAST)
	assert_eq(start["target_id"], start["actor_id"])
	assert_eq(world.rig.facing_direction(), 1.0)
	# An anchor to the left must not turn the hero either.
	var other := Support.row_copy(start, {"action_instance_id": int(start["action_instance_id"]) + 1,
		"target_position": Vector2(-40, 0)})
	assert_true(world.rig.apply_typed_action_event(other))
	assert_eq(world.rig.facing_direction(), 1.0)
	_open(Support.SELF_CAST, [Vector2(-24, 0)])
	var seen := _run(world.cast(Support.SELF_CAST))
	assert_eq(seen.punches, 1)
	assert_eq(seen.contact_ticks, [])
	assert_eq(seen.peak, 1, "the cast cue only")
	assert_eq(world.rig.facing_direction(), 1.0)
	world.step()
	world.step()
	assert_eq(world.rig.rendered_motion_id(), "combat_idle")


func test_twelve_impacts_at_the_speed_cap_and_4x_stay_inside_the_pool() -> void:
	for reduced: bool in [false, true]:
		_open(Support.TWELVE, [Vector2(24, 0)], StatRegistry.MAX_SPEED_BPS)
		world.arena.set_presentation_clock(false, 4)
		world.arena.set_reduced_effects(reduced)
		var records := _fx().get_child_count()
		var capacity := _fx().effective_capacity()
		assert_eq(capacity, 24 if reduced else 48)
		var peak := 0
		var cuffs := 0
		for cast: int in 3:
			var start := world.cast(Support.TWELVE)
			assert_lt(int(start["end_tick"]) - int(start["start_tick"]), 84, "scaled by attack speed")
			var seen := _run(start)
			assert_eq(seen.contact_ticks.size(), 12)
			assert_eq(seen.punches, 12)
			assert_eq(seen.slashes, 0)
			peak = maxi(peak, seen.peak)
			cuffs = maxi(cuffs, seen.cuffs)
			for i: int in Support.action(Support.TWELVE).cooldown_ticks + 3:
				world.step()
		assert_lte(peak, capacity, "reduced=%s" % reduced)
		# No effect ages here, so twelve strikes must saturate the spark budget exactly.
		assert_eq(cuffs, 4 if reduced else 8, "reduced=%s" % reduced)
		assert_eq(_fx().pool_capacity(), FxLayer.POOL_SIZE)
		assert_eq(_fx().get_child_count(), records, "no node per impact")
		assert_eq(world.rig.rendered_motion_id(), "combat_idle")


## Runs TWELVE to just after its second landed impact.
func _mid_flurry() -> Dictionary:
	_open(Support.TWELVE)
	var start := world.cast(Support.TWELVE)
	var contacts := 0
	while contacts < 2 and world.resolved_tick() < 40:
		world.step()
		contacts += 1 if world.rig.gloves_contact_now() else 0
	assert_eq(contacts, 2)
	return start


func test_a_cancel_recovers_and_leaves_no_stuck_pose() -> void:
	var start := _mid_flurry()
	var cancel := Support.row_copy(start, {"type": SimEvent.ACTION_CANCELLED, "tick": world.resolved_tick()})
	assert_true(world.rig.apply_typed_action_event(cancel))
	assert_eq(world.rig.rendered_motion_id(), "gloves_recovery")
	assert_false(world.rig.gloves_contact_now())
	# The host still runs the action; its later hits must not restart the flurry.
	while world.resolved_tick() < int(start["end_tick"]) + 1:
		world.step()
		assert_false(world.rig.gloves_contact_now())
	assert_eq(world.rig.rendered_motion_id(), "combat_idle")


func test_death_and_run_end_drop_the_flurry() -> void:
	var start := _mid_flurry()
	var died := Support.row_copy(start, {"type": SimEvent.ACTOR_DIED})
	world.arena.apply_typed_combat_events([died] as Array[Dictionary])
	for i: int in 20:
		world.step()
		assert_eq(world.rig.rendered_motion_id(), "death")
		assert_false(world.rig.gloves_contact_now())
	_mid_flurry()
	world.arena.clear_presentation()
	assert_eq(_fx().live_count(), 0)
	assert_eq(world.arena.player_actor_id(), -1)


func test_a_weapon_swap_drops_the_flurry() -> void:
	_mid_flurry()
	world.arena.set_typed_player_family(&"sword")
	world.arena.set_player_equipment({"weapon": {"template_id": String(Support.Looks.trial_template_id(&"sword")),
		"weapon_family": "sword", "slot_id": "weapon"}})
	assert_false(world.rig.gloves_contact_now())
	assert_eq(world.rig.resolved_action_pose_time(), -1.0)
	assert_eq(world.rig.rendered_motion_id(), "combat_idle")


func test_a_paused_flinch_is_held_and_the_cast_then_finishes() -> void:
	_open(Support.TWO)
	var start := world.cast(Support.TWO)
	assert_true(world.host.remove_actor(world.foes[0]))
	while world.resolved_tick() <= int(start["release_tick"]):
		world.step()
	assert_true(world.rig.play_hurt(world.hero))
	world.step()
	assert_eq(world.rig.rendered_motion_id(), "hit")
	world.arena.set_presentation_clock(true, 4)
	world.rig._process(1.0)
	assert_eq(world.rig.rendered_motion_id(), "hit", "a paused flinch does not run out")
	world.arena.set_presentation_clock(false, 4)
	world.rig._process(1.0)
	assert_eq(world.rig.rendered_motion_id(), "gloves_class", "it runs out once resumed")
	while world.resolved_tick() < int(start["end_tick"]) + 1:
		world.step()
	assert_eq(world.rig.rendered_motion_id(), "combat_idle")


func test_a_first_impact_that_hits_nothing_does_not_stop_a_later_one() -> void:
	_open(Support.THREE)
	var start := world.cast(Support.THREE)
	assert_true(world.host.remove_actor(world.foes[0]))
	while world.resolved_tick() < int(start["release_tick"]):
		world.step()
		assert_false(world.rig.gloves_contact_now())
	world.foes[0] = world._foe(Vector2(24, 0), Support.FOE_HP)
	var seen := _run(start)
	assert_eq(seen.hit_ticks, [14, 20].map(func(t: int) -> int: return int(start["start_tick"]) + t))
	assert_eq(seen.contact_ticks, seen.hit_ticks)
	assert_eq(seen.punches, 2)


## Every field of the late row is made current except the old cast's own sequence.
func test_a_late_hit_row_of_an_earlier_cast_is_rejected() -> void:
	_open(Support.TWO)
	var first := world.cast(Support.TWO)
	var old: Dictionary = {}
	while world.resolved_tick() < int(first["end_tick"]) - 1:
		for row: Dictionary in world.step():
			if row["type"] == SimEvent.ATTACK_HIT:
				old = row
	assert_false(old.is_empty())
	for i: int in 4:
		world.step()
	var second := world.cast(Support.TWO)
	assert_false(second.is_empty())
	world.step()
	assert_false(world.rig.apply_typed_action_event(old), "as delivered")
	var now := {"tick": world.resolved_tick(), "release_tick": world.resolved_tick(),
		"start_tick": second["start_tick"], "end_tick": second["end_tick"]}
	assert_false(world.rig.apply_typed_action_event(Support.row_copy(old, now)), "retimed")
	assert_false(world.rig.gloves_contact_now())
	now["action_instance_id"] = second["action_instance_id"]
	assert_true(world.rig.apply_typed_action_event(Support.row_copy(old, now)), "the control row is current")


func test_a_flinch_does_not_hide_a_landing_flurry_but_shows_after_it() -> void:
	_open(Support.TWELVE)
	var start := world.cast(Support.TWELVE)
	var contacts := 0
	while world.resolved_tick() < int(start["end_tick"]) - 1:
		world.step()
		if world.rig.gloves_contact_now():
			contacts += 1
		if contacts >= 1 and contacts < 12:
			world.rig.play_hurt(world.hero)
			assert_eq(world.rig.rendered_motion_id(), "gloves_class", "tick %d" % world.resolved_tick())
	assert_eq(contacts, 12)
	assert_eq(world.rig.rendered_motion_id(), "hit", "the flinch returns once strikes stop")


func test_the_rig_admits_by_category_not_by_id_and_refuses_other_rows() -> void:
	_open(Support.TWO)
	var start := world.cast(Support.TWO)
	var next := {"action_instance_id": int(start["action_instance_id"]) + 1, "action_def_id": &"some_later_skill"}
	assert_false(world.rig.apply_typed_action_event(Support.row_copy(start,
		next.merged({"action_category": ActionDef.NORMAL}))), "only a class active by category")
	assert_false(world.rig.apply_typed_action_event(Support.row_copy(start,
		next.merged({"origin_family_id": &"claws"}))), "only the Gloves origin")
	assert_true(world.rig.apply_typed_action_event(Support.row_copy(start, next)))


func test_gloves_and_dagger_hits_draw_no_sword_arc_whatever_the_delivery() -> void:
	var row := {"type": SimEvent.ATTACK_HIT, "typed": true, "generation": 1, "attempt_id": 1,
		"character_id": &"c", "tick": 5, "actor_id": 1, "target_id": 2, "applied_damage": 7,
		"actor_position": Vector2.ZERO, "target_position": Vector2(30, 0),
		"action_instance_id": 1, "action_def_id": &"some_later_skill", "impact_index": 0}
	var fx := FxLayer.new()
	autofree(fx)
	fx.bind_player(1, &"base")
	var event := 0
	for delivery: StringName in [ActionDef.MELEE, ActionDef.INSTANT, ActionDef.PROJECTILE]:
		for family: StringName in [&"gloves", &"knuckle_dusters", &"dagger", &"sword"]:
			event += 1
			var before := fx.count_kind(FxEffect.Kind.SLASH)
			fx.apply_events([Support.row_copy(row, {"event_id": event, "origin_family_id": family,
				"delivery_kind": delivery})] as Array[Dictionary])
			assert_eq(fx.count_kind(FxEffect.Kind.SLASH) - before, 1 if family == &"sword" else 0,
				"%s %s" % [family, delivery])


func _cue() -> ActiveSkillArt.AreaCue:
	var cues := _fx().area_cues()
	assert_eq(cues.size(), 1)
	return cues[0]


## V101-D79: a following cue sits on the displayed hero and turns only when a hit lands.
func test_a_following_area_cue_moves_with_the_hero_and_turns_on_hits() -> void:
	for follows: bool in [true, false]:
		after_each()
		world = Support.new(self)
		autofree(world.arena)
		world.open([Support.TWELVE], [Vector2(24, 0), Vector2(-24, 0)], 10000, 1, follows)
		assert_false(world.cast(Support.TWELVE).is_empty())
		assert_eq(_cue().follows, follows)
		var start: Vector2 = _cue().shape["center"]
		var turned := -1
		for i: int in 14:
			for row: Dictionary in world.walk_step(Vector2(0, 200)):
				if row["type"] == SimEvent.ATTACK_HIT:
					assert_eq(row.has("area_facing"), follows)
			# The next frame presents the new tick.
			world.arena.present_frame(1.0)
			assert_eq(_cue().shape["center"], world.rig.position if follows else start,
				"follows %s tick %d" % [follows, world.resolved_tick()])
			if turned < 0 and (_cue().shape["facing"] as Vector2).x < 0.0:
				turned = world.resolved_tick()
		assert_gt(world.hero_position().distance_to(start), 20.0, "the hero walked")
		if follows:
			# The second strike is the first one aimed at the enemy behind.
			assert_eq(turned, int(_cue().start_tick) + 12)
		else:
			assert_eq(turned, -1)


## Pose of the running cast after each tick, relative to the hip, with the presentation clock
## advanced like a 60 Hz frame. `walking` ticks move the hero first.
func _poses(walking: int, ticks: int) -> Array:
	_open(Support.TWELVE)
	world.rig._process(1.0)
	assert_false(world.cast(Support.TWELVE).is_empty())
	var out: Array = []
	for i: int in ticks:
		if i < walking:
			world.walk_step(Vector2(0, 400))
		else:
			world.step()
		world.rig._process(1.0 / 60.0)
		var pose := world.rig.rendered_pose()
		var relative: Dictionary = {}
		for joint: String in ["r_wrist", "l_wrist", "head", "r_ankle", "l_ankle"]:
			relative[joint] = (pose[joint] as Vector2) - (pose["hip"] as Vector2)
		out.append(relative)
	return out


## The legs walk under the same punching upper body and return to the stance on a stop.
func test_walking_during_a_class_cast_moves_the_legs_only() -> void:
	var still := _poses(0, 70)
	var walked := _poses(30, 70)
	var stride: Array[float] = []
	for i: int in 70:
		for joint: String in ["r_wrist", "l_wrist", "head"]:
			assert_almost_eq(walked[i][joint] as Vector2, still[i][joint] as Vector2, Vector2(0.01, 0.01),
				"%s at tick %d" % [joint, i])
		if i >= 8 and i < 30:
			stride.append((walked[i]["r_ankle"] as Vector2).x - (walked[i]["l_ankle"] as Vector2).x)
	assert_gt(stride.max() - stride.min(), 15.0, "the feet pass each other: %s" % [stride])
	for i: int in range(55, 70):
		for joint: String in ["r_ankle", "l_ankle"]:
			assert_almost_eq(walked[i][joint] as Vector2, still[i][joint] as Vector2, Vector2(0.5, 0.5),
				"back in the stance, %s at tick %d" % [joint, i])


## V101-D79: the hero faces what it hits. One grunt that dies on impact 1 stands at `first`;
## a lasting one stands at `second`. Walking to `walk` starts on tick 7.
func _facing_run(first: Vector2, second: Vector2, walk := Vector2.INF, speed := 1,
		walk_from := 7, ticks := 90) -> Array[float]:
	after_each()
	world = Support.new(self)
	autofree(world.arena)
	world.open([Support.TWELVE], [first], 10000, 1, true)
	world.foes.append(world._foe(second, Support.FOE_HP))
	world.arena.set_presentation_clock(false, speed)
	var start := world.cast(Support.TWELVE)
	assert_false(start.is_empty())
	var out: Array[float] = []
	var tick := 0
	while tick < ticks:
		for i: int in speed:
			tick += 1
			if walk.is_finite() and tick >= walk_from and world.hero_position().distance_to(walk) > 0.5:
				world.walk_step(walk)
			else:
				world.step()
			out.append(world.rig.facing_direction())
			if world.rig.gloves_contact_now():
				_assert_glove_on_facing_side()
		world.rig._process(1.0 / 60.0)
	return out


func _assert_glove_on_facing_side() -> void:
	# On screen, so the body's own mirror is included.
	var side := world.rig.anchor(&"FrontHand").global_position.x - world.rig.anchor(&"HipAnchor").global_position.x
	assert_eq(signf(side), world.rig.facing_direction(), "the striking glove")


func _turns(facings: Array[float], from := 1.0) -> Array:
	var out: Array = []
	for i: int in facings.size():
		if facings[i] != from:
			from = facings[i]
			out.append([i + 1, from])
	return out


## Behind: the walk turns first, and every later hit is on the walking side.
func test_the_hero_faces_the_enemy_behind_and_never_walks_backwards() -> void:
	var facings := _facing_run(Vector2(24, 0), Vector2(-130, 0), Vector2(-100, 0))
	# Impact 1 lands on tick 6; the walk turns the rig once the guard ticks have passed.
	assert_eq(_turns(facings), [[6 + LiveRig.CLASS_CONTACT_GUARD_TICKS + 1, -1.0]])


func test_a_landed_hit_turns_a_standing_hero() -> void:
	var facings := _facing_run(Vector2(24, 0), Vector2(-24, 0))
	assert_eq(_turns(facings), [[12, -1.0]])
	# The next cast faces its own target again.
	for i: int in 40:
		world.step()
	world.foes[0] = world.foes[1]
	assert_false(world.cast(Support.TWELVE).is_empty())
	assert_eq(world.rig.facing_direction(), -1.0)


## Walking before the first hit faces the walk; the hit then turns the hero to the enemy.
func test_a_hit_outranks_the_walk() -> void:
	var facings := _facing_run(Vector2(24, 0), Vector2(1000, 0), Vector2(-100, 0), 1, 1, 20)
	assert_eq(_turns(facings), [[1, -1.0], [6, 1.0], [6 + LiveRig.CLASS_CONTACT_GUARD_TICKS + 1, -1.0]])


func test_an_enemy_ahead_never_turns_the_hero() -> void:
	assert_eq(_turns(_facing_run(Vector2(24, 0), Vector2(130, 0), Vector2(100, 0))), [])


func test_a_nearly_vertical_aim_keeps_the_side() -> void:
	assert_eq(_turns(_facing_run(Vector2(24, 0), Vector2(0, 24))), [])
	assert_eq(_turns(_facing_run(Vector2(-24, 0), Vector2(0, 24)), -1.0), [])


func test_facing_is_the_same_at_4x_and_holds_while_paused() -> void:
	var normal := _facing_run(Vector2(24, 0), Vector2(-130, 0), Vector2(-100, 0), 1, 7, 88)
	assert_eq(_facing_run(Vector2(24, 0), Vector2(-130, 0), Vector2(-100, 0), 4, 7, 88), normal)
	_facing_run(Vector2(24, 0), Vector2(-24, 0), Vector2.INF, 1, 7, 14)
	world.arena.set_presentation_clock(true, 1)
	for i: int in 60:
		world.rig._process(1.0 / 60.0)
	assert_eq(world.rig.facing_direction(), -1.0)
	world.arena.set_presentation_clock(false, 1)
	world.step()
	assert_eq(world.rig.facing_direction(), -1.0)


## Whirl is a circle: no aim on its hits, default or not, turns the rig or the cue.
func test_whirl_hits_turn_neither_the_rig_nor_the_cue() -> void:
	var whirl := WarriorSupport.new(self)
	autofree(whirl.arena)
	var ids: Array[StringName] = [&"warrior_whirl"]
	whirl.open(ids, [Vector2(-30, 0)])
	var rig := whirl.arena.get_node("PlayerStickmanRig") as LiveRig
	whirl.submit(&"warrior_whirl", whirl.foes[0])
	assert_false(whirl.step_until(SimEvent.ACTION_STARTED).is_empty())
	var cue: ActiveSkillArt.AreaCue = whirl.arena.fx_layer().area_cues()[0]
	assert_true(cue.follows)
	var facing: Vector2 = cue.shape["facing"]
	var hits := 0
	for i: int in 40:
		assert_eq(whirl.host.submit_move(MoveIntent.toward_point(100 + i, whirl.hero, Vector2(200, 0), 0.0)), &"")
		for row: Dictionary in whirl.step():
			if row["type"] == SimEvent.ATTACK_HIT:
				hits += 1
		assert_eq([rig.facing_direction(), cue.shape["facing"]], [-1.0, facing], "tick %d" % i)
	assert_gt(hits, 0)
	# The published default is (1, 0); any other aim on a circle is ignored as well.
	for aim: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN]:
		whirl.arena.fx_layer()._area_cues.pulse(cue.actor_id, cue.sequence, cue.impact_tick + 100, aim)
		assert_eq(cue.shape["facing"], facing, str(aim))
	whirl.close()
