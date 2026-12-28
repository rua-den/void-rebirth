extends RefCounted
## Looks of class skills and weapon actives, keyed by the published `action_def_id`.
## These rows affect presentation only. A class skill without a row gets FALLBACK,
## tinted by its weapon family.
##
## A look: `tint` for its hits and cast sigil, `parts`, and optionally `aura`, parts that burn for
## as long as the self-cast's Haste lasts. A part:
##   k     what to draw: a shader in shaders/ (ring, spin, sweep, crack, flame, beam, flare, claw)
##         or a drawn shape from SkillFxShapes.NAMES
##   on    cast | impact (first planned strike at the hero) | area (first strike at the area) |
##         planned (each published impact tick) | strike (each landed strike, once) |
##         victim (each body hit) | last (final strike) | launch (windup to area centre) |
##         path (a projectile release or direct hit) | zone (published duration/pulse) | aura
##   d, life   delay and life in ticks; life 0 lasts to the end of the action
##   size  pixels, or `fit`: a multiple of the published reach (the diameter for round areas)
##   off, up   forward offset in pixels, lift as a share of the body height
##   back  drawn on the floor, behind every body and under every enemy warning
##   turn  rotated to the aim; `flip` alternates the direction from strike to strike
##   stay  keeps the ground it was cast on instead of following the hero
##   p     shader parameters, see each shader; for shapes, see SkillFxShapes
##   core, edge, gain, solid   colours, light strength, how much it covers what lies behind
##   kick  (on the look) camera kick in pixels when a strike lands; `kick_last` for the final one
##   lite  also shown at 4x and with reduced effects (others are left out there)

const _WHITE_HOT := Color(1.0, 0.97, 0.88)
const _STEEL := Color(0.86, 0.95, 1.0)
const _STEEL_EDGE := Color(0.36, 0.62, 0.95)
const _CRIMSON := Color(0.95, 0.10, 0.20)
const _ROSE := Color(1.0, 0.72, 0.66)
const _MOLTEN := Color(1.0, 0.36, 0.06)
const _MOLTEN_CORE := Color(1.0, 0.86, 0.45)
const _QUAKE := Color(0.30, 0.80, 0.78)
const _QUAKE_CORE := Color(0.88, 1.0, 0.95)
const _JADE := Color(0.10, 0.82, 0.52)
const _JADE_CORE := Color(0.82, 1.0, 0.78)
const _FIST := Color(1.0, 0.56, 0.12)
const _BEAST := Color(1.0, 0.76, 0.06)
const _BEAST_CORE := Color(1.0, 0.95, 0.62)
const _FERAL := Color(0.92, 0.18, 0.62)
const _FERAL_CORE := Color(1.0, 0.80, 0.92)

const _VIOLET := Color(0.70, 0.38, 1.00)
const _FROST := Color(0.60, 0.88, 1.00)
const _ARROW := Color(0.55, 0.94, 0.56)
const _LOTUS := Color(1.00, 0.46, 0.72)

