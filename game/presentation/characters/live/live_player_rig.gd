extends StickmanRig
## Normal-launch V0.9 adapter. Reuses the existing PlayerRig event priority,
## bounded pending action, snapshot identity, pause and presentation clock.
## It builds ONE locked renderer instead of instancing a hidden legacy rig.
const Body = preload("res://game/presentation/characters/live/live_equipment_rig.gd")
const WeaponLooks = preload("res://game/presentation/characters/gear/v101_w2_weapon_visuals.gd")
const ATLAS_FLAG := "--warrior-body-atlas"
const ATLAS_BODY_PATH := "res://game/presentation/characters/live/live_atlas_body.gd"
const R01 := preload("res://game/presentation/review/r01/r01_skins.gd")
const R01_BODY_PATH := "res://game/presentation/review/r01/r01_kane_body.gd"
const SlingshotVisual = preload("res://game/presentation/characters/live/slingshot_r01_visual.gd")
const MotionSampler = preload("res://game/presentation/characters/live/live_motion_sampler.gd")
const DaggerCue = preload("res://game/presentation/characters/live/dagger_contact_cue.gd")
const DaggerTrack = preload("res://game/presentation/characters/live/dagger_motion_track.gd")
const GlovesTrack = preload("res://game/presentation/characters/live/gloves_motion_track.gd")
const TrialActions = preload("res://game/content/definitions/v101_w2_trial_weapon_definitions.gd")
const RigMotion = preload("res://game/presentation/characters/runtime/motion/motion_library.gd")
const LOGICAL_TO_RIG := 0.2
const ANCHOR_MOUNTS := {
    &"BodyAnchor":"chest",&"TrinketAnchor":"waist",
    &"BackShoulderAnchor":"shoulder_l",&"FrontShoulderAnchor":"shoulder_r",
    &"BackHand":"off_hand",&"FrontHand":"main_hand",
    &"BackAnkleAnchor":"boot_l",&"FrontAnkleAnchor":"boot_r"
}
const ANCHOR_JOINTS := {
    &"HipAnchor":"hip",&"NeckAnchor":"neck",&"HeadAnchor":"head",
    &"BackElbowAnchor":"l_elbow",&"FrontElbowAnchor":"r_elbow",
    &"BackKneeAnchor":"l_knee",&"FrontKneeAnchor":"r_knee"
}
var _motion := MotionSampler.new()
var _body: Body
var _motion_ready := false
var _render_pose: Dictionary = {}
var _render_clip := ""
var _render_gear := "none"
# Live resolved strikes have a short authored anticipation and a latched
# contact key. Preview and legacy play_combat_action retain their full clips.
const LIVE_SLASH_LEAD: float = 0.125
const LIVE_SLASH_CONTACT: float = 0.225
const LIVE_CAST_LEAD: float = 0.20
const LIVE_CAST_CONTACT: float = 0.32
var _live_contact_active := false
var _live_contact_reached := false
var _live_contact_first_frame := false
var _live_hurt_pending := false
var _typed_family: StringName = &""
var _dagger_equipped := false
var _gloves_equipped := false
var _slingshot_equipped := false
var _slingshot_drawing := false
# Keep one admitted recoil through a presentation frame even when 4× consumes
# several resolved ticks before drawing. Zero means no pending recoil.
var _slingshot_recoil_face := 0.0
# Only the displayed skeleton may use the shot side; _facing remains START
# and movement authority until the existing facing window closes.
var _body_shot_face := 0.0
var _gloves_hit_tick := -1
var _off_hand_strike := false
var _gloves_recover_tick := -1
var _gloves_recover_from: Dictionary = {}
# V101-D76 class active: ticks the arm takes to draw back after a landed
# strike, and how long a landed strike still outranks the cosmetic flinch.
const CLASS_DRAW_BACK_TICKS: int = 3
const CLASS_CONTACT_GUARD_TICKS: int = 10
const CLASS_DRAW_BACK_S: float = 0.10 # The punch clip's own drawn-back key.
# V101-D79: the hero walks during a class cast; these controls then follow the walk.
const LEG_CONTROLS: Array[String] = ["h","rx","rl","rf","lx","ll","lf","rise"]
var _dagger_cue := DaggerCue.new()
var _dagger_attempt := -1
var _dagger_character: StringName = &""
var _dagger_plan: Array[int] = []
var _dagger_active := false
var _dagger_confirmed := -1
var _dagger_contact_tick := -1
var _dagger_recover_from: Dictionary = {}
var _dagger_recover_tick := -1
var _typed_action: Dictionary = {}
var _slingshot_facing_window: Dictionary = {}
var _last_typed_action_id: int = 0
var _resolved_tick: int = -1
var _restored_pose_unknown := false

func _ready() -> void:
    _apply_gear()
    _apply_facing()
    _sync_body()

func _build_rig() -> void:
    for child: Node in get_children():
        remove_child(child)
        child.free()
    _render_pose.clear()
    _body_shot_face = 0.0
    _motion_ready = _motion.load_library()
    if not _motion_ready:
        push_error("Locked player motion load failed: "+_motion.library.error)
        return
    _body = _build_body_renderer()
    _body.name = "LockedCharacterBody"
    _body.scale = Vector2.ONE*LOGICAL_TO_RIG
    add_child(_body)

# Keep the stock renderer and asset load path for the default or Mage.
func _build_body_renderer() -> Body:
    if class_id==&"warrior" and OS.get_cmdline_user_args().has(ATLAS_FLAG) and ResourceLoader.exists(ATLAS_BODY_PATH):
        var atlas_script := load(ATLAS_BODY_PATH) as Script
        if atlas_script!=null and atlas_script.can_instantiate():
            var atlas_renderer := atlas_script.new() as Body
            if atlas_renderer!=null:
                return atlas_renderer
    if class_id==&"base" and R01.enabled():
        return (load(R01_BODY_PATH) as Script).new()
    return Body.new()


func _class_gear() -> String:
    if class_id==&"base" and (_typed_family==&"dagger" or (_typed_family==&"" and _dagger_equipped)):
        return "dagger"
    if class_id==&"base" and (_typed_family in V101W2WeaponVisuals.PAIRED_FAMILIES or (_typed_family==&"" and _gloves_equipped)):
        return "gloves"
    if class_id==&"base" and (_typed_family in WeaponLooks.SHOOTER_FAMILIES or (_typed_family==&"" and _slingshot_equipped)):
        return "slingshot"
    return "staff" if class_id==&"mage" or V101ItemTemplate.FAMILY_CLASSES.get(_typed_family)==&"wizard" else "sword"


