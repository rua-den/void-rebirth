class_name AudioPrefs
extends RefCounted
## Player settings (sound and reduced effects) in their own small ConfigFile, never in the profile
## or save files.
## A missing, damaged or out-of-range file silently gives the default for what it cannot supply.
## The text is checked line by line instead of handed to ConfigFile.load, which reports a parse
## error to the engine log and can build any Variant a file names.

const DEFAULT_PATH: String = "user://audio_settings.cfg"
const SECTION: String = "audio"
const DISPLAY_SECTION: String = "display"
const MAX_BYTES: int = 4096
const DEFAULT_MASTER: float = 1.0
const DEFAULT_MUSIC: float = 0.6
const DEFAULT_SFX: float = 1.0

var path: String = DEFAULT_PATH
var master: float = DEFAULT_MASTER
var music: float = DEFAULT_MUSIC
var sfx: float = DEFAULT_SFX
var muted: bool = false
var reduced_effects: bool = false
# Older builds wrote enemy_clarity=false even for unrelated audio edits.
# Start everyone on the new art once, then persist any opt-out under the new key.
const CLARITY_KEY := "enemy_clarity_v2"
const DISPLAY_FLAGS := ["enemy_motion", "enemy_clarity", "floor_items", "show_fps", "kill_streak", "stop_on_full_pack"]
var enemy_motion := false
var enemy_clarity := true
var floor_items := true
var show_fps := false
var kill_streak := true
var stop_on_full_pack := false
var auto_pickup := true
var loot_grade := 0
var loot_tier := 0
var loot_slot := 0
var language := 0
const CHOICE_MAX := {"loot_grade": 2, "loot_tier": 2, "loot_slot": 8, "language": 1}


func pickup_rules() -> Dictionary:
	return {"enabled": auto_pickup, "grade": loot_grade, "tier": loot_tier + 1,
		"slot": &"" if loot_slot == 0 else V101ItemTemplate.SLOT_ORDER[loot_slot - 1]}


static func load_from(p_path: String = DEFAULT_PATH) -> AudioPrefs:
	var prefs := AudioPrefs.new()
	prefs.path = p_path
	var file := FileAccess.open(p_path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return prefs
	# Bytes outside ASCII would make the text decoder complain; the file is plain ASCII.
	var bytes := file.get_buffer(file.get_length())
	for byte: int in bytes:
		if byte == 0 or byte > 127:
			return prefs
	var section := ""
	for line: String in bytes.get_string_from_ascii().split("\n"):
		var text := line.strip_edges()
		if text.begins_with("["):
			section = text.trim_prefix("[").trim_suffix("]")
			continue
		if text.count("=") != 1:
			continue
		var key := text.get_slice("=", 0).strip_edges()
		var value := text.get_slice("=", 1).strip_edges()
		var flag: bool = value == "true" or value == "false"
		if section == DISPLAY_SECTION and key == "reduced_effects" and flag:
			prefs.reduced_effects = value == "true"
		elif section == DISPLAY_SECTION and key == CLARITY_KEY and flag:
			prefs.enemy_clarity = value == "true"
		elif section == DISPLAY_SECTION and key in DISPLAY_FLAGS and key != "enemy_clarity" and flag:
			prefs.set(key, value == "true")
		elif section == DISPLAY_SECTION and key == "auto_pickup" and flag:
			prefs.auto_pickup = value == "true"
		elif section == DISPLAY_SECTION and CHOICE_MAX.has(key) and value.is_valid_int():
			if int(value) >= 0 and int(value) <= int(CHOICE_MAX[key]):
				prefs.set(key, int(value))
		elif section == SECTION and key == "muted" and flag:
			prefs.muted = value == "true"
		elif section == SECTION and key in ["master", "music", "sfx"] and value.is_valid_float():
			var number := value.to_float()
			if is_finite(number) and number >= 0.0 and number <= 1.0:
				prefs.set(key, number)
	return prefs


func save() -> Error:
	var config := ConfigFile.new()
	config.set_value(SECTION, "master", master)
	config.set_value(SECTION, "music", music)
	config.set_value(SECTION, "sfx", sfx)
	config.set_value(SECTION, "muted", muted)
	config.set_value(DISPLAY_SECTION, "reduced_effects", reduced_effects)
	for key: String in DISPLAY_FLAGS:
		config.set_value(DISPLAY_SECTION, CLARITY_KEY if key == "enemy_clarity" else key, get(key))
	config.set_value(DISPLAY_SECTION, "auto_pickup", auto_pickup)
	for key: String in CHOICE_MAX:
		config.set_value(DISPLAY_SECTION, key, get(key))
	return config.save(path)


func apply_to(director: AudioDirector) -> void:
	director.set_master_volume(master)
	director.set_music_volume(music)
	director.set_sfx_volume(sfx)
	director.set_muted(muted)
