extends "res://game/presentation/characters/runtime/rig/equipment_rig.gd"
## The reviewed body/rig remains the only body renderer. This extension
## projects the committed MVP item look onto separate existing fit geometry.
## It does not change the lock, bone lengths, gear stats or item definitions.
# Keep V0.9.2 muted violet, with the owner's bounded +10% underlay width.
# Body mass is shared in equipment_rig; do not scale skeleton or mounts.
const W1WeaponLooks := preload("res://game/presentation/characters/gear/w1_weapon_looks.gd")
const W2WeaponLooks := preload("res://game/presentation/characters/gear/v101_w2_weapon_visuals.gd")
const SlingshotVisual = preload("res://game/presentation/characters/live/slingshot_r01_visual.gd")
const Wearables = preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")
const LIVE_RIM := Color("6b6078")
const LIVE_RIM_WIDTH: float = 3.3
# Live equipment only: body strokes and circles already use AA.
const EQUIPMENT_AA_OPT_OUT: String = "--no-player-polygon-aa"
# V0.9.8: use the enemy art's dark ink for gear, and keep the locked
# graphite body readable with a slightly wider muted contrast rim.
# The fill widths, palette and sole/grip geometry are not changed.
const PLAYER_INK_OPT_OUT: String = "--no-player-ink"
const READABLE_RIM_WIDTH: float = 5.5
const GEAR_INK := VoidTokens.OUTLINE
const GEAR_INK_MIN: float = 2.0
const GEAR_INK_MAX: float = 4.5
const GEAR_HIGHLIGHT_WIDTH: float = 2.0
const GEAR_LIGHT := Vector2(-0.55, -0.83)
var _player_ink_enabled: bool = true
var _gear_ink_lines: Array[Line2D] = []
var _gear_highlights: Dictionary = {}
var _original_colors: Dictionary = {}
var _trinkets: Dictionary = {}
var _armor_tier: int = 0
var _trinket_key: StringName = &""
var _registered_sprite: Sprite2D
var _registered_template_id: StringName = &""
var _registered_loadout: String = ""
var _exact_w2_weapon: bool = false
var _glove_sprites: Array[Sprite2D] = []
var _glove_pair_bound := false
# Identity of what the cached sprites were built from; a different tier rebuilds them.
var _glove_atlas: Texture2D
var _slingshot_atlas: Texture2D
var _worn_ids: Dictionary = {}
var _slingshot_visual: SlingshotVisual
var _slingshot_bound := false
var _slingshot_drawing := false
var _worn_sprites: Dictionary = {}
var _worn: Dictionary = {}
## Legacy fit mounts hidden by worn pieces; recomputed only when looks change.
var _covered_mounts: Dictionary = {}
var _far_bracer: Sprite2D

func _ready() -> void:
    super._ready()
    for child: CanvasItem in _sword_parts:
        if child is Polygon2D:
            _original_colors[child] = child.color
    for child: Node in _staff.get_children():
        if child is Polygon2D:
            _original_colors[child] = child.color
    var bone := _part("BoneCharm","waist")
    _poly(bone,[Vector2(-8,2),Vector2(-1,2),Vector2(0,12),Vector2(4,18),Vector2(-2,22),Vector2(-9,18),Vector2(-5,12)],Color.WHITE)
    var ember := _part("EmberSigil","chest")
    _poly(ember,[Vector2(-10,0),Vector2(0,-8),Vector2(10,0),Vector2(0,8)],Color.WHITE)
    _poly(ember,[Vector2(-5,0),Vector2(0,-4),Vector2(5,0),Vector2(0,4)],Color.WHITE)
    var shard := _part("VoidShard","back_slot")
    shard.position = Vector2(22,18)
    _poly(shard,[Vector2(-9,0),Vector2(0,-7),Vector2(12,0),Vector2(0,7)],Color.WHITE)
    _poly(shard,[Vector2(-5,0),Vector2(0,-3),Vector2(7,0),Vector2(0,3)],Color.WHITE)
    _trinkets = {&"trinket_bone":bone,&"trinket_ember":ember,&"trinket_void":shard}
    set_equipment_antialiasing(not OS.get_cmdline_user_args().has(EQUIPMENT_AA_OPT_OUT))
    _build_gear_ink()
    set_player_ink_enabled(not OS.get_cmdline_user_args().has(PLAYER_INK_OPT_OUT))
    _set_visibility()