## Visual-only binding from the committed menu/run loadout. Base keeps its actor/class identity.
func set_typed_weapon_family(family: StringName) -> void:
    var next := family if class_id==&"base" and V101ItemTemplate.supports_weapon_family(family) else &""
    if next==_typed_family:
        return
    _typed_family = next
    _restored_pose_unknown = false
    _typed_action = {}
    _slingshot_facing_window = {}
    _slingshot_recoil_face = 0.0
    _clear_dagger_motion()
    _clear_gloves_motion()
    # The sequence fence belongs to this actor/rig, not to equipped art.
    # ArenaView creates a new rig on a different actor or attempt.
    finish_live_contact()
    # Prepare the stored pose even before this rig enters the tree; _ready
    # uses that pose on its very first draw, without showing the old gear once.
    _apply_pose()


func observe_snapshot(actor: ActorSnapshot, generation: int, tick: int) -> void:
    var was_active := not _typed_action.is_empty() or not _slingshot_facing_window.is_empty()
    if _typed_family!=&"" and actor!=null and actor_ref.equals(actor.actor) and generation==actor_ref.generation:
        # The host increments before it publishes its snapshot. It names the next tick.
        _resolved_tick = maxi(_resolved_tick, tick-1)
        _advance_slingshot_cast()
        if not _slingshot_facing_window.is_empty() and _resolved_tick>int(_slingshot_facing_window.end_tick):
            if _slingshot_facing_window.get("class_cast",false):
                _slingshot_recoil_face = 0.0
            _slingshot_facing_window = {}
        if not _typed_action.is_empty() and resolved_action_pose_time()<0.0:
            # Unknown decorative history may stay idle, but keep the actual
            # current action fence armed until its end/future authoritative row.
            if not (_restored_pose_unknown and _resolved_tick<int(_typed_action.end_tick)):
                _typed_action = {}
                _restored_pose_unknown = false
                _clear_dagger_motion()
                _clear_gloves_motion()
    super.observe_snapshot(actor,generation,tick)
    if was_active and not _dead:
        _apply_pose()


## Snap orientation from the actual current actor pose, never a guessed
## old target or synthetic movement.
func restore_current_facing(heading: Vector2) -> void:
    if heading.is_finite() and absf(heading.x)>0.01:
        _facing = signf(heading.x)
        _apply_facing()
        _apply_pose()


## Basic typed weapon pose may be sampled directly from known timing. The
## history-dependent weapon adapters are separate and must not replay START.
func restore_current_action(row: Dictionary, cues: Dictionary) -> bool:
    if (not row.is_read_only() or not cues.is_read_only() or cues.get("status")!=&"ok"
            or cues.get("generation")!=actor_ref.generation or cues.get("resolved_tick")!=_resolved_tick
            or cues.get("next_tick")!=_resolved_tick+1 or not row in cues.get("actions", [])
            or row.has("event_id") or row.has("type")
            or row.get("actor_id")!=actor_ref.actor_id or row.get("origin_family_id")!=_typed_family
            or row.get("start_tick", -1)>_resolved_tick or row.get("end_tick", -1)<=_resolved_tick):
        return false
    var sequence := int(row.get("action_instance_id", 0))
    if sequence<=_last_typed_action_id:
        return false
    if _typed_family in WeaponLooks.SHOOTER_FAMILIES:
        return _restore_current_shooter(row,cues)
    var owned := row.duplicate()
    owned["generation"] = cues.generation
    owned["attempt_id"] = cues.attempt_id
    owned["character_id"] = cues.character_id
    if _typed_family in V101W2WeaponVisuals.PAIRED_FAMILIES:
        if not _gloves_equipped or not GlovesTrack.is_available() or int(row.get("target_id", -1))<=0:
            return false
        var id := StringName(row.get("action_def_id", ""))
        var class_cast: bool = row.get("action_category")==ActionDef.CLASS_ACTIVE
        var line := _typed_family==&"knuckle_dusters" and id==TrialActions.active_id(_typed_family)
        if not class_cast and (row.get("delivery_kind")!=(ActionDef.INSTANT if line else ActionDef.MELEE)
                or id not in [TrialActions.normal_id(_typed_family),TrialActions.active_id(_typed_family)]):
            return false
        # Only a known current area may establish follow-facing geometry;
        # there is no reconstruction from the missing old START.
        for area: Dictionary in cues.get("areas", []):
            if area.actor_id==row.actor_id and area.sequence==row.sequence and area.source_team==Combatant.Team.PLAYER:
                owned["area_follows_caster"] = area.get("area_follows_caster",false)
                owned["area_shape"] = area.area_shape
                break
        _clear_gloves_motion()
        _restored_pose_unknown = _resolved_tick>=int(row.release_tick)
    if _typed_family==&"dagger":
        if not _dagger_equipped:
            return false
        var weapon: GearDisplay.Entry = _gear.get(GearDisplay.SLOT_WEAPON)
        _dagger_cue.bind(actor_ref,int(cues.attempt_id),StringName(cues.character_id),
            WeaponLooks.find_trial_look(weapon.template_id,weapon.weapon_family,weapon.slot))
        if not _dagger_cue.hydrate_current(row,cues,_resolved_tick):
            return false
        _dagger_attempt = int(cues.attempt_id)
        _dagger_character = StringName(cues.character_id)
        _dagger_plan = _dagger_cue.current_plan()
        _dagger_active = _dagger_plan.size()>1
        _dagger_confirmed = -1
        _dagger_contact_tick = -1
        _restored_pose_unknown = _resolved_tick>=int(row.release_tick)
    _last_typed_action_id = sequence
    owned.make_read_only()
    _typed_action = owned
    _apply_pose()
    return not _restored_pose_unknown


