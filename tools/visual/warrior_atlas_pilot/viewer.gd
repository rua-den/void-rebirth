extends Control
## Editor/audition scene only; never loaded by the game or included in an export.
const Rig := preload("res://tools/visual/warrior_atlas_pilot/gear_atlas_rig.gd")
const Library := preload("res://game/presentation/characters/production_lab/equipment_v08/equipment_library.gd")
const MASTER := preload("res://tools/visual/warrior_atlas_pilot/gear_edge_candidate.png")
const DIR := "res://tools/visual/warrior_atlas_pilot/"
const CENTER := Vector2(716,548)
const VIEW := Rect2(45,120,1420,758)
const IDS := ["combat_idle","run","slash_1","warrior_drill","mage_idle","cast","bow_ready","bow_shot","fists_ready","fist_punch","hit","death"]
const DROPS := ["Full gear atlas","sword","bow","glove_r","glove_l"]
const MAX_BYTES := 5*1024*1024
var _stage := Node2D.new()
var _rig := Rig.new()
var _mounts := Node2D.new()
var _markers: Dictionary = {}
var _library := Library.new()
var _selector: OptionButton
var _drop_selector: OptionButton
var _seek: HSlider
var _play: Button
var _zoom_label: Label
var _status: Label
var _spec: Dictionary
var _master_image: Image
var _current_image: Image
var _clip := "combat_idle"
var _time := 0.0
var _speed:=1.0
var _zoom:=1.0
var _paused:=false
var _dragging:=false
var _mirror:=false
var _capture_count:=0

func _ready() -> void:
	if not _library.load_library():
		push_error(_library.error)
		get_tree().quit(3)
		return
	_spec=JSON.parse_string(FileAccess.get_file_as_string(DIR+"lock/gear_lock.json"))
	_master_image=MASTER.get_image()
	_master_image.convert(Image.FORMAT_RGBA8)
	_current_image=_master_image.duplicate()
	_place(ColorRect.new(),Rect2(0,0,1920,1080)).color=Color("#13101e")
	_label("VOID REBIRTH   /   ANIMATION ATLAS LAB",Rect2(48,22,1350,60),45,self)
	_label("SAME RIG · SWAPPABLE ART · LAB ONLY",Rect2(51,84,830,33),20,self)
	var container:=SubViewportContainer.new()
	container.stretch=true
	container.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_place(container,VIEW)
	var sub:=SubViewport.new()
	sub.size=Vector2i(VIEW.size)
	sub.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	container.add_child(sub)
	var backdrop:=ColorRect.new()
	backdrop.color=Color("#282238")
	backdrop.size=VIEW.size
	backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sub.add_child(backdrop)
	sub.add_child(_stage)
	_stage.position=CENTER
	for x in range(-3200,3201,80):
		_grid_line(Vector2(x,-1400),Vector2(x,1400),Color("#322b41"),1.0)
	for y in range(-1440,1441,80):
		_grid_line(Vector2(-3200,y),Vector2(3200,y),Color("#322b41"),1.0)
	_grid_line(Vector2(-3200,0),Vector2(3200,0),Color("#655573"),2.0)
	_rig.gear_texture=MASTER
	_stage.add_child(_rig)
	_stage.add_child(_mounts)
	_mounts.z_index=12
	_mounts.visible=false
	for id in _rig.get_mount_ids():
		var marker:=Polygon2D.new()
		marker.color=Color("#f7be75") if not id.begins_with("vfx") else Color("#e1a4f4")
		var poly:=PackedVector2Array()
		for i in 12:
			poly.append(Vector2.from_angle(TAU*i/12.0)*4.0)
		marker.polygon=poly
		_mounts.add_child(marker)
		_markers[id]=marker
	var surface:=Control.new()
	_place(surface,VIEW)
	surface.mouse_default_cursor_shape=Control.CURSOR_DRAG
	surface.gui_input.connect(_on_view_input)
	_label("WHEEL / ZOOM     DRAG / PAN",Rect2(68,132,650,36),19,self).mouse_filter=Control.MOUSE_FILTER_IGNORE
	_make_controls()
	get_window().files_dropped.connect(_on_files_dropped)
	_select(0)
	if OS.get_cmdline_user_args().has("--self-test"):
		call_deferred("_self_test")

func _place(node: Control, rect: Rect2) -> Control:
	add_child(node)
	node.position=rect.position
	node.size=rect.size
	return node

func _label(title: String, rect: Rect2, text_size: int, parent: Node) -> Label:
	var l:=Label.new()
	l.text=title
	l.add_theme_color_override("font_color",Color("#e8dcf2"))
	l.add_theme_font_size_override("font_size",text_size)
	parent.add_child(l)
	l.position=rect.position
	l.size=rect.size
	return l

