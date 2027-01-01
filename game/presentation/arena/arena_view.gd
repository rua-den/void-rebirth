class_name ArenaView
extends Node2D
## Minimal arena presentation. Mirrors SimulationSnapshot values only (never reads node state
## back, never moves an actor): render(snapshot) stores a copy and redraws. Placeholder v0 SVGs
## from assets/ by definition id; colored circles when a texture is missing.

const LiveRig = preload("res://game/presentation/characters/live/live_player_rig.gd")
const FloorArt = preload("res://game/presentation/environment/arena_floor_art.gd")
const TelegraphLayer = preload("res://game/presentation/fx/telegraph_layer.gd")
const BossCatalog = preload("res://game/presentation/enemies/boss_catalog.gd")
const GroundRing = preload("res://game/presentation/fx/player_ground_ring.gd")
const CameraKick = preload("res://game/presentation/fx/camera_kick.gd")
const WeaponTrail = preload("res://game/presentation/fx/weapon_trail.gd")
const BossRim = preload("res://game/presentation/fx/player_boss_rim.gd")
## Reach beyond the boss radius that still counts as standing on the boss.
const _RIM_MARGIN: float = 40.0
## Room a floating reward label needs below the arena's top edge.
const _TEXT_HEADROOM: float = 52.0
const _BAR_GAP: float = 4.0
const _PLAYER_RIG_SCALE: float = 2.0
## Above the bodies, loot, effects and enemy bars (EnemyLayer draws those at 200).
const _HERO_BAR_Z: int = 201
## How far the ground ring reaches below the feet; a bar under the hero starts past it.
const _RING_DEPTH: float = GroundRing.RADIUS * GroundRing.SQUASH + GroundRing.WIDTH * 0.5
## Screen pixels the raised bar must clear a boss body by before it returns, so it cannot flicker.
const _BAR_RETURN_MARGIN: float = 12.0
# Real-time visual queue only: never feeds back to simulation or rewards.
const LIVE_CONTACT_QUEUE_CAP: int = 6
const LIVE_CONTACT_MAX_WAIT: float = 0.45

## The local player's health (V101-D118). Sized in screen pixels; the arena counter-scales it.
class HeroBar extends Node2D:
	const SIZE := Vector2(64.0, 7.0)
	const EDGE := Color(0.86, 0.94, 1.0)
	var fraction: float = 1.0

	func _draw() -> void:
		var rect := Rect2(Vector2(-SIZE.x * 0.5, -SIZE.y), SIZE)
		draw_rect(rect.grow(3.0), VoidTokens.OUTLINE)
		draw_rect(rect.grow(1.5), EDGE)
		draw_rect(rect, Color(0.09, 0.07, 0.13))
		var fill: Color = VoidTokens.HP_GOOD if fraction > 0.5 else (VoidTokens.HP_LOW if fraction > 0.25 else VoidTokens.HP_CRITICAL)
		if fraction > 0.0:
			draw_rect(Rect2(rect.position, Vector2(maxf(SIZE.x * fraction, 1.0), SIZE.y)), fill)


var arena: ArenaDefinition = ArenaDefinition.fixture():
	set(value):
		arena = value
		_update_floor()
var _snapshot: SimulationSnapshot = SimulationSnapshot.new()
var _previous_snapshot: SimulationSnapshot
var _draw_positions: Dictionary = {}
var _previous_positions: Dictionary = {}
var _pending_snapshot: bool = false
var _floor_art := FloorArt.new()
var _enemy_layer := EnemyLayer.new()
var _telegraphs := TelegraphLayer.new()
var _fx_layer := FxLayer.new()
var _ground_ring := GroundRing.new()
var _ground_items := Node2D.new()
var _hero_bar := HeroBar.new()
var _hero_bar_below: bool = false
var _boss_rim := BossRim.new()
var _camera_kick := CameraKick.new()
var _weapon_trail := WeaponTrail.new()
var _calm_enemies: bool = false
var _boss_snapshot: CombatantSnapshot
## Optional sound director (owned by the host). Receives the same actor bindings as the FX layer.
var audio: AudioDirector
var _fx_player_id: int = -1
var _fx_boss_id: int = -1
var _boss_enraged: bool = false
var _player_rig: StickmanRig
var _player_snapshot: CombatantSnapshot
var _presentation_paused: bool = false
var _presentation_speed: int = 1
var _player_equipment: Dictionary = {}
var _typed_player_family: StringName = &""
var _terminal_retained: bool = false
var _live_contacts: Array[Dictionary] = []
var _contact_fallbacks: int = 0


