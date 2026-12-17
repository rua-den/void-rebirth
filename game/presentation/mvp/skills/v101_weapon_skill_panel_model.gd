class_name V101WeaponSkillPanelModel
extends RefCounted
## Detached display-only contract. The caller supplies an authoritative remaining
## tick count for the committed family. This model never runs or infers a clock.

const TICKS_PER_SECOND: int = 60
const UNAVAILABLE_TICKS: int = -1
const MAX_TICKS: int = ActionTiming.MAX_BASE_TICKS
const MAX_TITLE_LENGTH: int = 48
const MAX_DESCRIPTION_LENGTH: int = 156
enum State { REFERENCE_ONLY, UNAVAILABLE, READY, COOLING_DOWN }


class Row extends RefCounted:
	var family_id: StringName
	var title: String
	var normal_text: String
	var active_text: String
	var passive_text: String
	var base_cooldown_ticks: int = UNAVAILABLE_TICKS
	var live_state: State = State.REFERENCE_ONLY
	var remaining_ticks: int = UNAVAILABLE_TICKS

	func detached() -> Row:
		var copy := Row.new()
		copy.family_id = family_id
		copy.title = title
		copy.normal_text = normal_text
		copy.active_text = active_text
		copy.passive_text = passive_text
		copy.base_cooldown_ticks = base_cooldown_ticks
		copy.live_state = live_state
		copy.remaining_ticks = remaining_ticks
		return copy


class CooldownRead extends RefCounted:
	var family_id: StringName
	var remaining_ticks: int = UNAVAILABLE_TICKS


var _rows: Array[Row] = []


static func create(authored: Array[Row], equipped_family: StringName,
		clock: CooldownRead, diag: ValidationResult) -> V101WeaponSkillPanelModel:
	if authored.size() > V101ItemTemplate.TRIAL_FAMILIES.size() or (
			equipped_family != &"" and not V101ItemTemplate.TRIAL_FAMILIES.has(equipped_family)):
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "weapon_skill_panel", "selection",
			"Expected a bounded Base roster and a canonical committed family or none.")
		return null
	var by_family: Dictionary = {}
	for spec: Row in authored:
		if spec == null or not V101ItemTemplate.TRIAL_FAMILIES.has(spec.family_id):
			diag.add(ValidationResult.CODE_UNKNOWN_KIND, "weapon_skill_panel", "family", "Unknown Base family.")
			return null
		if by_family.has(spec.family_id):
			diag.add(ValidationResult.CODE_DUPLICATE_ID, "weapon_skill_panel", "family", "Duplicate Base family.")
			return null
		if (not _text_ok(spec.title, MAX_TITLE_LENGTH)
				or not _text_ok(spec.normal_text, MAX_DESCRIPTION_LENGTH)
				or not _text_ok(spec.active_text, MAX_DESCRIPTION_LENGTH)
				or not _text_ok(spec.passive_text, MAX_DESCRIPTION_LENGTH)
				or spec.base_cooldown_ticks < UNAVAILABLE_TICKS or spec.base_cooldown_ticks > MAX_TICKS):
			diag.add(ValidationResult.CODE_OUT_OF_RANGE, "weapon_skill_panel", String(spec.family_id),
				"Expected bounded plain authored text and a valid base cooldown or unavailable.")
			return null
		by_family[spec.family_id] = spec
	if not diag.is_valid():
		return null
	var snapshot := V101WeaponSkillPanelModel.new()
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		if not by_family.has(family):
			continue
		var row: Row = by_family[family].detached()
		row.live_state = State.REFERENCE_ONLY
		row.remaining_ticks = UNAVAILABLE_TICKS
		if family == equipped_family:
			row.live_state = State.UNAVAILABLE
			if (clock != null and clock.family_id == equipped_family
					and clock.remaining_ticks >= 0 and clock.remaining_ticks <= MAX_TICKS):
				row.remaining_ticks = clock.remaining_ticks
				row.live_state = State.READY if clock.remaining_ticks == 0 else State.COOLING_DOWN
		snapshot._rows.append(row)
	return snapshot


func rows() -> Array[Row]:
	var out: Array[Row] = []
	for row: Row in _rows:
		out.append(row.detached())
	return out


## Vietnamese neutral skill copy from the W2 authored roles. Numerical balance
## and binding availability are not repeated here; the caller supplies cooldowns.
static func authored_vi(base_ticks_by_family: Dictionary = {}) -> Array[Row]:
	return [
		_row(&"sword", "Kiếm", "Chém một mục tiêu trong tầm gần.",
			"Bổ kiếm xuống, gây sát thương vật lý.", "Tăng Công vật lý khi cầm kiếm.", base_ticks_by_family),
		_row(&"slingshot", "Ná", "Bắn thẳng, đạn dừng ở mục tiêu hợp lệ đầu tiên.",
			"Bắn ba mũi liên tiếp theo hướng ban đầu; mỗi mũi chạm một mục tiêu.",
			"Tăng tốc độ đánh khi cầm ná.", base_ticks_by_family),
		_row(&"wand", "Đũa phép", "Bắn phép bám theo mục tiêu đã khóa.",
			"Phóng một quả cầu gây sát thương phép.", "Tăng Công phép khi cầm đũa.", base_ticks_by_family),
		_row(&"gloves", "Găng tay", "Đấm về phía trước trong tầm gần.",
			"Đấm mạnh, cộng thêm sát thương theo STR.", "Tăng VIT và STR khi đeo găng.", base_ticks_by_family),
		_row(&"dagger", "Dao găm", "Chém từ trên xuống vào một mục tiêu.",
			"Chia tổng sát thương thành ba nhát cùng mục tiêu; dừng nếu mất mục tiêu.",
			"Tăng AGI khi cầm dao găm.", base_ticks_by_family),
	]


static func seconds_vi(ticks: int) -> String:
	if ticks < 0 or ticks > MAX_TICKS:
		return "Chưa có dữ liệu"
	var tenths := ceili(float(ticks) * 10.0 / float(TICKS_PER_SECOND))
	@warning_ignore("integer_division")
	var whole := tenths / 10
	var fraction := tenths % 10
	return "%d giây" % whole if fraction == 0 else "%d,%d giây" % [whole, fraction]


static func _row(id: StringName, title: String, normal: String, active: String, passive: String,
		ticks_by_family: Dictionary) -> Row:
	var row := Row.new()
	row.family_id = id
	row.title = title
	row.normal_text = normal
	row.active_text = active
	row.passive_text = passive
	var ticks: Variant = ticks_by_family.get(id)
	if typeof(ticks) == TYPE_INT and int(ticks) >= 0 and int(ticks) <= MAX_TICKS:
		row.base_cooldown_ticks = int(ticks)
	return row


static func _text_ok(value: String, maximum: int) -> bool:
	if value.strip_edges().is_empty() or value.length() > maximum:
		return false
	for i: int in value.length():
		var code := value.unicode_at(i)
		if code < 32 or code == 127:
			return false
	return true
