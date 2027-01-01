class_name FxLayer
extends Node2D
## V09 combat feedback layer. Purely cosmetic: it consumes the facade's resolved combat rows and
## published reward/boss events, owns a bounded pool of effect records and draws them on two
## fixed child canvases (additive glow + normal shapes). It never reads or writes simulation
## state, never delays damage, never touches Engine.time_scale and uses no global RNG.
##
## Row contract (MvpGame._resolved_visual_events, read-only): type (attack_hit | actor_died),
## generation, attempt_id, character_id, event_id, tick, actor_id, actor_position?,
## actor_position_source?; ATTACK_HIT also target_id, formula_damage, target_position?,
## target_position_source?. Typed projectile release also carries detached admitted path and ticks.
## A position is used only if present; an effect that needs a missing anchor is omitted, never
## guessed. `*_position_source` (resolved_snapshot | last_known_snapshot)
## is accepted either way: last_known is exactly what lets a removed victim still burst.
##
## Published-event contract (MvpGame._publish_event), keys relied on:
##   enemy_reward : type, attempt_id, session_generation, character_id, spawn_id, loot_status,
##                  loot_template_id, loot_floor_id (present when the drop stayed on the floor).
##                  Its EXP is not floated (V101-D118); the HUD chips total it.
##   boss_enraged : type, attempt_id, session_generation, character_id, event_id
##   level_up     : PROPOSAL, not emitted by MvpGame today. type, attempt_id, session_generation,
##                  character_id, level (int, optional). Integration may publish it or call
##                  apply_reward with a locally built dictionary.
## These carry no positions; the caller passes an anchor, else the layer falls back to the last
## anchor seen in combat rows for the bound player (loot, level-up) or boss (enrage).

signal hit_flash_requested(actor_id: int, color: Color, intensity: float, duration: float)
signal shake_requested(amplitude: float, duration: float)

const CRIT_COLOR := Color(1.0, 0.47, 0.74)
const BURN_COLOR := Color(0.96, 0.58, 0.35)
const ActiveSkillArt = preload("res://game/presentation/fx/active_skill_art.gd")
const SkillFx = preload("res://game/presentation/fx/skill/skill_fx_layer.gd")
const ItemNames = preload("res://game/presentation/ui/shared/item_names.gd")
const EliteMark = preload("res://game/presentation/enemies/elite_mark.gd")
const ELITE_DEATH_TTL: float = 1.2
## Incoming hits flare smaller, so the player's silhouette stays readable under them.
## How far the player's ground light steps back while an enemy warning lies on the floor.
const YIELD_LIGHT: float = 0.38
const YIELD_RATE: float = 8.0
const KICK_GAP: float = 0.4
const KICK_TIME: float = 0.2
const INCOMING_HIT_SCALE: float = 0.7
## Charge colour of an active skill, by weapon family.
const _SKILL_COLORS: Dictionary = {&"sword": VoidTokens.GOLD_BRIGHT, &"rod": VoidTokens.MAGE_GLOW, &"spellbook": VoidTokens.MAGE_GLOW, &"wand": VoidTokens.MAGE_GLOW,
	&"slingshot": VoidTokens.LANTERN_AMBER, &"gloves": VoidTokens.LANTERN_AMBER, &"dagger": VoidTokens.ENEMY_EYE}

const _SHOT_COLORS: Dictionary = {&"bow": Color("e5db95"), &"crossbow": Color("a4e2ef"), &"slingshot": VoidTokens.LANTERN_AMBER, &"rod": VoidTokens.MAGE_GLOW, &"spellbook": VoidTokens.MAGE_GLOW, &"wand": VoidTokens.MAGE_GLOW}

const NO_ANCHOR: Vector2 = Vector2(INF, INF)
const POOL_SIZE: int = 96
## Highest position of a floating reward label; the arena view keeps it under the HUD.
var text_ceiling: float = -INF
const POOL_SIZE_4X: int = 48
const SEEN_CAP: int = 1024
const ANCHOR_CAP: int = 64
const BATCH_ROWS: int = 32
const BATCH_ROWS_4X: int = 12
const MAX_FRAME_DELTA: float = 0.1
const CHEST_LIFT: float = 42.0
## Used when no rig/enemy height is known (tests, headless layers without an ArenaView parent).
const DEFAULT_PLAYER_HEIGHT: float = 150.0
const CHEST_FRACTION: float = 0.52
## How far FxPainter.number_position lifts a number over its life.
const _NUMBER_RISE: float = 44.0
## Candidate (x, y) offsets for a new floating number, tried in order until one is free.
const _NUMBER_LANES: Array[Vector2] = [
	Vector2(0.0, 0.0), Vector2(-34.0, -8.0), Vector2(34.0, -8.0), Vector2(0.0, -24.0),
	Vector2(-38.0, -30.0), Vector2(38.0, -30.0), Vector2(0.0, -48.0), Vector2(-60.0, -18.0), Vector2(60.0, -18.0),
]
const FLASH_INTENSITY: float = 0.55
const FLASH_INTENSITY_REDUCED: float = 0.16
const _KIND_CAPS: Dictionary = {
	FxEffect.Kind.SLASH: 12, FxEffect.Kind.CLAW: 8, FxEffect.Kind.SPARK: 16, FxEffect.Kind.HIT_FLASH: 14,
	FxEffect.Kind.CAST: 8, FxEffect.Kind.BOLT: 8, FxEffect.Kind.ARCANE_IMPACT: 10, FxEffect.Kind.DEATH_BURST: 10,
	FxEffect.Kind.NUMBER: 24, FxEffect.Kind.TEXT: 10, FxEffect.Kind.LEVEL_RING: 2, FxEffect.Kind.ENRAGE_WAVE: 2,
	FxEffect.Kind.SKILL_CAST: 4,
}
const _TTL: Dictionary = {
	FxEffect.Kind.SLASH: 0.24, FxEffect.Kind.CLAW: 0.26, FxEffect.Kind.SPARK: 0.3, FxEffect.Kind.HIT_FLASH: 0.13,
	FxEffect.Kind.CAST: 0.24, FxEffect.Kind.BOLT: 0.2, FxEffect.Kind.ARCANE_IMPACT: 0.32, FxEffect.Kind.DEATH_BURST: 0.9,
	FxEffect.Kind.NUMBER: 0.8, FxEffect.Kind.TEXT: 1.2, FxEffect.Kind.LEVEL_RING: 1.0, FxEffect.Kind.ENRAGE_WAVE: 0.9,
	FxEffect.Kind.SKILL_CAST: 0.5,
}
const _TIER: Dictionary = {
	FxEffect.Kind.SPARK: 1, FxEffect.Kind.HIT_FLASH: 1, FxEffect.Kind.CAST: 1,
	FxEffect.Kind.SLASH: 2, FxEffect.Kind.CLAW: 2, FxEffect.Kind.BOLT: 2, FxEffect.Kind.ARCANE_IMPACT: 2, FxEffect.Kind.NUMBER: 2,
	FxEffect.Kind.SKILL_CAST: 2, FxEffect.Kind.TEXT: 3, FxEffect.Kind.DEATH_BURST: 4, FxEffect.Kind.LEVEL_RING: 5, FxEffect.Kind.ENRAGE_WAVE: 5,
}

## Floating numbers show formula damage for legacy, or applied damage for typed. False hides all.
var show_numbers: bool = true
## Height above the player's feet that its health bar reaches; 0 when there is none. The bar
## draws over numbers, so a number on the player starts above it.
var player_bar_top: float = 0.0

