class_name VoidTokens
extends RefCounted
## Single source for VOID REBIRTH visual tokens (V00). Values are original to this project and
## documented in docs/visual/art-bible/ART_BIBLE.md. Presentation code reads these constants;
## nothing here touches simulation, persistence or balance.

# --- Surfaces (dark stone, cool) -------------------------------------------------------------
const STONE_DEEP := Color("0b1017")      ## screen background
const STONE_FLOOR := Color("1b212c")     ## arena floor base
const STONE_FLOOR_LIGHT := Color("262e3b")
const STONE_MORTAR := Color("12161e")    ## gaps between flagstones
const PANEL := Color(0.066, 0.090, 0.125, 0.94)
const PANEL_EDGE := Color("3a4756")
const PANEL_RAISED := Color("212b38")
const PANEL_HOVER := Color("364353")
const PANEL_PRESSED := Color("47556a")
const PANEL_DISABLED := Color("151b23")

# --- Brand and text --------------------------------------------------------------------------
const GOLD := Color("d0a85f")            ## primary accent, Warrior identity
const GOLD_DEEP := Color("8f6d33")
const GOLD_BRIGHT := Color("e6c27c")
const INK := Color("ece7dd")             ## primary text, 13.9:1 on PANEL
const INK_MUTED := Color("a3acba")       ## secondary text, 7.4:1 on PANEL
const INK_DISABLED := Color("69727f")
const INK_ON_GOLD := Color("1b1408")

# --- Class and status accents ----------------------------------------------------------------
const WARRIOR_ACCENT := Color("d0a85f")
const MAGE_ACCENT := Color("5a96ff")
const MAGE_GLOW := Color("9ce8ff")
const HP_GOOD := Color("65b982")
const HP_LOW := Color("d9b44a")
const HP_CRITICAL := Color("d9534f")
const EXP_BLUE := Color("6a9ad8")
const DANGER := Color("e28d67")

# --- World dressing --------------------------------------------------------------------------
const LANTERN_AMBER := Color("f0a040")
const LANTERN_GLOW := Color(1.0, 0.64, 0.25, 0.22)
const CRYSTAL_VIOLET := Color("8a5cf0")
const CRYSTAL_DEEP := Color("4a2c96")
const FOLIAGE_RED := Color("9a3340")
const FOLIAGE_DEEP := Color("5b1d2a")
const CAPE_CRIMSON := Color("a02a3a")

# --- Enemies (threat reads violet, never gold or blue) ---------------------------------------
const ENEMY_BODY := Color("2a2236")
const ENEMY_RIM := Color("5b4a78")
const ENEMY_EYE := Color("c77dff")
const ENEMY_ENRAGED := Color("ff5a4a")
const OUTLINE := Color("07090d")         ## actor outline and cast shadow base

# --- Typography (Godot built-in font; sizes are 1080p design pixels) -------------------------
const FONT_TITLE: int = 40
const FONT_HEADING: int = 24
const FONT_BODY: int = 18
const FONT_SMALL: int = 15
const FONT_MIN: int = 14                 ## smallest permitted label at 1080p; scale at 720p

# --- Scoped decision typography (adopt only on audited screens) ------------------------------
const FONT_UI_HEADING: int = 28
const FONT_UI_BODY: int = 20
const FONT_UI_CAPTION: int = 18
const FONT_ITEM_NAME: int = 32
const FONT_ITEM_SCORE: int = 44
const FONT_STAT_VALUE: int = 28
const FONT_STAT_DELTA: int = 26
const FONT_UI_ACTION: int = 22
const UI_ACTION_HEIGHT: int = 56
const UI_ACTION_MIN_HEIGHT: int = 48

# --- Spacing and shape -----------------------------------------------------------------------
const SPACE_XS: int = 6
const SPACE_S: int = 12
const SPACE_M: int = 20
const SPACE_L: int = 32
const SPACE_XL: int = 48
const RADIUS_PANEL: int = 14
const RADIUS_CONTROL: int = 8
const BUTTON_HEIGHT: int = 50

# --- Actor proportions (see art bible) -------------------------------------------------------
## Neutral-pose head-to-feet height of the player, weapon excluded, at the 1080p normal view.
const PLAYER_VISIBLE_HEIGHT_MIN: float = 90.0
const PLAYER_VISIBLE_HEIGHT_MAX: float = 105.0
## Actors are authored with their origin at the feet centre and face +X; mirror with scale.x = -1.
const ACTOR_FACING: float = 1.0
