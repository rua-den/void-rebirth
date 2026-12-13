class_name ExpAwardResult
extends RefCounted
## Outcome of one EXP award. When `accepted` is false nothing was mutated and `diagnostics`
## says why. `duplicate` means the entitlement key was already granted (no EXP, accepted).
## A consumer forwards `levels_gained > 0` to stat reconciliation (see LevelingService).

var accepted: bool = false
var duplicate: bool = false
var diagnostics: ValidationResult = ValidationResult.new()
var amount: int = 0  # EXP entitlement computed for the kill
var applied: int = 0  # part of `amount` consumed by progression
var discarded: int = 0  # part discarded at max level
var old_level: int = 0
var new_level: int = 0
var levels_gained: int = 0
var exp_after: int = 0
