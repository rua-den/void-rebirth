extends Node2D
## Lab-only renderer. Draws the actual supplied modular sheet as 16 region
## commands on existing stock joint transforms plus the existing separate prop.
## One CanvasItem and shared textures; no gameplay, timeline or bone edits.
const DIR := "res://docs/visual/reviews/r01-grunt-modular-parts/candidate/"
const TEMPLATE := "res://tools/visual/grunt_modular_lab/registration-template.json"
const PROP := preload("res://assets/review/r01/motion/equipment/grunt-cleaver.png")
const PROP_GRIP := Vector2(110,166)
const PROP_ANGLE := 108.0
const FAR_SHADE := 0.78 # Candidate local material depth; source RGBA unchanged.
# Native fit review: the supplied cape starts near the waist, hides planted
# legs and reads as disconnected tails. Move only its art rect toward the
# existing shoulder. Keep its registered Torso socket and all joints intact.
const CAPE_ART_OFFSET := Vector2(0.0,-8.0)
const DEPTH: Array[String] = [
	"cape_back", "far_thigh", "far_calf", "far_foot", "far_upperarm", "far_forearm", "far_fist",
	"near_thigh", "near_calf", "near_foot", "pelvis", "torso", "hood_head", "near_upperarm",
	"near_forearm", "prop", "near_fist",
]
static var _sheet: ImageTexture
static var _data: Dictionary
static var _prop_scale := 0.0
static var _error := ""
static var _shader: Shader
static var _hulls: Dictionary = {}
var host: EnemyView
var rig: EnemyRig
var _rows: Array[Dictionary] = []
var _draw_count := 0
var _photo_flash := 0.0
var _photo_tone := 0.0
var _photo_hue := 0.0

static func failure(why: String) -> bool:
	_error = why
	return false

