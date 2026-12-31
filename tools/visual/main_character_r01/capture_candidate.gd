extends "res://tools/visual/main_character_r01/capture_kit.gd"
## Review-only candidate armor fit, inserted temporarily onto the actual typed
## Base body mounts AFTER stock audit. It never changes product registration.
## No permanent kit, body, socket, stat or save changes. Only Warrior T2.
var candidate: Dictionary
var candidate_atlas: ImageTexture
var manifest_sha: String

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3 or args[1] not in ["sword", "saber", "hammer"] or args[2] != "2":
		_fail("Candidate restricted to Warrior Tier II.")
		return
	var manifest_path := OS.get_environment("VOID_MC_CANDIDATE_MANIFEST")
	var atlas_path := OS.get_environment("VOID_MC_CANDIDATE_ATLAS")
	if not FileAccess.file_exists(manifest_path) or not FileAccess.file_exists(atlas_path):
		_fail("Exact review candidate paths required.")
		return
	manifest_sha = FileAccess.get_sha256(manifest_path)
	var expected_manifest := OS.get_environment("VOID_MC_EXPECTED_MANIFEST_SHA256")
	var expected_atlas := OS.get_environment("VOID_MC_EXPECTED_ATLAS_SHA256")
	var hex_re := RegEx.create_from_string("^[0-9a-f]{64}$")
	if hex_re.search(expected_manifest) == null or hex_re.search(expected_atlas) == null or manifest_sha != expected_manifest or FileAccess.get_sha256(atlas_path) != expected_atlas:
		_fail("Candidate hashes do not match separately reviewed pins.")
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not parsed is Dictionary:
		_fail("Invalid candidate manifest.")
		return
	candidate = parsed
	var image := Image.load_from_file(atlas_path)
	if image == null or image.is_empty() or FileAccess.get_sha256(atlas_path) != candidate.get("source_atlas_sha256") or candidate.get("bone_count") != 15 or candidate.get("mount_count") != 17:
		_fail("Candidate image/provenance mismatch.")
		return
	var parts: Variant = candidate.get("parts")
	if not parts is Array or parts.size() != 11:
		_fail("Expected 11 proposed original armor parts.")
		return
	var ids := {}
	var allowed := {"helmet_cap": ["helmet","helmet_center"], "chest_shell": ["chest","chest"], "shoulder_l": ["chest","shoulder_l"], "shoulder_r": ["chest","shoulder_r"],
		"waist_band": ["pants","waist"], "cuisse_l": ["pants","leg_l"], "cuisse_r": ["pants","leg_r"],
		"bracer_l": ["gloves","forearm_l"], "bracer_r": ["gloves","forearm_r"], "boot_l": ["boots","boot_l"], "boot_r": ["boots","boot_r"]}
	for part: Dictionary in parts:
		var id: String = part.get("id","")
		var r: Array = part.get("region", [])
		if not allowed.has(id) or ids.has(id) or allowed[id] != [part.get("slot"), part.get("mount")] or r.size() != 4 or r[0] < 0 or r[1] < 0 or r[2] <= 0 or r[3] <= 0 or r[0]+r[2] > image.get_width() or r[1]+r[3] > image.get_height():
			_fail("Candidate part invalid: " + id)
			return
		ids[id] = true
	candidate_atlas = ImageTexture.create_from_image(image)
	await super._run()

func _record(label: String, proof: Dictionary) -> bool:
	var rig: LiveRig = kit if proof.kind == "PRESENTATION_ONLY" else main.get("_arena_view").get("_player_rig")
	if rig == null:
		return false
	var body := rig.body_renderer()
	# All exact mounts must exist before any temporary mutation.
	for part: Dictionary in candidate.parts:
		if proof.equipment.has(part.slot) and body.mount_node(part.mount) == null:
			return false
	var mutations: Array[Dictionary] = []
	var added: Array[Sprite2D] = []
	var mounted: Array[Dictionary] = []
	for part: Dictionary in candidate.parts:
		var slot := StringName(part.slot)
		if not proof.equipment.has(slot):
			continue
		var mount := body.mount_node(part.mount)
		var native: Sprite2D = null
		for s: Sprite2D in body.wearable_sprites(slot):
			if s.get_parent() == mount:
				native = s
				break
		if native == null:
			native = Sprite2D.new()
			native.name = "ReviewOnly_" + String(part.id)
			native.centered = false
			mount.add_child(native)
			added.append(native)
		else:
			mutations.append({"sprite":native, "texture":native.texture, "offset":native.offset, "scale":native.scale, "rotation":native.rotation_degrees, "z":native.z_index,"texture_filter":native.texture_filter})
		var tex := AtlasTexture.new()
		tex.atlas = candidate_atlas
		var r: Array = part.region
		tex.region = Rect2(r[0],r[1],r[2],r[3])
		tex.filter_clip = true
		native.texture = tex
		native.offset = -Vector2(part.pivot[0], part.pivot[1])
		native.rotation_degrees = part.rotation_degrees
		native.scale = Vector2(part.scale[0], part.scale[1])
		native.z_index = part.z
		native.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		mounted.append({"id": part.id, "slot": part.slot, "mount": String(mount.name), "region": str(tex.region),"region_pixels":r, "visible": native.visible})
	body.queue_redraw()
	proof.candidate = {"scope":"REVIEW_ONLY_TEMPORARY_MOUNT_OVERRIDE", "manifest_sha256":manifest_sha,"atlas_sha256": candidate.source_atlas_sha256, "mounts": mounted}
	var ok := await super._record(label, proof)
	for old: Dictionary in mutations:
		var sprite: Sprite2D = old.sprite
		sprite.texture = old.texture
		sprite.offset = old.offset
		sprite.scale = old.scale
		sprite.rotation_degrees = old.rotation
		sprite.z_index = old.z
		sprite.texture_filter = old.texture_filter
	for sprite: Sprite2D in added:
		sprite.free()
	body.queue_redraw()
	var restored := true
	for old: Dictionary in mutations:
		var sprite: Sprite2D = old.sprite
		restored = restored and sprite.texture == old.texture and sprite.offset == old.offset and sprite.scale == old.scale and is_equal_approx(sprite.rotation_degrees, old.rotation) and sprite.z_index == old.z and sprite.texture_filter == old.texture_filter
	proof.candidate.restored = restored
	return ok and restored