## Re-arm only the pending real release ordinal. If the first admitted shot
## has already gone, its visual side is unknown until a future actual launch.
func _restore_current_shooter(row: Dictionary,cues: Dictionary) -> bool:
    if not _slingshot_equipped:
        return false
    var id := StringName(row.get("action_def_id", ""))
    var class_cast: bool = row.get("action_category")==ActionDef.CLASS_ACTIVE
    if not class_cast and (row.get("delivery_kind")!=ActionDef.PROJECTILE
            or id not in [TrialActions.normal_id(_typed_family),TrialActions.active_id(_typed_family)]):
        return false
    var plan: Array = row.get("planned_impact_ticks", [])
    var release := int(row.release_tick)
    var shots := 1 if class_cast or id==TrialActions.normal_id(_typed_family) or _typed_family==&"bow" else 3
    var completed := int(row.get("next_impact_index", 0))
    if shots==1:
        completed = 1 if int(row.get("next_release_tick", -1))<0 else 0
        plan = [release]
    if plan.size()!=shots or completed<0 or completed>shots:
        return false
    for index: int in plan.size():
        if (index<completed)!=(int(plan[index])<=_resolved_tick):
            return false
    if completed<shots and int(row.get("next_release_tick", -1))!=int(plan[completed]):
        return false
    _last_typed_action_id = int(row.action_instance_id)
    _slingshot_recoil_face = 0.0
    var face := 0.0
    for flight: Dictionary in cues.get("flights", []):
        if flight.source_team==Combatant.Team.PLAYER and flight.sequence==row.sequence and maxi(0,int(flight.impact_index))==0:
            face = _slingshot_launch_face(flight)
            break
    _slingshot_facing_window = {"action_instance_id": _last_typed_action_id, "action_def_id": id,
        "start_tick": int(row.start_tick), "first_release": release, "end_tick": int(row.end_tick),
        "last_release": int(plan[completed-1]) if completed>0 else -1,
        "shots": shots, "released": completed, "shot_face": face, "class_cast": class_cast}
    _apply_pose()
    return completed==0 or face!=0.0


## Keep at most one detached action cue for this rig; no timer, hit feedback or
## presentation frame is allowed to begin a typed strike.
func apply_typed_action_event(row: Dictionary) -> bool:
    if _typed_family==&"dagger":
        return _apply_dagger_event(row)
    if _typed_family in V101W2WeaponVisuals.PAIRED_FAMILIES:
        return _apply_gloves_event(row)
    if (_typed_family==&"" or _dead or not row.get("typed",false)
            or int(row.get("actor_id",-1))!=actor_ref.actor_id
            or int(row.get("generation",-1))!=actor_ref.generation
            or int(row.get("tick",-1))!=_resolved_tick):
        return false
    if _typed_family in WeaponLooks.SHOOTER_FAMILIES:
        return _apply_slingshot_facing_event(row)
    var sequence := int(row.get("action_instance_id",0))
    if row.get("type")==SimEvent.ACTION_CANCELLED:
        if _typed_action.is_empty() or sequence!=int(_typed_action.action_instance_id):
            return false
        _typed_action = {}
        _apply_pose()
        return true
    if (row.get("type")!=SimEvent.ACTION_STARTED or sequence<=_last_typed_action_id
            or StringName(row.get("origin_family_id",""))!=_typed_family):
        return false
    var start := int(row.get("start_tick",-1))
    var release := int(row.get("release_tick",-1))
    var end := int(row.get("end_tick",-1))
    if start!=_resolved_tick or release<start or end<release:
        return false
    _last_typed_action_id = sequence
    _restored_pose_unknown = false
    _typed_action = row.duplicate()
    var aim: Variant = row.get("target_position",Vector2.INF)
    # A self-cast aims at its own caster: there is no side to turn to.
    if aim is Vector2 and int(row.get("target_id",-1))!=actor_ref.actor_id:
        _facing = resolved_target_facing(aim)
        _apply_facing()
    _apply_pose()
    return true


## The bridge matches attempt and character. START still owns logical facing;
## a matching flight receipt may align the shooting art, never movement/aim.
func _apply_slingshot_facing_event(row: Dictionary) -> bool:
    var kind: StringName = row.get("type", &"")
    var class_cast: bool = (row.get("action_category")==ActionDef.CLASS_ACTIVE if kind==SimEvent.ACTION_STARTED
        else bool(_slingshot_facing_window.get("class_cast",false)))
    if (not row.is_read_only() or row.get("origin_family_id")!=_typed_family
            or (not class_cast and row.get("delivery_kind")!=ActionDef.PROJECTILE)):
        return false
    var sequence := int(row.get("action_instance_id",0))
    var id := StringName(row.get("action_def_id",""))
    if kind in [SimEvent.ACTION_CANCELLED, SimEvent.PROJECTILE_RELEASED]:
        if (_slingshot_facing_window.is_empty() or sequence!=int(_slingshot_facing_window.action_instance_id)
                or id!=_slingshot_facing_window.action_def_id or row.get("start_tick")!=_slingshot_facing_window.start_tick):
            return false
        if kind==SimEvent.ACTION_CANCELLED:
            _slingshot_facing_window = {}
            _slingshot_recoil_face = 0.0
        elif not class_cast:
            var ordinal: int = row.get("impact_index", 0)
            if (not _slingshot_equipped or row.get("release_tick")!=_resolved_tick
                    or ordinal!=_slingshot_facing_window.released or ordinal>=_slingshot_facing_window.shots
                    or _resolved_tick<_slingshot_facing_window.first_release
                    or _resolved_tick>_slingshot_facing_window.end_tick
                    or _resolved_tick<=_slingshot_facing_window.last_release):
                return false
            if ordinal==0 or float(_slingshot_facing_window.shot_face)==0.0:
                var shot_face := _slingshot_launch_face(row)
                if shot_face==0.0:
                    return false
                _slingshot_facing_window.shot_face = shot_face
            _slingshot_facing_window.released += 1
            _slingshot_facing_window.last_release = _resolved_tick
            _slingshot_recoil_face = float(_slingshot_facing_window.shot_face)
        else:
            return false
        _apply_pose()
        return true
    if (row.get("type")!=SimEvent.ACTION_STARTED or sequence<=_last_typed_action_id
            or (not class_cast and id not in [TrialActions.normal_id(_typed_family), TrialActions.active_id(_typed_family)])):
        return false
    var weapon: GearDisplay.Entry = _gear.get(GearDisplay.SLOT_WEAPON)
    if (weapon==null or weapon.weapon_family!=_typed_family or weapon.slot!=&"weapon"
            or not WeaponLooks.is_exact_template(weapon.template_id,_typed_family)):
        return false
    var start := int(row.get("start_tick",-1))
    var release := int(row.get("release_tick",-1))
    var end := int(row.get("end_tick",-1))
    var target_id := int(row.get("target_id",-1))
    if (start!=_resolved_tick or release<start or end<release or target_id<=0 or (not class_cast and target_id==actor_ref.actor_id)
            or row.get("actor_position_source")!=&"resolved_snapshot"
            or row.get("target_position_source")!=&"resolved_snapshot"):
        return false
    var origin: Variant = row.get("actor_position")
    var aim: Variant = row.get("target_position")
    if not (origin is Vector2 and origin.is_finite() and aim is Vector2 and aim.is_finite()):
        return false
    var dx := (aim as Vector2).x-(origin as Vector2).x
    if not is_finite(dx):
        return false
    _last_typed_action_id = sequence
    # A newer authoritative START must not replay an older shot's recoil.
    _slingshot_recoil_face = 0.0
    _slingshot_facing_window = {"action_instance_id": sequence, "action_def_id": id,
        "start_tick": start, "first_release": release, "end_tick": end, "last_release": -1,
        "shots": 1 if class_cast or id==TrialActions.normal_id(_typed_family) or _typed_family==&"bow" else 3, "released": 0,
        "shot_face": 0.0, "class_cast": class_cast}
    if absf(dx)>0.01:
        _facing = signf(dx)
        _apply_facing()
    _advance_slingshot_cast()
    _apply_pose()
    return true


