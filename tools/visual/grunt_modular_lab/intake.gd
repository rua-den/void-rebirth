extends SceneTree
## Structural intake for future real R01 parts. Never mounts an unapproved
## candidate or silently substitutes stock art; visual review remains mandatory.
const TEMPLATE := "res://tools/visual/grunt_modular_lab/registration-template.json"
var rejected := PackedStringArray()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		rejected.append(what)

func opaque_near(img: Image, at: Vector2, radius: float = 6.0) -> bool:
	for y in range(maxi(0,floori(at.y-radius)),mini(img.get_height(),ceili(at.y+radius)+1)):
		for x in range(maxi(0,floori(at.x-radius)),mini(img.get_width(),ceili(at.x+radius)+1)):
			if Vector2(x,y).distance_squared_to(at)<=radius*radius and img.get_pixel(x,y).a>=0.5:
				return true
	return false

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		print("R01_INTAKE_HOLD: supply candidate output folder with cutouts.png and candidate.json")
		quit(4)
		return
	var folder: String = args[0]
	var img_path := folder.path_join("cutouts.png")
	var meta_path := folder.path_join("candidate.json")
	var raw_path := folder.path_join("raw.png")
	if not FileAccess.file_exists(img_path) or not FileAccess.file_exists(meta_path) or not FileAccess.file_exists(raw_path):
		print("R01_INTAKE_HOLD: candidate body cutouts or metadata missing, no stock substitution")
		quit(4)
		return
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEMPLATE))
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	if not (meta is Dictionary):
		print("R01_INTAKE_HOLD: invalid candidate metadata")
		quit(4)
		return
	check(meta.get("template_sha256") == FileAccess.get_sha256(TEMPLATE),"registration template SHA")
	check(meta.get("source_sha256") == spec.approved_reference.sha256,"approved full-body reference SHA")
	check(meta.get("source_sha256") == FileAccess.get_sha256("res://"+spec.approved_reference.path),"actual source SHA")
	check(FileAccess.get_sha256("res://"+spec.stock_scene.path) == spec.stock_scene.sha256,"actual stock rig source SHA")
	check(FileAccess.get_sha256("res://"+spec.prop.source_path) == spec.prop.source_sha256,"actual whole prop SHA")
	check(meta.get("sheet_sha256") == FileAccess.get_sha256(img_path),"candidate sheet SHA")
	check(meta.get("raw_sha256") == FileAccess.get_sha256(raw_path),"actual raw art SHA")
	check(meta.get("px_per_world_unit") == spec.px_per_world_unit,"uniform pixels/world unit")
	var groups: Variant = meta.get("groups")
	if not (groups is Dictionary):
		print("R01_INTAKE_HOLD: missing named group registration")
		quit(4)
		return
	check(groups.size() == spec.groups.size(),"every group registered once")
	var img := Image.load_from_file(img_path)
	if img == null or img.is_empty() or img.get_size()!=Vector2i(1024,1024) or img.get_format()!=Image.FORMAT_RGBA8:
		print("R01_INTAKE_HOLD: one 1024x1024 source RGBA8 PNG required")
		quit(4)
		return
	var hashes := {}
	for rule: Dictionary in spec.groups:
		var key: String = rule.key
		var row: Variant = groups.get(key)
		if not (row is Dictionary):
			check(false,"missing group "+key)
			continue
		for field: String in ["region","pivot_pixel","distal_endpoint_pixel","sole_pixel_y","anchor"]:
			check(row.has(field) and row.get(field)==rule.get(field),"%s %s differs from template"%[key,field])
		var region: Array = rule.region
		var tile := img.get_region(Rect2i(region[0],region[1],region[2],region[3]))
		var opaque := 0
		var lowest_opaque := -1
		var margin := int(spec.alpha_margin_min_px)
		var edge_clear := true
		for y in 256:
			for x in 256:
				var alpha := tile.get_pixel(x,y).a
				if alpha >=0.5:
					opaque += 1
					lowest_opaque = maxi(lowest_opaque,y)
				if alpha > 0.0 and (x<margin or x>=256-margin or y<margin or y>=256-margin):
					edge_clear = false
		check(opaque >= 32,"empty or too few opaque pixels "+key)
		check(edge_clear,"cutout crosses alpha gutter "+key)
		var pp: Array = rule.pivot_pixel
		var pivot := Vector2(pp[0],pp[1])
		check(opaque_near(tile,pivot), "material must cover pivot "+key)
		var endpoint: Variant = rule.distal_endpoint_pixel
		if endpoint is Array:
			var distal := Vector2(endpoint[0],endpoint[1])
			var length_px := pivot.distance_to(distal)
			var axis := pivot.direction_to(distal)
			check(opaque_near(tile,distal),"distal joint has no material "+key)
			check(opaque_near(tile,pivot-axis*8.0) and opaque_near(tile,distal+axis*8.0),"overlapping endcaps "+key)
			for along in range(0,ceili(length_px)+1,4):
				check(opaque_near(tile,pivot+axis*float(along)),"discontinuous limb near axis "+key)
		if rule.sole_pixel_y != null:
			check(absf(float(lowest_opaque)-float(rule.sole_pixel_y))<=4.0,"sole not registered "+key)
		var digest := tile.get_data().hex_encode().sha256_text()
		check(not hashes.has(digest),"duplicate tile "+key)
		hashes[digest]=key
	if not rejected.is_empty():
		print("R01_INTAKE_HOLD: ",rejected)
		quit(4)
		return
	print("R01_INTAKE_STRUCTURAL_PASS_ONLY: sixteen real registered tiles. NOT approval or runtime integration; visual review and attachment tests required.")
	quit(0)
