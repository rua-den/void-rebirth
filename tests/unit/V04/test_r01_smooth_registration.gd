extends GutTest

const Motion := preload("res://game/presentation/review/r01/r01_motion.gd")
const Fixture := "res://tests/unit/V04/r01_smooth_expected.json"
const Support := preload("res://tests/unit/V04/enemy_test_support.gd")


func _expected() -> Dictionary:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	assert_true(raw is Dictionary, "independent reviewed candidate fixture decodes")
	return raw["ids"]


func _v(value: Array) -> Vector2:
	return Vector2(float(value[0]), float(value[1]))


func _rect(value: Array) -> Rect2:
	return Rect2(float(value[0]), float(value[1]), float(value[2]), float(value[3]))


func _view(id: StringName) -> EnemyView:
	var view := EnemyView.new()
	view.configure(ActorRef.create(Support.GEN, 1), id, Motion.Mode.MOTION)
	add_child_autofree(view)
	view.set_process(false)
	return view


func _assert_key(sprite: AnimatedSprite2D, id: String, clip: StringName, index: int,
		key: String, row: Dictionary) -> void:
	var label := "%s/%s/%d -> %s" % [id, clip, index, key]
	assert_eq(sprite.animation, clip, label)
	assert_eq(sprite.frame, index, label)
	var cell := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame) as AtlasTexture
	assert_not_null(cell, label)
	if cell == null:
		return
	var expected: Dictionary = row["keys"][key]
	assert_eq(cell.atlas.resource_path, Motion.ROOT.path_join(id).path_join(expected["page"]), label)
	assert_eq(cell.region, _rect(expected["rect"]), label)
	for prop_id: String in row["props"]:
		var descriptor: Dictionary = row["props"][prop_id]
		var pose: Dictionary = descriptor["frames"][key]
		var prop := sprite.get_node_or_null(prop_id) as Sprite2D
		assert_not_null(prop, label + " attached prop")
		if prop == null:
			continue
		assert_eq(prop.position, _v(pose["position"]), label + " hand position")
		assert_almost_eq(prop.rotation_degrees, float(pose["angle_deg"]), 0.001, label + " angle")
		assert_eq(prop.offset, -_v(descriptor["source_grip"]), label + " immutable source grip")
		assert_almost_eq(prop.scale.x, float(descriptor["native_scale"]), 0.0001, label + " scale")
		assert_eq(prop.scale.y, prop.scale.x, label + " uniform scale")
		assert_eq(prop.show_behind_parent, descriptor["behind"], label + " layer")


func _sample(sprite: AnimatedSprite2D, clip: StringName, phase: float) -> void:
	# Exact production selector, same API as EnemyView. No mocked sprite or authority.
	match clip:
		&"idle": Motion.apply(sprite, phase, 0.0, 0.0, -1.0, -1.0, -1.0, -1.0, -1.0, false)
		&"walk": Motion.apply(sprite, 0.0, phase, 1.0, -1.0, -1.0, -1.0, -1.0, -1.0, false)
		&"death": Motion.apply(sprite, 0.0, 0.0, 0.0, -1.0, -1.0, -1.0, phase, -1.0, false)