func _advance_slingshot_cast() -> void:
    var cue := _slingshot_facing_window
    if (cue.get("class_cast",false) and int(cue.released)==0
            and _resolved_tick>=int(cue.first_release) and _resolved_tick<int(cue.end_tick)):
        cue.released = 1
        cue.last_release = int(cue.first_release)
        cue.shot_face = _facing
        _slingshot_recoil_face = _facing


## Read only the first admitted flight, not the moving target or later hits.
## A near-vertical shot has no useful horizontal side: keep the START side.
func _slingshot_launch_face(row: Dictionary) -> float:
    var path: Variant = row.get("trajectory")
    if not path is Dictionary or not path.is_read_only():
        return 0.0
    var origin: Variant = path.get("origin")
    var endpoint: Variant = path.get("endpoint")
    if not (origin is Vector2 and endpoint is Vector2 and origin.is_finite() and endpoint.is_finite()):
        return 0.0
    var dx := (endpoint as Vector2).x-(origin as Vector2).x
    if not is_finite(dx):
        return 0.0
    return signf(dx) if absf(dx)>0.01 else _facing


## Weapon actions keep their exact one-target melee gate. A class active is
## admitted by its category; its later rows are matched to that accepted START,
## may name another victim and may land on any of its impact ticks.
func _apply_gloves_event(row: Dictionary) -> bool:
    if (not _gloves_equipped or _dead or not GlovesTrack.is_available() or not row.is_read_only()
            or row.get("typed",false)!=true or row.get("origin_family_id")!=_typed_family
            or row.get("actor_id")!=actor_ref.actor_id
            or row.get("generation")!=actor_ref.generation or row.get("tick")!=_resolved_tick):
        return false
    var id: StringName = row.get("action_def_id",&"")
    var kind: StringName = row.get("type",&"")
    var class_cast: bool = (row.get("action_category",&"")==ActionDef.CLASS_ACTIVE if kind==SimEvent.ACTION_STARTED
        else _gloves_class_cast())
    var line_active := _typed_family==&"knuckle_dusters" and id==TrialActions.active_id(_typed_family)
    var expected_delivery := ActionDef.INSTANT if line_active else ActionDef.MELEE
    if not class_cast and (row.get("delivery_kind")!=expected_delivery
            or id not in [TrialActions.normal_id(_typed_family), TrialActions.active_id(_typed_family)]):
        return false
    var sequence := int(row.get("action_instance_id",-1))
    if kind==SimEvent.ACTION_STARTED:
        var release := int(row.get("release_tick",-1))
        if (sequence<=_last_typed_action_id or int(row.get("attempt_id",-1))<=0
                or StringName(row.get("character_id",""))==&"" or int(row.get("target_id",-1))<=0
                or row.get("start_tick")!=_resolved_tick or release<_resolved_tick
                or int(row.get("end_tick",-1))<=release):
            return false
        _last_typed_action_id = sequence
        _restored_pose_unknown = false
        _typed_action = row
        _clear_gloves_motion()
        var aim: Variant = row.get("target_position",Vector2.INF)
        # A self-cast aims at its own caster: there is no side to turn to.
        if aim is Vector2 and int(row.get("target_id",-1))!=actor_ref.actor_id:
            _facing = resolved_target_facing(aim)
            _apply_facing()
    elif (_typed_action.is_empty() or sequence!=int(_typed_action.action_instance_id)
            or id!=_typed_action.action_def_id or row.get("attempt_id")!=_typed_action.attempt_id
            or row.get("character_id")!=_typed_action.character_id
            or (not class_cast and not line_active and row.get("target_id")!=_typed_action.target_id)
            or row.get("start_tick")!=_typed_action.start_tick or row.get("end_tick")!=_typed_action.end_tick):
        return false
    elif kind==SimEvent.ACTION_CANCELLED:
        if not _gloves_recover_from.is_empty():
            return false
        if _restored_pose_unknown:
            _typed_action = {}
            _restored_pose_unknown = false
            _clear_gloves_motion()
        else:
            _begin_gloves_recovery()
    elif class_cast or line_active or _typed_family==&"dual_blades" or (_typed_family in [&"claws", &"knuckle_dusters"] and id==TrialActions.normal_id(_typed_family)):
        # A whiff needs no row: the pose recovers by ticks alone.
        if (kind!=SimEvent.ATTACK_HIT or not _gloves_recover_from.is_empty()
                or row.get("mastery_secondary",false) or int(row.get("applied_damage",0))<=0
                or row.get("release_tick")!=_resolved_tick):
            return false
        _restored_pose_unknown = false
        _gloves_hit_tick = _resolved_tick
        _off_hand_strike = _typed_family==&"dual_blades" and not class_cast and int(row.get("impact_index",0))%2==1
        if _aim_follows():
            _turn_to(row.get("area_facing",Vector2.ZERO))
    elif kind in [SimEvent.ATTACK_HIT, SimEvent.ACTION_MISSED]:
        if (_gloves_hit_tick>=0 or not _gloves_recover_from.is_empty()
                or row.get("mastery_secondary",false) or row.get("impact_index",0)!=0
                or row.get("release_tick")!=_resolved_tick or _typed_action.release_tick!=_resolved_tick):
            return false
        if kind==SimEvent.ATTACK_HIT and int(row.get("applied_damage",0))>0:
            _restored_pose_unknown = false
            _gloves_hit_tick = _resolved_tick
        elif _restored_pose_unknown:
            _typed_action = {}
            _restored_pose_unknown = false
            _clear_gloves_motion()
        else:
            _begin_gloves_recovery()
    else:
        return false
    _apply_pose()
    return true


