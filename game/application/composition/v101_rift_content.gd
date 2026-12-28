extends AreaRunContent
## Ten waves per chapter keep bounded spawn scopes, scripted summons and the player
## in the same combat session. Each wave uses its authored base exactly once.
const Rules = preload("res://game/application/composition/v101_rift.gd")

var row: Dictionary
var floor_id: int
var serial: int
var buffs: Dictionary
var first: int


func _init(character: Dictionary, start: int) -> void:
	row = character
	first = start
	floor_id = start
	serial = int(row.rift.runs)
	_catalog = AreaCatalog.shared()
	area = _catalog.find(&"area_08")
	enemy_builder = _spawn
	repeating_chapters = true


func final_wave(_requested: int) -> int:
	return 10


func enemy_cap_override() -> int:
	return 14


func heal_pct() -> int:
	return 30


func entries(run: ConquestRun, _rng: RandomNumberGenerator) -> Array[WaveEntry]:
	floor_id = first + run.cycle * 10 + run.wave - 1
	buffs = Rules.modifiers(row, floor_id)
	if run.is_boss_wave():
		area = _catalog.find(Rules.boss_area(row, floor_id))
		var boss := boss_entries(run.wave)
		boss[0].spawn_id = StringName("w%dc%dboss" % [run.wave, run.cycle])
		return boss
	area = _catalog.find(&"area_08")
	var wave := WaveSchedule.build_interleaved(_catalog.wave_counts(area.id, 20),
		_catalog.wave_order(area.id), run.wave, run.cycle)
	for entry: WaveEntry in wave:
		entry.scale_wave = 1
	return wave


func phase_rows(id: StringName, _wave: int, enraged: bool,
		diag: ValidationResult) -> Array[TypedStatContribution]:
	if enraged:
		return V101W1BattleContent.enemy_phase_rows(id, 1, true, diag)
	return []


func _spawn(id: StringName, pos: Vector2, level: int) -> ActorSpawn:
	var spawn := V101W1BattleContent.enemy_spawn(id, pos, level) if is_stock() else (
		AreaBossContent.spawn(id, pos, level) if id == area.boss_id else EnemyArchetypeContent.spawn(area.id, id, pos, level))
	if spawn == null:
		return null
	var base := spawn.profile.base
	base.max_hp = Rules.scale(base.max_hp, floor_id, 600)
	base.physical_atk = Rules.scale(base.physical_atk, floor_id, 400)
	base.magic_atk = Rules.scale(base.magic_atk, floor_id, 400)
	if floor_id % 10 != 0:
		_apply(spawn)
	return spawn


func _apply(spawn: ActorSpawn) -> void:
	for affix: StringName in buffs:
		var potency := int(buffs[affix])
		var normal: ActionDef
		for action: ActionDef in spawn.action_definitions:
			if action.action_id == spawn.normal_action_id:
				normal = action
		match affix:
			EliteAffixes.HASTED:
				var movement := roundi(spawn.move_speed * EliteAffixes.HASTED_MOVE_BONUS_BPS * potency / 1e8)
				spawn.persistent_contributions.append(TypedStatContribution.create(&"rift_haste",
					StatRegistry.MOVE_SPEED, StatRegistry.FLAT, movement))
				var reduction := (10000 - EliteAffixes.HASTED_INTERVAL_BPS) * potency / 1e8
				var interval := maxi(1, floori(spawn.attack_interval_ticks * (1.0 - reduction)))
				spawn.attack_interval_ticks = interval
				normal.cooldown_ticks = interval
				normal.recovery_ticks = maxi(0, interval - normal.windup_ticks)
			EliteAffixes.ARMORED:
				var defense := roundi((EliteAffixes.ARMORED_BASE_DEF + area.def_add) * potency / 10000.0)
				for stat: StringName in [StatRegistry.PHYSICAL_DEF, StatRegistry.MAGIC_DEF]:
					spawn.persistent_contributions.append(TypedStatContribution.create(&"rift_armor",
						stat, StatRegistry.FLAT, defense))
			EliteAffixes.VAMPIRIC:
				spawn.lifesteal_bps = mini(StatRegistry.BPS,
					roundi(EliteAffixes.VAMPIRIC_LIFESTEAL_BPS * potency / 10000.0))
			EliteAffixes.VOLATILE:
				spawn.death_action = EliteAffixes.death_action(affix, normal)
				spawn.death_action.coefficient_bps = mini(DamageRequest.MAX_COEFFICIENT_BPS,
					roundi(EliteAffixes.VOLATILE_COEFFICIENT_BPS * potency / 10000.0))