## Set once after construction, including gear hidden until equip.
## No new nodes, per-frame traversal, or global renderer changes.
func set_equipment_antialiasing(enabled: bool) -> void:
    for node: Node in find_children("*","Polygon2D",true,false):
        var poly := node as Polygon2D
        poly.antialiased = enabled

## Ink is a child of the existing fill polygon, so it inherits gear
## visibility, mounting, mirroring and layering. Never insert a sibling
## into the ordered weapon/staff/armor arrays used by recoloring and fit.
func _build_gear_ink() -> void:
    # Existing blade/guard and shaft/crystal housing only. Their authored
    # inner highlights and grips remain untouched.
    for index: int in [1,2]:
        _ink_polygon(_sword_parts[index] as Polygon2D,false)
    for index: int in [0,2]:
        _ink_polygon(_staff.get_child(index) as Polygon2D,false)
    for part: Node2D in _armor_parts:
        _ink_polygon(part.get_child(0) as Polygon2D,true)
    for part: Node2D in _trinkets.values():
        _ink_polygon(part.get_child(0) as Polygon2D,false)


static func gear_ink_width(points: PackedVector2Array) -> float:
    if points.size()<3:
        return 0.0
    var bounds := Rect2(points[0],Vector2.ZERO)
    for point: Vector2 in points:
        bounds = bounds.expand(point)
    return clampf(minf(bounds.size.x,bounds.size.y)*0.25,GEAR_INK_MIN,GEAR_INK_MAX)


## A single short inset bevel on an armor face, selected in local space.
## No per-frame lighting or geometry changes. Small faces omit the bevel.
static func gear_highlight_points(points: PackedVector2Array, ink_width: float) -> PackedVector2Array:
    if points.size()<3:
        return PackedVector2Array()
    var bounds := Rect2(points[0],Vector2.ZERO)
    var area: float = 0.0
    for i: int in points.size():
        bounds = bounds.expand(points[i])
        area += points[i].cross(points[(i+1)%points.size()])
    if absf(area)<0.001 or minf(bounds.size.x,bounds.size.y)<12.0:
        return PackedVector2Array()
    var winding: float = 1.0 if area>0.0 else -1.0
    var best: float = 0.0
    var result := PackedVector2Array()
    for i: int in points.size():
        var a: Vector2 = points[i]
        var b: Vector2 = points[(i+1)%points.size()]
        var edge: Vector2 = b-a
        if edge.length()<12.0:
            continue
        var outward: Vector2 = Vector2(edge.y,-edge.x).normalized()*winding
        var facing: float = outward.dot(GEAR_LIGHT.normalized())
        if facing<0.35:
            continue
        var score: float = facing*edge.length()
        if score<=best:
            continue
        var inset: Vector2 = -outward*(ink_width*0.5+1.5)
        var p0: Vector2 = a.lerp(b,0.22)+inset
        var p1: Vector2 = a.lerp(b,0.78)+inset
        # Keep the bevel inside even on tapered/concave faces.
        if not Geometry2D.is_point_in_polygon(p0,points) or not Geometry2D.is_point_in_polygon(p1,points) or not Geometry2D.is_point_in_polygon((p0+p1)*0.5,points):
            continue
        best = score
        result = PackedVector2Array([p0,p1])
    return result


func _ink_polygon(poly: Polygon2D, with_highlight: bool) -> void:
    if poly==null or poly.polygon.size()<3:
        return
    var width: float = gear_ink_width(poly.polygon)
    var ink := Line2D.new()
    ink.name = "LiveGearInk"
    ink.points = poly.polygon
    ink.closed = true
    ink.width = width
    ink.default_color = GEAR_INK
    ink.joint_mode = Line2D.LINE_JOINT_ROUND
    ink.antialiased = true
    poly.add_child(ink)
    _gear_ink_lines.append(ink)
    if with_highlight:
        var bevel: PackedVector2Array = gear_highlight_points(poly.polygon,width)
        if bevel.size()==2:
            var highlight := Line2D.new()
            highlight.name = "LiveGearBevel"
            highlight.points = bevel
            highlight.width = GEAR_HIGHLIGHT_WIDTH
            highlight.default_color = poly.color.lightened(0.35)
            highlight.begin_cap_mode = Line2D.LINE_CAP_ROUND
            highlight.end_cap_mode = Line2D.LINE_CAP_ROUND
            highlight.antialiased = true
            poly.add_child(highlight)
            _gear_highlights[poly] = highlight
            _gear_ink_lines.append(highlight)


