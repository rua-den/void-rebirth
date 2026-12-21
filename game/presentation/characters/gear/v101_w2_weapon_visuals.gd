class_name V101W2WeaponVisuals
extends RefCounted
## Closed read-only identity map. It deliberately does not attach assets,
## guess art from a family name, or replace a missing weapon with another one.

const W1_LOOKS = preload("res://game/presentation/characters/gear/w1_weapon_looks.gd")

# Owner-selected R01 appearance; original candidate/provenance remain under
# docs/visual/art_candidates/assassin_t1_bronze_shadow_dagger/r01.
# Packed atlas SHA-256: 68bef8027e5e7cce1606ed891e68cbd8d8f19a86e5941f44b1ab3504660f67f9
# Packed icon SHA-256: 10735bb1aba8e167d6b06327ab01f30d1985b0b3e440b371b68b3050b828c8b2
const _DAGGER_R01_ATLAS: Texture2D = preload("res://assets/characters/equipment/w2_r01/shadow_dagger_atlas.png")
const _DAGGER_R01_ICON: Texture2D = preload("res://assets/characters/equipment/w2_r01/shadow_dagger_icon.png")
# Owner-selected paired Emberguard R01; exact original atlas and icon, not regenerated.
# Atlas SHA-256: 98dccf5aaf984ed6ab29ad3b5fe90322d887f4d367d414faf2b263d546c34a5d
# Icon SHA-256: f9d6df12cfd245f1966423e442905d5e1466cada0fe73388ad5d099e6200e81a
const _GLOVES_R01_ATLAS: Texture2D = preload("res://assets/characters/equipment/w2_r01/emberguard_gauntlets_atlas.png")
const _GLOVES_R01_ICON: Texture2D = preload("res://assets/characters/equipment/w2_r01/emberguard_gauntlets_icon.png")
# Wooden Slingshot R01 from art/production-assets at 5f14c9c81908d33f291793a51d6bd8bcea29336d.
# Atlas SHA-256: 565514212aee67433c34671cf1b7e16a01e23193255b2895aee7c4aa876090f1
# Icon SHA-256: d49f7dabe0d55b44cafc5fa52c6672d8e1c89bb756409df0d5e6cbf924f52487
const _SLINGSHOT_R01_ATLAS: Texture2D = preload("res://assets/characters/equipment/w2_r01/wooden_slingshot_atlas.png")
const _SLINGSHOT_R01_ICON: Texture2D = preload("res://assets/characters/equipment/w2_r01/wooden_slingshot_icon.png")
enum Readiness { UNAVAILABLE, SEALED_W1, REVIEW_ONLY, RUNTIME_W2 }

const _V2_IDS := {
	&"sword": &"w2_trial_v2_sword",
	&"slingshot": &"w2_trial_v2_slingshot",
	&"wand": &"w2_trial_v2_wand",
	&"gloves": &"w2_trial_v2_gloves",
	&"dagger": &"w2_trial_v2_dagger",
}
const _SEALED := {
	&"sword": {"id": &"w1_starter_sword", "name": "Sunedge R02"},
	&"wand": {"id": &"w1_starter_wand", "name": "Emberwood R02"},
}
# These raw paths are editor/test-only documentation inputs. No candidate
# Texture2D is preloaded or added to the runtime/export resource graph.
const _CANDIDATES := {
	&"gloves": {
		"name": "Emberguard R01",
		"root": "res://docs/visual/art_candidates/brawler_t1_bronze_gauntlets_emberguard/r01/",
		"asset_id": "brawler_t1_bronze_gauntlets_emberguard",
		"manifest_sha": "3cd0dfeef20fa5f18dd7f8ce087296a0df548650e4c96de569f2c943e18c20a9",
		"atlas_sha": "98dccf5aaf984ed6ab29ad3b5fe90322d887f4d367d414faf2b263d546c34a5d",
		"icon_sha": "f9d6df12cfd245f1966423e442905d5e1466cada0fe73388ad5d099e6200e81a",
		"mounts": {"glove_r": ["main_hand", "weapon_front"], "glove_l": ["off_hand", "far_gear"]},
	},
	&"dagger": {
		"name": "Shadow Dagger R01",
		"root": "res://docs/visual/art_candidates/assassin_t1_bronze_shadow_dagger/r01/",
		"asset_id": "assassin_t1_bronze_shadow_dagger",
		"manifest_sha": "49f6cbffbe44665623f1b7df566bb87d851c958a4806f00e9cf15442584f353d",
		"atlas_sha": "68bef8027e5e7cce1606ed891e68cbd8d8f19a86e5941f44b1ab3504660f67f9",
		"icon_sha": "10735bb1aba8e167d6b06327ab01f30d1985b0b3e440b371b68b3050b828c8b2",
		"mounts": {"dagger": ["main_hand", "weapon_front"]},
	},
}


