extends "res://game/presentation/characters/live/live_equipment_rig.gd"
## Lab A only. Uses the original stock solver, 15 bones/17 mounts, weapon
## registration and all pose positions. Only custom wearable drawing and
## per-shin distal paint suppression differ. No runtime selector references us.
const MASK_FRACTION := (86.0-26.0)/76.0
# Stock Lab A measured far heel support misses were +2.429 logical px.
# A fixed -0.65px facing-local registration adjustment is bounded below
# the reviewed 1px cap, identical across frames: no contact-dependent jump.
const FAR_HEEL_X := -0.65
var active_slots: Dictionary = {}
var fit_parts: Dictionary = {}
var fit_texture: ImageTexture
var feet: Dictionary = {}
var part_transforms: Dictionary = {}
var alpha_points: Dictionary = {}
var guard_parts: Dictionary = {}
var guard_texture: ImageTexture
var guard_transforms: Dictionary = {}
var guard_alpha_points: Dictionary = {}
var source_image: Image

func configure_fit(manifest: Dictionary, source: Image, equipment: Dictionary) -> bool:
	if manifest.get("render_parts_count") != 15 or manifest.get("source_parts_expected") != 13:
		return false
	fit_texture=ImageTexture.create_from_image(source)
	source_image=source
	for part: Dictionary in manifest.parts:
		var id: String=part.id
		if fit_parts.has(id):
			return false
		var slot: StringName=StringName(part.slot)
		if not Wearables.WORN_SLOTS.has(slot):
			return false
		var a: Array=part.region
		if a.size()!=4 or a[0]<0 or a[1]<0 or a[2]<=0 or a[3]<=0 or a[0]+a[2]>source.get_width() or a[1]+a[3]>source.get_height():
			return false
		if part.pivot.size()!=2 or part.scale.size()!=2 or part.scale[0]<=0 or part.scale[1]<=0:
			return false
		fit_parts[id]=part
		if id.begins_with("boot_") or id.begins_with("greave_"):
			var points:=PackedVector2Array()
			for y: int in int(a[3]):
				for x: int in int(a[2]):
					if source.get_pixel(int(a[0])+x,int(a[1])+y).a>=32.0/255.0:
						points.append(Vector2(x+0.5,y+0.5)-Vector2(part.pivot[0],part.pivot[1]))
			if points.is_empty():
				return false
			alpha_points[id]=points
	for slot: StringName in Wearables.WORN_SLOTS:
		if not equipment.has(slot):
			continue
		var row: Dictionary=equipment[slot]
		var expected:=V101RustEquipmentContent.template_id(slot,true,2)
		if StringName(row.get("template_id",""))!=expected or row.get("tier")!=2 or row.get("slot_id")!=String(slot):
			# A legal noncandidate tier retains its actual registered stock art.
			continue
		active_slots[slot]=true
	return fit_parts.size()==15 and alpha_points.size()==6

func configure_guards(manifest: Dictionary, source: Image) -> bool:
	if manifest.get("schema")!="main-character-r06-review-only-closed-guard-polish-v1" or manifest.get("guard_parts",[]).size()!=9:
		return false
	var expected:=["shin_lining_l","arm_lining_l","knee_guard_l","upper_guard_l","shin_lining_r","arm_lining_r","knee_guard_r","upper_guard_r","armhole_closure"]
	for part: Dictionary in manifest.guard_parts:
		var id: String=part.id
		if not expected.has(id) or guard_parts.has(id):
			return false
		var slot: String=part.slot
		if slot!=("boots" if id.begins_with("shin_") or id.begins_with("knee_") else "chest"):
			return false
		var a: Array=part.region
		if a.size()!=4 or a[0]<0 or a[1]<0 or a[2]<=0 or a[3]<=0 or a[0]+a[2]>source.get_width() or a[1]+a[3]>source.get_height():
			return false
		guard_parts[id]=part
		if id.begins_with("shin_lining_"):
			var points:=PackedVector2Array()
			for y: int in int(a[3]):
				for x: int in int(a[2]):
					if source.get_pixel(int(a[0])+x,int(a[1])+y).a>=32.0/255.0:
						points.append(Vector2(x+0.5,y+0.5)-Vector2(part.pivot[0],part.pivot[1]))
			if points.is_empty():
				return false
			guard_alpha_points[id]=points
	guard_texture=ImageTexture.create_from_image(source)
	return guard_parts.size()==9

