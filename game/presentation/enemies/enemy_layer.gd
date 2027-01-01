class_name EnemyLayer
extends Node2D
## Owns one EnemyView per live enemy actor (keyed by generation + actor id), depth-sorted by foot
## Y, plus the health bars drawn above every body. Mirrors SimulationSnapshot and resolved combat
## rows only: it never moves an actor, adds an enemy or invents an event.
##
## A removed actor is held for one frame ("unclaimed") so that an ACTOR_DIED row arriving right
## after the snapshot can still turn it into a death animation. Anything not claimed by then is an
## administrative despawn (wave clear, retry, stop) and disappears without a death.

const MAX_DYING: int = 24
const MAX_RELEASED_DYING_REDUCED: int = 8
const BAR_HEIGHT: float = 6.0
const BAR_GAP: float = 2.0
const R01Motion := preload("res://game/presentation/review/r01/r01_motion.gd")
## V101-D107 (temporary number): ordinary enemies with an R01 set use it from this stage wave.
const R01_FROM_WAVE: int = 11
## V101-D108: these spawn painted on any wave and change to R01 at half HP.
const TWO_FORM_BOSSES: Array[StringName] = [&"hollow_warden", &"mire_matron", &"quarry_colossus"]
## QA launch options that force one look for every enemy.
const FORCED_LOOK_FLAGS: Array[String] = ["--stock-actor-art", "--enemy-clarity", "--r01-enemy-motion", "--r01-actor-art"]
const EliteMark := preload("res://game/presentation/enemies/elite_mark.gd")
const BossCatalog := preload("res://game/presentation/enemies/boss_catalog.gd")

class Bars extends Node2D:
	var layer: EnemyLayer

	func _draw() -> void:
		if layer == null:
			return
		for entry: Dictionary in layer.bar_layout():
			var rect: Rect2 = entry["rect"]
			var fraction: float = entry["fraction"]
			draw_rect(rect.grow(1.5), VoidTokens.OUTLINE)
			draw_rect(rect, Color(0.09, 0.07, 0.13, 0.95))
			var fill: Color = VoidTokens.HP_GOOD if fraction > 0.5 else (VoidTokens.HP_LOW if fraction > 0.25 else VoidTokens.HP_CRITICAL)
			var w: float = rect.size.x * fraction
			if fraction > 0.0:
				draw_rect(Rect2(rect.position, Vector2(maxf(w, 1.0), rect.size.y)), fill)
				draw_rect(Rect2(rect.position, Vector2(maxf(w, 1.0), 1.5)), fill.lightened(0.35))
			var ticks: int = int(rect.size.x / 24.0)
			for k in range(1, ticks + 1):
				var x: float = rect.position.x + rect.size.x * float(k) / float(ticks + 1)
				draw_rect(Rect2(x - 0.5, rect.position.y, 1.0, rect.size.y), Color(0, 0, 0, 0.45))
			if entry.has("elite"):
				EliteMark.draw_plate(self, rect, entry["elite"], entry["label"])
			elif entry.has("label"):
				EliteMark.draw_plate(self, rect, entry.get("marker", &"miniboss"), entry["label"])

var _views: Dictionary = {}
var _limbo: Dictionary = {}
var _dying: Array[EnemyView] = []
var _generation: int = -1
var _snapshot_tick: int = 0
var _summon_due: Dictionary[int, int] = {}
var _enraged: bool = false
var _paused: bool = false
var _speed: int = 1
var _reduced_cosmetics: bool = false
var _bars: Bars
var _lod: int = 0
var _art_mode: R01Motion.Mode
var _clarity := false
var _two_forms := false
var _stage_wave: int = 0


func _init(art_mode: R01Motion.Mode = R01Motion.Mode.COMMAND_LINE) -> void:
	_art_mode = art_mode
	# Build the shared shape texture at start-up instead of on the first spawn.
	EnemyShapeBatch.texture()
	y_sort_enabled = true
	_bars = Bars.new()
	_bars.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bars.name = "Bars"
	_bars.layer = self
	_bars.z_index = 200
	_bars.y_sort_enabled = false
	add_child(_bars)


