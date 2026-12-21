class_name LoopDirectorState
extends RefCounted
## Detached typed values for the pure Loop Director transition function.

enum Mode { IDLE_MENU, CONQUEST, BOSS, RETRY_COUNTDOWN, FARM, BOSS_REMATCH, ADVANCE_BANNER, RIFT }
enum EventType { START, WAVE_COMPLETED, CONQUEST_COMPLETED, PLAYER_DIED, RETRY_TICK, BANNER_TICK, GO, FARM_CYCLE_COMPLETED, RETURN_TO_MENU, BOSS_REMATCH, CHECKPOINT_FAILED, PAUSE }

class Event:
	var type: EventType
	var area_id: StringName = &""
	var wave: int = 0
	var tick_count: int = 0
	var selected_area: StringName = &""
	var farm: bool = false
	var level: int = 1
	func _init(p_type: EventType) -> void: type = p_type
	static func start(area: StringName, choose_farm: bool = false, p_level: int = 1) -> Event:
		var value := Event.new(EventType.START); value.selected_area = area; value.farm = choose_farm; value.level = p_level; return value
	static func event(p_type: EventType, p_area: StringName = &"", p_wave: int = 0) -> Event:
		var value := Event.new(p_type); value.area_id = p_area; value.wave = p_wave; return value
	static func ticks(p_type: EventType, count: int = 1) -> Event:
		var value := Event.new(p_type); value.tick_count = maxi(0, count); return value

class Effect:
	## Data-only requests; WP07b maps these to lifecycle commands.
	var kind: StringName
	var area_id: StringName = &""
	var target_area_id: StringName = &""
	var wave: int = 0
	var cycle: int = 0
	var tick_count: int = 0
	var hint_id: StringName = &""
	var ticks: int = 0
	func _init(p_kind: StringName) -> void: kind = p_kind

class Result:
	var state
	var effects: Array[Effect] = []
	var accepted: bool = false
	var reason: StringName = &""

var mode: Mode = Mode.IDLE_MENU
var area_id: StringName = &""
var wave: int = 0
var cycle: int = 0
var death_streak: int = 0
var retry_count: int = 0
var retry_ticks_left: int = 0
var banner_from: StringName = &""
var banner_to: StringName = &""
var banner_ticks_left: int = 0
var banner_go_requested: bool = false
var paused: bool = false
var resume_on_launch: bool = false

func copy():
	var value = get_script().new()
	for property in ["mode", "area_id", "wave", "cycle", "death_streak", "retry_count", "retry_ticks_left", "banner_from", "banner_to", "banner_ticks_left", "banner_go_requested", "paused", "resume_on_launch"]:
		value.set(property, get(property))
	return value

func is_running() -> bool:
	return mode in [Mode.CONQUEST, Mode.BOSS, Mode.FARM, Mode.BOSS_REMATCH, Mode.ADVANCE_BANNER, Mode.RIFT]

func mode_name() -> StringName:
	return [&"IDLE_MENU", &"CONQUEST", &"BOSS", &"RETRY_COUNTDOWN", &"FARM", &"BOSS_REMATCH", &"ADVANCE_BANNER", &"RIFT"][mode]

func to_dict() -> Dictionary:
	return {"mode": mode_name(), "area_id": String(area_id), "wave": wave, "cycle": cycle, "death_streak": death_streak, "retry_count": retry_count, "banner_from": String(banner_from), "banner_to": String(banner_to), "banner_ticks_left": banner_ticks_left, "resume_on_launch": resume_on_launch}