func _gloves_class_cast() -> bool:
    return _typed_action.get("action_category",&"")==ActionDef.CLASS_ACTIVE


func _begin_gloves_recovery() -> void:
    _gloves_recover_from = _sample_gloves_controls(maxf(0.0,resolved_action_pose_time()))
    _gloves_recover_tick = _resolved_tick
    _gloves_hit_tick = -1


func _clear_gloves_motion() -> void:
    _off_hand_strike = false
    _gloves_hit_tick = -1
    _gloves_recover_tick = -1
    _gloves_recover_from = {}


func gloves_contact_now() -> bool:
    return _gloves_hit_tick>=0 and _gloves_hit_tick==_resolved_tick


func _sample_gloves_controls(time: float) -> Dictionary:
    if _gloves_recover_from.is_empty():
        if _typed_family==&"gloves" and not _gloves_class_cast():
            return GlovesTrack.punch(time)
        var pose := _sample_gloves_class_controls()
        if _off_hand_strike and not pose.is_empty():
            # Alternate only the arms. Keep the same facing, footing and torso.
            var swapped := pose.duplicate()
            swapped["ru"] = pose["lu"]
            swapped["rlow"] = pose["llow"]
            swapped["lu"] = pose["ru"]
            swapped["llow"] = pose["rlow"]
            return swapped
        return pose
    var progress := float(_resolved_tick-_gloves_recover_tick)/float(maxi(1,int(_typed_action.end_tick)-_gloves_recover_tick))
    return MotionSampler.mix(_gloves_recover_from,GlovesTrack.rest(0.0),smoothstep(0.0,1.0,progress))


## The existing run cycle drives the legs under the unchanged punching upper body, so a
## walking caster does not glide. `_run_weight` eases both into and out of the stance.
func _with_walking_legs(upper: Dictionary) -> Dictionary:
    var walk := _motion.library.sample_controls("run",_phase*_motion.duration("run"),"gloves")
    var out := upper.duplicate()
    for key: String in LEG_CONTROLS:
        out[key] = lerpf(float(upper[key]),float(walk[key]),_run_weight)
    return out


## Every pose here follows from resolved ticks, so pause and playback speed need
## no state. `_gloves_hit_tick` is the latest landed strike of this cast.
func _sample_gloves_class_controls() -> Dictionary:
    var start := int(_typed_action.start_tick)
    var release := int(_typed_action.release_tick)
    var end := int(_typed_action.end_tick)
    # A self-cast has no victim row: one punch, extended on its release tick.
    if _typed_action.get("delivery_kind")==ActionDef.SELF:
        return GlovesTrack.punch(GlovesTrack.phase_at(_resolved_tick,start,release,end,_resolved_tick>=release))
    var rest := GlovesTrack.rest(0.0)
    if _gloves_hit_tick<0:
        var lead := GlovesTrack.punch(GlovesTrack.phase_at(mini(_resolved_tick,release),start,release,end,false))
        var lost := float(_resolved_tick-release)/float(maxi(1,end-release))
        return MotionSampler.mix(lead,rest,smoothstep(0.0,1.0,lost))
    var since := _resolved_tick-_gloves_hit_tick
    var drawn := GlovesTrack.punch(CLASS_DRAW_BACK_S)
    if since<=CLASS_DRAW_BACK_TICKS:
        return MotionSampler.mix(GlovesTrack.punch(GlovesTrack.CONTACT_S),drawn,
            smoothstep(0.0,1.0,float(since)/float(CLASS_DRAW_BACK_TICKS)))
    var settle := float(since-CLASS_DRAW_BACK_TICKS)/float(maxi(1,end-_gloves_hit_tick-CLASS_DRAW_BACK_TICKS))
    return MotionSampler.mix(drawn,rest,smoothstep(0.0,1.0,settle))


## V101-D79: a Gloves class cast whose cone or line follows the caster turns with its hits
## and, between them, with the walk. Every other action keeps its start facing.
func _aim_follows() -> bool:
    if _typed_family not in V101W2WeaponVisuals.PAIRED_FAMILIES or not _gloves_class_cast() or not _typed_action.get("area_follows_caster",false):
        return false
    return _typed_action["area_shape"]["kind"] in [ImpactShape.Kind.CONE,ImpactShape.Kind.LINE]


## Same dead zone as movement facing: a nearly vertical aim keeps the current side.
func _turn_to(aim: Vector2) -> void:
    if absf(aim.x)>0.01 and absf(aim.x)>0.1*absf(aim.y):
        _facing = signf(aim.x)
        _apply_facing()


## A flinch may not hide the wind-up or a strike that just landed.
func _gloves_outranks_hurt() -> bool:
    if not _gloves_recover_from.is_empty():
        return false
    if _resolved_tick<=int(_typed_action.release_tick):
        return true
    return (_gloves_class_cast() and _gloves_hit_tick>=0
        and _resolved_tick-_gloves_hit_tick<=CLASS_CONTACT_GUARD_TICKS)