## The product's art rule (V101-D106 to D108): painted bodies, R01 for later waves and for a boss
## below half HP. A forced launch look wins over it.
func use_two_forms() -> void:
	load_motion_sets()
	var args := OS.get_cmdline_user_args()
	_two_forms = not FORCED_LOOK_FLAGS.any(func(flag: String) -> bool: return args.has(flag))


## V101-D110: the eight sets load when the enemy layer starts, not at a first spawn mid-fight.
static func load_motion_sets() -> void:
	for id: StringName in R01Motion.IDS:
		var sprite := R01Motion.create(id)
		if sprite != null:
			sprite.free()


## The stage wave of the next rendered snapshot (0 for none, as in Rift). Only spawns read it, so a
## living enemy keeps its look.
func set_stage_wave(wave: int) -> void:
	_stage_wave = wave


## Switches every living body at once. The shell has no setting for this (V101-D106); art tests and
## probes use it to compare looks. Forced launch looks take precedence.
func set_enemy_motion(enabled: bool, clarity: bool = false) -> void:
	var args := OS.get_cmdline_user_args()
	if FORCED_LOOK_FLAGS.any(func(flag: String) -> bool: return args.has(flag)):
		return
	var next := R01Motion.Mode.MOTION if enabled else R01Motion.Mode.COMMAND_LINE
	if (_art_mode == next and _clarity == clarity) or _art_mode in [R01Motion.Mode.STILL, R01Motion.Mode.STOCK]:
		return
	var mode_changed := _art_mode != next
	_art_mode = next
	_clarity = clarity
	for view: EnemyView in _views.values():
		if mode_changed or EnemyView.supports_enemy_clarity(view.profile_id):
			view.switch_body_art(next, clarity)
	_bars.queue_redraw()


static func key_of(generation: int, actor_id: int) -> int:
	return (generation << 32) | actor_id


## Live-enemy counts above which bodies drop to level 1 and level 2 detail.
const LOD_REDUCED_AT: int = 24
const LOD_MINIMAL_AT: int = 60


## Hysteresis: a level rises above its threshold and only drops 3 below it, so a count hovering
## at 24/25 or 60/61 does not flip every snapshot.
const LOD_HYSTERESIS: int = 3


func _lod_for(count: int, current: int = 0) -> int:
	var level: int = 2 if count > LOD_MINIMAL_AT else (1 if count > LOD_REDUCED_AT else 0)
	if level < current:
		var held: int = LOD_MINIMAL_AT if current == 2 else LOD_REDUCED_AT
		if count > held - LOD_HYSTERESIS:
			return current
	return level


func _process(_delta: float) -> void:
	flush_unclaimed()
	_prune_dying()
	_bars.queue_redraw()


# --- Snapshot ---------------------------------------------------------------------------------
func render(snapshot: SimulationSnapshot, interpolate: bool = false) -> void:
	if snapshot == null:
		return
	flush_unclaimed()
	if snapshot.generation != _generation:
		clear()
		_generation = snapshot.generation
	_snapshot_tick = snapshot.tick
	_summon_due.clear()
	var seen: Dictionary = {}
	for entry: CombatantSnapshot in snapshot.actors:
		if entry.team == Combatant.Team.PLAYER:
			continue
		var key: int = key_of(snapshot.generation, entry.actor.actor.actor_id)
		seen[key] = true
		if entry.actor.definition_id in [&"encounter_rift", &"lesson_rift"]:
			_summon_due[key] = entry.summon_due_tick
		var view: EnemyView = _views.get(key)
		if view == null:
			view = _spawn_view(entry)
			_views[key] = view
			if entry.elite_affix != &"":
				view.set_elite(entry.elite_affix)
		view.observe_snapshot(entry.actor, snapshot.generation, snapshot.tick, interpolate)
		view.observe_facing(entry.facing, snapshot.tick)
	for key: int in _views.keys():
		if not seen.has(key):
			var gone: EnemyView = _views[key]
			_views.erase(key)
			gone.visible = false
			_limbo[key] = gone
	var level: int = _lod_for(_views.size(), _lod)
	if level != _lod:
		_lod = level
		for view: EnemyView in _views.values():
			view.set_detail(level)
	_bars.queue_redraw()


