extends GutTest
## V05 hosting: ArenaView still drives the floor through the ArenaFloorArt adapter.


func test_arena_view_hosts_layered_environment_behind_actors() -> void:
	var view := ArenaView.new()
	add_child_autofree(view)
	var art: ArenaEnvironment
	for child: Node in view.get_children():
		if child is ArenaEnvironment:
			art = child as ArenaEnvironment
	assert_not_null(art, "ArenaView hosts an ArenaEnvironment")
	assert_true(art.show_behind_parent)
	assert_eq(art.bounds(), Rect2(-view.arena.half_extents, view.arena.half_extents * 2.0))
	assert_gt(art.layout().props.size(), 10)


func test_arena_definition_change_resizes_environment_without_moving_geometry() -> void:
	var view := ArenaView.new()
	add_child_autofree(view)
	var art: ArenaEnvironment
	for child: Node in view.get_children():
		if child is ArenaEnvironment:
			art = child as ArenaEnvironment
	var sig := art.layout_signature()
	var bigger := ArenaDefinition.fixture()
	bigger.half_extents = Vector2(700.0, 380.0)
	view.arena = bigger
	assert_ne(art.layout_signature(), sig)
	assert_eq(bigger.half_extents, Vector2(700.0, 380.0), "authoritative arena untouched")
	assert_eq(ArenaDefinition.fixture().half_extents, Vector2(600.0, 330.0))
	for p: EnvironmentLayout.Prop in art.layout().props:
		assert_false(p.rect.intersects(art.bounds()))


func test_every_spawn_edge_point_is_on_open_ground() -> void:
	var view := ArenaView.new()
	add_child_autofree(view)
	var art: ArenaEnvironment
	for child: Node in view.get_children():
		if child is ArenaEnvironment:
			art = child as ArenaEnvironment
	var h := view.arena.half_extents
	var points: Array[Vector2] = []
	for t: float in [0.0, 0.25, 0.5, 0.75, 0.999]:
		points.append(Vector2(lerpf(-h.x, h.x, t), -h.y))
		points.append(Vector2(lerpf(-h.x, h.x, t), h.y))
		points.append(Vector2(-h.x, lerpf(-h.y, h.y, t)))
		points.append(Vector2(h.x, lerpf(-h.y, h.y, t)))
	for pt: Vector2 in points:
		for p: EnvironmentLayout.Prop in art.layout().props + art.layout().front_props:
			assert_false(p.rect.has_point(pt), "no prop covers spawn point %s" % pt)
