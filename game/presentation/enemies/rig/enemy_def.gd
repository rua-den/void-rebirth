class_name EnemyDef
extends RefCounted
## Authoring definition of one enemy scene. Only tools/visual/bake_enemy_scenes.gd uses it: `build()`
## creates the node tree, `pose()` poses it per clip and time, and the baker keys the animated
## joint properties into the AnimationPlayer. The game never runs a def; it instances the saved
## .tscn and samples its clips (EnemyAnimator).
##
## Axes: feet centre is the origin, +X forward, +Y down. A limb joint is drawn along its own +Y, so
## rotation 0 hangs straight down and a positive rotation swings the free end backward (-X).

const IDLE_LENGTH: float = 2.4
const WALK_LENGTH: float = 1.0

var root: EnemyRig
## Animated properties in track order: [node name, property].
var entries: Array[Array] = []
var _nodes: Dictionary[StringName, EnemyPart] = {}
var _rest: Dictionary[String, Variant] = {}


# --- overridden per enemy ----------------------------------------------------------------------------
func id() -> StringName:
	return &"grunt"


func scene_file() -> String:
	return String(id())


func build() -> EnemyRig:
	return null


## Clip descriptions: name, length (s), loop, keys per clip.
func clips() -> Array[Dictionary]:
	return []


## Writes the joint values of `clip` at time `t` seconds. Every animated joint starts at its rest value.
func pose(_clip: StringName, _t: float) -> void:
	pass


# --- builder helpers -----------------------------------------------------------------------------------
func start(p_id: StringName, node_name: String) -> EnemyRig:
	root = EnemyRig.new()
	root.name = node_name
	root.enemy_id = p_id
	return root


## Adds a joint. `anim` lists the animated properties: r rotation, p position, s scale.
func joint(parent: Node, node_name: String, at: Vector2 = Vector2.ZERO, anim: String = "r", behind: bool = false) -> EnemyPart:
	var part := EnemyPart.new()
	part.name = node_name
	part.position = at
	part.show_behind_parent = behind
	parent.add_child(part)
	_nodes[StringName(node_name)] = part
	if anim.contains("p"):
		entries.append([node_name, &"position"])
		_rest[node_name + ":position"] = at
	if anim.contains("r"):
		entries.append([node_name, &"rotation"])
		_rest[node_name + ":rotation"] = 0.0
	if anim.contains("s"):
		entries.append([node_name, &"scale"])
		_rest[node_name + ":scale"] = Vector2.ONE
	return part


func poly(parent: Node, node_name: String, at: Vector2, pts: PackedVector2Array, col: Color, rim: Color = Color(0, 0, 0, 0), anim: String = "r", behind: bool = false) -> EnemyPart:
	var part: EnemyPart = joint(parent, node_name, at, anim, behind)
	part.shape = EnemyPart.Shape.POLY
	part.points = pts
	part.color = col
	part.rim = rim
	return part


func limb(parent: Node, node_name: String, at: Vector2, length: float, w0: float, w1: float, col: Color, rim: Color = Color(0, 0, 0, 0), anim: String = "r", behind: bool = false) -> EnemyPart:
	var part: EnemyPart = joint(parent, node_name, at, anim, behind)
	part.shape = EnemyPart.Shape.LIMB
	part.length = length
	part.width = w0
	part.width_end = w1
	part.color = col
	part.rim = rim
	return part


func disc(parent: Node, node_name: String, at: Vector2, r: float, col: Color, rim: Color = Color(0, 0, 0, 0), anim: String = "r", behind: bool = false) -> EnemyPart:
	var part: EnemyPart = joint(parent, node_name, at, anim, behind)
	part.shape = EnemyPart.Shape.DISC
	part.radius = r
	part.color = col
	part.rim = rim
	return part


func eye(parent: Node, node_name: String, at: Vector2, r: float, grow: float = 0.0) -> EnemyPart:
	var part: EnemyPart = joint(parent, node_name, at, "")
	part.shape = EnemyPart.Shape.EYE
	part.radius = r
	part.color = VoidTokens.ENEMY_EYE
	part.hot = VoidTokens.ENEMY_ENRAGED
	part.enrage_grow = grow
	part.tone_exempt = true
	return part


func stroke(parent: Node, node_name: String, pts: PackedVector2Array, w: float, col: Color, anim: String = "", behind: bool = false) -> EnemyPart:
	var part: EnemyPart = joint(parent, node_name, Vector2.ZERO, anim, behind)
	part.shape = EnemyPart.Shape.LINE
	part.points = pts
	part.width = w
	part.color = col
	part.outlined = false
	return part


## Finalises the tree: foot joints and gait contract.
func finish(feet: Array[NodePath]) -> EnemyRig:
	root.foot_nodes = feet
	return root


func node(node_name: String) -> EnemyPart:
	return _nodes[StringName(node_name)]


func animated_nodes() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for entry: Array in entries:
		out.append(_nodes[StringName(entry[0])])
	return out


func track_path(entry: Array) -> NodePath:
	var n: Node2D = _nodes[StringName(entry[0])]
	return NodePath("%s:%s" % [root.get_path_to(n), entry[1]])


func reset_rest() -> void:
	for entry: Array in entries:
		_nodes[StringName(entry[0])].set(entry[1], _rest["%s:%s" % [entry[0], entry[1]]])


