extends GutTest
## EXT-05: Level 30 and a Quarry Colossus clear open the first promotion. A Warden clear on a
## new save does not. A save that already holds the Warden credit keeps it.

const HERO: StringName = &"char_1"


func _state() -> WorldProgressionState:
	var state := WorldProgressionState.initial()
	state.ensure_catalog(AreaCatalog.shared())
	return state


func _proof(state: WorldProgressionState) -> V101FirstAdvancement.FoundationCompletion:
	var wire := state.wire_snapshot(AreaCatalog.shared())
	assert_not_null(WorldProgressionState.from_wire_snapshot(wire, AreaCatalog.shared()), "valid saved world")
	return V101FirstAdvancement.from_durable_world(HERO, 1, wire, ValidationResult.new())


func _plan(state: WorldProgressionState, level: int) -> V101FirstAdvancement.Plan:
	var diag := ValidationResult.new()
	var points := AttributeAllocation.earned_for(level, AttributeAllocation.BASE)
	var ledger := AttributeAllocation.restore(level, AttributeAllocation.BASE, points,
		{"str": 0, "agi": 0, "vit": 0, "int": 0}, points, diag)
	var hero := V101FirstAdvancement.capture_character(HERO, 1, &"base", &"base",
		ProgressionRecord.create(level, 0), ledger, 0, diag)
	return V101FirstAdvancement.stage(hero, _proof(state), &"warrior", null, diag)


func _clear(state: WorldProgressionState, area: StringName) -> void:
	assert_true(state.record_boss_clear(area, AreaCatalog.shared().find(area).boss_wave, AreaCatalog.shared()))
	state.unlock_eligible(AreaCatalog.shared(), 30)


func test_only_the_area_03_boss_earns_the_credit() -> void:
	var state := _state()
	assert_null(_plan(state, 30), "no clear")
	_clear(state, &"area_01")
	assert_false(state.foundation_complete)
	assert_null(_plan(state, 30), "Warden only")
	_clear(state, &"area_02")
	assert_null(_plan(state, 30), "Mire Matron")
	_clear(state, &"area_03")
	assert_true(state.foundation_complete)
	assert_not_null(_plan(state, 30))
	assert_null(_plan(state, 29), "the level gate stays")


func test_a_saved_warden_credit_is_kept_and_a_later_clear_does_not_change_it() -> void:
	var state := _state()
	_clear(state, &"area_01")
	state.foundation_complete = true # As written by every build before EXT-05.
	assert_not_null(_plan(state, 30))
	_clear(state, &"area_01")
	assert_true(state.foundation_complete, "a rematch keeps the credit")
	_clear(state, &"area_02")
	_clear(state, &"area_03")
	assert_not_null(_plan(state, 30))


func test_the_area_01_view_follows_the_warden_clear_not_the_credit() -> void:
	var state := _state()
	_clear(state, &"area_01")
	var view := WorldProgressionState.legacy_view(state.wire_snapshot(AreaCatalog.shared()))
	assert_true(view["conquest_complete"], "Area 01 still farms after its boss")
	assert_eq(view["area_unlocks"], ["area_01", "area_02"])


func test_inconsistent_credit_is_rejected() -> void:
	var state := _state()
	state.foundation_complete = true
	assert_false(state.validate(AreaCatalog.shared()).is_valid(), "credit without any boss clear")
	state = _state()
	for area: StringName in [&"area_01", &"area_02", &"area_03"]:
		_clear(state, area)
	state.foundation_complete = false
	assert_false(state.validate(AreaCatalog.shared()).is_valid(), "Area 03 clear without its credit")
