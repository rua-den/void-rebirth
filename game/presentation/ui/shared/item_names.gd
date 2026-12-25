extends RefCounted
## The one player-facing item name for a template id. Pack, menu, toast, combat text and
## feedback all read it, so no surface can show an internal id. Display only.

const Wearables = preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const TierArt = preload("res://game/presentation/characters/gear/v101_tier_art.gd")


## Empty stays "Item"; an unregistered id is humanized rather than hidden.
static func of(template_id: String) -> String:
	var id := StringName(template_id)
	var rust := V101RustEquipmentContent.display_name(id)
	if not rust.is_empty():
		return rust
	var abbey := V101AbbeyEquipmentContent.display_name(id)
	if not abbey.is_empty():
		return abbey
	var cinder := V101CinderEquipmentContent.display_name(id)
	if not cinder.is_empty():
		return cinder
	var worn := Wearables.display_name(id)
	if not worn.is_empty():
		return worn
	var tiered := TierArt.weapon(id)
	if not tiered.is_empty():
		return String(tiered["family"]).capitalize()
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		if (id == V101W2TrialWeaponDefinitions.schema2_template_id(family)
				or template_id == V101ItemTemplate.W2_TRIAL_TEMPLATE_PREFIX + String(family)):
			return String(family).capitalize()
	if GearDisplay.is_known(id):
		return GearDisplay.describe(id).display_name
	var words := Widgets.humanize(template_id.trim_prefix("w1_"))
	return "Item" if words.is_empty() else words