static func load_candidate() -> bool:
	if _sheet != null:
		return true
	if not FileAccess.file_exists(DIR+"cutouts.png") or not FileAccess.file_exists(DIR+"candidate.json") or not FileAccess.file_exists(DIR+"raw.png"):
		return failure("required actual 16-cutout sheet/raw/metadata absent")
	var spec: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEMPLATE))
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR+"candidate.json"))
	if not (spec is Dictionary) or not (meta is Dictionary):
		return failure("invalid metadata")
	if meta.get("template_sha256")!=FileAccess.get_sha256(TEMPLATE) or meta.get("source_sha256")!=spec.approved_reference.sha256 or meta.get("source_sha256")!=FileAccess.get_sha256("res://"+spec.approved_reference.path) or meta.get("sheet_sha256")!=FileAccess.get_sha256(DIR+"cutouts.png") or meta.get("raw_sha256")!=FileAccess.get_sha256(DIR+"raw.png"):
		return failure("candidate provenance mismatch")
	if FileAccess.get_sha256("res://"+spec.stock_scene.path)!=spec.stock_scene.sha256 or FileAccess.get_sha256("res://"+spec.prop.source_path)!=spec.prop.source_sha256:
		return failure("stock rig/prop provenance mismatch")
	var img := Image.load_from_file(DIR+"cutouts.png")
	if img==null or img.get_size()!=Vector2i(1024,1024) or img.get_format()!=Image.FORMAT_RGBA8:
		return failure("candidate must be normalized RGBA8 1024x1024")
	var groups: Variant = meta.get("groups")
	if not(groups is Dictionary) or groups.size()!=16 or meta.get("px_per_world_unit")!=4:
		return failure("all 16 cutouts with 4px/world required")
	var parsed := {}
	var cell_hashes := {}
	for rule: Dictionary in spec.groups:
		var row: Variant = groups.get(rule.key)
		if not(row is Dictionary):
			return failure("missing registered group "+rule.key)
		for field: String in ["region","pivot_pixel","distal_endpoint_pixel","sole_pixel_y","anchor"]:
			if not row.has(field) or row.get(field)!=rule.get(field):
				return failure("registration mismatch "+rule.key+" "+field)
		var r: Array=rule.region
		var p: Array=rule.pivot_pixel
		var rect := Rect2i(r[0],r[1],r[2],r[3])
		var tile := img.get_region(rect)
		var digest := tile.get_data().hex_encode().sha256_text()
		if cell_hashes.has(digest):
			return failure("duplicate cutout "+rule.key)
		cell_hashes[digest]=true
		var points := PackedVector2Array()
		for y in 256:
			var lo := 256
			var hi := -1
			for x in 256:
				if tile.get_pixel(x,y).a>=0.5:
					lo=mini(lo,x)
					hi=maxi(hi,x)
			if hi>=0:
				if lo<4 or hi>=252 or y<4 or y>=252:
					return failure("cutout crosses gutter "+rule.key)
				points.append((Vector2(lo,y)-Vector2(p[0],p[1]))/4.0)
				points.append((Vector2(hi+1,y+1)-Vector2(p[0],p[1]))/4.0)
				points.append((Vector2(lo,y+1)-Vector2(p[0],p[1]))/4.0)
				points.append((Vector2(hi+1,y)-Vector2(p[0],p[1]))/4.0)
		if points.size()<16:
			return failure("empty/inadequate opaque cutout "+rule.key)
		_hulls[rule.key]=Geometry2D.convex_hull(points)
		var art_offset:=CAPE_ART_OFFSET if rule.key=="cape_back" else Vector2.ZERO
		parsed[rule.key]={"anchor":rule.anchor,"region":Rect2(rect),
			"local":Rect2(-Vector2(p[0],p[1])/4.0+art_offset,Vector2(64,64)),
			"art_offset":art_offset,
			"tint":FAR_SHADE if String(rule.key).begins_with("far_") else 1.0}
	# Bind the already approved complete prop at the same original socket and
	# conservative uniform reach as the partial C proof, not baked-frame angles.
	var prop_img := PROP.get_image()
	var max_radius := 0.0
	var prop_points := PackedVector2Array()
	for y in prop_img.get_height():
		var lo := prop_img.get_width()
		var hi := -1
		for x in prop_img.get_width():
			if prop_img.get_pixel(x,y).a>=0.5:
				max_radius=maxf(max_radius,Vector2(x,y).distance_to(PROP_GRIP))
				lo=mini(lo,x)
				hi=maxi(hi,x)
		if hi>=0:
			prop_points.append(Vector2(lo,y)-PROP_GRIP)
			prop_points.append(Vector2(hi+1,y+1)-PROP_GRIP)
	if max_radius<=0.0:
		return failure("opaque prop was absent")
	_prop_scale=28.0/max_radius
	for i in prop_points.size():
		prop_points[i]*=_prop_scale
	_hulls["prop"]=Geometry2D.convex_hull(prop_points)
	parsed["prop"]={"anchor":spec.prop.anchor,"region":Rect2(Vector2.ZERO,PROP.get_size()),
		"local":Rect2(-PROP_GRIP*_prop_scale,PROP.get_size()*_prop_scale),"art_offset":Vector2.ZERO,"tint":1.0}
	if parsed.size()!=DEPTH.size():
		return failure("incomplete depth registration")
	img.generate_mipmaps()
	_sheet=ImageTexture.create_from_image(img)
	_data=parsed
	_shader=Shader.new()
	var source := """
shader_type canvas_item;
render_mode unshaded;
uniform float tone;
uniform float hue_shift;
uniform float flash_amount;
varying vec4 draw_mod;
vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0/3.0, 2.0/3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z+(q.w-q.y)/(6.0*d+e)),d/(q.x+e),q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx+vec3(1.0,2.0/3.0,1.0/3.0))*6.0-3.0);
	return c.z*mix(vec3(1.0),clamp(p-1.0,vec3(0.0),vec3(1.0)),c.y);
}
void vertex(){ draw_mod=COLOR; }
void fragment(){
	vec4 px=texture(TEXTURE, UV);
	vec3 rgb=px.rgb*draw_mod.rgb;
	rgb=tone>=0.0?mix(rgb,vec3(1.0),tone):rgb*(1.0+tone);
	if(abs(hue_shift)>0.000001){
		vec3 hsv=rgb2hsv(rgb); hsv.x=fract(hsv.x+hue_shift); rgb=hsv2rgb(hsv);
	}
	rgb=mix(rgb,vec3(1.0),clamp(flash_amount*0.85,0.0,1.0));
	COLOR=vec4(rgb,px.a*draw_mod.a);
}
"""
	# Compile a separate lab variant per process. D keeps its original shader.
	# Preserve the original coverage sample (including death fade). Only the
	# 1024-wide body atlas gets a second RGB lookup, never the 480-wide prop.
	if OS.get_cmdline_user_args().has("--r01-clarity"):
		source=source.replace("vec3 rgb=px.rgb*draw_mod.rgb;", """
	if (textureSize(TEXTURE,0).x == 1024) {
		vec3 detail=texture(TEXTURE,UV,-0.55).rgb;
		float y=dot(detail,vec3(0.2126,0.7152,0.0722));
		float lift=0.17*smoothstep(0.055,0.38,y)*(1.0-smoothstep(0.46,0.96,y));
		px.rgb=min(detail+lift,vec3(1.0));
	}
	vec3 rgb=px.rgb*draw_mod.rgb;""")
	_shader.code=source
	return true

