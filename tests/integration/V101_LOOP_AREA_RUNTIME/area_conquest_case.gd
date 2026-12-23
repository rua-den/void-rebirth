extends GutTest
## Shared body of the whole-conquest runs. A conquest is split at wave 13 into two scripts so
## each stays inside the runner's 120 s script deadline; the second one resumes there, as a
## returning player does.

const Rig = preload("res://tests/integration/V101_LOOP_AREA_RUNTIME/area_rig.gd")
const RESUME_WAVE: int = 14

var _owns := false
var _rig: Rig


func after_each() -> void:
	if _rig != null:
		_rig.dispose()
		_rig = null
	if _owns:
		Rig.clean()
		_owns = false


## Waves `first`..13 or `first`..21 at `level`, starter weapon only, half STR half VIT.
## `milestones` are the EXT-72 ids this run must reach; their rewards share the wallet.
func _conquer(area_id: StringName, level: int, first: int, milestones: Array[String]) -> void:
	_owns = Rig.guard(self)
	if not _owns:
		return
	_rig = Rig.new(area_id, level, {&"str": 50, &"vit": 50}, 11, first)
	var gold := int(_rig.row()["wallet"]["gold"])
	var cogs := int(_rig.row()["wallet"]["cogs"])
	assert_eq(_rig.row()["collection"]["milestones"], [], "the rig starts with none")
	var finale := first == RESUME_WAVE
	_rig.run(60000, 0 if finale else RESUME_WAVE - 1)
	gut.p("AREA_RUN %s from=%d ticks=%d boss_ttk=%d lowest_hp=%d%% level %d->%s kills=%s errors=%s" % [area_id,
		first, _rig.session.host().tick(), -1 if not finale else _rig.conquest_tick - _rig.boss_spawn_tick,
		_rig.lowest_hp_pct, level, _rig.row().get("level"), _rig.kills, _rig.errors])
	assert_eq(_rig.errors, PackedStringArray())
	assert_false(_rig.director.is_failed(), "the player survives")
	assert_eq(_rig.wave_clear_ticks.size(), 22 - first if finale else RESUME_WAVE - 1)
	if finale:
		assert_gt(_rig.conquest_tick, 0, "boss cleared")
	_assert_kills(first, 20 if finale else RESUME_WAVE - 1, finale)
	assert_eq(_rig.row()["collection"]["milestones"], milestones)
	for id: String in milestones:
		gold += int(MilestoneCatalog.find(id)["gold"])
		cogs += int(MilestoneCatalog.find(id)["cogs"])
	_assert_rewards(gold, cogs, finale)


## Every scheduled enemy of the waves is killed once; the boss fight may add its own summons.
func _assert_kills(first: int, last: int, finale: bool) -> void:
	var scheduled := {}
	for wave: int in range(first, last + 1):
		for entry: WaveEntry in _rig.content.ordinary_entries(wave, 0):
			scheduled[entry.profile_id] = scheduled.get(entry.profile_id, 0) + 1
	var boss := _rig.content.area.boss_id
	var adds := {}
	if finale:
		scheduled[boss] = 1
		for phase: Dictionary in AreaBossContent.record(boss)["phases"]:
			if phase.has("adds"):
				adds[phase["adds"]["archetype_id"]] = phase["adds"]["count"]
	for id: StringName in scheduled:
		assert_between(_rig.kills.get(id, 0), scheduled[id], scheduled[id] + adds.get(id, 0), String(id))
	for id: StringName in _rig.kills:
		assert_true(scheduled.has(id), String(id))


func _assert_rewards(gold: int, cogs: int, finale: bool) -> void:
	var total_kills := 0
	for count: int in _rig.kills.values():
		total_kills += count
	assert_eq(_rig.rewards.size(), total_kills, "one receipt per rewarded death")
	assert_eq(_rig.duplicate_rewards, 0, "committed deaths cannot be claimed again")
	var paid_exp := 0
	var statuses := {}
	for receipt: Dictionary in _rig.rewards:
		paid_exp += receipt["exp"]
		gold += receipt["wallet_credit"]["gold"]
		cogs += receipt["wallet_credit"]["cogs"]
		statuses[receipt["loot_status"]] = statuses.get(receipt["loot_status"], 0) + 1
	var expected := 0
	for id: StringName in _rig.kills:
		var diag := ValidationResult.new()
		expected += _rig.kills[id] * LevelingService.exp_for_kill(_rig.content.leveling_table, id, 1, diag)
	assert_eq(paid_exp, expected, "area EXP for every kill")
	assert_eq([int(_rig.row()["wallet"]["gold"]), int(_rig.row()["wallet"]["cogs"])], [gold, cogs])
	var record := ProgressionRecord.create(_rig.start_level, 0)
	LevelingService.apply_exp(record, _rig.content.leveling_table, paid_exp)
	assert_eq([_rig.row()["level"], _rig.row()["exp"]], [record.level, record.exp_points])
	assert_gt(statuses.get(LootDelivery.STATUS_ADMITTED, 0), 0, str(statuses))
	if finale:
		assert_true(String(_rig.rewards.back()["loot_status"]) in [String(LootDelivery.STATUS_ADMITTED),
			String(LootDelivery.STATUS_REJECTED)], "boss equipment gate is 100%")
	gut.p("AREA_REWARDS xp_x100=%d gold=%d cogs=%d loot=%s" % [paid_exp, gold, cogs, statuses])
