class_name LoopDirectorState
extends RefCounted
## Detached values exchanged by the pure Loop Director.

enum Mode { IDLE_MENU, CONQUEST, BOSS, RETRY_COUNTDOWN, FARM, BOSS_REMATCH, ADVANCE_BANNER }
enum EventType { START, WAVE_COMPLETED, CONQUEST_COMPLETED, PLAYER_DIED, RETRY_TICK, BANNER_TICK, GO, FARM_CYCLE_COMPLETED, RETURN_TO_MENU, BOSS_REMATCH, CHECKPOINT_FAILED, PAUSE, CONTINUE }

class Event:
	var type: EventType
	var area_id: StringName = &""
	var wave: int = 0
	var tick_count: int = 0
	var selected_area: StringName = &""
	var farm: bool = false
	## Zero means no fresh level fact; transition preserves the detached state level.
	var level: int = 0
	var confirmed_clear: bool = true
	var last_state: StringName = &""
	## Fresh progression snapshot supplied by the authoritative caller. Never mutated here.
	var progression: Dictionary = {}

	func _init(p_type: EventType) -> void:
		type = p_type

	static func start(area: StringName, choose_farm: bool = false, p_level: int = 1) -> Event:
		var value := Event.new(EventType.START)
		value.selected_area = area
		value.farm = choose_farm
		value.level = p_level
		return value

	static func event(p_type: EventType, p_area: StringName = &"", p_wave: int = 0) -> Event:
		var value := Event.new(p_type)
		value.area_id = p_area
		value.wave = p_wave
		return value

	static func continue_run(saved_state: StringName, area: StringName, p_level: int = 1) -> Event:
		var value := Event.new(EventType.CONTINUE)
		value.selected_area = area
		value.level = p_level
		value.last_state = saved_state
		return value

	static func ticks(p_type: EventType, count: int = 1) -> Event:
		var value := Event.new(p_type)
		value.tick_count = maxi(0, count)
		return value

	static func authoritative(p_area_facts: Dictionary, p_level: int) -> Event:
		var value := Event.new(EventType.CONQUEST_COMPLETED)
		value.progression = p_area_facts.duplicate(true)
		value.level = p_level
		return value

class Effect:
	## Requests only. WP07b maps these to lifecycle commands.
	var kind: StringName
	var area_id: StringName = &""
	var target_area_id: StringName = &""
	var wave: int = 0
	var cycle: int = 0
	var hint_id: StringName = &""
	var ticks: int = 0

	func _init(p_kind: StringName) -> void:
		kind = p_kind

class Result:
	var state: LoopDirectorState
	var effects: Array[Effect] = []
	var accepted: bool = false
	var reason: StringName = &""

var mode: Mode = Mode.IDLE_MENU
var area_id: StringName = &""
var wave: int = 0
var cycle: int = 0
var death_streak: int = 0
var farm_death_streak: int = 0
var retry_count: int = 0
var retry_ticks_left: int = 0
var retry_farm: bool = false
var banner_from: StringName = &""
var banner_to: StringName = &""
var banner_ticks_left: int = 0
var banner_go_requested: bool = false
var banner_ready_emitted: bool = false
var hint_id: StringName = &""
var level: int = 1
var paused: bool = false
var resume_on_launch: bool = false
## Farm checkpoint to restore if the first checkpoint after an advance fails.
var checkpoint_farm_area: StringName = &""
var checkpoint_farm_cycle: int = 0
var checkpoint_after_clear: bool = false
var progression_facts: Dictionary = {}
var gate_became_eligible: bool = false

func copy() -> LoopDirectorState:
	var value := LoopDirectorState.new()
	value.mode = mode
	value.area_id = area_id
	value.wave = wave
	value.cycle = cycle
	value.death_streak = death_streak
	value.farm_death_streak = farm_death_streak
	value.retry_count = retry_count
	value.retry_ticks_left = retry_ticks_left
	value.retry_farm = retry_farm
	value.banner_from = banner_from
	value.banner_to = banner_to
	value.banner_ticks_left = banner_ticks_left
	value.banner_go_requested = banner_go_requested
	value.banner_ready_emitted = banner_ready_emitted
	value.hint_id = hint_id
	value.level = level
	value.paused = paused
	value.resume_on_launch = resume_on_launch
	value.checkpoint_farm_area = checkpoint_farm_area
	value.checkpoint_farm_cycle = checkpoint_farm_cycle
	value.checkpoint_after_clear = checkpoint_after_clear
	value.progression_facts = progression_facts.duplicate(true)
	value.gate_became_eligible = gate_became_eligible
	return value

func is_running() -> bool:
	return mode in [Mode.CONQUEST, Mode.BOSS, Mode.FARM, Mode.BOSS_REMATCH, Mode.ADVANCE_BANNER]

func mode_name() -> StringName:
	return [&"IDLE_MENU", &"CONQUEST", &"BOSS", &"RETRY_COUNTDOWN", &"FARM", &"BOSS_REMATCH", &"ADVANCE_BANNER"][mode]

func to_dict() -> Dictionary:
	return {"mode": mode_name(), "area_id": String(area_id), "wave": wave, "cycle": cycle, "death_streak": death_streak, "farm_death_streak": farm_death_streak, "retry_count": retry_count, "retry_ticks_left": retry_ticks_left, "banner_from": String(banner_from), "banner_to": String(banner_to), "banner_ticks_left": banner_ticks_left, "banner_go_requested": banner_go_requested, "hint_id": String(hint_id), "level": level, "resume_on_launch": resume_on_launch}
