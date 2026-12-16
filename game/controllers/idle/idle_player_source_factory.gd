class_name IdlePlayerSourceFactory
extends RefCounted
## Default player policy. An alternative factory may provide a different
## controller for the same attempt without changing combat or progression.

static func create(class_id: StringName, actor: ActorRef, diagnostics: ValidationResult) -> IntentSource:
	match class_id:
		&"warrior":
			return WarriorController.create(actor, Vector2.ZERO, null, diagnostics)
		&"mage":
			return MageController.create(actor, Vector2.ZERO, null, diagnostics)
		&"w1_wand":
			return WarriorController.create(actor, Vector2.ZERO, null, diagnostics, true)
		_:
			return null
