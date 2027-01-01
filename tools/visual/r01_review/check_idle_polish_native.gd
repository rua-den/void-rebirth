extends SceneTree
## Proof-only Linux native fixture. Modes: staged (actual form selection + exact
## idle clock), legal (seeded rewarded AreaRig + actual ArenaView; not a full
## new-character menu run). No combat state overrides or production writes.
const Rig := preload("res://tests/integration/V101_LOOP_AREA_RUNTIME/area_rig.gd")
const Support := preload("res://tests/unit/V04/enemy_test_support.gd")
const PERIOD := 2.4
const FPS := 30
const REPLAY_TICK_LIMIT := 8000
var dims := Vector2i(1920, 1080)
var out: String
var expected_count := 4
var failed := false
var checks := 0
var scale_at_camera := 0.664601743


func _initialize() -> void:
	call_deferred("_run")


func require(value: bool, message: String) -> bool:
	checks += 1
	if not value:
		failed = true
		push_error("R01_IDLE_NATIVE: " + message)
	return value


func xy(v: Vector2) -> Array:
	return [v.x, v.y]


func ref_row(ref: ActorRef) -> Array:
	return [ref.generation, ref.actor_id]


func write_json(name: String, value: Variant) -> void:
	var f := FileAccess.open(out.path_join(name), FileAccess.WRITE)
	if require(f != null, "write " + name):
		f.store_string(JSON.stringify(value, "", true, true) + "\n")


func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if require(image != null and image.get_size() == dims, "native content dimensions: " + name):
		require(image.save_png(out.path_join(name)) == OK, "save " + name)


func no_save_guard() -> bool:
	var name := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) and name.begins_with("void-rebirth-test-") and suffix.length() == 12 and suffix.is_valid_hex_number() and expected.is_absolute_path() and actual == expected and actual.get_file() == name
	return require(safe and (not DirAccess.dir_exists_absolute(Rig.DIRECTORY) or DirAccess.get_files_at(Rig.DIRECTORY).is_empty()), "fresh isolated save namespace")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	out = OS.get_environment("VOID_R01_NATIVE_OUT")
	expected_count = int(OS.get_environment("VOID_R01_IDLE_COUNT"))
	if OS.get_environment("VOID_R01_NATIVE_DIMS") == "1280x720":
		dims = Vector2i(1280, 720)
	scale_at_camera *= float(dims.x) / 1920.0
	if not require(not out.is_empty() and DirAccess.dir_exists_absolute(out), "pre-created output folder") or not require(DisplayServer.get_name() != "headless", "native renderer required") or not require(expected_count in [2, 4], "explicit base/candidate frame count"):
		quit(2)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = dims
	await process_frame
	await RenderingServer.frame_post_draw
	if not require(DisplayServer.window_get_size() == dims and root.get_texture().get_image().get_size() == dims, "physical window and framebuffer equal requested dimensions"):
		quit(2)
		return
	var adapter := RenderingServer.get_video_adapter_name()
	var method := str(RenderingServer.get_current_rendering_method())
	var driver := str(RenderingServer.get_current_rendering_driver_name())
	var vendor := RenderingServer.get_video_adapter_vendor()
	var api := RenderingServer.get_video_adapter_api_version()
	var version := Engine.get_version_info()
	if not require(method == "gl_compatibility" and driver.to_lower() == "opengl3", "actual GL Compatibility / OpenGL3 backend") or not require(adapter.to_lower().contains("llvmpipe") or adapter.to_lower().contains("softpipe"), "actual Mesa software adapter") or not require(str(version["hash"]).begins_with("6b1d9928d") and str(version["string"]) == "4.8-stable (official)" and int(version["major"]) == 4 and int(version["minor"]) == 8 and str(version["status"]) == "stable" and str(version["build"]) == "official", "locked Godot version"):
		quit(2)
		return
	var mode := OS.get_environment("VOID_R01_NATIVE_MODE")
	if mode == "stage":
		await stage_capture()
	elif mode in ["grunt-route", "colossus-route"]:
		if no_save_guard():
			await legal_route(mode == "colossus-route")
	else:
		require(false, "unknown proof mode")
	write_json("result.json", {"mode": mode, "checks": checks, "passed": not failed, "dims": [dims.x, dims.y], "camera_scale": scale_at_camera, "expected_idle_count": expected_count, "display": DisplayServer.get_name(), "renderer": adapter, "renderer_vendor": vendor, "render_method": method, "render_driver": driver, "renderer_api_version": api, "engine": version["string"], "engine_hash": version["hash"], "engine_major": version["major"], "engine_minor": version["minor"], "engine_status": version["status"], "engine_build": version["build"], "unproven": ["accelerated_native_clocks", "natural_guard_exposure_path", "native_corrupt_asset_fallback", "shipping_linux_PCK_export", "physical_hardware_qualification"]})
	if not failed: print("R01_IDLE_NATIVE PASS mode=", mode, " checks=", checks)
	quit(3 if failed else 0)