func _spawn_view(entry: CombatantSnapshot) -> EnemyView:
	var view := EnemyView.new()
	view.name = "Enemy_%d_%d" % [entry.actor.actor.generation, entry.actor.actor.actor_id]
	var id: StringName = entry.actor.definition_id
	var mode := _art_mode
	var clarity := _clarity
	var boss_form: bool = _two_forms and id in TWO_FORM_BOSSES
	if _two_forms:
		var animated: bool = id in R01Motion.IDS and not boss_form and _stage_wave >= R01_FROM_WAVE
		mode = R01Motion.Mode.MOTION if animated else R01Motion.Mode.STOCK
		clarity = not animated
	view.configure(entry.actor.actor, id, mode, clarity)
	if boss_form:
		view.arm_second_form()
	view.set_presentation_clock(_paused, _speed)
	view.set_reduced_cosmetics(_reduced_cosmetics)
	view.set_enraged(_enraged, false)
	view.set_detail(_lod)
	add_child(view)
	return view


## Blends completed positions inside the frame; spawn and removal boundaries snap.
func present_frame(weight: float) -> void:
	for view: EnemyView in _views.values():
		view.present(weight)
	_bars.queue_redraw()


# --- Events -----------------------------------------------------------------------------------
## Consumes the facade's resolved rows. Rows from another generation are ignored. Returns how many
## rows changed a view. Only ATTACK_HIT and ACTOR_DIED are meaningful here.
func apply_events(rows: Array[Dictionary]) -> int:
	var applied: int = 0
	for row: Dictionary in rows:
		var generation: int = int(row.get("generation", -1))
		if generation != _generation:
			continue
		var kind: StringName = StringName(row.get("type", &""))
		if kind == SimEvent.ATTACK_HIT:
			var attacker: EnemyView = _live(generation, int(row.get("actor_id", 0)))
			# The windup already led into the strike. A later projectile arrival, a zone
			# pulse or a second target must not replay the swing.
			if attacker != null and attacker.has_windup() and row.get("typed", false):
				var pulse: bool = int(row.get("impact_index", 0)) > 0
				if attacker.is_winding_up() and not pulse:
					attacker.release_windup()
					applied += 1
					attacker = null
				elif attacker.is_attacking() or pulse or row.get("delivery_kind") == ActionDef.PROJECTILE:
					attacker = null
			var target_pos: Vector2 = row.get("target_position", EnemyView.NO_TARGET)
			if attacker != null and attacker.play_attack(attacker.actor_ref, target_pos):
				applied += 1
			var victim: EnemyView = _live(generation, int(row.get("target_id", 0)))
			if victim != null and victim.play_hurt(victim.actor_ref):
				applied += 1
		elif kind == SimEvent.ACTOR_DIED:
			if _kill(generation, int(row.get("actor_id", 0))):
				applied += 1
	return applied


## Typed action start/cancel/release rows drive the windup of kinds that have one.
func apply_action_row(row: Dictionary) -> void:
	if int(row.get("generation", -1)) != _generation:
		return
	var view: EnemyView = _live(_generation, int(row.get("actor_id", 0)))
	if view == null:
		return
	match row.get("type"):
		SimEvent.FRIENDLY_HEAL_PULSE:
			view.show_healing()
		SimEvent.ALLY_HEALED:
			var ally := _live(_generation,int(row.get("target_id",0)))
			if ally != null and int(row.get("healed_hp",0)) > 0:
				ally.show_healing()
		SimEvent.ACTION_STARTED:
			var ticks: int = int(row.get("release_tick", 0)) - int(row.get("start_tick", 0))
			view.play_windup(float(ticks) / float(CombatConstants.TICK_RATE))
			if row.has("area_impact_tick") and view.is_guarded_kind() and view.profile_id != &"gearwright":
				var exposed: Dictionary = AreaBossContent.record(view.profile_id).get("actions", {}).get(
					row.get("action_def_id"), {}).get("exposed", {})
				if not exposed.is_empty():
					view.set_guard_down(int(row["area_impact_tick"]), int(exposed["ticks"]))
		SimEvent.ACTION_CANCELLED:
			view.cancel_windup()
		SimEvent.PROJECTILE_RELEASED:
			view.release_windup()