func sample_equipment(pose: Dictionary, gear: String, draw_weight: float=0.0) -> void:
	# Never change the authoritative dictionary, even indirectly through
	# the original _apply() reference assignment.
	super.sample_equipment(pose.duplicate(true),gear,draw_weight)
	for slot: StringName in Wearables.WORN_SLOTS:
		if not active_slots.has(slot):
			continue
		for sprite: Sprite2D in wearable_sprites(slot):
			sprite.hide()
	# Actual W2 stock wearable ownership is still bound; only the isolated
	# candidate art draws in place of those stock nodes.
	for part: Node2D in _armor_parts:
		part.hide()
	_prepare_transforms()
	queue_redraw()

func _mirror() -> Transform2D:
	return Transform2D(Vector2(-1.0 if _left else 1.0,0),Vector2.DOWN,Vector2.ZERO)

func _prepare_transforms() -> void:
	part_transforms.clear()
	feet.clear()
	guard_transforms.clear()
	if _pose.is_empty():
		return
	for id: String in fit_parts:
		var row: Dictionary=fit_parts[id]
		if not active_slots.has(StringName(row.slot)):
			continue
		var transform: Transform2D
		if id.begins_with("boot_"):
			continue
		elif id.begins_with("greave_"):
			var side:=id.right(1)
			var knee: Vector2=_pose[side+"_knee"]
			var ankle: Vector2=_pose[side+"_ankle"]
			var axis:=ankle-knee
			# Existing shin bone direction; draw-only midpoint. No new joint.
			transform=_mirror()*Transform2D(axis.angle()-PI*0.5,Vector2(row.scale[0],row.scale[1]),0.0,knee.lerp(ankle,0.5))
		else:
			var mount:=mount_node(row.mount)
			if mount==null:
				continue
			var stock_mount:=global_transform.affine_inverse()*mount.global_transform
			transform=stock_mount*Transform2D(deg_to_rad(float(row.rotation_degrees)),Vector2(row.scale[0],row.scale[1]),0.0,Vector2.ZERO)
		part_transforms[id]=transform
	_prepare_guards()
	if active_slots.has(&"boots"):
		for side: String in ["l","r"]:
			_prepare_boot(side)

