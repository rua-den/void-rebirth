extends GutTest

const PlaytestTrace = preload("res://game/presentation/telemetry/playtest_trace.gd")
## Batched enemy drawing: every shape is a four-point textured primitive on ONE shared texture so
## Godot's canvas batcher can merge a whole wave into a handful of GPU draw calls.

class Recorder extends RefCounted:
	var calls: Array[Dictionary] = []

	func draw_primitive(points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, texture: Texture2D = null) -> void:
		calls.append({"points": points, "colors": colors, "uvs": uvs, "texture": texture})


func test_texture_is_one_shared_mipmapped_disc() -> void:
	var texture := EnemyShapeBatch.texture()
	assert_same(EnemyShapeBatch.texture(), texture, "built once and reused")
	var image: Image = texture.get_image()
	assert_eq(image.get_width(), EnemyShapeBatch.DISC_SIZE)
	var centre: int = EnemyShapeBatch.DISC_SIZE / 2
	assert_eq(image.get_pixel(centre, centre).a, 1.0, "opaque centre is the flat-colour sample")
	assert_eq(image.get_pixel(centre + 99, centre).a, 1.0)
	assert_eq(image.get_pixel(centre + 106, centre).a, 0.0, "transparent beyond the disc edge")
	var diagonal: float = image.get_pixel(centre + 70, centre + 70).a
	assert_true(diagonal > 0.0 and diagonal < 1.0, "edge texels carry partial coverage for antialiasing")
	assert_eq(image.get_pixel(2, 2).a, 0.0)
	assert_eq(image.get_pixel(centre, centre).r, 1.0, "white so vertex colour is the final colour")


func test_every_command_has_four_points_and_the_shared_texture() -> void:
	var rec := Recorder.new()
	var ring := PackedVector2Array([Vector2(0, 0), Vector2(20, 0), Vector2(24, 18), Vector2(8, 26), Vector2(-4, 14)])
	EnemyShapeBatch.disc(rec, Vector2(3, 4), 5.0, Color.RED)
	EnemyShapeBatch.ellipse(rec, Vector2.ZERO, 12.0, 4.0, Color.BLACK)
	EnemyShapeBatch.fill(rec, ring, EnemyShapeBatch.triangulate(ring), Color.BLUE)
	EnemyShapeBatch.stroke(rec, ring, true, 3.0, Color.WHITE)
	EnemyShapeBatch.fan(rec, Vector2.ZERO, ring, Color.GREEN)
	assert_gt(rec.calls.size(), 10)
	for call: Dictionary in rec.calls:
		assert_eq((call["points"] as PackedVector2Array).size(), 4, "a different point count would start a new GPU call")
		assert_eq((call["colors"] as PackedColorArray).size(), 4)
		assert_eq((call["uvs"] as PackedVector2Array).size(), 4)
		assert_same(call["texture"], EnemyShapeBatch.texture())


func test_disc_is_one_command_centred_with_a_small_edge_margin() -> void:
	var rec := Recorder.new()
	EnemyShapeBatch.disc(rec, Vector2(10, 20), 5.0, Color.RED)
	assert_eq(rec.calls.size(), 1)
	var points: PackedVector2Array = rec.calls[0]["points"]
	var half: float = (5.0 + EnemyShapeBatch.DISC_BIAS) * EnemyShapeBatch.DISC_EXTENT / EnemyShapeBatch.DISC_RADIUS
	assert_almost_eq(points[0], Vector2(10.0 - half, 20.0 - half), Vector2(0.001, 0.001))
	assert_almost_eq(points[2], Vector2(10.0 + half, 20.0 + half), Vector2(0.001, 0.001))
	assert_eq((rec.calls[0]["colors"] as PackedColorArray)[0], Color.RED)


func test_degenerate_discs_draw_nothing() -> void:
	var rec := Recorder.new()
	EnemyShapeBatch.disc(rec, Vector2.ZERO, 0.0, Color.RED)
	EnemyShapeBatch.ellipse(rec, Vector2.ZERO, -2.0, 3.0, Color.RED)
	assert_eq(rec.calls.size(), 0)


