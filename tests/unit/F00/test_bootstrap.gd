extends GutTest


func test_main_scene_loads_bootstrap_title() -> void:
	var scene_path: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	assert_true(ResourceLoader.exists(scene_path), "The configured main scene must exist.")
	if not ResourceLoader.exists(scene_path):
		return
	var packed_scene: PackedScene = load(scene_path) as PackedScene
	assert_not_null(packed_scene, "The main scene must load as a PackedScene.")
	if packed_scene == null:
		return
	var scene: Node = autofree(packed_scene.instantiate())
	assert_true(scene is Control, "The startup fixture must instantiate a UI root.")
	var title: Label = scene.get_node_or_null("Content/Stack/Title") as Label
	assert_not_null(title, "The visible bootstrap title must exist.")
	if title != null:
		assert_eq(title.text, "VOID REBIRTH", "The fixture must show the expected project title.")
	# Keep the instance outside the tree: _ready's automatic exit belongs to smoke execution.


func test_compatibility_renderer_is_selected() -> void:
	assert_eq(
		str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")),
		"gl_compatibility",
		"The desktop project renderer must match the approved Compatibility choice."
	)
	assert_eq(
		str(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile", "")),
		"gl_compatibility",
		"The mobile override must not silently select a different renderer."
	)
