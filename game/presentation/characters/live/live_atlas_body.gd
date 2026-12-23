extends "res://game/presentation/characters/live/live_equipment_rig.gd"
## Opt-in runtime presentation treatment. Uses the same solved pose, bones and mounts as vector.
const ART := preload("res://assets/characters/warrior_body_atlas/fill_and_rim.png")
const META := "res://assets/characters/warrior_body_atlas/manifest.json"
var _atlas_parts: Dictionary = {}
var _atlas_draw_count: int = 0

func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(META))
	for row: Dictionary in data["parts"]:
		var r: Array = row["rect"]
		_atlas_parts[row["id"]] = [Rect2(r[0], r[1], r[2], r[3]), Vector2(row["pivot"][0], row["pivot"][1]), float(row["length"])]
	super._ready()

func _paint(id: String, start: Vector2, end: Vector2, color: Color, rim: bool) -> void:
	var info: Array = _atlas_parts[id]
	var rect: Rect2 = info[0]
	var pivot: Vector2 = info[1]
	var nominal: float = info[2]
	var d := end-start
	var part_scale := Vector2(1.0, d.length()/nominal if nominal>0.0 else 1.0)
	var facing := Transform2D(Vector2(-1.0 if _left else 1.0,0),Vector2.DOWN,Vector2.ZERO)
	var transform := Transform2D(d.angle()-PI*0.5 if nominal>0.0 else 0.0,part_scale,0.0,start)
	draw_set_transform_matrix(facing * transform)
	if rim:
		rect.position.y += 512.0
	draw_texture_rect_region(ART,Rect2(-pivot,rect.size),rect,color,false,true)
	_atlas_draw_count += 1

func _limbs(side: String, color: Color, rim: bool) -> void:
	_paint("thigh_"+side,_pose["hip"],_pose[side+"_knee"],color,rim)
	_paint("shin_"+side,_pose[side+"_knee"],bare_draw_tip(side),color,rim)
	_paint("upper_arm_"+side,_pose["shoulder"],_pose[side+"_elbow"],color,rim)
	_paint("forearm_"+side,_pose[side+"_elbow"],_pose[side+"_wrist"],color,rim)
	_paint("hand_"+side,_pose[side+"_wrist"],_pose[side+"_wrist"],color,rim)

func _paint_body(rim: bool) -> void:
	var near_color := LIVE_RIM if rim else BODY_PRIMARY
	var far_color := LIVE_RIM if rim else BODY_DEPTH
	_limbs("l",far_color,rim)
	if not rim:
		_draw_far_cuff()
	_paint("torso",_pose["hip"],_pose["neck"],near_color,rim)
	_paint("neck",_pose["neck"],_pose["head"],near_color,rim)
	_limbs("r",near_color,rim)
	_paint("head",_pose["head"],_pose["head"],near_color,rim)

func _draw() -> void:
	if _pose.is_empty():
		return
	_atlas_draw_count = 0
	if _atlas_parts.size()!=13 or _debug or not player_ink_enabled():
		super._draw()
		return
	# All rim silhouettes beneath every fill: no bright line across overlapping joints.
	_paint_body(true)
	_paint_body(false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
