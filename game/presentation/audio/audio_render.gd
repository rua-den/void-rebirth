extends SceneTree
## Offline tool: renders every AudioSynth sound to WAV and prints one JSON analysis line each.
## Usage: godot --headless --path . -s res://game/presentation/audio/audio_render.gd -- --out=<dir>

func _init() -> void:
	var out_dir: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	if out_dir.is_empty():
		push_error("audio_render: --out=<dir> is required")
		quit(2)
		return
	var directory_error := DirAccess.make_dir_recursive_absolute(out_dir)
	if directory_error != OK:
		push_error("audio_render: cannot create output directory %s (%s)" % [out_dir, error_string(directory_error)])
		quit(1)
		return
	if not DirAccess.dir_exists_absolute(out_dir):
		push_error("audio_render: output path is not a directory: %s" % out_dir)
		quit(1)
		return
	var failed := false
	for sound: StringName in AudioSynth.NAMES:
		var samples: PackedFloat32Array = AudioSynth.render(sound)
		var report: Dictionary = AudioSynth.analyze(samples, AudioSynth.rate_of(sound), AudioSynth.is_loop(sound))
		report["name"] = String(sound)
		var path := out_dir.path_join(String(sound) + ".wav")
		var source := AudioSynth.make_stream(sound)
		var write_error := source.save_to_wav(path)
		if write_error == OK:
			var saved := AudioStreamWAV.load_from_file(path)
			if (saved == null or saved.format != source.format or saved.mix_rate != source.mix_rate
					or saved.stereo != source.stereo or saved.data != source.data):
				write_error = ERR_FILE_CORRUPT
		report["save_error"] = write_error
		failed = failed or write_error != OK
		print("AUDIO_REPORT ", JSON.stringify(report))
	quit(1 if failed else 0)