const LOOKS: Dictionary = {
	&"warrior_war_cry": {"tint": VoidTokens.GOLD_BRIGHT, "parts": [
		{"k": &"ring", "on": &"impact", "life": 34, "size": Vector2(460, 460), "back": true, "lite": true,
			"p": Vector4(0.09, 0.9, 0.14, 0.06), "core": VoidTokens.GOLD_BRIGHT, "edge": VoidTokens.GOLD_DEEP, "gain": 1.0},
		{"k": &"ring", "on": &"impact", "d": 5, "life": 34, "size": Vector2(340, 340), "back": true,
			"p": Vector4(0.07, 1.0, 0.0, 0.05), "core": VoidTokens.GOLD_BRIGHT, "edge": VoidTokens.GOLD_DEEP, "gain": 0.75},
		{"k": &"ring", "on": &"impact", "life": 20, "size": Vector2(230, 200), "up": 0.86,
			"p": Vector4(0.07, 0.5, 0.0, 0.10), "core": _WHITE_HOT, "edge": VoidTokens.GOLD, "gain": 0.7},
		{"k": &"ring", "on": &"impact", "d": 6, "life": 20, "size": Vector2(230, 200), "up": 0.86,
			"p": Vector4(0.06, 0.5, 0.0, 0.10), "core": _WHITE_HOT, "edge": VoidTokens.GOLD, "gain": 0.55},
		{"k": &"embers", "on": &"impact", "life": 44, "size": Vector2(130, 170), "p": Vector4(18, 0, 0, 0),
			"core": _WHITE_HOT, "edge": VoidTokens.LANTERN_AMBER},
	], "aura": [
		{"k": &"flame", "size": Vector2(150, 200), "back": true, "lite": true, "p": Vector4(0.0, 0.8, 1.0, 1.0),
			"core": Color(1.0, 0.90, 0.60), "edge": Color(0.85, 0.50, 0.10), "gain": 0.62},
	]},
	&"warrior_whirl": {"tint": _STEEL, "kick": 2.0, "parts": [
		{"k": &"spin", "on": &"cast", "d": 3, "life": 0, "fit": 1.14, "back": true, "lite": true,
			"p": Vector4(2, 0.92, 1.5, 0), "core": _WHITE_HOT, "edge": _STEEL_EDGE, "gain": 0.95, "solid": 0.15},
		{"k": &"spin", "on": &"cast", "d": 3, "life": 0, "fit": 1.1, "squash": 0.40, "up": 0.34, "lite": true,
			"p": Vector4(2, 0.85, 1.5, 1), "core": _WHITE_HOT, "edge": _STEEL_EDGE, "gain": 0.9, "solid": 0.2},
		{"k": &"spin", "on": &"cast", "d": 5, "life": 0, "fit": 0.86, "squash": 0.36, "up": 0.62,
			"p": Vector4(2, 0.7, 1.5, 1), "core": _WHITE_HOT, "edge": _STEEL_EDGE, "gain": 0.6, "solid": 0.1},
		{"k": &"ring", "on": &"impact", "life": 30, "fit": 1.3, "back": true,
			"p": Vector4(0.07, 0.9, 0.0, 0.55), "core": _STEEL, "edge": _STEEL_EDGE, "gain": 0.6},
	]},
	&"warrior_rending_slash": {"tint": _ROSE, "kick": 4.0, "parts": [
		{"k": &"sweep", "on": &"impact", "d": -3, "life": 24, "fit": 1.5, "turn": true, "up": 0.30, "lite": true,
			"p": Vector4(1.15, 0.42, 0.93, 1), "core": _WHITE_HOT, "edge": _CRIMSON, "gain": 1.1, "solid": 0.35},
		{"k": &"sweep", "on": &"impact", "d": 1, "life": 24, "fit": 1.7, "turn": true, "up": 0.30,
			"p": Vector4(1.0, 0.16, 0.96, 1), "core": _ROSE, "edge": _CRIMSON, "gain": 0.7},
		{"k": &"claw", "on": &"victim", "life": 26, "size": Vector2(120, 120), "up": 0.5, "turn": true, "tilt": -0.9,
			"p": Vector4(1, 0.0, 0.085, 0.10), "core": _WHITE_HOT, "edge": _CRIMSON, "gain": 1.0, "solid": 1.0},
		{"k": &"embers", "on": &"impact", "life": 30, "size": Vector2(110, 60), "off": 46.0, "up": 0.4,
			"p": Vector4(14, 1, 0, 0), "core": _ROSE, "edge": _CRIMSON},
	]},
	&"warrior_earthsplitter": {"tint": _MOLTEN_CORE, "kick": 6.0, "parts": [
		{"k": &"crack", "on": &"impact", "life": 66, "fit": 1.08, "wide": 118.0, "back": true, "stay": true, "lite": true,
			"p": Vector4(0.17, 0.16, 0, 0), "core": _MOLTEN_CORE, "edge": _MOLTEN, "gain": 1.25},
		{"k": &"rocks", "on": &"impact", "life": 52, "fit": 1.0, "stay": true, "lite": true, "p": Vector4(22, 0, 0, 0),
			"core": Color(0.45, 0.48, 0.56), "edge": _MOLTEN},
		{"k": &"beam", "on": &"impact", "life": 20, "size": Vector2(70, 120), "off": 45.0, "stay": true,
			"p": Vector4(0.42, 1.6, 0.2, 0), "core": _MOLTEN_CORE, "edge": _MOLTEN, "gain": 0.7},
		{"k": &"beam", "on": &"impact", "d": 3, "life": 22, "size": Vector2(80, 150), "off": 95.0, "stay": true,
			"p": Vector4(0.42, 1.6, 0.2, 0), "core": _MOLTEN_CORE, "edge": _MOLTEN, "gain": 0.7},
		{"k": &"beam", "on": &"impact", "d": 6, "life": 26, "size": Vector2(100, 190), "off": 145.0, "stay": true, "lite": true,
			"p": Vector4(0.42, 1.6, 0.2, 0), "core": _MOLTEN_CORE, "edge": _MOLTEN, "gain": 0.8},
	]},
	&"warrior_seismic_ring": {"tint": _QUAKE_CORE, "kick": 6.5, "parts": [
		{"k": &"crack", "on": &"impact", "life": 60, "fit": 1.05, "back": true, "stay": true, "lite": true,
			"p": Vector4(0.075, 0.2, 13, 1), "core": _QUAKE_CORE, "edge": _QUAKE, "gain": 0.85},
		{"k": &"ring", "on": &"impact", "d": -5, "life": 32, "fit": 1.22, "back": true, "stay": true, "lite": true,
			"p": Vector4(0.13, 0.5, 0.0, 0.25), "core": _QUAKE_CORE, "edge": _QUAKE, "gain": 1.1, "solid": 0.2},
		{"k": &"ring", "on": &"impact", "d": 4, "life": 34, "fit": 1.45, "back": true, "stay": true,
			"p": Vector4(0.07, 0.8, 0.0, 0.3), "core": _QUAKE_CORE, "edge": _QUAKE, "gain": 0.65},
		{"k": &"rocks", "on": &"impact", "life": 50, "fit": 1.0, "stay": true, "lite": true, "p": Vector4(26, 1, 0, 0),
			"core": Color(0.42, 0.50, 0.56), "edge": _QUAKE},
	]},
	&"warrior_rampage": {"tint": _ROSE, "parts": [
		{"k": &"ring", "on": &"impact", "life": 30, "size": Vector2(280, 280), "back": true, "lite": true,
			"p": Vector4(0.10, 0.9, 0.12, 0.06), "core": _ROSE, "edge": _CRIMSON, "gain": 0.75},
		{"k": &"beam", "on": &"impact", "life": 26, "size": Vector2(150, 260), "back": true,
			"p": Vector4(0.55, 1.4, 0.4, 0), "core": _ROSE, "edge": _CRIMSON, "gain": 0.8},
	], "aura": [
		{"k": &"flame", "size": Vector2(170, 235), "back": true, "lite": true, "p": Vector4(0.0, 1.5, 1.25, 1.0),
			"core": Color(1.0, 0.62, 0.30), "edge": Color(0.85, 0.06, 0.08), "gain": 0.95},
		{"k": &"flame", "size": Vector2(120, 170), "p": Vector4(1.0, 1.9, 1.4, 1.0),
			"core": Color(1.0, 0.55, 0.30), "edge": Color(0.85, 0.06, 0.08), "gain": 0.5},
		{"k": &"embers", "size": Vector2(90, 180), "p": Vector4(10, 2, 0, 0), "core": _ROSE, "edge": _CRIMSON},
	]},
	&"brawler_iron_rush": {"tint": _JADE_CORE, "kick": 2.0, "parts": [
		{"k": &"beam", "on": &"cast", "life": 10, "size": Vector2(110, 28), "turn": true,
			"p": Vector4(0.28, 1.4, 0.6, 0), "core": _JADE_CORE, "edge": _JADE, "lite": true},
		{"k": &"fist", "on": &"strike", "life": 14, "size": Vector2(82, 34), "turn": true,
			"p": Vector4(1, 0, 0, 0), "core": _WHITE_HOT, "edge": _JADE},
	]},
	&"brawler_meteor_fist": {"tint": _FIST, "kick": 5.0, "parts": [
		{"k": &"ring", "on": &"area", "life": 24, "size": Vector2(160, 160), "back": true,
			"p": Vector4(0.1, 0.6, 0.12, 0.08), "core": _WHITE_HOT, "edge": _FIST, "lite": true},
		{"k": &"fist", "on": &"impact", "d": -5, "life": 18, "size": Vector2(136, 70), "tilt": 1.57,
			"p": Vector4(1, 0, 0, 0), "core": _WHITE_HOT, "edge": _FIST, "lite": true},
	]},
	&"brawler_rising_dragon": {"tint": _JADE_CORE, "kick": 3.5, "parts": [
		{"k": &"dragon", "on": &"impact", "d": -2, "life": 46, "size": Vector2(52, 250), "off": 26.0, "lite": true,
			"core": _JADE_CORE, "edge": _JADE},
		{"k": &"beam", "on": &"impact", "life": 34, "size": Vector2(130, 280), "off": 26.0, "back": true,
			"p": Vector4(0.42, 1.1, 0.5, 0), "core": _JADE_CORE, "edge": _JADE, "gain": 0.7},
		{"k": &"ring", "on": &"strike", "life": 26, "size": Vector2(190, 190), "off": 26.0, "back": true, "lite": true,
			"p": Vector4(0.11, 0.6, 0.12, 0.08), "core": _JADE_CORE, "edge": _JADE, "gain": 0.8},
	]},
	&"brawler_hundred_fists": {"tint": VoidTokens.LANTERN_AMBER, "kick_last": 6.0, "parts": [
		{"k": &"fist", "on": &"strike", "life": 11, "size": Vector2(74, 26), "up": 0.52, "turn": true, "lite": true,
			"p": Vector4(2, 0, 0, 0), "core": _WHITE_HOT, "edge": _FIST},
		{"k": &"fist", "on": &"last", "life": 26, "size": Vector2(128, 60), "up": 0.52, "turn": true, "lite": true,
			"p": Vector4(1, 0, 0, 0), "core": _WHITE_HOT, "edge": _FIST},
		{"k": &"ring", "on": &"last", "d": 3, "life": 26, "size": Vector2(260, 260), "off": 40.0, "up": 0.5, "lite": true,
			"p": Vector4(0.10, 0.6, 0.0, 0.08), "core": _WHITE_HOT, "edge": _FIST, "gain": 0.9},
		{"k": &"flare", "on": &"last", "d": 2, "life": 18, "size": Vector2(260, 220), "off": 48.0, "up": 0.5,
			"p": Vector4(17, 0.95, 0.16, 0), "core": _WHITE_HOT, "edge": _FIST, "gain": 0.85},
	]},
	&"brawler_rend": {"tint": _BEAST_CORE, "kick": 2.5, "parts": [
		{"k": &"claw", "on": &"strike", "life": 19, "size": Vector2(150, 140), "off": 40.0, "up": 0.5, "turn": true,
			"tilt": 0.62, "flip": true, "lite": true, "p": Vector4(3, 0.36, 0.10, 0.18),
			"core": _WHITE_HOT, "edge": _BEAST, "gain": 1.15, "solid": 1.0},
		{"k": &"embers", "on": &"strike", "life": 24, "size": Vector2(80, 60), "off": 42.0, "up": 0.5,
			"p": Vector4(8, 1, 0, 0), "core": _BEAST_CORE, "edge": _BEAST},
	]},
	&"brawler_feral_frenzy": {"tint": _FERAL_CORE, "parts": [
		{"k": &"ring", "on": &"impact", "life": 28, "size": Vector2(320, 320), "back": true, "lite": true,
			"p": Vector4(0.12, 0.8, 0.2, 0.06), "core": _FERAL_CORE, "edge": _FERAL, "gain": 0.9},
		{"k": &"claw", "on": &"impact", "life": 30, "size": Vector2(210, 190), "up": 0.55, "tilt": -0.8, "back": true,
			"p": Vector4(3, 0.34, 0.075, 0.14), "core": _FERAL_CORE, "edge": _FERAL, "gain": 1.0},
	], "aura": [
		{"k": &"flame", "size": Vector2(180, 215), "back": true, "lite": true, "p": Vector4(0.0, 2.1, 1.7, 1.0),
			"core": _FERAL_CORE, "edge": _FERAL, "gain": 0.75},
		{"k": &"embers", "size": Vector2(90, 170), "p": Vector4(9, 2, 0, 0), "core": _FERAL_CORE, "edge": _FERAL},
	]},
	&"wizard_arcane_barrage": {"tint": _VIOLET, "parts": [
		{"k": &"bolt", "on": &"path", "up": 0.55, "life": 8, "size": Vector2(43, 6), "lite": true},
		{"k": &"flare", "on": &"victim", "life": 8, "size": Vector2(62, 62), "up": 0.50, "p": Vector4(6, 0.82, 0.18, 0), "gain": 0.5},
	]},
	&"wizard_fireball": {"tint": _MOLTEN, "kick": 4.0, "parts": [
		{"k": &"bolt", "on": &"launch", "up": 0.55, "life": 12, "size": Vector2(68, 13), "lite": true},
		{"k": &"ring", "on": &"area", "life": 26, "fit": 1.16, "back": true, "lite": true, "p": Vector4(0.13, 0.90, 0.13, 0.10), "core": _MOLTEN_CORE},
		{"k": &"embers", "on": &"area", "life": 34, "size": Vector2(102, 75), "p": Vector4(14, 1, 0, 0), "core": _MOLTEN_CORE},
		{"k": &"flame", "on": &"victim", "life": 19, "size": Vector2(52, 92), "p": Vector4(0, 1.8, 0.9, 0), "core": _MOLTEN_CORE},
	]},
	&"wizard_glyph_of_binding": {"tint": _VIOLET, "parts": [
		{"k": &"rune", "on": &"zone", "life": 0, "fit": 1.0, "lite": true, "back": true, "stay": true},
	]},
	&"wizard_arcane_nova": {"tint": _VIOLET, "kick": 4.5, "parts": [
		{"k": &"blades", "on": &"cast", "life": 22, "fit": 1.0, "p": Vector4(10, 1, 0, 0), "lite": true},
		{"k": &"ring", "on": &"area", "life": 28, "fit": 1.3, "back": true, "lite": true, "p": Vector4(0.12, 0.88, 0.15, 0.16)},
	]},
	&"wizard_frost_nova": {"tint": _FROST, "parts": [
		{"k": &"ring", "on": &"area", "life": 32, "fit": 1.1, "back": true, "lite": true, "p": Vector4(0.07, 1.0, 0.11, 0.40)},
		{"k": &"crack", "on": &"area", "life": 46, "fit": 1.04, "back": true, "lite": true, "p": Vector4(0.043, 0.16, 15, 1), "gain": 0.78},
	]},
	&"wizard_tome_storm": {"tint": Color(0.87, 0.67, 1), "parts": [
		{"k": &"page", "on": &"path", "up": 0.65, "life": 10, "size": Vector2(25, 17), "lite": true},
		{"k": &"flare", "on": &"victim", "life": 9, "size": Vector2(51, 45), "up": 0.50, "p": Vector4(4, 0.9, 0.14, 0), "gain": 0.52},
	]},
	&"archer_scatter_bolts": {"tint": _ARROW, "parts": [
		{"k": &"arrow", "on": &"launch", "fan": 7, "up": 0.5, "life": 10, "size": Vector2(39, 5), "lite": true},
		{"k": &"flare", "on": &"victim", "life": 9, "size": Vector2(52, 42), "up": 0.48, "p": Vector4(5, 0.74, 0.12, 0), "lite": true},
	]},
	&"archer_volley": {"tint": _ARROW, "parts": [
		{"k": &"arrow", "on": &"path", "up": 0.52, "life": 8, "size": Vector2(48, 5), "lite": true},
	]},
	&"archer_piercing_shot": {"tint": _ARROW, "kick": 3.0, "parts": [
		{"k": &"lane", "on": &"planned", "life": 15, "fit": 1.0, "wide": 11.0, "up": 0.45, "turn": true, "lite": true},
	]},
	&"archer_heavy_bolt": {"tint": _BEAST_CORE, "kick": 4.0, "parts": [
		{"k": &"arrow", "on": &"path", "up": 0.50, "life": 9, "size": Vector2(75, 12), "lite": true},
		{"k": &"flare", "on": &"victim", "life": 15, "size": Vector2(138, 105), "up": 0.48, "p": Vector4(9, 0.94, 0.15, 0), "lite": true},
		{"k": &"rocks", "on": &"victim", "life": 27, "scatter": 27.0, "size": Vector2(45, 45), "p": Vector4(7, 1, 0, 0), "core": _BEAST_CORE},
	]},
	&"archer_trap": {"tint": Color(0.86, 0.71, 0.38), "parts": [
		{"k": &"jaws", "on": &"zone", "life": 0, "fit": 1.0, "lite": true, "back": true, "stay": true},
	]},
	&"archer_rain_of_arrows": {"tint": _ARROW, "parts": [
		{"k": &"rain", "on": &"planned", "life": 17, "d": -7, "fit": 1.0, "p": Vector4(9, 0, 0, 0), "lite": true, "stay": true},
		{"k": &"embers", "on": &"planned", "life": 15, "size": Vector2(72, 23), "p": Vector4(9, 1, 0, 0), "stay": true, "core": _BEAST_CORE},
	]},
	&"assassin_shadowstep": {"tint": _LOTUS, "parts": [
		{"k": &"ring", "on": &"cast", "life": 16, "size": Vector2(64, 26), "lite": true, "p": Vector4(0.18, 0.4, 0, 0.22)},
	]},
	&"assassin_mark_for_death": {"tint": _LOTUS, "parts": [
		{"k": &"ring", "on": &"cast", "life": 16, "size": Vector2(42, 42), "up": 0.5, "lite": true, "p": Vector4(0.2, 0.4, 0, 0.1)},
	]},
	&"assassin_blade_dance": {"tint": _LOTUS, "parts": [
		{"k": &"claw", "on": &"victim", "life": 12, "size": Vector2(70, 55), "up": 0.45, "turn": true,
			"flip": true, "lite": true, "p": Vector4(2, 0.35, 0.1, 0.24)},
	]},
	&"assassin_crescent_flurry": {"tint": _LOTUS, "parts": [
		{"k": &"sweep", "on": &"planned", "life": 15, "fit": 1.38, "turn": true, "up": 0.33, "tilt": 0.47, "flip": true, "lite": true, "p": Vector4(1.28, 0.49, 0.86, 1)},
	]},
	&"assassin_fan_of_knives": {"tint": _STEEL, "parts": [
		{"k": &"blades", "on": &"planned", "life": 23, "fit": 1.0, "p": Vector4(8, 0, 0, 0), "stay": true, "lite": true, "edge": _STEEL_EDGE},
	]},
	&"assassin_death_lotus": {"tint": _LOTUS, "parts": [
		{"k": &"blades", "on": &"planned", "life": 19, "fit": 1.0, "p": Vector4(8, 0, 1, 0), "flip": true, "lite": true},
		{"k": &"spin", "on": &"planned", "life": 17, "fit": 0.91, "back": true, "p": Vector4(3, 0.84, 1.7, 1), "gain": 0.64},
	]},
	&"w1_sword_active": {"tint": _STEEL, "parts": [
		{"k": &"sweep", "on": &"impact", "life": 17, "size": Vector2(176, 141), "up": 0.40, "turn": true, "lite": true, "p": Vector4(1.1, 0.37, 0.85, 1), "edge": _STEEL_EDGE},
	]},
	&"w1_wand_active": {"tint": _VIOLET, "parts": [
		{"k": &"ring", "on": &"impact", "life": 19, "size": Vector2(122, 122), "up": 0.52, "lite": true, "p": Vector4(0.10, 0.90, 0.14, 0.15)},
	]},
	&"w2_slingshot_active": {"tint": _ARROW, "parts": [
		{"k": &"flare", "on": &"impact", "life": 14, "size": Vector2(120, 68), "up": 0.55, "turn": true, "lite": true, "p": Vector4(5, 0.95, 0.1, 0.5)},
	]},
	&"w2_gloves_active": {"tint": _FIST, "parts": [
		{"k": &"ring", "on": &"impact", "life": 22, "size": Vector2(158, 90), "back": true, "lite": true, "p": Vector4(0.13, 0.78, 0.08, 0.12)},
	]},
	&"w2_dagger_active": {"tint": _FERAL_CORE, "parts": [
		{"k": &"claw", "on": &"impact", "life": 17, "size": Vector2(149, 106), "up": 0.56, "turn": true, "lite": true, "p": Vector4(3, 0.4, 0.07, 0.17), "edge": _FERAL},
	]},
	&"w9_saber_active": {"tint": _STEEL, "parts": [
		{"k": &"sweep", "on": &"area", "life": 22, "fit": 1.18, "up": 0.36, "turn": true, "lite": true,
			"p": Vector4(PI / 3.0, 0.28, 0.86, 1), "core": _STEEL, "edge": _STEEL_EDGE, "gain": 1.12, "solid": 0.3},
		{"k": &"sweep", "on": &"area", "d": 2, "life": 20, "fit": 1.27, "up": 0.36, "turn": true,
			"p": Vector4(PI / 3.0, 0.11, 0.90, 1), "core": _STEEL, "edge": _STEEL_EDGE, "gain": 0.6},
	]},
	&"w9_hammer_active": {"tint": _MOLTEN_CORE, "parts": [
		{"k": &"crack", "on": &"area", "life": 36, "fit": 1.06, "back": true, "lite": true,
			"p": Vector4(0.13, 0.18, 7, 1), "core": _MOLTEN_CORE, "edge": _MOLTEN, "gain": 1.1},
		{"k": &"ring", "on": &"area", "life": 23, "fit": 1.18, "back": true,
			"p": Vector4(0.13, 0.45, 0.0, 0.28), "core": _MOLTEN_CORE, "edge": _MOLTEN, "gain": 0.7},
		{"k": &"rocks", "on": &"area", "life": 30, "fit": 1.0, "p": Vector4(9, 1, 0, 0),
			"core": Color(0.48, 0.40, 0.34), "edge": _MOLTEN_CORE},
	]},
	&"w9_knuckle_dusters_active": {"tint": _BEAST_CORE, "parts": [
		{"k": &"claw", "on": &"area", "life": 16, "size": Vector2(100, 40), "off": 45.0,
			"turn": true, "lite": true, "p": Vector4(2, 1.2, 0.11, 0.0), "core": _BEAST_CORE, "edge": _FIST},
	]},
	&"w9_bow_active": {"tint": _ARROW, "parts": [
		{"k": &"flare", "on": &"impact", "life": 12, "size": Vector2(144, 26), "up": 0.55, "turn": true,
			"lite": true, "p": Vector4(3, 0.95, 0.1, 0.5)},
	]},
	&"w9_spellbook_active": {"tint": _VIOLET, "parts": [
		{"k": &"sigil", "on": &"zone", "life": 0, "fit": 1.0, "lite": true, "back": true, "stay": true},
	]},
	&"w9_rod_active": {"tint": _VIOLET, "chain": true, "parts": [
		{"k": &"bolt", "on": &"path", "up": 0.5, "life": 8, "size": Vector2(55, 8), "lite": true},
	]},
	&"w9_curved_sword_active": {"tint": _VIOLET, "parts": [
		{"k": &"sweep", "on": &"area", "life": 18, "fit": 1.0, "wide": 46.0, "up": 0.25, "lite": true,
			"p": Vector4(2.5, 0.28, 0.86, 1), "core": _WHITE_HOT, "edge": _VIOLET},
	]},
	&"w9_dual_blades_active": {"tint": _VIOLET, "parts": [
		{"k": &"claw", "on": &"strike", "life": 9, "size": Vector2(78, 42), "off": 25.0, "up": 0.5,
			"turn": true, "tilt": 0.48, "flip": true, "lite": true, "p": Vector4(1, 0.12, 0.18, 0.22),
			"core": _WHITE_HOT, "edge": _VIOLET},
	]},
	&"w9_crossbow_active": {"tint": _ARROW, "parts": [
		{"k": &"flare", "on": &"planned", "life": 10, "size": Vector2(74, 42), "up": 0.55, "turn": true,
			"lite": true, "p": Vector4(4, 0.95, 0.1, 0.5)},
	]},
	&"w9_claws_active": {"tint": _JADE_CORE, "parts": [
		{"k": &"claw", "on": &"strike", "life": 22, "size": Vector2(118, 96), "off": 32.0, "up": 0.50,
			"turn": true, "tilt": -0.48, "stay": true, "lite": true, "p": Vector4(4, 0.32, 0.085, 0.14),
			"core": _JADE_CORE, "edge": _JADE, "gain": 1.05, "solid": 0.72},
		{"k": &"claw", "on": &"strike", "d": 3, "life": 18, "size": Vector2(86, 58), "off": 41.0, "up": 0.53,
			"turn": true, "tilt": 0.57, "stay": true, "p": Vector4(2, 0.55, 0.065, -0.12),
			"core": _JADE_CORE, "edge": _JADE, "gain": 0.7, "solid": 0.4},
	]},
}

