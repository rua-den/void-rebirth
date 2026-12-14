extends SceneTree
const AtlasRig := preload("res://tools/visual/warrior_atlas_pilot/atlas_rig.gd")
const BEFORE_RIM := preload("res://tools/visual/warrior_atlas_pilot/warrior_rim_before.png")
const Locked := preload("res://game/presentation/characters/production_lab/equipment_v08/locked_motion.gd")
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
	if DisplayServer.get_name() == "headless" or not libs.load_locked_library():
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
	label(stage,"VOID REBIRTH  /  WARRIOR ATLAS RIM A-B",Vector2(55,30),31)
	label(stage,"A  /  ORIGINAL ATLAS RIM",Vector2(80,108),26)
	label(stage,"B  /  SLIGHTLY THICKER RIM",Vector2(1030,108),26)
	label(stage,"GAMEPLAY SCALE",Vector2(80,505),25)
	label(stage,"GAMEPLAY SCALE",Vector2(1030,505),25)
	var caption := label(stage,"",Vector2(55,940),27)
	for i in 4:
		var rig: Node2D = AtlasRig.new()
		if i%2==0:
			rig.atlas_texture = BEFORE_RIM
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
	var d := libs.duration("warrior_drill")
	var n := ceili(d*30.0)
	for lane in 2:
		var weapon_id := &"rusted_blade" if lane==0 else &"iron_falchion"
		var looks := {GearDisplay.SLOT_WEAPON:GearDisplay.describe(weapon_id,GearDisplay.SLOT_WEAPON),GearDisplay.SLOT_ARMOR:GearDisplay.default_for(GearDisplay.SLOT_ARMOR),GearDisplay.SLOT_TRINKET:GearDisplay.default_for(GearDisplay.SLOT_TRINKET)}
		for rig in rigs:
			rig.apply_looks(looks)
			rig.set_facing_left(lane==1)
		caption.text = ("RUSTED BLADE  /  FACING RIGHT" if lane==0 else "IRON FALCHION  /  FACING LEFT") + "    ·    RUN → COMBO → RUN"
		for frame in n:
			var pose := libs.sample_pose("warrior_drill",float(frame)/30.0)
			for rig in rigs:
				rig.sample_equipment(pose,"sword")
			for i: int in [0,2]:
				for mount: String in rigs[i].get_mount_ids():
					max_anchor_delta = maxf(max_anchor_delta, rigs[i].get_mount(mount).distance_to(rigs[i+1].get_mount(mount)))
					if max_anchor_delta > 0.02:
						failures += 1
				max_tip_delta = maxf(max_tip_delta, rigs[i].get_weapon_tip().distance_to(rigs[i+1].get_weapon_tip()))
				if max_tip_delta > 0.02:
					failures += 1
			await RenderingServer.frame_post_draw
			if rigs.any(func(rig): return rig._atlas_draw_count != 26):
				draw_failures += 1
			var im := root.get_texture().get_image()
			if im.save_png("%s/%05d.png" % [out,count]) != OK:
				push_error("PNG capture failed")
				quit(3)
				return
			count += 1
	print("WARRIOR_ATLAS frames=",count," mismatch=",failures," unready_draws=",draw_failures," max_mount=",max_anchor_delta," max_tip=",max_tip_delta," fps=30 gear_states=2 draws=26 renderer=",RenderingServer.get_video_adapter_name())
	quit(int(failures>0 or draw_failures>0))