var _pool: Array[FxEffect] = []
var _glow: Node2D = Node2D.new()
## Batched burst shapes: above the light, below text and raster art.
var _debris: Node2D = Node2D.new()
var _shapes: Node2D = Node2D.new()
var _reduced: bool = false
var _paused: bool = false
var _speed: int = 1
var _serial: int = 0
var _clock: float = 0.0
var _shake_amp: float = 0.0
var _shake_left: float = 0.0
var _shake_total: float = 0.0
var _shake_axis: Vector2 = Vector2.DOWN
var _kick_wait: float = 0.0
var _warned: bool = false
var _yield: float = 0.0
## Whether the hit being applied may light its target up (see FlashGate).
var _hit_lights: bool = true
var _seen: Dictionary = {}
var _seen_order: Array[String] = []
var _anchors: Dictionary = {}
var _scope_valid: bool = false
var _scope_locked: bool = false
var _scope_generation: int = 0
var _scope_character: String = ""
var _scope_attempt: int = 0
var _player_id: int = -1
var _player_class: StringName = &""
var _boss_id: int = -1
var _stat_dropped: int = 0
var _stat_duplicates: int = 0
var _stat_omitted: int = 0
var _stat_evicted: int = 0
var _batch_numbers: Dictionary = {}
var _heights: Dictionary = {}
var _was_live: bool = false
var _draw_order: Array[FxEffect] = []
var _draw_order_dirty: bool = true
var _typed_flight_tick: int = -1
var _typed_bolts_possible: bool = false
var _skill_art := ActiveSkillArt.new()
## Ground outlines of the player's class areas. ArenaView moves this node below the bodies.
var _area_cues := ActiveSkillArt.AreaCues.new()
## The class skills' own effects; its floor plane travels with the area cues.
var _skill_fx := SkillFx.new()


func _init() -> void:
	z_index = 80
	for i: int in POOL_SIZE:
		_pool.append(FxEffect.new())
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = additive
	add_child(_skill_fx.body_plane)
	add_child(_glow)
	_debris.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_debris)
	add_child(_shapes)
	add_child(_area_cues)
	_area_cues.add_child(_skill_fx.floor_plane)
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_glow.draw.connect(_paint_pass.bind(_glow, true))
	_debris.draw.connect(_paint_debris)
	_shapes.draw.connect(_paint_pass.bind(_shapes, false))


func _process(delta: float) -> void:
	advance(delta)


# --- public API ------------------------------------------------------------------------------

## Tells the layer which actor is the local player (and its class) so melee, cast and enemy hits
## read differently. Rows carry no class, so without a binding every hit is a neutral spark.
## Cleared by clear(); rebind after each stop/retry/class change.
func bind_player(actor_id: int, class_id: StringName) -> void:
	_player_id = actor_id
	_player_class = class_id


func bind_boss(actor_id: int) -> void:
	_boss_id = actor_id


## Optional explicit visual height (feet to head top, layer pixels) for an actor. Without it the
## layer asks its parent for the rig / enemy view height, and finally falls back to fixed offsets.
func set_weapon_tier(tier: int) -> void:
	_skill_art.weapon_tier = 3 if tier >= 3 else 2


func set_actor_height(actor_id: int, height_px: float) -> void:
	if height_px > 1.0 and is_finite(height_px):
		_remember_height(actor_id, height_px)


## Optional hard scope: rows/events of any other (generation, character, attempt) are dropped.
## Without it the layer adopts the newest scope it sees and purges when that scope changes.
func set_scope(generation: int, character_id: StringName, attempt_id: int) -> void:
	if _scope_valid and not _scope_matches(generation, String(character_id), attempt_id):
		_purge_effects()
	_adopt_scope(generation, String(character_id), attempt_id)
	_scope_locked = true


## Stop/retry/class-change purge: no live effect, dedupe key, anchor, binding or scope survives.
func clear() -> void:
	_purge_effects()
	_anchors.clear()
	_scope_valid = false
	_scope_locked = false
	_player_id = -1
	_player_class = &""
	_boss_id = -1
	_heights.clear()
	_warned = false
	_yield = 0.0
	_apply_yield()
	_stat_dropped = 0
	_stat_duplicates = 0
	_stat_omitted = 0
	_stat_evicted = 0
	_request_redraw()


## Maps the presentation clock: paused freezes lifetimes; speed 4 halves the pool and batch
## budgets (coalescing) so cosmetics never queue behind a fast simulation.
func set_presentation_clock(paused: bool, speed: int) -> void:
	_paused = paused
	var next_speed: int = clampi(speed, 1, 4)
	if next_speed != _speed:
		_speed = next_speed
		_skill_fx.set_mode(_speed, _time_scale(), _reduced)
		_trim_to_budget()


## Reduced mode: no shake, hit flashes capped to a low luminance change, shorter glows, fewer particles.
func set_reduced_effects(enabled: bool) -> void:
	if _reduced == enabled:
		return
	_reduced = enabled
	_area_cues.reduced = enabled
	_skill_fx.set_mode(_speed, _time_scale(), _reduced)
	_area_cues.queue_redraw()
	if enabled:
		_shake_left = 0.0
	_trim_to_budget()
	_request_redraw()


func is_reduced() -> bool:
	return _reduced


## Applies resolved combat rows (including the player's active-skill starts); returns how many were accepted (not duplicate/foreign/malformed).
func apply_events(rows: Array[Dictionary]) -> int:
	_batch_numbers.clear()
	var budget: int = BATCH_ROWS_4X if _speed >= 4 else BATCH_ROWS
	var accepted: int = 0
	# Deaths first so a burst is never starved by a hit flood; row order is otherwise kept.
	for pass_index: int in 2:
		for row: Dictionary in rows:
			var type := _row_type(row)
			var is_death: bool = type == SimEvent.ACTOR_DIED
			if is_death != (pass_index == 0):
				continue
			var status: int = _admit_row(row)
			if status == 0:
				continue
			accepted += 1
			var flight_lift := NO_ANCHOR
			if type in [SimEvent.ATTACK_HIT, SimEvent.ACTION_MISSED] and _is_typed_projectile(row):
				flight_lift = _contact_flight_lift(int(row.get("action_instance_id", 0)), int(row.get("impact_index", 0)),
					bool(row.get("projectile_continues", false)))
			if type == SimEvent.ATTACK_HIT and bool(row.get("typed", false)) and int(row["actor_id"]) == _player_id and not _is_burn(row):
				_area_cues.pulse(_player_id, int(row.get("action_instance_id", 0)), int(row.get("tick", -1)),
					row.get("area_facing", Vector2.ZERO))
			if type == SimEvent.ACTION_MISSED:
				continue
			if budget <= 0:
				_stat_dropped += 1
				continue
			budget -= 1
			if type == SimEvent.ALLY_HEALED:
				var at: Vector2 = row["actor_position"]
				var label := _spawn(FxEffect.Kind.TEXT, at + Vector2(0, -_player_top() - 12))
				if label != null:
					label.text = "+%d HP" % row["healed_hp"]
					label.color = Color("92efce")
			elif is_death:
				_spawn_death(row)
			elif type == SimEvent.PROJECTILE_RELEASED:
				_spawn_typed_flight(row)
			elif type == SimEvent.ACTION_STARTED:
				_spawn_skill_cast(row)
			else:
				_spawn_hit(row, flight_lift)
	return accepted


## Applies one published event (enemy_reward / boss_enraged / level_up). `anchor` is a feet
## position in this layer's space; NO_ANCHOR selects the row-anchor fallback described above.
## Returns the number of effects spawned.
func apply_reward(event: Dictionary, anchor: Vector2 = NO_ANCHOR) -> int:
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
	var at: Vector2 = anchor
	if not at.is_finite():
		var fallback_id: int = _boss_id if type == "boss_enraged" else _player_id
		at = _anchors.get(fallback_id, NO_ANCHOR)
	if not at.is_finite():
		_stat_omitted += 1
		return 0
	match type:
		"enemy_reward":
			return _spawn_reward(event, at)
		"level_up":
			return _spawn_level_up(event, at)
	return _spawn_enrage(event, at)