## Moments outside the skills, built from the same parts. The caller gives the colours, so a part
## without `core` or `edge` takes them. They never push out a skill's parts.
const MOMENTS: Dictionary = {
	&"crit": [
		{"k": &"flare", "life": 10, "size": Vector2(121, 103), "up": 0.58, "lite": true, "p": Vector4(7, 0.95, 0.19, 0), "gain": 0.72},
	],
	&"kill": [
		{"k": &"flare", "life": 15, "size": Vector2(170, 170), "up": 0.5, "p": Vector4(11, 0.95, 0.11, 0), "gain": 0.7},
		{"k": &"ring", "life": 24, "size": Vector2(170, 82), "back": true, "p": Vector4(0.10, 0.8, 0.10, 0.08), "gain": 0.75, "lite": true},
		{"k": &"flame", "d": 2, "life": 34, "size": Vector2(58, 125), "p": Vector4(0.0, 1.5, 1.5, 0.0), "gain": 0.55},
	],
	&"elite_kill": [
		{"k": &"flare", "life": 22, "size": Vector2(290, 290), "up": 0.5, "p": Vector4(15, 0.95, 0.15, 0), "gain": 1.0, "lite": true},
		{"k": &"ring", "life": 32, "size": Vector2(300, 140), "back": true, "p": Vector4(0.11, 0.7, 0.15, 0.06), "gain": 1.0, "lite": true},
		{"k": &"beam", "life": 40, "size": Vector2(120, 300), "p": Vector4(0.40, 1.0, 0.5, 0), "gain": 0.65},
	],
	&"heavy": [
		{"k": &"flare", "life": 13, "size": Vector2(190, 150), "up": 0.5, "turn": true, "p": Vector4(13, 0.95, 0.13, 0), "gain": 0.8},
	],
	&"arcane": [
		{"k": &"flare", "life": 15, "size": Vector2(150, 150), "up": 0.5, "p": Vector4(9, 0.85, 0.20, 0), "gain": 0.8},
		{"k": &"ring", "life": 20, "size": Vector2(130, 130), "up": 0.5, "p": Vector4(0.10, 0.9, 0.15, 0.08), "gain": 0.75},
	],
	&"shot": [
		{"k": &"flare", "life": 10, "size": Vector2(115, 90), "up": 0.5, "turn": true, "p": Vector4(9, 0.9, 0.14, 0), "gain": 0.75},
	],
}

## `edge` is replaced by the family colour.
const FALLBACK: Dictionary = {"tint": VoidTokens.GOLD_BRIGHT, "parts": [
	{"k": &"ring", "on": &"impact", "life": 28, "fit": 1.2, "size": Vector2(260, 260), "back": true, "stay": true, "lite": true,
		"p": Vector4(0.10, 0.6, 0.12, 0.1), "core": _WHITE_HOT, "gain": 0.8},
	{"k": &"embers", "on": &"impact", "life": 30, "size": Vector2(100, 120), "p": Vector4(12, 0, 0, 0), "core": _WHITE_HOT},
]}


static func look(action_id: StringName) -> Dictionary:
	return LOOKS.get(action_id, FALLBACK)


static func has_look(action_id: StringName) -> bool:
	return LOOKS.has(action_id)
