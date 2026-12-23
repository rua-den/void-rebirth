extends RefCounted
## The live call order over WorldSelectionService, ConquestDirector and AreaRunContent: select,
## start or farm, session with the area's builder, launch, record, leave. The player cannot
## attack; enemies and the player are felled by direct HP loss so a whole loop stays fast.

var catalog := AreaCatalog.live()
var state: WorldProgressionState
var service: WorldSelectionService
var session: CombatSession
var director: ConquestDirector
var player: ActorRef
var level := 1
var attempt := 0
var errors: PackedStringArray = []
var cleared_waves: Array[int] = []
var conquests: Array[StringName] = []
var rejected: Array[int] = []


func _init(block: Dictionary = WorldProgressionState.initial_wire()) -> void:
	state = WorldSelectionService.state_from_block(block, catalog)
	service = WorldSelectionService.new(catalog, state)


## select + start/farm + simulation + launch. Returns the service result.
func enter(area_id: StringName, farm: bool = false, start_wave: int = 0) -> WorldSelectionService.Result:
	service.set_character_level(level)
	var result := service.select(area_id)
	if result != WorldSelectionService.Result.OK:
		return result
	attempt += 1
	result = service.start_farm(attempt) if farm else service.start(attempt)
	if result != WorldSelectionService.Result.OK:
		return result
	session = CombatSession.new()
	director = ConquestDirector.new(session)
	director.report_error = func(message: String) -> void: errors.append(message)
	director.conquest_event.connect(_on_event)
	_open_session()
	if not service.launch(director, player, 7, start_wave):
		errors.append("launch refused")
	return result


func restart() -> void:
	attempt += 1
	_open_session()
	if not service.retry(director, player):
		errors.append("retry refused")


func leave() -> void:
	director.detach()
	session.dispose()
	service.stop_or_leave()


func _open_session() -> void:
	var content := service.run_content()
	var diag := ValidationResult.new()
	session.start(attempt, 7, diag, &"char_1", content.enemy_builder)
	var stats := StatBlock.create(1000000, 1, 0)
	stats.move_speed = 0.0
	stats.attack_speed = 10000
	stats.cast_speed = 10000
	stats.projectile_speed = 10000
	var action := ActionDef.new()
	action.action_id = &"rig_hit"
	action.origin_family_id = &"sword"
	action.cooldown_group = action.action_id
	action.range_units = 30.0
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"rig", &"w1", stats, StatBlock.new())
	spawn.definition_id = &"rig"
	spawn.character_id = &"char_1"
	spawn.team = Combatant.Team.PLAYER
	spawn.radius = 14.0
	spawn.action_definitions = [action]
	spawn.normal_action_id = action.action_id
	player = session.register_player(spawn, null, diag)


func _on_event(event: ConquestEvent) -> void:
	var result := service.record(event, level)
	if event.type == ConquestEvent.WAVE_COMPLETED:
		cleared_waves.append(event.wave)
		if result != WorldSelectionService.Result.OK:
			rejected.append(event.wave)
	elif event.type == ConquestEvent.CONQUEST_COMPLETED:
		if result == WorldSelectionService.Result.OK:
			conquests.append(event.area_id)


func _fell(actor: ActorRef, team_player: bool) -> void:
	var target := session.host().actor_state(actor)
	if target == null:
		return
	var from := actor if team_player else player
	var request := DamageRequest.create_v101(from, actor, StatBlock.create(1, 0, 0), DamageRequest.PHYSICAL, 10000)
	request.pre_defense_amount = target.hp() + target.final_stats().physical_def + 1
	request.source_position = session.snapshot().find(actor).actor.position
	request.victim_position = request.source_position
	target.apply_damage(request)


## Steps, felling enemies twice a second, until `done` or the budget; true when done.
func run(done: Callable, max_ticks: int = 30000) -> bool:
	for tick: int in max_ticks:
		if done.call():
			return true
		session.step()
		if tick % 30 == 29 and director.run.phase == ConquestRun.Phase.WAVE:
			for entry: CombatantSnapshot in session.snapshot().actors:
				if entry.team == Combatant.Team.ENEMY:
					_fell(entry.actor.actor, false)
	return done.call()


func kill_player() -> void:
	_fell(player, true)
	for tick: int in 5:
		session.step()