func stage_snapshot(heading: Vector2, hp: int, tick: int) -> SimulationSnapshot:
	var grunt := Support.actor(1, &"grunt", Vector2(float(dims.x) * 0.25, float(dims.y) * 0.72) / scale_at_camera)
	var quarry := Support.actor(2, &"quarry_colossus", Vector2(float(dims.x) * 0.73, float(dims.y) * 0.72) / scale_at_camera, hp)
	grunt.facing = heading
	quarry.facing = heading
	return Support.snapshot([grunt, quarry], tick)


func mounted(layer: EnemyLayer, id: int) -> EnemyView:
	var view := layer.view_for(ActorRef.create(Support.GEN, id))
	if require(view != null, "actual projected view"):
		view.set_process(false)
	return view


func art_of(view: EnemyView) -> AnimatedSprite2D:
	return view.get_node_or_null("R01Art") as AnimatedSprite2D


func sprite_row(view: EnemyView) -> Dictionary:
	var art := art_of(view)
	if not require(art != null, "mounted alternate art " + str(view.profile_id)):
		return {}
	var tex := art.sprite_frames.get_frame_texture(art.animation, art.frame) as AtlasTexture
	var prop := art.get_child(0) as Sprite2D if view.profile_id == &"grunt" else null
	var grip: Variant = xy(prop.position) if prop != null else null
	var row := {"id": str(view.profile_id), "actor": ref_row(view.actor_ref), "clock": view.clock_time(), "animation": str(art.animation), "frame": art.frame,
		"rect": [tex.region.position.x, tex.region.position.y, tex.region.size.x, tex.region.size.y], "position": xy(view.position), "scale": xy(art.scale),
		"offset": xy(art.offset), "grip": grip, "behind": prop.show_behind_parent if prop != null else null, "prop_scale": xy(prop.scale) if prop != null else null, "prop_rotation": prop.rotation_degrees if prop != null else null, "prop_offset": xy(prop.offset) if prop != null else null, "prop_texture": prop.texture.resource_path if prop != null else null}
	return row


func expect_idle(view: EnemyView, phase_frame: int, heading: Vector2) -> Dictionary:
	var row := sprite_row(view)
	if row.is_empty():
		return row
	var width: int = 256 if view.profile_id == &"grunt" else 512
	var mid: Vector2 = Vector2(0, 768) if width == 256 else Vector2(512, 1536)
	var frame: int = floori(float(phase_frame) / (18.0 if expected_count == 4 else 36.0))
	var offsets: Array = [Vector2.ZERO, mid, Vector2(width, 0), mid] if expected_count == 4 else [Vector2.ZERO, Vector2(width, 0)]
	var wanted: Vector2 = offsets[frame]
	# Rect2 components are floats. Array equality is exact and type-strict.
	var wanted_rect := [wanted.x, wanted.y, float(width), float(width)]
	require(row.animation == "idle" and row.frame == frame and row.rect == wanted_rect, "idle sampled exact rectangle at phase frame %d: actual=%s expected=%s" % [phase_frame, str(row.rect), str(wanted_rect)])
	require(row.scale == [heading.x, 1.0], "feet-origin mirror once")
	require(is_equal_approx(view.clip_length(&"idle"), PERIOD), "original authored period")
	if view.profile_id == &"grunt":
		var grips := [[12.834, -21.459], [17.5, -29.5], [19.947, -34.306], [17.5, -29.5]] if expected_count == 4 else [[12.834, -21.459], [19.947, -34.306]]
		var grip: Array = row.grip
		require(Vector2(grip[0], grip[1]).distance_to(Vector2(grips[frame][0], grips[frame][1])) < 0.0001 and row.behind, "cleaver sync and original layer")
		require(row.prop_offset == [-110.0, -166.0] and absf(row.prop_rotation) < 0.0001 and absf(row.prop_scale[0] - 0.1583333333) < 0.0001 and absf(row.prop_scale[1] - 0.1583333333) < 0.0001 and str(row.prop_texture).ends_with("/equipment/grunt-cleaver.png"), "original cleaver source, source grip, scale and orientation: offset=%s expected=[-110.0,-166.0], rotation=%s, scale=%s, texture=%s" % [str(row.prop_offset), str(row.prop_rotation), str(row.prop_scale), str(row.prop_texture)])
	return row


