extends GutTest
## Crowd level of detail: cosmetic only, silhouette and pose unchanged.


class Recorder extends RefCounted:
	var count: int = 0

	func draw_primitive(_p: PackedVector2Array, _c: PackedColorArray, _uv: PackedVector2Array, _t: Texture2D) -> void:
		count += 1


func test_unfeathered_stroke_is_one_quad_per_segment() -> void:
	var rec := Recorder.new()
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10)])
	EnemyShapeBatch.stroke(rec, pts, false, 2.0, Color.BLACK, 0.0)
	assert_eq(rec.count, 2)
	var soft := Recorder.new()
	EnemyShapeBatch.stroke(soft, pts, false, 2.0, Color.BLACK)
	assert_eq(soft.count, 6)


func test_layer_lod_thresholds() -> void:
	var layer := EnemyLayer.new()
	add_child_autofree(layer)
	assert_eq(layer._lod_for(EnemyLayer.LOD_REDUCED_AT), 0)
	assert_eq(layer._lod_for(EnemyLayer.LOD_REDUCED_AT + 1), 1)
	assert_eq(layer._lod_for(EnemyLayer.LOD_MINIMAL_AT + 1), 2)


func test_detail_keeps_silhouette_and_spares_the_boss() -> void:
	for id: StringName in [&"swarmer", &"grunt", &"brute"]:
		var view := EnemyView.new()
		view.configure(ActorRef.create(1, 5), id)
		add_child_autofree(view)
		var full: Rect2 = view.silhouette_bounds()
		view.set_detail(2)
		assert_eq(view.rig().detail, 2)
		assert_eq(view.silhouette_bounds(), full)
	var boss := EnemyView.new()
	boss.configure(ActorRef.create(1, 6), &"hollow_warden")
	add_child_autofree(boss)
	boss.set_detail(2)
	assert_eq(boss.rig().detail, 0)


func test_lod_hysteresis_prevents_flapping() -> void:
	var layer := EnemyLayer.new()
	add_child_autofree(layer)
	assert_eq(layer._lod_for(25, 0), 1)
	assert_eq(layer._lod_for(24, 1), 1)
	assert_eq(layer._lod_for(22, 1), 1)
	assert_eq(layer._lod_for(21, 1), 0)
	assert_eq(layer._lod_for(61, 1), 2)
	assert_eq(layer._lod_for(58, 2), 2)
	assert_eq(layer._lod_for(57, 2), 1)


func test_pose_due_stagger_and_exemptions() -> void:
	var view := EnemyView.new()
	view.configure(ActorRef.create(1, 4), &"grunt")
	add_child_autofree(view)
	view.set_process(false)
	assert_true(view._pose_due(), "full detail poses every frame")
	view.set_detail(2)
	var due: int = 0
	for f in 6:
		view._frame = f
		if view._pose_due():
			due += 1
	assert_eq(due, 2, "level 2 poses every 3rd frame")
	view._frame = 1
	assert_false(view._pose_due())
	view.facing = -1.0
	assert_true(view._pose_due(), "a facing change poses at once")
	view.facing = 1.0
	view.rig().scale = Vector2(1.0, 1.0)
	view.play_attack(view.actor_ref)
	assert_true(view._pose_due(), "event animation poses every frame")


func test_eye_accent_keeps_enrage_tint() -> void:
	for id: StringName in [&"swarmer", &"brute"]:
		var view := EnemyView.new()
		view.configure(ActorRef.create(1, 9), id)
		add_child_autofree(view)
		var eye: EnemyPart = view.rig().find_child("Eye", true, false) as EnemyPart
		assert_not_null(eye)
		assert_true(eye.hot.a > 0.0)
		var accent: Color = EnemyPart.EYE_ACCENTS[id]
		view.rig().enrage = 0.0
		assert_eq(eye.eye_base_colour(eye.color), accent)
		view.rig().enrage = 1.0
		var red: Color = eye.eye_base_colour(eye.color)
		assert_almost_eq(red.r, eye.hot.r, 0.001)
		assert_almost_eq(red.g, eye.hot.g, 0.001)
		assert_almost_eq(red.b, eye.hot.b, 0.001)
