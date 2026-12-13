class_name EquipmentRestoreResult
extends RefCounted
## Outcome of Equipment.restore (D07 addendum). loaded == false means the container itself was
## malformed and nothing changed. Otherwise valid entries were applied and every invalid entry was
## dropped with a notice (code, slot path, message) instead of failing the load.

var loaded: bool = false
var notices: ValidationResult = ValidationResult.new()
var dropped_slots: Array[StringName] = []
