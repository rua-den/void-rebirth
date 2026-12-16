class_name ActionInstance
extends RefCounted
## Pending request and accepted single-impact timeline value. Only scheduler writes
## live instances; released copies are detached inputs to the future delivery phase.
var sequence: int = 0
var attempt_id: int = -1
var source: ActorRef
var target: ActorRef
var definition: ActionDef
var start_tick: int = -1
var release_tick: int = -1
var end_tick: int = -1
var speed_bps: int = 0
var source_stats: StatBlock
var released: bool = false
var release_origin: Vector2 = Vector2.ZERO
var release_target: Vector2 = Vector2.ZERO


static func pending(p_source: ActorRef, p_target: ActorRef, def: ActionDef) -> ActionInstance:
	var item := ActionInstance.new()
	item.source = p_source.duplicate_ref()
	item.target = p_target.duplicate_ref()
	item.definition = def.duplicate_def()
	return item


func duplicate_instance() -> ActionInstance:
	var copy := ActionInstance.pending(source, target, definition)
	copy.sequence = sequence
	copy.attempt_id = attempt_id
	copy.start_tick = start_tick
	copy.release_tick = release_tick
	copy.end_tick = end_tick
	copy.speed_bps = speed_bps
	copy.source_stats = source_stats.duplicate_block() if source_stats != null else null
	copy.released = released
	copy.release_origin = release_origin
	copy.release_target = release_target
	return copy


## Single-impact identity (impact index 0). Delivery must consume it exactly once
## in this attempt; this string is not itself a damage authorization.
func impact_key() -> String:
	return "%d/%d/%d/0/%s" % [source.generation, attempt_id, sequence, target.label()]