## Advances lifetimes by `delta` seconds of presentation time. Called from _process; tests call
## it directly. No-op while paused. At 4x time runs 1.75x (not 4x) so effects stay readable.
func advance(delta: float) -> void:
	_skill_fx.gate.advance(delta)
	_kick_wait = maxf(0.0, _kick_wait - delta)
	if _paused:
		return
	var dt: float = minf(maxf(delta, 0.0), MAX_FRAME_DELTA) * _time_scale()
	_clock += dt
	_yield = move_toward(_yield, 1.0 if _warned else 0.0, dt * YIELD_RATE)
	_apply_yield()
	if _shake_left > 0.0:
		_shake_left = maxf(0.0, _shake_left - dt)
	var any_live: bool = false
	for e: FxEffect in _pool:
		if not e.active:
			continue
		if e.flight_launch_tick >= 0:
			any_live = true
			continue
		e.age += dt
		if e.age >= e.ttl:
			e.reset()
		else:
			any_live = true
	if any_live or _was_live:
		_request_redraw()
	_was_live = any_live


## While `active`, an enemy warning or zone is on the floor and must stay its clearest shape.
func yield_to_warnings(active: bool) -> void:
	_warned = active


func _apply_yield() -> void:
	_skill_fx.set_ground_light(lerpf(1.0, YIELD_LIGHT, _yield))
	_area_cues.self_modulate.a = lerpf(1.0, 0.6, _yield)


## The ground-cue canvas; its owner may place it elsewhere in the draw order.
func area_cue_layer() -> Node2D:
	return _area_cues


func area_cues() -> Array[ActiveSkillArt.AreaCue]:
	return _area_cues.active()


## V101-D79: keeps the local player's following cues under the displayed rig.
func follow_area_cues(at: Vector2) -> void:
	_area_cues.follow(_player_id, at)
	_skill_fx.follow(at)


## `now` is the resolved simulation tick plus optional interpolation.
func sample_area_cues(now: float) -> void:
	if not _paused:
		_area_cues.sample(now)
		_skill_fx.sample(now)


func cancel_area_cue(actor_id: int, sequence: int) -> void:
	_area_cues.cancel(actor_id, sequence)
	if actor_id == _player_id:
		_skill_fx.cancel(sequence)


func clear_area_cues() -> void:
	_area_cues.clear()
	_skill_fx.clear()


func skill_fx() -> SkillFx:
	return _skill_fx


func live_count() -> int:
	var n: int = 0
	for e: FxEffect in _pool:
		if e.active:
			n += 1
	return n


## Existing view clock supplies the resolved integer tick plus optional
## interpolation. No wall-delta advance for a pooled authoritative bolt.
func sample_typed_flights(tick: int, interpolation: float = 0.0,
		guided_segments: Dictionary[int, PackedVector2Array] = {}) -> void:
	if _paused or tick < _typed_flight_tick:
		return
	_typed_flight_tick = tick
	if not _typed_bolts_possible:
		return
	_typed_bolts_possible = false
	var sample_tick := float(tick) + clampf(interpolation, 0.0, 1.0)
	for effect: FxEffect in _pool:
		if not effect.active or effect.flight_launch_tick < 0:
			continue
		if effect.flight_guided:
			# Only authoritative terminal rows clear a guided flight. Its early
			# straight ETA cannot cut off the live guided trajectory.
			var key := ActionInstance.guided_key(effect.flight_action_id, effect.flight_impact_index)
			if guided_segments.has(key):
				_observe_guided_segment(effect, tick, guided_segments[key])
			var blend := clampf(interpolation, 0.0, 1.0)
			effect.pos = effect.flight_previous
			effect.to = effect.flight_previous.lerp(effect.flight_current, blend)
			effect.age = maxf(0.0, sample_tick - float(effect.flight_launch_tick)) / float(CombatConstants.TICK_RATE)
			_typed_bolts_possible = true
		elif effect.flight_first_body:
			var terminal_tick := mini(effect.flight_arrival_tick, effect.flight_expiry_tick)
			# The snapshot precedes its terminal row. Retain the captured
			# lift through that tick; a missing row still cannot leak the pool.
			if tick <= terminal_tick:
				_sample_typed_bolt(effect, minf(sample_tick, float(terminal_tick)))
				_typed_bolts_possible = true
			else:
				effect.reset()
		elif tick >= mini(effect.flight_arrival_tick, effect.flight_expiry_tick):
			effect.reset()
		else:
			_sample_typed_bolt(effect, sample_tick)
			_typed_bolts_possible = true
	_request_redraw()


func clear_typed_flights() -> void:
	if _typed_bolts_possible:
		for effect: FxEffect in _pool:
			if effect.active and effect.flight_launch_tick >= 0:
				effect.reset()
		_request_redraw()
	_typed_bolts_possible = false


func pool_capacity() -> int:
	return POOL_SIZE


func effective_capacity() -> int:
	var normal: int = POOL_SIZE_4X if _speed >= 4 else POOL_SIZE
	return (normal >> 1) if _reduced else normal


## Diagnostic snapshot of live effects (kind, text, pos, age, ttl, actor_id) for tests and tools.
func live_effects() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: FxEffect in _pool:
		if e.active:
			var row := {"kind": e.kind, "text": e.text, "pos": e.pos, "to": e.to, "age": e.age,
				"ttl": e.ttl, "actor_id": e.actor_id, "intensity": e.intensity}
			if e.raster != null:
				row.merge({"raster_cue": e.raster.key, "action_instance_id": e.raster_action_id,
					"impact_index": e.raster_impact_index, "event_tick": e.raster_event_tick})
			if e.flight_launch_tick >= 0:
				row.merge({"action_instance_id": e.flight_action_id, "release_tick": e.flight_launch_tick,
					"arrival_tick": e.flight_arrival_tick, "expiry_tick": e.flight_expiry_tick})
				if e.flight_impact_index >= 0:
					row["impact_index"] = e.flight_impact_index
			out.append(row)
	return out


func count_kind(kind: FxEffect.Kind) -> int:
	var n: int = 0
	for e: FxEffect in _pool:
		if e.active and e.kind == kind:
			n += 1
	return n


func stats() -> Dictionary:
	return {"dropped": _stat_dropped, "duplicates": _stat_duplicates, "omitted": _stat_omitted, "evicted": _stat_evicted, "seen": _seen.size()}


## Modulate the arena integration may apply to the enemy/player view of `actor_id` while its hit
## flash is live (Color.WHITE otherwise). Values above 1 brighten; reduced mode caps the change.
func flash_modulate_for(actor_id: int) -> Color:
	var k: float = 0.0
	for e: FxEffect in _pool:
		if e.active and e.kind == FxEffect.Kind.HIT_FLASH and e.actor_id == actor_id:
			k = maxf(k, e.intensity * pow(1.0 - e.progress(), 2.0))
	return Color(1.0 + k * 0.9, 1.0 + k * 0.9, 1.0 + k * 0.8, 1.0)


## Deterministic decaying offset the integration may add to a camera/arena root. Zero in reduced mode.
func current_shake() -> Vector2:
	if _reduced or _paused or _shake_left <= 0.0 or _shake_total <= 0.0:
		return Vector2.ZERO
	var falloff: float = _shake_left / _shake_total
	var spent: float = _shake_total - _shake_left
	# One push along the blow that swings back and dies out: a kick, not a rattle.
	return (_shake_axis * cos(spent * 38.0) + _shake_axis.orthogonal() * 0.35 * sin(spent * 53.0)) * _shake_amp * falloff * falloff


