class_name ClassPreview
extends Control
## Live, purely presentational preview of the real player rig for the menu. It owns a private
## SubViewport world, never touches the simulation, host or any save, and frees everything with
## itself. Where no renderer exists (headless) it shows the static baked portrait instead.

const LiveRig = preload("res://game/presentation/characters/live/live_player_rig.gd")
const SUPERSAMPLE: float = 2.0
const FIT_HEIGHT: float = 0.86
const FEET_LINE: float = 0.91
const ACTION_PERIOD: float = 3.4
const FIRST_ACTION_DELAY: float = 0.45

## Tests set this to build the live node tree under the headless dummy renderer.
static var force_live: bool = false

var class_id: StringName = &"warrior"
var live: bool = false
var loop_actions: bool = false
var still: bool = false
var rig: PlayerRig
var viewport: SubViewport
var _clock: float = 0.0
var _next_action: float = FIRST_ACTION_DELAY
var _extent: float = 140.0


static func can_render() -> bool:
	return DisplayServer.get_name() != "headless"


## `equipment` is the read-model equipment dictionary (slot -> entry).
static func create(p_class_id: StringName, equipment: Dictionary, extent: float, p_loop_actions: bool = false, p_still: bool = false) -> ClassPreview:
	var preview := ClassPreview.new()
	preview.class_id = p_class_id
	preview.still = p_still
	preview.loop_actions = p_loop_actions and not p_still
	preview._extent = extent
	preview.custom_minimum_size = Vector2(extent, extent)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.live = force_live or can_render()
	if preview.live:
		preview._build_live(equipment)
	else:
		preview._build_fallback()
	return preview


func _ready() -> void:
	if still:
		# The engine auto-enables scripts that implement _process on tree entry.
		# At parent ready, the mounted rig is already ready: disable both
		# no-op callbacks after registration, not only during construction.
		if is_instance_valid(rig):
			rig.set_process(false)
		set_process(false)


## One attack (Warrior) or cast (Mage) swing; ignored by the fallback portrait.
func play_action() -> void:
	if not still and rig != null and is_instance_valid(rig):
		var body := (rig as LiveRig).body_renderer()
		if body != null and (body.uses_neutral_w2_weapon() or body.get_loadout() in ["dagger", "gloves"]):
			# Selected Dagger/Gloves portraits hold still; only live action receipts authorize their beats.
			# Unregistered trial weapons also must not audition a borrowed Sword swing.
			return
		rig.play_combat_action(rig.actor_ref)


func _build_live(equipment: Dictionary) -> void:
	viewport = SubViewport.new()
	viewport.name = "PreviewViewport"
	var side: int = int(ceilf(_extent * SUPERSAMPLE))
	viewport.size = Vector2i(side, side)
	viewport.world_2d = World2D.new()
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if still else SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	rig = LiveRig.new()
	rig.name = "PreviewRig"
	rig.configure(ActorRef.create(1, 1), class_id)
	rig.apply_equipment(equipment)
	viewport.add_child(rig)
	_fit_rig(float(side))
	if still:
		# Freeze immediately, before mounting; _ready disables engine processing
		# after scene-tree entry. Keep UPDATE_ONCE for the neutral image.
		rig.set_presentation_clock(true, 1)
	var view := TextureRect.new()
	view.name = "PreviewImage"
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.texture = viewport.get_texture()
	add_child(view)


func _fit_rig(side: float) -> void:
	rig.set_display_scale(1.0)
	# Fit the idle AND action envelope so the new long sword/staff never
	# requires enlarging the viewport or changing the actor's proportions.
	var live_rig := rig as LiveRig
	var bounds: Rect2 = live_rig.neutral_bounds() if still else live_rig.preview_bounds()
	var factor: float = minf(side * FIT_HEIGHT / maxf(1.0, bounds.size.y), side * 0.92 / maxf(1.0, bounds.size.x))
	rig.set_display_scale(factor)
	if still:
		rig.position = Vector2.ONE * side * 0.5 - bounds.get_center() * factor
	else:
		rig.position = Vector2(side * 0.5 - bounds.get_center().x * factor, side * FEET_LINE)


func _build_fallback() -> void:
	var portrait := TextureRect.new()
	portrait.name = "PreviewFallback"
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var art_path: String = "res://assets/characters/rig/%s.png" % ("mage" if class_id == &"mage" else "warrior")
	portrait.texture = load(art_path) as Texture2D if ResourceLoader.exists(art_path) else null
	add_child(portrait)


func _process(delta: float) -> void:
	if not live or not loop_actions:
		return
	_clock += delta
	if _clock >= _next_action:
		_next_action = _clock + ACTION_PERIOD
		play_action()
