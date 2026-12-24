class_name AudioCatalog
extends RefCounted
## The one cue-to-file table. Every file is third-party CC0 audio processed by the build scripts
## in assets/audio/ (provenance: assets/audio/ASSET.md). A missing or unimported file falls back
## to the AudioSynth sound named in "synth", so audio never fails the game.

const MUSIC_DIR: String = "res://assets/audio/music/"

## loop: false marks a stinger, which plays once over the ducked loop.
const MUSIC: Dictionary = {
	&"menu": {"file": "menu.ogg", "loop": true, "synth": &"ambient_menu"},
	&"area_01": {"file": "area_01.ogg", "loop": true, "synth": &"ambient_combat"},
	&"area_02": {"file": "area_02.ogg", "loop": true, "synth": &"ambient_combat"},
	&"area_03": {"file": "area_03.ogg", "loop": true, "synth": &"ambient_combat"},
	&"boss": {"file": "boss.ogg", "loop": true, "synth": &"ambient_combat"},
	&"victory": {"file": "victory.ogg", "loop": false, "synth": &"level_up"},
	&"defeat": {"file": "defeat.ogg", "loop": false, "synth": &"player_down"},
}


static func music_path(track: StringName) -> String:
	return MUSIC_DIR + String(MUSIC[track]["file"]) if MUSIC.has(track) else ""


## The imported track, or the synthesised fallback; null for an unknown name.
static func music_stream(track: StringName) -> AudioStream:
	if not MUSIC.has(track):
		return null
	return load_or_synth(music_path(track), MUSIC[track]["synth"], bool(MUSIC[track]["loop"]))


static func load_or_synth(path: String, synth: StringName, loop: bool = false) -> AudioStream:
	if ResourceLoader.exists(path):
		var stream := load(path) as AudioStream
		if stream != null:
			if stream is AudioStreamOggVorbis:
				(stream as AudioStreamOggVorbis).loop = loop
			return stream
	return AudioSynth.stream(synth)