func test_flat_quads_sample_the_opaque_centre() -> void:
	var rec := Recorder.new()
	EnemyShapeBatch.quad(rec, Vector2(0, 0), Vector2(4, 0), Vector2(4, 9), Vector2(0, 9), Color.GREEN)
	var uvs: PackedVector2Array = rec.calls[0]["uvs"]
	for uv: Vector2 in uvs:
		assert_eq(uv, Vector2(0.5, 0.5))


func test_triangle_is_a_quad_with_a_repeated_corner() -> void:
	var rec := Recorder.new()
	EnemyShapeBatch.triangle(rec, Vector2(0, 0), Vector2(5, 0), Vector2(0, 5), Color.RED)
	var points: PackedVector2Array = rec.calls[0]["points"]
	assert_eq(points[2], points[3])


func test_fill_covers_a_concave_polygon_with_its_triangulation() -> void:
	var rec := Recorder.new()
	var ring := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10), Vector2(5, 4), Vector2(0, 10)])
	var triangles: PackedInt32Array = EnemyShapeBatch.triangulate(ring)
	assert_eq(triangles.size(), 9, "n - 2 triangles")
	EnemyShapeBatch.fill(rec, ring, triangles, Color.RED)
	assert_eq(rec.calls.size(), 3)
	assert_eq(EnemyShapeBatch.triangulate(PackedVector2Array([Vector2.ZERO, Vector2.ONE])).size(), 0)


func test_stroke_uses_three_commands_per_segment_and_fades_to_clear_on_the_outside() -> void:
	var rec := Recorder.new()
	var square := PackedVector2Array([Vector2(0, 0), Vector2(20, 0), Vector2(20, 20), Vector2(0, 20)])
	EnemyShapeBatch.stroke(rec, square, true, 4.0, Color.WHITE)
	assert_eq(rec.calls.size(), 12, "closed: 4 segments x (core + two feathers)")
	var open := Recorder.new()
	EnemyShapeBatch.stroke(open, square, false, 4.0, Color.WHITE)
	assert_eq(open.calls.size(), 9, "open: 3 segments")
	var clear_edges: int = 0
	for call: Dictionary in rec.calls:
		for color: Color in call["colors"]:
			if color.a == 0.0:
				clear_edges += 1
	assert_eq(clear_edges, 16, "each feather quad has two fully transparent outer corners per segment side")


func test_stroke_rows_offset_perpendicular_with_mitered_corners() -> void:
	var square := PackedVector2Array([Vector2(0, 0), Vector2(20, 0), Vector2(20, 20), Vector2(0, 20)])
	var rows: Array = EnemyShapeBatch.stroke_rows(square, true, 4.0, 1.0)
	assert_eq(rows.size(), 4)
	var row: Dictionary = rows[0]
	assert_almost_eq(((row["left"] as Vector2) - (row["right"] as Vector2)).length(), 4.0 * 1.4142, 0.05, "a 90 degree miter is wider along the diagonal")
	assert_almost_eq(((row["left_out"] as Vector2) - (row["right_out"] as Vector2)).length(), (4.0 + 2.0) * 1.4142, 0.05)
	var straight: Array = EnemyShapeBatch.stroke_rows(PackedVector2Array([Vector2(0, 0), Vector2(10, 0)]), false, 2.0, 0.5)
	assert_eq(straight.size(), 2)
	assert_eq((straight[0]["left"] as Vector2).y, 1.0)
	assert_eq((straight[0]["right"] as Vector2).y, -1.0)
	assert_eq((straight[1]["left_out"] as Vector2).y, 1.5)


