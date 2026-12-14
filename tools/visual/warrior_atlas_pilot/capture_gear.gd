extends SceneTree
const AtlasRig := preload("res://tools/visual/warrior_atlas_pilot/atlas_rig.gd")
const GearAtlasRig := preload("res://tools/visual/warrior_atlas_pilot/gear_atlas_rig.gd")
const Locked := preload("res://game/presentation/characters/production_lab/equipment_v08/equipment_library.gd")
const EDGE := preload("res://tools/visual/warrior_atlas_pilot/gear_edge_candidate.png")
var libs := Locked.new()
var rigs: Array[Node2D] = []
var out: String
var failures := 0
var draw_failures := 0
var max_anchor_delta := 0.0
var max_tip_delta := 0.0

func _initialize() -> void:
	call_deferred("capture")

func label(parent: Node, value: String, at: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = at
	l.text = value
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",Color("#e5ddef"))
	parent.add_child(l)
	return l

func panel(parent: Node, at: Vector2, size: Vector2, color: String) -> void:
	var r := ColorRect.new()
	r.color = Color(color)
	r.position = at
	r.size = size
	parent.add_child(r)

func capture() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var edge_ab := args.has("--edge-ab")
	if DisplayServer.get_name() == "headless" or not libs.load_library():
		push_error("Expected native renderer and locked motion")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var stage := Node2D.new()
	root.add_child(stage)
	RenderingServer.set_default_clear_color(Color("#13101c"))
	for y: int in [88,480]:
		for x: int in [55,1005]:
			panel(stage,Vector2(x,y),Vector2(860,340 if y==88 else 420),"#232035")
	label(stage,"VOID REBIRTH  /  SWORD EDGE LOCK" if edge_ab else "VOID REBIRTH  /  GEAR ATLAS SWAP",Vector2(55,30),31)
	label(stage,"A  /  EXISTING ATLAS EDGE" if edge_ab else "A  /  ORIGINAL GEAR ART",Vector2(80,108),26)
	label(stage,"B  /  BRIGHTER EDGE ONLY" if edge_ab else "B  /  NEW ATLAS GEAR",Vector2(1030,108),26)
	label(stage,"GAMEPLAY SCALE",Vector2(80,505),25)
	label(stage,"GAMEPLAY SCALE",Vector2(1030,505),25)
	var caption := label(stage,"",Vector2(55,940),27)
	for i in 4:
		var rig: Node2D = AtlasRig.new() if i%2==0 and not edge_ab else GearAtlasRig.new()
		if edge_ab and i%2==1:
			rig.gear_texture = EDGE
		rig.position = Vector2(483 if i%2==0 else 1433,386 if i<2 else 765)
		rig.scale = Vector2.ONE*(0.77 if i<2 else 0.32)
		stage.add_child(rig)
		rigs.append(rig)
	for yy: int in [386,765]:
		for xx: int in [253,1203]:
			var floor_line := Line2D.new()
			floor_line.points = PackedVector2Array([Vector2(xx,yy),Vector2(xx+460,yy)])
			floor_line.width = 2
			floor_line.default_color = Color("#5e5369")
			floor_line.z_index = 1
			stage.add_child(floor_line)
	var count := 0
	var max_grip := 0.0
	var trials := [
		["SWORD / RUN → COMBO → RUN","warrior_drill","sword",false,&"iron_falchion"],
		["GAUNTLETS / PUNCH → RECOVERY","fist_punch","gauntlets",false,&""],
		["BOW / DRAW → RELEASE → RECOVERY","bow_shot","bow",false,&""],
		["BOW MIRRORED / DRAW → RELEASE → RECOVERY","bow_shot","bow",true,&""],
	]
	if edge_ab:
		trials = [trials[0],["SWORD MIRRORED / RUN → COMBO → RUN","warrior_drill","sword",true,&"iron_falchion"]]
	for trial in trials:
		var id: String = trial[1]
		var gear: String = trial[2]
		var looks := {GearDisplay.SLOT_WEAPON:GearDisplay.describe(trial[4],GearDisplay.SLOT_WEAPON),GearDisplay.SLOT_ARMOR:GearDisplay.default_for(GearDisplay.SLOT_ARMOR),GearDisplay.SLOT_TRINKET:GearDisplay.default_for(GearDisplay.SLOT_TRINKET)}
		for rig in rigs:
			rig.apply_looks(looks)
			rig.set_facing_left(trial[3])
		caption.text = trial[0]
		var dur := libs.duration(id)
		var n := ceili(dur * 30.0)
		var holds := 9 if id=="warrior_drill" else 15
		for frame in n + holds * 2:
			var t := clampf(float(frame-holds)/30.0,0.0,dur)
			var pose := libs.sample_pose(id,t)
			for rig in rigs:
				rig.sample_equipment(pose,gear,libs.draw_weight(id,t))
			for i: int in [0,2]:
				for mount: String in rigs[i].get_mount_ids():
					var delta: float = rigs[i].get_mount(mount).distance_to(rigs[i+1].get_mount(mount))
					max_anchor_delta = maxf(max_anchor_delta, delta)
					if delta > 0.02:
						failures += 1
				for key in ["glove_r","glove_l"] if gear=="gauntlets" else [gear]:
					max_grip = maxf(max_grip,rigs[i+1].atlas_grip_delta(key))
			await RenderingServer.frame_post_draw
			if rigs.any(func(rig): return rig._atlas_draw_count != 26):
				draw_failures += 1
			var im := root.get_texture().get_image()
			if im.save_png("%s/%05d.png" % [out,count]) != OK:
				push_error("PNG capture failed")
				quit(3)
				return
			count += 1
		print("GEAR_SEGMENT ",gear," left=",trial[3]," end_frame=",count)
	print("ATLAS_GRIP_MAX ",max_grip)
	print("GEAR_ATLAS frames=",count," mismatch=",failures," unready_draws=",draw_failures," max_mount=",max_anchor_delta," fps=30 body_atlas_draws=26 renderer=",RenderingServer.get_video_adapter_name())
	quit(int(failures>0 or draw_failures>0 or max_grip>0.001))
