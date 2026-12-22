extends RefCounted
## The menu and playable Hollow Reach card share one imported texture.
## Source: art/production-assets 9e5e51d, hollow_reach_menu_card/r01.

const MASTER_PATH := "res://assets/ui/hollow_reach/hollow-reach-menu-1920x1080.webp"
const CARD_REGION := Rect2(548, 494, 960, 360)


static func load_master() -> Texture2D:
	if not ResourceLoader.exists(MASTER_PATH, "Texture2D"):
		return null
	return ResourceLoader.load(MASTER_PATH, "Texture2D") as Texture2D


static func card_crop() -> AtlasTexture:
	var master := load_master()
	if master == null:
		return null
	var crop := AtlasTexture.new()
	crop.atlas = master
	crop.region = CARD_REGION
	crop.filter_clip = true
	return crop
