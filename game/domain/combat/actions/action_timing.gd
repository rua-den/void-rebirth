class_name ActionTiming
extends RefCounted
## C06/C09: pure tick quantization, not a scheduler or second clock.
## Negative result means invalid input. Zero authored duration stays zero.
## This bound is an overflow guard for the pilot, not production balance.
const MAX_BASE_TICKS: int = 1000000
const TICKS_PER_SECOND: int = 60


static func duration_ticks(base_ticks: int, speed_bps: int) -> int:
	if not _valid_base(base_ticks):
		return -1
	if speed_bps < StatRegistry.MIN_SPEED_BPS or speed_bps > StatRegistry.MAX_SPEED_BPS:
		return -1
	return _ceil_div(base_ticks * StatRegistry.BPS, speed_bps)


static func cooldown_ticks(base_ticks: int, cdr_bps: int) -> int:
	if not _valid_base(base_ticks) or cdr_bps < 0 or cdr_bps > StatRegistry.MAX_CDR_BPS:
		return -1
	return _ceil_div(base_ticks * (StatRegistry.BPS - cdr_bps), StatRegistry.BPS)


static func _valid_base(value: int) -> bool:
	return value >= 0 and value <= MAX_BASE_TICKS


@warning_ignore("integer_division")
static func _ceil_div(numerator: int, denominator: int) -> int:
	return (numerator + denominator - 1) / denominator