func set_player_ink_enabled(enabled: bool) -> void:
    _player_ink_enabled = enabled
    for line: Line2D in _gear_ink_lines:
        line.visible = enabled
    queue_redraw()


func player_ink_enabled() -> bool:
    return _player_ink_enabled


func live_rim_width() -> float:
    return READABLE_RIM_WIDTH if _player_ink_enabled else LIVE_RIM_WIDTH


func gear_ink_lines() -> Array[Line2D]:
    return _gear_ink_lines.duplicate()


func _recolor(parts: Array,colors: Array[Color]) -> void:
    for i: int in mini(parts.size(),colors.size()):
        var poly := parts[i] as Polygon2D
        if poly != null:
            poly.color = colors[i]

func apply_looks(looks: Dictionary) -> void:
    var weapon: GearDisplay.Entry = looks[GearDisplay.SLOT_WEAPON]
    var armor: GearDisplay.Entry = looks[GearDisplay.SLOT_ARMOR]
    var trinket: GearDisplay.Entry = looks[GearDisplay.SLOT_TRINKET]
    var w2 := W2WeaponLooks.find_trial_look(weapon.template_id, weapon.weapon_family, weapon.slot)
    _exact_w2_weapon = w2 != null
    var registered := W2WeaponLooks.registered_trial(w2)
    _apply_gloves(registered if w2 != null and w2.family_id in V101W2WeaponVisuals.PAIRED_FAMILIES else {})
    _apply_slingshot(registered if w2 != null and w2.family_id == &"slingshot" else {})
    if _glove_pair_bound or _slingshot_bound:
        _apply_registered_weapon(&"", {})
    elif w2 == null:
        _apply_registered_weapon(weapon.template_id, W1WeaponLooks.find_look(weapon.template_id))
    else:
        _apply_registered_weapon(w2.template_id, registered)
    # Keep the legacy sword/staff polygon envelope as fallback; tier colors follow
    # GearDisplay. Detailed tier silhouettes remain a separate art pass.
    for node: Polygon2D in _original_colors:
        node.color = _original_colors[node]
    if weapon.known and weapon.tier>0:
        _recolor(_sword_parts,[weapon.secondary.darkened(0.45),weapon.secondary,weapon.primary,weapon.accent,BODY_PRIMARY])
        _recolor(_staff.get_children(),[weapon.secondary.darkened(0.25),weapon.accent,weapon.primary,weapon.accent,weapon.secondary.darkened(0.45)])
    _armor_tier = armor.tier if armor.known else 0
    for part: Node2D in _armor_parts:
        var mount := String(part.get_parent().name)
        for child: Node in part.get_children():
            if child is Polygon2D:
                var poly := child as Polygon2D
                poly.color = armor.secondary if mount.begins_with("boot_") or mount=="waist" else armor.primary
    for slot: StringName in Wearables.WORN_SLOTS:
        _apply_wearable(slot, looks.get(slot))
    _sync_wearables()
    _trinket_key = trinket.icon_key if trinket.known else &""
    for key: StringName in _trinkets:
        var part: Node2D = _trinkets[key]
        for i: int in part.get_child_count():
            var poly := part.get_child(i) as Polygon2D
            if poly != null:
                poly.color = trinket.primary if i==0 else trinket.accent
    # Existing fill colors remain authoritative. Recolor the bevel only
    # at the same equipment update boundary, not on animation frames.
    for poly: Polygon2D in _gear_highlights:
        var highlight: Line2D = _gear_highlights[poly]
        highlight.default_color = poly.color.lightened(0.35)
    set_armor(_armor_tier>0)

