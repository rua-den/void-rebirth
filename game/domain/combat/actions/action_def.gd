class_name ActionDef
extends RefCounted
## C05/C06 authored action definition, never a live actor.
## A validated definition is copied when queued. All durations are authored ticks.
const MELEE: StringName = &"melee"
const PROJECTILE: StringName = &"projectile"
const INSTANT: StringName = &"instant"
## V101-D62: a class active on its caster. No damage; only its statuses.
const UTILITY: StringName = &"utility"
const SELF: StringName = &"self"
const NORMAL: StringName = &"normal"
const WEAPON_ACTIVE: StringName = &"weapon_active"
const CLASS_ACTIVE: StringName = &"class_active"
const NO_SUCCESSOR: StringName = &"none"
const FIXED_ENDPOINT: StringName = &"fixed_endpoint"
const SWEPT_SELECTED_TARGET: StringName = &"swept_selected_target"
const FIRST_ELIGIBLE_CONTACT: StringName = &"first_eligible_contact"
const TRACK_LOCKED_TARGET: StringName = &"track_locked_target"
## V101-D52: the largest authored plan (Thousand Fists).
const MAX_IMPACTS: int = 18

var action_id: StringName = &""
var origin_family_id: StringName = &""
var category: StringName = NORMAL
var delivery_kind: StringName = MELEE
var damage_channel: StringName = DamageRequest.PHYSICAL
var coefficient_bps: int = StatRegistry.BPS
## At most one typed effective-primary term in the W2 damage expression.
## This does not refer to spent allocation points or a caller-supplied property.
var supplemental_attribute_id: StringName = &""
var supplemental_coefficient_bps: int = 0
## Split the rounded aggregate into the consecutive owed strict melee impacts.
var split_total_pre_defense: bool = false
var range_units: float = 0.0
## Optional bounded melee approach during windup. range_units is the cast
## reach, and lunge_contact_units is the required reach at the actual hit.
var lunge_ticks: int = 0
var lunge_contact_units: float = 0.0
## Traverse a frozen player line during windup, then strike the covered path once.
var traverse_line: bool = false
## Distinct melee legs or a single non-damaging targeted release.
var traverse_targets: bool = false
var charge_bps: int = 0
var charge_ticks: int = 0
var refund_group: StringName = &""
var melee_contact_override: float = 0.0
var windup_ticks: int = 0
var recovery_ticks: int = 1
var speed_channel: StringName = StatRegistry.ATTACK_SPEED
var cooldown_group: StringName = &""
var cooldown_ticks: int = 0
var resource_id: StringName = &""
var resource_cost: int = 0
## When only resource is missing, automatic fallback skips *later class slots*, not the weapon.
var auto_reserve: bool = false
var projectile_speed_units_s: float = 0.0
var projectile_hit_radius: float = 0.0
## One release can pierce a bounded number of distinct bodies along the same ray.
var projectile_contact_limit: int = 1
## A two-release guided pair may re-aim the second at another legal hostile.
var prefer_other_target: bool = false
## Unset uses the shared straight-projectile sweep default.
var projectile_collision: StringName = &""
## Unset flies straight; only an explicitly locked action steers.
var projectile_guidance: StringName = &""
## Zero preserves full-duration tracking. Positive bounds steering to the first N ticks.
var projectile_guidance_ticks: int = 0
## Opt-in hostile encounter packets expire when their source leaves the host.
var projectile_ends_with_source: bool = false
## Optional authored projectile fan and its source-centred cast warning.
var projectile_fan_degrees: Array[float] = []
var projectile_warning_radius: float = 0.0
var projectile_boss_warning: bool = false
var projectile_expiry_ticks: int = 0
## First-contact flights require an independent, explicit straight-line bound.
var projectile_travel_limit_units: float = 0.0
# Half-open authored offsets from start, scaled once using action speed.
var cancel_windows: Array[Vector2i] = []
var cancel_successors: Array[StringName] = []
## Empty preserves the original single windup release. Otherwise absolute
## authored offsets from cast start, with the first equal to windup.
var impact_offsets: Array[int] = []
## Opt-in melee only: a definitively dead/missing original target ends the plan.
var stop_on_lost_target: bool = false
## Stricter opt-in melee sequence: any invalid original target at a due strike
## (including outside reach) ends unsent strikes without changing recovery.
var stop_on_invalid_original_target: bool = false
## Opt-in multi-impact first-contact projectile: retain the first valid aim heading.
var freeze_projectile_heading: bool = false
## Optional shared N1/N6 area delivery. Only INSTANT actions may opt in.
var area_shape: ImpactShape
var area_center_source: bool = false
## World-horizontal strip centered vertically on the target at cast start.
var area_world_horizontal: bool = false
## V101-D79: each impact after the first places a caster-centred area again on its own tick.
var area_follows_caster: bool = false
var area_max_targets: int = 0
var area_boss: bool = false
## Source stays put while committing to this area action. A line dash moves only after warning.
var area_locks_movement: bool = false
var area_dash_speed: float = 0.0
var area_blink_offset: float = 0.0
var area_blink_behind: bool = false
var area_collapse: bool = false
var area_idle_evade: bool = false
## Opt-in N4: traverse the locked line, then resolve only its earliest swept body.
## Older area charges keep their immediate line impact and full traversal.
var area_dash_first_contact: bool = false
var area_dash_min_range: float = 0.0
var area_dash_target_extra: float = 0.0
var area_dash_hit_recovery: int = 0
var area_dash_miss_recovery: int = 0
var area_dash_knockback: float = 0.0
## A damaging area can report its actual release (even if all targets evade).
var area_reports_release: bool = false
## A warned utility cast releases a timing signal without applying HP changes.
var area_signal_only: bool = false
var area_zone_duration_ticks: int = 0
var area_zone_pulse_interval_ticks: int = 0
var area_zone_coefficient_bps: int = 0
## The lingering zone is canceled when its caster leaves the host (death or cleanup).
var area_zone_ends_with_source: bool = false
## Optional N2 applications (V101-D53) to each living victim of an accepted hit.
var statuses: Array[StatusDef] = []
## Existing single-target normals need no flag. Complex normals may opt
## into one splash from their first ranked victim on the first impact only.
var mastery_splash_primary: bool = false
## Follow-up coefficients use one unvisited target near the last contact point.
var chain_radius: float = 0.0
var chain_coefficients: Array[int] = []
## One secondary group, gated by the first primary's positive applied damage.
var splash_radius: float = 0.0
var splash_limit: int = 0
var splash_coefficient_bps: int = 0
## The same for ground-zone pulses, which never use `statuses`.
var area_zone_statuses: Array[StatusDef] = []
var first_pulse_statuses: Array[StatusDef] = []
## Applies only on the last scheduled contact of an explicit multi-impact plan.
## Optional second strike using the original area without repeating its debuff.
var echo_bps: int = 0
var final_impact_statuses: Array[StatusDef] = []


