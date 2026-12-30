class_name AudioDirector
extends Node
## V14 presentation audio. Purely cosmetic: consumes the same resolved combat rows and published
## events as FxLayer (see fx_layer.gd header for the row / event contracts, mirrored here) and
## turns them into cues and music from AudioCatalog (AudioSynth covers a missing file). It never reads or writes simulation state,
## never touches Engine.time_scale and uses no global RNG (own seeded RandomNumberGenerator).
## Rows carry positions but audio is non-positional, so a missing anchor never suppresses a cue.
##
## Voices: a fixed pool of AudioStreamPlayer nodes with logical bookkeeping (age / duration), so
## everything is testable without a playing device (headless dummy driver). The cap shrinks with
## speed (14 / 10 / 6 at 1x / 2x / 4x); when full, the oldest voice of the lowest priority that is
## not above the newcomer is stolen, otherwise the newcomer is dropped. At 2x/4x cues are also
## quieter, per-batch capped and gap-limited so fast play never becomes a wall of noise.
## Buses Master/Sfx/Music are created at runtime; volume/mute act on them; nothing is persisted.

const BUS_MASTER: StringName = &"Master"
const BUS_SFX: StringName = &"Sfx"
const BUS_MUSIC: StringName = &"Music"
const POOL_SIZE: int = 14
const SEEN_CAP: int = 1024
const LOG_CAP: int = 64
const MAX_FRAME_DELTA: float = 0.1
const BATCH_ROWS: int = 32
const BATCH_ROWS_4X: int = 12
const MUSIC_FADE_SECONDS: float = 1.0
## Tracks are mastered to -17 LUFS; this keeps them clearly audible under the effects.
const MUSIC_DB: float = -4.0
const PAUSED_MUSIC_DB: float = -10.0
const DUCK_MUSIC_DB: float = -14.0
const DEFAULT_AREA: StringName = &"area_01"
const SEED: int = 14014
const MODE_MENU: StringName = &"menu"
const MODE_COMBAT: StringName = &"combat"

const _UI_KINDS: Array[StringName] = [&"click", &"focus", &"confirm"]
## UI-style cues outside any run scope: "rare" is a rare find (an opened chest).
const _RARE_KIND: StringName = &"rare"

class _Voice:
	extends RefCounted
	var player: AudioStreamPlayer
	var active: bool = false
	var cue: StringName = &""
	var age: float = 0.0
	var duration: float = 0.0
	var priority: int = 0
	var serial: int = 0
	var ui: bool = false

var _voices: Array[_Voice] = []
## The dummy driver plays nothing, and quitting while a track runs on it reports a leak.
var _has_device: bool = AudioServer.get_driver_name() != "Dummy"
var _music_players: Dictionary = {}
var _music_levels: Dictionary = {}
var _area: StringName = DEFAULT_AREA
var _boss_music: bool = false
var _defeated: bool = false
## One victory fanfare per run: later boss kills (farm cycles) keep the music going.
var _fanfare_done: bool = false
var _stinger: StringName = &""
var _stinger_left: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _paused: bool = false
var _speed: int = 1
var _clock: float = 0.0
var _serial: int = 0
var _mode: StringName = &""
var _master: float = 1.0
var _sfx: float = 1.0
var _music: float = 1.0
var _muted: bool = false
var _last_start: Dictionary = {}
var _variant: Dictionary = {}
var _streams: Dictionary = {}
var _seen: Dictionary = {}
var _seen_order: Array[String] = []
var _scope_valid: bool = false
var _scope_locked: bool = false
var _scope_generation: int = 0
var _scope_character: String = ""
var _scope_attempt: int = 0
var _player_id: int = -1
var _player_class: StringName = &""
var _boss_id: int = -1
var _log: Array[Dictionary] = []
var _batch_cues: Dictionary = {}
var _stat_played: int = 0
var _stat_stolen: int = 0
var _stat_dropped: int = 0
var _stat_duplicates: int = 0
var _stat_throttled: int = 0
var _stat_paused: int = 0


func _init() -> void:
	_rng.seed = SEED
	ensure_buses()
	for i: int in POOL_SIZE:
		var voice := _Voice.new()
		voice.player = AudioStreamPlayer.new()
		voice.player.bus = BUS_SFX
		add_child(voice.player)
		_voices.append(voice)
	for track: StringName in AudioCatalog.MUSIC:
		var player := AudioStreamPlayer.new()
		player.bus = BUS_MUSIC
		player.stream = AudioCatalog.music_stream(track)
		player.volume_db = -80.0
		add_child(player)
		_music_players[track] = player
		_music_levels[track] = 0.0
	for cue: StringName in AudioCatalog.SFX:
		var variants: Array[AudioStream] = []
		for index: int in int(AudioCatalog.SFX[cue]["variants"]):
			variants.append(AudioCatalog.sfx_stream(cue, index))
		_streams[cue] = variants
	_apply_bus_state()