func _grid_line(a: Vector2,b: Vector2,color: Color,width: float) -> void:
	var line:=Line2D.new()
	line.points=PackedVector2Array([a,b])
	line.width=width
	line.default_color=color
	_stage.add_child(line)

func _button(title: String, callback: Callable, parent: BoxContainer) -> Button:
	var b:=Button.new()
	b.text=title
	b.custom_minimum_size.y=44
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _heading(title: String, parent: BoxContainer) -> void:
	var l:=Label.new()
	l.text=title
	l.add_theme_font_size_override("font_size",24)
	l.add_theme_color_override("font_color",Color("#c4a4eb"))
	parent.add_child(l)

func _make_controls() -> void:
	_place(ColorRect.new(),Rect2(1485,120,390,876)).color=Color("#211a2d")
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	_place(column,Rect2(1512,142,330,824))
	_heading("ANIMATION",column)
	_selector=OptionButton.new()
	for id in IDS:
		_selector.add_item(_library.get_label(id))
	_selector.custom_minimum_size.y=49
	_selector.item_selected.connect(_select)
	column.add_child(_selector)
	_play=_button("Pause",_toggle_play,column)
	var playback:=OptionButton.new()
	for n in ["0.25×","0.5×","1×","2×"]: playback.add_item(n)
	playback.select(2)
	playback.item_selected.connect(func(i: int): _speed=[0.25,0.5,1.0,2.0][i])
	column.add_child(playback)
	_heading("CAMERA",column)
	var zoom_row:=HBoxContainer.new()
	column.add_child(zoom_row)
	var small:=_button("−",func(): _scale_about(CENTER,0.8),zoom_row)
	small.custom_minimum_size.x=60
	var big:=_button("+",func(): _scale_about(CENTER,1.25),zoom_row)
	big.custom_minimum_size.x=60
	_button("Reset view",_reset_camera,zoom_row)
	_zoom_label=Label.new()
	_zoom_label.text="100%"
	column.add_child(_zoom_label)
	_button("Mirror",_flip,column)
	_button("Show / hide sockets",func(): _mounts.visible=not _mounts.visible,column)
	_heading("DROP PNG INTO WINDOW",column)
	_drop_selector=OptionButton.new()
	for n in DROPS: _drop_selector.add_item(n)
	column.add_child(_drop_selector)
	_button("Restore reference art",_restore,column)
	_status=Label.new()
	_status.text="Reference atlas. Drop the packed PNG or choose a single lock cell above."
	_status.custom_minimum_size=Vector2(330,94)
	_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	_label("TIMELINE  /  DRAG TO SCRUB",Rect2(50,895,900,35),24,self)
	_seek=HSlider.new()
	_seek.min_value=0.0
	_seek.max_value=1.0
	_seek.step=0.001
	_seek.value_changed.connect(_scrub)
	_place(_seek,Rect2(53,944,1385,45))
	_label("16:9 LOGICAL WORKSPACE · NO CHANGE TO V1 RUNTIME",Rect2(51,1017,1300,32),20,self)

func _on_view_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			_scale_about(e.position,1.12 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.12)
			accept_event()
		elif e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE]:
			_dragging=e.pressed
			accept_event()
	elif e is InputEventMouseMotion and _dragging:
		if not (e.button_mask & (MOUSE_BUTTON_MASK_LEFT|MOUSE_BUTTON_MASK_MIDDLE)):
			_dragging=false
		else:
			_stage.position=(_stage.position+e.relative).clamp(Vector2(-1900,-1500),Vector2(3320,2230))
		accept_event()

func _scale_about(p: Vector2,factor: float) -> void:
	var n:=clampf(_zoom*factor,0.30,3.75)
	_stage.position=p+(_stage.position-p)*(n/_zoom)
	_zoom=n
	_stage.scale=Vector2.ONE*n
	_zoom_label.text="%d%%" % roundi(n*100.0)

func _reset_camera() -> void:
	_zoom=1.0
	_stage.scale=Vector2.ONE
	_stage.position=CENTER
	_zoom_label.text="100%"

func _select(i: int) -> void:
	_selector.select(i)
	_clip=IDS[i]
	_time=0.0
	_seek.set_value_no_signal(0.0)
	_pose()

func _toggle_play() -> void:
	_paused=not _paused
	_play.text="Play" if _paused else "Pause"

func _flip() -> void:
	_mirror=not _mirror
	_rig.set_facing_left(_mirror)