## Pulse indices count scheduled pulses, including those with no victims.
func pulse_statuses(index: int) -> Array[StatusDef]:
	if index == 1 and not first_pulse_statuses.is_empty():
		return area_zone_statuses + first_pulse_statuses
	return area_zone_statuses


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	var source := String(action_id)
	if action_id == &"" or cooldown_group == &"":
		result.add(ValidationResult.CODE_EMPTY_ID, source, "identity", "Action and cooldown group required.")
	if category != NORMAL and category != WEAPON_ACTIVE and category != CLASS_ACTIVE:
		result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "category", "Unknown action category.")
	if auto_reserve and (category != CLASS_ACTIVE or resource_cost <= 0):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "auto_reserve", "Only a paid class active may reserve.")
	if category == CLASS_ACTIVE:
		if resource_id == &"" or resource_cost <= 0 or resource_cost > StatRegistry.MAX_VALUE:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "resource", "Class active requires bounded resource cost.")
	elif origin_family_id == &"" or resource_id != &"" or resource_cost != 0:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "resource", "Weapon actions need family and zero resource cost.")
	if delivery_kind not in [MELEE, PROJECTILE, INSTANT, SELF, UTILITY]:
		result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "delivery_kind", "Unknown pilot delivery.")
	if damage_channel != DamageRequest.PHYSICAL and damage_channel != DamageRequest.MAGIC:
		result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "damage_channel", "Unknown damage channel.")
	if traverse_targets and (category != CLASS_ACTIVE or delivery_kind != MELEE or impact_offsets.size() < 2
			or impact_offsets.size() > 5 or windup_ticks <= 0 or range_units <= 0.0 or melee_contact_override != 0.0
			or stop_on_invalid_original_target or stop_on_lost_target):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "traverse_targets", "Expected two to five melee legs.")
	if delivery_kind != UTILITY and (charge_ticks != 0 or charge_bps != 0 or refund_group != &""):
		result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "utility", "Charge or refund requires targeted utility.")
	if delivery_kind == UTILITY:
		var blink := charge_bps > 0 and charge_bps <= StatRegistry.BPS and charge_ticks > 0 \
			and charge_ticks <= ActionTiming.MAX_BASE_TICKS and statuses.is_empty() and refund_group == &""
		var mark := charge_bps == 0 and charge_ticks == 0 and statuses.size() == 1 and statuses[0] != null \
			and statuses[0].status_id == StatusDef.ARMOR_BREAK and refund_group != cooldown_group
		if (not (blink or mark) or category != CLASS_ACTIVE or coefficient_bps != 0 or range_units <= 0.0
				or not impact_offsets.is_empty() or uses_pre_defense_math() or splash_limit != 0):
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "utility", "Expected one blink charge or armor mark.")
	elif delivery_kind == SELF:
		_validate_self(result, source)
	elif coefficient_bps == 0 and area_zone_coefficient_bps > 0:
		if (delivery_kind != INSTANT or area_zone_duration_ticks <= 0 or not statuses.is_empty()
				or area_signal_only or supplemental_attribute_id != &""):
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "placement", "Expected a pulse-only area.")
	elif coefficient_bps <= 0 or coefficient_bps > DamageRequest.MAX_COEFFICIENT_BPS:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "coefficient_bps", "Coefficient outside pilot bounds.")
	if supplemental_attribute_id == &"":
		if supplemental_coefficient_bps != 0:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "supplemental_coefficient_bps",
				"Supplemental coefficient needs an effective-primary ID.")
	elif (not AttributeAllocation.IDS.has(supplemental_attribute_id) or supplemental_coefficient_bps <= 0
			or supplemental_coefficient_bps > DamageRequest.MAX_COEFFICIENT_BPS):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "supplemental_attribute",
			"Expected a supported effective-primary ID and a bounded positive coefficient.")
	if supplemental_attribute_id != &"" and not impact_offsets.is_empty() and not split_total_pre_defense:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "supplemental_attribute",
			"Supplemental sequences must opt into the supported aggregate split.")
	if split_total_pre_defense and (delivery_kind != MELEE or impact_offsets.size() < 2
			or not stop_on_invalid_original_target):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "split_total_pre_defense",
			"Aggregate splitting is only supported for strict sequential melee.")
	if not is_finite(range_units) or range_units < 0.0 or range_units > StatRegistry.MAX_MOVE_SPEED:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "range_units", "Invalid pilot range.")
	if (lunge_ticks < 0 or (lunge_ticks == 0 and lunge_contact_units != 0.0)
			or (lunge_ticks > 0 and (delivery_kind != MELEE or lunge_ticks >= windup_ticks
			or not is_finite(lunge_contact_units) or lunge_contact_units <= 0.0
			or lunge_contact_units >= range_units or not impact_offsets.is_empty()))):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "lunge",
			"Melee lunge requires a bounded single impact and shorter contact reach after windup.")
	if melee_contact_override != 0.0 and (delivery_kind != MELEE or lunge_ticks != 0
			or not is_finite(melee_contact_override) or melee_contact_override < 0.0 or melee_contact_override > range_units):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "melee_contact", "Invalid narrowed contact reach.")
	if windup_ticks < 0 or windup_ticks > ActionTiming.MAX_BASE_TICKS or recovery_ticks < 0 or recovery_ticks > ActionTiming.MAX_BASE_TICKS:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "timing", "Invalid authored duration.")
	elif windup_ticks + recovery_ticks > ActionTiming.MAX_BASE_TICKS:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "timing", "Combined duration outside pilot bounds.")
	if cooldown_ticks < 0 or cooldown_ticks > ActionTiming.MAX_BASE_TICKS:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "cooldown_ticks", "Invalid cooldown.")
	if speed_channel != StatRegistry.ATTACK_SPEED and speed_channel != StatRegistry.CAST_SPEED:
		result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "speed_channel", "Expected attack or cast speed.")
	if projectile_contact_limit != 1 and (projectile_contact_limit < 2 or projectile_contact_limit > 3
			or not first_eligible_contact() or not projectile_fan_degrees.is_empty() or projectile_guidance != &""
			or category != WEAPON_ACTIVE or not impact_offsets.is_empty()):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "projectile_contact_limit",
			"Piercing requires a single straight weapon-active release with two or three contacts.")
	if delivery_kind == PROJECTILE:
		if projectile_collision not in [&"", FIXED_ENDPOINT, SWEPT_SELECTED_TARGET, FIRST_ELIGIBLE_CONTACT]:
			result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "projectile_collision", "Unknown projectile collision rule.")
		if projectile_guidance not in [&"", TRACK_LOCKED_TARGET]:
			result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "projectile_guidance", "Unknown projectile guidance rule.")
		elif projectile_guidance == TRACK_LOCKED_TARGET and not (sweeps_selected_target()
				or (first_eligible_contact() and projectile_guidance_ticks > 0)):
			result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "projectile_guidance", "First-contact guidance must expire after a bounded tracking window.")
		if not is_finite(projectile_speed_units_s) or projectile_speed_units_s <= 0.0 or projectile_speed_units_s > StatRegistry.MAX_MOVE_SPEED:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "projectile_speed", "Invalid projectile velocity.")
		if not is_finite(projectile_hit_radius) or projectile_hit_radius <= 0.0 or projectile_hit_radius > StatRegistry.MAX_MOVE_SPEED:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "projectile_hit_radius", "Invalid hit radius.")
		if projectile_guidance_ticks < 0 or (projectile_guidance_ticks > 0 and
				(projectile_guidance != TRACK_LOCKED_TARGET or projectile_guidance_ticks > projectile_expiry_ticks)):
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "projectile_guidance_ticks", "Bounded tracking requires a valid tracking duration.")
		if projectile_expiry_ticks <= 0 or projectile_expiry_ticks > ActionTiming.MAX_BASE_TICKS:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "projectile_expiry_ticks", "Invalid expiry.")
		if projectile_warning_radius != 0.0 and (not is_finite(projectile_warning_radius)
				or projectile_warning_radius < 0.0 or projectile_warning_radius > StatRegistry.MAX_MOVE_SPEED):
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "projectile_warning", "Invalid warning radius.")
		if projectile_boss_warning and projectile_warning_radius == 0.0:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "projectile_warning", "Missing boss warning geometry.")
		if not projectile_fan_degrees.is_empty() and (not first_eligible_contact()
				or not impact_offsets.is_empty() or projectile_fan_degrees.size() > ImpactShape.MAX_OFFSETS
				or projectile_fan_degrees.any(func(angle: float) -> bool: return not is_finite(angle) or absf(angle) >= 90.0)):
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "projectile_fan", "Fan requires one bounded first-contact release.")
		if first_eligible_contact():
			if not is_finite(projectile_travel_limit_units) or projectile_travel_limit_units <= 0.0 \
					or projectile_travel_limit_units > StatRegistry.MAX_MOVE_SPEED:
				result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "projectile_travel_limit_units",
					"First contact requires a finite positive straight-line travel limit.")
		elif projectile_travel_limit_units != 0.0:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "projectile_travel_limit_units",
				"Only first contact uses a separate straight-line travel limit.")
	elif (projectile_speed_units_s != 0.0 or projectile_hit_radius != 0.0 or projectile_expiry_ticks != 0
			or projectile_travel_limit_units != 0.0 or projectile_collision != &"" or projectile_guidance != &""
			or projectile_guidance_ticks != 0 or projectile_ends_with_source or projectile_warning_radius != 0.0
			or projectile_boss_warning or not projectile_fan_degrees.is_empty()):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "projectile", "Only projectile delivery has flight data.")
	# Guard each operand before computing the sum to avoid overflow in invalid definitions.
	if windup_ticks >= 0 and windup_ticks <= ActionTiming.MAX_BASE_TICKS and recovery_ticks >= 0 and recovery_ticks <= ActionTiming.MAX_BASE_TICKS:
		var previous_end: int = 0
		for window: Vector2i in cancel_windows:
			if window.x < previous_end or window.y <= window.x or window.y > windup_ticks + recovery_ticks:
				result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "cancel_windows", "Expected ordered nonoverlapping half-open windows.")
			previous_end = window.y
	_validate_impact_plan(result, source)
	if area_shape != null:
		if delivery_kind != INSTANT or area_max_targets <= 0 or not area_shape.is_valid():
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_shape", "Area delivery requires a valid INSTANT shape and positive target cap.")
		if uses_pre_defense_math():
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_shape", "Area delivery does not support supplemental or split pre-defense math.")
		if area_zone_duration_ticks != 0 or area_zone_pulse_interval_ticks != 0:
			if area_zone_duration_ticks <= 0 or area_zone_pulse_interval_ticks <= 0 or area_zone_pulse_interval_ticks > area_zone_duration_ticks or area_zone_duration_ticks > ActionTiming.MAX_BASE_TICKS:
				result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_zone", "Zone duration and pulse interval must be bounded positive ticks.")
		if area_zone_coefficient_bps != 0 and (area_zone_duration_ticks <= 0 or area_zone_coefficient_bps <= 0 or area_zone_coefficient_bps > DamageRequest.MAX_COEFFICIENT_BPS):
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_zone_coefficient_bps", "Zone coefficient requires a bounded zone.")
	if area_world_horizontal and (area_shape == null or area_shape.kind != ImpactShape.Kind.LINE
			or area_center_source or area_follows_caster or area_dash_speed != 0.0 or not area_shape.offsets.is_empty()):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_world_horizontal", "Horizontal strip requires a frozen target-centered line.")
	if area_follows_caster and (category != CLASS_ACTIVE or area_shape == null or not area_center_source
			or impact_offsets.size() < 2):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_follows_caster",
			"Only a caster-centred class area with at least two impacts can follow its caster.")
	if area_zone_ends_with_source and area_zone_duration_ticks <= 0:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_zone_ends_with_source", "Requires a zone.")
	if traverse_line and (category not in [WEAPON_ACTIVE, CLASS_ACTIVE] or delivery_kind != INSTANT
			or windup_ticks <= 0 or not area_locks_movement or not area_center_source
			or area_shape == null or area_shape.kind != ImpactShape.Kind.LINE or not area_shape.offsets.is_empty()
			or area_dash_speed != 0.0 or not impact_offsets.is_empty() or area_zone_duration_ticks != 0
			or area_signal_only or area_shape.range_units != range_units):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "traverse_line", "Expected one locked line during windup.")
	if area_dash_speed != 0.0 and (not is_finite(area_dash_speed) or area_dash_speed <= 0.0
			or area_dash_speed > StatRegistry.MAX_MOVE_SPEED or not area_locks_movement or not area_center_source
			or area_shape == null or area_shape.kind != ImpactShape.Kind.LINE or not area_shape.offsets.is_empty()
			or not impact_offsets.is_empty() or recovery_ticks * area_dash_speed < area_shape.range_units * CombatConstants.TICK_RATE):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_dash_speed", "Dash requires a locked line and time to traverse it.")
	if area_dash_first_contact:
		if (area_dash_speed <= 0.0 or area_max_targets != 1 or area_zone_duration_ticks != 0
				or area_signal_only or area_reports_release or not is_finite(area_dash_min_range)
				or area_dash_min_range < 0.0 or area_dash_min_range > range_units
				or not is_finite(area_dash_target_extra) or area_dash_target_extra <= 0.0 or area_dash_target_extra > range_units
				or area_dash_hit_recovery < 1 or area_dash_miss_recovery < 1
				or area_dash_hit_recovery > ActionTiming.MAX_BASE_TICKS
				or area_dash_miss_recovery > ActionTiming.MAX_BASE_TICKS
				or not is_finite(area_dash_knockback) or area_dash_knockback < 0.0 or area_dash_knockback > StatRegistry.MAX_MOVE_SPEED):
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_dash_first_contact", "First contact requires a bounded single-target dash and recovery.")
	elif area_dash_min_range != 0.0 or area_dash_target_extra != 0.0 or area_dash_hit_recovery != 0 or area_dash_miss_recovery != 0 or area_dash_knockback != 0.0:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_dash_first_contact", "Contact options require a first-contact dash.")
	if (area_blink_offset != 0.0 or area_blink_behind) and (not is_finite(area_blink_offset)
			or area_blink_offset <= 0.0 or area_blink_offset > StatRegistry.MAX_MOVE_SPEED
			or area_shape == null or area_shape.kind != ImpactShape.Kind.CIRCLE or area_center_source
			or area_dash_speed != 0.0 or not area_locks_movement):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_blink", "Blink needs a bounded target-relative landing circle.")
	if area_collapse and (area_shape == null or area_shape.kind != ImpactShape.Kind.OUTSIDE_RECT or not area_signal_only):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_collapse", "Collapse requires an inverse rectangle utility action.")
	if area_idle_evade and (area_shape == null or area_signal_only):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_idle_evade", "Evade requires a damaging warning.")
	if area_reports_release and area_shape == null:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_reports_release", "Release notification requires a warned area.")
	if area_signal_only and (area_shape == null or area_zone_duration_ticks != 0 or not statuses.is_empty()
			or not impact_offsets.is_empty() or area_dash_speed != 0.0):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_signal_only", "Utility area requires a single release without effects.")
	if area_shape == null:
		if area_locks_movement or area_center_source or area_max_targets != 0 or area_boss or area_zone_duration_ticks != 0 or area_zone_pulse_interval_ticks != 0 or area_zone_coefficient_bps != 0:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_shape", "Area options require an area shape.")
	if chain_radius != 0.0 or not chain_coefficients.is_empty():
		if (delivery_kind != INSTANT or area_shape != null or not is_finite(chain_radius)
				or chain_radius <= 0.0 or chain_radius > StatRegistry.MAX_MOVE_SPEED or impact_offsets.size() < 2
				or chain_coefficients.size() != impact_offsets.size() - 1
				or chain_coefficients.any(func(bps: int) -> bool: return bps <= 0 or bps > DamageRequest.MAX_COEFFICIENT_BPS)):
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "chain", "Expected one bounded coefficient per hop.")
	if splash_radius != 0.0 or splash_limit != 0 or splash_coefficient_bps != 0:
		if (not is_finite(splash_radius) or splash_radius <= 0.0 or splash_radius > StatRegistry.MAX_MOVE_SPEED
				or splash_limit < 1 or splash_limit > 5 or splash_coefficient_bps <= 0
				or splash_coefficient_bps > DamageRequest.MAX_COEFFICIENT_BPS or area_zone_duration_ticks != 0
				or delivery_kind == SELF or not impact_offsets.is_empty() or projectile_contact_limit != 1
				or not projectile_fan_degrees.is_empty()):
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "splash", "Expected a bounded single impact splash.")
	if mastery_splash_primary and (category != NORMAL or area_zone_duration_ticks != 0
			or (area_shape == null and not prefer_other_target and (delivery_kind != MELEE or impact_offsets.size() < 2))):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "mastery_splash_primary",
			"Expected a non-zone area normal or a melee or guided sequence.")
	if not statuses.is_empty():
		result.merge(StatusDef.validate_list(statuses, source, "statuses"))
	if echo_bps != 0 and (echo_bps < 1 or echo_bps > StatRegistry.BPS or area_shape == null
			or impact_offsets.size() != 2 or area_follows_caster or area_zone_duration_ticks != 0):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "echo_bps", "Echo requires two frozen area impacts.")
	if not final_impact_statuses.is_empty():
		result.merge(StatusDef.validate_list(final_impact_statuses, source, "final_impact_statuses"))
		if impact_offsets.size() < 2 or delivery_kind not in [MELEE, INSTANT]:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "final_impact_statuses",
				"Final statuses require a multi-impact contact or area plan.")
		for def: StatusDef in final_impact_statuses:
			if def != null and statuses.any(func(each: StatusDef) -> bool: return each != null and each.status_id == def.status_id):
				result.add(ValidationResult.CODE_DUPLICATE_ID, source, "final_impact_statuses",
					"A final status must not repeat an ordinary status.")
	if not area_zone_statuses.is_empty() or not first_pulse_statuses.is_empty():
		result.merge(StatusDef.validate_list(area_zone_statuses + first_pulse_statuses, source, "area_zone_statuses"))
		if area_zone_duration_ticks <= 0:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "area_zone_statuses", "Requires a zone.")
	for successor: StringName in cancel_successors:
		if successor not in [NO_SUCCESSOR, NORMAL, WEAPON_ACTIVE, CLASS_ACTIVE]:
			result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "cancel_successors", "Unknown successor category.")
	return result


