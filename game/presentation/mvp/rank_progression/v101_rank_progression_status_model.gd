class_name V101RankProgressionStatusModel
extends RefCounted
## Detached reader only. The application decides eligibility and provides a
## committed Foundation reading. No status from this model authorizes a command.

enum Reason { UNAVAILABLE, PENDING, LEVEL_INSUFFICIENT, EQUIPMENT_INCOMPATIBLE,
	ELIGIBLE, ALREADY_SPECIALIZED, RECOVERY_ONLY }
enum Foundation { UNKNOWN, NOT_CLEARED, PENDING_SAVE, DURABLE_CLEAR }

const MAX_X100: int = (1 << 53) - 1
const CODE_BAD_PROJECTION: StringName = &"invalid_rank_progression_projection"
const _CLASS_VI := {&"base": "Cơ bản", &"warrior": "Chiến binh", &"archer": "Cung thủ",
	&"wizard": "Pháp sư", &"brawler": "Đấu sĩ", &"assassin": "Sát thủ"}


class FoundationRead extends RefCounted:
	var character_id: StringName
	var state: Foundation = Foundation.UNKNOWN
	## Positive and no newer than the selected revision for a confirmed clear.
	## Nothing other than the trusted app may attest durability.
	var durable_revision: int = 0


class ReleaseRead extends RefCounted:
	var character_id: StringName
	var profile_revision: int = -1
	var amount_x100: int = -1


class Read extends RefCounted:
	var character_id: StringName
	var profile_revision: int = -1
	var class_id: StringName
	var rank_id: StringName
	var level: int = 0
	var reason: Reason = Reason.UNAVAILABLE
	var foundation: FoundationRead
	var reserve_x100: int = -1
	## Null means no authored/app-verified release projection, never known zero.
	var release: ReleaseRead


class Copy extends RefCounted:
	var character_line: String = "Chưa có thông tin nhân vật"
	var status_line: String = "Chưa xác nhận điều kiện"
	var foundation_line: String = "Foundation Boss: Chưa có kết quả đã lưu"
	var reserve_line: String = "EXP dự trữ: Chưa có dữ liệu"
	var release_line: String = "Chưa giải ngân"


var _class_id: StringName
var _rank_id: StringName
var _level: int = 0
var _reason: Reason = Reason.UNAVAILABLE
var _foundation: Foundation = Foundation.UNKNOWN
var _reserve_x100: int = -1
var _release_x100: int = -1


## selected_id/revision come from the current owner, not the projected read.
## An asynchronous/stale read is normal and displays nothing from that read.
static func create(selected_id: StringName, selected_revision: int, read: Read,
		diag: ValidationResult) -> V101RankProgressionStatusModel:
	var out := V101RankProgressionStatusModel.new()
	if (diag == null or not diag.is_valid() or read == null
			or not V101ItemTemplate.valid_id(selected_id) or not _is_safe(selected_revision)
			or read.character_id != selected_id or read.profile_revision != selected_revision):
		return out
	if read.reason == Reason.RECOVERY_ONLY:
		# A preserved/recovery-only profile may expose no safely decoded values.
		out._reason = Reason.RECOVERY_ONLY
		return out
	if (not _CLASS_VI.has(read.class_id) or (read.class_id == &"base") != (read.rank_id == &"base")
			or AttributeAllocation.earned_for(read.level, read.rank_id) < 0 or not _is_safe(read.reserve_x100)):
		diag.add(CODE_BAD_PROJECTION, "rank_progression", "character",
			"Expected canonical rank/class, legal level and exact x100 reserve.")
		return out
	out._class_id = read.class_id
	out._rank_id = read.rank_id
	out._level = read.level
	out._reserve_x100 = read.reserve_x100
	out._foundation = _foundation_for(read.foundation, selected_id, selected_revision)
	if not _reason_consistent(read, out._foundation):
		diag.add(CODE_BAD_PROJECTION, "rank_progression", "reason",
			"The app's reason contradicts the selected progression or Foundation reading.")
		return out
	out._reason = read.reason
	var release := read.release
	if (out._reason == Reason.ELIGIBLE and release != null and release.character_id == selected_id
			and release.profile_revision == selected_revision and _is_safe(release.amount_x100)
			and release.amount_x100 <= out._reserve_x100):
		out._release_x100 = release.amount_x100
	return out


