extends SceneTree
## Independent native Linux acceptance capture: no mock card, no screenshot compositing.
## World UI and save use ordinary entry. The second valid v5 fixture simulates a prior clear;
## it is not evidence of an organic boss victory. Refuses existing saves.
const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const BEFORE := "Bootprints turn back at the Warden’s arch."
const AFTER := "One trail crosses the old prints and keeps going."
var out := ""
var faults: Array[String] = []
var geometry: Array[Dictionary] = []

func _initialize() -> void: call_deferred("_run")

func frames(count: int = 6) -> void:
	for i in count: await process_frame

func fail(message: String) -> void:
	faults.append(message)
	printerr("FIELD_CAPTURE_FAIL ", message)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var home := OS.get_environment("XDG_DATA_HOME").simplify_path().trim_suffix("/")
	var user_dir := ProjectSettings.globalize_path("user://").simplify_path()
	var dir := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
	if args.size() != 1 or not String(args[0]).is_absolute_path() or not home.is_absolute_path() or not home.get_file().begins_with("ashen-scratchpad-") or not user_dir.begins_with(home + "/") or DirAccess.dir_exists_absolute(dir) or DisplayServer.get_name() == "headless":
		printerr("Require native window, one absolute output path, fresh dedicated XDG_DATA_HOME named ashen-scratchpad-*, no previous test game profile.")
		quit(2)
		return
	out = args[0]
	if DirAccess.make_dir_recursive_absolute(out) != OK:
		quit(2)
		return
	var first: Control = MAIN.instantiate()
	root.add_child(first)
	await frames(12)
	await capture(first, "before", BEFORE)
	if not faults.is_empty():
		quit(1)
		return
	var store: ProfileSaveStore = first._game.profile_store
	var id := String(first._game._v101.selected_id())
	first.free()
	await frames()
	var diag := ValidationResult.new()
	var proof := store.capture_verified_v101_primary(diag)
	if proof == null or not diag.is_valid():
		fail("missing validated cold primary: " + diag.summary())
		quit(1)
		return
	var saved := proof.data()
	var row: Dictionary = saved.characters[id]
	# Mirrors the repo's canonical Warden-cleared shape (loop_rig._area_01_cleared).
	row.world_progress.areas["area_01"] = {"next_wave":30,"cleared":true,"boss_clears":1}
	row.world_progress.area_unlocks = ["area_01", "area_02"]
	row.world_progress.foundation_complete = true
	var written := store.save_snapshot(SaveSnapshot.create(saved), proof)
	if not written.succeeded():
		fail("synthetic prior clear refused by production validator: " + written.diagnostics.summary())
		quit(1)
		return
	var second: Control = MAIN.instantiate()
	root.add_child(second)
	await frames(12)
	await capture(second, "after", AFTER)
	second.free()
	var dim := DisplayServer.window_get_size()
	var log_file := FileAccess.open(out.path_join("field-sign-%dx%d.json" % [dim.x,dim.y]), FileAccess.WRITE)
	if log_file == null: fail("cannot write geometry")
	else: log_file.store_string(JSON.stringify(geometry,"\t") + "\n")
	print("FIELD_CAPTURE before=fresh-profile after=synthetic-validated-cold-profile frames=", geometry.size(), " failures=", faults.size())
	quit(0 if faults.is_empty() and geometry.size() == 2 else 1)

func capture(main: Control, phase: String, text: String) -> void:
	if not main._profile_ready or main._startup_load_failed or String(main._last_model.get("app_state","")) != "MENU":
		fail("normal product did not enter ready menu")
		return
	var board := main.find_child("Area_area_01",true,false) as Button
	var label: Label = board.find_child("AreaFieldSign",true,false) as Label if board else null
	var title: Label = board.find_child("AreaTitle",true,false) as Label if board else null
	var scroll := main.find_child("WorldScroll",true,false) as ScrollContainer
	if board == null or label == null or title == null or label.text != text or not label.is_visible_in_tree() or label.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		fail("missing or incorrect " + phase + " field sign: " + (label.text if label != null else "<missing>"))
		return
	var lr := label.get_global_rect()
	var scene_rect := root.get_visible_rect()
	if not board.get_global_rect().grow(1).encloses(lr) or not scene_rect.grow(1).encloses(lr) or (scroll != null and not scroll.get_global_rect().grow(1).encloses(lr)) or title.get_global_rect().intersects(lr):
		fail("field-sign geometry clipped or overlaps title: " + str(lr))
		return
	var dim := DisplayServer.window_get_size()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != dim or dim not in [Vector2i(1280,720),Vector2i(1920,1080)]:
		fail("missing or wrong-sized native pixels (window=%s, image=%s)" % [dim,image.get_size() if image else Vector2i.ZERO])
		return
	var filename := "ashen-%s-%dx%d.png" % [phase,dim.x,dim.y]
	var path := out.path_join(filename)
	if image.save_png(path) != OK:
		fail("PNG write failed")
		return
	geometry.append({"phase":phase,"window":[dim.x,dim.y],"logical_canvas":str(scene_rect),"world_card":str(board.get_global_rect()),"sign":str(lr),"title":str(title.get_global_rect()),"text":label.text,"png":filename,"sha256":FileAccess.get_sha256(path),"driver":DisplayServer.get_name()})
	print("FIELD_FRAME ", geometry.back())