func _process(delta: float) -> void:
	advance(delta)


func _exit_tree() -> void:
	_stop_all_players()


# --- buses and volume --------------------------------------------------------------------

## Creates Sfx and Music buses (sent to Master) if missing. Idempotent; never edits project.godot.
static func ensure_buses() -> void:
	for bus: StringName in [BUS_SFX, BUS_MUSIC]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var idx: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus)
			AudioServer.set_bus_send(idx, BUS_MASTER)


func set_master_volume(linear: float) -> void:
	_master = clampf(linear, 0.0, 1.0)
	_apply_bus_state()


func set_sfx_volume(linear: float) -> void:
	_sfx = clampf(linear, 0.0, 1.0)
	_apply_bus_state()


func set_music_volume(linear: float) -> void:
	_music = clampf(linear, 0.0, 1.0)
	_apply_bus_state()


func set_muted(muted: bool) -> void:
	_muted = muted
	_apply_bus_state()


func is_muted() -> bool:
	return _muted


func master_volume() -> float:
	return _master


func sfx_volume() -> float:
	return _sfx


func music_volume() -> float:
	return _music


## Actual AudioServer bus volume in dB (truthful read-back for settings labels and tests).
func bus_volume_db(bus: StringName) -> float:
	var idx: int = AudioServer.get_bus_index(bus)
	return AudioServer.get_bus_volume_db(idx) if idx >= 0 else NAN


func is_bus_muted(bus: StringName) -> bool:
	var idx: int = AudioServer.get_bus_index(bus)
	return AudioServer.is_bus_mute(idx) if idx >= 0 else false


func _apply_bus_state() -> void:
	var levels: Dictionary = {BUS_MASTER: _master, BUS_SFX: _sfx, BUS_MUSIC: _music}
	for bus: StringName in levels:
		var idx: int = AudioServer.get_bus_index(bus)
		if idx >= 0:
			AudioServer.set_bus_volume_db(idx, -80.0 if float(levels[bus]) <= 0.0 else linear_to_db(float(levels[bus])))
	var master_idx: int = AudioServer.get_bus_index(BUS_MASTER)
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, _muted)


# --- binding, scope, clock -----------------------------------------------------------------

## Tells the director which actor is the local player and its class (rows carry no class).
## Cleared by clear(); rebind after each stop/retry/class change.
func bind_player(actor_id: int, class_id: StringName) -> void:
	_player_id = actor_id
	_player_class = class_id


## A bound boss also switches combat music to the boss track until it dies or clear().
func bind_boss(actor_id: int) -> void:
	_boss_id = actor_id
	_boss_music = actor_id >= 0


## Selects the combat track. Unknown areas use the first one.
func set_area(area_id: StringName) -> void:
	_area = AudioCatalog.AREA_MUSIC.get(area_id, DEFAULT_AREA)


## Optional hard scope: rows/events of any other (generation, character, attempt) are dropped.
func set_scope(generation: int, character_id: StringName, attempt_id: int) -> void:
	if _scope_valid and not _scope_matches(generation, String(character_id), attempt_id):
		_purge_voices()
	_adopt_scope(generation, String(character_id), attempt_id)
	_scope_locked = true


## Stop/retry/class-change purge: no voice, dedupe key, binding or scope survives, and the
## seeded RNG restarts so a replay sounds identical. Mode, area and volumes are kept; a victory
## stinger may finish across the run boundary it caused.
func clear() -> void:
	_purge_voices()
	_scope_valid = false
	_scope_locked = false
	_player_id = -1
	_player_class = &""
	_boss_id = -1
	_boss_music = false
	_defeated = false
	if _stinger == &"defeat":
		_stop_stinger()
	_last_start.clear()
	_variant.clear()
	_log.clear()
	_serial = 0
	_rng.seed = SEED
	_stat_played = 0
	_stat_stolen = 0
	_stat_dropped = 0
	_stat_duplicates = 0
	_stat_throttled = 0
	_stat_paused = 0