func test_exact_reviewed_pages_preserve_old_binary_and_registered_frame_rects() -> void:
	var expected := _expected()
	for id: String in expected:
		var row: Dictionary = expected[id]
		var folder := Motion.ROOT.path_join(id)
		assert_eq(FileAccess.get_sha256(folder.path_join("atlas.png")), row["original_sha256"],
			id + " original atlas immutable")
		assert_true(FileAccess.file_exists(folder.path_join("motion_extra.png")), id + " supplemental page")
		if FileAccess.file_exists(folder.path_join("motion_extra.png")):
			assert_eq(FileAccess.get_sha256(folder.path_join("motion_extra.png")), row["supplemental_sha256"],
				id + " exact reviewed candidate page")
			var extra := load(folder.path_join("motion_extra.png")) as Texture2D
			assert_not_null(extra)
			if extra != null:
				assert_eq(extra.get_size(), _v(row["supplemental_size"]))
		var view := _view(StringName(id))
		var sprite := view.get_node_or_null("R01Art") as AnimatedSprite2D
		assert_not_null(sprite, id)
		if sprite == null:
			continue
		assert_eq(sprite.offset, _v(row["offset"]))
		assert_false(sprite.is_playing())
		for clip_name: String in row["clips"]:
			var clip := StringName(clip_name)
			var desc: Dictionary = row["clips"][clip_name]
			var keys: Array = desc["keys"]
			assert_true(sprite.sprite_frames.has_animation(clip), id + "/" + clip_name)
			if not sprite.sprite_frames.has_animation(clip):
				continue
			var count := sprite.sprite_frames.get_frame_count(clip)
			assert_eq(count, keys.size(), id + "/" + clip_name + " distinct registered display steps")
			var total := 0.0
			for index: int in count:
				total += sprite.sprite_frames.get_frame_duration(clip, index)
			assert_almost_eq(total / sprite.sprite_frames.get_animation_speed(clip),
				float(desc["duration"]), 0.0001, id + "/" + clip_name + " original cycle")
			assert_eq(sprite.sprite_frames.get_animation_loop(clip), desc["loop"])
			if count != keys.size():
				continue
			var seen := {}
			for index: int in count:
				var cell := sprite.sprite_frames.get_frame_texture(clip, index) as AtlasTexture
				assert_not_null(cell)
				if cell == null:
					continue
				var row_key: Dictionary = row["keys"][keys[index]]
				assert_eq(cell.region, _rect(row_key["rect"]))
				assert_eq(cell.atlas.resource_path, folder.path_join(row_key["page"]))
				assert_eq(cell.margin, Rect2(), "registered feet pivot requires zero texture margin")
				assert_true(cell.filter_clip, "registered atlas clipping preserved")
				var region := str(cell.atlas.resource_path) + str(cell.region)
				if seen.has(keys[index]):
					assert_eq(seen[keys[index]], region, "intentional reverse reuse")
				else:
					assert_false(seen.values().has(region), "unique keys must not alias one region")
					seen[keys[index]] = region


func test_every_reviewed_phase_boundary_uses_exact_cell_and_prop_with_no_equal_index_resampling() -> void:
	for id: String in _expected():
		var row: Dictionary = _expected()[id]
		for facing: float in [1.0, -1.0]:
			var view := _view(StringName(id))
			view.facing = facing
			view.advance(0.0)
			var sprite := view.get_node_or_null("R01Art") as AnimatedSprite2D
			assert_not_null(sprite)
			if sprite == null:
				continue
			assert_eq(sprite.scale.x, facing)
			for clip_name: String in row["clips"]:
				var desc: Dictionary = row["clips"][clip_name]
				if not desc.has("phase_starts"):
					continue
				var clip := StringName(clip_name)
				var starts: Array = desc["phase_starts"]
				var keys: Array = desc["keys"]
				var actual := sprite.sprite_frames.get_frame_count(clip)
				assert_eq(actual, keys.size(), id + "/" + clip_name + " candidate frame count")
				if actual != keys.size():
					continue
				for index: int in starts.size():
					var t := float(starts[index])
					var end := float(starts[index+1]) if index+1 < starts.size() else 1.0
					var weight := (end - t) * float(desc["duration"]) * sprite.sprite_frames.get_animation_speed(clip)
					assert_almost_eq(sprite.sprite_frames.get_frame_duration(clip,index), weight, 0.0001,
						id + "/" + clip_name + " exact authored phase weight")
					_sample(sprite, clip, t)
					_assert_key(sprite, id, clip, index, keys[index], row)
					_sample(sprite, clip, end - 0.000001)
					_assert_key(sprite, id, clip, index, keys[index], row)
					assert_eq(sprite.scale.x, facing, "sampling must not mirror a second time")
				if clip == &"idle" or clip == &"walk":
					_sample(sprite, clip, 1.0)
					_assert_key(sprite, id, clip, 0, keys[0], row)
					_sample(sprite, clip, -0.000001)
					_assert_key(sprite, id, clip, keys.size()-1, keys.back(), row)