func _apply_registered_weapon(template_id: StringName, look: Dictionary) -> void:
    # A rejected row can repeat the current template ID. Cache only admitted
    # registrations so a mismatched family/slot immediately clears the old prop.
    var approved_id := &"" if look.is_empty() else template_id
    if approved_id == _registered_template_id:
        return
    _registered_template_id = approved_id
    _registered_loadout = String(look.get("loadout", ""))
    if look.is_empty():
        if _registered_sprite != null:
            _registered_sprite.texture = null
        return
    if _registered_sprite == null:
        _registered_sprite = Sprite2D.new()
        _registered_sprite.name = "RegisteredWeapon"
        _registered_sprite.centered = false
        _registered_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        _weapon.add_child(_registered_sprite)
        _weapon.move_child(_registered_sprite, 0) # Draw under the original front hand cap.
    # A one-piece ranged weapon uses the same main-hand grip as the multipart sling.
    var ranged := _registered_loadout == "slingshot"
    var holder := mount_node("main_hand") if ranged else _weapon
    if _registered_sprite.get_parent() != holder:
        _registered_sprite.reparent(holder, false)
        if not ranged:
            _weapon.move_child(_registered_sprite, 0)
    _registered_sprite.z_index = 5 if ranged else 0
    var pixels := AtlasTexture.new()
    pixels.atlas = look["atlas"]
    pixels.region = look["region"]
    pixels.filter_clip = true
    _registered_sprite.texture = pixels
    _registered_sprite.offset = -Vector2(look["pivot"])
    _registered_sprite.rotation_degrees = look["rotation_degrees"]
    _registered_sprite.scale = look["scale"]


func _apply_gloves(look: Dictionary) -> void:
    _glove_pair_bound = not look.is_empty()
    if not _glove_pair_bound or (not _glove_sprites.is_empty() and look["atlas"] == _glove_atlas):
        return
    _release(_glove_sprites)
    _glove_sprites.clear()
    _glove_atlas = look["atlas"]
    for part: Dictionary in look["parts"]:
        var cell := AtlasTexture.new()
        cell.atlas = look["atlas"]
        cell.region = part["region"]
        cell.filter_clip = true
        var sprite := Sprite2D.new()
        sprite.name = "EmberguardFront" if part["mount"] == "main_hand" else "EmberguardFar"
        sprite.centered = false
        sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        sprite.texture = cell
        sprite.offset = -Vector2(part["pivot"])
        # Tier rows register each hand; the Tier I pair shares one rotation and scale.
        sprite.rotation_degrees = part.get("rotation_degrees", look["rotation_degrees"])
        sprite.scale = part.get("scale", look["scale"])
        sprite.z_index = part["z"]
        sprite.hide()
        mount_node(part["mount"]).add_child(sprite)
        _glove_sprites.append(sprite)


func _apply_slingshot(look: Dictionary) -> void:
    _slingshot_bound = not look.is_empty()
    if not _slingshot_bound or (_slingshot_visual != null and look["atlas"] == _slingshot_atlas):
        return
    if _slingshot_visual != null:
        _slingshot_visual.release()
        remove_child(_slingshot_visual)
        _slingshot_visual.queue_free()
    _slingshot_atlas = look["atlas"]
    _slingshot_visual = SlingshotVisual.new()
    add_child(_slingshot_visual)
    _slingshot_visual.bind(look["atlas"], mount_node("main_hand"), mount_node("off_hand"), look.get("parts", []))