## Presentation is hidden, not the game clock. Purge only transient combat
## cues; preserve volume, mode and current music preference.
func quiet_combat_presentation() -> void:
	_purge_voices()
	_stop_stinger()


## Pause freezes simulation cues in place and drops new ones; speed trims loudness, polyphony and rate.
func set_presentation_clock(paused: bool, speed: int) -> void:
	_paused = paused
	_speed = clampi(speed, 1, 4)
	for voice: _Voice in _voices:
		if voice.active and not voice.ui:
			voice.player.stream_paused = paused


func set_scene_mode(mode: StringName) -> void:
	if mode != MODE_MENU and mode != MODE_COMBAT:
		return
	_mode = mode
	if mode == MODE_MENU:
		_boss_music = false
		_defeated = false


func scene_mode() -> StringName:
	return _mode


# --- public cue API ------------------------------------------------------------------------

## Applies resolved combat rows; returns how many were accepted (not duplicate/foreign/malformed).
func apply_events(rows: Array[Dictionary]) -> int:
	_batch_cues.clear()
	var budget: int = BATCH_ROWS_4X if _speed >= 4 else BATCH_ROWS
	var accepted: int = 0
	for pass_index: int in 2:
		for row: Dictionary in rows:
			var is_death: bool = _row_type(row) == SimEvent.ACTOR_DIED
			if is_death != (pass_index == 0):
				continue
			if _admit_row(row) == 0:
				continue
			accepted += 1
			if _paused:
				_stat_paused += 1
				continue
			if budget <= 0:
				_stat_dropped += 1
				continue
			budget -= 1
			if is_death:
				_cue_death(row)
			else:
				_cue_hit(row)
	return accepted


## Applies one published event (enemy_reward / boss_enraged / level_up). Returns cues started.
func apply_reward(event: Dictionary) -> int:
	var type: String = String(event.get("type", ""))
	if type != "enemy_reward" and type != "level_up" and type != "boss_enraged":
		return 0
	if not (event.has("attempt_id") and event.has("session_generation") and event.has("character_id")):
		return 0
	var generation: int = int(event["session_generation"])
	var character: String = String(event["character_id"])
	var attempt: int = int(event["attempt_id"])
	if not _admit_scope(generation, character, attempt):
		return 0
	var key: String
	match type:
		"enemy_reward":
			key = "r:%d:%s:%d:%s" % [generation, character, attempt, String(event.get("spawn_id", ""))]
		"level_up":
			key = "l:%d:%s:%d:%d" % [generation, character, attempt, int(event.get("level", 0))]
		_:
			key = "c:%d:%s:%d:%d" % [generation, character, attempt, int(event.get("event_id", 0))]
	if _seen.has(key):
		_stat_duplicates += 1
		return 0
	_remember(key)
	if _paused:
		_stat_paused += 1
		return 0
	_batch_cues.clear()
	var started: int = 0
	match type:
		"enemy_reward":
			if int(event.get("exp", 0)) > 0 and _start(&"exp_chime", "reward"):
				started += 1
			if String(event.get("loot_status", "")) == "admitted" and _start(&"loot_chime", "reward"):
				started += 1
		"level_up":
			started += 1 if _start(&"level_up", "reward") else 0
		_:
			started += 1 if _start(&"boss_enrage", "reward") else 0
	return started


## Frontier warnings use the same event scope, pause and voice budget as skill cues.
const WARNING_CUES := {
	FrontierCombatContent.SIGIL: [&"glyph", 1.20],
	FrontierCombatContent.HART_SHELTER: [&"arcane_nova", 0.90],
	FrontierCombatContent.LAMENT: [&"arcane_nova", 0.75],
	FrontierCombatContent.PHASER_BLINK: [&"mage_bolt", 1.22],
	FrontierCombatContent.HERALD_BLINK: [&"mage_bolt", 1.12],
	FrontierCombatContent.COLLAPSE: [&"boss_enrage", 0.72],
}

