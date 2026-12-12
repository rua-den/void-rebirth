class_name AttackIntent
extends RefCounted
## Typed payload for an Attack intent (D15-a): header kind ATTACK and the target in
## header.target. Instant delivery, no wind-up; validated at resolution (D11-b phase 3).

var header: IntentHeader = IntentHeader.create(0, ActorRef.none(), IntentHeader.Kind.ATTACK)


static func create(p_sequence: int, p_actor: ActorRef, p_target: ActorRef) -> AttackIntent:
	var intent := AttackIntent.new()
	intent.header = IntentHeader.create(p_sequence, p_actor, IntentHeader.Kind.ATTACK, p_target)
	return intent
