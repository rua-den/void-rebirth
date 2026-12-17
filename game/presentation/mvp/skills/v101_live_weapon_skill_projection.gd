class_name V101LiveWeaponSkillProjection
extends RefCounted
## Read-only adapter. Only a fresh facade read may create the captured sample.
## Matching a later display header never assigns its identity to older numbers.

const Model = preload("res://game/presentation/mvp/skills/v101_weapon_skill_panel_model.gd")
const _COMBAT_PASSIVE_STAT: Dictionary[StringName, StringName] = {
	&"sword": StatRegistry.PHYSICAL_ATK, &"wand": StatRegistry.MAGIC_ATK, &"slingshot": StatRegistry.ATTACK_SPEED,
}
const _PRIMARY_PASSIVE_IDS := {&"gloves": [AttributeAllocation.VIT, AttributeAllocation.STR],
	&"dagger": [AttributeAllocation.AGI]}


class Scope extends RefCounted:
	var generation: int
	var attempt: int
	var equip_epoch: int
	var tick: int
	var family: StringName

	func same(other: Scope) -> bool:
		return (other != null and generation == other.generation and attempt == other.attempt
			and equip_epoch == other.equip_epoch and tick == other.tick and family == other.family)

	func panel_revision() -> int:
		# Runtime's first committed equipment epoch is zero. The reusable panel
		# reserves zero as 'no scope', so use the same positive encoding on both
		# the current scope and the independently captured source scope.
		return equip_epoch + 1


class CapturedRead extends RefCounted:
	var _scope: Scope
	var _action_id: StringName
	var _remaining_ticks: int
	var _ready: bool

	func matches(scope: Scope, raw_status: Variant, action: StringName) -> bool:
		if (_scope == null or not _scope.same(scope) or action == &"" or _action_id != action
				or not raw_status is Dictionary):
			return false
		return (V101LiveWeaponSkillProjection._family(raw_status.get("family")) == _scope.family
			and V101LiveWeaponSkillProjection._id(raw_status.get("action_id")) == _action_id
			and typeof(raw_status.get("remaining_ticks")) == TYPE_INT
			and int(raw_status["remaining_ticks"]) == _remaining_ticks
			and typeof(raw_status.get("ready")) == TYPE_BOOL and raw_status["ready"] == _ready)

	func panel_clock() -> Model.CooldownRead:
		var out := Model.CooldownRead.new()
		out.family_id = _scope.family
		out.attempt_id = _scope.attempt
		out.equip_revision = _scope.panel_revision()
		out.remaining_ticks = _remaining_ticks
		return out


var _rows: Array[Model.Row] = []
var _expected_active: Dictionary[StringName, StringName] = {}
var _cached: V101WeaponSkillPanelModel
var _last_render_key: Array = []


static func create(diag: ValidationResult) -> V101LiveWeaponSkillProjection:
	var out := V101LiveWeaponSkillProjection.new()
	var base_ticks: Dictionary = {}
	if diag == null or not diag.is_valid():
		return null
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var normal := V101W2BaseWeaponContent.normal_action(family, diag)
		var active := V101W2BaseWeaponContent.active_spec(family, diag)
		var bound := V101W2PlaytestPolicy.actions_for_family(family, diag)
		var passive := V101W2BaseWeaponContent.equipped_passive(family, diag)
		if (normal == null or active == null or passive == null or not diag.is_valid()
				or bound.size() != 2 or bound[0].action_id != normal.action_id
				or bound[1].action_id != active.action_id or bound[1].cooldown_ticks != active.cooldown_ticks
				or active.cooldown_ticks < 1 or active.cooldown_ticks > Model.MAX_TICKS
				or not _matches_standalone_passive(family, passive, diag)):
			if diag.is_valid():
				diag.add(ValidationResult.CODE_UNKNOWN_KIND, "live_weapon_skill_panel", String(family),
					"Current authored actions/passive are not representable by the reviewed reference copy.")
			return null
		out._expected_active[family] = active.action_id
		base_ticks[family] = active.cooldown_ticks
	out._rows = Model.authored_vi(base_ticks)
	return out


## This method is called when the app receives an actual facade snapshot, not
## when a display is rebuilt from existing header fields or an optional cache.
static func capture(official_model: Dictionary) -> CapturedRead:
	if not _usable_clock(official_model):
		return null
	var scope := _read_scope(official_model)
	var raw: Variant = official_model.get("w2_weapon_active")
	if scope == null or not raw is Dictionary:
		return null
	if (_family(raw.get("family")) != scope.family or typeof(raw.get("remaining_ticks")) != TYPE_INT
			or typeof(raw.get("ready")) != TYPE_BOOL):
		return null
	var action := _id(raw.get("action_id"))
	var ticks: int = raw["remaining_ticks"]
	var ready: bool = raw["ready"]
	if action == &"" or ticks < 0 or ticks > Model.MAX_TICKS or ready != (ticks == 0):
		# Host can block use at zero (e.g. no valid target). Do not turn it into
		# 'Ready' simply because the cooldown lane is empty.
		return null
	var sample := CapturedRead.new()
	sample._scope = scope
	sample._action_id = action
	sample._remaining_ticks = ticks
	sample._ready = ready
	return sample


