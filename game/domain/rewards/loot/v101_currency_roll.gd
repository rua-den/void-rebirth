class_name V101CurrencyRoll
extends RefCounted
## W2 currency outcome only; neither gear RNG nor profile ownership belongs here.
## A trusted reward caller supplies the enemy size and a verified entitlement.

const SMALL: StringName = &"small"
const MEDIUM: StringName = &"medium"
const LARGE: StringName = &"large"
const BOSS: StringName = &"boss"
const ERROR_UNKNOWN_GROUP: StringName = &"unknown_currency_group"
const ERROR_INVALID_CLAIM: StringName = &"invalid_currency_claim"
const ERROR_DRAW_EXHAUSTED: StringName = &"currency_draw_exhausted"

const _BPS: int = 10000
const _MAX_SAFE_WIRE_INT: int = 9007199254740991
const _MAX_ID_LENGTH: int = 128
const _UINT32_SIZE: int = 1 << 32
const _MAX_DRAW_ATTEMPTS: int = 8
# This exact seed format and SHA-256 reduction define stream version 1.
const _STREAM_VERSION: String = "void_rebirth|currency_roll|1"

var gold: int = 0
var cogs: int = 0
var error: StringName = &""


## `amount_mult_bps` is the area currency multiplier (EXT-57): the drawn amount is scaled
## and rounded half up; chances and draws are unchanged.
static func roll(group: StringName, run_seed: int, claim: RewardEntitlementKey,
		amount_mult_bps: int = 10000) -> V101CurrencyRoll:
	var result := V101CurrencyRoll.new()
	# Each rule is (chance in basis points, inclusive amount minimum, maximum).
	var gold_rule: Vector3i
	var cog_rule: Vector3i
	match group:
		SMALL:
			gold_rule = Vector3i(3000, 1, 3)
			cog_rule = Vector3i(1000, 1, 1)
		MEDIUM, LARGE:
			gold_rule = Vector3i(4000, 2, 5)
			cog_rule = Vector3i(2000, 1, 3)
		BOSS:
			gold_rule = Vector3i(_BPS, 100, 150)
			cog_rule = Vector3i(_BPS, 30, 40)
		_:
			result.error = ERROR_UNKNOWN_GROUP
			return result
	if claim == null or run_seed < 0 or run_seed > _MAX_SAFE_WIRE_INT:
		result.error = ERROR_INVALID_CLAIM
		return result
	var character := String(claim.character_id)
	var spawn := String(claim.spawn_id)
	if claim.attempt_id < 1 or claim.attempt_id > _MAX_SAFE_WIRE_INT \
			or not _valid_id(character) or not _valid_id(spawn):
		result.error = ERROR_INVALID_CLAIM
		return result
	# Same claim + inputs always resolve to the same pair, independent of other
	# kills or retries. The caller must still settle each entitlement only once.
	var prefix := "%s|%d|%s|%d|%s" % [_STREAM_VERSION, run_seed, character, claim.attempt_id, spawn]
	var gold_amount := _award(prefix, "gold", gold_rule)
	var cog_amount := _award(prefix, "cogs", cog_rule)
	if gold_amount < 0 or cog_amount < 0:
		result.error = ERROR_DRAW_EXHAUSTED
		return result
	@warning_ignore("integer_division")
	result.gold = (gold_amount * amount_mult_bps + _BPS / 2) / _BPS
	@warning_ignore("integer_division")
	result.cogs = (cog_amount * amount_mult_bps + _BPS / 2) / _BPS
	return result


static func _award(prefix: String, currency: String, rule: Vector3i) -> int:
	if rule.x < _BPS:
		var gate := _uniform(prefix, currency + "_gate", 1, _BPS)
		if gate < 0:
			return -1
		if gate > rule.x:
			return 0
	return _uniform(prefix, currency + "_amount", rule.y, rule.z)


static func _uniform(prefix: String, lane: String, lower: int, upper: int) -> int:
	var width := upper - lower + 1
	if width == 1:
		return lower
	# First 32 digest bits, big-endian. Reject the incomplete modulo bucket
	# rather than changing the exact probability of any basis-point value.
	var cutoff: int = _UINT32_SIZE - (_UINT32_SIZE % width)
	for retry: int in _MAX_DRAW_ATTEMPTS:
		var digest := ("%s|%s|%d" % [prefix, lane, retry]).sha256_buffer()
		var sample: int = (int(digest[0]) << 24) | (int(digest[1]) << 16) | (int(digest[2]) << 8) | int(digest[3])
		if sample < cutoff:
			return lower + (sample % width)
	return -1


## Bound and delimit exactly the lowercase IDs produced by profile/spawn owners.
static func _valid_id(value: String) -> bool:
	if value.is_empty() or value.length() > _MAX_ID_LENGTH:
		return false
	for index: int in value.length():
		var code: int = value.unicode_at(index)
		var is_letter := code >= 97 and code <= 122
		var is_digit := code >= 48 and code <= 57
		if not is_letter and not (index > 0 and (is_digit or code == 95)):
			return false
	return true