## V101-D62. Area, projectile and multi-impact data are refused by their own guards.
func _validate_self(result: ValidationResult, source: String) -> void:
	if category != CLASS_ACTIVE:
		result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "delivery_kind", "Only a class active may target its caster.")
	if coefficient_bps != 0 or supplemental_attribute_id != &"":
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "coefficient_bps", "A self-cast deals no damage.")
	if (statuses.is_empty() or statuses.any(func(def: StatusDef) -> bool:
			return def == null or def.status_id != StatusDef.HASTE)):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "statuses", "A self-cast requires a Haste status.")


func _validate_impact_plan(result: ValidationResult, source: String) -> void:
	if prefer_other_target and (impact_offsets.size() != 2 or not sweeps_selected_target()
			or projectile_guidance != TRACK_LOCKED_TARGET or projectile_warning_radius != 0.0):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "prefer_other_target", "Expected two guided releases.")
	if freeze_projectile_heading and (impact_offsets.is_empty() or not first_eligible_contact()):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "freeze_projectile_heading",
			"Frozen heading requires a multi-impact first-contact projectile.")
	if stop_on_invalid_original_target and (impact_offsets.size() < 2 or delivery_kind != MELEE
			or stop_on_lost_target or freeze_projectile_heading):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "stop_on_invalid_original_target",
			"Strict original-target stop requires a sequential melee plan without another stop or aim policy.")
	if impact_offsets.is_empty():
		if stop_on_lost_target:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "impact_offsets", "Target-stop requires a multi-impact melee plan.")
		return
	# V101-D52: an area plan strikes its frozen shape repeatedly and cannot also leave a zone.
	var area_plan := delivery_kind == INSTANT and area_shape != null and area_zone_duration_ticks == 0
	if (impact_offsets.size() < 2 or impact_offsets.size() > MAX_IMPACTS
			or (delivery_kind not in [MELEE, PROJECTILE] and not area_plan and chain_coefficients.is_empty())
			or (projectile_guidance != &"" and not prefer_other_target)
			or (stop_on_lost_target and delivery_kind != MELEE)):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "impact_offsets", "Invalid bounded straight/contact/area plan.")
		return
	if (windup_ticks < 0 or windup_ticks > ActionTiming.MAX_BASE_TICKS
			or recovery_ticks < 0 or recovery_ticks > ActionTiming.MAX_BASE_TICKS):
		return # The timing guard already reported the invalid operand.
	var previous := -1
	for offset: int in impact_offsets:
		if offset <= previous or offset > windup_ticks + recovery_ticks or impact_offsets[0] != windup_ticks:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "impact_offsets", "Require increasing offsets inside the cast, starting at windup.")
			return
		previous = offset