func stage_capture() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#252a35")
	bg.size = Vector2(dims)
	root.add_child(bg)
	var floor_line := ColorRect.new()
	floor_line.color = Color("#58596b")
	floor_line.position = Vector2(0, float(dims.y) * 0.72)
	floor_line.size = Vector2(dims.x, 1)
	root.add_child(floor_line)
	var label := Label.new()
	label.position = Vector2(20, 20)
	label.text = "R01 idle proof / staged actual EnemyLayer / fixed 30 samples/s"
	root.add_child(label)
	var trace: Array = []
	var performance: Array = []
	for heading: Vector2 in [Vector2.RIGHT, Vector2.LEFT]:
		var side := "right" if heading.x > 0 else "left"
		var layer := EnemyLayer.new()
		layer.scale = Vector2.ONE * scale_at_camera
		root.add_child(layer)
		layer.set_process(false)
		layer.use_two_forms()
		layer.set_stage_wave(10)
		layer.render(stage_snapshot(heading, 51, 1))
		var early := mounted(layer, 1)
		var boss := mounted(layer, 2)
		early.restore_current_facing(heading, 1)
		boss.restore_current_facing(heading, 1)
		require(art_of(early) == null and art_of(boss) == null, "wave 10 and boss 51% remain painted")
		await shot(side + "-painted.png")
		# New Grunt must spawn at wave 11; reconciling the same ID is NOT a new spawn.
		layer.set_stage_wave(11)
		var snapshot := stage_snapshot(heading, 50, 2)
		snapshot.actors[0].actor = ActorSnapshot.create(ActorRef.create(Support.GEN, 3), &"grunt", &"", snapshot.actors[0].actor.position, 50, 100, 0.0)
		layer.render(snapshot)
		var grunt := mounted(layer, 3)
		if not require(art_of(grunt) != null and art_of(boss) != null and boss.burst_playing(), "wave 11 and boss 50% take actual form"):
			layer.queue_free()
			return
		# Silent restore uses the supplied heading for non-guarded enemies too.
		grunt.restore_current_facing(heading, 2)
		boss.restore_current_facing(heading, 2)
		await shot(side + "-threshold.png")
		# Settle the boss's presentation-only transition, then align both actual
		# views to the start of the original clock cycle via advance(), not by
		# assigning a frame or mutating gameplay.
		for view: EnemyView in [grunt, boss]:
			view.advance(PERIOD * 2.0 - view.clock_time() + 0.001)
			require(not view.burst_playing(), "settled form")
		var base_positions := [grunt.position, boss.position]
		var base_offsets := [art_of(grunt).offset, art_of(boss).offset]
		for i: int in FPS * 2 + 12:
			if i > 0:
				for view: EnemyView in [grunt, boss]:
					view.advance(1.0 / FPS)
			var rows := [expect_idle(grunt, i, heading), expect_idle(boss, i, heading)]
			require(grunt.position == base_positions[0] and boss.position == base_positions[1] and art_of(grunt).offset == base_offsets[0] and art_of(boss).offset == base_offsets[1], "unchanged actor positions and feet pivots")
			trace.append({"side": side, "sample": i, "t": float(i) / FPS, "rows": rows})
			await shot("%s-idle-%03d.png" % [side, i])
		# Non-idle native witness: real presentation start and contact paths,
		# not forced SpriteFrames frame assignment.
		layer.apply_action_row({"type": SimEvent.ACTION_STARTED, "generation": Support.GEN, "actor_id": 3, "start_tick": 2, "release_tick": 8})
		grunt.advance(0.01)
		require(grunt.is_attacking() or art_of(grunt).animation == &"attack", "Grunt prepare")
		require(boss.play_windup(0.6), "Colossus real view windup")
		boss.advance(0.2)
		var wound := sprite_row(boss)
		var guard_before_death := boss.guard_visible()
		require(boss.is_guarded_kind() and guard_before_death, "existing guarded Colossus view retained")
		require(wound.animation == "windup" and wound.rect == [0.0, 1536.0, 512.0, 512.0], "existing windup cell unchanged: actual=%s expected=[0.0,1536.0,512.0,512.0]" % str(wound.rect))
		await shot(side + "-windup.png")
		layer.apply_events(Support.rows([Support.hit_row(3, 99)]))
		boss.release_windup()
		grunt.advance(0)
		boss.advance(0)
		var contact := [sprite_row(grunt), sprite_row(boss)]
		require(contact[0].animation == "attack" and contact[0].frame == 1 and contact[1].animation == "attack" and contact[1].frame == 1, "existing contact keys")
		await shot(side + "-contact.png")
		# Separate wall latency sample, no PNG reads/writes. Software CI and
		# frame scheduling included; this is not a physical GPU benchmark.
		for i: int in 10:
			grunt.advance(1.0 / FPS)
			boss.advance(1.0 / FPS)
			await process_frame
			await RenderingServer.frame_post_draw
		for i: int in 60:
			var start := Time.get_ticks_usec()
			grunt.advance(1.0 / FPS)
			boss.advance(1.0 / FPS)
			await process_frame
			await RenderingServer.frame_post_draw
			performance.append({"side": side, "sample": i, "wall_us": Time.get_ticks_usec() - start})
		# Staged actual view events; not natural route exposure/death proof.
		layer.apply_events(Support.rows([Support.hit_row(99, 3), Support.hit_row(99, 2)]))
		grunt.advance(0.05)
		boss.advance(0.05)
		var hurt := [sprite_row(grunt), sprite_row(boss)]
		require(hurt[0].animation == "hurt" and hurt[0].frame == 1 and hurt[1].animation == "hurt" and hurt[1].frame == 1, "existing hurt keys")
		await shot(side + "-hurt.png")
		layer.apply_events(Support.rows([Support.died_row(3), Support.died_row(2)]))
		grunt.advance(grunt.clip_length(&"death") * 0.55)
		boss.advance(boss.clip_length(&"death") * 0.55)
		var death := [sprite_row(grunt), sprite_row(boss)]
		require(death[0].animation == "death" and death[0].frame == 2 and death[1].animation == "death" and death[1].frame == 2, "existing death keys")
		require(not boss.guard_visible(), "guard disappears on death")
		await shot(side + "-death.png")
		trace.append({"side": side, "windup": wound, "contact": contact, "hurt": hurt, "death": death, "guard_before_death": guard_before_death, "guard_after_death": boss.guard_visible()})
		layer.queue_free()
		await process_frame
	write_json("stage-trace.json", trace)
	write_json("software-frame-latency.json", performance)


