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
