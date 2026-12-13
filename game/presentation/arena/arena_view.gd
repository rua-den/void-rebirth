class_name ArenaView
extends Node2D
## Minimal arena presentation. Mirrors SimulationSnapshot values only (never reads node state
## back, never moves an actor): render(snapshot) stores a copy and redraws. Placeholder v0 SVGs
## from assets/ by definition id; colored circles when a texture is missing.

const FloorArt = preload("res://game/presentation/environment/arena_floor_art.gd")
const EnemyArt = preload("res://game/presentation/enemies/enemy_art.gd")
const _BAR_GAP: float = 4.0
const _PLAYER_RIG_SCALE: float = 2.0

var arena: ArenaDefinition = ArenaDefinition.fixture()
var _snapshot: SimulationSnapshot = SimulationSnapshot.new()
var _floor_art := FloorArt.new()
var _enemy_art := EnemyArt.new()
var _boss_enraged: bool = false
var _player_rig: StickmanRig
var _player_snapshot: CombatantSnapshot
var _presentation_paused: bool = false
var _presentation_speed: int = 1


func _ready() -> void:
	_enemy_art.load_textures()
	_floor_art.load_texture()


## Stores the host's independent value snapshot and requests a redraw.
func render(snapshot: SimulationSnapshot) -> void:
	_snapshot = snapshot
	var player_entry: CombatantSnapshot
	for entry: CombatantSnapshot in snapshot.actors:
		if entry.team == Combatant.Team.PLAYER:
			player_entry = entry
			break
	if player_entry == null:
		_clear_player_rig()
	else:
		if _player_rig == null or not _player_rig.actor_ref.equals(player_entry.actor.actor) or _player_rig.class_id != player_entry.actor.definition_id:
			_clear_player_rig()
			_player_rig = StickmanRig.new()
			_player_rig.name = "PlayerStickmanRig"
			_player_rig.configure(player_entry.actor.actor, player_entry.actor.definition_id)
			_player_rig.set_display_scale(_PLAYER_RIG_SCALE)
			_player_rig.set_presentation_clock(_presentation_paused, _presentation_speed)
			add_child(_player_rig)
		_player_rig.observe_snapshot(player_entry.actor, snapshot.generation, snapshot.tick)
		_player_snapshot = player_entry
	queue_redraw()


func drawn_actor_count() -> int:
	return _snapshot.actors.size()


func set_presentation_clock(paused: bool, speed: int) -> void:
	_presentation_paused = paused
	_presentation_speed = speed
	if _player_rig != null:
		_player_rig.set_presentation_clock(paused, speed)


## Presentation-only D15-j mood for the Hollow Warden.
func set_boss_enraged(enraged: bool) -> void:
	if _boss_enraged == enraged:
		return
	_boss_enraged = enraged
	queue_redraw()


## F14 calls this on ATTACK_HIT; only the live player reference can animate the rig.
func play_combat_action(actor_ref: ActorRef) -> bool:
	return _player_rig != null and _player_rig.play_combat_action(actor_ref)


func _clear_player_rig() -> void:
	_player_snapshot = null
	if _player_rig != null:
		remove_child(_player_rig)
		_player_rig.queue_free()
		_player_rig = null


func _draw() -> void:
	var rect := Rect2(-arena.half_extents, arena.half_extents * 2.0)
	_floor_art.draw(self, rect)
	for entry: CombatantSnapshot in _snapshot.actors:
		if entry.team != Combatant.Team.PLAYER:
			_draw_actor(entry)
	if _player_snapshot != null and _player_rig != null:
		_draw_health_bar(_player_snapshot, _player_rig.visual_height(), 36.0)


func _draw_actor(entry: CombatantSnapshot) -> void:
	var height: float = _enemy_art.draw(self, entry, _boss_enraged)
	_draw_health_bar(entry, height)


func _draw_health_bar(entry: CombatantSnapshot, visual_height: float, min_width: float = 24.0) -> void:
	var pos: Vector2 = entry.actor.position
	var bar_w: float = maxf(min_width, entry.radius * 1.7)
	var bar_pos := Vector2(pos.x - bar_w * 0.5, pos.y - visual_height - _BAR_GAP)
	var fraction: float = 0.0 if entry.actor.max_hp <= 0 else clampf(float(entry.actor.hp) / float(entry.actor.max_hp), 0.0, 1.0)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, 3.0)), Color(0.0, 0.0, 0.0, 0.7))
	draw_rect(Rect2(bar_pos, Vector2(bar_w * fraction, 3.0)), Color("4fd16a") if entry.team == Combatant.Team.PLAYER else Color("ff5a4f"))