func _live(generation: int, actor_id: int) -> EnemyView:
	return _views.get(key_of(generation, actor_id)) as EnemyView


func _kill(generation: int, actor_id: int, wait_for_contact: bool = false, anchor: Vector2 = Vector2.INF) -> bool:
	var key: int = key_of(generation, actor_id)
	var view: EnemyView = _views.get(key) as EnemyView
	if view == null:
		view = _limbo.get(key) as EnemyView
	if view == null or not view.play_death(view.actor_ref, wait_for_contact):
		return false
	if anchor.is_finite():
		view.position = anchor
	_views.erase(key)
	_limbo.erase(key)
	view.visible = true
	_dying.append(view)
	_trim_dying_visuals()
	return true


func _trim_dying_visuals() -> void:
	# Keep the existing hard cap. Prefer discarding an older released
	# corpse over a body still waiting for its confirmed contact.
	var released: int = 0
	for view: EnemyView in _dying:
		if not view.death_waiting_for_contact():
			released += 1
	while _dying.size() > MAX_DYING or (_reduced_cosmetics and released > MAX_RELEASED_DYING_REDUCED):
		var index: int = -1
		for i: int in _dying.size():
			if not _dying[i].death_waiting_for_contact():
				index = i
				break
		if index < 0:
			index = 0
		else:
			released -= 1
		var oldest: EnemyView = _dying[index]
		_dying.remove_at(index)
		oldest.hide()
		oldest.queue_free()


## Claim removed bodies before the next snapshot flushes limbo. They are
## excluded from live_count and bars immediately; only the death visual waits.
func defer_death_contact(row: Dictionary) -> bool:
	var generation: int = int(row.get("generation", -1))
	if generation != _generation or row.get("type") != SimEvent.ACTOR_DIED:
		return false
	var anchor: Variant = row.get("actor_position", Vector2.INF)
	return _kill(generation, int(row.get("actor_id", -1)), true, anchor if anchor is Vector2 else Vector2.INF)


func release_death_contact(generation: int, actor_id: int) -> void:
	for i: int in _dying.size():
		var view: EnemyView = _dying[i]
		if view.actor_ref.generation == generation and view.actor_ref.actor_id == actor_id and view.death_waiting_for_contact():
			view.release_death_contact()
			# A just-released body is the newest visible collapse even if
			# its authoritative death was claimed earlier. Do not cull it first.
			_dying.remove_at(i)
			_dying.append(view)
			_trim_dying_visuals()
			return


## Feedback may still use the measured height of a removed/deferred victim.
func feedback_view_for(ref: ActorRef) -> EnemyView:
	var key: int = key_of(ref.generation, ref.actor_id)
	var view: EnemyView = _views.get(key) as EnemyView
	if view == null:
		view = _limbo.get(key) as EnemyView
	if view == null:
		for dying: EnemyView in _dying:
			if dying.actor_ref.equals(ref):
				return dying
	return view


## Frees every removed actor that no death row claimed (administrative despawn).
func flush_unclaimed() -> void:
	for view: EnemyView in _limbo.values():
		view.queue_free()
	_limbo.clear()


func _prune_dying() -> void:
	for i in range(_dying.size() - 1, -1, -1):
		if _dying[i].death_finished():
			_dying[i].queue_free()
			_dying.remove_at(i)


## Removes every view, pending removal and death visual.
func clear() -> void:
	_summon_due.clear()
	for view: EnemyView in _views.values():
		view.hide()
		view.queue_free()
	for view: EnemyView in _limbo.values():
		view.hide()
		view.queue_free()
	for view: EnemyView in _dying:
		view.hide()
		view.queue_free()
	_views.clear()
	_limbo.clear()
	_dying.clear()
	_enraged = false
	_bars.queue_redraw()