func _init() -> void:
	_floor_art.show_behind_parent = true
	add_child(_floor_art)
	# Floor pickups lie on the floor: under the ring, warnings, bodies and bars (V101-D118).
	_ground_items.name = "GroundItems"
	_ground_items.show_behind_parent = true
	add_child(_ground_items)
	_ground_ring.name = "PlayerGroundRing"
	_ground_ring.show_behind_parent = true
	_ground_ring.visible = false
	add_child(_ground_ring) # Before the telegraphs: they draw over it.
	# Above the floor, below every body.
	_telegraphs.name = "Telegraphs"
	_telegraphs.show_behind_parent = true
	# The player's class areas: on the floor, under every enemy warning and body.
	var area_cues := _fx_layer.area_cue_layer()
	_fx_layer.remove_child(area_cues)
	area_cues.show_behind_parent = true
	add_child(area_cues)
	add_child(_telegraphs)
	_enemy_layer.name = "EnemyLayer"
	add_child(_enemy_layer)
	_boss_rim.name = "PlayerBossRim"
	_boss_rim.visible = false
	add_child(_boss_rim) # The rig is added later, so it draws over the rim.
	_fx_layer.name = "FxLayer"
	_fx_layer.z_index = 100
	add_child(_fx_layer)
	_weapon_trail.name = "WeaponTrail"
	_weapon_trail.z_index = 1
	add_child(_weapon_trail) # Over the bodies, under every effect and number.
	_camera_kick.name = "CameraKick"
	_camera_kick.fx = _fx_layer
	add_child(_camera_kick)
	_hero_bar.name = "PlayerHealthBar"
	_hero_bar.z_index = _HERO_BAR_Z
	_hero_bar.visible = false
	add_child(_hero_bar)
	set_notify_local_transform(true)
	_update_floor()
	set_process(false)


func _ready() -> void:
	set_process(not _live_contacts.is_empty())


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED:
		_hero_bar.scale = Vector2.ONE / maxf(scale.x, 0.01)


## Holds whatever lies on the floor under the actors (FloorLootLayer draws its drops here).
func ground_item_slot() -> Node2D:
	return _ground_items


func _update_floor() -> void:
	_floor_art.set_bounds(Rect2(-arena.half_extents, arena.half_extents * 2.0))
	_fx_layer.text_ceiling = -arena.half_extents.y + _TEXT_HEADROOM


## Stores the host's independent value snapshot and requests a redraw.
func render(snapshot: SimulationSnapshot, interpolate: bool = false) -> void:
	if interpolate and snapshot.running and _snapshot.running and snapshot.generation == _snapshot.generation and snapshot.tick == _snapshot.tick + 1:
		_previous_snapshot = _snapshot
	else:
		_previous_snapshot = null
	_snapshot = snapshot
	_pending_snapshot = interpolate
	# Every completed simulation tick updates view identity and gait distance before
	# its resolved combat rows. Only the displayed interpolation is deferred.
	# Coalescing player observation at frame end would lose a reversal inside
	# a multi-step frame and could route an event to the previous generation.
	_enemy_layer.render(snapshot, _previous_snapshot != null)
	_telegraphs.observe_snapshot(snapshot)
	_sync_fx_bindings()
	if snapshot.running:
		_fx_layer.sample_area_cues(float(snapshot.tick - 1))
	else:
		_fx_layer.clear_area_cues()
	if _typed_player_family != &"" and snapshot.running:
		_fx_layer.sample_typed_flights(snapshot.tick - 1, 0.0, snapshot.guided_projectiles)
	if not interpolate or _previous_snapshot == null:
		_draw_positions.clear()
	_sync_player_rig()
	if interpolate:
		return
	queue_redraw()


## Restore a detached current state while hidden. No authority or event replay;
## all area geometry/projectile paths are admitted application facts.
func current_restore_capacity(cues: Dictionary, speed: int) -> Dictionary:
	var capacity := _fx_layer.current_flight_capacity(cues, speed)
	capacity["required_ground_slots"] = _telegraphs.current_ground_slots(cues)
	capacity["ground_cap"] = TelegraphLayer.POOL_SIZE
	capacity["ok"] = (cues.get("status") == &"ok"
		and int(capacity.required_ground_slots) <= int(capacity.ground_cap)
		and int(capacity.hostile) <= int(capacity.bolt_cap))
	return capacity


func can_restore_current(cues: Dictionary, speed: int) -> bool:
	return bool(current_restore_capacity(cues, speed).ok)


