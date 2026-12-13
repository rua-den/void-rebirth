extends RefCounted
## Test-only helpers for the V01/V02/V03 rig tests.

const DT: float = 1.0 / 60.0


static func make(class_id: StringName = &"warrior", display_scale: float = 2.0, generation: int = 1, actor_id: int = 1) -> PlayerRig:
	var rig := PlayerRig.new()
	rig.configure(ActorRef.create(generation, actor_id), class_id)
	rig.set_display_scale(display_scale)
	return rig


static func snapshot(rig: PlayerRig, at: Vector2) -> ActorSnapshot:
	return ActorSnapshot.create(rig.actor_ref, rig.class_id, &"", at, 100, 100, 150.0)


## Feeds one authoritative tick: position, then one presentation frame.
static func tick(rig: PlayerRig, at: Vector2) -> void:
	var n: int = int(rig.get_meta(&"tick", 0)) + 1
	rig.set_meta(&"tick", n)
	rig.observe_snapshot(snapshot(rig, at), rig.actor_ref.generation, n)
	rig._process(DT)


static func idle_frames(rig: PlayerRig, frames: int) -> void:
	for i: int in frames:
		var n: int = int(rig.get_meta(&"tick", 0)) + 1
		rig.set_meta(&"tick", n)
		rig._process(DT)


static func frames(rig: PlayerRig, seconds: float) -> void:
	var count: int = roundi(seconds / DT)
	for i: int in count:
		rig._process(DT)


static func ankle_world_x(rig: PlayerRig, side: String) -> float:
	var local: Vector2 = rig.rig_local(rig.anchor(StringName(side + "AnkleAnchor")))
	return rig.position.x + rig.scale.x * local.x


static func ankle_local(rig: PlayerRig, side: String) -> Vector2:
	return rig.rig_local(rig.anchor(StringName(side + "AnkleAnchor")))


## Cheap fingerprint of the articulated pose (joint rotations and pelvis position).
static func fingerprint(rig: PlayerRig) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for node: Node in rig.find_children("*", "Node2D", true, false):
		var n2: Node2D = node as Node2D
		out.append(n2.rotation)
		out.append(n2.position.x)
		out.append(n2.position.y)
	return out