## Starts the cast cue of the local player or an authored hostile warning.
## Returns true if a voice started.
func apply_action(row: Dictionary) -> bool:
	if _row_type(row) != SimEvent.ACTION_STARTED or not row.has("action_def_id"):
		return false
	var action := StringName(row["action_def_id"])
	var actor := int(row.get("actor_id", -1))
	var warning: Array = WARNING_CUES.get(action, [])
	var cue: StringName = AudioCatalog.SKILL_CUES.get(action, &"") if warning.is_empty() else warning[0]
	if cue == &"" or _player_id < 0 or actor < 0 or (actor == _player_id) != warning.is_empty():
		return false
	for field: String in ["generation", "attempt_id", "character_id", "event_id"]:
		if not row.has(field):
			return false
	var generation: int = int(row["generation"])
	var character: String = String(row["character_id"])
	var attempt: int = int(row["attempt_id"])
	if not _admit_scope(generation, character, attempt):
		return false
	var key: String = "s:%d:%s:%d:%d" % [generation, character, attempt, int(row["event_id"])]
	if _seen.has(key):
		_stat_duplicates += 1
		return false
	_remember(key)
	if _paused:
		_stat_paused += 1
		return false
	_batch_cues.clear()
	if not warning.is_empty():
		return _start(cue, "warning", false, warning[1], -3.0)
	return _start(cue, "skill")


## UI feedback: `click`, `focus`, `confirm` or `rare`. Works while paused and outside any run scope.
## Returns true if a voice started.
func play_ui(kind: StringName) -> bool:
	if kind == _RARE_KIND:
		return _start(&"loot_rare", "ui", true)
	if not _UI_KINDS.has(kind):
		return false
	return _start(StringName("ui_" + String(kind)), "ui", true)


## Advances logical voice lifetimes and ambient fades by `delta` real seconds (clamped).
func advance(delta: float) -> void:
	var dt: float = minf(maxf(delta, 0.0), MAX_FRAME_DELTA)
	if not _paused:
		_clock += dt
	for voice: _Voice in _voices:
		if not voice.active or (_paused and not voice.ui):
			continue
		voice.age += dt
		if voice.age >= voice.duration:
			_release(voice)
	_update_music(dt)


# --- diagnostics ---------------------------------------------------------------------------

func live_voices() -> int:
	var n: int = 0
	for voice: _Voice in _voices:
		if voice.active:
			n += 1
	return n


func voice_cap() -> int:
	match _speed:
		1:
			return POOL_SIZE
		2:
			return 10
	return 6


## Cue names of live voices, oldest first.
func live_cues() -> Array[StringName]:
	var live: Array[_Voice] = []
	for voice: _Voice in _voices:
		if voice.active:
			live.append(voice)
	live.sort_custom(func(a: _Voice, b: _Voice) -> bool: return a.serial < b.serial)
	var out: Array[StringName] = []
	for voice: _Voice in live:
		out.append(voice.cue)
	return out


## Bounded log of started cues (newest last): serial, cue, db, pitch, speed, source.
func recent_requests() -> Array[Dictionary]:
	return _log.duplicate()


## Fade levels (0..1): "combat" is the loudest of the area and boss tracks.
func ambient_state() -> Dictionary:
	var combat: float = 0.0
	for track: StringName in _music_levels:
		if AudioCatalog.MUSIC[track]["loop"] and track != MODE_MENU:
			combat = maxf(combat, float(_music_levels[track]))
	return {"mode": _mode, "menu": float(_music_levels[MODE_MENU]), "combat": combat,
		"track": music_track(), "stinger": _stinger}


## The loop that should be playing now; empty when silent.
func music_track() -> StringName:
	if _mode == MODE_MENU:
		return MODE_MENU
	if _mode != MODE_COMBAT or _defeated:
		return &""
	return &"boss" if _boss_music else _area


func stats() -> Dictionary:
	return {
		"live": live_voices(), "cap": voice_cap(), "played": _stat_played, "stolen": _stat_stolen,
		"dropped": _stat_dropped, "duplicates": _stat_duplicates, "throttled": _stat_throttled,
		"paused_drops": _stat_paused, "seen": _seen.size(), "speed": _speed, "paused": _paused,
	}


# --- admission (mirrors FxLayer) ----------------------------------------------------------

func _row_type(row: Dictionary) -> StringName:
	var raw: Variant = row.get("type", &"")
	if typeof(raw) != TYPE_STRING_NAME and typeof(raw) != TYPE_STRING:
		return &""
	return StringName(raw)


func _admit_row(row: Dictionary) -> int:
	var type: StringName = _row_type(row)
	if type != SimEvent.ATTACK_HIT and type != SimEvent.ACTOR_DIED:
		return 0
	for field: String in ["generation", "attempt_id", "character_id", "event_id", "actor_id"]:
		if not row.has(field):
			return 0
	if type == SimEvent.ATTACK_HIT and not row.has("target_id"):
		return 0
	var generation: int = int(row["generation"])
	var character: String = String(row["character_id"])
	var attempt: int = int(row["attempt_id"])
	if not _admit_scope(generation, character, attempt):
		return 0
	var key: String = "s:%d:%s:%d:%d" % [generation, character, attempt, int(row["event_id"])]
	if _seen.has(key):
		_stat_duplicates += 1
		return 0
	_remember(key)
	return 1