## V101-D52: the farthest distance from the center the authored shape covers, repeats included.
func area_reach_units() -> float:
	if area_shape == null:
		return 0.0
	var spread := 0.0
	for offset: Vector2 in area_shape.offsets:
		spread = maxf(spread, offset.length())
	var along := area_shape.kind in [ImpactShape.Kind.CONE, ImpactShape.Kind.LINE]
	return spread + (area_shape.range_units if along else area_shape.radius)


func uses_pre_defense_math() -> bool:
	return supplemental_attribute_id != &"" or split_total_pre_defense


func contact_reach_units() -> float:
	return lunge_contact_units if lunge_ticks > 0 else (melee_contact_override if melee_contact_override > 0.0 else range_units)


func sweeps_selected_target() -> bool:
	return delivery_kind == PROJECTILE and projectile_collision in [&"", SWEPT_SELECTED_TARGET]


func first_eligible_contact() -> bool:
	return delivery_kind == PROJECTILE and projectile_collision == FIRST_ELIGIBLE_CONTACT


func duplicate_def() -> ActionDef:
	var copy := ActionDef.new()
	copy.action_id = action_id
	copy.origin_family_id = origin_family_id
	copy.category = category
	copy.delivery_kind = delivery_kind
	copy.damage_channel = damage_channel
	copy.coefficient_bps = coefficient_bps
	copy.supplemental_attribute_id = supplemental_attribute_id
	copy.supplemental_coefficient_bps = supplemental_coefficient_bps
	copy.split_total_pre_defense = split_total_pre_defense
	copy.range_units = range_units
	copy.traverse_line = traverse_line
	copy.traverse_targets = traverse_targets
	copy.charge_bps = charge_bps
	copy.charge_ticks = charge_ticks
	copy.refund_group = refund_group
	copy.lunge_ticks = lunge_ticks
	copy.lunge_contact_units = lunge_contact_units
	copy.melee_contact_override = melee_contact_override
	copy.windup_ticks = windup_ticks
	copy.recovery_ticks = recovery_ticks
	copy.speed_channel = speed_channel
	copy.cooldown_group = cooldown_group
	copy.cooldown_ticks = cooldown_ticks
	copy.resource_id = resource_id
	copy.resource_cost = resource_cost
	copy.auto_reserve = auto_reserve
	copy.projectile_speed_units_s = projectile_speed_units_s
	copy.projectile_hit_radius = projectile_hit_radius
	copy.projectile_collision = projectile_collision
	copy.projectile_contact_limit = projectile_contact_limit
	copy.prefer_other_target = prefer_other_target
	copy.projectile_guidance = projectile_guidance
	copy.projectile_guidance_ticks = projectile_guidance_ticks
	copy.projectile_fan_degrees = projectile_fan_degrees.duplicate()
	copy.projectile_warning_radius = projectile_warning_radius
	copy.projectile_boss_warning = projectile_boss_warning
	copy.projectile_ends_with_source = projectile_ends_with_source
	copy.projectile_expiry_ticks = projectile_expiry_ticks
	copy.projectile_travel_limit_units = projectile_travel_limit_units
	copy.cancel_windows = cancel_windows.duplicate()
	copy.cancel_successors = cancel_successors.duplicate()
	copy.impact_offsets = impact_offsets.duplicate()
	copy.stop_on_lost_target = stop_on_lost_target
	copy.stop_on_invalid_original_target = stop_on_invalid_original_target
	copy.freeze_projectile_heading = freeze_projectile_heading
	copy.area_shape = area_shape.duplicate_shape() if area_shape != null else null
	copy.area_center_source = area_center_source
	copy.area_world_horizontal = area_world_horizontal
	copy.area_follows_caster = area_follows_caster
	copy.area_max_targets = area_max_targets
	copy.area_boss = area_boss
	copy.area_locks_movement = area_locks_movement
	copy.area_dash_speed = area_dash_speed
	copy.area_blink_offset = area_blink_offset
	copy.area_blink_behind = area_blink_behind
	copy.area_collapse = area_collapse
	copy.area_idle_evade = area_idle_evade
	copy.area_dash_first_contact = area_dash_first_contact
	copy.area_dash_min_range = area_dash_min_range
	copy.area_dash_target_extra = area_dash_target_extra
	copy.area_dash_hit_recovery = area_dash_hit_recovery
	copy.area_dash_miss_recovery = area_dash_miss_recovery
	copy.area_dash_knockback = area_dash_knockback
	copy.area_reports_release = area_reports_release
	copy.area_signal_only = area_signal_only
	copy.area_zone_duration_ticks = area_zone_duration_ticks
	copy.area_zone_pulse_interval_ticks = area_zone_pulse_interval_ticks
	copy.area_zone_coefficient_bps = area_zone_coefficient_bps
	copy.area_zone_ends_with_source = area_zone_ends_with_source
	copy.statuses = StatusDef.copy_list(statuses)
	copy.mastery_splash_primary = mastery_splash_primary
	copy.chain_radius = chain_radius
	copy.chain_coefficients = chain_coefficients.duplicate()
	copy.splash_radius = splash_radius
	copy.splash_limit = splash_limit
	copy.splash_coefficient_bps = splash_coefficient_bps
	copy.area_zone_statuses = StatusDef.copy_list(area_zone_statuses)
	copy.first_pulse_statuses = StatusDef.copy_list(first_pulse_statuses)
	copy.echo_bps = echo_bps
	copy.final_impact_statuses = StatusDef.copy_list(final_impact_statuses)
	return copy
