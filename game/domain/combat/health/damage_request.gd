class_name DamageRequest
extends RefCounted
## One validated-attack's damage input (D15-a/b): the attacker's attack stat frozen at phase 3
## start, aimed at one target actor reference (generation + id). Target defense is read from the
## target's own final stats at resolution time. Attack validation (range, cooldown, liveness
## at phase start) belongs to F03/F05/F06, not here.

const PHYSICAL: StringName = &"physical"
const MAGIC: StringName = &"magic"
# Pilot arithmetic guard, not a production balance cap.
const MAX_DAMAGE_MULTIPLIER: int = 100
const MAX_COEFFICIENT_BPS: int = MAX_DAMAGE_MULTIPLIER * StatRegistry.BPS
# One channel ATK term and at most one effective-primary term.
const MAX_PRE_DEFENSE_AMOUNT: int = 2 * MAX_DAMAGE_MULTIPLIER * StatRegistry.MAX_VALUE

var damage_channel: StringName = PHYSICAL
var coefficient_bps: int = StatRegistry.BPS
var typed: bool = false
## -1 is the historical attack/coefficient path, not a prepared damage amount.
var pre_defense_amount: int = -1
var max_hp_fraction_bps: int = 0

var source: ActorRef = ActorRef.none()
var target: ActorRef = ActorRef.none()
var attack: int = 0
## Impact geometry is supplied by the authoritative delivery phase. These fields
## are detached request data, never caller-controlled definitions.
var victim_position: Vector2 = Vector2.ZERO
var victim_facing: Vector2 = ActorFacing.DEFAULT_HEADING
var source_position: Vector2 = Vector2.ZERO
var incoming_travel_direction: Vector2 = Vector2.ZERO


static func create(p_source: ActorRef, p_target: ActorRef, p_attack: int) -> DamageRequest:
	var request := DamageRequest.new()
	request.source = p_source.duplicate_ref()
	request.target = p_target.duplicate_ref()
	request.attack = p_attack
	return request


## Snapshot attack at accepted action start; delivery supplies its scoped target.
## The scheduler owns entitlement, eligibility and timing; this value does not.
static func create_v101(
	p_source: ActorRef, p_target: ActorRef, snapshot: StatBlock,
	channel: StringName, coefficient: int
) -> DamageRequest:
	var request := DamageRequest.new()
	request.source = p_source.duplicate_ref() if p_source != null else ActorRef.none()
	request.target = p_target.duplicate_ref() if p_target != null else ActorRef.none()
	request.typed = true
	request.damage_channel = channel
	request.coefficient_bps = coefficient
	request.attack = -1 if snapshot == null else (
		snapshot.magic_atk if channel == MAGIC else snapshot.physical_atk
	)
	return request


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if source == null or target == null:
		result.add(ValidationResult.CODE_NULL_VALUE, "damage_request", "refs", "Source and target required.")
		return result
	result.merge(source.validate("damage_request", "source"))
	result.merge(target.validate("damage_request", "target"))
	if typed:
		if source.generation != target.generation:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "damage_request", "generation", "Cross-attempt damage is invalid.")
		if damage_channel != PHYSICAL and damage_channel != MAGIC:
			result.add(ValidationResult.CODE_UNKNOWN_KIND, "damage_request", "damage_channel", "Unknown damage channel.")
		if attack < 0 or attack > StatRegistry.MAX_VALUE:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "damage_request", "attack", "Attack outside pilot bounds.")
		if coefficient_bps <= 0 or coefficient_bps > MAX_COEFFICIENT_BPS:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "damage_request", "coefficient_bps", "Coefficient outside pilot bounds.")
		if pre_defense_amount < -1 or pre_defense_amount > MAX_PRE_DEFENSE_AMOUNT:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "damage_request", "pre_defense_amount",
				"Prepared damage outside bounds.")
		if not victim_position.is_finite() or not victim_facing.is_finite() or not source_position.is_finite() or not incoming_travel_direction.is_finite():
			result.add(ValidationResult.CODE_NOT_FINITE, "damage_request", "impact_geometry", "Impact geometry must be finite.")
	else:
		if pre_defense_amount != -1:
			result.add(ValidationResult.CODE_UNKNOWN_KIND, "damage_request", "pre_defense_amount",
				"Prepared damage requires a typed request.")
		if attack < 1:
			result.add(ValidationResult.CODE_NOT_POSITIVE, "damage_request", "attack", "Attack must be >= 1.")
		if damage_channel != PHYSICAL or coefficient_bps != StatRegistry.BPS:
			result.add(ValidationResult.CODE_UNKNOWN_KIND, "damage_request", "damage_channel", "Legacy damage must be unscaled physical.")
	if max_hp_fraction_bps < 0 or max_hp_fraction_bps > StatRegistry.BPS or (max_hp_fraction_bps > 0
			and (not typed or pre_defense_amount >= 0)):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "damage_request", "max_hp_fraction_bps", "Invalid direct max-HP fraction.")

	return result
