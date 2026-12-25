extends GutTest
## P1-WP08: an elite is marked from its snapshot tag only: name, plate above the bar, and bars
## of neighbours keep clear of the plate.


func _entry(id: int, at: Vector2, affix: StringName) -> CombatantSnapshot:
	var entry := CombatantSnapshot.new()
	entry.actor = ActorSnapshot.create(ActorRef.create(1, id), &"spitter", ActorSnapshot.NO_CHARACTER,
		at, 50, 100, 55.0)
	entry.elite_affix = affix
	return entry


func test_only_the_tagged_enemy_gets_a_name_plate_and_neighbours_avoid_it() -> void:
	var layer := EnemyLayer.new()
	add_child_autofree(layer)
	var snapshot := SimulationSnapshot.new()
	snapshot.generation = 1
	snapshot.tick = 1
	snapshot.running = true
	snapshot.actors.append(_entry(2, Vector2.ZERO, &""))
	snapshot.actors.append(_entry(3, Vector2.ZERO, EliteAffixes.HASTED))
	snapshot.actors.append(_entry(4, Vector2(0, -20), &""))
	layer.render(snapshot)
	var elite := layer.view_for(ActorRef.create(1, 3))
	assert_eq(elite.elite_label(), "Hasted Spitter")
	assert_eq(layer.view_for(ActorRef.create(1, 2)).elite_label(), "")
	var bars := layer.bar_layout()
	var marked := bars.filter(func(item: Dictionary) -> bool: return item.has("elite"))
	assert_eq(marked.size(), 1)
	var plate: Rect2 = load("res://game/presentation/enemies/elite_mark.gd").plate_rect(
		marked[0]["rect"], marked[0]["label"])
	assert_lt(plate.end.y, (marked[0]["rect"] as Rect2).position.y)
	var last: Rect2 = bars[2]["rect"]
	assert_false(last.intersects(plate), "A later bar is not drawn through the name.")


func test_an_elite_plate_never_covers_an_earlier_neighbours_bar() -> void:
	var mark := load("res://game/presentation/enemies/elite_mark.gd")
	# The neighbour is drawn first and its bar sits where the elite's plate would go.
	for lift: float in [8.0, 16.0, 24.0, 32.0]:
		var layer := EnemyLayer.new()
		add_child_autofree(layer)
		var snapshot := SimulationSnapshot.new()
		snapshot.generation = 1
		snapshot.tick = 1
		snapshot.running = true
		snapshot.actors.append(_entry(2, Vector2(0, -lift), &""))
		snapshot.actors.append(_entry(3, Vector2.ZERO, EliteAffixes.HASTED))
		layer.render(snapshot)
		var bars := layer.bar_layout()
		var plate: Rect2 = mark.plate_rect(bars[1]["rect"], bars[1]["label"])
		var above: Rect2 = bars[0]["rect"]
		assert_false(plate.intersects(above), "plate over the bar %d above" % int(lift))
		assert_false((bars[1]["rect"] as Rect2).intersects(above), "bar over the bar %d above" % int(lift))


func test_ordinary_wave_miniboss_has_a_named_plate_without_an_elite_tag() -> void:
	var layer := EnemyLayer.new()
	add_child_autofree(layer)
	var encounter := SimulationSnapshot.new()
	encounter.generation = 1
	encounter.tick = 1
	encounter.running = true
	var warden := _entry(2, Vector2.ZERO, &"")
	warden.actor.definition_id = &"coal_warden"
	encounter.actors.append(warden)
	encounter.actors.append(_entry(3, Vector2.ZERO, &""))
	layer.render(encounter)
	var bars := layer.bar_layout()
	assert_eq(bars[0].get("label", ""), "Coal Warden")
	assert_false(bars[0].has("elite"))
	assert_false(bars[1].has("label"))
	assert_false(AreaCatalog.is_boss_id(&"coal_warden"), "A nameplate must not confer boss rewards.")