func restore_current(snapshot: SimulationSnapshot, cues: Dictionary, paused: bool, speed: int,
		enraged: bool) -> Dictionary:
	if snapshot == null or snapshot.generation != cues.get("generation") or snapshot.tick != cues.get("next_tick") or not can_restore_current(cues, speed):
		return {"ok": false}
	clear_presentation()
	set_presentation_clock(paused, speed)
	render(snapshot, false)
	_fx_layer.set_scope(int(cues.generation), StringName(cues.character_id), int(cues.attempt_id))
	if audio != null:
		audio.set_scope(int(cues.generation), StringName(cues.character_id), int(cues.attempt_id))
	set_boss_enraged(enraged, false)
	for entry: CombatantSnapshot in snapshot.actors:
		if entry.team == Combatant.Team.PLAYER and _player_rig is LiveRig:
			(_player_rig as LiveRig).restore_current_facing(entry.facing)
		elif entry.team == Combatant.Team.ENEMY:
			var view := _enemy_layer.view_for(entry.actor.actor)
			if view != null:
				view.restore_current_facing(entry.facing, snapshot.tick - 1)
	var fallback := 0
	for row: Dictionary in cues.get("actions", []):
		if row.source_team == Combatant.Team.PLAYER:
			# The specialised action fence can restore current future contacts
			# in a separate presentation adapter; never restart an old action.
			if not (_player_rig is LiveRig and (_player_rig as LiveRig).restore_current_action(row, cues)):
				fallback += 1
		else:
			var view := _enemy_layer.view_for(ActorRef.create(snapshot.generation, int(row.actor_id)))
			if view == null or not view.restore_current_phase(row, int(cues.resolved_tick)):
				fallback += 1
	if not _telegraphs.restore_current(cues):
		return {"ok": false}
	var result := _fx_layer.restore_current_flights(cues)
	result["decorative_fallback"] = fallback
	result["ground_slots"] = _telegraphs.active_slots().size()
	_fx_layer.yield_to_warnings(_telegraphs.active_count() > 0)
	return result


func _sync_player_rig() -> void:
	var player_entry: CombatantSnapshot
	for entry: CombatantSnapshot in _snapshot.actors:
		if entry.team == Combatant.Team.PLAYER:
			player_entry = entry
			break
	if player_entry == null:
		# A FAILED terminal snapshot is intentionally empty after the authoritative session stops.
		# Keep the last live rig so the resolved death can remain visible until Retry/Leave.
		if _snapshot.running or not _terminal_retained:
			_clear_player_rig()
	else:
		if _player_rig == null or not _player_rig.actor_ref.equals(player_entry.actor.actor) or _player_rig.class_id != player_entry.actor.definition_id:
			_clear_player_rig()
			_player_rig = LiveRig.new()
			_player_rig.name = "PlayerStickmanRig"
			_player_rig.configure(player_entry.actor.actor, player_entry.actor.definition_id)
			(_player_rig as LiveRig).set_typed_weapon_family(_typed_player_family)
			_player_rig.apply_equipment(_player_equipment)
			# Review scale uses the approved 0.32 logical-to-world reference (1.6 × 0.2).
			_player_rig.set_display_scale(1.6 if preload("res://game/presentation/review/r01/r01_skins.gd").enabled() and player_entry.actor.definition_id == &"base" else _PLAYER_RIG_SCALE)
			_player_rig.set_presentation_clock(_presentation_paused, _presentation_speed)
			add_child(_player_rig)
			_weapon_trail.bind(_player_rig as LiveRig)
		_player_rig.observe_snapshot(player_entry.actor, _snapshot.generation, _snapshot.tick)
		_player_snapshot = player_entry
	_boss_snapshot = null
	for entry: CombatantSnapshot in _snapshot.actors:
		if BossCatalog.is_boss(entry.actor.definition_id):
			_boss_snapshot = entry
			break
	_place_player_markers()


## Moves the ring, rim and health bar with the player; only the bar redraws, when HP changes.
func _place_player_markers() -> void:
	var shown: bool = _player_snapshot != null and _player_rig != null and not _player_rig.is_dead()
	_ground_ring.visible = shown
	_boss_rim.visible = false
	_hero_bar.visible = shown
	if not shown:
		_hero_bar_below = false
		return
	var at := _presented_position(_player_snapshot)
	var height := maxf(70.0 * _PLAYER_RIG_SCALE, _player_rig.visual_height())
	var pixel := 1.0 / maxf(scale.x, 0.01)
	var overhead := at + Vector2(0.0, -height - _BAR_GAP)
	_hero_bar_below = _crosses_boss(overhead, pixel)
	_hero_bar.position = (at + Vector2(0.0, _RING_DEPTH + _BAR_GAP + (HeroBar.SIZE.y + 3.0) * pixel)
		if _hero_bar_below else overhead)
	# The bar and its edge, in arena units, so incoming numbers can start above them.
	_fx_layer.player_bar_top = height + _BAR_GAP + (HeroBar.SIZE.y + 3.0) / maxf(scale.x, 0.01)
	var actor := _player_snapshot.actor
	var fraction: float = 0.0 if actor.max_hp <= 0 else clampf(float(actor.hp) / float(actor.max_hp), 0.0, 1.0)
	if not is_equal_approx(fraction, _hero_bar.fraction):
		_hero_bar.fraction = fraction
		_hero_bar.queue_redraw()
	_ground_ring.position = at
	_boss_rim.position = at
	_fx_layer.follow_area_cues(at)
	if _boss_snapshot != null:
		_boss_rim.visible = at.distance_to(_presented_position(_boss_snapshot)) <= _boss_snapshot.radius + _RIM_MARGIN


