class_name V101LoadoutContext
extends RefCounted
## Trusted application input for a single serialized safe-boundary command.
## Not a command payload or a second character/profile owner. The facade must
## bind character_id to the current player actor and obtain the current ledger,
## class/rank/level and authored rules from its authoritative profile/catalog.

## An optional input captured by the authoritative owner at the same revision
## as the W2 loadout context. Never build this from an action/presentation DTO.
## Snapshot copies do not alias caller or save-owned data.
class MasteryInput extends RefCounted:
	var _scope: V101WeaponMasteryRules.Scope
	var _actor_ref: ActorRef
	var _banks: Dictionary = {}

	static func create(scope: V101WeaponMasteryRules.Scope, banks: Dictionary,
			actor: ActorRef = null) -> MasteryInput:
		var out := MasteryInput.new()
		out._scope = _copy_scope(scope)
		out._actor_ref = actor.duplicate_ref() if actor != null else null
		out._banks = banks.duplicate(true)
		return out

	func scope() -> V101WeaponMasteryRules.Scope:
		return _copy_scope(_scope)

	func actor_ref() -> ActorRef:
		return _actor_ref.duplicate_ref() if _actor_ref != null else null

	func banks() -> Dictionary:
		return _banks.duplicate(true)

	static func _copy_scope(scope: V101WeaponMasteryRules.Scope) -> V101WeaponMasteryRules.Scope:
		if scope == null:
			return null
		return V101WeaponMasteryRules.Scope.create(scope.character_id, scope.attempt_id,
			scope.rank_id, scope.character_level, scope.career_family_id)


var character_id: StringName = &""
var actor_ref: ActorRef
var class_id: StringName = &"base"
var rank_id: StringName = &"base"
var level: int = 1
var allocation: AttributeAllocation
var class_rules: Array[AttributeScalingRule] = []
## Present only in the isolated, explicitly bound W2 profile owner.
var w2_playtest: V101W2PlaytestPolicy
## Optional W2-only binding. A live owner supplies the trusted attempt and
## actual ref; a pre-registration spawn/menu has no ref (attempt 0 only when
## not yet in an attempt). Legacy and no-input W2 bindings are unchanged.
var w2_mastery: MasteryInput
var mastery_attempt_id: int = 0
## Authored maps: family_id -> Array of AttributeScalingRule / TypedStatContribution.
## An equipped family requires explicit entries in both maps (empty is valid).
## Passive rows represent the resolved eligible weapon passive, not all known skills.
var family_rules: Dictionary = {}
var family_passives: Dictionary = {}
## Committed Rank I skills of this character; all empty for Base. `skill_tree` is the
## profession's authored nodes, `skill_loadout` the slotted ids in order.
var skill_tree: Array[SkillNodeDef] = []
var learned_skills: Dictionary = {}
var skill_loadout: Array = []