# --- pose helpers --------------------------------------------------------------------------------------
func rot(node_name: String, radians: float) -> void:
	_nodes[StringName(node_name)].rotation = radians


func move(node_name: String, to: Vector2) -> void:
	_nodes[StringName(node_name)].position = to


func scl(node_name: String, to: Vector2) -> void:
	_nodes[StringName(node_name)].scale = to


func rest_pos(node_name: String) -> Vector2:
	return _rest[node_name + ":position"]


func shift(node_name: String, by: Vector2) -> void:
	var n: EnemyPart = _nodes[StringName(node_name)]
	n.position = rest_pos(node_name) + by


## Joint rotation that points a limb (drawn along +Y) along the angle `a` (0 = +X, PI/2 = down).
static func along(a: float) -> float:
	return a - PI * 0.5


## Position of `node_name`'s origin relative to the rig (Body frame), from the current joint values.
func body_point(node_name: String) -> Vector2:
	var xf: Transform2D = Transform2D.IDENTITY
	var cursor: Node = _nodes[StringName(node_name)]
	while cursor != null and cursor != root:
		xf = (cursor as Node2D).transform * xf
		cursor = cursor.get_parent()
	return xf.origin


## World-frame rotation of a joint's parent chain (rig frame).
func chain_rotation(node_name: String) -> float:
	var total: float = 0.0
	var cursor: Node = _nodes[StringName(node_name)].get_parent()
	while cursor != null and cursor != root:
		total += (cursor as Node2D).rotation
		cursor = cursor.get_parent()
	return total


static func ik(hip: Vector2, target: Vector2, l1: float, l2: float, pref: Vector2) -> Vector2:
	var d: Vector2 = target - hip
	var dist: float = clampf(d.length(), absf(l1 - l2) + 0.05, l1 + l2 - 0.05)
	if d.length() < 0.001:
		d = Vector2(0.0, 1.0)
	var dir: Vector2 = d.normalized()
	var a: float = (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var h: float = sqrt(maxf(l1 * l1 - a * a, 0.0))
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var k1: Vector2 = hip + dir * a + perp * h
	var k2: Vector2 = hip + dir * a - perp * h
	return k1 if (k1 - hip).dot(pref) > (k2 - hip).dot(pref) else k2


## Two-bone leg IK in the rig frame: solves thigh + calf (+ foot kept flat) for an ankle `target`.
func leg(thigh: String, calf: String, foot: String, target: Vector2, pref: Vector2, foot_extra: float = 0.0) -> void:
	var t: EnemyPart = _nodes[StringName(thigh)]
	var c: EnemyPart = _nodes[StringName(calf)]
	var hip: Vector2 = body_point(thigh)
	var knee: Vector2 = ik(hip, target, t.length, c.length, pref)
	var d1: Vector2 = knee - hip
	var shin: Vector2 = target - knee
	var a1: float = atan2(-d1.x, d1.y)
	var a2: float = atan2(-shin.x, shin.y)
	var parent_rot: float = chain_rotation(thigh)
	t.rotation = a1 - parent_rot
	c.rotation = a2 - a1
	if foot != "":
		_nodes[StringName(foot)].rotation = -a2 + foot_extra


## Gait of leg i at walk phase (0..1): returns the ankle offset (x from stance centre, lift).
func gait(i: int, phase: float) -> Vector2:
	var c: float = root.cycle_length
	var d: float = root.duty
	var u: float = fposmod(phase + root.leg_phases[i], 1.0)
	if u < d:
		return Vector2(c * (d * 0.5 - u), 0.0)
	var v: float = (u - d) / (1.0 - d)
	var s: float = smoothstep(0.0, 1.0, v)
	return Vector2(c * d * (-0.5 + s), sin(PI * v) * root.lift)


static func env(t: float, fade_in: float, fade_out: float) -> float:
	return smoothstep(0.0, fade_in, t) * (1.0 - smoothstep(1.0 - fade_out, 1.0, t))


## Flat [x0, y0, x1, y1, ...] list to points.
static func pv(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, flat.size() - 1, 2):
		out.append(Vector2(float(flat[i]), float(flat[i + 1])))
	return out


## The same list shifted by `offset` and optionally scaled.
static func pvs(flat: Array, offset: Vector2, factor: float = 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, flat.size() - 1, 2):
		out.append(Vector2(float(flat[i]), float(flat[i + 1])) * factor + offset)
	return out


## Fixed (non-animated) chain of limbs through `pts` (relative to `parent`), tapering `widths`.
func chain(parent: Node, prefix: String, pts: Array[Vector2], widths: Array[float], col: Color, rim: Color) -> void:
	var cursor: Node = parent
	var prev_angle: float = 0.0
	for i in pts.size() - 1:
		var d: Vector2 = pts[i + 1] - pts[i]
		var angle: float = atan2(-d.x, d.y)
		var at: Vector2 = pts[i] if i == 0 else Vector2(0.0, (pts[i] - pts[i - 1]).length())
		var seg: EnemyPart = limb(cursor, "%s%d" % [prefix, i], at, d.length(), widths[i], widths[i + 1], col, rim, "")
		seg.rotation = angle - prev_angle
		prev_angle = angle
		cursor = seg
