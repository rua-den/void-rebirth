class_name StatChangeCommand
extends RefCounted
## Phase-0 command (D11-b): replace an actor's level/equipment inputs through F02. Applied at the
## start of the next step so stats never change during phases 1-4.

var actor: ActorRef = ActorRef.none()
var level: int = 1
var contributions: Array[StatContribution] = []
var typed_contributions: Array[TypedStatContribution] = []
## Optional validated replacement for future enemy normal submissions.
var typed_normal_action: ActionDef