## Whether the overhead bar would lie across the boss body, where it reads as the boss's health.
## `bottom` is the bar's bottom centre; `pixel` is one screen pixel in arena units.
func _crosses_boss(bottom: Vector2, pixel: float) -> bool:
	var boss: EnemyView = null if _boss_snapshot == null else _enemy_layer.view_for(_boss_snapshot.actor.actor)
	if boss == null:
		return false
	var bar := Rect2(bottom - Vector2(HeroBar.SIZE.x * 0.5 + 3.0, HeroBar.SIZE.y + 3.0) * pixel,
		(HeroBar.SIZE + Vector2(6.0, 6.0)) * pixel)
	return boss.body_rect().intersects(bar.grow(_BAR_RETURN_MARGIN * pixel) if _hero_bar_below else bar)


## Blend completed positions inside the frame. Spawn and lifecycle boundaries snap immediately.
func present_frame(interpolation: float) -> void:
	if _typed_player_family != &"" and _snapshot.running:
		_fx_layer.sample_typed_flights(_snapshot.tick - 1, interpolation)
	if _pending_snapshot:
		_pending_snapshot = false
		_draw_positions.clear()
		_previous_positions.clear()
		if _previous_snapshot != null:
			for entry: CombatantSnapshot in _previous_snapshot.actors:
				_previous_positions[entry.actor.actor.actor_id] = entry.actor.position
		queue_redraw()
	_telegraphs.sample(interpolation)
	_fx_layer.yield_to_warnings(_telegraphs.active_count() > 0)
	if _snapshot.running:
		_fx_layer.sample_area_cues(float(_snapshot.tick - 1) + clampf(interpolation, 0.0, 1.0))
	if _previous_snapshot == null:
		return
	var weight := clampf(interpolation, 0.0, 1.0)
	_enemy_layer.present_frame(weight)
	for entry: CombatantSnapshot in _snapshot.actors:
		var id := entry.actor.actor.actor_id
		var current := entry.actor.position
		var previous: Vector2 = _previous_positions.get(id, current)
		_draw_positions[id] = previous.lerp(current, weight)
	if _player_rig != null and _player_snapshot != null:
		_player_rig.position = _presented_position(_player_snapshot)
		_place_player_markers()
	queue_redraw()


func _presented_position(entry: CombatantSnapshot) -> Vector2:
	return _draw_positions.get(entry.actor.actor.actor_id, entry.actor.position)


## Presentation identity only; callers need not inspect the concrete rig node name.
func player_actor_id() -> int:
	return -1 if _player_rig == null else _player_rig.actor_ref.actor_id


func drawn_actor_count() -> int:
	return _snapshot.actors.size()


func set_presentation_clock(paused: bool, speed: int) -> void:
	_presentation_paused = paused
	_presentation_speed = speed
	if _player_rig != null:
		_player_rig.set_presentation_clock(paused, speed)
	_enemy_layer.set_presentation_clock(paused, speed)
	_fx_layer.set_presentation_clock(paused, speed)
	_weapon_trail.set_clock(paused, speed)
	_floor_art.set_presentation_clock(paused, speed)


## Presentation-only D15-j mood for the Hollow Warden.
func set_boss_enraged(enraged: bool, animate: bool = true) -> void:
	if _boss_enraged == enraged:
		return
	_boss_enraged = enraged
	_enemy_layer.set_boss_enraged(enraged, animate)
	_floor_art.set_boss_enraged(enraged)
	queue_redraw()


