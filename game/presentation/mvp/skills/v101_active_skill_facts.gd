extends RefCounted
## Compact display facts for the equipped Base weapon: normal, active and passive. Every number is
## read from the authored W2 content (never typed here) and rendered as a short chip value plus a
## one-line English tooltip. Presentation only; this never evaluates damage or touches a session.
## An unreadable definition yields an empty entry, so the UI shows a placeholder, not an invention.

const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")

const FAMILY_NAMES: Dictionary = {
	&"sword": "Sword", &"slingshot": "Slingshot", &"wand": "Wand", &"gloves": "Gloves", &"dagger": "Dagger",
}
const TICKS_PER_SECOND: int = 60
const _ATTRIBUTE_LABELS: Dictionary = {&"str": "STR", &"agi": "AGI", &"vit": "VIT", &"int": "INT"}

static var _cache: Dictionary = {}


## `{family, name, normal, active, passive}`. Each role is
## `{icon_id, number, tip, cooldown_ticks}` (cooldown only on the active). Cached per family and
## evolution step: `mastery_level` of that family gives the evolved active values (V101-D99).
static func for_family(family: StringName, mastery_level: int = 0) -> Dictionary:
	var row := V101WeaponEvolution.row_for(mastery_level)
	var step: int = 0 if row == null else row.mastery_level
	var key := [family, step]
	if _cache.has(key):
		return _cache[key]
	var facts := _build(family, step)
	_cache[key] = facts
	return facts


## Effective mastery level of `family` in a read model carrying `mastery_by_family`, `level` and
## `rank_id`; 0 when it carries no bank.
static func mastery_level(read_model: Dictionary, family: StringName) -> int:
	var banks: Variant = read_model.get("mastery_by_family")
	if not banks is Dictionary:
		return 0
	return maxi(0, V101WeaponMasteryRules.effective_level(int((banks as Dictionary).get(String(family), 0)),
		int(read_model.get("level", 0)), StringName(read_model.get("rank_id", "base"))))


static func clear_cache() -> void:
	_cache.clear()


static func family_name(family: StringName) -> String:
	return String(FAMILY_NAMES.get(family, String(family).capitalize()))


static func _build(family: StringName, step: int) -> Dictionary:
	var name := family_name(family)
	var out := {
		"family": family, "name": name,
		"normal": _blank(family, &"normal", name + " normal attack"),
		"active": _blank(family, &"active", name + " active skill"),
		"passive": _blank(family, &"passive", name + " passive"),
	}
	if not V101ItemTemplate.supports_weapon_family(family):
		return out
	var diag := ValidationResult.new()
	var normal := V101W2BaseWeaponContent.normal_action(family, diag)
	if normal != null and diag.is_valid():
		out["normal"]["channel"] = normal.damage_channel
		out["normal"]["number"] = percent_text(normal.coefficient_bps)
		out["normal"]["tip"] = "%s normal attack · %s damage" % [name, percent_text(normal.coefficient_bps)]
		if normal.splash_limit > 0:
			out["normal"]["tip"] += " + %s to up to %d others" % [percent_text(normal.splash_coefficient_bps), normal.splash_limit]
		if normal.impact_offsets.size() > 1:
			out["normal"]["tip"] += " x%d hits" % normal.impact_offsets.size()
	var active := V101W2BaseWeaponContent.active_spec(family, ValidationResult.new())
	if active != null:
		_evolve_spec(active, step)
		var cooldown := active.cooldown_ticks
		out["active"]["cooldown_ticks"] = cooldown
		out["active"]["number"] = seconds_text(cooldown)
		var label: String = {&"saber": "Crescent Slash", &"hammer": "Ground Slam", &"claws": "Pounce",
			&"knuckle_dusters": "Shockwave Punch", &"crossbow": "Bolt Burst", &"bow": "Piercing Arrow",
			&"dual_blades": "Flurry", &"spellbook": "Arcane Sigil", &"rod": "Chain Lightning", &"curved_sword": "Spinning Dash"}.get(family, name + " active skill")
		out["active"]["tip"] = "%s · %s · %s cooldown" % [label, _active_damage_text(active), seconds_text(cooldown)]
		if step > 0:
			out["active"]["tip"] += "\n" + evolution_text(step)
	var passive := V101W2BaseWeaponContent.equipped_passive(family, ValidationResult.new())
	if passive != null:
		var parts := _passive_parts(passive)
		var regen := V101W2BaseWeaponContent.timed_regen_bps(family)
		if regen > 0:
			parts.append("+%s timed Mana regen" % percent_text(regen))
		if not passive.primary_rows().is_empty():
			var bound := V101W2BaseWeaponContent.resolve_equipped_passive(family, AttributeAllocation.new(), ValidationResult.new())
			if bound != null:
				for row: TypedStatContribution in bound.combat_rows():
					parts.append(_combat_part(row))
		var condition := V101W2BaseWeaponContent.contact_passive(family)
		if condition != null and condition.kind == ConditionalSkillEffect.Kind.TARGET_LARGE_OR_BOSS:
			parts.append("+%s direct damage vs large enemies and bosses" % percent_text(condition.value_bps))
		elif condition != null and condition.kind == ConditionalSkillEffect.Kind.TARGET_REAR:
			parts.append("+%s direct damage from behind" % percent_text(condition.value_bps))
		if condition != null and condition.kind == ConditionalSkillEffect.Kind.FULL_HP_PHYSICAL_ATTACK:
			parts.append("+%s Physical ATK against full HP targets" % percent_text(condition.value_bps))
		if condition != null and condition.kind == ConditionalSkillEffect.Kind.LIFE_STEAL:
			parts.append("+%s life steal on damage dealt" % percent_text(condition.value_bps))
		if not parts.is_empty():
			var chip := parts[0].replace("PHYSICAL DEF", "DEF")
			# Long effect descriptions belong in the tooltip. Keep the signed value on the tile.
			out["passive"]["number"] = chip.get_slice(" ", 0) if chip.length() > 8 else chip
			out["passive"]["tip"] = "%s passive · %s while equipped" % [name, ", ".join(parts)]
	return out