# --- admission -------------------------------------------------------------------------------

func _row_type(row: Dictionary) -> StringName:
	var raw: Variant = row.get("type", &"")
	if typeof(raw) != TYPE_STRING_NAME and typeof(raw) != TYPE_STRING:
		return &""
	return StringName(raw)


static func _is_burn(row: Dictionary) -> bool:
	return row.get("delivery_kind") == StatusDef.BURN or bool(row.get("burn_pulse", false))


static func _is_typed_projectile(row: Dictionary) -> bool:
	return bool(row.get("typed", false)) and row.get("delivery_kind") == ActionDef.PROJECTILE


## View-only format check. The real flight was already admitted by ActionDelivery.
static func _is_typed_release(row: Dictionary) -> bool:
	var path: Variant = row.get("trajectory")
	if not _is_typed_projectile(row) or not path is Dictionary:
		return false
	var from: Variant = path.get("origin")
	var endpoint: Variant = path.get("endpoint")
	var arrival: Variant = path.get("arrival_tick")
	var expiry: Variant = path.get("expiry_tick")
	var launch: Variant = row.get("release_tick")
	if path.get("contact_policy") == ActionDef.FIRST_ELIGIBLE_CONTACT:
		var duration: Variant = path.get("travel_ticks_exact")
		if not (duration is float and is_finite(duration) and duration > 0.0):
			return false
	return (from is Vector2 and from.is_finite() and endpoint is Vector2 and endpoint.is_finite()
		and typeof(launch) == TYPE_INT and row.get("tick") == launch and int(row.get("action_instance_id", 0)) > 0
		and typeof(arrival) == TYPE_INT and arrival > launch
		and typeof(expiry) == TYPE_INT and expiry > launch)


## 0 = rejected (malformed, foreign scope, duplicate); 1 = accepted and now remembered.
func _admit_row(row: Dictionary) -> int:
	var type: StringName = _row_type(row)
	if type == SimEvent.PROJECTILE_RELEASED:
		if not _is_typed_release(row):
			return 0
	elif type == SimEvent.ACTION_STARTED:
		if not ActiveSkillArt.is_active_start(row, _player_id):
			return 0
	elif type == SimEvent.ACTION_MISSED:
		if not _is_typed_projectile(row):
			return 0
	elif type == SimEvent.ALLY_HEALED:
		var anchor: Variant = row.get("actor_position")
		if _player_id < 0 or row.get("actor_id") != _player_id or row.get("target_id") != _player_id \
				or not row.get("healed_hp") is int or row["healed_hp"] <= 0 or not anchor is Vector2 or not anchor.is_finite():
			return 0
	elif type != SimEvent.ATTACK_HIT and type != SimEvent.ACTOR_DIED:
		return 0
	for field: String in ["generation", "attempt_id", "character_id", "event_id", "actor_id"]:
		if not row.has(field):
			return 0
	if type == SimEvent.ATTACK_HIT and not row.has("target_id"):
		return 0
	if _is_typed_projectile(row):
		var index: Variant = row.get("impact_index", 0)
		if typeof(index) != TYPE_INT or index < 0 or index >= ActionDef.MAX_IMPACTS:
			return 0
	var generation: int = int(row["generation"])
	var character: String = String(row["character_id"])
	var attempt: int = int(row["attempt_id"])
	if not _admit_scope(generation, character, attempt):
		return 0
	if type == SimEvent.PROJECTILE_RELEASED and int(row["release_tick"]) < _typed_flight_tick:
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
		_purge_effects()
	_adopt_scope(generation, character, attempt)
	return true


func _remember(key: String) -> void:
	_seen[key] = true
	_seen_order.append(key)
	while _seen_order.size() > SEEN_CAP:
		_seen.erase(_seen_order.pop_front())


func _purge_effects() -> void:
	for e: FxEffect in _pool:
		e.reset()
	_typed_bolts_possible = false
	_typed_flight_tick = -1
	_area_cues.clear()
	_skill_fx.clear()
	_skill_fx.gate.clear()
	_seen.clear()
	_seen_order.clear()
	_shake_left = 0.0
	_shake_total = 0.0
	_anchors.clear()


# --- spawning --------------------------------------------------------------------------------

func _anchor_of(row: Dictionary, subject: String) -> Vector2:
	var raw: Variant = row.get(subject + "_position")
	if typeof(raw) != TYPE_VECTOR2:
		return NO_ANCHOR
	var p: Vector2 = raw
	return p if p.is_finite() else NO_ANCHOR


func _note_anchor(actor_id: int, at: Vector2) -> void:
	if not _anchors.has(actor_id) and _anchors.size() >= ANCHOR_CAP:
		_anchors.erase(_anchors.keys()[0])
	_anchors[actor_id] = at


func _remember_height(actor_id: int, height_px: float) -> void:
	if not _heights.has(actor_id) and _heights.size() >= ANCHOR_CAP:
		_heights.erase(_heights.keys()[0])
	_heights[actor_id] = height_px


## Visual height of an actor: explicit value, else the sibling PlayerRig / EnemyView measurement
## (PlayerRig.body_height, EnemyView.silhouette_bounds), else -1 (unknown).
func _height_of(actor_id: int, generation: int) -> float:
	if _heights.has(actor_id) and actor_id != _player_id:
		return float(_heights[actor_id])
	var parent: Node = get_parent()
	if parent == null:
		return float(_heights.get(actor_id, -1.0))
	if actor_id == _player_id:
		for child: Node in parent.get_children():
			var rig: PlayerRig = child as PlayerRig
			if rig != null and rig.actor_ref.actor_id == actor_id:
				var h: float = rig.body_height()
				if h > 1.0:
					return h
		return float(_heights.get(actor_id, -1.0))
	if parent.has_method(&"enemy_layer"):
		var layer: EnemyLayer = parent.call(&"enemy_layer") as EnemyLayer
		var view: EnemyView = layer.feedback_view_for(ActorRef.create(generation, actor_id)) if layer != null else null
		if view != null:
			var h: float = view.feedback_height()
			if h > 1.0:
				_remember_height(actor_id, h)
				return h
	return -1.0


func _elite_affix_of(actor_id: int, generation: int) -> StringName:
	var parent: Node = get_parent()
	if parent == null or not parent.has_method(&"enemy_layer"):
		return &""
	var layer: EnemyLayer = parent.call(&"enemy_layer") as EnemyLayer
	var view: EnemyView = layer.feedback_view_for(ActorRef.create(generation, actor_id)) if layer != null else null
	return view.elite_affix if view != null else &""


## Chest anchor offset above the feet.
func _lift(actor_id: int, generation: int = 0) -> Vector2:
	var h: float = _height_of(actor_id, generation)
	if h > 1.0:
		return Vector2(0.0, -h * CHEST_FRACTION)
	return Vector2(0.0, -CHEST_LIFT * (1.5 if actor_id == _boss_id and _boss_id >= 0 else 1.0))


func _player_top() -> float:
	var h: float = _height_of(_player_id, _scope_generation)
	return h if h > 1.0 else DEFAULT_PLAYER_HEIGHT


static func _observe_guided_segment(effect: FxEffect, tick: int, segment: PackedVector2Array) -> void:
	if segment.size() != 2:
		return
	# Elevation eases between the existing visual anchors using the initial
	# estimate only; the ground movement is exclusively simulation-authored.
	var duration := float(effect.flight_arrival_tick - effect.flight_launch_tick)
	var elapsed := float(tick - effect.flight_launch_tick)
	var from_lift := effect.flight_start_lift.lerp(effect.flight_end_lift, clampf((elapsed - 1.0) / duration, 0.0, 1.0))
	var to_lift := effect.flight_start_lift.lerp(effect.flight_end_lift, clampf(elapsed / duration, 0.0, 1.0))
	effect.flight_previous = segment[0] + from_lift
	effect.flight_current = segment[1] + to_lift


