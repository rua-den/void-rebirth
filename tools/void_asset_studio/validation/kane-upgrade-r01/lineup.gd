extends "res://review.gd"
# Static reference cards only. Reuses the reviewed native enemy scenes; no game actors.
const H = [58,78,132,85,112,175,135,210]
const KANE_FRAME = Rect2(208,162,530,1160) # contiguous visible range, alpha > 32
const PIC = preload("res://kane-candidate.png")
const MUTED = Color("b6bfd0")
const INK = Color("e9eaf2")
const ACCENT = Color("c2abf7")
const FIELD = Color("232833")
func candidate(x: int, ground: int, h: float) -> void:
	var art := Sprite2D.new()
	art.texture=PIC
	art.region_enabled=true
	art.region_filter_clip_enabled=true
	art.region_rect=KANE_FRAME
	art.centered=false
	art.offset=Vector2(-KANE_FRAME.size.x/2.0,-KANE_FRAME.size.y)
	art.scale=Vector2.ONE*h/KANE_FRAME.size.y
	art.position=Vector2(x,ground)
	stage.add_child(art)
func floor_line(x:int, y:int, w:int) -> void:
	rect(x,y,w,2,Color("626a7c"))
func marker(x:int, y:int, label:String, meter:String, primary:=false) -> void:
	var l:=Label.new()
	l.text=label
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.position=Vector2(x-142,y+8)
	l.size=Vector2(284,34)
	l.add_theme_font_size_override("font_size",23)
	l.add_theme_color_override("font_color",ACCENT if primary else INK)
	stage.add_child(l)
	var small:=l.duplicate() as Label
	small.text=meter
	small.position.y=y+41
	small.add_theme_font_size_override("font_size",17)
	small.add_theme_color_override("font_color",MUTED)
	stage.add_child(small)
func enemy(index:int, x:int, ground:int) -> void:
	var d:Dictionary=data.sprites[index]
	var bound_height:=float(d.bounds[3]-d.bounds[1])
	var cell_px:=float(H[index])*float(data.cell)/bound_height
	spawn(index,Vector2(x,ground),cell_px,1)
	result.targets.append({"id":IDS[index],"height_px":H[index],"cell_px":cell_px,"pivot_px":d.pivot_px,"ground_y":ground})
	marker(x,ground,LABELS[index],str(H[index])+" px")
func _ready() -> void:
	add_child(stage)
	destination=OS.get_environment("VOID_STUDIO_EVIDENCE")
	data=JSON.parse_string(FileAccess.get_file_as_string("res://pack/manifest.json"))
	for id:String in IDS:
		var s:=load("res://pack/"+id+".tscn") as PackedScene
		assert(s!=null)
		scenes.append(s)
	result={"targets":[],"kane_visible_height_px":96,"kane_source_crop_alpha_gt":32,"kane_source_rect_xywh":[208,162,530,1160],"kane_texture_imported":PIC.get_size()==Vector2(1119,1406),"mode":"isolated static Godot render; proposed staging, not W2 gameplay"}
	rect(0,0,1920,1080,Color("141821"))
	text_at("VOID REBIRTH   /   KANE + R01",48,26,38,INK)
	text_at("PROPOSED SCALE     /     1080p   ·   native Godot review   ·   static only",50,82,22,MUTED)
	rect(34,134,1852,215,FIELD)
	text_at("01    THE HERO",62,158,22,ACCENT)
	text_at("Live silhouette vs. ImageGen appearance",62,202,24,INK)
	text_at("Both shown at 96 px. Equipment stays separate.",62,245,18,MUTED)
	text_at("The candidate is a still, not a new rig or animation.",62,274,18,MUTED)
	floor_line(774,305,620)
	kane(Vector2(896,305))
	candidate(1186,305,96.0)
	text_at("LIVE  /  SWORD RIG",814,311,16,MUTED)
	text_at("R01  /  BARE",1135,311,16,ACCENT)
	candidate(1572,332,175.0)
	text_at("DETAIL",1692,224,15,MUTED)
	text_at("1.82×",1692,248,19,INK)
	rect(34,366,1852,295,FIELD)
	text_at("02    FIELD ENEMIES",62,380,22,ACCENT)
	var field=[172,468,760,1050,1354,1650]
	floor_line(64,584,1792)
	candidate(field[0],584,96.0)
	marker(field[0],584,"Kane R01","96 px  /  reference",true)
	for i in range(5):
		enemy(i,field[i+1],584)
	rect(34,679,1852,328,FIELD)
	text_at("03    BOSSES",62,692,22,ACCENT)
	var boss=[172,572,1052,1550]
	floor_line(64,930,1792)
	candidate(boss[0],930,96.0)
	marker(boss[0],930,"Kane R01","96 px  /  reference",true)
	for i in range(5,8):
		enemy(i,boss[i-4],930)
	text_at("Visible heights include crests and held gear. Original enemy feet pivots retained. No hitbox, rig, motion or live game changes.",48,1025,19,MUTED)
	await capture("lineup")
	save_result("lineup")
	get_tree().quit(2 if failed else 0)