## Create each slot's sprites once; a missing or mismatched entry hides them.
func _apply_wearable(slot: StringName, entry: GearDisplay.Entry) -> void:
    var parts: Array[Dictionary] = []
    if entry != null:
        parts = Wearables.parts(entry.template_id, entry.tier, slot)
    _worn[slot] = not parts.is_empty()
    if parts.is_empty() or (_worn_sprites.has(slot) and _worn_ids.get(slot) == entry.template_id):
        return
    _release(_worn_sprites.get(slot, []))
    if slot == &"gloves":
        _far_bracer = null
    _worn_ids[slot] = entry.template_id
    var sprites: Array[Sprite2D] = []
    for part: Dictionary in parts:
        var cell := AtlasTexture.new()
        cell.atlas = part["atlas"]
        cell.region = part["region"]
        cell.filter_clip = true
        var sprite := Sprite2D.new()
        sprite.name = "Wearable_" + String(part["part_id"])
        sprite.centered = false
        sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        sprite.texture = cell
        sprite.offset = -Vector2(part["pivot"])
        sprite.rotation_degrees = part["rotation_degrees"]
        sprite.scale = Vector2.ONE * float(part["scale"])
        sprite.z_index = part["z"]
        sprite.hide()
        mount_node(part["mount"]).add_child(sprite)
        sprites.append(sprite)
        if part["part_id"] == "bracer_l":
            # Painted by the body pass instead (_draw_far_cuff); the node only
            # holds the registration and its visibility.
            sprite.visibility_layer = 0
            _far_bracer = sprite
        elif entry.tier == Wearables.TIER and slot in [&"boots", &"gloves"]:
            var lining := Wearables.LeatherLining.new()
            lining.boot = slot == &"boots"
            lining.show_behind_parent = true
            sprite.add_child(lining)
    _worn_sprites[slot] = sprites


func _release(sprites: Array) -> void:
    for sprite: Sprite2D in sprites:
        sprite.get_parent().remove_child(sprite)
        sprite.queue_free()


## Sprite visibility and covered mounts change only with looks or body-only mode.
func _sync_wearables() -> void:
    _covered_mounts.clear()
    for slot: StringName in _worn_sprites:
        for sprite: Sprite2D in _worn_sprites[slot]:
            sprite.visible = _worn[slot] and not _hidden
        if _worn[slot]:
            for mount: String in Wearables.covered_mounts(slot):
                _covered_mounts[mount] = true


func set_body_only(value: bool) -> void:
    super.set_body_only(value)
    _sync_wearables()


func wearable_sprites(slot: StringName) -> Array[Sprite2D]:
    var result: Array[Sprite2D] = []
    result.assign(_worn_sprites.get(slot, []))
    return result


func sample_equipment(pose: Dictionary, gear: String, draw_weight: float = 0.0) -> void:
    _slingshot_drawing = gear == "slingshot" and draw_weight > 0.0
    super.sample_equipment(pose, gear, draw_weight)


func slingshot_fork() -> Sprite2D:
    return _slingshot_visual.fork() if _slingshot_visual != null else null


func registered_glove_sprites() -> Array[Sprite2D]:
    return _glove_sprites.duplicate()


func registered_weapon_sprite() -> Sprite2D:
    return _registered_sprite


func uses_neutral_w2_weapon() -> bool:
    return (_exact_w2_weapon and _registered_loadout.is_empty() and not _glove_pair_bound
        and (not _slingshot_bound or _loadout != "slingshot"))


func _set_visibility() -> void:
    super._set_visibility()
    # Missing art or a not-yet-matched family/pose must never show a different weapon.
    # This hides only the held prop container, not the body wrist, hands or other mounts.
    var dagger := (_exact_w2_weapon and _loadout == "dagger" and _registered_loadout == "dagger"
        and _registered_sprite != null and _registered_sprite.texture != null)
    if dagger:
        _weapon.visible = not _hidden
    elif _exact_w2_weapon and (uses_neutral_w2_weapon() or _loadout != _registered_loadout):
        _weapon.hide()
    if _slingshot_visual != null:
        _slingshot_visual.show_pose(_slingshot_bound and _loadout == "slingshot" and not _hidden, _slingshot_drawing)
    var show_gloves := _exact_w2_weapon and _glove_pair_bound and _loadout == "gloves" and not _hidden
    for sprite: Sprite2D in _glove_sprites:
        sprite.visible = show_gloves
    # The far gauntlet sits behind the body; its armor cuff (painted with the
    # far arm) would cover the gauntlet, so hide it meanwhile.
    if _far_bracer != null:
        _far_bracer.visible = _worn[&"gloves"] and not _hidden and not show_gloves
    queue_redraw()
    if _registered_sprite != null:
        var held := (_loadout == "slingshot" and not _hidden) or _weapon.visible
        var show_registered := held and _registered_sprite.texture != null and _loadout == _registered_loadout
        _registered_sprite.visible = show_registered
        if _loadout == "sword" or dagger:
            for i: int in range(_sword_parts.size() - 1):
                _sword_parts[i].visible = not dagger and not show_registered
        if dagger:
            # One shared foreground: no legacy blade, original hand cap stays over the grip.
            _sword_parts.back().visible = _weapon.visible
        for i: int in range(_staff.get_child_count() - 1):
            var stock_part := _staff.get_child(i) as CanvasItem
            stock_part.visible = not (show_registered and _loadout == "staff")
    # MVP armor is one existing slot, not a newly invented helmet/boot item.
    # Hide the fitting helmet; leather has a light kit, heavier armor has
    # separate leg/boot/shoulder geometry. Bare character remains unpainted.
    for part: Node2D in _armor_parts:
        var mount := String(part.get_parent().name)
        var light_kit := mount=="chest" or mount=="waist" or mount.begins_with("forearm_")
        part.visible = _armor and not _hidden and mount!="helmet_center" and (_armor_tier>=2 or light_kit) and not _covered_mounts.has(mount)
    for key: StringName in _trinkets:
        var part: Node2D = _trinkets[key]
        part.visible = not _hidden and key==_trinket_key