static func _sample_typed_bolt(effect: FxEffect, sample_tick: float) -> void:
	var elapsed := maxf(0.0, sample_tick-float(effect.flight_launch_tick))
	effect.age = elapsed/float(CombatConstants.TICK_RATE)
	var head := effect.progress()
	var tail_span := 18.0 / maxf(18.0, effect.flight_origin.distance_to(effect.flight_endpoint))
	effect.pos = effect.flight_origin.lerp(effect.flight_endpoint, maxf(0.0, head-tail_span))
	effect.to = effect.flight_origin.lerp(effect.flight_endpoint, head)


func _contact_flight_lift(sequence: int, impact_index: int, continues: bool) -> Vector2:
	if not _typed_bolts_possible or sequence <= 0:
		return NO_ANCHOR
	for effect: FxEffect in _pool:
		if (effect.active and effect.flight_launch_tick >= 0 and effect.flight_action_id == sequence
				and maxi(0, effect.flight_impact_index) == impact_index):
			var lift := effect.flight_start_lift if effect.flight_first_body else NO_ANCHOR
			if not continues:
				effect.reset()
				_request_redraw()
			return lift
	return NO_ANCHOR


func _spawn_typed_flight(row: Dictionary) -> void:
	_build_typed_bolt(row, int(row["generation"]), int(row["event_id"]), false, int(row["release_tick"]))


## No event synthesis, release art, sound, CAST, or replay. Current cosmetic
## pool selects every hostile flight when they fit, then newest friendly.
func current_flight_capacity(cues: Dictionary, speed: int) -> Dictionary:
	var cap := int(_KIND_CAPS[FxEffect.Kind.BOLT])
	if speed >= 4:
		cap = maxi(1, ceili(float(cap) * 0.5))
	if _reduced:
		cap = maxi(1, ceili(float(cap) * 0.5))
	var hostile := 0
	for row: Dictionary in cues.get("flights", []):
		if row.source_team == Combatant.Team.ENEMY:
			hostile += 1
	return {"hostile": hostile, "bolt_cap": cap, "authoritative": cues.get("flights", []).size()}


func can_restore_current_flights(cues: Dictionary, speed: int) -> bool:
	var capacity := current_flight_capacity(cues, speed)
	return int(capacity.hostile) <= int(capacity.bolt_cap)


func restore_current_flights(cues: Dictionary) -> Dictionary:
	if cues.get("status") != &"ok" or not can_restore_current_flights(cues, _speed):
		return {"ok": false}
	var selected: Array[Dictionary] = []
	for row: Dictionary in cues.get("flights", []):
		selected.append(row)
	selected.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.source_team != b.source_team:
			return a.source_team == Combatant.Team.ENEMY
		for key: String in ["release_tick", "sequence", "impact_index", "fan_index"]:
			if a[key] != b[key]:
				return a[key] > b[key]
		return false)
	var total := selected.size()
	var cap := _kind_cap(FxEffect.Kind.BOLT)
	var shown := mini(total, cap)
	var actual := 0
	var hostile := 0
	for i: int in range(shown - 1, -1, -1):
		var row: Dictionary = selected[i]
		# Stable visual seed from real identity only; no invented event_id.
		var seed_value := hash([row.sequence, row.impact_index, row.fan_index])
		var effect := _build_typed_bolt(row, int(cues.generation), seed_value, true, int(cues.resolved_tick))
		if effect != null:
			actual += 1
			if row.source_team == Combatant.Team.ENEMY:
				hostile += 1
	return {"ok": actual == shown, "authoritative": total, "selected": actual, "omitted": total - actual,
		"selected_hostile": hostile}


func _build_typed_bolt(row: Dictionary, generation: int, seed_value: int, silent: bool, now: int) -> FxEffect:
	var path: Dictionary = row["trajectory"]
	var actor_id := int(row["actor_id"])
	var target_id := int(row.get("target_id", -1))
	# Existing body-height offsets are purely visual; both ground endpoints
	# and travel interval came from the single simulated flight.
	var first_body: bool = path.get("contact_policy") == ActionDef.FIRST_ELIGIBLE_CONTACT
	var from_lift := _lift(actor_id, generation)
	# Untethered arrows keep their launch lift. The aim actor's body
	# no longer informs their path once released.
	var to_lift := from_lift if first_body else _lift(target_id, generation)
	var origin: Vector2 = path["origin"] + from_lift
	var endpoint: Vector2 = path["endpoint"] + to_lift
	if actor_id == _player_id and not silent:
		_skill_fx.release(row, -from_lift.y / CHEST_FRACTION, -to_lift.y / CHEST_FRACTION)
	var effect := _spawn(FxEffect.Kind.BOLT, origin)
	if effect == null:
		return null
	effect.actor_id = actor_id
	effect.flight_action_id = int(row["action_instance_id"])
	effect.flight_impact_index = int(row.get("impact_index", -1))
	effect.flight_launch_tick = int(row["release_tick"])
	effect.flight_arrival_tick = int(path["arrival_tick"])
	effect.flight_expiry_tick = int(path["expiry_tick"])
	effect.flight_origin = origin
	effect.flight_endpoint = endpoint
	effect.flight_guided = path.get("guidance", &"") == ActionDef.TRACK_LOCKED_TARGET
	effect.flight_first_body = first_body
	effect.flight_start_lift = from_lift
	var visual_end := effect.flight_expiry_tick if effect.flight_guided else effect.flight_arrival_tick
	# Straight first-body travel uses the true fractional last interval,
	# not the rounded endpoint tick. Terminal rows retire it on contact.
	var travel_ticks := (float(path["travel_ticks_exact"]) if first_body
		else float(visual_end - effect.flight_launch_tick))
	effect.ttl = travel_ticks / float(CombatConstants.TICK_RATE)
	effect.seed_value = seed_value
	if effect.flight_guided:
		effect.flight_end_lift = to_lift
		effect.flight_previous = origin
		effect.flight_current = origin
		effect.to = origin
		if silent:
			_observe_guided_segment(effect, now, row["guided_segment"])
			effect.pos = effect.flight_previous
			effect.to = effect.flight_current
			effect.age = maxf(0.0, float(now - effect.flight_launch_tick)) / float(CombatConstants.TICK_RATE)
	else:
		_sample_typed_bolt(effect, float(now if silent else effect.flight_launch_tick))
	_typed_bolts_possible = true
	var axis := origin.direction_to(endpoint)
	# A hostile shot is a heavy glob, never the player's bolt or cast art.
	if (row.get("source_team") == Combatant.Team.ENEMY if silent else _player_id >= 0 and actor_id != _player_id):
		match row.get("action_def_id"):
			&"v101_caster_orb", &"v101_briar_hart_orb", &"v101_weeping_stag_volley":
				effect.variant = FxPainter.CANOPY_ORB
			&"v101_abbess_of_tides_attack": effect.variant = FxPainter.TIDE_ORB
			&"v101_turret_attack", &"v101_riveter_attack": effect.variant = FxPainter.FORGE_RIVET
			_: effect.variant = FxPainter.ENEMY_SHOT
		return effect
	effect.color = _SHOT_COLORS.get(StringName(row.get("origin_family_id", &"")), VoidTokens.MAGE_GLOW)
	# A current flight has no release event; default bolt art is a
	# decorative fallback while its trajectory/contact data remain exact.
	if silent:
		return effect
	_bind_raster(effect, _skill_art.cue_for(row, ActiveSkillArt.Phase.FLIGHT, _player_id), row, axis)
	var cast := _spawn(FxEffect.Kind.CAST, origin)
	if cast != null:
		cast.seed_value = effect.seed_value
		cast.color = effect.color
		cast.to = axis
		_bind_raster(cast, _skill_art.cue_for(row, ActiveSkillArt.Phase.RELEASE, _player_id), row, axis)

	return effect

