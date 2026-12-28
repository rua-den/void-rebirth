class_name AudioCatalog
extends RefCounted
## The one cue-to-file table. Every file is third-party CC0 audio processed by the build scripts
## in assets/audio/ (provenance: assets/audio/ASSET.md). A missing or unimported file falls back
## to the AudioSynth sound named in "synth", so audio never fails the game.

const MUSIC_DIR: String = "res://assets/audio/music/"
const SFX_DIR: String = "res://assets/audio/sfx/"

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


## variants: files sfx/<cue>_1.wav .. _N.wav, used in turn. db = base gain before speed trim;
## prio: higher survives stealing; gap: minimum seconds between starts at 2x (doubled at 4x; always
## applied when `always` is true, used for chimes).
const SFX: Dictionary = {
	&"arcane_barrage": {"variants": 1, "synth": &"mage_bolt", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"fireball": {"variants": 1, "synth": &"mage_bolt", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"glyph": {"variants": 1, "synth": &"mage_bolt", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"arcane_nova": {"variants": 1, "synth": &"mage_bolt", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"frost_nova": {"variants": 1, "synth": &"mage_bolt", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"tome_storm": {"variants": 1, "synth": &"mage_bolt", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"volley": {"variants": 1, "synth": &"sword_slash", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"scatter_bolts": {"variants": 1, "synth": &"sword_slash", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"piercing_shot": {"variants": 1, "synth": &"sword_slash", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"heavy_bolt": {"variants": 1, "synth": &"sword_slash", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"trap": {"variants": 1, "synth": &"sword_slash", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"arrow_rain": {"variants": 1, "synth": &"sword_slash", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"shadowstep": {"variants": 1, "synth": &"sword_slash", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"death_mark": {"variants": 1, "synth": &"sword_slash", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"blade_dance": {"variants": 1, "synth": &"sword_slash", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"crescent": {"variants": 1, "synth": &"sword_slash", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"knife_fan": {"variants": 1, "synth": &"sword_slash", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"death_lotus": {"variants": 1, "synth": &"sword_slash", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"crit": {"variants": 1, "synth": &"sword_slash", "db": -5.0, "prio": 4, "gap": 0.1, "always": true},
	&"streak": {"variants": 1, "synth": &"loot_chime", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"sword_slash": {"variants": 3, "synth": &"sword_slash", "db": -6.0, "prio": 2, "gap": 0.04, "always": false},
	&"punch": {"variants": 3, "synth": &"hit_soft", "db": -7.0, "prio": 2, "gap": 0.04, "always": false},
	&"dagger_stab": {"variants": 3, "synth": &"sword_slash", "db": -7.0, "prio": 2, "gap": 0.04, "always": false},
	&"slingshot": {"variants": 3, "synth": &"hit_soft", "db": -7.0, "prio": 2, "gap": 0.04, "always": false},
	&"mage_bolt": {"variants": 3, "synth": &"mage_bolt", "db": -7.0, "prio": 2, "gap": 0.05, "always": false},
	&"claw": {"variants": 3, "synth": &"claw", "db": -9.0, "prio": 2, "gap": 0.05, "always": false},
	&"hit_soft": {"variants": 3, "synth": &"hit_soft", "db": -11.0, "prio": 1, "gap": 0.05, "always": false},
	&"heavy_hit": {"variants": 2, "synth": &"hit_soft", "db": -5.0, "prio": 3, "gap": 0.1, "always": false},
	&"enemy_death": {"variants": 4, "synth": &"enemy_death", "db": -8.0, "prio": 3, "gap": 0.08, "always": false},
	&"boss_death": {"variants": 1, "synth": &"boss_death", "db": -1.0, "prio": 5, "gap": 0.0, "always": false},
	&"player_hurt": {"variants": 3, "synth": &"player_hurt", "db": -6.0, "prio": 4, "gap": 0.1, "always": false},
	&"player_down": {"variants": 1, "synth": &"player_down", "db": -3.0, "prio": 5, "gap": 0.0, "always": false},
	&"exp_chime": {"variants": 3, "synth": &"exp_chime", "db": -15.0, "prio": 1, "gap": 0.08, "always": true},
	&"loot_chime": {"variants": 2, "synth": &"loot_chime", "db": -9.0, "prio": 3, "gap": 0.15, "always": true},
	&"loot_rare": {"variants": 1, "synth": &"loot_chime", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"level_up": {"variants": 1, "synth": &"level_up", "db": -3.0, "prio": 5, "gap": 0.0, "always": false},
	&"boss_enrage": {"variants": 2, "synth": &"boss_enrage", "db": -1.0, "prio": 5, "gap": 0.0, "always": false},
	&"ui_click": {"variants": 1, "synth": &"ui_click", "db": -9.0, "prio": 4, "gap": 0.0, "always": false},
	&"ui_focus": {"variants": 1, "synth": &"ui_focus", "db": -17.0, "prio": 4, "gap": 0.0, "always": false},
	&"ui_confirm": {"variants": 1, "synth": &"ui_confirm", "db": -8.0, "prio": 4, "gap": 0.0, "always": false},
	&"war_cry": {"variants": 1, "synth": &"boss_enrage", "db": -3.0, "prio": 4, "gap": 0.0, "always": false},
	&"whirl": {"variants": 1, "synth": &"sword_slash", "db": -4.0, "prio": 4, "gap": 0.0, "always": false},
	&"ground_slam": {"variants": 1, "synth": &"boss_death", "db": -3.0, "prio": 4, "gap": 0.0, "always": false},
	&"seismic_ring": {"variants": 1, "synth": &"boss_death", "db": -3.0, "prio": 4, "gap": 0.0, "always": false},
	&"rising_dragon": {"variants": 1, "synth": &"level_up", "db": -4.0, "prio": 4, "gap": 0.0, "always": false},
	&"hundred_fists": {"variants": 1, "synth": &"claw", "db": -5.0, "prio": 4, "gap": 0.0, "always": false},
	&"rend": {"variants": 1, "synth": &"claw", "db": -4.0, "prio": 4, "gap": 0.0, "always": false},
	&"buff": {"variants": 1, "synth": &"level_up", "db": -4.0, "prio": 4, "gap": 0.0, "always": false},
}

## Class-skill action id -> cast cue.
const SKILL_CUES: Dictionary = {
	&"wizard_arcane_barrage": &"arcane_barrage",
	&"wizard_fireball": &"fireball",
	&"wizard_glyph_of_binding": &"glyph",
	&"wizard_arcane_nova": &"arcane_nova",
	&"wizard_frost_nova": &"frost_nova",
	&"wizard_tome_storm": &"tome_storm",
	&"archer_volley": &"volley",
	&"archer_scatter_bolts": &"scatter_bolts",
	&"archer_piercing_shot": &"piercing_shot",
	&"archer_heavy_bolt": &"heavy_bolt",
	&"archer_trap": &"trap",
	&"archer_rain_of_arrows": &"arrow_rain",
	&"assassin_shadowstep": &"shadowstep",
	&"assassin_mark_for_death": &"death_mark",
	&"assassin_blade_dance": &"blade_dance",
	&"assassin_crescent_flurry": &"crescent",
	&"assassin_fan_of_knives": &"knife_fan",
	&"assassin_death_lotus": &"death_lotus",
	&"warrior_war_cry": &"war_cry",
	&"warrior_rampage": &"buff",
	&"brawler_feral_frenzy": &"buff",
	&"warrior_whirl": &"whirl",
	&"warrior_rending_slash": &"rend",
	&"warrior_earthsplitter": &"ground_slam",
	&"warrior_seismic_ring": &"seismic_ring",
	&"brawler_iron_rush": &"punch",
	&"brawler_meteor_fist": &"ground_slam",
	&"brawler_rising_dragon": &"rising_dragon",
	&"brawler_hundred_fists": &"hundred_fists",
	&"brawler_rend": &"rend",
}
## Skills whose impacts on a target use the heavy hit.
const HEAVY_ACTIONS: Array[StringName] = [&"warrior_rending_slash", &"warrior_earthsplitter", &"warrior_seismic_ring",
	&"wizard_fireball", &"wizard_arcane_nova", &"archer_piercing_shot", &"archer_heavy_bolt"]
## Player hit cue by the weapon family that committed the attack.
const FAMILY_CUES: Dictionary = {&"saber": &"sword_slash", &"hammer": &"punch", &"claws": &"dagger_stab",
	&"dual_blades": &"dagger_stab",
	&"curved_sword": &"sword_slash",
	&"knuckle_dusters": &"punch", &"crossbow": &"slingshot", &"bow": &"slingshot",
	&"sword": &"sword_slash", &"wand": &"mage_bolt", &"spellbook": &"mage_bolt", &"rod": &"mage_bolt", &"gloves": &"punch",
	&"dagger": &"dagger_stab", &"slingshot": &"slingshot"}
## Areas past the third reuse the three combat tracks.
const AREA_MUSIC: Dictionary = {&"area_01": &"area_01", &"area_02": &"area_02", &"area_03": &"area_03",
	&"area_04": &"area_01", &"area_05": &"area_02", &"area_06": &"area_03", &"area_07": &"area_01",
	&"area_08": &"area_02"}


static func sfx_path(cue: StringName, variant: int) -> String:
	return SFX_DIR + "%s_%d.wav" % [cue, variant + 1]


static func sfx_stream(cue: StringName, variant: int) -> AudioStream:
	if not SFX.has(cue):
		return null
	return load_or_synth(sfx_path(cue, variant), SFX[cue]["synth"])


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