func test_stroke_ignores_duplicate_points_and_a_repeated_closing_point() -> void:
	var rows: Array = EnemyShapeBatch.stroke_rows(PackedVector2Array([Vector2(0, 0), Vector2(0, 0), Vector2(10, 0), Vector2(10, 10), Vector2(0, 0)]), true, 2.0, 1.0)
	assert_eq(rows.size(), 3)
	assert_eq(EnemyShapeBatch.stroke_rows(PackedVector2Array([Vector2(1, 1)]), false, 2.0, 1.0).size(), 0)


func test_fan_fills_a_convex_ring_with_half_as_many_quads() -> void:
	var rec := Recorder.new()
	var ring := PackedVector2Array()
	for i in 24:
		ring.append(Vector2(cos(TAU * i / 24.0), sin(TAU * i / 24.0)) * 10.0)
	EnemyShapeBatch.fan(rec, Vector2.ZERO, ring, Color.BLACK)
	assert_eq(rec.calls.size(), 12)


func test_enemy_parts_and_views_use_the_batch_texture_filter() -> void:
	var part := EnemyPart.new()
	var view := EnemyView.new()
	assert_eq(part.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	assert_eq(view.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	part.free()
	view.free()


func test_every_enemy_scene_redraws_through_the_batch_without_error() -> void:
	for id: StringName in [&"swarmer", &"grunt", &"brute", &"hollow_warden"]:
		var view := EnemyView.new()
		view.configure(ActorRef.create(1, 7), id)
		add_child_autofree(view)
		view.advance(0.2)
		view.play_hurt(view.actor_ref)
		view.advance(0.05)
		view.set_enraged(true, false)
		view.advance(0.05)
		for part: EnemyPart in view.rig().parts():
			part.queue_redraw()
		await wait_process_frames(2)
		assert_true(is_instance_valid(view), "%s survives flash, enrage and redraw" % id)


func test_degenerate_polygon_warns_once_per_part() -> void:
	var part := EnemyPart.new()
	add_child_autofree(part)
	var line := PackedVector2Array([Vector2(0, 0), Vector2(5, 0), Vector2(10, 0)])
	assert_true(EnemyShapeBatch.triangulate(line).is_empty(), "collinear points do not triangulate")
	assert_false(part._warned_degenerate)
	part._fill_polygon(line, Color.WHITE)
	assert_true(part._warned_degenerate, "first degenerate fill warns")
	part._fill_polygon(line, Color.WHITE)
	assert_true(part._warned_degenerate, "still a single warning flag")


## Playtest log hygiene: the header is pasted into bug reports, so no absolute paths or account data.
func test_trace_session_header_has_no_globalized_paths_or_account_data() -> void:
	var data := PlaytestTrace.session_data()
	var text := JSON.stringify(data)
	assert_eq(data["user_dir"], "user://")
	assert_eq(data["log_file"], "user://logs/godot.log")
	assert_false(data.has("args"), "command-line args may hold paths or names")
	var globalized := ProjectSettings.globalize_path("user://")
	assert_eq(text.find(globalized.replace("\\", "\\\\")), -1, "no globalize_path output")
	assert_eq(text.find(globalized), -1, "no globalize_path output")
	assert_null(RegEx.create_from_string("[A-Za-z]:[\\\\/]").search(text), "no drive letter path")
	for home_var: String in ["USERPROFILE", "HOME"]:
		var home := OS.get_environment(home_var)
		if home.length() > 3:
			assert_eq(text.find(home.replace("\\", "\\\\")), -1, "no %s" % home_var)
			assert_eq(text.find(home), -1, "no %s" % home_var)


func test_trace_only_logs_non_text_keys() -> void:
	for key: Key in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE, KEY_F5, KEY_Q, KEY_LEFT]:
		assert_true(PlaytestTrace.is_loggable_key(key), "control key %d" % key)
	for key: Key in [KEY_A, KEY_Z, KEY_0, KEY_9, KEY_PERIOD, KEY_AT, KEY_BACKSPACE]:
		assert_false(PlaytestTrace.is_loggable_key(key), "text key %d" % key)