func present(current: Dictionary, sample: CapturedRead, diag: ValidationResult) -> V101WeaponSkillPanelModel:
	if diag == null or not diag.is_valid() or not _is_w2_run(current):
		return null
	var family := _family(current.get("weapon_family"))
	var scope := _read_scope(current)
	var clock: Model.CooldownRead
	if (_usable_clock(current) and scope != null and sample != null
			and sample.matches(scope, current.get("w2_weapon_active"), _expected_active.get(family, &""))):
		clock = sample.panel_clock()
	var ticks := int(clock.remaining_ticks) if clock != null else Model.UNAVAILABLE_TICKS
	# Do not rerun the expensive authored text shaping when only a validated
	# timestamp changed or the frame remains in the same visible state.
	var key := [family, ticks]
	if _cached != null and _last_render_key == key:
		return _cached
	var attempt := int(scope.attempt) if scope != null else 0
	var revision := scope.panel_revision() if scope != null else 0
	var view := Model.create(_rows, family, clock, diag, attempt, revision)
	if view != null:
		_cached = view
		_last_render_key = key
	return view


static func _read_scope(model: Dictionary) -> Scope:
	var raw: Variant = model.get("w2_panel_scope")
	if not _is_w2_run(model) or not raw is Dictionary:
		return null
	for field: String in ["generation", "attempt_id", "live_weapon_epoch", "tick"]:
		if typeof(model.get(field)) != TYPE_INT:
			return null
	for field: String in ["generation", "attempt", "equip_revision"]:
		if typeof(raw.get(field)) != TYPE_INT:
			return null
	var family := _family(model.get("weapon_family"))
	if (family == &"" or _family(raw.get("family")) != family or int(raw.generation) < 1
			or int(raw.attempt) < 1 or int(raw.equip_revision) < 0 or int(model.tick) < 0
			or int(raw.equip_revision) >= SaveWireNumbers.MAX_SAFE_INTEGER
			or int(raw.generation) != int(model.generation) or int(raw.attempt) != int(model.attempt_id)
			or int(raw.equip_revision) != int(model.live_weapon_epoch)):
		return null
	var out := Scope.new()
	out.generation = raw.generation
	out.attempt = raw.attempt
	out.equip_epoch = raw.equip_revision
	out.tick = model.tick
	out.family = family
	return out


static func _usable_clock(model: Dictionary) -> bool:
	return (_is_w2_run(model) and model.get("run_phase") == "WAVE"
		and typeof(model.get("paused")) == TYPE_BOOL and not model["paused"]
		and typeof(model.get("presentation_paused")) == TYPE_BOOL and not model["presentation_paused"])


static func _is_w2_run(model: Dictionary) -> bool:
	return typeof(model.get("w2_playtest")) == TYPE_BOOL and model["w2_playtest"] and model.get("app_state") == "RUNNING"


static func _id(raw: Variant) -> StringName:
	return StringName(raw) if raw is String or raw is StringName else &""


static func _family(raw: Variant) -> StringName:
	var key := _id(raw)
	return key if V101ItemTemplate.TRIAL_FAMILIES.has(key) else &""


static func _matches_standalone_passive(family: StringName, passive: V101W2BaseWeaponContent.EquippedPassive,
		diag: ValidationResult) -> bool:
	var terms := passive.primary_rows()
	var resolved := V101W2BaseWeaponContent.resolve_equipped_passive(family, AttributeAllocation.new(), diag)
	if resolved == null or resolved.family_id() != family or resolved.source_id() != passive.source_id():
		return false
	var combat := resolved.combat_rows()
	# The locked prose describes either one combat stat or the known primary
	# stats. Do not silently omit new mixed effects if these authoring groups change.
	if _COMBAT_PASSIVE_STAT.has(family):
		return terms.is_empty() and combat.size() == 1 and combat[0].stat_id == _COMBAT_PASSIVE_STAT[family] and combat[0].value > 0
	var expected: Array = _PRIMARY_PASSIVE_IDS.get(family, [])
	if not combat.is_empty() or terms.size() != expected.size() or expected.is_empty():
		return false
	var seen: Dictionary = {}
	for term: V101W2BaseWeaponContent.PrimaryPercent in terms:
		if not expected.has(term.attribute_id) or seen.has(term.attribute_id) or term.basis_points <= 0:
			return false
		seen[term.attribute_id] = true
	return true