func _apply_dagger_event(row: Dictionary) -> bool:
    if (not _dagger_equipped or _dead or int(row.get("actor_id",-1))!=actor_ref.actor_id
            or int(row.get("generation",-1))!=actor_ref.generation or int(row.get("tick",-1))!=_resolved_tick):
        return false
    if row.get("type")==SimEvent.ACTION_STARTED:
        # Rows have already passed the attempt/character gate in the bridge.
        # Do not let a newer mismatched attempt reset this live actor's fence.
        var attempt := int(row.get("attempt_id",-1))
        var character := StringName(row.get("character_id",""))
        if _dagger_attempt>0 and (attempt!=_dagger_attempt or character!=_dagger_character):
            return false
        var weapon: GearDisplay.Entry = _gear[GearDisplay.SLOT_WEAPON]
        _dagger_cue.bind(actor_ref,attempt,character,
            WeaponLooks.find_trial_look(weapon.template_id,weapon.weapon_family,weapon.slot))
    var cue := _dagger_cue.observe(row,_resolved_tick)
    if cue.is_empty():
        return false
    match cue.phase:
        &"start":
            _restored_pose_unknown = false
            _dagger_attempt = cue.attempt_id
            _dagger_character = cue.character_id
            _typed_action = row
            _dagger_plan = cue.planned_impact_ticks
            _dagger_active = _dagger_plan.size()>1
            _dagger_confirmed = -1
            _dagger_contact_tick = -1
            _dagger_recover_from = {}
            var aim: Variant = row.get("target_position",Vector2.INF)
            if aim is Vector2 and int(row.get("target_id",-1))!=actor_ref.actor_id:
                _facing = resolved_target_facing(aim)
                _apply_facing()
        &"contact":
            if not _dagger_recover_from.is_empty():
                return false
            _restored_pose_unknown = false
            _dagger_confirmed = cue.impact_index
            _dagger_contact_tick = cue.tick
            if bool(row.get("killed",false)) and _dagger_confirmed+1<_dagger_plan.size():
                _begin_dagger_recovery()
        &"miss", &"spent":
            if _restored_pose_unknown:
                _typed_action = {}
                _restored_pose_unknown = false
                _clear_dagger_motion()
            else:
                _begin_dagger_recovery()
        &"cancel":
            _restored_pose_unknown = false
            _typed_action = {}
            _clear_dagger_motion()
    _apply_pose()
    return true


func _begin_dagger_recovery() -> void:
    if _dagger_recover_from.is_empty() and not _typed_action.is_empty():
        _dagger_recover_from = _motion.library.sample_controls(DaggerTrack.clip(_dagger_active),resolved_action_pose_time())
        _dagger_recover_tick = _resolved_tick


func _clear_dagger_motion() -> void:
    _dagger_cue.clear_action()
    _dagger_plan = []
    _dagger_confirmed = -1
    _dagger_contact_tick = -1
    _dagger_recover_from = {}
    _dagger_recover_tick = -1


## Presentation probe; -1 on every non-contact tick, including missed keys.
func dagger_contact_index() -> int:
    return _dagger_confirmed if _dagger_contact_tick==_resolved_tick else -1


func _sample_dagger_controls(time: float) -> Dictionary:
    if _dagger_recover_from.is_empty():
        return _motion.library.sample_controls(DaggerTrack.clip(_dagger_active),time)
    var progress := float(_resolved_tick-_dagger_recover_tick)/float(maxi(1,int(_typed_action.end_tick)-_dagger_recover_tick))
    var rest := _motion.library.sample_controls("combat_idle",0.0)
    return MotionSampler.mix(_dagger_recover_from,rest,smoothstep(0.0,1.0,progress))


func resolved_action_pose_time() -> float:
    if _typed_action.is_empty() or _dead or _restored_pose_unknown:
        return -1.0
    if _typed_family in V101W2WeaponVisuals.PAIRED_FAMILIES:
        return GlovesTrack.phase_at(_resolved_tick,int(_typed_action.start_tick),int(_typed_action.release_tick),
            int(_typed_action.end_tick),_gloves_hit_tick>=0)
    if _typed_family==&"dagger":
        var contact := _dagger_confirmed
        if (_typed_action.get("action_category")==ActionDef.CLASS_ACTIVE
                and _resolved_tick>=int(_typed_action.release_tick)):
            contact = 0
        return DaggerTrack.phase_at(_resolved_tick,int(_typed_action.start_tick),int(_typed_action.end_tick),
            _dagger_plan,contact,_dagger_active,_motion.duration(DaggerTrack.clip(_dagger_active)))
    var gear := _class_gear()
    var marker := LIVE_CAST_CONTACT if gear=="staff" else LIVE_SLASH_CONTACT
    return MotionSampler.resolved_action_time(_resolved_tick,int(_typed_action.start_tick),
        int(_typed_action.release_tick),int(_typed_action.end_tick),marker,_motion.duration(_motion.attack_id(gear)))

func _clip_length(clip: StringName) -> float:
    if not _motion_ready:
        return 1.0
    match clip:
        &"attack":
            return _motion.duration("slash_1")
        &"hurt":
            return _motion.duration("hit")
        &"idle":
            return _motion.duration(_motion.idle_id(_class_gear()))
        _:
            return _motion.duration(String(clip))

func stride_length_world() -> float:
    if not _motion_ready:
        return super.stride_length_world()
    return maxf(0.001,display_scale*LOGICAL_TO_RIG*_motion.stride())

func _process(frame_delta: float) -> void:
    if _presentation_paused or not _motion_ready:
        return
    var delta := frame_delta*_presentation_speed
    if _live_contact_active and not _dead:
        # Show the anticipation and the exact contact even if a slow frame
        # or 4x clock would otherwise jump over both keys.
        if _live_contact_first_frame:
            _live_contact_first_frame = false
            return
        if _live_contact_reached:
            return
        delta = minf(delta, maxf(0.0, live_contact_time()-_action_t))
    _clock += delta
    _step(delta)
    _apply_pose()
    _slingshot_recoil_face = 0.0
    if _live_contact_active and _action_active and _action_t >= live_contact_time()-0.00001:
        _live_contact_reached = true


func live_contact_time() -> float:
    return LIVE_CAST_CONTACT if class_id==&"mage" else LIVE_SLASH_CONTACT


func play_combat_action(p_actor_ref: ActorRef, requested_facing: float = 0.0) -> bool:
    if _class_gear()=="slingshot":
        return false
    return super.play_combat_action(p_actor_ref,requested_facing)


