extends SceneTree
## Render the live PlayerRig to the Warrior and Mage menu portraits (assets/characters/rig/*.png).
## Run under a graphical display:
##   godot --path . --script tools/visual/bake_rig_textures.gd

const DIRECTORY := "res://assets/characters/rig"
const PORTRAIT := Vector2i(320, 320)


func _initialize() -> void:
	call_deferred("_bake")


func _bake() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var viewport := SubViewport.new()
		viewport.world_2d = World2D.new()
		viewport.size = PORTRAIT
		viewport.transparent_bg = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var rig := PlayerRig.new()
		rig.configure(ActorRef.create(1, 1), class_id)
		rig.set_display_scale(3.2)
		rig.set_presentation_clock(true, 1)
		rig.position = Vector2(150, 283)
		viewport.add_child(rig)
		await process_frame
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		viewport.queue_free()
		if image.save_png("%s/%s.png" % [DIRECTORY, class_id]) != OK:
			quit(1)
			return
	quit(0)
