extends "res://review.gd"
# Isolated static-only art review. All positions and scales are local to this scene.
# No actor sizes, colliders or game registries are modified.
const X = [95,255,409,598,780,948,1145,1400,1690]
const OLD_CELLS = [85,97,134,110,114,168,185,207]
const HEIGHTS = [58,78,132,85,112,175,135,210]
const SCALE_REASON = ["small skirmisher","light melee","heavy melee","ranged","guard","boss","boss / wide","boss / largest"]

func _ready() -> void:
	add_child(stage)
	destination = OS.get_environment("VOID_STUDIO_EVIDENCE")
	data = JSON.parse_string(FileAccess.get_file_as_string("res://pack/manifest.json"))
	for id: String in IDS:
		var s := load("res://pack/" + id + ".tscn") as PackedScene
		if s == null:
			get_tree().quit(2)
			return
		scenes.append(s)
	board()
	await capture("scale_lineup")
	save_result("scale_lineup")
	get_tree().quit(2 if failed else 0)

func row_background(y: int, ground: int, heading: String, detail: String) -> void:
	rect(26,y,1868,ground-y+53,Color("232832"))
	rect(26,ground,1868,3,Color("8993a3"))
	text_at(heading,44,y+8,23,Color("f2e5cc"))
	text_at(detail,44,y+41,17,Color("c2c8d4"))
	text_at("Kane",X[0]-20,ground+10,17)
	for i in range(8):
		text_at(LABELS[i],X[i+1]-50,ground+10,15)

func board() -> void:
	rect(0,0,1920,1080,Color("161b24"))
	text_at("VOID  /  R01 SCALE AUDITION",30,15,34,Color("e9dcff"))
	text_at("Live Kane unchanged · stock reference, previous R01, proposed R01 — actual Godot capture · one shared ground per row",30,63,18)
	row_background(101,322,"01  STOCK · before","Original enemy scenes at 1×; real live Kane at 0.32×.")
	kane(Vector2(X[0],322))
	for i in range(8):
		var s := (load("res://game/presentation/enemies/scenes/" + STOCK[i]+".tscn") as PackedScene).instantiate() as Node2D
		s.position=Vector2(X[i+1],322)
		stage.add_child(s)
		var ap := s.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if ap != null and ap.has_animation("walk"):
			ap.play("walk")
			ap.seek(0.0,true)
			ap.pause()
	row_background(384,615,"02  R01 · previous size audition","Original R01 pixels; previous encounter cell widths retained. Note that a cell is not the visible height.")
	kane(Vector2(X[0],615))
	for i in range(8):
		spawn(i,Vector2(X[i+1],615),OLD_CELLS[i],1)
		text_at(str(OLD_CELLS[i])+"px cell",X[i+1]-32,643,13,Color("bbc2d0"))
	row_background(676,981,"03  R01 · suggested gameplay sizes","Visible-height targets per role. Original 384 px cell, original feet pivot; uniform rescale only. NOT live gameplay.")
	kane(Vector2(X[0],981))
	result["targets"]=[]
	for i in range(8):
		var d: Dictionary = data.sprites[i]
		var h := float(d.bounds[3]-d.bounds[1])
		var cell_px := float(HEIGHTS[i])*float(data.cell)/h
		spawn(i,Vector2(X[i+1],981),cell_px,1)
		text_at(str(HEIGHTS[i])+"px body",X[i+1]-34,1009,13,Color("a9ddc9"))
		result.targets.append({"id":IDS[i],"old_cell_px":OLD_CELLS[i],"target_visible_height_px":HEIGHTS[i],
			"candidate_cell_px":cell_px,"role":SCALE_REASON[i],"pivot_px":d.pivot_px,
			"visible_width_px":float(d.bounds[2]-d.bounds[0])*cell_px/float(data.cell)})
	text_at("Appearance upgrade: ImageGen quota blocked; unchanged Kane is the reference. Static assets only.",30,1042,17,Color("c2c8d4"))