## Start only after the previous action's protected first 55% or hurt has
## ended. The arena queues acknowledged feedback separately, with a deadline.
func begin_live_contact(direction: float) -> bool:
    if _typed_family in WeaponLooks.SHOOTER_FAMILIES or not _motion_ready or _dead or _hurt_active or _live_contact_active or _presentation_paused:
        return false
    if _action_active and _action_t < _clip_length(action_clip())*0.55:
        return false
    _preview_mode = false
    _begin_action(direction)
    _action_t = LIVE_CAST_LEAD if class_id==&"mage" else LIVE_SLASH_LEAD
    _live_contact_active = true
    _live_contact_reached = false
    _live_contact_first_frame = true
    _live_hurt_pending = false
    _refresh_pose()
    _apply_pose()
    return true


func live_contact_ready() -> bool:
    return _live_contact_active and _live_contact_reached and not _dead


func finish_live_contact() -> void:
    _live_contact_active = false
    _live_contact_reached = false
    _live_contact_first_frame = false
    var hurt := _live_hurt_pending
    _live_hurt_pending = false
    if hurt and not _dead:
        super.play_hurt(actor_ref)


func play_hurt(p_actor_ref: ActorRef) -> bool:
    # A confirmed strike already in its short anticipation may reach its
    # contact before the cosmetic flinch; terminal death still wins.
    if _live_contact_active and not _dead and actor_ref.equals(p_actor_ref):
        _live_hurt_pending = true
        return true
    return super.play_hurt(p_actor_ref)


func play_death(p_actor_ref: ActorRef) -> bool:
    var accepted := super.play_death(p_actor_ref)
    if accepted:
        _restored_pose_unknown = false
        _typed_action = {}
        _slingshot_facing_window = {}
        _slingshot_recoil_face = 0.0
        _clear_dagger_motion()
        _clear_gloves_motion()
        _live_contact_active = false
        _live_contact_reached = false
        _live_contact_first_frame = false
        _live_hurt_pending = false
    return accepted

func _apply_facing() -> void:
    # The child owns mirror for both its procedural drawing and Skeleton2D.
    # Never also reflect the outer node: that would double-mirror equipment.
    scale = Vector2.ONE*display_scale
    if is_instance_valid(_body) and _body.is_node_ready():
        _body.set_facing_left(_rendered_facing()<0.0)

func _rendered_facing() -> float:
    return _body_shot_face if _body_shot_face!=0.0 else _facing

## Compute the direction without mutating the displayed pose. PlayerRig applies this
## value only when the associated visual action actually begins.
func resolved_target_facing(target: Vector2) -> float:
    if not target.is_finite() or _dead:
        return _facing
    var origin := _last_position if _has_last_position else position
    var dx := target.x-origin.x
    if absf(dx)>0.01:
        return -1.0 if dx<0.0 else 1.0
    return _facing

func facing_direction() -> float:
    return _facing

func _allows_movement_facing() -> bool:
    if _aim_follows():
        var struck := _gloves_hit_tick>=0 and _resolved_tick-_gloves_hit_tick<=CLASS_CONTACT_GUARD_TICKS
        return not (struck or _action_active or _dead or _presentation_paused)
    return not (_action_active or not _typed_action.is_empty() or not _slingshot_facing_window.is_empty()
        or _hurt_active or _dead or _presentation_paused)

func _apply_gear() -> void:
    var was_dagger := _dagger_equipped
    var had_gloves := _gloves_equipped
    var had_slingshot := _slingshot_equipped
    var weapon: GearDisplay.Entry = _gear.get(GearDisplay.SLOT_WEAPON)
    var look := WeaponLooks.find_trial_look(weapon.template_id, weapon.weapon_family, weapon.slot) if weapon != null else null
    _dagger_equipped = class_id==&"base" and not WeaponLooks.registered_dagger(look).is_empty()
    _gloves_equipped = class_id==&"base" and look!=null and look.family_id in V101W2WeaponVisuals.PAIRED_FAMILIES and not WeaponLooks.registered_trial(look).is_empty()
    _slingshot_equipped = class_id==&"base" and look!=null and look.family_id in WeaponLooks.SHOOTER_FAMILIES and not WeaponLooks.registered_trial(look).is_empty()
    if had_slingshot and not _slingshot_equipped:
        _slingshot_facing_window = {}
        _slingshot_recoil_face = 0.0
    if is_instance_valid(_body) and _body.is_node_ready() and weapon != null:
        _body.apply_looks(_gear)
    if was_dagger and not _dagger_equipped:
        _restored_pose_unknown = false
        _typed_action = {}
        _clear_dagger_motion()
    if had_gloves and not _gloves_equipped:
        _restored_pose_unknown = false
        _typed_action = {}
        _clear_gloves_motion()
    if was_dagger!=_dagger_equipped or had_gloves!=_gloves_equipped or had_slingshot!=_slingshot_equipped:
        _apply_pose()