func _scope_matches(generation: int, character: String, attempt: int) -> bool:
	return generation == _scope_generation and character == _scope_character and attempt == _scope_attempt


func _adopt_scope(generation: int, character: String, attempt: int) -> void:
	_scope_valid = true
	_scope_generation = generation
	_scope_character = character
	_scope_attempt = attempt


func _admit_scope(generation: int, character: String, attempt: int) -> bool:
	if _scope_valid and _scope_matches(generation, character, attempt):
		return true
	if _scope_locked:
		return false
	if _scope_valid:
		_purge_voices()
	_adopt_scope(generation, character, attempt)
	return true


func _remember(key: String) -> void:
	_seen[key] = true
	_seen_order.append(key)
	while _seen_order.size() > SEEN_CAP:
		_seen.erase(_seen_order.pop_front())


# --- routing -------------------------------------------------------------------------------

func play_streak(count: int) -> bool:
	var step := [10, 25, 50, 100].find(count)
	if step < 0 or _paused:
		return false
	return _start(&"streak", "reward", false, 0.85 + 0.13 * step)


func _cue_hit(row: Dictionary) -> void:
	if row.get("burn_pulse", false) or row.get("delivery_kind", &"") == StatusDef.BURN:
		return
	if bool(row.get("typed", false)) and bool(row.get("mastery_secondary", false)):
		_start(&"hit_soft", "hit")
		return
	var actor_id: int = int(row["actor_id"])
	var target_id: int = int(row["target_id"])
	if _player_id < 0:
		_start(&"hit_soft", "hit")
	elif actor_id == _player_id:
		var cue: StringName = &"mage_bolt" if _player_class == &"mage" else &"sword_slash"
		if row.get("typed", false):
			# A resolved old flight retains its authored family even when the
			# live rig already holds a different weapon.
			var origin: Variant = row.get("origin_family_id")
			var family := StringName(origin) if origin is String or origin is StringName else &""
			cue = AudioCatalog.FAMILY_CUES.get(family, &"hit_soft")
			var action := StringName(str(row.get("action_def_id", "")))
			# A killing blow keeps its weapon sound; the death cue marks the kill.
			if AudioCatalog.HEAVY_ACTIONS.has(action):
				cue = &"heavy_hit"
		_start(cue, "hit")
		if row.get("critical", false):
			_start(&"crit", "critical")
	else:
		var boss: bool = _boss_id >= 0 and actor_id == _boss_id
		_start(&"claw", "hit", false, 0.8 if boss else 1.0, 2.0 if boss else 0.0)
		if target_id == _player_id:
			_start(&"player_hurt", "hit")


func _cue_death(row: Dictionary) -> void:
	var actor_id: int = int(row["actor_id"])
	if _player_id >= 0 and actor_id == _player_id:
		_start(&"player_down", "death")
		_defeated = true
		_play_stinger(&"defeat")
	elif _boss_id >= 0 and actor_id == _boss_id:
		_start(&"boss_death", "death")
		_boss_music = false
		if not _defeated and not _fanfare_done:
			_fanfare_done = true
			_play_stinger(&"victory")
	else:
		_start(&"enemy_death", "death")


func _batch_cap() -> int:
	match _speed:
		1:
			return 4
		2:
			return 3
	return 2


func _speed_trim_db() -> float:
	match _speed:
		1:
			return 0.0
		2:
			return -1.5
	return -4.5