func _spawn_hit(row: Dictionary, flight_lift: Vector2) -> void:
	var typed: bool = bool(row.get("typed", false))
	if typed and int(row.get("applied_damage", 0)) <= 0:
		return
	var actor_id: int = int(row["actor_id"])
	var target_id: int = int(row["target_id"])
	var event_id: int = int(row["event_id"])
	var target_ground: Vector2 = _anchor_of(row, "target")
	var actor_ground: Vector2 = _anchor_of(row, "actor")
	if actor_ground.is_finite():
		_note_anchor(actor_id, actor_ground)
	if not target_ground.is_finite():
		_stat_omitted += 1
		return
	_note_anchor(target_id, target_ground)
	var generation: int = int(row["generation"])
	var target_pos: Vector2 = target_ground + _lift(target_id, generation)
	var has_actor: bool = actor_ground.is_finite()
	var actor_pos: Vector2 = actor_ground + _lift(actor_id, generation) if has_actor else NO_ANCHOR
	var dir: Vector2 = Vector2.RIGHT
	if has_actor and actor_pos.distance_to(target_pos) > 0.5:
		dir = (target_pos - actor_pos).normalized()
	var seed_value: int = (int(row["generation"]) * 7919 + event_id * 104729 + actor_id * 31 + target_id) & 0x7fffffff
	if _is_burn(row):
		_spawn_number(row, target_id, target_pos, BURN_COLOR, seed_value)
		return
	var critical := actor_id == _player_id and bool(row.get("critical", false))
	var flash_color: Color = VoidTokens.INK
	var number_color: Color = VoidTokens.INK
	var player_attacks: bool = _player_id >= 0 and actor_id == _player_id
	var enemy_attacks: bool = _player_id >= 0 and actor_id != _player_id
	var cast_style: bool = V101ItemTemplate.FAMILY_CLASSES.get(row.get("origin_family_id", &"")) == &"wizard" if typed else _player_class == &"mage"
	var floor_drop: float = -_lift(target_id, generation).y
	# A killing blow lands a larger flare.
	var weight: float = 1.3 if typed and bool(row.get("killed", false)) else 1.0
	var point: Variant = row.get("projectile_contact_point")
	var contact_cue := _skill_art.cue_for(row, ActiveSkillArt.Phase.CONTACT, _player_id)
	var skill: bool = player_attacks and typed and _skill_fx.owns(int(row.get("action_instance_id", 0)))
	# A kill has its own burst.
	var strong: bool = skill and _skill_fx.is_heavy(int(row.get("action_instance_id", 0))) and not bool(row.get("killed", false))
	var edge: Color = VoidTokens.LANTERN_AMBER
	var moment: StringName = &"heavy" if strong else &""
	# One target lights up at most three times per real second; sparks and numbers still show.
	_hit_lights = _skill_fx.gate.allow(target_id)
	if player_attacks and row.has("rampage_extensions"):
		_skill_fx.extend_rampage(int(row["rampage_extensions"]))
	if player_attacks and row.get("frenzy_fork", false):
		_skill_fx.fang(target_pos, dir.angle())
	if typed and bool(row.get("mastery_secondary", false)):
		# A splash gets feedback at its own victim, not a second cast or slash at the actor.
		number_color = VoidTokens.MAGE_GLOW if cast_style else VoidTokens.GOLD_BRIGHT
		flash_color = number_color
		_spawn_spark(target_pos, dir, number_color, VoidTokens.INK, seed_value, floor_drop, weight)
	elif _is_typed_projectile(row) and point is Vector2 and point.is_finite():
		# Flash/number belong to the actual victim. The projectile spark
		# uses the contact point, not the original aim or a fake slash.
		var contact: Vector2 = point
		var contact_dir := contact.direction_to(target_ground)
		number_color = VoidTokens.GOLD_BRIGHT if player_attacks else VoidTokens.HP_CRITICAL
		flash_color = VoidTokens.GOLD_BRIGHT if player_attacks else VoidTokens.DANGER
		var lift := flight_lift if flight_lift.is_finite() else _lift(actor_id, generation)
		moment = &"shot" if player_attacks else &""
		var spark_forward := contact_dir if contact_dir != Vector2.ZERO else dir
		var spark := _spawn_spark(contact + lift, spark_forward, number_color, VoidTokens.INK, seed_value, -lift.y, weight)
		# The approved first-body art is registered to the actual contact point and
		# its own launch lift. A budget-evicted flight retains only stock feedback.
		if flight_lift.is_finite():
			_bind_raster(spark, contact_cue, row, spark_forward)
	elif player_attacks and cast_style:
		number_color = VoidTokens.MAGE_GLOW
		flash_color = VoidTokens.MAGE_GLOW
		edge = VoidTokens.MAGE_ACCENT
		if not skill:
			moment = &"arcane"
		# The typed arrival owns only impact. It must not launch another bolt after damage.
		if has_actor and not typed:
			var cast: FxEffect = _spawn(FxEffect.Kind.CAST, actor_pos)
			if cast != null:
				cast.seed_value = seed_value
				cast.to = dir
			var bolt: FxEffect = _spawn(FxEffect.Kind.BOLT, actor_pos)
			if bolt != null:
				bolt.to = target_pos
				bolt.color = VoidTokens.MAGE_GLOW
				bolt.seed_value = seed_value
		var impact: FxEffect = _spawn(FxEffect.Kind.ARCANE_IMPACT, target_pos)
		if impact != null:
			impact.seed_value = seed_value
			_bind_raster(impact, contact_cue, row, dir)
	elif player_attacks:
		number_color = VoidTokens.GOLD_BRIGHT
		flash_color = SkillFx.tint_of(row["action_def_id"], VoidTokens.GOLD_BRIGHT) if skill else VoidTokens.GOLD_BRIGHT
		# Use the committed hit's origin, not the currently equipped weapon.
		var suppress_sword_arc: bool = skill or typed and row.get("origin_family_id", &"") in [&"gloves", &"dagger", &"knuckle_dusters", &"crossbow", &"bow", &"dual_blades"]
		if has_actor and not suppress_sword_arc:
			var slash: FxEffect = _spawn(FxEffect.Kind.SLASH, actor_pos)
			if slash != null:
				slash.to = target_pos
				slash.variant = event_id
				slash.seed_value = seed_value
				_bind_raster(slash, contact_cue, row, dir)
		var spark := _spawn_spark(target_pos, dir, flash_color, VoidTokens.INK, seed_value, floor_drop, weight)
		if suppress_sword_arc:
			_bind_raster(spark, contact_cue, row, dir)
	elif enemy_attacks:
		number_color = VoidTokens.HP_CRITICAL
		flash_color = VoidTokens.DANGER
		var claw: FxEffect = _spawn(FxEffect.Kind.CLAW, target_pos)
		if claw != null:
			claw.seed_value = seed_value
		_spawn_spark(target_pos, dir, VoidTokens.ENEMY_EYE, VoidTokens.INK, seed_value, floor_drop, weight * INCOMING_HIT_SCALE)
	else:
		_spawn_spark(target_pos, dir, VoidTokens.INK, VoidTokens.INK, seed_value, floor_drop, weight)
	var tick := float(row.get("tick", 0))
	if player_attacks and typed:
		var kick: float = _skill_fx.strike(row, target_ground, floor_drop / CHEST_FRACTION, actor_ground if has_actor else target_ground)
		if skill:
			edge = flash_color.darkened(0.25)
		elif target_id == _boss_id and row.get("action_def_id") in ActiveSkillArt.active_ids():
			kick = 3.0
		if critical and _hit_lights:
			moment = &"crit"
			edge = CRIT_COLOR
			kick = maxf(kick, 2.5)
		_kick(dir, kick)
		if moment != &"" and _hit_lights:
			_skill_fx.moment(moment, tick, target_ground, floor_drop / CHEST_FRACTION, dir.angle(), VoidTokens.INK, edge, seed_value)
	_spawn_flash(target_id, target_pos, flash_color, _hit_lights)
	_spawn_number(row, target_id, target_pos, CRIT_COLOR if critical else number_color, seed_value, critical)


