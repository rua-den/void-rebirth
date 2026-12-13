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
	DirAccess.make_dir_recursive_absolute(out_dir)
	for sound: StringName in AudioSynth.NAMES:
		var samples: PackedFloat32Array = AudioSynth.render(sound)
		var report: Dictionary = AudioSynth.analyze(samples, AudioSynth.rate_of(sound), AudioSynth.is_loop(sound))
		report["name"] = String(sound)
		var err: int = AudioSynth.make_stream(sound).save_to_wav(out_dir.path_join(String(sound) + ".wav"))
		report["save_error"] = err
		print("AUDIO_REPORT ", JSON.stringify(report))
	quit(0)