func snap_row(snap: SimulationSnapshot) -> Array:
	var actors: Array = []
	for entry: CombatantSnapshot in snap.actors:
		var a := entry.actor
		actors.append([ref_row(a.actor), str(a.definition_id), str(a.character_id), xy(a.position), a.hp, a.max_hp, a.move_speed_units_per_second, int(entry.team), entry.radius, entry.attack_range, entry.attack_interval_ticks, entry.cooldown_ticks, ref_row(entry.target), xy(entry.facing), str(entry.elite_affix), entry.summon_due_tick, entry.mark_until, entry.charge_until, entry.refund_tick, entry.blink_tick, xy(entry.blink_from), entry.travel_tick, xy(entry.travel_from)])
	return [snap.generation, snap.tick, snap.running, actors]


func event_row(e: SimEvent) -> Array:
	var area: Variant = null
	if e.area_shape != null:
		area = [e.area_warning_tick, e.area_impact_tick, e.area_shape.radius, e.area_shape.offsets.size()]
	return [e.attempt_id, str(e.character_id), e.event_id, e.tick, str(e.type), ref_row(e.actor), ref_row(e.other_actor), e.amount, e.applied_damage, e.killed, e.critical, xy(e.death_position), e.typed, e.action_sequence, e.impact_index, str(e.action_def_id), str(e.origin_family_id), str(e.action_category), str(e.delivery_kind), e.start_tick, e.release_tick, e.end_tick, e.planned_impact_ticks, str(e.miss_reason), e.mastery_secondary, e.rampage_extensions, e.frenzy_fork, e.projectile_continues, area]