func reason() -> Reason:
	return _reason


func copy_vi() -> Copy:
	var out := Copy.new()
	if _level > 0:
		var rank := "Base" if _rank_id == &"base" else "Hạng I"
		out.character_line = "Cấp %d · %s · %s" % [_level, rank, _CLASS_VI[_class_id]]
		out.reserve_line = "EXP dự trữ: " + _exp_vi(_reserve_x100)
	match _foundation:
		Foundation.NOT_CLEARED:
			out.foundation_line = "Foundation Boss: Chưa vượt qua"
		Foundation.PENDING_SAVE:
			out.foundation_line = "Foundation Boss: Chờ lưu kết quả"
		Foundation.DURABLE_CLEAR:
			out.foundation_line = "Foundation Boss: Đã thắng và đã lưu"
	match _reason:
		Reason.PENDING:
			match _foundation:
				Foundation.NOT_CLEARED: out.status_line = "Cần vượt qua Foundation Boss"
				Foundation.PENDING_SAVE: out.status_line = "Chờ lưu chiến thắng Foundation Boss"
				_: out.status_line = "Đang xác nhận điều kiện từ hồ sơ"
		Reason.LEVEL_INSUFFICIENT:
			out.status_line = "Chưa đạt cấp 30"
		Reason.EQUIPMENT_INCOMPATIBLE:
			out.status_line = "Có trang bị không phù hợp với nghề này"
		Reason.ELIGIBLE:
			out.status_line = "Đủ điều kiện chọn nghề"
		Reason.ALREADY_SPECIALIZED:
			out.status_line = "Đã chọn nghề Hạng I"
		Reason.RECOVERY_ONLY:
			out.status_line = "Hồ sơ ở chế độ khôi phục, chỉ xem"
	if _release_x100 >= 0:
		out.release_line = "Dự kiến giải ngân: " + _exp_vi(_release_x100)
	return out


static func _reason_consistent(read: Read, foundation: Foundation) -> bool:
	match read.reason:
		Reason.UNAVAILABLE, Reason.PENDING:
			return true
		Reason.LEVEL_INSUFFICIENT:
			return read.rank_id == &"base" and read.level < AttributeAllocation.BASE_CAP
		Reason.EQUIPMENT_INCOMPATIBLE, Reason.ELIGIBLE:
			return read.rank_id == &"base" and read.level == AttributeAllocation.BASE_CAP 				and foundation == Foundation.DURABLE_CLEAR
		Reason.ALREADY_SPECIALIZED:
			return read.rank_id == &"rank_1"
	return false


static func _foundation_for(read: FoundationRead, character: StringName, revision: int) -> Foundation:
	if read == null or read.character_id != character:
		return Foundation.UNKNOWN
	match read.state:
		Foundation.NOT_CLEARED, Foundation.PENDING_SAVE:
			return read.state if read.durable_revision == 0 else Foundation.UNKNOWN
		Foundation.DURABLE_CLEAR:
			if read.durable_revision > 0 and read.durable_revision <= revision:
				return Foundation.DURABLE_CLEAR
	return Foundation.UNKNOWN


static func _is_safe(value: int) -> bool:
	return value >= 0 and value <= MAX_X100


## Preserve exact hundredths at the full safe integer limit; no float rounding.
@warning_ignore("integer_division")
static func _exp_vi(value: int) -> String:
	var hundreds := ProgressionRecord.POINTS_X100_SCALE
	var digits := str(value / hundreds)
	var whole := ""
	for i: int in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			whole += "."
		whole += digits[i]
	var fraction := value % hundreds
	return whole + " EXP" if fraction == 0 else "%s,%02d EXP" % [whole, fraction]