## Resolved combat rows from the facade: enemy swings, flinches and deaths, then FX.
func apply_combat_events(rows: Array[Dictionary]) -> void:
	_enemy_layer.apply_events(rows)
	_telegraphs.apply_events(rows)
	_fx_layer.apply_events(rows)
	if _player_rig == null:
		return
	for row: Dictionary in rows:
		var event_type: StringName = StringName(str(row.get("type", "")))
		var generation: int = int(row.get("generation", -1))
		var actor_id: int = int(row.get("actor_id", -1))
		var ref := ActorRef.create(generation, actor_id)
		if event_type == SimEvent.ACTOR_DIED and _player_rig.actor_ref.equals(ref):
			# Validate the full generation-scoped identity before changing even
			# the visual anchor. play_death rejecting a stale ref is too late.
			var terminal_anchor: Variant = row.get("actor_position", null)
			if terminal_anchor is Vector2 and (terminal_anchor as Vector2).is_finite():
				_player_rig.position = terminal_anchor
			_player_rig.play_death(ref)
			_place_player_markers()
		elif event_type == SimEvent.ATTACK_HIT and int(row.get("target_id", -1)) == _player_rig.actor_ref.actor_id:
			_player_rig.play_hurt(ActorRef.create(generation, _player_rig.actor_ref.actor_id))


## Typed strikes begin at their scoped start event, never from a hit queued for
## a later cosmetic contact. Arrivals/deaths use the already resolved output.
func apply_typed_combat_events(rows: Array[Dictionary]) -> void:
	var rig := _player_rig as LiveRig
	var feedback: Array[Dictionary] = []
	var fx_only: Array[Dictionary] = []
	for row: Dictionary in rows:
		# Burn changes HP through the snapshot and keeps normal death rows.
		# Its hit row is a damage number, with no rig reaction or sound.
		if row.get("burn_pulse", false):
			if int(row.get("applied_damage", 0)) > 0:
				fx_only.append(row)
			continue
		if not _terminal_retained:
			_enemy_layer.apply_action_row(row)
			_telegraphs.apply_action_row(row)
		match row.get("type"):
			SimEvent.ACTION_STARTED, SimEvent.ACTION_CANCELLED:
				if rig != null:
					rig.apply_typed_action_event(row)
				if row.get("type") == SimEvent.ACTION_STARTED and not _terminal_retained:
					fx_only.append(row) # Active-skill cast cue; no contact.
					if audio != null:
						audio.apply_action(row)
				elif (row.get("type") == SimEvent.ACTION_CANCELLED
						and int(row.get("generation", -1)) == _snapshot.generation):
					_fx_layer.cancel_area_cue(int(row.get("actor_id", -1)), int(row.get("action_instance_id", 0)))
			SimEvent.PROJECTILE_RELEASED:
				if not _terminal_retained:
					if rig != null and _typed_player_family in V101W2WeaponVisuals.SHOOTER_FAMILIES:
						rig.apply_typed_action_event(row)
					feedback.append(row)
			SimEvent.ACTION_MISSED:
				if (rig != null and (_typed_player_family == &"dagger" or _typed_player_family in V101W2WeaponVisuals.PAIRED_FAMILIES)
						and row.get("origin_family_id") == _typed_player_family):
					rig.apply_typed_action_event(row)
				if row.get("delivery_kind") == ActionDef.PROJECTILE:
					feedback.append(row)
			SimEvent.ATTACK_HIT:
				if (rig != null and (_typed_player_family == &"dagger" or _typed_player_family in V101W2WeaponVisuals.PAIRED_FAMILIES)
						and row.get("origin_family_id") == _typed_player_family):
					rig.apply_typed_action_event(row)
				if int(row.get("applied_damage", 0)) > 0:
					feedback.append(row)
				elif row.get("delivery_kind") == ActionDef.PROJECTILE:
					# A simultaneous impact can consume the flight with no HP left
					# to subtract. Clear its bolt without hurt, sound or number.
					fx_only.append(row)
			SimEvent.ACTOR_DIED:
				feedback.append(row)
	_deliver_live_rows(feedback)
	if not fx_only.is_empty():
		_fx_layer.apply_events(fx_only)


