extends SceneTree
## Run with an actual Godot renderer and without --grunt-part-atlas.
## Reuses the locked EnemyPart drawing code, including palette and limb rim.
const SCALE: int = 2
const WIDTH: int = 2048
const MAX_HEIGHT: int = 4096
const ROOT := "res://assets/characters/grunt_part_atlas/"
const GRUNT := preload("res://game/presentation/enemies/scenes/grunt.tscn")
const Atlas := preload("res://game/presentation/enemies/rig/grunt_part_atlas.gd")

func _initialize() -> void:
	call_deferred("bake")

func required(ok: bool, label: String) -> bool:
	if not ok:
		push_error("GRUNT_BAKE "+label)
		quit(3)
	return ok

func bake() -> void:
	if not required(DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--grunt-part-atlas"),"use renderer and vector source"): return
	var author := GRUNT.instantiate() as EnemyRig
	var tiles: Array[Dictionary] = []
	var x := 8
	var y := 8
	var row_height := 0
	var entries := {}
	for tone: float in EnemyView._TONES:
		for hue: float in EnemyView._HUES:
			for part: EnemyPart in author.parts():
				if part.shape == EnemyPart.Shape.NONE or not part.visible or part.enrage_only:
					continue
				var sides := [-1,1] if part.shape == EnemyPart.Shape.LIMB and part.rim.a > 0.0 else [0]
				var points := part.bounds_points()
				if not required(not points.is_empty(),"missing bounds for "+String(part.name)): return
				var bounds := Rect2(points[0], Vector2.ZERO)
				for p: Vector2 in points:
					bounds = bounds.expand(p)
				# Enclose the eye halo and AA fringe beyond silhouette bounds.
				var pad: float = maxf(6.0,part.radius * 2.0 + 3.0) if part.shape == EnemyPart.Shape.EYE else 6.0
				bounds = bounds.grow(pad)
				var origin := bounds.position.floor()
				var local_size := (bounds.end.ceil() - origin).max(Vector2.ONE)
				var px := Vector2i(local_size * SCALE)
				for side: int in sides:
					if x + px.x + 8 > WIDTH:
						x = 8
						y += row_height
						row_height = 0
					var key := Atlas.key(String(author.get_path_to(part)),tone,hue,side)
					entries[key] = [x,y,px.x,px.y,origin.x,origin.y,local_size.x,local_size.y]
					tiles.append({"part":part,"tone":tone,"hue":hue,"side":side,"origin":origin,"atlas":Vector2(x,y)})
					x += px.x + 4
					row_height = maxi(row_height,px.y+4)
	var height := y+row_height+4
	if not required(height <= MAX_HEIGHT,"atlas exceeds bound"): return
	var sheet := SubViewport.new()
	sheet.size = Vector2i(WIDTH,height)
	sheet.transparent_bg = true
	sheet.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sheet)
	var color_probe := ColorRect.new()
	color_probe.size = Vector2(4,4)
	color_probe.color = Color(1,0,0,0.5)
	sheet.add_child(color_probe)
	for tile: Dictionary in tiles:
		var tint := EnemyRig.new()
		tint.tone = tile.tone
		tint.hue = tile.hue
		sheet.add_child(tint)
		var part := EnemyPart.new()
		for field: String in ["shape","color","rim","hot","points","length","width","width_end","radius","outlined","enrage_only","enrage_grow","tone_exempt","in_silhouette"]:
			part.set(field,tile.part.get(field))
		part.show_behind_parent = false
		part.position = tile.atlas - tile.origin*SCALE
		part.rotation = 0.0
		part.scale = Vector2.ONE*SCALE
		part._lit_side = float(tile.side)
		tint.add_child(part)
	await process_frame
	await RenderingServer.frame_post_draw
	var img := sheet.get_texture().get_image()
	if not required(img != null and not img.is_empty(),"empty rendered atlas"): return
	img.convert(Image.FORMAT_RGBA8)
	var raw := img.get_data()
	var premultiplication := img.get_pixel(1,1)
	if not required(premultiplication.a > 0.45 and premultiplication.a < 0.55,"alpha probe failed"): return
	var premultiplied := premultiplication.r < 0.75
	if premultiplied:
		for i: int in range(0, raw.size(), 4):
			var alpha: int = raw[i+3]
			if alpha > 0 and alpha < 255:
				for rgb: int in range(3):
					raw[i+rgb] = mini(255,roundi(float(raw[i+rgb])*255.0/alpha))
		img = Image.create_from_data(WIDTH,height,false,Image.FORMAT_RGBA8,raw)
	img.fill_rect(Rect2i(0,0,4,4),Color(0,0,0,0))
	img.fix_alpha_edges()
	if not required(img.save_png(ROOT+"grunt_parts.png") == OK,"PNG save failed"): return
	var manifest := Atlas.Manifest.new()
	manifest.source_scene = "res://game/presentation/enemies/scenes/grunt.tscn"
	manifest.bake_scale = SCALE
	manifest.atlas_size = img.get_size()
	manifest.parts = entries
	if not required(ResourceSaver.save(manifest,ROOT+"manifest.tres") == OK,"manifest save failed"): return
	print("GRUNT_BAKE_OK tiles=",tiles.size()," png=",img.get_size()," premult_corrected=",premultiplied)
	author.free()
	quit()
