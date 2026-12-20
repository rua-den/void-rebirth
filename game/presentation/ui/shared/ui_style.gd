class_name UiStyle
extends RefCounted
## Screen-level style tokens layered on VoidTokens. Menu, Pack and Skill Tree read these; the HUD can
## adopt them without touching simulation. Pure constants plus cached, allocation-free helpers.
const Glow = preload("res://game/presentation/ui/shared/ui_glow.gd")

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