# --- Boss mood and clock ----------------------------------------------------------------------
## Driven by the accepted boss_enraged event. The transformation plays once per false->true change.
func set_boss_enraged(enraged: bool, animate: bool = true) -> void:
	if enraged == _enraged:
		return
	_enraged = enraged
	for view: EnemyView in _views.values():
		view.set_enraged(enraged, animate)


func set_presentation_clock(paused: bool, speed: int) -> void:
	_paused = paused
	_speed = speed
	for view: EnemyView in _views.values():
		view.set_presentation_clock(paused, speed)
	for view: EnemyView in _dying:
		view.set_presentation_clock(paused, speed)


## The reduced-FX live profile also limits already-released cosmetic
## corpses and their draw work; never reduce the number of live enemies.
func set_reduced_cosmetics(enabled: bool) -> void:
	if _reduced_cosmetics == enabled:
		return
	_reduced_cosmetics = enabled
	for view: EnemyView in _views.values():
		view.set_reduced_cosmetics(enabled)
	for view: EnemyView in _limbo.values():
		view.set_reduced_cosmetics(enabled)
	for view: EnemyView in _dying:
		view.set_reduced_cosmetics(enabled)
	_trim_dying_visuals()


# --- Introspection ----------------------------------------------------------------------------
func live_count() -> int:
	return _views.size()


func unclaimed_count() -> int:
	return _limbo.size()


func dying_count() -> int:
	return _dying.size()


func view_for(actor_ref: ActorRef) -> EnemyView:
	return _live(actor_ref.generation, actor_ref.actor_id)


## Bar rectangles in layer space, nudged upward until no two bars overlap. V101-D118: an ordinary
## enemy shows one only once damaged; elites, minibosses and rifts always; a boss never, since the
## HUD plate owns its health.
func bar_layout() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var keys: Array = _views.keys()
	keys.sort()
	for key: int in keys:
		var view: EnemyView = _views[key]
		if BossCatalog.is_boss(view.profile_id):
			continue
		var nameplate := AreaCatalog.miniboss_display_name(view.profile_id)
		if view.hp_fraction >= 1.0 and view.elite_affix == &"" and nameplate.is_empty() and not _summon_due.has(key):
			continue
		var w: float = view.bar_width()
		var anchor: Vector2 = view.hp_bar_anchor()
		var item := {"rect": Rect2(anchor.x - w * 0.5, anchor.y - BAR_HEIGHT, w, BAR_HEIGHT), "fraction": view.hp_fraction}
		if view.elite_affix != &"":
			item["elite"] = view.elite_affix
			item["label"] = view.elite_label()
		elif _summon_due.has(key):
			var due := _summon_due[key]
			item["marker"] = &"rift"
			item["label"] = "Rift"
			if due >= 0:
				var seconds := ceili(float(maxi(0, due - _snapshot_tick)) / CombatConstants.TICK_RATE)
				item["label"] = "Break the rift · %ds" % seconds
		elif not nameplate.is_empty():
			item["label"] = nameplate
		if item.has("label"):
			item["label"] = tr(item["label"])
		items.append(item)
	var placed: Array[Rect2] = []
	for item: Dictionary in items:
		var rect: Rect2 = item["rect"]
		var guard: int = 0
		while guard < 40 and (_hits_any(rect, placed) or item.has("label")
				and _hits_any(EliteMark.plate_rect(rect, item["label"]), placed)):
			rect.position.y -= BAR_HEIGHT + BAR_GAP
			guard += 1
		item["rect"] = rect
		placed.append(rect.grow(BAR_GAP * 0.5))
		if item.has("label"):
			placed.append(EliteMark.plate_rect(rect, item["label"]))
	return items


func _hits_any(rect: Rect2, placed: Array[Rect2]) -> bool:
	for other: Rect2 in placed:
		if rect.intersects(other):
			return true
	return false