func _prepare_boot(side: String) -> void:
	var ankle: Vector2=_pose[side+"_ankle"]
	var heel: Vector2=_pose[side+"_heel"]
	var toe: Vector2=_pose[side+"_toe"]
	var pitch: float=(toe-heel).angle()
	var contact: float=smoothstep(0.0,1.0,clampf((toe.y+12.0)/4.0,0.0,1.0)) if pitch>0.0 else 0.0
	var toe_pitch:=pitch*(1.0-0.87*contact)
	var details: Dictionary={"ankle":str(ankle),"heel":str(heel),"toe":str(toe),"pitch_degrees":rad_to_deg(pitch),"toe_pitch_degrees":rad_to_deg(toe_pitch),"relative_flex":rad_to_deg(pitch-toe_pitch)}
	var all_points:=PackedVector2Array()
	for role: String in ["heel","toe"]:
		var id: String="boot_"+side+"_"+role
		var row: Dictionary=fit_parts[id]
		var marker: Vector2=heel if role=="heel" else toe
		var angle: float=pitch if role=="heel" else toe_pitch
		var horizontal:=FAR_HEEL_X if side=="l" and role=="heel" else 0.0
		var transform:=_mirror()*Transform2D(angle,Vector2(row.scale[0],row.scale[1]),0.0,marker+Vector2(horizontal,8))
		var points: PackedVector2Array=alpha_points[id]
		var maximum: float=-INF
		for px: Vector2 in points:
			maximum=maxf(maximum,(transform*px).y)
		var planted: bool=absf(marker.y+8.0)<0.03
		var correction: float=-maximum if planted else minf(0.0,-maximum)
		# A visual registration adjustment only. Large corrections are a HOLD,
		# not silently stretched or treated as new physics.
		transform.origin.y+=correction
		var transformed:=PackedVector2Array()
		var support_x: float=INF
		var max_after: float=-INF
		for px: Vector2 in points:
			var point: Vector2=transform*px
			transformed.append(point)
			max_after=maxf(max_after,point.y)
			if absf(point.y)<=1.0:
				support_x=minf(support_x,absf(point.x-(_mirror()*marker).x))
		all_points.append_array(transformed)
		details[role]={"planted":planted,"sole_y":max_after,"support_x_error":support_x if is_finite(support_x) else null,"vertical_correction":correction,"horizontal_registration":horizontal}
		part_transforms[id]=transform
	var max_sole: float=-INF
	for point: Vector2 in all_points:
		max_sole=maxf(max_sole,point.y)
	details.sole_max_y=max_sole
	details.cap_mask_enabled=true
	details.mask_fraction=MASK_FRACTION
	# Project source alpha32 cells through the exact representative draw
	# matrices for a logical-pixel diagnostic (NOT framebuffer pixels).
	var heel_cells:=_alpha_cells("boot_"+side+"_heel")
	var toe_cells:=_alpha_cells("boot_"+side+"_toe")
	var greave_cells:=_alpha_cells("greave_"+side)
	var boots:=heel_cells.duplicate()
	boots.merge(toe_cells,true)
	details.projected_heel_toe_overlap=_intersection(heel_cells,toe_cells)
	details.projected_boot_greave_overlap=_intersection(boots,greave_cells)
	var lining:=_alpha_cells("shin_lining_"+side)
	details.projected_boot_lining_overlap=_intersection(boots,lining)
	details.projected_greave_lining_overlap=_intersection(greave_cells,lining)
	details.projected_contiguous_clothing_chain=details.projected_boot_greave_overlap>0 or (details.projected_boot_lining_overlap>0 and details.projected_greave_lining_overlap>0)
	boots.merge(greave_cells,true)
	boots.merge(lining,true)
	var a: Vector2=_mirror()*Vector2(_pose[side+"_knee"])
	var b: Vector2=_mirror()*bare_draw_tip(side)
	var direction: Vector2=(b-a).normalized()
	var threshold: float=(b-a).length()*MASK_FRACTION
	var radius: float=(body_stroke_width(16.0)+live_rim_width())*0.5
	var raw:=0
	var outside:=0
	var bounds:=Rect2(a,Vector2.ZERO).expand(b).grow(radius+1.0)
	for y: int in range(floori(bounds.position.y),ceili(bounds.end.y)):
		for x: int in range(floori(bounds.position.x),ceili(bounds.end.x)):
			var cell:=Vector2i(x,y)
			var point:=Vector2(cell)+Vector2(0.5,0.5)
			if (point-a).dot(direction)<threshold:
				continue
			var nearest:=Geometry2D.get_closest_point_to_segment(point,a,b)
			if point.distance_to(nearest)<=radius:
				raw+=1
				if not boots.has(cell):
					outside+=1
	details.projected_raw_distal_cap_alpha_cells=raw
	details.projected_raw_distal_cap_outside_garment=outside
	details.distal_stock_paint="SUPPRESSED_BY_CLIPPED_FILL_AND_RIM; actual framebuffer coverage NOT_RUN"
	feet[side]=details

func _alpha_cells(id: String) -> Dictionary:
	var result: Dictionary={}
	var transform: Transform2D
	var points: PackedVector2Array
	if part_transforms.has(id) and alpha_points.has(id):
		transform=part_transforms[id]
		points=alpha_points[id]
	elif guard_transforms.has(id) and guard_alpha_points.has(id):
		transform=guard_transforms[id]
		points=guard_alpha_points[id]
	else:
		return result
	for p: Vector2 in points:
		var at: Vector2=transform*p
		result[Vector2i(floori(at.x),floori(at.y))]=true
	return result

