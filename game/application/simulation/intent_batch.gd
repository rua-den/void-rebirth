class_name IntentBatch
extends RefCounted
## Intents emitted by one controller in D11-b phase 1. Absence of an intent means Idle.

var moves: Array[MoveIntent] = []
var attacks: Array[AttackIntent] = []
