class_name EnvironmentDepth
extends RefCounted
## Visual-only foot-Y depth ordering for environment props (V05-T02). Larger foot Y draws later
## (nearer the viewer). This only orders drawing; it never reads or writes simulation positions,
## colliders or actor state. Props are placed outside the playfield or are flat decals, so the
## order is only relevant between props. If a host wants an actor-vs-prop sort it can give both
## `z_for_foot()` values on a shared parent; the arena does not do that today.

const _Z_LIMIT: int = 4000


## Sort key for a foot Y in presentation-local units (clamped, so far-off values stay valid).
static func sort_key(foot_y: float) -> int:
	return clampi(roundi(foot_y), -_Z_LIMIT, _Z_LIMIT)


## Z index for a canvas item whose feet are at foot_y; base_z lets a layer sit above/below others.
static func z_for_foot(foot_y: float, base_z: int = 0) -> int:
	return clampi(base_z + sort_key(foot_y), RenderingServer.CANVAS_ITEM_Z_MIN, RenderingServer.CANVAS_ITEM_Z_MAX)


static func apply_foot_depth(item: CanvasItem, foot_y: float, base_z: int = 0) -> void:
	item.z_index = z_for_foot(foot_y, base_z)


## Stable in-place ordering: foot Y ascending, then foot X, then seed.
static func sort_props(list: Array[EnvironmentLayout.Prop]) -> void:
	list.sort_custom(_before)


static func _before(a: EnvironmentLayout.Prop, b: EnvironmentLayout.Prop) -> bool:
	if not is_equal_approx(a.foot.y, b.foot.y):
		return a.foot.y < b.foot.y
	if not is_equal_approx(a.foot.x, b.foot.x):
		return a.foot.x < b.foot.x
	return a.seed_value < b.seed_value
