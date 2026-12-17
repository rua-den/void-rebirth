class_name V101LoadoutContext
extends RefCounted
## Trusted application input for a single serialized safe-boundary command.
## Not a command payload or a second character/profile owner. The facade must
## bind character_id to the current player actor and obtain the current ledger,
## class/rank/level and authored rules from its authoritative profile/catalog.

var character_id: StringName = &""
var actor_ref: ActorRef
var class_id: StringName = &"base"
var rank_id: StringName = &"base"
var level: int = 1
var allocation: AttributeAllocation
var class_rules: Array[AttributeScalingRule] = []
## Present only in the isolated, explicitly bound W2 profile owner.
var w2_playtest: V101W2PlaytestPolicy
## Authored maps: family_id -> Array of AttributeScalingRule / TypedStatContribution.
## An equipped family requires explicit entries in both maps (empty is valid).
## Passive rows represent the resolved eligible weapon passive, not all known skills.
var family_rules: Dictionary = {}
var family_passives: Dictionary = {}