func _bind_raster(effect: FxEffect, cue: ActiveSkillArt.Cue, row: Dictionary, axis: Vector2) -> void:
	if effect == null or cue == null:
		return
	effect.raster = cue
	effect.raster_forward = axis if axis != Vector2.ZERO else Vector2.RIGHT
	effect.raster_action_id = int(row["action_instance_id"])
	effect.raster_impact_index = int(row.get("impact_index", 0))
	effect.raster_event_tick = int(row.get("tick", -1))
	if effect.flight_launch_tick < 0:
		effect.ttl = cue.duration * (0.7 if _reduced else 1.0)


func _spawn_skill_cast(row: Dictionary) -> void:
	var ground: Vector2 = _anchor_of(row, "actor")
	if not ground.is_finite():
		_stat_omitted += 1
		return
	var actor_id := int(row["actor_id"])
	_note_anchor(actor_id, ground)
	var lift := _lift(actor_id, int(row["generation"]))
	var class_active: bool = row.get("action_category", &"") == ActionDef.CLASS_ACTIVE
	var cue: FxEffect = _spawn(FxEffect.Kind.SKILL_CAST, ground + lift)
	if cue != null:
		cue.actor_id = actor_id
		cue.floor_drop = -lift.y
		cue.color = _skill_color(row)
		if class_active:
			cue.color = SkillFx.tint_of(row.get("action_def_id", &""), cue.color)
		cue.seed_value = int(row["event_id"])
	if class_active or SkillFx.has_look(row.get("action_def_id", &"")):
		_skill_fx.begin(row, ground, _player_top(), _skill_color(row))
	if class_active:
		_area_cues.add(row, SkillFx.tint_of(row.get("action_def_id", &""), _skill_color(row)))


static func _skill_color(row: Dictionary) -> Color:
	return _SKILL_COLORS.get(StringName(row.get("origin_family_id", &"")), VoidTokens.GOLD_BRIGHT)


func _spawn_spark(at: Vector2, dir: Vector2, color: Color, accent: Color, seed_value: int, floor_drop: float, weight: float) -> FxEffect:
	var spark: FxEffect = _spawn(FxEffect.Kind.SPARK, at)
	if spark != null:
		spark.to = dir
		spark.color = color
		spark.accent = accent
		spark.seed_value = seed_value
		spark.floor_drop = floor_drop
		spark.size = weight
		spark.intensity = 1.0 if _hit_lights else 0.0
	return spark


func _spawn_flash(target_id: int, at: Vector2, color: Color, lights: bool = true) -> void:
	var intensity: float = 0.0 if not lights else FLASH_INTENSITY_REDUCED if _reduced else FLASH_INTENSITY
	var flash: FxEffect = _spawn(FxEffect.Kind.HIT_FLASH, at)
	var duration: float = 0.13 * (0.7 if _reduced else 1.0)
	if flash != null:
		flash.actor_id = target_id
		flash.intensity = intensity
		flash.color = color
		flash.accent = VoidTokens.INK
		duration = flash.ttl
	if lights:
		hit_flash_requested.emit(target_id, color, intensity, duration)


func _spawn_number(row: Dictionary, target_id: int, at: Vector2, color: Color, seed_value: int, critical: bool = false) -> void:
	var field: String = "applied_damage" if row.get("typed", false) else "formula_damage"
	if not show_numbers or not row.has(field):
		return
	var raw: Variant = row[field]
	if typeof(raw) != TYPE_INT or int(raw) < 0:
		return
	var per_target: int = int(_batch_numbers.get(target_id, 0))
	if per_target >= (1 if _speed >= 4 else 2):
		_stat_dropped += 1
		return
	_batch_numbers[target_id] = per_target + 1
	var stacked: int = 0
	for e: FxEffect in _pool:
		if e.active and e.kind == FxEffect.Kind.NUMBER and e.actor_id == target_id and e.age < 0.25:
			stacked += 1
	if stacked >= (1 if _speed >= 4 else 3):
		_stat_dropped += 1
		return
	# Health bars draw over everything here, so a number starts just above its target's bar.
	var lift: float = clampf(float(_heights.get(target_id, 0.0)) * (1.0 - CHEST_FRACTION) + 18.0, 26.0, 120.0)
	var base: Vector2 = at + Vector2(0.0, -lift)
	if target_id == _player_id and player_bar_top > 0.0:
		# Near the top edge it stays below the HUD, with room for its rise.
		base.y = maxf(at.y - _lift(target_id, int(row.get("generation", 0))).y - player_bar_top - 4.0,
			text_ceiling + _NUMBER_RISE)
	var number: FxEffect = _spawn(FxEffect.Kind.NUMBER, base)
	if number != null:
		number.text = str(int(raw))
		number.color = color
		if critical:
			number.size *= 1.32
		number.actor_id = target_id
		number.seed_value = seed_value
		number.variant = mini(stacked, 3)
		number.to = _free_number_lane(number, base)


## Picks the first lane offset whose number box does not overlap a number still on screen, so
## simultaneous hits (4x bursts, cleave) fan out instead of printing on top of each other.
func _free_number_lane(fresh: FxEffect, base: Vector2) -> Vector2:
	var best: Vector2 = _NUMBER_LANES[0]
	var best_hits: int = 1 << 20
	for lane: Vector2 in _NUMBER_LANES:
		var hits: int = 0
		var spot: Vector2 = base + lane
		for e: FxEffect in _pool:
			if not e.active or e.kind != FxEffect.Kind.NUMBER or e == fresh:
				continue
			var other: Vector2 = FxPainter.number_position(e)
			if absf(other.x - spot.x) < 52.0 and absf(other.y - spot.y) < 24.0:
				hits += 1
		if hits < best_hits:
			best_hits = hits
			best = lane
		if hits == 0:
			break
	return best


func _spawn_death(row: Dictionary) -> void:
	var actor_id: int = int(row["actor_id"])
	var ground: Vector2 = _anchor_of(row, "actor")
	if not ground.is_finite():
		_stat_omitted += 1
		return
	_note_anchor(actor_id, ground)
	var is_player: bool = _player_id >= 0 and actor_id == _player_id
	var is_boss: bool = _boss_id >= 0 and actor_id == _boss_id
	var generation := int(row["generation"])
	var rise: Vector2 = _lift(actor_id, generation) * 0.8
	var burst: FxEffect = _spawn(FxEffect.Kind.DEATH_BURST, ground + rise)
	if burst != null:
		burst.floor_drop = -rise.y
		var affix := &"" if is_player or is_boss else _elite_affix_of(actor_id, generation)
		# Debris leans away from the player, the side the blow came from.
		if not is_player and _anchors.has(_player_id):
			burst.to = Vector2(signf(ground.x - (_anchors[_player_id] as Vector2).x), 0.0)
		burst.seed_value = (int(row["generation"]) * 7919 + int(row["event_id"]) * 104729 + actor_id) & 0x7fffffff
		burst.color = VoidTokens.ENEMY_RIM
		burst.accent = VoidTokens.ENEMY_EYE
		if is_player:
			var accent: Color = VoidTokens.MAGE_ACCENT if _player_class == &"mage" else VoidTokens.WARRIOR_ACCENT
			burst.variant = 1
			burst.color = accent
			burst.accent = VoidTokens.INK
			burst.size = 1.2
		elif is_boss:
			burst.size = 1.8
		elif affix != &"":
			burst.variant = 2
			burst.accent = EliteMark.accent(affix)
			burst.size = 1.35
			if affix == EliteAffixes.VOLATILE:
				burst.intensity = 0.0
			burst.ttl = ELITE_DEATH_TTL * (0.7 if _reduced else 1.0)
		if not is_player and burst.intensity > 0.0:
			_skill_fx.moment(&"elite_kill" if affix != &"" or is_boss else &"kill", float(row.get("tick", 0)), ground,
				rise.y / -0.8 / CHEST_FRACTION, 0.0, VoidTokens.INK, burst.accent, burst.seed_value)
	if is_player:
		_skill_fx.clear()
	if is_player or is_boss:
		_shake_axis = Vector2.DOWN
		_request_shake(7.0 if is_boss else 5.0, 0.32)


