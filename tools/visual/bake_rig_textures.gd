extends SceneTree
## Render the existing rig geometry to its runtime atlas and selection portraits.

const Parts = preload("res://game/presentation/characters/gear/stickman_parts.gd")
const DIRECTORY := "res://assets/characters/rig"


func _initialize() -> void:
	call_deferred("_bake")


func _bake() -> void:
	var size := Parts.ATLAS_CELL * Parts.ATLAS_RASTER_SCALE
	var rows := ceili(float(Parts.ATLAS_PARTS.size() * 2) / Parts.ATLAS_COLUMNS)
	var sheet := _make_viewport(Vector2i(Parts.ATLAS_COLUMNS * size, rows * size))
	var slots: Dictionary = {}
	for class_id: StringName in [&"warrior", &"mage"]:
		var portrait := _make_viewport(Vector2i(320, 320))
		var rig := StickmanRig.new()
		rig.configure(ActorRef.create(1, 1), class_id, false)
		rig.set_display_scale(3.2)
		rig.set_presentation_clock(true, 1)
		rig.position = Vector2(137 if class_id == &"warrior" else 177, 267)
		portrait.add_child(rig)
		await process_frame
		await RenderingServer.frame_post_draw
		var image := portrait.get_texture().get_image()
		if image.save_png("%s/%s.png" % [DIRECTORY, class_id]) != OK:
			quit(1)
			return
		for child: Node in rig.find_children("*", "Node2D", true, false):
			if not child is Parts.Glyph:
				continue
			var slot := Parts.atlas_slot(child.name, class_id)
			if slot < 0 or slots.has(slot):
				printerr("Invalid armor atlas slot for ", class_id, "/", child.name)
				quit(1)
				return
			slots[slot] = true
			var glyph := child as Node2D
			glyph.reparent(sheet, false)
			glyph.position = Parts.atlas_region(slot).position + Parts.ATLAS_ORIGIN * Parts.ATLAS_RASTER_SCALE
			glyph.rotation = 0.0
			glyph.scale = Vector2.ONE * Parts.ATLAS_RASTER_SCALE
		portrait.queue_free()
	if slots.size() != Parts.ATLAS_PARTS.size() * 2:
		printerr("Missing armor atlas parts")
		quit(1)
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var atlas := sheet.get_texture().get_image()
	if atlas.save_png(Parts.ATLAS_PATH) != OK:
		quit(1)
		return
	var layout: Array[Rect2] = []
	for slot: int in range(slots.size()):
		var cell := Rect2i(Parts.atlas_region(slot))
		var crop := atlas.get_region(cell).get_used_rect().grow(1)
		crop.position += cell.position
		crop = crop.intersection(cell)
		layout.append(Rect2(crop))
	var metadata := Resource.new()
	metadata.set_meta(&"regions", layout)
	quit(0 if ResourceSaver.save(metadata, Parts.ATLAS_LAYOUT) == OK else 1)


func _make_viewport(size: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	viewport.size = size
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	return viewport
