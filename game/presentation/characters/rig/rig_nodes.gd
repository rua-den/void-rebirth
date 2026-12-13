class_name RigNodes
extends RefCounted
## Typed handles to the joints and glyphs of a rig scene, bound by node name, plus the fixed list of
## animated properties (the tracks every rig animation keys).

const IDX_PELVIS_X: int = 0
const IDX_PELVIS_Y: int = 1
const IDX_TORSO: int = 2
const IDX_NECK: int = 3
const VALUE_COUNT: int = 19

var root: Node2D
var pelvis: Node2D
var torso: Node2D
var neck: Node2D
var weapon_anchor: Node2D
var thigh: Dictionary[StringName, Node2D] = {}
var calf: Dictionary[StringName, Node2D] = {}
var foot: Dictionary[StringName, Node2D] = {}
var upper: Dictionary[StringName, Node2D] = {}
var fore: Dictionary[StringName, Node2D] = {}
var mantle: RigCapeGlyph
var helmet: RigHelmetGlyph
var weapon: RigWeaponGlyph
var trinket: RigTrinketGlyph
var fx: RigFxGlyph
var armor: Array[RigArmorGlyph] = []
var feet: Array[RigFootGlyph] = []


static func bind(p_root: Node2D) -> RigNodes:
	var n := RigNodes.new()
	n.root = p_root
	n.pelvis = _find(p_root, "Pelvis")
	n.torso = _find(p_root, "Torso")
	n.neck = _find(p_root, "NeckAnchor")
	n.weapon_anchor = _find(p_root, "WeaponAnchor")
	for side: StringName in [&"Back", &"Front"]:
		var s: String = String(side)
		n.thigh[side] = _find(p_root, s + "Thigh")
		n.calf[side] = _find(p_root, s + "Calf")
		n.foot[side] = _find(p_root, s + "Foot")
		n.upper[side] = _find(p_root, s + "UpperArm")
		n.fore[side] = _find(p_root, s + "Forearm")
	n.mantle = _find(p_root, "Mantle") as RigCapeGlyph
	n.helmet = _find(p_root, "HelmetGear") as RigHelmetGlyph
	n.weapon = _find(p_root, "WeaponGear") as RigWeaponGlyph
	n.trinket = _find(p_root, "TrinketGear") as RigTrinketGlyph
	n.fx = _find(p_root, "Fx") as RigFxGlyph
	for node: Node in p_root.find_children("*", "Node2D", true, false):
		if node is RigArmorGlyph:
			n.armor.append(node)
		elif node is RigFootGlyph:
			n.feet.append(node)
	return n


static func _find(p_root: Node, node_name: String) -> Node2D:
	return p_root.find_child(node_name, true, false) as Node2D


func is_complete() -> bool:
	return pelvis != null and torso != null and neck != null and weapon_anchor != null and mantle != null \
		and helmet != null and weapon != null and trinket != null and fx != null \
		and thigh.size() == 2 and calf.size() == 2 and foot.size() == 2 and upper.size() == 2 and fore.size() == 2 \
		and not thigh.values().has(null) and not calf.values().has(null) and not foot.values().has(null) \
		and not upper.values().has(null) and not fore.values().has(null)


## Animated properties in value order: [node, property, is_vector2].
func entries() -> Array[Array]:
	var list: Array[Array] = [
		[pelvis, &"position", true], [torso, &"rotation", false], [neck, &"rotation", false],
	]
	for side: StringName in [&"Back", &"Front"]:
		list.append([thigh[side], &"rotation", false])
		list.append([calf[side], &"rotation", false])
		list.append([foot[side], &"rotation", false])
	for side: StringName in [&"Back", &"Front"]:
		list.append([upper[side], &"position", true])
		list.append([upper[side], &"rotation", false])
		list.append([fore[side], &"rotation", false])
	list.append([weapon_anchor, &"rotation", false])
	return list


func track_path(entry: Array) -> NodePath:
	return NodePath("%s:%s" % [root.get_path_to(entry[0]), entry[1]])


func read_values() -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for entry: Array in entries():
		var value: Variant = entry[0].get(entry[1])
		if entry[2]:
			out.append(value.x)
			out.append(value.y)
		else:
			out.append(value)
	return out


func write_values(values: PackedFloat64Array) -> void:
	var i: int = 0
	for entry: Array in entries():
		if entry[2]:
			entry[0].set(entry[1], Vector2(values[i], values[i + 1]))
			i += 2
		else:
			entry[0].set(entry[1], values[i])
			i += 1