func _apply_pose(_values: PackedFloat64Array = PackedFloat64Array()) -> void:
    if not _motion_ready:
        return
    var gear := _class_gear()
    var clip := _motion.idle_id(gear)
    var time := _clock
    var typed_time := resolved_action_pose_time()
    var owned_controls: Dictionary = {}
    if _dead:
        clip = "death"
        time = _death_t
    elif typed_time>=0.0 and gear=="dagger":
        clip = ("dagger_recovery" if not _dagger_recover_from.is_empty()
            else ("dagger_active" if _dagger_active else "dagger_normal"))
        owned_controls = _sample_dagger_controls(typed_time)
    elif typed_time>=0.0 and gear=="gloves" and (not _hurt_active or _gloves_outranks_hurt()):
        clip = ("gloves_recovery" if not _gloves_recover_from.is_empty()
            else ("gloves_class" if _gloves_class_cast()
            else ("gloves_active" if _typed_action.action_def_id==TrialActions.active_id(_typed_family) else "gloves_normal")))
        owned_controls = _sample_gloves_controls(typed_time)
        if _gloves_class_cast() and _run_weight>0.0:
            owned_controls = _with_walking_legs(owned_controls)
    elif (typed_time>=0.0 and gear not in ["dagger","gloves"]
            and (not _hurt_active or _resolved_tick<=int(_typed_action.release_tick))):
        clip = _motion.attack_id(gear)
        time = typed_time
    elif _hurt_active:
        clip = "hit"
        time = _hurt_t
    elif _action_active and gear not in ["dagger","gloves","slingshot"]:
        clip = _motion.attack_id(gear)
        time = _action_t
    elif _preview_mode and _preview_kind==&"dash":
        clip = "dash"
        time = _clock
    elif _run_weight>0.5:
        clip = "run"
    _render_clip = clip
    _render_gear = "none" if clip in ["death","dash"] else gear
    if owned_controls.is_empty():
        var ready_controls := GlovesTrack.rest(_clock) if gear=="gloves" else {}
        _render_pose = _motion.sample(gear,_clock,_phase,_run_weight,clip,time,ready_controls)
    else:
        _render_pose = RigMotion.solve_controls(owned_controls)
    _slingshot_drawing = false
    var recoil := _slingshot_recoil_face != 0.0
    var cue := _slingshot_facing_window
    if (_slingshot_equipped and _render_gear=="slingshot" and not _hurt_active
            and (recoil or (not cue.is_empty() and _resolved_tick<cue.end_tick))):
        var draw := 0.0
        if not recoil and int(cue.released)<int(cue.shots):
            var lead := int(cue.start_tick) if int(cue.released)==0 else int(cue.last_release)+2
            draw = smoothstep(0.0,5.0,float(_resolved_tick-lead))
        if SlingshotVisual.pose_draw(_render_pose,draw):
            _slingshot_drawing = true
            _render_clip = "slingshot_recoil" if recoil else "slingshot_draw"
    _sync_body()

func _sync_body() -> void:
    if is_instance_valid(_body) and _body.is_node_ready() and not _render_pose.is_empty():
        var shot_face := 0.0
        if _slingshot_drawing:
            shot_face = _slingshot_recoil_face if _slingshot_recoil_face!=0.0 else float(_slingshot_facing_window.get("shot_face",0.0))
        if shot_face!=_body_shot_face:
            _body_shot_face = shot_face
            _body.set_facing_left(_rendered_facing()<0.0)
        _body.sample_equipment(_render_pose,_render_gear,1.0 if _slingshot_drawing else 0.0)

func body_renderer() -> Body:
    return _body

func rendered_motion_id() -> String:
    return _render_clip

func rendered_pose() -> Dictionary:
    return _render_pose.duplicate(true)

func anchor(anchor_name: StringName) -> Node2D:
    if not is_instance_valid(_body) or not _body.is_node_ready():
        return null
    if anchor_name==&"WeaponAnchor":
        return _body.weapon_node()
    if ANCHOR_MOUNTS.has(anchor_name):
        return _body.mount_node(ANCHOR_MOUNTS[anchor_name])
    if ANCHOR_JOINTS.has(anchor_name):
        return _body.joint_node(ANCHOR_JOINTS[anchor_name])
    return null

func rig_local(node: Node2D,offset: Vector2 = Vector2.ZERO) -> Vector2:
    var point := super.rig_local(node,offset)
    point.x *= _rendered_facing()
    return point

func _bounds(p: Dictionary,gear: String) -> Rect2:
    if p.is_empty():
        return Rect2(Vector2(-1,-1),Vector2(2,2))
    var head: Vector2 = p["head"]
    var box := Rect2(head-Vector2(40,40),Vector2(80,80))
    for id: String in ["hip","neck","r_elbow","l_elbow","r_wrist","l_wrist","r_knee","l_knee","r_ankle","l_ankle","r_heel","l_heel","r_toe","l_toe"]:
        var point: Vector2 = p[id]
        # Conservative visual bounds for body, armor and trinket fit parts.
        box = box.expand(point-Vector2(18,18)).expand(point+Vector2(18,18))
    if gear=="gloves":
        # Conservative per-cuff envelope; this is presentation/card fit only.
        for wrist: String in ["r_wrist","l_wrist"]:
            var point: Vector2 = p[wrist]
            box = box.expand(point-Vector2(32,32)).expand(point+Vector2(32,32))
    elif gear=="slingshot":
        var wrist: Vector2 = p["r_wrist"]
        box = box.expand(wrist+Vector2(48,48)).expand(wrist-Vector2(48,48))
    elif gear!="none":
        var grip: Vector2 = p["r_wrist"]
        var direction: Vector2 = p["sword"]
        var back := -28.0 if gear=="dagger" else (-64.0 if gear=="staff" else -15.0)
        var front := 87.0 if gear=="dagger" else (120.0 if gear=="staff" else 124.0)
        for point: Vector2 in [grip+direction*back,grip+direction*front]:
            box = box.expand(point-Vector2(15,15)).expand(point+Vector2(15,15))
    return box

func body_height() -> float:
    return _bounds(_render_pose,"none").size.y*LOGICAL_TO_RIG*display_scale

func visual_height() -> float:
    return maxf(1.0,-_bounds(_render_pose,_render_gear).position.y)*LOGICAL_TO_RIG*display_scale

func neutral_bounds() -> Rect2:
    var box := _bounds(_render_pose,_render_gear)
    return Rect2(box.position*LOGICAL_TO_RIG,box.size*LOGICAL_TO_RIG)

func preview_bounds() -> Rect2:
    # Includes entire approved action and neutral breathing cycle. Used only
    # by menu SubViewport fit, never by authoritative world bounds/hitboxes.
    if not _motion_ready:
        return Rect2(Vector2(-20,-60),Vector2(40,60))
    var gear := _class_gear()
    if gear in ["dagger","gloves","slingshot"]:
        return neutral_bounds()
    var clip := _motion.attack_id(gear)
    var box := _bounds(_motion.sample(gear,0.0,0.0,0.0,"",0.0),gear)
    for i: int in range(33):
        var t := float(i)/32.0
        box = box.merge(_bounds(_motion.sample(gear,0.0,0.0,0.0,clip,t*_motion.duration(clip)),gear))
    for i: int in range(9):
        var t := float(i)/8.0
        box = box.merge(_bounds(_motion.sample(gear,t*_motion.duration(_motion.idle_id(gear)),0.0,0.0,"",0.0),gear))
    return Rect2(box.position*LOGICAL_TO_RIG,box.size*LOGICAL_TO_RIG)