## Starts one voice for `cue`. Returns false if throttled, dropped or unknown.
func _start(cue: StringName, source: String, ui: bool = false, pitch_base: float = 1.0, boost_db: float = 0.0) -> bool:
	if not AudioCatalog.SFX.has(cue):
		return false
	var spec: Dictionary = AudioCatalog.SFX[cue]
	var variants: Array[AudioStream] = _streams[cue]
	var turn: int = int(_variant.get(cue, 0))
	var stream: AudioStream = variants[turn % variants.size()]
	if stream == null:
		return false
	var priority: int = int(spec["prio"])
	if not ui:
		var batch: int = int(_batch_cues.get(cue, 0))
		if source != "reward" and batch >= _batch_cap():
			_stat_throttled += 1
			return false
		var gap: float = float(spec["gap"])
		if bool(spec["always"]):
			gap *= float(_speed)
		else:
			gap *= 0.0 if _speed <= 1 else float(_speed - 1)
		if gap > 0.0 and _last_start.has(cue) and _clock - float(_last_start[cue]) < gap:
			_stat_throttled += 1
			return false
		_batch_cues[cue] = batch + 1
	var slot: _Voice = _free_voice(_cap_for(ui))
	if slot == null:
		slot = _steal_candidate(priority)
		if slot == null:
			_stat_dropped += 1
			return false
		_release(slot)
		_stat_stolen += 1
	var pitch: float = pitch_base * (1.0 + _rng.randf_range(-0.04, 0.04))
	var db: float = float(spec["db"]) + boost_db + (0.0 if ui else _speed_trim_db()) + _rng.randf_range(-0.5, 0.5)
	slot.active = true
	slot.cue = cue
	slot.age = 0.0
	slot.duration = stream.get_length() / pitch
	slot.priority = priority
	slot.serial = _serial
	slot.ui = ui
	_serial += 1
	_variant[cue] = turn + 1
	_last_start[cue] = _clock
	_stat_played += 1
	_log.append({"serial": slot.serial, "cue": cue, "db": db, "pitch": pitch, "speed": _speed, "source": source})
	while _log.size() > LOG_CAP:
		_log.pop_front()
	slot.player.stream = stream
	slot.player.pitch_scale = pitch
	slot.player.volume_db = db
	slot.player.stream_paused = false
	if _has_device and slot.player.is_inside_tree():
		slot.player.play()
	return true


func _cap_for(ui: bool) -> int:
	return POOL_SIZE if ui else voice_cap()


## A free slot while live voices are under `cap`, else null.
func _free_voice(cap: int) -> _Voice:
	if live_voices() >= cap:
		return null
	for voice: _Voice in _voices:
		if not voice.active:
			return voice
	return null


## Oldest voice of the lowest priority not above `priority`; null if every voice outranks it.
func _steal_candidate(priority: int) -> _Voice:
	var best: _Voice = null
	for voice: _Voice in _voices:
		if not voice.active or voice.priority > priority:
			continue
		if best == null or voice.priority < best.priority or (voice.priority == best.priority and voice.serial < best.serial):
			best = voice
	return best


func _release(voice: _Voice) -> void:
	voice.active = false
	voice.cue = &""
	if voice.player.playing:
		voice.player.stop()
	voice.player.stream_paused = false


func _purge_voices() -> void:
	_fanfare_done = false
	for voice: _Voice in _voices:
		if voice.active:
			_release(voice)
	_seen.clear()
	_seen_order.clear()
	_batch_cues.clear()
	_last_start.clear()


func _stop_all_players() -> void:
	for voice: _Voice in _voices:
		if voice.player.playing:
			voice.player.stop()
	for track: StringName in _music_players:
		var player: AudioStreamPlayer = _music_players[track]
		if player.playing:
			player.stop()


func _play_stinger(track: StringName) -> void:
	_stop_stinger()
	var player: AudioStreamPlayer = _music_players[track]
	_stinger = track
	_stinger_left = player.stream.get_length()
	player.volume_db = 0.0
	if _has_device and player.is_inside_tree():
		player.play()


func _stop_stinger() -> void:
	if _stinger == &"":
		return
	var player: AudioStreamPlayer = _music_players[_stinger]
	if player.playing:
		player.stop()
	_stinger = &""
	_stinger_left = 0.0


## One player per loop: the wanted one fades in, the rest fade out and stop. A loop that stays
## wanted (between waves) is never restarted.
func _update_music(dt: float) -> void:
	if _stinger != &"":
		_stinger_left -= dt
		if _stinger_left <= 0.0:
			_stop_stinger()
	var wanted: StringName = music_track()
	var trim: float = (PAUSED_MUSIC_DB if _paused else 0.0) + (DUCK_MUSIC_DB if _stinger != &"" else 0.0)
	for track: StringName in _music_players:
		if not AudioCatalog.MUSIC[track]["loop"]:
			continue
		var level: float = move_toward(float(_music_levels[track]), 1.0 if track == wanted else 0.0, dt / MUSIC_FADE_SECONDS)
		_music_levels[track] = level
		var player: AudioStreamPlayer = _music_players[track]
		if level <= 0.001:
			if player.playing:
				player.stop()
			continue
		player.volume_db = MUSIC_DB + trim + linear_to_db(sin(level * PI * 0.5))
		if _has_device and not player.playing and player.is_inside_tree():
			player.play()
