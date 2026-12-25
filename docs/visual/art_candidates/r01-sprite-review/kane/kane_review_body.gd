extends "res://game/presentation/characters/live/live_atlas_body.gd"
@export var bitmap: Texture2D
@export var core: Texture2D
func _paint(id:String,start:Vector2,end:Vector2,_color:Color,rim:bool) -> void:
	if rim:return
	var row:Array=_atlas_parts[id]
	var rect:Rect2=row[0]
	var pivot:Vector2=row[1]
	var nominal:float=row[2]
	var delta=end-start
	var facing=Transform2D(Vector2(-1 if _left else 1,0),Vector2.DOWN,Vector2.ZERO)
	var tr=Transform2D(delta.angle()-PI*.5 if nominal>0 else 0.0,Vector2(1.0,delta.length()/nominal if nominal>0 else 1.0),0.0,start)
	draw_set_transform_matrix(facing*tr)
	draw_texture_rect_region(bitmap,Rect2(-pivot,rect.size),rect,Color.WHITE,false,true)
	_atlas_draw_count+=1
func _draw() -> void:
	if _pose.is_empty():return
	_atlas_draw_count=0
	_paint_body(false)
	var hip:Vector2=_pose["hip"]
	var neck:Vector2=_pose["neck"]
	var facing=Transform2D(Vector2(-1 if _left else 1,0),Vector2.DOWN,Vector2.ZERO)
	draw_set_transform_matrix(facing*Transform2D((neck-hip).angle()+PI/2,hip.lerp(neck,.72)))
	draw_texture_rect(core,Rect2(-5.3,-6.7,10.6,13.4),false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