## The evolution line of an evolved weapon active (V101-D99); empty before the first step. It is
## only added for a caller that passes the family's mastery level.
static func evolution_text(mastery_level: int) -> String:
	var row := V101WeaponEvolution.row_for(mastery_level)
	if row == null:
		return ""
	var text := "Evolved at mastery %d: +%s damage" % [row.mastery_level, percent_text(row.damage_bps - StatRegistry.BPS)]
	if row.cooldown_bps < StatRegistry.BPS:
		text += ", -%s cooldown" % percent_text(StatRegistry.BPS - row.cooldown_bps)
	return text


## The spec is a fresh display record; the coefficients match V101WeaponEvolution.evolved.
static func _evolve_spec(spec: V101W2BaseWeaponContent.ActiveSpec, step: int) -> void:
	spec.basis_points = V101WeaponEvolution.damage_value(spec.basis_points, step)
	spec.attribute_basis_points = V101WeaponEvolution.damage_value(spec.attribute_basis_points, step)
	for index: int in spec.chain_coefficients.size():
		spec.chain_coefficients[index] = V101WeaponEvolution.damage_value(spec.chain_coefficients[index], step)
	spec.zone_coefficient_bps = V101WeaponEvolution.damage_value(spec.zone_coefficient_bps, step)
	spec.cooldown_ticks = V101WeaponEvolution.cooldown_value(spec.cooldown_ticks, step)


static func _blank(family: StringName, role: StringName, tip: String) -> Dictionary:
	return {"icon_id": Registry.skill_id(family, role), "number": "", "tip": tip, "cooldown_ticks": 0}


## "85%" for 8500 basis points; keeps a tenth or hundredth only when it is non-zero.
static func percent_text(bps: int) -> String:
	if bps % 100 == 0:
		@warning_ignore("integer_division")
		return "%d%%" % (bps / 100)
	return ("%.1f%%" if bps % 10 == 0 else "%.2f%%") % (float(bps) / 100.0)


## "3s" / "2.5s" for authored ticks; rounded up to a tenth so a ring never shows 0 early.
static func seconds_text(ticks: int) -> String:
	if ticks <= 0:
		return ""
	var tenths := ceili(float(ticks) * 10.0 / float(TICKS_PER_SECOND))
	@warning_ignore("integer_division")
	var whole := tenths / 10
	return "%ds" % whole if tenths % 10 == 0 else "%d.%ds" % [whole, tenths % 10]


static func _active_damage_text(spec: V101W2BaseWeaponContent.ActiveSpec) -> String:
	if spec.zone_pulses > 0:
		return "%s damage ×%d pulses" % [percent_text(spec.zone_coefficient_bps), spec.zone_pulses]
	var text := percent_text(spec.basis_points)
	if not spec.chain_coefficients.is_empty():
		for coefficient: int in spec.chain_coefficients:
			text += " → " + percent_text(coefficient)
		return text + " on distinct targets"
	var hits := spec.impact_ticks.size()
	if spec.split_pre_def_total and hits > 1:
		text += " total over %d hits" % hits
	elif hits > 1:
		text += " ×%d" % hits
	if spec.source_attribute != &"" and spec.attribute_basis_points > 0:
		text += " + %s %s" % [percent_text(spec.attribute_basis_points), _ATTRIBUTE_LABELS.get(spec.source_attribute, String(spec.source_attribute).to_upper())]
	if spec.delivery == ActionDef.PROJECTILE and spec.max_targets > 1:
		return text + " damage to up to %d enemies" % spec.max_targets
	return text + " damage"


static func _passive_parts(passive: V101W2BaseWeaponContent.EquippedPassive) -> PackedStringArray:
	var parts := PackedStringArray()
	for row: V101W2BaseWeaponContent.PrimaryPercent in passive.primary_rows():
		parts.append("+%s %s" % [percent_text(row.basis_points), _ATTRIBUTE_LABELS.get(row.attribute_id, String(row.attribute_id).to_upper())])
	for row: TypedStatContribution in passive.combat_rows(ValidationResult.new()):
		parts.append(_combat_part(row))
	return parts


static func _combat_part(row: TypedStatContribution) -> String:
	var label := _stat_label(row.stat_id)
	if row.modifier_kind == StatRegistry.PERCENT_BPS or _speed_stat(row.stat_id):
		return "%s%s %s" % ["+" if row.value >= 0 else "-", percent_text(absi(row.value)), label]
	return "%s%d %s" % ["+" if row.value >= 0 else "-", absi(row.value), label]


static func _speed_stat(stat_id: StringName) -> bool:
	return stat_id == StatRegistry.ATTACK_SPEED or stat_id == StatRegistry.CAST_SPEED or stat_id == StatRegistry.PROJECTILE_SPEED


static func _stat_label(stat_id: StringName) -> String:
	match stat_id:
		StatRegistry.PHYSICAL_ATK:
			return "ATK"
		StatRegistry.MAGIC_ATK:
			return "MATK"
		StatRegistry.ATTACK_SPEED:
			return "ASPD"
		_:
			return String(stat_id).replace("_", " ").to_upper()