func _spawn_reward(event: Dictionary, ground: Vector2) -> int:
	var spawned: int = 0
	# Keep the label below the ceiling.
	ground.y += maxf(0.0, text_ceiling - (ground.y - _player_top() - 38.0))
	var status: String = String(event.get("loot_status", ""))
	var item: String = humanize(String(event.get("loot_template_id", "")))
	# V101-D112: a drop that stayed on the floor is visible there; only a lost one is announced.
	var waiting: bool = status == "rejected" and event.has("loot_floor_id")
	if (status == "admitted" or status == "rejected") and not waiting and not bool(event.get("loot_quiet", false)):
		var loot: FxEffect = _spawn(FxEffect.Kind.TEXT, ground + Vector2(0.0, -_player_top() - 38.0))
		if loot != null:
			if status == "admitted":
				loot.text = item
				loot.color = VoidTokens.GOLD_BRIGHT
				loot.accent = VoidTokens.GOLD
				loot.variant = 1
			else:
				loot.text = "Pack full: %s lost" % item
				loot.color = VoidTokens.DANGER
			spawned += 1
	return spawned


func _spawn_level_up(event: Dictionary, ground: Vector2) -> int:
	var ring: FxEffect = _spawn(FxEffect.Kind.LEVEL_RING, ground)
	if ring == null:
		return 0
	var level: int = int(event.get("level", 0))
	ring.text = "LEVEL %d" % level if level > 0 else "LEVEL UP"
	ring.size = _player_top() / DEFAULT_PLAYER_HEIGHT
	ring.seed_value = level
	return 1


func _spawn_enrage(event: Dictionary, ground: Vector2) -> int:
	var wave: FxEffect = _spawn(FxEffect.Kind.ENRAGE_WAVE, ground)
	if wave == null:
		return 0
	wave.text = "ENRAGED"
	wave.seed_value = int(event.get("event_id", 0)) & 0x7fffffff
	_request_shake(5.0, 0.35)
	return 1


## A light push of the view along a heavy blow, at most every KICK_GAP real seconds.
func _kick(direction: Vector2, amplitude: float) -> void:
	if amplitude <= 0.0 or _kick_wait > 0.0 or _shake_left > 0.0 and _shake_amp > amplitude:
		return
	_kick_wait = KICK_GAP
	_shake_axis = direction
	_request_shake(amplitude, KICK_TIME)


func _request_shake(amplitude: float, duration: float) -> void:
	if _reduced:
		return
	_shake_amp = amplitude
	_shake_left = duration
	_shake_total = duration
	shake_requested.emit(amplitude, duration)


## Player-facing item name for cue text ("iron_sword" -> "Iron Sword"); blank becomes "Item".
static func humanize(template_id: String) -> String:
	return ItemNames.of(template_id)


# --- pool ------------------------------------------------------------------------------------

func _time_scale() -> float:
	return 1.0 if _speed <= 1 else (1.25 if _speed == 2 else 1.75)


func _kind_cap(kind: FxEffect.Kind) -> int:
	var cap: int = int(_KIND_CAPS[kind])
	if _speed >= 4:
		cap = maxi(1, ceili(float(cap) * 0.5))
	return maxi(1, ceili(float(cap) * 0.5)) if _reduced else cap


## Called only at quality/speed transitions, not per frame. Preserve the
## newest high-priority cues and immediately enforce the new pool limits.
func _trim_to_budget() -> void:
	var live: Array[FxEffect] = []
	for e: FxEffect in _pool:
		if e.active:
			live.append(e)
	live.sort_custom(func(a: FxEffect, b: FxEffect) -> bool: return a.tier > b.tier or (a.tier == b.tier and a.serial > b.serial))
	var counts: Dictionary = {}
	var retained: int = 0
	for e: FxEffect in live:
		var count: int = int(counts.get(e.kind, 0))
		if retained >= effective_capacity() or count >= _kind_cap(e.kind):
			e.reset()
			_stat_evicted += 1
		else:
			counts[e.kind] = count + 1
			retained += 1
	_request_redraw()


## Returns a reset, active record or null when the new effect is not worth displacing anything.
func _spawn(kind: FxEffect.Kind, at: Vector2) -> FxEffect:
	var tier: int = int(_TIER[kind])
	var live_kind: int = 0
	var total: int = 0
	var oldest_same: FxEffect
	var victim: FxEffect
	var free_slot: FxEffect
	for e: FxEffect in _pool:
		if not e.active:
			if free_slot == null:
				free_slot = e
			continue
		total += 1
		if e.kind == kind:
			live_kind += 1
			if oldest_same == null or e.serial < oldest_same.serial:
				oldest_same = e
		if e.tier <= tier and (victim == null or e.tier < victim.tier or (e.tier == victim.tier and e.serial < victim.serial)):
			victim = e
	var slot: FxEffect = free_slot
	if live_kind >= _kind_cap(kind):
		slot = oldest_same
		_stat_evicted += 1
	elif total >= effective_capacity() or free_slot == null:
		if victim == null:
			_stat_dropped += 1
			return null
		slot = victim
		_stat_evicted += 1
	slot.reset()
	slot.active = true
	slot.kind = kind
	slot.tier = tier
	slot.serial = _serial
	_serial += 1
	slot.pos = at
	var ttl: float = float(_TTL[kind])
	if _reduced and kind != FxEffect.Kind.NUMBER and kind != FxEffect.Kind.TEXT:
		ttl *= 0.7
	slot.ttl = ttl
	slot.color = VoidTokens.INK
	slot.accent = VoidTokens.INK
	_request_redraw()
	return slot


# --- drawing ---------------------------------------------------------------------------------

func _request_redraw() -> void:
	_draw_order_dirty = true
	_glow.queue_redraw()
	_debris.queue_redraw()
	_shapes.queue_redraw()


func _paint_pass(canvas: Node2D, glow: bool) -> void:
	_sort_draw_order()
	var font: Font = ThemeDB.fallback_font
	for e: FxEffect in _draw_order:
		FxPainter.paint(canvas, e, glow, _reduced, font)


func _paint_debris() -> void:
	_sort_draw_order()
	for e: FxEffect in _draw_order:
		FxBurst.shapes(_debris, e, _reduced)


## All canvases share one sorted active list for the same redraw state.
func _sort_draw_order() -> void:
	if _draw_order_dirty:
		_draw_order.clear()
		for e: FxEffect in _pool:
			if e.active:
				_draw_order.append(e)
		_draw_order.sort_custom(func(a: FxEffect, b: FxEffect) -> bool: return a.tier < b.tier or (a.tier == b.tier and a.serial < b.serial))
		_draw_order_dirty = false
