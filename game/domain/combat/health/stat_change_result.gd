class_name StatChangeResult
extends RefCounted
## Outcome of a stat-input change (level/equipment) on an actor: max-HP delta and the single
## D15-h HP reconciliation. When accepted is false nothing was mutated.

var accepted: bool = false
var diagnostics: ValidationResult = ValidationResult.new()
var old_max_hp: int = 0
var new_max_hp: int = 0
var hp_before: int = 0
var hp_after: int = 0
