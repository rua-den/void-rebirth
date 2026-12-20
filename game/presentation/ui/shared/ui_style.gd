class_name UiStyle
extends RefCounted
## Screen-level style tokens layered on VoidTokens. Menu, Pack and Skill Tree read these; the HUD can
## adopt them without touching simulation. Pure constants plus cached, allocation-free helpers.
const Glow = preload("res://game/presentation/ui/shared/ui_glow.gd")

# --- Type scale (1080p design px; the stretch mode scales it down at 720p) ---------------------
const TEXT_CAPTION: int = 15   ## chips, hints, secondary lines
const TEXT_BODY: int = 18      ## default copy and buttons
const TEXT_LABEL: int = 20     ## card titles, item names
const TEXT_HEADING: int = 24   ## panel and screen headings
const TEXT_DISPLAY: int = 40   ## screen titles
const TEXT_HERO: int = 84      ## main-menu wordmark only

# --- Rhythm -------------------------------------------------------------------------------------
const GAP_TIGHT: int = 6
const GAP_ROW: int = 12
const GAP_SECTION: int = 20
const GAP_BLOCK: int = 32

# --- Surfaces -----------------------------------------------------------------------------------
const SHEEN := Color(0.82, 0.66, 0.37, 0.07)       ## warm top light on a plate
const HAIRLINE := Color(0.82, 0.66, 0.37, 0.55)    ## header rule, fades to transparent
const SHADOW := Color(0.0, 0.0, 0.0, 0.42)
const TITLE_GLOW := Color(0.82, 0.62, 0.30, 0.16)


## Plate top light: a vertical fade drawn over the first part of a surface.
static func sheen_texture() -> GradientTexture2D:
	return Glow.vertical(SHEEN, Color(SHEEN.r, SHEEN.g, SHEEN.b, 0.0), 64)


## Left-to-right rule that fades out; one shared texture for every section header.
static func hairline_texture() -> GradientTexture2D:
	return Glow.horizontal(HAIRLINE, Color(HAIRLINE.r, HAIRLINE.g, HAIRLINE.b, 0.0), 128)