## Normal gameplay only: the authoritative hit is already resolved, but
## outgoing feedback and linked enemy deaths wait for a visible attack key.
## Keep legacy immediate apply_combat_events for debug/direct projection.
func apply_live_combat_events(rows: Array[Dictionary]) -> void:
	if not (_player_rig is LiveRig) or _player_rig.is_dead():
		_deliver_live_rows(rows)
		return
	var player_id: int = _player_rig.actor_ref.actor_id
	var generation: int = _player_rig.actor_ref.generation
	var targets: Dictionary = {}
	var first_hit: Dictionary = {}
	for row: Dictionary in rows:
		if int(row.get("generation", -1)) != generation:
			continue
		if row.get("type") == SimEvent.ACTOR_DIED and int(row.get("actor_id", -1)) == player_id:
			# Death of the player is terminal and must not wait on a strike.
			while not _live_contacts.is_empty():
				_release_contact_front(true)
			_deliver_live_rows(rows)
			return
		if row.get("type") == SimEvent.ATTACK_HIT and int(row.get("actor_id", -1)) == player_id and int(row.get("target_id", -1)) != player_id:
			targets[int(row.get("target_id", -1))] = true
			if first_hit.is_empty():
				first_hit = row
	if first_hit.is_empty():
		_deliver_live_rows(rows)
		return
	var delayed: Array[Dictionary] = []
	var immediate: Array[Dictionary] = []
	for row: Dictionary in rows:
		var same_gen: bool = int(row.get("generation", -1)) == generation
		var outgoing: bool = same_gen and row.get("type") == SimEvent.ATTACK_HIT and int(row.get("actor_id", -1)) == player_id and targets.has(int(row.get("target_id", -1)))
		var linked_death: bool = same_gen and row.get("type") == SimEvent.ACTOR_DIED and targets.has(int(row.get("actor_id", -1)))
		if linked_death:
			_enemy_layer.defer_death_contact(row)
		if outgoing or linked_death:
			delayed.append(row)
		else:
			immediate.append(row)
	while _live_contacts.size() >= LIVE_CONTACT_QUEUE_CAP:
		# Protect a strike that has already begun; coalesce the oldest
		# waiting bundle instead of killing its active victim prematurely.
		var overflow_index: int = 1 if bool(_live_contacts[0]["started"]) and _live_contacts.size() > 1 else 0
		_release_contact_at(overflow_index, true)
	var target: Variant = first_hit.get("target_position", Vector2.INF)
	var aim: Vector2 = target if target is Vector2 else Vector2.INF
	var direction: float = (_player_rig as LiveRig).resolved_target_facing(aim)
	_live_contacts.append({"rows": delayed, "age": 0.0, "direction": direction, "generation": generation, "started": false})
	set_process(true)
	_try_start_contact()
	# Incoming hits still resolve immediately; the live rig may hold only its
	# cosmetic flinch during the brief protected outgoing contact.
	_deliver_live_rows(immediate)


func _deliver_live_rows(rows: Array[Dictionary]) -> void:
	if rows.is_empty():
		return
	apply_combat_events(rows)
	if audio != null:
		audio.apply_events(rows)


func _try_start_contact() -> void:
	if _live_contacts.is_empty() or _presentation_paused or not (_player_rig is LiveRig):
		return
	var front: Dictionary = _live_contacts[0]
	if bool(front["started"]) or int(front["generation"]) != _player_rig.actor_ref.generation:
		return
	front["started"] = (_player_rig as LiveRig).begin_live_contact(float(front["direction"]))


func _process(delta: float) -> void:
	advance_live_contacts(delta)


## The parent observes the contact latched by the child's previous rendered
## pose. This is not a timer that guesses when the animation will land.
func advance_live_contacts(delta: float) -> void:
	if _presentation_paused or _live_contacts.is_empty():
		return
	for bundle: Dictionary in _live_contacts:
		bundle["age"] = float(bundle["age"]) + maxf(0.0, delta)
	if not (_player_rig is LiveRig) or _player_rig.is_dead():
		while not _live_contacts.is_empty():
			_release_contact_front(true)
		return
	var front: Dictionary = _live_contacts[0]
	if bool(front["started"]) and (_player_rig as LiveRig).live_contact_ready():
		_release_contact_front(false)
	elif not bool(front["started"]) and float(front["age"]) >= LIVE_CONTACT_MAX_WAIT:
		_release_contact_front(true)
	# A started cue is bounded by its latched lead/contact frames, not a
	# wall-clock deadline that could expire before the next rendered frame.
	# Only waiting cues expire after a long hitch.
	while not _live_contacts.is_empty() and not bool(_live_contacts[0]["started"]) and float(_live_contacts[0]["age"]) >= LIVE_CONTACT_MAX_WAIT:
		_release_contact_front(true)
	_try_start_contact()


func _release_contact_front(fallback: bool) -> void:
	_release_contact_at(0, fallback)


func _release_contact_at(index: int, fallback: bool) -> void:
	var bundle: Dictionary = _live_contacts[index]
	_live_contacts.remove_at(index)
	var rows: Array[Dictionary] = bundle["rows"]
	for row: Dictionary in rows:
		if row.get("type") == SimEvent.ACTOR_DIED:
			_enemy_layer.release_death_contact(int(row.get("generation", -1)), int(row.get("actor_id", -1)))
	_deliver_live_rows(rows)
	if bool(bundle["started"]) and _player_rig is LiveRig:
		(_player_rig as LiveRig).finish_live_contact()
	if fallback:
		_contact_fallbacks += 1
	if _live_contacts.is_empty():
		set_process(false)