func bind(view: EnemyView) -> bool:
	if not load_candidate():
		return false
	if view==null or view.profile_id!=&"grunt" or not view.rig().visible:
		return failure("stock Grunt only")
	host=view
	rig=view.rig()
	for key: String in DEPTH:
		var row: Dictionary=_data[key]
		var anchor := rig.get_node_or_null(row.anchor) as Node2D
		if anchor==null:
			return failure("missing stock socket "+key)
		_rows.append({"key":key,"anchor":anchor,"local":row.local,"region":row.region,"art_offset":row.art_offset,"tint":row.tint})
	if _rows.size()!=17:
		return failure("incomplete mounting")
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mat:=ShaderMaterial.new()
	mat.shader=_shader
	material=mat
	name="R01ModularLabBody"
	view.add_child(self)
	var overlay:=view.get("_overlay") as Node2D
	view.move_child(self,overlay.get_index())
	# Hide only the stock rig root's rendering. All EnemyPart state, stored
	# geometry and local visibility stay intact; shadow and event overlay are
	# untouched siblings, and silhouette/HP anchors remain stock values.
	rig.hide()
	sync_pose()
	return true

func socket_xf(row: Dictionary) -> Transform2D:
	return rig.transform*rig.rig_transform(row.anchor)

func draw_xf(row: Dictionary) -> Transform2D:
	var t:=socket_xf(row)
	if row.key=="prop":
		t*=Transform2D(deg_to_rad(PROP_ANGLE),Vector2.ZERO)
	return t

func sync_pose() -> void:
	_photo_flash=rig.flash
	_photo_tone=rig.tone
	_photo_hue=rig.hue
	var mat:=material as ShaderMaterial
	mat.set_shader_parameter("flash_amount",_photo_flash)
	mat.set_shader_parameter("tone",_photo_tone)
	mat.set_shader_parameter("hue_shift",_photo_hue)
	queue_redraw()

func _draw() -> void:
	_draw_count=0
	for row: Dictionary in _rows:
		draw_set_transform_matrix(draw_xf(row))
		var tex: Texture2D=PROP if row.key=="prop" else _sheet
		var shade: float=row.tint
		draw_texture_rect_region(tex,row.local,row.region,Color(shade,shade,shade,1.0),false,true)
		_draw_count+=1
	draw_set_transform_matrix(Transform2D.IDENTITY)

## Exact stock anchor checks plus conservative opaque-hull overlap against the
## nominal stock health bar. A hull is a superset, so an intersection reports
## "possible overlap", not a false pixel-accurate failure or silent adjustment.
func inspect_pose() -> Dictionary:
	var max_error:=0.0
	var overlap:=PackedStringArray()
	var hp:=host.hp_bar_local_anchor()
	var half:=host.bar_width()*0.5
	var bar:=PackedVector2Array([hp+Vector2(-half,-EnemyLayer.BAR_HEIGHT),hp+Vector2(half,-EnemyLayer.BAR_HEIGHT),hp+Vector2(half,0.0),hp+Vector2(-half,0.0)])
	var mounts: Array=[]
	for row: Dictionary in _rows:
		var expected: Vector2=(row.anchor as Node2D).global_position
		var t:=draw_xf(row)
		var actual:=to_global(t.origin)
		max_error=maxf(max_error,expected.distance_to(actual))
		if not host.is_dying():
			var hull: PackedVector2Array=(t*Transform2D(0.0,row.art_offset))*PackedVector2Array(_hulls[row.key])
			# Mirrored transforms can reverse winding; Geometry2D handles both.
			if not Geometry2D.intersect_polygons(hull,bar).is_empty():
				overlap.append(row.key)
		mounts.append([row.key,[t.x.x,t.x.y,t.y.x,t.y.y,t.origin.x,t.origin.y],row.tint,[row.art_offset.x,row.art_offset.y]])
	return {"parts":_rows.size(),"anchor_error":max_error,"hp_hull_possible":overlap,
		"stock_hidden":not rig.visible,"draw_count_last_frame":_draw_count,"mounts":mounts,
		"tone":_photo_tone,"hue":_photo_hue,"flash":_photo_flash,"alpha":host.modulate.a,
		"stock_silhouette":str(rig.silhouette())}
