extends GutTest
## Stable binder names for exact future R01 profiles. Tests the actual dressed rig, not mock nodes.
const R01Motion := preload("res://game/presentation/review/r01/r01_motion.gd")
const TARGETS := {
	&"charger": ["ChargerLance", "ChargerCore", "ChargerPiston", "ChargerPistonCap", "ChargerPistonRim"],
	&"caster": ["CasterRuneLeft", "CasterRuneRight"],
	&"briar_hart": ["BriarHartHornLeft", "BriarHartHornRight"],
	&"weeping_stag": ["WeepingStagHornLeft", "WeepingStagHornRight"],
	&"phaser": ["PhaserShard0", "PhaserShard1", "PhaserShard2"],
	&"rift_keeper": ["RiftKeeperPillarLeft", "RiftKeeperPillarRight"],
	&"herald_of_the_void": ["HeraldShard0", "HeraldShard1", "HeraldShard2", "HeraldShard3", "HeraldRuneLeft", "HeraldRuneRight"],
	&"lesson_rift": ["LessonRiftPillarLeft", "LessonRiftPillarRight", "LessonRiftShard"],
	&"encounter_rift": ["EncounterRiftPillarLeft", "EncounterRiftPillarRight", "EncounterRiftShard"],
}
const GROUPS := {&"caster": "CasterRune", &"rift_keeper": "RiftKeeperArch", &"herald_of_the_void": "HeraldRune", &"lesson_rift": "LessonRiftArch", &"encounter_rift": "EncounterRiftArch"}

func _create(profile: StringName) -> EnemyView:
	var view := EnemyView.new()
	view.configure(ActorRef.create(1, 1), profile, R01Motion.Mode.STOCK, false)
	add_child_autofree(view)
	view.set_process(false)
	return view

func _paint(rig: EnemyRig) -> Array:
	var rows: Array = []
	for part: EnemyPart in rig.parts():
		rows.append([rig.get_path_to(part), part.shape, part.points, part.radius, part.width,
			part.visible, part.in_silhouette, part.color, part.rim, part.transform])
	return rows

func test_named_mounts_are_unique_exact_existing_painters() -> void:
	for profile: StringName in TARGETS:
		var view := _create(profile)
		var rig := view.rig()
		assert_eq(rig.enemy_id, profile)
		for key: String in TARGETS[profile]:
			var found: Array[EnemyPart] = []
			for part: EnemyPart in rig.parts():
				if String(part.name) == key and part.shape != EnemyPart.Shape.NONE:
					found.append(part)
			assert_eq(found.size(), 1, "%s:%s is exactly one paintable mount" % [profile, key])
			if found.size() == 1:
				assert_null(found[0].owner, key + " is a dressed attachment")
				assert_true(found[0].visible, key)
				assert_true(found[0].in_silhouette, key)
		if GROUPS.has(profile):
			var group := rig.find_child(GROUPS[profile], true, false)
			assert_not_null(group, String(profile) + " has its own semantic group")

func test_stock_fallback_and_active_pose_are_preserved() -> void:
	for profile: StringName in TARGETS:
		var view := _create(profile)
		var rig := view.rig()
		var anchor := view.hp_bar_anchor()
		var stock := _paint(rig)
		for part: EnemyPart in rig.parts():
			assert_false(part.has_part_atlas(), String(profile) + " stock uses no atlas")
		for enabled: bool in [true, false, true, false]:
			view.switch_body_art(R01Motion.Mode.STOCK, enabled)
			assert_eq(view.rig(), rig)
			assert_eq(view.hp_bar_anchor(), anchor)
			if not enabled:
				assert_eq(_paint(rig), stock, String(profile) + " stock restoration")
			for part: EnemyPart in rig.parts():
				if not enabled:
					assert_false(part.has_part_atlas())
				elif not ResourceLoader.exists("res://assets/characters/%s_part_atlas/manifest.tres" % profile):
					assert_false(part.has_part_atlas(), String(profile) + " no candidate atlas yet")
			if profile == &"caster":
				var glow := rig.find_child("MouthGlow", true, false) as EnemyPart
				assert_eq(glow.shape, EnemyPart.Shape.GLOW)
				assert_false(glow.has_part_atlas())
			if profile == &"herald_of_the_void":
				assert_false((rig.find_child("Scaffold", true, false) as CanvasItem).visible)
				assert_false((rig.find_child("CoreGlow", true, false) as EnemyPart).has_part_atlas())
			if profile in [&"lesson_rift", &"encounter_rift"]:
				for part: EnemyPart in rig.parts():
					if part.owner != null:
						assert_false(part.visible, String(part.name))
						assert_false(part.in_silhouette, String(part.name))
		view.restore_current_facing(Vector2.LEFT, 2)
		assert_eq(rig.scale.x, -1.0)
		view.restore_current_facing(Vector2.RIGHT, 3)
		assert_eq(rig.scale.x, 1.0)

func test_current_attack_pose_and_guard_survive_stock_clarity_toggle() -> void:
	for profile: StringName in TARGETS:
		var view := _create(profile)
		var rig := view.rig()
		view.restore_current_facing(Vector2.LEFT, 1)
		if view.is_guarded_kind():
			view.set_guard_down(1, 120)
			view.observe_facing(Vector2.LEFT, 2)
		if view.has_windup():
			assert_true(view.play_windup(1.0), String(profile))
		else:
			assert_true(view.play_attack(view.actor_ref), String(profile))
		view.advance(0.2)
		var feet := view.foot_positions()
		var winding := view.is_winding_up()
		var windup := view.windup_progress()
		var attacking := view.is_attacking()
		var guard := view.guard_visible()
		var angle := view.guard_angle()
		for enabled: bool in [true, false]:
			view.switch_body_art(R01Motion.Mode.STOCK, enabled)
			assert_eq(view.rig(), rig)
			assert_eq(view.foot_positions(), feet)
			assert_eq(view.is_winding_up(), winding)
			assert_eq(view.windup_progress(), windup)
			assert_eq(view.is_attacking(), attacking)
			assert_eq(view.guard_visible(), guard)
			if is_nan(angle):
				assert_true(is_nan(view.guard_angle()))
			else:
				assert_eq(view.guard_angle(), angle)
			assert_eq(rig.scale.x, -1.0)