func live_contact_count() -> int:
	return _live_contacts.size()


func live_contact_fallbacks() -> int:
	return _contact_fallbacks


## Published reward events (EXP, loot) and the proposed level-up cue; anchored at the player.
func apply_published_event(event: Dictionary) -> void:
	var anchor: Vector2 = FxLayer.NO_ANCHOR
	if _player_snapshot != null:
		anchor = _presented_position(_player_snapshot)
	# The floating loot cue humanizes whatever text it is given: hand it the
	# readable wearable name instead of the internal template id.
	var worn := V101W2WearableVisuals.display_name(StringName(str(event.get("loot_template_id", ""))))
	if not worn.is_empty():
		event = event.duplicate()
		event["loot_template_id"] = worn
	_fx_layer.apply_reward(event, anchor)


func set_static_environment_cache(enabled: bool) -> void:
	_floor_art.set_static_cache_enabled(enabled)


func static_environment_cache_active() -> bool:
	return _floor_art.static_cache_active()


func static_environment_cache_revision() -> int:
	return _floor_art.static_cache_revision()


## Camera-only exterior dressing. This does not change ArenaDefinition or
## the authoritative spawn rectangle; the floor keeps its original bounds.
func set_camera_exterior(rect: Rect2) -> void:
	_floor_art.set_viewport_exterior(rect)


func environment_draw_op_estimate() -> int:
	return _floor_art.draw_object_count()


func set_reduced_effects(enabled: bool) -> void:
	_fx_layer.set_reduced_effects(enabled)
	_weapon_trail.reduced = enabled
	_enemy_layer.set_reduced_cosmetics(enabled or _calm_enemies)


## Keeps enemy idle cosmetics cheap whichever effects mode is chosen, now or later in a run.
func set_calm_enemies(enabled: bool) -> void:
	_calm_enemies = enabled
	_enemy_layer.set_reduced_cosmetics(enabled or _fx_layer.is_reduced())


## Only the typed visual binding changes. Gameplay definition stays Base.
func set_typed_player_family(family: StringName) -> void:
	if family == _typed_player_family:
		return
	_typed_player_family = family
	_weapon_trail.family = family
	_fx_player_id = -1
	if _player_rig is LiveRig:
		(_player_rig as LiveRig).set_typed_weapon_family(family)


## Committed facade read-model projection. Presentation never mutates this dictionary.
func set_player_equipment(equipment: Dictionary) -> void:
	if _player_equipment == equipment:
		return
	_player_equipment = equipment.duplicate(true)
	var weapon: Variant = equipment.get("weapon")
	_fx_layer.set_weapon_tier(int(weapon.get("tier", 1)) if weapon is Dictionary else 1)
	if _player_rig != null:
		_player_rig.apply_equipment(_player_equipment)


## Clears transient presentation state at a new run/profile boundary. Terminal death is retained
## until the caller explicitly starts the next generation or leaves the run.
func clear_presentation() -> void:
	_terminal_retained = false
	_live_contacts.clear()
	_contact_fallbacks = 0
	set_process(false)
	_fx_layer.clear()
	_enemy_layer.clear()
	_telegraphs.clear()
	_fx_player_id = -1
	_fx_boss_id = -1
	_previous_snapshot = null
	_previous_positions.clear()
	_pending_snapshot = false
	_draw_positions.clear()
	set_boss_enraged(false)
	if _player_rig != null:
		_clear_player_rig()
	queue_redraw()


func retain_terminal_presentation() -> void:
	_terminal_retained = true
	_telegraphs.clear()
	_fx_layer.clear_area_cues()
	if _typed_player_family != &"":
		_fx_layer.clear_typed_flights()


## Arena dressing for the run's area. Bounds and geometry never change.
func set_area(area_id: StringName) -> void:
	_floor_art.set_area(area_id)


func telegraph_layer() -> TelegraphLayer:
	return _telegraphs


func fx_layer() -> FxLayer:
	return _fx_layer


func enemy_layer() -> EnemyLayer:
	return _enemy_layer


