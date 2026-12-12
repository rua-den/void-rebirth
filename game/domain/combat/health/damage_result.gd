class_name DamageResult
extends RefCounted
## Outcome of one damage resolution. When accepted is false nothing was mutated and
## diagnostics explain why. `killed` is true only for the application that moved the actor from
## alive to HP 0 (the death transition); the death event itself is emitted once by
## ActorCombatState.consume_death / resolve_deaths in D11-b phase 4.

var accepted: bool = false
var diagnostics: ValidationResult = ValidationResult.new()
var target: ActorRef = ActorRef.none()
var damage: int = 0  # formula result (D15-b)
var applied: int = 0  # HP actually removed (<= damage)
var hp_before: int = 0
var hp_after: int = 0
var killed: bool = false