func _intersection(a: Dictionary,b: Dictionary) -> int:
	var count:=0
	for cell: Vector2i in a:
		if b.has(cell):
			count+=1
	return count

func _prepare_guards() -> void:
	for id: String in guard_parts:
		var p: Dictionary=guard_parts[id]
		if not active_slots.has(StringName(p.slot)):
			continue
		var region: Array=p.region
		var transform: Transform2D
		if id=="armhole_closure":
			if not part_transforms.has("chest_shell"):
				continue
			var chest: Dictionary=fit_parts["chest_shell"]
			var t: Transform2D=part_transforms["chest_shell"]
			var point:=Vector2(float(chest.region[2])*0.18,float(chest.region[3])*0.32)-Vector2(chest.pivot[0],chest.pivot[1])
			transform=Transform2D(t.x.normalized()*float(p.logical_size[0])/float(region[2]),t.y.normalized()*float(p.logical_size[1])/float(region[3]),t*point)
		else:
			var side:=id.right(1)
			var a: Vector2
			var b: Vector2
			if id.begins_with("shin_"):
				a=_pose[side+"_knee"]
				b=bare_draw_tip(side)
			elif id.begins_with("arm_") or id.begins_with("upper_"):
				a=_pose["shoulder"]
				b=_pose[side+"_elbow"]
			else:
				a=_pose[side+"_knee"]
				b=_pose[side+"_ankle"]
			var d:=b-a
			var axis:=d.normalized()
			if id.begins_with("shin_") or id.begins_with("arm_"):
				var nominal:=76.0 if id.begins_with("shin_") else float(Motion.UPPER_ARM)
				transform=_mirror()*Transform2D(d.angle()-PI*0.5,Vector2(1.0,d.length()/nominal),0.0,a)
			elif id.begins_with("knee_"):
				var thigh: Vector2=a-Vector2(_pose["hip"])
				var summed:=thigh.normalized()+axis
				var bisector:=summed.normalized() if summed.length()>0.001 else axis
				var center:=a+axis*2.0
				transform=_mirror()*Transform2D(Vector2(bisector.y,-bisector.x)*float(p.logical_size[0])/float(region[2]),bisector*float(p.logical_size[1])/float(region[3]),center)
			else:
				var center:=a+d*0.54
				transform=_mirror()*Transform2D(Vector2(axis.y,-axis.x)*float(p.logical_size[0])/float(region[2]),axis*(0.73*d.length()+3.0)/float(region[3]),center)
		guard_transforms[id]=transform

func _guard(id: String) -> void:
	if not guard_transforms.has(id):
		return
	var p: Dictionary=guard_parts[id]
	var r: Array=p.region
	draw_set_transform_matrix(guard_transforms[id])
	draw_texture_rect_region(guard_texture,Rect2(-Vector2(p.pivot[0],p.pivot[1]),Vector2(r[2],r[3])),Rect2(r[0],r[1],r[2],r[3]),Color.WHITE,false,true)
	draw_set_transform_matrix(_mirror())

func proof() -> Dictionary:
	var answer:=feet.duplicate(true)
	if not active_slots.has(&"boots"):
		for s: String in ["l","r"]:
			answer[s]={"cap_mask_enabled":false,"ankle":str(_pose[s+"_ankle"]),"heel":str(_pose[s+"_heel"]),"toe":str(_pose[s+"_toe"])}
	return {"active_slots":active_slots.keys(),"feet":answer,"art_parts":part_transforms.keys(),"guard_parts":guard_transforms.keys()}