func _sync_fx_bindings() -> void:
	var player_id: int = -1
	var boss_id: int = -1
	var class_id: StringName = &""
	for entry: CombatantSnapshot in _snapshot.actors:
		if entry.team == Combatant.Team.PLAYER:
			player_id = entry.actor.actor.actor_id
			class_id = entry.actor.definition_id
			if class_id == &"base":
				match _typed_player_family:
					&"wand": class_id = &"mage"
					&"sword", &"hammer", &"saber": class_id = &"warrior"
		elif BossCatalog.is_boss(entry.actor.definition_id):
			boss_id = entry.actor.actor.actor_id
	if player_id != _fx_player_id:
		_fx_player_id = player_id
		if player_id >= 0:
			_fx_layer.bind_player(player_id, class_id)
			if audio != null:
				audio.bind_player(player_id, class_id)
	if boss_id != _fx_boss_id:
		_fx_boss_id = boss_id
		if boss_id >= 0:
			_fx_layer.bind_boss(boss_id)
			if audio != null:
				audio.bind_boss(boss_id)


## F14 calls this on ATTACK_HIT; only the live player reference can animate the rig.
func play_combat_action(actor_ref: ActorRef, target_position: Vector2 = Vector2.INF) -> bool:
	if _player_rig == null or not _player_rig.actor_ref.equals(actor_ref) or _player_rig.is_dead():
		return false
	# Carry the direction with the cue instead of mirroring the current pose
	# before the rig determines whether the new action starts or queues.
	if _player_rig is LiveRig:
		var direction: float = (_player_rig as LiveRig).resolved_target_facing(target_position)
		return _player_rig.play_combat_action(actor_ref, direction)
	return _player_rig.play_combat_action(actor_ref)


func _clear_player_rig() -> void:
	# Administrative disappearance may occur in the same generation. Never
	# strand a body in the held-death state when dropping an old cue.
	for bundle: Dictionary in _live_contacts:
		for row: Dictionary in bundle["rows"]:
			if row.get("type") == SimEvent.ACTOR_DIED:
				_enemy_layer.release_death_contact(int(row.get("generation", -1)), int(row.get("actor_id", -1)))
	_live_contacts.clear()
	set_process(false)
	_player_snapshot = null
	if _player_rig != null:
		_weapon_trail.bind(null)
		remove_child(_player_rig)
		_player_rig.queue_free()
		_player_rig = null
	_place_player_markers()


## Read detached success facts only. A failed landing never paints a destination.
func _draw_target_effects() -> void:
	var tick := _snapshot.tick - 1
	if not _snapshot.running or tick < 0:
		return
	var violet := Color("d8a5ff")
	for entry: CombatantSnapshot in _snapshot.actors:
		if entry.mark_until >= tick:
			var point := _presented_position(entry) + Vector2.UP * 36.0
			for side in [-1.0, 1.0]:
				draw_polyline(PackedVector2Array([point + Vector2(side * 7, -15),
					point + Vector2(side * 24, 0), point + Vector2(side * 7, 15)]), Color("ff6998"), 3.0, true)
	if _player_snapshot == null:
		return
	var player := _player_snapshot
	var at := _presented_position(player)
	if player.charge_until >= tick:
		draw_colored_polygon(PackedVector2Array([at + Vector2(-34, -60), at + Vector2(-29, -52),
			at + Vector2(-34, -44), at + Vector2(-39, -52)]), violet)
	if player.blink_tick >= 0 and tick - player.blink_tick < 14:
		var shade := Color(violet, 0.65 * (1.0 - float(tick - player.blink_tick) / 14.0))
		for anchor: Vector2 in [player.blink_from, at]:
			draw_circle(anchor + Vector2(0, -63), 9, shade)
			draw_polyline(PackedVector2Array([anchor + Vector2(-13, -2), anchor + Vector2(0, -26),
				anchor + Vector2(4, -49), anchor + Vector2(20, -30)]), shade, 6, true)
			draw_line(anchor + Vector2(0, -26), anchor + Vector2(13, -1), shade, 5, true)
	if player.travel_tick >= 0 and tick - player.travel_tick < 8:
		var offset := Vector2.UP * 14
		draw_dashed_line(player.travel_from + offset, at + offset, violet, 3.0, 5.0)
	if player.refund_tick >= 0 and tick - player.refund_tick < 16:
		var radius := 35.0 - (tick - player.refund_tick)
		draw_arc(at + Vector2.UP * 35, radius, 0.2, TAU - 0.2, 20, Color("ff6998"), 3, true)


func _draw() -> void:
	_draw_target_effects()
	if _player_snapshot != null and _player_rig != null and not _player_rig.is_dead():
		var at := _presented_position(_player_snapshot)
		draw_set_transform(at, 0.0, Vector2(1.0, 0.27))
		draw_circle(Vector2.ZERO, 19.0, Color(0.02, 0.02, 0.045, 0.56), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
