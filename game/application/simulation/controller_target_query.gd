class_name ControllerTargetQuery
extends RefCounted
## Narrow controller capability. The host owns sticky target selection and
## mutations; there is no actor state, step, spawn or damage API here.

var _acquire: Callable


func _init(acquire: Callable = Callable()) -> void:
	_acquire = acquire


func acquire_target(actor: ActorRef, policy: TargetPolicy) -> ActorRef:
	if not _acquire.is_valid():
		return ActorRef.none()
	return _acquire.call(actor, policy) as ActorRef


## Invalidate the capability after the controller phase.
func close() -> void:
	_acquire = Callable()
