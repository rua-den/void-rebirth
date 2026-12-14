extends GutTest
## Preview harness smoke: the scene boots and drives a real EnemyLayer through the full lifecycle.

const SCENE: String = "res://tests/scenarios/V04/enemy_preview.tscn"


func test_preview_scene_loads_and_spawns_all_four_types() -> void:
	var scene := load(SCENE) as PackedScene
	assert_not_null(scene)
	var preview: Node = scene.instantiate()
	add_child_autofree(preview)
	await wait_frames(5)
	var layer: EnemyLayer = preview.call("layer")
	assert_eq(layer.live_count(), 4)
	var seen: Dictionary = {}
	for i in 4:
		seen[layer.view_for(ActorRef.create(1, i + 1)).profile_id] = true
	assert_eq(seen.size(), 4)
