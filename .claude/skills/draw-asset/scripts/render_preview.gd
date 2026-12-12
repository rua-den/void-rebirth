extends SceneTree
## Rasterize SVG assets to PNG previews without a window (ThorVG runs on CPU, so --headless works).
## godot --headless --path <project> -s <this file> -- <out_dir> <scale> <in.svg> [<in.svg> ...]
## Writes <out_dir>/<name>@<scale>x.png per input plus <out_dir>/contact_sheet.png on a dark and a light tile.

const DARK := Color(0.035, 0.045, 0.065, 1.0)
const LIGHT := Color(0.78, 0.80, 0.84, 1.0)
const PAD := 16


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 3:
		push_error("usage: -- <out_dir> <scale> <in.svg>...")
		quit(2)
		return
	var out_dir: String = args[0]
	var scale: float = args[1].to_float()
	if not (scale > 0.0):
		push_error("scale must be positive")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	var images: Array[Image] = []
	for i in range(2, args.size()):
		var path: String = args[i]
		var text: String = FileAccess.get_file_as_string(path)
		if text.is_empty():
			push_error("cannot read %s" % path)
			quit(1)
			return
		var image := Image.new()
		var err: Error = image.load_svg_from_string(text, scale)
		if err != OK:
			push_error("invalid SVG %s (%s)" % [path, error_string(err)])
			quit(1)
			return
		var name: String = path.get_file().get_basename()
		image.save_png("%s/%s@%sx.png" % [out_dir, name, str(scale)])
		print("PREVIEW %s %dx%d" % [name, image.get_width(), image.get_height()])
		images.append(image)
	_contact_sheet(images).save_png(out_dir.path_join("contact_sheet.png"))
	print("PREVIEW_DONE %d" % images.size())
	quit(0)


func _contact_sheet(images: Array[Image]) -> Image:
	var width: int = PAD
	var height: int = 0
	for image in images:
		width += image.get_width() + PAD
		height = maxi(height, image.get_height())
	var row: int = height + PAD * 2
	var sheet := Image.create_empty(width, row * 2, false, Image.FORMAT_RGBA8)
	sheet.fill_rect(Rect2i(0, 0, width, row), DARK)
	sheet.fill_rect(Rect2i(0, row, width, row), LIGHT)
	var x: int = PAD
	for image in images:
		image.convert(Image.FORMAT_RGBA8)
		var rect := Rect2i(Vector2i.ZERO, image.get_size())
		sheet.blend_rect(image, rect, Vector2i(x, PAD + height - image.get_height()))
		sheet.blend_rect(image, rect, Vector2i(x, row + PAD + height - image.get_height()))
		x += image.get_width() + PAD
	return sheet
