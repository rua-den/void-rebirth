class_name TargetPolicy
extends RefCounted
## Which opposing actors are eligible for one controller query (D15-e/f/g).
## ANY: every living opponent (enemy AI targets the player). LEASH: living opponents with
## |pos - center| <= leash_limit (Warrior: patrol_radius + leash_margin). REACH: living opponents
## within attack_range + radius of the selecting actor, inclusive with EPS (Mage).

enum Mode { ANY, LEASH, REACH }

var mode: Mode = Mode.ANY
var center: Vector2 = Vector2.ZERO
var leash_limit: float = 0.0
## Typed Wand may fire at already reachable actors outside the pursuit disc.
var include_typed_reach: bool = false


static func any() -> TargetPolicy:
	return TargetPolicy.new()


static func leash(p_center: Vector2, p_leash_limit: float, p_include_typed_reach: bool = false) -> TargetPolicy:
	var policy := TargetPolicy.new()
	policy.mode = Mode.LEASH
	policy.center = p_center
	policy.leash_limit = p_leash_limit
	policy.include_typed_reach = p_include_typed_reach
	return policy


static func reach() -> TargetPolicy:
	var policy := TargetPolicy.new()
	policy.mode = Mode.REACH
	return policy