func _scrub(pos: float) -> void:
	_paused=true
	_play.text="Play"
	_time=pos*_library.duration(_clip)
	_pose()

func _process(delta: float) -> void:
	if not _paused:
		var dur:=_library.duration(_clip)
		_time=fposmod(_time+delta*_speed,dur)
		_seek.set_value_no_signal(_time/dur)
		_pose()

func _pose() -> void:
	var controls:=_library.sample_pose(_clip,_time)
	_rig.sample_equipment(controls,_library.get_gear(_clip),_library.draw_weight(_clip,_time))
	for id in _markers:
		_markers[id].position=_stage.to_local(_rig.mount_node(id).global_position)

func _asset_rect(id: String) -> Rect2i:
	var rr: Array=_spec["items"][id]["rect"]
	return Rect2i(rr[0],rr[1],rr[2],rr[3])

func _restore() -> void:
	_current_image=_master_image.duplicate()
	_apply_texture(MASTER)
	_status.text="Reference art restored. No file was changed."

func _apply_texture(texture: Texture2D) -> void:
	_rig.gear_texture=texture
	for id in _rig._gear_sprites:
		var a: AtlasTexture=_rig._gear_sprites[id].texture
		a.atlas=texture
	_rig.queue_redraw()

func _on_files_dropped(paths: PackedStringArray) -> void:
	if paths.size()!=1:
		_status.text="Drop one PNG at a time. Art unchanged."
		return
	_try_drop(paths[0],DROPS[_drop_selector.selected])

func _try_drop(path: String,key: String) -> bool:
	var full:=key==DROPS[0]
	var expected:=Vector2i(1024,384) if full else _asset_rect(key).size
	var f:=FileAccess.open(path,FileAccess.READ) if path.get_extension().to_lower()=="png" else null
	if f==null or f.get_length()<33 or f.get_length()>MAX_BYTES:
		return _reject("Use one PNG smaller than 5 MiB.")
	var bytes:=f.get_buffer(f.get_length())
	var sig:=PackedByteArray([137,80,78,71,13,10,26,10])
	if bytes.slice(0,8)!=sig or bytes.slice(12,16).get_string_from_ascii()!="IHDR":
		return _reject("Not a valid PNG header.")
	var wh:=Vector2i(_be32(bytes,16),_be32(bytes,20))
	if wh!=expected:
		return _reject("Wrong size: expected %d × %d." % [expected.x,expected.y])
	var im:=Image.new()
	if im.load_png_from_buffer(bytes)!=OK or im.get_size()!=expected:
		return _reject("PNG cannot be decoded.")
	im.convert(Image.FORMAT_RGBA8)
	var candidate:=_current_image.duplicate()
	if full:
		var allowed: Array[Rect2i]=[]
		for id: String in _spec["items"]:
			var r:=_asset_rect(id)
			var reason:=_cell_error(im.get_region(r),id)
			if not reason.is_empty(): return _reject(id+": "+reason)
			allowed.append(r)
		for y in expected.y:
			for x in expected.x:
				if im.get_pixel(x,y).a*255.0<64.0: continue
				var inside:=false
				for r in allowed:
					if r.has_point(Vector2i(x,y)): inside=true; break
				if not inside: return _reject("Opaque pixels outside locked cells.")
		candidate=im
	else:
		var reason:=_cell_error(im,key)
		if not reason.is_empty(): return _reject(key+": "+reason)
		candidate.blit_rect(im,Rect2i(Vector2i.ZERO,expected),_asset_rect(key).position)
	_current_image=candidate
	_apply_texture(ImageTexture.create_from_image(candidate))
	_status.text="Loaded: "+path.get_file()+"\nVisual preview only. Verify the painted grip."
	return true

func _be32(bytes: PackedByteArray,i: int) -> int:
	return (int(bytes[i])<<24)|(int(bytes[i+1])<<16)|(int(bytes[i+2])<<8)|int(bytes[i+3])

func _reject(reason: String) -> bool:
	_status.text=reason+" Art unchanged."
	return false