func test_cue_priority_retains_exact_old_attack_windup_hurt_and_terminal_cells() -> void:
	var expected := _expected()
	for id: String in expected:
		var row: Dictionary = expected[id]
		var view := _view(StringName(id))
		var sprite := view.get_node_or_null("R01Art") as AnimatedSprite2D
		assert_not_null(sprite)
		if sprite == null:
			continue
		Motion.apply(sprite, 0.17, 0.77, 1.0, -1.0, -1.0, -1.0, -1.0, -1.0, true)
		_assert_key(sprite, id, &"attack", 0, "attack_load", row)
		for phase: float in [0.0, 0.425, 0.549999]:
			Motion.apply(sprite, 0.17, 0.77, 1.0, phase, -1.0, -1.0, -1.0, -1.0, false)
			_assert_key(sprite, id, &"attack", 1, "attack_contact", row)
		for phase: float in [0.55, 0.775, 0.999999]:
			Motion.apply(sprite, 0.17, 0.77, 1.0, phase, -1.0, -1.0, -1.0, -1.0, false)
			_assert_key(sprite, id, &"attack", 2, "attack_settle", row)
		Motion.apply(sprite, 0.17, 0.77, 1.0, 0.0, 0.1, -1.0, -1.0, 0.5, true)
		_assert_key(sprite, id, &"hurt", 1, "hurt", row)
		Motion.apply(sprite, 0.17, 0.77, 1.0, 0.0, 0.72, -1.0, -1.0, 0.5, true)
		_assert_key(sprite, id, &"hurt", 2, "idle_a", row)
		if sprite.sprite_frames.has_animation(&"windup"):
			Motion.apply(sprite, 0.17, 0.77, 1.0, 0.0, -1.0, -1.0, -1.0, 0.149999, true)
			_assert_key(sprite, id, &"windup", 0, "idle_a", row)
			Motion.apply(sprite, 0.17, 0.77, 1.0, 0.0, -1.0, -1.0, -1.0, 0.15, true)
			_assert_key(sprite, id, &"windup", 1, "windup", row)
		if sprite.sprite_frames.has_animation(&"enrage"):
			Motion.apply(sprite, 0.17, 0.77, 1.0, 0.0, 0.1, 0.099999, -1.0, 0.5, true)
			_assert_key(sprite, id, &"enrage", 0, "idle_a", row)
			Motion.apply(sprite, 0.17, 0.77, 1.0, 0.0, 0.1, 0.10, -1.0, 0.5, true)
			_assert_key(sprite, id, &"enrage", 1, "enrage", row)
		Motion.apply(sprite, 0.17, 0.77, 1.0, 0.0, 0.1, 0.5, 0.099999, 0.5, true)
		_assert_key(sprite, id, &"death", 0, "idle_a", row)
		Motion.apply(sprite, 0.17, 0.77, 1.0, 0.0, 0.1, 0.5, 0.10, 0.5, true)
		_assert_key(sprite, id, &"death", 1, "death_a", row)
		Motion.apply(sprite, 0.17, 0.77, 1.0, 0.0, 0.1, 0.5, 0.52, 0.5, true)
		var terminal: int = row["clips"]["death"]["keys"].size()-1
		_assert_key(sprite, id, &"death", terminal, "death_b", row)


func _raw_sprite(id: String) -> AnimatedSprite2D:
	var scene := load(Motion.ROOT.path_join(id).path_join("candidate.tscn")) as PackedScene
	var sprite := scene.instantiate() as AnimatedSprite2D
	assert_not_null(sprite)
	assert_eq(sprite.get_child_count(), 0, "validate actual unmounted candidate before attaching props")
	sprite.sprite_frames = sprite.sprite_frames.duplicate()
	return sprite


func _copy_cell(original: AtlasTexture) -> AtlasTexture:
	var cell := AtlasTexture.new()
	cell.atlas = original.atlas
	cell.region = original.region
	cell.margin = original.margin
	cell.filter_clip = original.filter_clip
	return cell