func _piece(id: String) -> void:
	if not part_transforms.has(id):
		return
	var p: Dictionary=fit_parts[id]
	var r: Array=p.region
	draw_set_transform_matrix(part_transforms[id])
	draw_texture_rect_region(fit_texture,Rect2(-Vector2(p.pivot[0],p.pivot[1]),Vector2(r[2],r[3])),Rect2(r[0],r[1],r[2],r[3]),Color.WHITE,false,true)
	draw_set_transform_matrix(_mirror())

func _shin(side: String, color: Color, width: float) -> void:
	var a: Vector2=_pose[side+"_knee"]
	var b: Vector2=bare_draw_tip(side)
	if not active_slots.has(&"boots"):
		_capsule(a,b,width,color)
		return
	# Preserve the entire proximal original capsule, suppress the distal
	# source cap only. The rim AND fill terminate at the same local plane:
	# no old endpoint circle, no whole-node transparency/shader bleed.
	draw_line(a,a.lerp(b,MASK_FRACTION),color,width,true)
	draw_circle(a,width*0.5,color,true,-1.0,true)

func _leg_draw(side: String,color: Color) -> void:
	_capsule(_pose["hip"],_pose[side+"_knee"],body_stroke_width(18.0),color)
	_shin(side,color,body_stroke_width(16.0))

func _wear_leg(side: String) -> void:
	_guard("shin_lining_"+side)
	_piece("cuisse_"+side)
	_piece("greave_"+side)
	_guard("knee_guard_"+side)
	_piece("boot_"+side+"_heel")
	_piece("boot_"+side+"_toe")

func _draw() -> void:
	if _pose.is_empty():
		return
	# Keep stock original rim pass order, line widths, caps, mirroring,
	# colors, every non-boot silhouette and exact head radius.
	var rim_width: float=live_rim_width()
	draw_set_transform_matrix(_mirror())
	for side: String in ["l","r"]:
		_capsule(_pose["hip"],_pose[side+"_knee"],body_stroke_width(18.0)+rim_width,LIVE_RIM)
		_shin(side,LIVE_RIM,body_stroke_width(16.0)+rim_width)
		_capsule(_pose["shoulder"],_pose[side+"_elbow"],body_stroke_width(15.0)+rim_width,LIVE_RIM)
		_capsule(_pose[side+"_elbow"],_pose[side+"_wrist"],body_stroke_width(14.0)+rim_width,LIVE_RIM)
		draw_circle(_pose[side+"_wrist"],9.0+rim_width*0.5,LIVE_RIM,true,-1.0,true)
	_capsule(_pose["hip"],_pose["neck"],body_stroke_width(21.0)+rim_width,LIVE_RIM)
	_capsule(_pose["neck"],_pose["head"],body_stroke_width(15.0)+rim_width,LIVE_RIM)
	draw_circle(_pose["head"],Motion.HEAD_RADIUS+rim_width*0.5,LIVE_RIM,true,-1.0,true)
	# Same stock fill/body layering; actual candidate art in body-local
	# order prevents far arm/shoulder from drawing over the opaque head.
	_leg_draw("l",BODY_DEPTH)
	_wear_leg("l")
	_arm_draw("l",BODY_DEPTH)
	_guard("arm_lining_l")
	_guard("upper_guard_l")
	_piece("bracer_l")
	_piece("shoulder_l")
	_capsule(_pose["hip"],_pose["neck"],body_stroke_width(21.0),BODY_PRIMARY)
	_capsule(_pose["neck"],_pose["head"],body_stroke_width(15.0),BODY_PRIMARY)
	_piece("chest_shell")
	_guard("armhole_closure")
	_piece("waist_band")
	_leg_draw("r",BODY_PRIMARY)
	_wear_leg("r")
	_arm_draw("r",BODY_PRIMARY)
	_guard("arm_lining_r")
	_guard("upper_guard_r")
	_piece("bracer_r")
	_piece("shoulder_r")
	draw_circle(_pose["head"],Motion.HEAD_RADIUS,BODY_PRIMARY,true,-1.0,true)
	_piece("helmet_cap")
	draw_set_transform_matrix(Transform2D.IDENTITY)