func _cell_error(im: Image,id: String) -> String:
	var ref:=_master_image.get_region(_asset_rect(id))
	var size:=im.get_size()
	var p0:=Vector2i(size)
	var p1:=Vector2i(-1,-1)
	var q0:=Vector2i(size)
	var q1:=Vector2i(-1,-1)
	var intersect:=0
	var union_count:=0
	var low:=float(_spec["criteria"]["alpha_silhouette_threshold"])/255.0
	var corridor: Array=_spec["bow_blank_string_corridor"]
	for y in size.y:
		for x in size.x:
			var pt:=Vector2i(x,y)
			var a:=im.get_pixel(x,y).a>=low
			var b:=ref.get_pixel(x,y).a>=low
			if a:
				p0=p0.min(pt)
				p1=p1.max(pt)
				if id=="bow" and x>=int(corridor[0]) and y>=int(corridor[1]) and x<int(corridor[2]) and y<int(corridor[3]):
					return "leave the bowstring corridor transparent"
			if b:
				q0=q0.min(pt)
				q1=q1.max(pt)
			if a or b: union_count+=1
			if a and b: intersect+=1
	if p1.x<0 or p0.x<2 or p0.y<2 or p1.x>=size.x-2 or p1.y>=size.y-2:
		return "empty sprite or missing clear margins"
	var tolerance:=int(_spec["criteria"]["max_bbox_delta_px"])
	if (p0-q0).abs().x>tolerance or (p0-q0).abs().y>tolerance or (p1-q1).abs().x>tolerance or (p1-q1).abs().y>tolerance:
		return "silhouette moved or resized"
	if float(intersect)/maxi(1,union_count)<float(_spec["criteria"]["min_alpha_iou"]):
		return "silhouette drifted too far"
	var g: Array=_spec["items"][id]["grip"]
	for y in range(int(g[1])-2,int(g[1])+3):
		for x in range(int(g[0])-2,int(g[0])+3):
			if im.get_pixel(x,y).a>=low: return ""
	return "nothing touches the locked grip"

func _self_test() -> void:
	_paused=true
	var at:=Vector2(400,250)
	var before:=_stage.to_local(at)
	_scale_about(at,1.5)
	assert(_stage.to_local(at).distance_to(before)<0.01)
	var press:=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_LEFT
	press.pressed=true
	_on_view_input(press)
	var move:=InputEventMouseMotion.new()
	move.button_mask=MOUSE_BUTTON_MASK_LEFT
	move.relative=Vector2(64,-23)
	var prev:=_stage.position
	_on_view_input(move)
	assert(_stage.position==prev+move.relative)
	_dragging=false
	_reset_camera()
	assert(_stage.position==CENTER and _zoom==1.0)
	assert(get_window().files_dropped.is_connected(_on_files_dropped))
	var previous:=_rig.gear_texture
	_drop_selector.select(0)
	_on_files_dropped(PackedStringArray([ProjectSettings.globalize_path(DIR+"gear_edge_candidate.png")]))
	assert(_rig.gear_texture!=previous and _status.text.begins_with("Loaded:"))
	_drop_selector.select(1)
	_on_files_dropped(PackedStringArray([ProjectSettings.globalize_path(DIR+"lock/templates/sword.png")]))
	assert(_status.text.begins_with("Loaded:"))
	var kept:=_rig.gear_texture
	_on_files_dropped(PackedStringArray([ProjectSettings.globalize_path(DIR+"lock/templates/bow.png")]))
	assert(_rig.gear_texture==kept and _status.text.begins_with("Wrong size"))
	_select(7); _scrub(0.42); _flip()
	var t:=_time
	assert(_clip=="bow_shot" and _paused and t>0.0 and _mirror)
	if DisplayServer.get_name()!="headless":
		_mounts.visible=true
		var args:=OS.get_cmdline_user_args()
		var idx:=args.find("--record-dir")
		if idx>=0:
			if idx+1>=args.size() or String(args[idx+1]).strip_edges().is_empty() or String(args[idx+1]).begins_with("--"):
				push_error("--record-dir requires a non-empty directory value")
				get_tree().quit(1)
				return
			var out:=String(args[idx+1]).strip_edges()
			DirAccess.make_dir_recursive_absolute(out)
			_on_files_dropped(PackedStringArray([ProjectSettings.globalize_path(DIR+"lock/templates/sword.png")]))
			for i in 150:
				if i==28: _select(2); _flip(); _scale_about(Vector2(720,415),1.30)
				if i==67: _select(9); _stage.position+=Vector2(114,-39)
				if i==107: _select(7); _reset_camera(); _mounts.visible=false
				_time=fposmod(float(i)/30.0,_library.duration(_clip))
				_seek.set_value_no_signal(_time/_library.duration(_clip))
				_pose()
				await RenderingServer.frame_post_draw
				assert(get_viewport().get_texture().get_image().save_png(out+"/%04d.png" % i)==OK)
				_capture_count+=1
	print("ATLAS_VIEWER_PASS zoom_cursor drag_pan reset packed_drop cell_drop rejected_size mirror scrub frames=",_capture_count)
	get_tree().quit()