func accepted_contact(result: StepResult, projected: Array[Dictionary], actor: ActorRef) -> Dictionary:
	for row: Dictionary in projected:
		var kind: StringName = row.get("type", &"")
		if kind not in [SimEvent.ATTACK_HIT, SimEvent.PROJECTILE_RELEASED] or row.get("burn_pulse", false):
			continue
		if row.get("generation", -1) != actor.generation or row.get("actor_id", -1) != actor.actor_id or row.get("tick", -1) != result.tick:
			continue
		for event: SimEvent in result.events:
			if event.actor != null and event.actor.equals(actor) and event.tick == result.tick and event.event_id == row.get("event_id", -1) and event.type == kind:
				return {"actor": ref_row(actor), "event_id": event.event_id, "kind": str(kind), "processed_tick": result.tick, "event_tick": event.tick}
	return {}


func legal_route(quarry: bool) -> void:
	var area: StringName = &"area_03" if quarry else &"area_01"
	var wave := 21 if quarry else 11
	var profile: StringName = &"quarry_colossus" if quarry else &"grunt"
	# Same legal seeded area rig as existing V101_LOOP_AREA_VIEW tests.
	# No state overrides, artificial HP changes, injected actor/damage or rewards.
	var rig := Rig.new(area, 29 if quarry else 10, {&"str": 50, &"vit": 50}, 11, wave)
	if not require(rig.errors.is_empty(), "valid rewarded area fixture " + str(rig.errors)):
		rig.dispose()
		return
	var arena := ArenaView.new()
	root.add_child(arena)
	arena.set_area(area)
	arena.scale = Vector2.ONE * scale_at_camera
	arena.position = Vector2(dims) / 2.0
	arena.set_process(false)
	arena.enemy_layer().set_process(false)
	arena.enemy_layer().use_two_forms()
	var projection := CombatVisualProjection.new()
	var trace := FileAccess.open(out.path_join("route-ticks.jsonl"), FileAccess.WRITE)
	var pictures := {}
	var contact_start := -1
	var contact_witness := {}
	var contact_samples: Array = []
	var boss_started_painted := false
	var seen_form := false
	var seen_contact := false
	var completed := false
	for i: int in REPLAY_TICK_LIMIT:
		var result := rig.session.step()
		var snap := rig.session.host().snapshot(true)
		if not require(result != null and result.ran and result.tick == i and snap.tick == i + 1, "authoritative step processed tick N, snapshot N+1"):
			break
		var pending_shots: Array[String] = []
		arena.enemy_layer().set_stage_wave(rig.director.run.wave)
		arena.render(snap, true)
		var rows := projection.prepare(result, false, snap)
		arena.apply_typed_combat_events(rows)
		arena.present_frame(1.0)
		for entry: CombatantSnapshot in snap.actors:
			if entry.team != Combatant.Team.ENEMY:
				continue
			var view := arena.enemy_layer().view_for(entry.actor.actor)
			if view == null:
				continue
			view.set_process(false)
			view.advance(CombatConstants.DT)
			if entry.actor.definition_id != profile:
				continue
			var sprite := art_of(view)
			if quarry and entry.actor.hp * 2 > entry.actor.max_hp:
				boss_started_painted = true
				require(sprite == null, "boss not transformed above 50%")
				if not pictures.has("painted"):
					pictures["painted"] = snap.tick
					pending_shots.append("route-painted.png")
			elif entry.actor.hp > 0 and (not quarry or entry.actor.hp * 2 <= entry.actor.max_hp):
				require(sprite != null and sprite.sprite_frames.get_frame_count(&"idle") == expected_count, "natural correct form")
				if sprite != null:
					seen_form = true
					if not pictures.has("motion"):
						pictures["motion"] = snap.tick
						pending_shots.append("route-motion.png")
					if sprite.animation == &"attack" and sprite.frame == 1:
						var witness := accepted_contact(result, rows, entry.actor.actor)
						if not witness.is_empty():
							seen_contact = true
							if not pictures.has("contact"):
								pictures["contact"] = snap.tick
								contact_start = snap.tick
								contact_witness = witness
								contact_witness["snapshot_tick"] = snap.tick
								contact_witness["profile"] = str(profile)
								pending_shots.append("route-contact.png")
		# Capture after all observed enemies advanced this exact tick. The
		# clip samples every second committed tick (=30 samples/s at 1x).
		for name: String in pending_shots:
			await shot(name)
		if contact_start >= 0 and snap.tick - contact_start < 60 and (snap.tick - contact_start) % 2 == 0:
			var target_views: Array = []
			for e: CombatantSnapshot in snap.actors:
				if e.actor.definition_id == profile:
					var target_view := arena.enemy_layer().view_for(e.actor.actor)
					if target_view != null and art_of(target_view) != null:
						target_views.append(sprite_row(target_view))
			contact_samples.append({"tick": snap.tick, "views": target_views})
			await shot("route-clip-%03d.png" % (contact_samples.size() - 1))
		trace.store_line(JSON.stringify([result.tick, snap_row(snap), result.events.map(event_row), rig.director.run.wave, int(rig.director.run.phase), result.ran], "", true, true))
		if i % 30 == 29:
			await process_frame
			await RenderingServer.frame_post_draw
		if (rig.director.run.wave > wave or (rig.director.run.wave == wave and rig.director.run.phase == ConquestRun.Phase.INTERMISSION)):
			completed = true
			break
		if rig.director.is_failed() or not rig.errors.is_empty() or failed:
			break
	trace.close()
	require(seen_form and seen_contact and contact_samples.size() >= 8 and completed and rig.errors.is_empty() and (not quarry or boss_started_painted), "legal route form/contact/completion proof")
	require(rig.rewards.size() > 0 and rig.duplicate_rewards == 0, "actual reward receipts, no double claims")
	var selected := {}
	var row := rig.runtime.selected_row()
	for field: String in ["character_id", "class_id", "rank_id", "level", "exp", "wallet", "world_progress", "reward_claim_ids", "attribute_allocations", "earned_attribute_points", "unspent_attribute_points", "equipment", "inventory", "collection", "skill_points", "learned_skills", "skill_loadout"]:
		if row.has(field): selected[field] = row[field]
	write_json("route-final.json", {"selected": selected, "item_instances": rig.runtime.snapshot().get("item_instances", {}), "rewards": rig.rewards, "kills": rig.kills, "wave_clears": rig.wave_clear_ticks, "completed": completed, "tick": rig.session.host().tick(), "duplicate_rewards": rig.duplicate_rewards})
	write_json("route-contact-samples.json", contact_samples)
	write_json("route-visual.json", {"profile": str(profile), "pictures": pictures, "seen_form": seen_form, "seen_contact": seen_contact, "contact_witness": contact_witness, "painted_above_half": boss_started_painted, "start_wave": wave, "seed": 11, "fixture": "rewarded AreaRig natural combat at legal seeded wave; not a new-player full route"})
	rig.dispose()
	arena.queue_free()
	await process_frame