func test_validator_rejects_wrong_page_wrong_region_repeated_cell_and_wrong_phase_weights() -> void:
	for id: String in _expected():
		var folder := Motion.ROOT.path_join(id)
		var sprite := _raw_sprite(id)
		var frames := sprite.sprite_frames
		var clip := &"idle"
		assert_eq(Motion._validate(StringName(id), folder, sprite), "", "valid candidate baseline")
		if frames.get_frame_count(clip) < 3:
			fail_test(id + " reviewed in-between frames absent")
			sprite.free()
			continue
		var old := frames.get_frame_texture(clip, 1) as AtlasTexture
		var original_duration := frames.get_frame_duration(clip, 1)
		var foreign := "quarry_colossus" if id == "grunt" else "grunt"
		var wrong := _copy_cell(old)
		# Change only the page; preserve actual filtering, margin and rectangle.
		wrong.atlas = load(Motion.ROOT.path_join(foreign).path_join("motion_extra.png")) as Texture2D
		assert_not_null(wrong.atlas)
		frames.set_frame(clip, 1, wrong, original_duration)
		assert_eq(Motion._validate(StringName(id), folder, sprite),
			"unregistered body atlas page for idle/1", "wrong actor page is rejected for the actual page")
		# Keep inside page bounds so the one-pixel misalignment reaches key validation.
		wrong = _copy_cell(old)
		var dx := 1.0 if old.region.end.x < old.atlas.get_size().x else -1.0
		wrong.region = Rect2(old.region.position + Vector2(dx, 0.0), old.region.size)
		frames.set_frame(clip, 1, wrong, original_duration)
		assert_eq(Motion._validate(StringName(id), folder, sprite),
			"invalid body key for idle/1", "misaligned in-bounds region is rejected as the wrong key")
		wrong = _copy_cell(old)
		wrong.region = Rect2(old.atlas.get_size(), old.region.size)
		frames.set_frame(clip, 1, wrong, original_duration)
		assert_eq(Motion._validate(StringName(id), folder, sprite),
			"out-of-bounds atlas cell for idle/1", "out-of-bounds rect is rejected as out of bounds")
		frames.set_frame(clip, 1, frames.get_frame_texture(clip, 0), original_duration)
		assert_eq(Motion._validate(StringName(id), folder, sprite),
			"unexpected body key order for idle", "duplicate cell in distinct key")
		frames.set_frame(clip, 1, old, original_duration * 1.5)
		assert_eq(Motion._validate(StringName(id), folder, sprite),
			"invalid normalized phase weights for idle", "wrong normalized phase")
		wrong = _copy_cell(old)
		wrong.filter_clip = false
		frames.set_frame(clip, 1, wrong, original_duration)
		assert_eq(Motion._validate(StringName(id), folder, sprite),
			"missing body atlas cell for idle/1", "original texture filtering guard remains strict")
		frames.set_frame(clip, 1, old, original_duration)
		assert_eq(Motion._validate(StringName(id), folder, sprite), "", "restore original valid registration")
		sprite.free()


func test_validator_rejects_nonzero_margin_on_registered_cell() -> void:
	for id: String in _expected():
		var folder := Motion.ROOT.path_join(id)
		var sprite := _raw_sprite(id)
		var frames := sprite.sprite_frames
		var clip := &"idle"
		assert_eq(Motion._validate(StringName(id), folder, sprite), "", "valid candidate baseline")
		var old := frames.get_frame_texture(clip, 1) as AtlasTexture
		assert_eq(old.margin, Rect2(), "reviewed registration has no margin")
		var duration := frames.get_frame_duration(clip, 1)
		var wrong := _copy_cell(old)
		# Margin changes the effective drawn offset/size without changing rect,
		# atlas, frame duration, filter, or placement metadata.
		wrong.margin = Rect2(1.0, 0.0, 2.0, 0.0)
		frames.set_frame(clip, 1, wrong, duration)
		assert_eq(Motion._validate(StringName(id), folder, sprite),
			"invalid body atlas margin for idle/1", "nonzero margin must fail closed")
		frames.set_frame(clip, 1, old, duration)
		assert_eq(Motion._validate(StringName(id), folder, sprite), "", "restore original valid registration")
		sprite.free()
