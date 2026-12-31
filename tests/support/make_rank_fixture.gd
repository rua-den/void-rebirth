extends SceneTree
## V101-D102 owner playtest: writes one throwaway rank fixture into the rewarded save directory.
##   godot --headless --path . -s tests/support/make_rank_fixture.gd -- lv80_ready
## Kinds: lv79, lv80_ready, lv149, lv150_ready. Mockup data only. It refuses to run over an
## existing save: move your own profile folder aside first.

const Fixture := preload("res://tests/support/v101_rank_fixture.gd")


func _initialize() -> void:
	quit(_run(OS.get_cmdline_user_args()))


func _run(args: PackedStringArray) -> int:
	var directory := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
	var shown := ProjectSettings.globalize_path(directory)
	if args.size() != 1 or not Fixture.KINDS.has(StringName(args[0])):
		printerr("Pass one kind after --: ", ", ".join(Fixture.KINDS))
		return 2
	if DirAccess.dir_exists_absolute(directory) and not DirAccess.get_files_at(directory).is_empty():
		printerr("A save already exists and is left untouched: ", shown)
		return 1
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(diag)
	if runtime == null:
		printerr(diag.summary())
		return 1
	var game := MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	game.host_loop()
	var loaded := game.initialize()
	var written := loaded.has_profile() and Fixture.write(game, StringName(args[0]), diag)
	game.session.dispose()
	if not written:
		printerr(loaded.diagnostics.summary(), diag.summary())
		return 1
	print("Wrote mockup fixture ", args[0], " to ", shown)
	return 0