class Look extends RefCounted:
	var family_id: StringName
	var template_id: StringName
	var slot_id: StringName = &"weapon"
	var readiness: Readiness = Readiness.UNAVAILABLE
	var art_name: String = ""
	var sealed_template_id: StringName = &""
	var candidate: Dictionary = {}


static func trial_template_id(family: StringName) -> StringName:
	return _V2_IDS.get(family, &"")


## Only the exact typed schema-2 weapon row may opt out of the legacy look.
static func find_trial_look(template_id: StringName, family: StringName, slot: StringName) -> Look:
	if template_id == &"" or template_id != trial_template_id(family):
		return null
	return find_look(template_id, family, slot)


## A mismatch is not an eligible visual. Glove armor is never a weapon,
## regardless of its name.
static func find_look(template_id: StringName, family: StringName, slot: StringName) -> Look:
	var trial := trial_template_id(family)
	if slot != &"weapon" or trial == &"":
		return null
	var sealed: Dictionary = _SEALED.get(family, {})
	if template_id != trial and (sealed.is_empty() or template_id != sealed["id"]):
		return null
	var look := Look.new()
	look.family_id = family
	look.template_id = template_id
	if not sealed.is_empty():
		var registered := W1_LOOKS.find_look(sealed["id"])
		if not registered.is_empty():
			look.readiness = Readiness.SEALED_W1
			look.art_name = sealed["name"]
			look.sealed_template_id = sealed["id"]
	elif family == &"slingshot" and not registered_slingshot(look).is_empty():
		look.readiness = Readiness.RUNTIME_W2
		look.art_name = "Wooden Slingshot R01"
	elif _CANDIDATES.has(family):
		look.readiness = Readiness.REVIEW_ONLY
		look.candidate = _CANDIDATES[family].duplicate(true)
		look.art_name = look.candidate["name"]
	return look


## Only the exact committed W2 Dagger can take this registration. Keep the
## separate lab provenance and provisional motions out of this runtime look.
static func registered_dagger(look: Look) -> Dictionary:
	if (look == null or look.template_id != trial_template_id(&"dagger")
			or look.family_id != &"dagger" or look.slot_id != &"weapon"):
		return {}
	if _DAGGER_R01_ATLAS.get_size() != Vector2(96, 192) or _DAGGER_R01_ICON.get_size() != Vector2(128, 128):
		return {}
	return {
		"loadout": "dagger", "atlas": _DAGGER_R01_ATLAS, "icon": _DAGGER_R01_ICON,
		"region": Rect2(0, 0, 96, 192), "pivot": Vector2(47.51, 148.41),
		"rotation_degrees": 90.0, "scale": Vector2(0.58, 0.58),
	}


## Exact paired weapon art, never the protective Gloves armor slot.
## Preserve the two original R01 atlas cells and anatomical handedness.
static func registered_gloves(look: Look) -> Dictionary:
	if (look == null or look.template_id != trial_template_id(&"gloves")
			or look.family_id != &"gloves" or look.slot_id != &"weapon"):
		return {}
	if _GLOVES_R01_ATLAS.get_size() != Vector2(330, 213) or _GLOVES_R01_ICON.get_size() != Vector2(128, 128):
		return {}
	return {
		"atlas": _GLOVES_R01_ATLAS, "icon": _GLOVES_R01_ICON,
		"rotation_degrees": -90.0, "scale": Vector2(0.17, 0.17),
		"parts": [
			{"mount": "main_hand", "region": Rect2(0, 0, 165, 213), "pivot": Vector2(89, 69), "z": 5},
			{"mount": "off_hand", "region": Rect2(165, 0, 165, 213), "pivot": Vector2(75, 69), "z": -1},
		],
	}


## The held multipart atlas and Pack icon share one fail-closed identity.
static func registered_slingshot(look: Look) -> Dictionary:
	if (look == null or look.template_id != trial_template_id(&"slingshot")
			or look.family_id != &"slingshot" or look.slot_id != &"weapon"):
		return {}
	if _SLINGSHOT_R01_ATLAS.get_size() != Vector2(234, 164) or _SLINGSHOT_R01_ICON.get_size() != Vector2(128, 128):
		return {}
	return {"atlas": _SLINGSHOT_R01_ATLAS, "icon": _SLINGSHOT_R01_ICON}