# A child canvas item draws either over or under the whole body, so the far cuff
# is painted here, between the far arm and the torso. Body geometry, order and
# motion stay as locked.
func _arm_draw(side: String,color: Color) -> void:
    super._arm_draw(side,color)
    if side=="l":
        _draw_far_cuff()
        draw_set_transform(Vector2.ZERO,0.0,Vector2(-1.0 if _left else 1.0,1.0))

## Same pixels as the mounted sprite; its local chain carries the facing mirror.
func _draw_far_cuff() -> void:
    if _far_bracer == null or not _far_bracer.visible:
        return
    draw_set_transform_matrix(far_cuff_transform())
    if _worn_ids[&"gloves"] == Wearables.template_id(&"gloves"):
        Wearables.LeatherLining.draw_cuff(self)
    draw_texture(_far_bracer.texture,_far_bracer.offset)

func far_cuff_transform() -> Transform2D:
    var xf := _far_bracer.transform
    var node := _far_bracer.get_parent() as Node2D
    while node != self:
        xf = node.transform * xf
        node = node.get_parent() as Node2D
    return xf

func mount_node(id: String) -> Node2D:
    return _mounts.get(id) as Node2D

func joint_node(id: String) -> Node2D:
    return _joints.get(id) as Node2D

func weapon_node() -> Node2D:
    return _weapon

func equipped_armor_tier() -> int:
    return _armor_tier

func equipped_trinket_key() -> StringName:
    return _trinket_key

# A muted silhouette underlay matched to the shared production fill geometry.
# No light/shader, new body node, boot stripe or changes to solved joints.
func _draw() -> void:
    if _pose.is_empty():
        return
    var rim_width: float = live_rim_width()
    draw_set_transform(Vector2.ZERO,0.0,Vector2(-1.0 if _left else 1.0,1.0))
    for side: String in ["l","r"]:
        _capsule(_pose["hip"],_pose[side+"_knee"],body_stroke_width(18.0)+rim_width,LIVE_RIM)
        _capsule(_pose[side+"_knee"],bare_draw_tip(side),body_stroke_width(16.0)+rim_width,LIVE_RIM)
        _capsule(_pose["shoulder"],_pose[side+"_elbow"],body_stroke_width(15.0)+rim_width,LIVE_RIM)
        _capsule(_pose[side+"_elbow"],_pose[side+"_wrist"],body_stroke_width(14.0)+rim_width,LIVE_RIM)
        draw_circle(_pose[side+"_wrist"],9.0+rim_width*0.5,LIVE_RIM,true,-1.0,true)
    _capsule(_pose["hip"],_pose["neck"],body_stroke_width(21.0)+rim_width,LIVE_RIM)
    _capsule(_pose["neck"],_pose["head"],body_stroke_width(15.0)+rim_width,LIVE_RIM)
    draw_circle(_pose["head"],Motion.HEAD_RADIUS+rim_width*0.5,LIVE_RIM,true,-1.0,true)
    draw_set_transform(Vector2.ZERO)
    super._draw()
