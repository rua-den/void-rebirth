extends SceneTree
# Register rigid cutouts from the generated sheet. No synthesized or blended frames.
const DIR = "res://docs/visual/reviews/grunt-walk-coherent/inputs/"
var raw: Image
var out: Image
func stamp(points: Array, pin: Vector2, dest: Vector2, degrees: float):
	var poly := PackedVector2Array()
	for i in range(0,points.size(),2):
		poly.append(Vector2(points[i],points[i+1]))
	for y in range(106,219):
		for x in range(65,191):
			var q := ((Vector2(x,y)-dest).rotated(-deg_to_rad(degrees))*4.35+pin).round()
			if Geometry2D.is_point_in_polygon(q,poly):
				var c := raw.get_pixelv(Vector2i(q))
				if c.a>=0.5:
					out.set_pixel(x,y,c)

# Each row gives ankle x, ankle y, shin tilt and boot tilt. N leads F by half a cycle.
const LEG = [[6,-7,-18,-9],[2,-7,-8,0],[-2,-7,6,0],[-5,-7,19,0],[-9,-9,32,12],[-12,-14,43,26],[-5,-16,35,12],[4,-13,5,-8]]
func leg(n: bool, i: int):
	var p=LEG[i]
	var ankle=Vector2(131+p[0],201+p[1])
	var y=0 if n else 443
	var shin=[690,314+y,701,294+y,718,278+y,735,281+y,745,300+y,746,344+y,734,358+y,697,358+y]
	var boot=[692,347+y,742,337+y,789,342+y,789,383+y,678,383+y,679,351+y]
	var knee=ankle+Vector2(0,-11).rotated(deg_to_rad(p[2]))
	var hip=Vector2(130,175+[0,2,0,-2][i%4])
	stamp(shin,Vector2(716,319+y),(hip+knee)*0.5,rad_to_deg((knee-hip).angle())-90)
	stamp(shin,Vector2(716,345+y),ankle,p[2])
	stamp(boot,Vector2(716,345+y),ankle,p[3])

func _initialize():
	raw=Image.load_from_file(DIR+"raw.png")
	var strip=Image.create(440,206,false,Image.FORMAT_RGBA8)
	strip.fill(Color("#253043"))
	for i in 8:
		out=Image.create(256,256,false,Image.FORMAT_RGBA8)
		leg(false,(i+4)%8)
		leg(true,i)
		var bob=[0,2,0,-2][i%4]
		stamp([488,25,850,25,850,277,752,277,740,286,730,278,714,281,698,301,686,323,661,341,644,344,626,316,606,307,590,312,559,318,538,344,488,344],Vector2(662,261),Vector2(122,174+bob),0)
		var low=-1
		for y in 256:
			for x in 256:
				if out.get_pixel(x,y).a>=0.5: low=y
		print(i," bottom ",low)
		out.save_png(DIR+"walk_%d.png"%i)
		strip.blend_rect(out,Rect2i(74,106,110,103),Vector2i(i%4*110,i/4*103))
	strip.resize(1320,618,Image.INTERPOLATE_NEAREST)
	strip.save_png(DIR+"../evidence/keys.png")
	quit()
