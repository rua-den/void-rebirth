extends Translation
## English source labels stay intact so changing locale keeps focus and live model state.
## For formatted HUD labels, translate complete phrases between values, preserving numbers.
static var _vi: Translation
var _words := {}
var _parts := RegEx.create_from_string("[A-Za-z]+(?:[ -][A-Za-z]+)*")

static func apply(choice: int) -> void:
	if _vi == null:
		_vi = load("res://game/presentation/ui/shared/vietnamese.gd").new()
		TranslationServer.add_translation(_vi)
	var target := "vi" if choice == 1 else "en"
	if TranslationServer.get_locale() != target:
		TranslationServer.set_locale(target)


func _init() -> void:
	locale = "vi"
	for row: String in MESSAGES.split("\n", false):
		var key := row.get_slice("|", 0)
		var value := row.get_slice("|", 1)
		_words[key.to_upper()] = value.to_upper()
		_words[key.to_lower()] = value.to_lower()
		_words[key] = value
		if key.contains("%"):
			_add_format(key, value)
	# Prefer the most specific post-formatted phrase (OPEN CHEST 2, not OPEN %s).
	for entries: Array in _formats.values():
		entries.sort_custom(func(a: Array, b: Array) -> bool:
			return a[2] > b[2] if a[2] != b[2] else a[3] < b[3])


# Labels and tooltips often reach TranslationServer after formatting. Match their
# full sentence before translating fragments so word order and units can change.
var _formats := {}
var _placeholder := RegEx.create_from_string("%(?:[+0-9.]*[dfs]|%)")
var _argument := RegEx.create_from_string("%[+0-9.]*[dfs]")
var _ascii := RegEx.create_from_string("[A-Za-z]")


func _add_format(key: String, value: String) -> void:
	var pattern := "^"
	var cursor := 0
	for field: RegExMatch in _placeholder.search_all(key):
		pattern += "\\Q" + key.substr(cursor, field.get_start() - cursor) + "\\E"
		match field.get_string().right(1):
			"%": pattern += "%"
			"s": pattern += "([^·,;]*?)" if field.get_start() == 0 else "([^·]*?)"
			"d": pattern += "([+-]?[0-9]+)"
			_: pattern += "([+-]?[0-9.]+)"
		cursor = field.get_end()
	if cursor == 0:
		return
	pattern += "\\Q" + key.substr(cursor) + "\\E$"
	var bucket := "" if key.begins_with("%") else key.left(1)
	if not _formats.has(bucket):
		_formats[bucket] = []
	var specificity := _placeholder.sub(key, "", true).length()
	_formats[bucket].append([RegEx.create_from_string(pattern), _format_output(value), specificity, _formats[bucket].size()])


func _format_output(value: String) -> String:
	# Captures already have their sign, padding and precision.
	return _argument.sub(value, "%s", true)


func _translate(source: String, depth: int) -> String:
	if _words.has(source):
		return _words[source]
	if (source.contains("_") and not source.contains(" ")) or depth >= 6 or not _ascii.search(source):
		return source
	if source.contains("\n"):
		var lines := source.split("\n")
		for index: int in lines.size():
			lines[index] = _translate(lines[index], depth + 1)
		return "\n".join(lines)
	for bucket: String in [source.left(1), ""]:
		for entry: Array in _formats.get(bucket, []):
			var hit: RegExMatch = entry[0].search(source)
			if hit:
				var args := []
				for i in range(1, hit.get_group_count() + 1):
					args.append(_translate(hit.get_string(i), depth + 1))
				return entry[1] % args
	for separator: String in ["   /   ", "  ·  ", " · ", "  ", " → ", ": ", " | ", "; ", ", ", " and "]:
		if source.contains(separator):
			var fields := source.split(separator)
			for i in fields.size():
				fields[i] = _translate(fields[i], depth + 1)
			return (" và " if separator == " and " else separator).join(fields)
	var result := ""
	var cursor := 0
	for part: RegExMatch in _parts.search_all(source):
		var token := part.get_string()
		var replacement: String = _words.get(token, _words.get(token.to_lower(), token))
		result += source.substr(cursor, part.get_start() - cursor) + replacement
		cursor = part.get_end()
	return (result + source.substr(cursor)).replace("Cấp.", "Cấp ").replace("cấp.", "cấp ").replace("CẤP.", "CẤP ")


func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var source := String(src_message)
	var localized := _translate(source, 0)
	return &"" if source == localized else StringName(localized)


const MESSAGES := """
Skill preview|Xem trước chiêu
Illustration only · Click to replay|Minh họa · Nhấn để xem lại
Replay|Xem lại
Preview locked|Xem trước kỹ năng khóa
Guide|Hướng dẫn
Replay tips|Xem lại hướng dẫn
Choose Rank I Class|Chọn nghề bậc I
Open Pack and equip a supplied Base trial weapon.|Mở túi và trang bị một vũ khí thử nghiệm cơ bản.
Open Pack and equip your class trial weapon.|Mở túi và trang bị vũ khí thử nghiệm của nghề.
Open Pack and equip a Sword or Wand.|Mở túi và trang bị kiếm hoặc đũa phép.
Tier I|Bậc I
Tier II|Bậc II
Tier III|Bậc III
Tier III +|Bậc III +
Tier IV|Bậc IV
Tier V|Bậc V
Tier II +|Từ bậc II
Starter|Khởi đầu
Different slot|Khác vị trí
Swap weapons in battle.|Trong trận, hãy đổi sang vũ khí khác.
Protected from salvage|Không thể phân giải
Settings|Cài đặt
Language|Ngôn ngữ
Master|Âm lượng chung
Music|Nhạc nền
Effects|Hiệu ứng
Mute all sound|Tắt mọi âm thanh
Reduced effects|Giảm hiệu ứng
Fewer lights and no camera shake.|Giảm ánh sáng và tắt rung màn hình.
Fewer lights and no camera shake. On by launch option.|Giảm ánh sáng và tắt rung theo tùy chọn khởi động.
Combat & Display|Chiến đấu và hiển thị
Animated enemies (R01)|Hoạt ảnh quái mới (R01)
Use new animations for the eight supported enemies and bosses.|Dùng hoạt ảnh mới cho 8 loại quái và trùm.
High-detail enemies|Quái rõ nét
Use sharper artwork for supported enemies, even with new animations on.|Hiển thị hình rõ nét hơn cho quái được hỗ trợ, kể cả khi bật hoạt ảnh mới.
Show floor items|Hiện đồ rơi
Hide individual drops and keep Pick Up All.|Ẩn đồ trên sân, vẫn có thể nhặt tất cả.
Show FPS|Hiện FPS
Show frames per second above the Pack in combat.|Hiện tốc độ khung hình phía trên túi đồ khi chiến đấu.
Show kill streak|Hiện chuỗi hạ gục
Show the consecutive kill counter during combat.|Đếm số quái bị hạ liên tiếp trong trận.
Open Logs|Mở nhật ký
Settings: sound, enemies and combat HUD|Cài đặt âm thanh, quái và giao diện chiến đấu
Auto pickup|Tự nhặt đồ
Loot|Đồ rơi
All qualities|Mọi phẩm chất
Silver +|Bạc trở lên
All slots|Mọi vị trí
All tiers|Mọi bậc
Tier|Bậc
Unmatched gear stays on the floor. Pick Up All ignores filters.|Đồ ngoài bộ lọc vẫn nằm trên sân. Nhặt tất cả bỏ qua bộ lọc.
Reset|Đặt lại
On|Bật
Off|Tắt
Close|Đóng
Start|Bắt đầu
Auto Run|Tự chạy
Auto Run Settings|Cài đặt tự chạy
Quit|Thoát
Save|Lưu
Cancel|Hủy
Confirm|Xác nhận
Continue|Tiếp tục
Stay|Ở lại
Back|Quay lại
Resume|Tiếp tục
Pause Farm when Pack fills|Tạm dừng Farm khi túi đầy
Finish the current Farm wave before pausing. Make room in the Pack, then resume.|Hoàn thành đợt Farm hiện tại rồi tạm dừng. Dọn chỗ trong túi rồi tiếp tục.
Farm paused after a full Pack|Đã tạm dừng Farm vì túi đầy
Farm paused after a full Pack. Return to Normal to make room.|Đã tạm dừng Farm vì túi đầy. Quay lại trận để dọn túi.
Lower the speed, then return to Normal to make room in the Pack.|Giảm tốc độ rồi quay lại trận để dọn túi.
Make room in the Pack before resuming.|Dọn chỗ trong túi trước khi tiếp tục.
Saving the completed Farm wave.|Đang lưu đợt Farm vừa hoàn thành.
Could not save the Farm wave. Press Resume to retry.|Chưa lưu được đợt Farm. Bấm Tiếp tục để thử lưu lại.
Pause|Tạm dừng
Paused|Tạm dừng
Retry|Thử lại
Retry save|Lưu lại
Leave|Rời trận
Stop|Dừng
Return to Menu|Về trình đơn
Return to menu|Về trình đơn
Retry this wave|Thử lại đợt này
Stop, save and return to the menu|Dừng, lưu và về trình đơn
Leave the run|Rời trận
Experience|Kinh nghiệm
Hostiles|Kẻ địch
Kill streak|Hạ liên tiếp
Wave|Đợt
Waves|Đợt
Next Wave|Đợt tiếp
Boss|Trùm
Boss cleared|Đã hạ trùm
Defeat|Đánh bại
Victory|Chiến thắng
Cleared|Đã vượt
Failed|Thất bại
Level|Cấp
Lv|Cấp
Reach|Đạt
Reach Lv|Đạt cấp
Reach Rank I|Đạt bậc I
Defeat Hollow Warden|Hạ Hộ Vệ Hư Không
Defeat Mire Matron|Hạ Mẫu Chúa Đầm Lầy
Defeat Quarry Colossus|Hạ Khổng Lồ Mỏ Đá
Defeat Ember Khan|Hạ Hãn Vương Tàn Lửa
Defeat Abbess of Tides|Hạ Tu Viện Trưởng Thủy Triều
Defeat Gearwright|Hạ Thợ Máy
Defeat Weeping Stag|Hạ Hươu Than Khóc
Defeat Herald of the Void|Hạ Sứ Giả Hư Không
Ashen Outskirts|Ngoại ô tro tàn
Hollow Marsh|Đầm lầy hoang
Bone Quarry|Mỏ đá hài cốt
Cinder Steppe|Thảo nguyên tro
Drowned Abbey|Tu viện chìm
Rust Labyrinth|Mê cung sắt gỉ
Pale Canopy|Tán rừng nhợt
Void Threshold|Ngưỡng hư không
Hollow Warden|Hộ Vệ Hư Không
Mire Matron|Mẫu Chúa Đầm Lầy
Quarry Colossus|Khổng Lồ Mỏ Đá
Ember Khan|Hãn Vương Tàn Lửa
Abbess of Tides|Tu Viện Trưởng Thủy Triều
Gearwright|Thợ Máy
Weeping Stag|Hươu Than Khóc
Herald of the Void|Sứ Giả Hư Không
Bootprints turn back at the Warden’s arch.|Dấu chân quay đầu trước cổng Hộ Vệ.
World|Thế giới
Playable|Có thể chơi
Conquest|Chinh phục
Farm|Cày đồ
Rift|Khe nứt
Bounties|Nhiệm vụ
Tactics|Chiến thuật
Codex|Sổ tay
Areas|Khu vực
Area|Khu vực
Enemies|Quái
Gear|Trang bị
Titles|Danh hiệu
Auto-salvage|Tự phân giải
Wear title|Gắn danh hiệu
Clear title|Gỡ danh hiệu
Pin as next goal|Ghim mục tiêu
Unpin|Bỏ ghim
Enable for this character|Bật cho nhân vật
Disable for this character|Tắt cho nhân vật
While you were away|Khi bạn vắng mặt
Rewards|Phần thưởng
Claim|Nhận
Claimed|Đã nhận
Shop|Cửa hàng
Merchant|Thương nhân
Buy|Mua
Sell|Bán
Character|Nhân vật
Base|Cơ bản
Base characters|Nhân vật cơ bản
Rank I Character|Nhân vật bậc I
Choose profession|Chọn nghề
Profile unavailable|Không có hồ sơ
No save file found; started a new profile.|Đã tạo hồ sơ mới.
Dismiss tips|Ẩn gợi ý
Attributes|Thuộc tính
Stats|Chỉ số
Strength|Sức mạnh
Agility|Nhanh nhẹn
Vitality|Thể lực
Intellect|Trí tuệ
Physical Atk|Công vật lý
Magic Atk|Công phép
Physical Def|Thủ vật lý
Magic Def|Thủ phép
P ATK|Công
M ATK|Phép
P DEF|Thủ
M DEF|Kháng
HP|Máu
Attack speed|Tốc đánh
Critical chance|Tỉ lệ chí mạng
XP to go|KN còn thiếu
Mastery XP to go|KN tinh thông còn thiếu
of|trên
Farm cycles measured|vòng đã đo
In menu|Trong trình đơn
Pack|Túi
Pack & Equipment|Túi đồ và trang bị
Open Pack|Mở túi
Close Pack|Đóng túi
Shared Stash|Kho chung
Pack full|Túi đầy
Pack full. Drops stay on the floor.|Túi đầy. Đồ rơi vẫn nằm trên sân.
Pack is full. Free a slot to unequip.|Túi đầy. Cần ô trống để tháo đồ.
Pick Up All|Nhặt tất cả
On the floor|Trên sân
Oldest lost|Món cũ đã mất
Selected|Đã chọn
Equipped|Đang mặc
TRY ON|MẶC THỬ
SHOW EQUIPPED|XEM ĐỒ ĐANG MẶC
PREVIEW ONLY|ĐANG MẶC THỬ
Equipped Weapon|Vũ khí đang dùng
Empty slot|Ô trống
Empty|Trống
Equip|Trang bị
Unequip|Tháo
Swap|Đổi
Swap after the current action.|Đổi sau hành động hiện tại.
Equip a weapon in the Pack to start.|Mở túi và trang bị vũ khí để bắt đầu.
No weapon equipped|Chưa có vũ khí
Weapon swapped.|Đã đổi vũ khí.
Equipment updated|Đã cập nhật trang bị
Equip in the empty slot.|Trang bị vào ô trống.
Replace equipped gear and return it to Pack.|Đổi trang bị và đưa món cũ về túi.
This character cannot use that item.|Nhân vật này không thể dùng món đó.
Use arrows to choose a slot. Enter to place. Escape to cancel.|Nhấn phím mũi tên để chọn ô, Enter để đặt, Esc để hủy.
Move|Di chuyển
Store|Cất
Take|Lấy
View|Xem
Changes|Thay đổi
Rolls|Chỉ số
Details…|Chi tiết…
Enhance…|Cường hóa…
Enhance|Cường hóa
Lock|Khóa
Unlock|Mở khóa
Locked|Đã khóa
Unlocked|Mở khóa
Score|Điểm
Not enough gold or cogs.|Thiếu vàng hoặc bánh răng.
Where to find|Nơi tìm
Back to Pack|Về túi
Salvage|Phân giải
Salvaged|Đã phân giải
Salvage for Gold and Cogs.|Phân giải để nhận vàng và bánh răng.
Confirm salvage|Xác nhận phân giải
Gold|Vàng
Cogs|Bánh răng
Silver|Bạc
Bronze|Đồng
Weapon|Vũ khí
Helmet|Mũ
Chest|Áo
Chest Armor|Giáp ngực
Pants|Quần
Gloves|Găng
Boots|Giày
Necklace|Dây chuyền
Ring|Nhẫn
Sword|Kiếm
Wand|Đũa phép
Slingshot|Ná
Dagger|Dao găm
Saber|Đao
Hammer|Búa
Claws|Vuốt
Knuckle Dusters|Tay gấu
Crossbow|Nỏ
Bow|Cung
Dual Blades|Song đao
Rod|Trượng
Spellbook|Sách phép
Curved Sword|Kiếm cong
Skill Tree|Cây kỹ năng
Skill Tree Preview|Xem cây kỹ năng
Skill Build|Bộ kỹ năng
Bag|Túi đồ
Stash|Kho chung
Skills|Kỹ năng
Skill Loadout|Bộ kỹ năng
Apply|Áp dụng
Edit|Chỉnh sửa
Editing|Đang chỉnh sửa
Learned passives apply automatically.|Kỹ năng bị động đã học tự áp dụng.
Drag or select a learned active, then choose a slot.|Kéo hoặc chọn kỹ năng chủ động đã học, rồi chọn ô.
Lv.30 → 31 · Learn your first active at Lv.31 for 1 SP.|Cấp 30 → 31 · Học kỹ năng chủ động đầu tiên ở cấp 31 với 1 điểm kỹ năng.
Auto-cast order: slot 1, slot 2, weapon skill.|Thứ tự tự thi triển: ô 1, ô 2, kỹ năng vũ khí.
Clear Slot 1. If Slot 2 is filled, it moves up to Slot 1.|Gỡ kỹ năng ở ô 1. Kỹ năng ở ô 2 sẽ chuyển lên ô 1.
Clear Slot 2.|Gỡ kỹ năng ở ô 2.
Slot 3 · Rank II|Ô 3 · Bậc II
Slot 4 · Rank III|Ô 4 · Bậc III
Weapon skill · %s|Kỹ năng vũ khí · %s
The saved build changed. Edit again to update the loadout.|Bộ kỹ năng đã lưu vừa thay đổi. Hãy chỉnh sửa lại để cập nhật.
Open the skill loadout.|Mở bộ kỹ năng.
Close item card.|Đóng thẻ vật phẩm.
More item actions.|Thêm thao tác với vật phẩm.
Item Details|Chi tiết vật phẩm
More|Thêm
Less|Thu gọn
All|Tất cả
Weapons|Vũ khí
Wearables|Trang bị
Sort|Sắp xếp
Rank I Preview|Xem trước bậc I
Rank I locked|Bậc I chưa mở
Rank I arsenal|Kho vũ khí bậc I
Locked, coming in Rank I|Mở ở bậc I
Profession|Nghề
Class Actives|Chiêu chủ động
Class Passives|Chiêu bị động
Weapon Mastery|Tinh thông vũ khí
Mastery|Tinh thông
Mastery Lv|Tinh thông cấp
Progress appears after your first mastery gain.|Tiến độ hiện khi nhận điểm tinh thông đầu tiên.
Warrior|Chiến binh
Archer|Cung thủ
Wizard|Pháp sư
Brawler|Đấu sĩ
Assassin|Sát thủ
Magic / casting|Phép thuật / niệm chú
Close range / cleave|Cận chiến / chém lan
Ranged precision / spacing|Tầm xa / giữ khoảng cách
Contact / combo|Áp sát / liên đòn
Mobility / burst|Cơ động / dồn sát thương
Active|Chủ động
Passive|Bị động
Ready|Sẵn sàng
Waiting|Đang chờ
Learn|Học
Learned|Đã học
Upgrade|Nâng cấp
Slot|Ô
Branch SP|Điểm nhánh
Reached|Đã đạt
Not yet|Chưa đạt
Unlocks|Mở khóa
Unlocks at Level|Mở ở cấp
Foundation Boss clear|Hạ trùm cơ bản
Auto-cast|Tự dùng
Slot 1 first|Ưu tiên ô 1
Mana|Ma lực
Rage|Nộ
Focus|Tập trung
Energy|Thể lực
to Lv|đến cấp
Coming in Rank I|Mở ở bậc I
Progress shows after your first mastery gain.|Tiến độ hiện khi nhận điểm tinh thông đầu tiên.
Boss not cleared|Chưa hạ trùm
saving|Đang lưu
Physical and Magic ATK|Công vật lý và phép
Normal attacks splash to nearby enemies|Đòn đánh thường gây sát thương lan
damage|sát thương
Iron Will|Ý chí sắt
War Cry|Chiến hống
Iron Skin|Da sắt
Whirl|Lốc kiếm
Maelstrom|Đại cuồng phong
Rending Slash|Chém xé
Bloodlust|Khát máu
Rampage|Cuồng nộ
Endless Rampage|Cuồng nộ bất tận
Earthsplitter|Bổ đất
Tremor|Địa chấn
Seismic Ring|Vòng địa chấn
Fault Line|Đứt gãy
Steady Aim|Ngắm chắc
Volley|Bắn loạt
Quick Draw|Rút nhanh
Trap|Đặt bẫy
Barbed Trap|Bẫy gai
Piercing Shot|Bắn xuyên
Eagle Eye|Mắt ưng
Rain of Arrows|Mưa tên
Storm of Arrows|Bão tên
Heavy Bolt|Tên nặng
Reload Drills|Nạp nhanh
Scatter Bolts|Tên tỏa
Explosive Bolt|Tên nổ
Arcane Mind|Tâm pháp
Arcane Barrage|Mưa phép
Mana Flow|Dòng ma lực
Arcane Nova|Bùng nổ phép
Overcharge|Quá tải
Fireball|Cầu lửa
Attunement|Cộng hưởng
Frost Nova|Bùng nổ băng
Meteor|Thiên thạch
Glyph of Binding|Ấn trói
Studious|Chuyên tâm
Tome Storm|Bão cổ tự
Grand Grimoire|Đại ma thư
Iron Body|Thiết thân
Rising Dragon|Thăng long
Momentum|Đà tiến
Hundred Fists|Bách quyền
Thousand Fists|Thiên quyền
Iron Rush|Thiết kích
Second Wind|Hồi sức
Meteor Fist|Thác thiết quyền
Iron Avalanche|Tuyết lở
Rend|Xé nát
Predator|Săn mồi
Feral Frenzy|Cuồng thú
Apex Frenzy|Cuồng thú tối thượng
Shadow Instinct|Bản năng đêm
Shadowstep|Ảnh bộ
Backstab|Đâm lén
Mark for Death|Dấu tử thần
Death Mark|Tử ấn
Crescent Flurry|Loạn trảm
Duelists Pace|Bộ pháp
Blade Dance|Kiếm vũ
Endless Dance|Vũ điệu bất tận
Fan of Knives|Phi đao
Reapers Edge|Lưỡi hái
Death Lotus|Sen tử thần
Lotus Bloom|Sen nở
Sword Mastery|Tinh thông kiếm
Slingshot Mastery|Tinh thông ná
Wand Mastery|Tinh thông đũa phép
Gloves Mastery|Tinh thông găng
Dagger Mastery|Tinh thông dao găm
Saber Mastery|Tinh thông đao
Hammer Mastery|Tinh thông búa
Bow Mastery|Tinh thông cung
Crossbow Mastery|Tinh thông nỏ
Rod Mastery|Tinh thông trượng
Spellbook Mastery|Tinh thông sách phép
Claws Mastery|Tinh thông vuốt
Curved Sword Mastery|Tinh thông kiếm cong
Dual Blades Mastery|Tinh thông song đao
Knuckle Dusters Mastery|Tinh thông tay gấu
Free at Rank I|Miễn phí khi lên bậc I
Max HP|Máu tối đa
Projectile Speed|Tốc độ đạn
Intermission|Nghỉ giữa đợt
Bounty|Nhiệm vụ
Bounty ready|Nhiệm vụ đã xong
Reach wave|Đạt đợt
First kill|Lần đầu hạ
First clear|Lần đầu vượt
Grunt|Lính
Brute|Lực sĩ
Runner|Lính xung kích
Caster|Pháp sư
Tank|Lính chắn
Farming next|Tiếp tục cày
Area cleared|Đã vượt khu vực
Defeated|Thất bại
Rank up ready|Đủ điều kiện thăng bậc
Choose your Rank I class|Chọn nghề bậc I
Attribute points|Điểm thuộc tính
Chest waiting|Rương chờ mở
Chests waiting|Rương chờ mở
Open it on the Bounty Board|Mở tại bảng nhiệm vụ
Pack full: free a slot first|Túi đầy, cần một ô trống
Pinned|Đã ghim
Selected minus equipped|Chênh lệch so với đồ đang mặc
Item rolls only|Chỉ tính chỉ số đồ
Weapon skills change|Đổi kỹ năng vũ khí
Equipped family|Loại đang dùng
Physical|Vật lý
Magic|Phép
Select an item|Chọn một món
Pack is full.|Túi đã đầy.
Pack is full. Salvage an item, then pick it up.|Túi đầy. Phân giải một món rồi nhặt lại.
Shared Stash is full.|Kho chung đã đầy.
Keep last weapon|Giữ vũ khí cuối
Keep a weapon that a Base character can equip.|Giữ lại một vũ khí cho nhân vật cơ bản.
Swap queued.|Đang chờ đổi vũ khí.
Your profession|Nghề của bạn
Gate met|Đủ điều kiện
Progress unknown|Chưa có tiến độ
Your progress toward the gate|Tiến độ mở khóa
Rank|Bậc
Rank up|Tăng mức
Next rank|Mức tiếp
Cast Speed|Tốc độ thi triển
Cooldown Reduction|Giảm hồi chiêu
Physical DEF and Magic DEF|Thủ vật lý và kháng phép
Timed Mana regeneration|Hồi năng lượng định kỳ
Attack speed for|tốc độ đánh trong
Attack speed per|tốc độ đánh mỗi
Missing HP|máu đã mất
Attack speed bonus is|Tốc độ đánh cộng thêm tăng
Damage is|Sát thương tăng
Stronger with a Sword equipped|khi dùng kiếm
Stronger with a Wand equipped|khi dùng đũa phép
Stronger with a Slingshot equipped|khi dùng ná
Stronger with Gloves equipped|khi đeo găng
Magic ATK x|công phép ×
Physical ATK x|công vật lý ×
Hits|đòn
Line|đường thẳng
Long|đơn vị
Range around you|tầm quanh bạn
Range|tầm
Up to|tối đa
Target|mục tiêu
Targets|mục tiêu
Cone|hình quạt
Stun for|choáng trong
Armor Break|phá giáp
Physical DEF for|thủ vật lý trong
Radius|bán kính
Radius at target|bán kính tại mục tiêu
Cast range|tầm thi triển
Direct damage from behind|sát thương trực tiếp từ sau
Mark one target within|Đánh dấu mục tiêu trong tầm
Blink behind a target within|Dịch ra sau mục tiêu trong tầm
To the first hit of your next normal within|cho đòn đầu của lần đánh thường kế trong
To the first hit of your next normal|cho đòn đầu của lần đánh thường kế
Kill|Hạ
Earn|Nhận
Collect|Thu thập
Enhance gear|Cường hóa trang bị
Times|lần
Items|món
Enemies with a weapon skill|quái bằng kỹ năng vũ khí
Waves without dying|đợt liên tục không chết
Gold from enemies|vàng từ quái
Salvage for %d Gold and %d Cogs.|Phân giải để nhận %d vàng và %d bánh răng.
Slot %d / %d|Ô %d / %d
%s · Empty|%s · Trống
Rank I|Bậc I
Skill points|Điểm kỹ năng
Core passive|Nội tại
Always on|Luôn có hiệu lực
Skill points can be refunded for gold in the menu|Bạn có thể trả vàng để lấy lại điểm kỹ năng
Nothing to refund|Chưa có điểm để hoàn
SP spent|điểm đã dùng
Needs Lv|Cần cấp
Need|Cần
Menu|Trình đơn
Needs|Cần
SP spent in this branch|điểm đã dùng ở nhánh này
You have|bạn có
Defeat Gearwright for a Skill Book|Hạ Thợ Máy để nhận sách kỹ năng
Capstone|Tuyệt kỹ
s cooldown| giây hồi chiêu
Evolved at mastery 40: +15% damage|Tiến hóa ở độ thành thạo 40: +15% sát thương
Evolved at mastery 80: +30% damage, -15% cooldown|Tiến hóa ở độ thành thạo 80: +30% sát thương, -15% hồi chiêu
Learn it before slotting|Học trước khi gán vào ô
Passives are always on once learned|Nội tại luôn có hiệu lực sau khi học
First|Trước
Clear|Gỡ
Vanguard|Tiên phong
Berserker|Cuồng chiến
Earthbreaker|Phá địa
Hunter|Thợ săn
Ranger|Xạ thủ
Arbalist|Nỏ thủ
Arcanist|Pháp thuật
Elementalist|Nguyên tố
Scholar|Học giả
Pugilist|Quyền sư
Iron Fist|Thiết quyền
Beast|Mãnh thú
Shadow|Bóng đêm
Duelist|Kiếm khách
Reaper|Tử thần
English|Tiếng Anh
Hollow leaf · shelter inside|Nấp trong lá rỗng
Level up|Lên cấp
Enraged|Cuồng nộ
Hasted|Nhanh nhẹn
Armored|Bọc giáp
Vampiric|Hút máu
Volatile|Dễ nổ
Rust Skirmisher|Du kích gỉ sét
Forge Breaker|Phá lò
Clock moved backwards. No time-away rewards.|Đồng hồ bị lùi. Không có thưởng vắng mặt.
Lv.30 + Area 03 boss|Cấp 30 + hạ trùm khu 03
Lv.30 + Boss|Cấp 30 + hạ trùm
Reach Lv.%d|Đạt cấp %d
Reach Lv.%d  (%d levels)|Đạt cấp %d  (còn %d cấp)
Reach Lv.%d  (%d level)|Đạt cấp %d  (còn %d cấp)
%d mastery XP to go|Còn thiếu %d KN tinh thông
%d XP to go|Còn thiếu %d KN
%d CHESTS WAITING|CÓ %d RƯƠNG CHỜ MỞ
Pack full  ·  %d item lost|Túi đầy  ·  Mất %d món
Pack full  ·  %d items lost|Túi đầy  ·  Mất %d món
Pack full  ·  %d on the floor|Túi đầy  ·  %d món trên sân
%s  ·  %d oldest lost|%s  ·  Mất %d món cũ nhất
%s, lost|Đã mất %s
+%d more items|Thêm %d món
Not stored|Chưa cất
Wallet max|Ví đầy
First clear: %s|Lần đầu vượt %s
First kill: %s|Lần đầu hạ %s
Cleared: %s|Đã vượt %s
Foundation|Nền tảng
Threshold|Ngưỡng cửa
Swarmer|Quái bầy đàn
Spitter|Quái phun độc
Shieldbearer|Lính khiên
Splitter|Quái phân thân
Totem|Trụ tế
Charger|Quái xung kích
Phaser|Quái dịch chuyển
Confirm class|Xác nhận chọn nghề
Refunds %d attribute points.|Hoàn lại %d điểm thuộc tính.
The choice is permanent. Gear and reserve EXP are kept. No EXP is released yet.|Nghề đã chọn không thể thay đổi. Bạn giữ trang bị và kinh nghiệm dự trữ. Kinh nghiệm chưa được cộng ngay.
No valid confirmation.|Không có lựa chọn hợp lệ.
Some %s skills work now.|Bạn có thể dùng một số kỹ năng của %s ngay.
%s skills are not available yet; your skill points are banked.|Kỹ năng %s chưa mở. Điểm kỹ năng được giữ lại.
Rank I can use its class weapons and unlock more areas through progression. %s|Ở bậc I, bạn có thể dùng vũ khí theo nghề và mở thêm khu vực. %s
Skill points can be refunded for gold in Skill Build. Tap Cancel to stay Base.|Dùng vàng để hoàn điểm trong Bộ kỹ năng. Nhấn Hủy để giữ nghề cơ bản.
Unknown class|Nghề chưa xác định
Pick a class to see its requirements. Nothing changes yet.|Chọn một nghề để xem yêu cầu. Chưa có thay đổi nào.
No character info|Chưa có thông tin nhân vật
Requirements unconfirmed|Chưa xác nhận điều kiện
Foundation Boss: no saved result|Trùm khu 03 chưa có kết quả đã lưu
Reserve EXP: no data|Chưa có dữ liệu kinh nghiệm dự trữ
No EXP released|Chưa cộng kinh nghiệm
Lv.%d · Base|Cấp %d · Cơ bản
Lv.%d · Rank I · %s|Cấp %d · Bậc I · %s
Reserve EXP|Kinh nghiệm dự trữ
Foundation Boss: not cleared|Chưa hạ trùm khu 03
Foundation Boss: result saving|Đang lưu kết quả đấu trùm khu 03
Foundation Boss: cleared and saved|Đã hạ trùm khu 03 và lưu kết quả
Clear the Area 03 boss|Hạ trùm khu 03
Saving Foundation Boss win|Đang lưu chiến thắng trước trùm khu 03
Checking requirements|Đang kiểm tra điều kiện
Reach Lv.30 first|Cần đạt cấp 30 trước
Ready to choose a class|Đã có thể chọn nghề
Rank I class chosen|Đã chọn nghề bậc I
Recovery mode, view only|Chế độ khôi phục, chỉ xem
Expected release|Dự kiến cộng
Save failed: %s|Lưu thất bại do %s
Profile load failed: %s|Không thể tải hồ sơ do %s
PROFILE LOAD FAILED  ·  %s  ·  QUIT WITHOUT SAVING|LỖI TẢI HỒ SƠ  ·  %s  ·  THOÁT KHÔNG LƯU
PROFILE UNAVAILABLE  ·  CANNOT SAVE BEFORE QUIT|HỒ SƠ KHÔNG KHẢ DỤNG  ·  KHÔNG THỂ LƯU TRƯỚC KHI THOÁT
SAVE FAILED  ·  %s  ·  %s|LƯU THẤT BẠI  ·  %s  ·  %s
%s favored|Ưu tiên %s
OPEN %s|MỞ %s
Lv.30 + the Foundation Boss in Area 03|Cấp 30 và hạ trùm khu 03
T2|B2
T3|B3
W10+|Từ đợt 10
BOUNTY  %d / %d|NHIỆM VỤ  %d / %d
LEVEL %d|CẤP %d
RIFT  ·  FLOOR %d|KHE NỨT  ·  TẦNG %d
AUTO FARM  ·  %d|TỰ CÀY  ·  %d
WAVE %02d / %02d|ĐỢT %02d / %02d
Rank I progress|Tiến độ bậc I
Inactive|Chưa dùng
AUTO|TỰ ĐỘNG
XP|KN
EXP|KN
SP|ĐKN
FPS|FPS
%d KILL STREAK!|HẠ LIÊN TIẾP %d!
%d KILL STREAK|HẠ LIÊN TIẾP %d
Show or hide attack and defence|Hiện hoặc ẩn chỉ số công thủ
THE HOLLOW REACH|MIỀN HƯ KHÔNG
EXPOSED +30%|YẾU ĐI +30%
EXTENDED|GIA HẠN
Full|Đầy
1 slot left|Còn 1 ô
%d slots left|Còn %d ô
Speed %d×  ·  Switch to %d×|Tốc độ %d×  ·  Chuyển sang %d×
Auto-paused|Tự tạm dừng
Floor|Tầng
Auto farm|Tự cày
New area|Khu vực mới
Enter|Vào
%d points to spend|Còn %d điểm chưa dùng
1 point to spend|Còn 1 điểm chưa dùng
Open them on the Bounty Board|Mở tại bảng nhiệm vụ
Open|Mở
min|phút
Pick up floor drops, oldest first, until the Pack is full.|Nhặt đồ rơi từ cũ đến mới cho đến khi đầy túi.
New title|Danh hiệu mới
Bounty claimed|Đã nhận thưởng nhiệm vụ
%d bounties claimed|Đã nhận thưởng %d nhiệm vụ
Milestone|Cột mốc
Title|Danh hiệu
Go to %s|Đến %s
Farm restarts in %d s|Cày tiếp sau %d giây
Retrying in %d s  ·  retry %d of %d|Thử lại sau %d giây  ·  lần %d trên %d
Advancing to %s after this farm cycle|Đến %s sau lượt cày này
%s is open  ·  %s in %d s|Đã mở %s  ·  %s sau %d giây
Get stronger, then push on|Tăng sức mạnh rồi đi tiếp
Deaths on this wave|Số lần gục ở đợt này
Boss rematch|Đấu lại trùm
Auto run stopped|Đã dừng tự chạy
Auto run off|Đã tắt tự chạy
Run failed. It restarts by itself; RETRY starts now.|Thất bại. Trận sẽ tự bắt đầu lại. Bấm THỬ LẠI để chơi ngay.
Run failed. Press RETRY, or Return to menu to change gear.|Thất bại. Bấm THỬ LẠI hoặc về trình đơn đổi trang bị.
Run failed. Press RETRY, or Return to menu.|Thất bại. Bấm THỬ LẠI hoặc về trình đơn.
Could not retry the wave. Press RETRY again, or Return to menu.|Không thể chơi lại đợt này. Bấm THỬ LẠI hoặc về trình đơn.
Could not start run. Try again.|Không thể bắt đầu trận. Hãy thử lại.
Run failed. Retry or Leave.|Thất bại. Thử lại hoặc rời trận.
Could not retry run. Retry or Leave.|Không thể chơi lại. Thử lại hoặc rời trận.
%s is not available yet.|%s chưa khả dụng.
Save failed|Lưu thất bại
Get stronger. Farming %s.|Tăng sức mạnh bằng cách cày tại %s.
Advancing to %s.|Đang đến %s.
Farming %s.|Đang cày tại %s.
Coming soon|Sắp ra mắt
None|Không
Void Rift|Khe nứt hư không
Void Rift closed. Completed floors saved.|Đã đóng khe nứt và lưu các tầng đã vượt.
Try Return to Menu again.|Hãy thử về trình đơn lần nữa.
Returned to menu. Progress saved automatically.|Đã về trình đơn và tự lưu tiến độ.
Progress saved automatically.|Đã tự lưu tiến độ.
Attribute point allocated|Đã cộng điểm thuộc tính
Skills updated|Đã cập nhật kỹ năng
Bounty action failed.|Thao tác nhiệm vụ thất bại.
Gear unchanged. Refresh the quote and try again.|Trang bị chưa đổi. Cập nhật chi phí rồi thử lại.
Item salvaged|Đã phân giải vật phẩm
Reward rejected|Không nhận được thưởng
Found|Đã tìm thấy
Inventory full|Túi đầy
Loot lost|Đã mất đồ rơi
Void Rift ended. Return to Void Threshold Farm.|Khe nứt đã đóng. Quay lại cày tại Ngưỡng Hư Không.
Weapon swap failed. Try again.|Không đổi được vũ khí. Hãy thử lại.
The Hollow Warden ENRAGES!|Hộ Vệ Hư Không NỔI GIẬN!
Invalid equipment entries were dropped|Đã loại bỏ trang bị không hợp lệ
Select an existing Base character.|Chọn một nhân vật cơ bản hiện có.
No playable Base character. Profile preserved.|Không có nhân vật cơ bản khả dụng. Hồ sơ vẫn được giữ.
Running|Đang chơi
Unknown item template.|Mẫu vật phẩm không xác định.
Rift Silver added to your Pack.|Đã thêm đồ Bạc từ khe nứt vào túi.
Floor could not be saved. Previous rewards kept.|Không lưu được tầng này. Phần thưởng trước vẫn còn.
Pack full. Make space to claim your Silver gear.|Túi đầy. Dọn chỗ để nhận đồ Bạc.
Floor %d saved. Next floor exceeds combat limits.|Đã lưu tầng %d. Tầng tiếp theo vượt giới hạn chiến đấu.
Floor %d cleared|Đã vượt tầng %d
Silver gear|Đồ Bạc
Skill queued|Đã xếp kỹ năng vào hàng chờ
Could not create a shareable playtest log. Check project write access.|Không tạo được nhật ký chơi thử. Hãy kiểm tra quyền ghi vào dự án.
Settings applied but could not be saved. Reopen Settings and close to retry.|Đã áp dụng nhưng chưa lưu được. Mở rồi đóng Cài đặt để thử lại.
Profile load failed|Không tải được hồ sơ
Quit without saving|Thoát không lưu
Could not save away rewards. Nothing changed. Retry to continue.|Chưa lưu được thưởng ngoại tuyến. Dữ liệu vẫn nguyên. Thử lại để tiếp tục.
Cannot save before quit|Không thể lưu trước khi thoát
Persistence did not confirm the save|Chưa xác nhận lưu thành công
Retry save & quit|Lưu lại và thoát
Try closing again|Thử đóng lại
Retry quit|Thử thoát lại
Resumed|Đã tiếp tục
Advancing after this farm cycle|Đi tiếp sau lượt cày này
Staying to farm|Ở lại cày
Retry cancelled|Đã hủy thử lại
Setting saved|Đã lưu cài đặt
Picked up %s.|Đã nhặt %s.
Picked up %d %s.|Đã nhặt %d %s.
Picked up %d. Pack full: %d left on the floor.|Đã nhặt %d. Túi đầy, còn %d món trên sân.
That drop is gone.|Món đồ này không còn trên sân.
Could not pick up. Try again.|Không thể nhặt. Hãy thử lại.
Idle combat|Tự chiến đấu
Confirm permanent discard?|Vứt vĩnh viễn món này?
Loot not stored|Không cất được đồ
Wallet limit|Ví đầy
Could not checkpoint. Try Return to Menu again.|Không lưu được tiến độ. Hãy thử về trình đơn lần nữa.
Shared Stash is full. Take an item out first.|Kho chung đầy. Hãy lấy ra một món trước.
Pack is full. Free a slot first.|Túi đầy. Hãy dọn một ô trước.
Pack changed. Pick the item again to change gear.|Túi đã thay đổi. Chọn lại món muốn trang bị.
Unequip that item before discarding it.|Tháo món này trước khi vứt.
Wallet has no room for the payout. Item kept.|Ví không đủ chỗ nhận tiền. Đã giữ lại vật phẩm.
Salvage was not saved. Item kept; try again.|Chưa lưu được lần phân giải. Đã giữ lại vật phẩm, hãy thử lại.
Could not %s. Try again.|Không thể %s. Hãy thử lại.
equip that item|trang bị món này
unequip that item|tháo món này
store that item|cất món này
take that item|lấy món này
move that item|di chuyển món này
discard that item|vứt món này
salvage that item|phân giải món này
%s skill|Kỹ năng %s
%s not added: another action is already queued.|Chưa thể thêm %s vì đã có hành động đang chờ.
%s is still cooling down.|%s đang hồi chiêu.
%s cannot be used right now.|Chưa thể dùng %s lúc này.
Action completed|Đã thực hiện
Other action(s) pending|thao tác khác đang chờ
Pack changed. Pick the weapon again.|Túi đã thay đổi. Chọn lại vũ khí.
Swap cancelled. The run ended.|Trận đã kết thúc. Đã hủy đổi vũ khí.
Swap unavailable. Try again.|Chưa thể đổi vũ khí. Hãy thử lại.
Action not sent|Chưa gửi thao tác
Action pending|Đang chờ
Applying at next simulation step|Áp dụng ở nhịp tiếp theo
SAVE CHANGED · CLOSE AGAIN WITHOUT SAVING, THEN REOPEN THE GAME|DỮ LIỆU ĐÃ ĐỔI · ĐÓNG LẠI KHÔNG LƯU RỒI MỞ LẠI TRÒ CHƠI
That skill is not available yet. Nothing changed.|Kỹ năng chưa mở. Chưa có thay đổi.
Nothing to refund. Nothing changed.|Không có điểm để hoàn. Chưa có thay đổi.
Not enough gold for a refund. Nothing changed.|Không đủ vàng để hoàn điểm. Chưa có thay đổi.
Could not change skills right now. Nothing changed; try again.|Chưa đổi được kỹ năng. Hãy thử lại.
Could not save the skill change. Nothing changed.|Không lưu được kỹ năng. Chưa có thay đổi.
Run started|Đã vào trận
Void Rift started|Đã vào khe nứt hư không
Rift Silver collected|Đã nhận đồ Bạc từ khe nứt
Speed set to ×%d|Đã đặt tốc độ ×%d
Retrying wave|Đang chơi lại đợt
Returned to menu|Đã về trình đơn
Progress saved|Đã lưu tiến độ
Moved to Shared Stash|Đã chuyển vào kho chung
Moved to Pack|Đã chuyển vào túi
Selection changed. Select the area again.|Lựa chọn đã thay đổi. Hãy chọn lại khu vực.
Boss challenge started|Đã bắt đầu đấu trùm
Item discarded|Đã vứt vật phẩm
Discard cancelled|Đã hủy vứt
Back to Base|Về cơ bản
Cannot confirm the class yet. Check the requirements.|Chưa thể chọn nghề. Hãy kiểm tra điều kiện.
%s unlocked.|Đã mở khóa %s.
Could not save. No class was chosen.|Không thể lưu. Chưa chọn nghề.
Skill not cast|Chưa dùng kỹ năng
Enhanced to +%d|Đã cường hóa lên +%d
Item unlocked|Đã mở khóa vật phẩm
Item locked|Đã khóa vật phẩm
Gear unchanged. Review the item and try again.|Trang bị chưa đổi. Kiểm tra lại rồi thử lại.
Could not open salvage. Pick the item again.|Không mở được phân giải. Hãy chọn lại vật phẩm.
Pack changed. Item kept; select it again.|Túi đã thay đổi. Vẫn giữ vật phẩm, hãy chọn lại.
That weapon is waiting to swap in. Item kept.|Vũ khí đang chờ đổi. Đã giữ lại vật phẩm.
Item|Vật phẩm
Equipment|Trang bị
Armor|Áo giáp
Armor Gloves|Găng giáp
Trinket|Phụ kiện
New|Mới
New item.|Vật phẩm mới.
No item selected|Chưa chọn vật phẩm
Select an item in the grid to inspect its rolls.|Chọn một món trong túi để xem chỉ số.
Nothing to inspect yet.|Chưa có gì để xem.
No description recorded.|Chưa có mô tả.
Unrecognised|Không xác định
Item comparison|So sánh trang bị
Selected minus equipped · item rolls only|Chênh lệch với đồ đang dùng · Chỉ tính chỉ số của vật phẩm
Selected %s  ·  Equipped %s|Đã chọn %s  ·  Đang dùng %s
Same|Như nhau
Upgrade: no stat lower than equipped|Tốt hơn hoặc bằng đồ đang dùng ở mọi chỉ số
Upgrade: no stat lower than equipped.|Mọi chỉ số đều bằng hoặc cao hơn đồ đang dùng.
no stat lower than equipped|mọi chỉ số đều bằng hoặc cao hơn
Already equipped|Đang sử dụng
Equipped score|Điểm trang bị đang dùng
Equipped weapon: %s|Vũ khí đang dùng: %s
%s → %s · Weapon skills change|%s → %s · Đổi kỹ năng vũ khí
Passive · %s%s|Bị động · %s%s
%s passive · %s while equipped|Nội tại %s · %s khi trang bị
while equipped|khi trang bị
Your equipped weapon defines your combat style.|Vũ khí đang dùng quyết định cách chiến đấu của bạn.
Select a weapon to inspect it.|Chọn một vũ khí để xem thông tin.
Select an available Base character to change gear.|Chọn nhân vật cơ bản khả dụng để đổi trang bị.
Pick an available Base character.|Chọn nhân vật cơ bản khả dụng.
Some gear does not fit this class|Một số trang bị không hợp với nghề này
Gear is locked during a run.|Đang trong trận nên trang bị bị khóa.
Gear is locked during a run. Use Return to Menu, then open Pack.|Trang bị bị khóa trong trận. Chọn Về trình đơn rồi mở túi.
Only Weapon can be swapped in battle. Other gear changes are in the menu.|Trong trận chỉ đổi được vũ khí. Về trình đơn để đổi trang bị khác.
This weapon is unavailable for a live swap.|Không thể đổi sang vũ khí này trong trận.
Queued|Đang chờ
Swap queued. The current action finishes first.|Sẽ đổi trang bị sau khi hoàn tất động tác hiện tại.
Maximum health|Máu tối đa
Physical attack|Công vật lý
Magic attack|Công phép
Physical defence|Thủ vật lý
Magic defence|Thủ phép
ATK|Công
DEF|Thủ
Move Speed|Tốc chạy
units/s|đơn vị/s
pp|điểm %
Max|Tối đa
Changes at|Thay đổi ở
Changes at +%d|Thay đổi ở +%d
Enhanced to|Đã cường hóa lên
Maximum enhancement reached.|Đã cường hóa tối đa.
%d left|Còn %d
%d short|Thiếu %d
%d %s   ·   %d owned   ·   %s|%d %s   ·   Có %d   ·   %s
owned|đang có
short|còn thiếu
left|còn lại
Locked · Protected from salvage|Đã khóa · Không thể phân giải
Protect from salvage. Locked items can still be equipped.|Khóa để tránh phân giải. Vẫn có thể trang bị món đã khóa.
Keep at least one weapon that a playable character can equip.|Giữ lại ít nhất một vũ khí nhân vật khả dụng có thể dùng.
Discard|Vứt bỏ
Discard this item permanently?|Vứt bỏ vĩnh viễn món này?
Confirm discard|Xác nhận vứt bỏ
Permanently salvage %s (%s)?|Phân giải vĩnh viễn %s (%s)?
Permanently salvage|Phân giải vĩnh viễn
Receive +%d Gold and +%d Cogs.|Nhận +%d vàng và +%d bánh răng.
Receive|Nhận
Gold and|vàng và
Lose all +%d upgrades. No upgrade refund.|Mất toàn bộ cường hóa +%d. Không hoàn lại chi phí.
Lose all|Mất toàn bộ
upgrades|cấp cường hóa
No upgrade refund|Không hoàn lại chi phí cường hóa
Salvaged: +%d Gold, +%d Cogs.|Đã phân giải: +%d vàng, +%d bánh răng.
Stop auto-salvage|Tắt tự phân giải
Filter off|Đã tắt bộ lọc
Auto-salvaged|Đã tự phân giải
Auto-salvaged %d · +%d gold · +%d cogs|Đã tự phân giải %d món · +%d vàng · +%d bánh răng
Automatically salvage new Bronze combat drops only after you discover the item type. A drop must score lower than your equipped item in the same slot. Weapons must match its family.|Chỉ tự phân giải đồ Đồng mới rơi trong trận nếu bạn đã khám phá loại đồ đó. Điểm món đồ phải thấp hơn trang bị cùng ô đang dùng. Vũ khí phải cùng loại.
You keep ties, drops for empty slots, unknown comparisons, locked items, Silver and Gold, first guaranteed drops, unique rewards and purchases. Your Pack, Stash and equipped gear stay untouched.|Giữ lại đồ bằng điểm, đồ cho ô trống, đồ chưa thể so sánh, đồ đã khóa, đồ Bạc và Vàng, đồ đảm bảo rơi lần đầu, phần thưởng độc nhất và đồ đã mua. Đồ trong túi, trong kho và trên người được giữ nguyên.
Preview · eligible Bronze drops only|Xem trước · Chỉ xét đồ Đồng đủ điều kiện
Keep all · no slots equipped|Giữ tất cả · Chưa trang bị gì
%s · salvage below %d, keep %d+|%s · Phân giải dưới %d điểm, giữ từ %d điểm
salvage below|phân giải dưới
keep|giữ
Move to Pack.|Chuyển vào túi.
Move to Shared Stash.|Chuyển vào kho chung.
Move this item to the Pack first.|Hãy chuyển món này vào túi trước.
TAKE moves this to your Pack.|Chọn LẤY để chuyển món này vào túi.
Shared Stash is also full.|Kho chung cũng đã đầy.
Shared Stash is full. Take an item to make space.|Kho chung đã đầy. Lấy bớt một món để có chỗ trống.
Shared Stash and Pack are full.|Kho chung và túi đều đầy.
Shared Stash and Pack are full. TAKE needs a free Pack slot.|Kho chung và túi đều đầy. Cần một ô trống trong túi để lấy đồ.
Shared Stash and Pack are full|Kho chung và túi đều đầy
Shared Stash is full|Kho chung đã đầy
Shared Stash is also full|Kho chung cũng đã đầy
Salvage an item to make room|Phân giải một món để có chỗ trống
Equipped gear can still be swapped|Vẫn đổi được đồ đang dùng
Store an item in Shared Stash or salvage one to make room|Cất một món vào kho chung hoặc phân giải để có chỗ trống
Close the Pack (Escape).|Đóng túi (Esc).
The pack is empty. Gear dropped by enemies lands here.|Túi đang trống. Trang bị rơi từ quái sẽ vào đây.
Inventory full; loot lost|Túi đầy, đồ rơi đã mất
Pack is full|Túi đã đầy
Pack full. Free a slot to open a chest; it stays queued.|Túi đầy. Rương sẽ chờ đến khi có ô trống.
Pack full. The chest stays queued.|Túi đầy. Rương vẫn đang chờ mở.
Pack full. New drops will be lost until you discard or equip something.|Túi đầy. Đồ mới rơi sẽ mất cho đến khi bạn vứt bỏ hoặc trang bị một món.
Pack full. The last drop was lost; discard something to make room.|Túi đầy. Món vừa rơi đã mất. Hãy bỏ bớt đồ.
Pack full. New drops stay on the arena floor for this run (at most %d; the oldest goes first).|Túi đầy. Đồ rơi nằm trên sân đến hết trận (tối đa %d món, món cũ nhất sẽ mất trước).
New drops stay on the arena floor for this run|Đồ mới rơi nằm trên sân đến hết trận
at most|tối đa
the oldest goes first|món cũ nhất sẽ mất trước
Pack full, on the floor|Túi đầy, đồ nằm trên sân
lost|đã mất
Item drop|Đồ rơi
Item added to your Pack.|Đã thêm vật phẩm vào túi.
Click to pick up.|Nhấp để nhặt.
Picked up|Đã nhặt
left on the floor|món còn trên sân
more items|món khác
Open PACK and equip a weapon.|Mở TÚI và trang bị một vũ khí.
Open PACK to compare your drop.|Mở TÚI để so sánh món vừa nhặt.
No known drop source|Chưa rõ nơi rơi
No known source for this item.|Chưa rõ nơi tìm vật phẩm này.
Known drops|Đồ rơi đã biết
Base drop chance|Tỉ lệ rơi cơ bản
Frontier|Biên giới
Gearforged Sword|Kiếm Cơ Khí
Gearforged Slingshot|Ná Cơ Khí
Gearforged Wand|Đũa phép Cơ Khí
Gearforged Gloves|Găng chiến Cơ Khí
Gearforged Dagger|Dao găm Cơ Khí
Gearforged Helm|Mũ Cơ Khí
Gearforged Plate|Giáp ngực Cơ Khí
Gearforged Greaves|Giáp chân Cơ Khí
Gearforged Gauntlets|Găng giáp Cơ Khí
Gearforged Boots|Giày Cơ Khí
Gearforged Pendant|Mặt dây Cơ Khí
Gearforged Saber|Đao Cơ Khí
Gearforged Hammer|Búa Cơ Khí
Gearforged Claws|Vuốt Cơ Khí
Gearforged Knuckle Dusters|Tay gấu Cơ Khí
Gearforged Crossbow|Nỏ Cơ Khí
Gearforged Dual Blades|Song đao Cơ Khí
Gearforged Curved Sword|Kiếm cong Cơ Khí
Gearforged Spellbook|Sách phép Cơ Khí
Gearforged Rod|Trượng Cơ Khí
Gearforged Bow|Cung Cơ Khí
Overforged Sword|Kiếm Bách Luyện
Overforged Slingshot|Ná Bách Luyện
Overforged Wand|Đũa phép Bách Luyện
Overforged Gloves|Găng chiến Bách Luyện
Overforged Dagger|Dao găm Bách Luyện
Overforged Helm|Mũ Bách Luyện
Overforged Plate|Giáp ngực Bách Luyện
Overforged Greaves|Giáp chân Bách Luyện
Overforged Gauntlets|Găng giáp Bách Luyện
Overforged Boots|Giày Bách Luyện
Overforged Pendant|Mặt dây Bách Luyện
Overforged Saber|Đao Bách Luyện
Overforged Hammer|Búa Bách Luyện
Overforged Claws|Vuốt Bách Luyện
Overforged Knuckle Dusters|Tay gấu Bách Luyện
Overforged Crossbow|Nỏ Bách Luyện
Overforged Dual Blades|Song đao Bách Luyện
Overforged Curved Sword|Kiếm cong Bách Luyện
Overforged Spellbook|Sách phép Bách Luyện
Overforged Rod|Trượng Bách Luyện
Overforged Bow|Cung Bách Luyện
Tideward Sword|Kiếm Hộ Triều
Tideward Slingshot|Ná Hộ Triều
Tideward Wand|Đũa phép Hộ Triều
Tideward Gloves|Găng chiến Hộ Triều
Tideward Dagger|Dao găm Hộ Triều
Tideward Helm|Mũ Hộ Triều
Tideward Gauntlets|Găng giáp Hộ Triều
Tideward Boots|Giày Hộ Triều
Tideward Saber|Đao Hộ Triều
Tideward Hammer|Búa Hộ Triều
Tideward Claws|Vuốt Hộ Triều
Tideward Knuckle Dusters|Tay gấu Hộ Triều
Tideward Crossbow|Nỏ Hộ Triều
Tideward Dual Blades|Song đao Hộ Triều
Tideward Curved Sword|Kiếm cong Hộ Triều
Tideward Spellbook|Sách phép Hộ Triều
Tideward Rod|Trượng Hộ Triều
Tideward Bow|Cung Hộ Triều
Tideward Ring|Nhẫn Hộ Triều
Cinderforged Sword|Kiếm Hỏa Luyện
Cinderforged Slingshot|Ná Hỏa Luyện
Cinderforged Wand|Đũa phép Hỏa Luyện
Cinderforged Gloves|Găng chiến Hỏa Luyện
Cinderforged Dagger|Dao găm Hỏa Luyện
Cinderforged Plate|Giáp ngực Hỏa Luyện
Cinderforged Saber|Đao Hỏa Luyện
Cinderforged Hammer|Búa Hỏa Luyện
Cinderforged Claws|Vuốt Hỏa Luyện
Cinderforged Knuckle Dusters|Tay gấu Hỏa Luyện
Cinderforged Crossbow|Nỏ Hỏa Luyện
Cinderforged Dual Blades|Song đao Hỏa Luyện
Cinderforged Curved Sword|Kiếm cong Hỏa Luyện
Cinderforged Spellbook|Sách phép Hỏa Luyện
Cinderforged Rod|Trượng Hỏa Luyện
Cinderforged Bow|Cung Hỏa Luyện
Ashguard Helm|Mũ Hộ Tro
Ashguard Greaves|Giáp chân Hộ Tro
Ashguard Gauntlets|Găng giáp Hộ Tro
Ashguard Boots|Giày Hộ Tro
Abbey Plate|Giáp ngực Tu Viện
Abbey Greaves|Giáp chân Tu Viện
Ironheart Ring|Nhẫn Tâm Sắt
Forgeheart Ring|Nhẫn Tâm Lò
Ember Pendant|Mặt dây Tàn Lửa
Coal Band|Nhẫn Than
Drowned Rosary|Tràng hạt Đắm Chìm
Plain Weapon|Vũ khí thường
Plain Clothes|Trang phục thường
No Trinket|Không có phụ kiện
Default class look.|Diện mạo mặc định của nghề.
Rusted Blade|Kiếm gỉ
Iron Falchion|Đao sắt
Warden Edge|Kiếm Hộ Vệ
Patched Hide|Áo da vá
Ironbound Mail|Giáp lưới bọc sắt
Hollow Plate|Giáp Hư Không
Bone Charm|Bùa xương
Ember Sigil|Ấn Tàn Lửa
Void Shard|Mảnh Hư Không
A pitted blade held together by habit. Mages carry it as a notched, rust-banded staff.|Lưỡi kiếm rỗ chằng chịt, chỉ còn dùng được nhờ tay quen. Pháp sư dùng nó dưới dạng trượng sứt mẻ quấn đai sắt gỉ.
A curved, well-kept falchion with a brass knuckle guard. Mages carry it as an iron-forked staff.|Thanh đao cong được chăm chút kỹ, có vành chắn tay bằng đồng. Trong tay pháp sư, nó là cây trượng đầu chạc sắt.
A long void-forged edge that hums near hollow things. Mages carry it as a floating-orb staff.|Lưỡi kiếm dài rèn từ hư không, ngân vang khi đến gần những thực thể rỗng. Pháp sư dùng nó dưới dạng trượng có quả cầu lơ lửng.
Stitched leather, more patch than hide. Light, and better than nothing.|Áo da khâu chằng chịt, miếng vá nhiều hơn cả da. Nhẹ và có còn hơn không.
Riveted iron plates over mail, with pauldrons and greaves.|Giáp lưới đính các tấm sắt bằng đinh tán, kèm giáp vai và giáp chân.
Dark plate with void light in its seams, taken from the hollow dead.|Bộ giáp đen lấy từ xác lũ quái rỗng. Ánh sáng hư không len qua từng khe giáp.
A small bone totem on a cord at the belt.|Bùa xương nhỏ buộc vào thắt lưng.
A glowing ember sigil pinned over the heart.|Ấn tàn lửa phát sáng cài trên ngực trái.
A shard of the void that hovers at the shoulder.|Mảnh hư không lơ lửng bên vai.
%s · Press START|%s · Nhấn BẮT ĐẦU
Selected area|Khu vực đã chọn
Make space, then Pick Up All.|Dọn chỗ trong túi rồi nhấn Nhặt tất cả.
Auto attacks · Q requests weapon skill|Tự đánh · Nhấn Q để dùng kỹ năng vũ khí
Check Changes, then EQUIP.|Xem thay đổi rồi nhấn TRANG BỊ.
Compare Changes and Rolls.|So sánh thay đổi và chỉ số ngẫu nhiên.
GO|ĐI
Advance to the next area|Sang khu vực tiếp theo
Retry after a defeat|Thử lại khi thua
Retries before falling back|Số lần thử lại
Farm when retries run out|Cày đồ khi hết lượt thử
Resume the run on launch|Tiếp tục trận khi mở game
GO TO %s|ĐẾN %s
advancing|chuyển khu
closing|đóng
Auto farm  ·  get stronger, then push on|Tự cày đồ  ·  mạnh hơn rồi tiến tiếp
Auto run  ·  deaths on this wave: %d|Tự chạy  ·  số lần chết trong đợt này: %d
VOID RIFT    ·    BEST %d|KHE NỨT HƯ KHÔNG    ·    KỶ LỤC %d
Make room in your Pack and collect your Silver gear to enter again.|Dọn chỗ trong túi và nhận đồ Bạc để vào lại.
CLAIM SILVER|NHẬN ĐỒ BẠC
No further runs available.|Đã hết lượt chơi.
Choose the next unlocked starting floor.|Chọn tầng xuất phát tiếp theo đã mở.
ENTER RIFT|VÀO KHE NỨT
FLOOR %d%s|TẦNG %d%s
Threshold wave  ·  %d cogs|Đợt ngưỡng  ·  %d bánh răng
Floor %d  ·  %s  ·  Silver gear|Tầng %d  ·  %s  ·  Đồ Bạc
No modifiers|Không có hiệu ứng đặc biệt
One trail crosses the old prints and keeps going.|Một vệt dấu chân cắt ngang dấu cũ rồi kéo dài về phía trước.
Rank I Lv.%d|Bậc I cấp %d
CHALLENGE BOSS|ĐẤU TRÙM
Replay the final boss of %s. Normal boss loot; no repeat first-clear bonus.|Đấu lại trùm cuối của %s. Trùm vẫn rơi đồ như thường. Thưởng vượt màn lần đầu chỉ nhận một lần.
LOCKED  ·  COMING SOON|ĐÃ KHÓA  ·  SẮP RA MẮT
UNLOCKED  ·  COMING SOON|ĐÃ MỞ  ·  SẮP RA MẮT
PLAYABLE  ·  SELECTED|CÓ THỂ CHƠI  ·  ĐÃ CHỌN
NEXT AREA|KHU TIẾP THEO
FARM  ·  CYCLE %d|CÀY ĐỒ  ·  VÒNG %d
CONQUEST  ·  %d WAVES|CHINH PHỤC  ·  %d ĐỢT
CLEARED  ·  FARM|ĐÃ VƯỢT  ·  CÀY ĐỒ
Tier 2|Bậc 2
%s · %s favored|%s · Ưu tiên %s
and|và
Waves 1–9: %s. Wave 10 onward (including Farm): %s. Equip Tier III at %s.|Đợt 1–9: %s. Từ đợt 10 (kể cả cày đồ): %s. Dùng đồ bậc III khi đạt %s.
EQUIP TIER III AT %s|DÙNG ĐỒ BẬC III KHI ĐẠT %s
LV %d–%d|CẤP %d–%d
BOSS CLEARS %d|ĐÃ HẠ TRÙM %d LẦN
NEXT WAVE %d / %d|ĐỢT TIẾP %d / %d
%d of 5 Farm cycles measured|Đã đo %d/5 vòng cày
Away rewards|Thưởng khi vắng mặt
%d min credited · 50%% of best Farm rate · %d h cap|Tính %d phút · 50%% tốc độ cày tốt nhất · Tối đa %d giờ
%s over cap|%s vượt giới hạn
Levels gained · %d|Cấp đã tăng · %d
Milestones · +%d gold · +%d cogs|Cột mốc · +%d vàng · +%d bánh răng
LV %02d|CẤP %02d
%s  ·  LV %02d|%s  ·  CẤP %02d
Start or continue the run|Bắt đầu hoặc tiếp tục trận
Locked. Needs %s.|Đã khóa. Yêu cầu %s.
the Foundation Boss in Area 03|hạ trùm cơ bản ở khu vực 03
%s  ·  %d SP|%s  ·  %d điểm kỹ năng
Learn and slot class skills|Học và gắn kỹ năng nghề
View class skills. None can be learned yet; your points are banked.|Xem kỹ năng nghề. Bạn chưa thể học kỹ năng. Điểm vẫn được giữ lại.
Preview the Rank I skill tree|Xem trước cây kỹ năng bậc I
Profile unavailable. See the status message below.|Không thể mở hồ sơ. Xem thông báo bên dưới.
Cannot start yet. See the status message below.|Chưa thể bắt đầu. Xem thông báo bên dưới.
Area 03 boss|Trùm khu vực 03
Unspent attribute points|Điểm thuộc tính chưa dùng
Spend one point on %s|Cộng một điểm vào %s
Spend up to %d points on %s|Cộng tối đa %d điểm vào %s
Points per press|Số điểm mỗi lần bấm
%d attribute points allocated|Đã cộng %d điểm thuộc tính
%s: empty|%s: trống
%s MASTERY|TINH THÔNG %s
Lv %d|Cấp %d
PROGRESS · VIEW ONLY|TIẾN ĐỘ · CHỈ XEM
WORLD · VIEW ONLY|THẾ GIỚI · CHỈ XEM
This view only shows progress and cannot start a run.|Bạn chỉ có thể xem tiến độ tại đây. Hãy về trình đơn để bắt đầu trận.
Character %s · LV %02d|Nhân vật %s · CẤP %02d
Close-range pursuit, strong defense.|Áp sát truy kích, phòng thủ vững.
Long-range casting, steadfast at center.|Thi triển phép từ xa, trụ vững ở giữa.
Character %s|Nhân vật %s
+ Slot %d|+ Ô %d
Create a new Base character in this empty slot.|Tạo một nhân vật cơ bản mới vào ô trống này.
Character created|Đã tạo nhân vật
All five character slots are in use.|Cả năm ô nhân vật đã được dùng.
Character was not created. Nothing changed.|Chưa tạo được nhân vật. Không có gì thay đổi.
Mage|Pháp sư
%s · RANK I|%s · BẬC I
That chest is not waiting.|Rương này không còn chờ mở.
Area is not yet playable.|Chưa thể chơi ở khu vực này.
The chest roll failed.|Không thể tạo vật phẩm trong rương.
Hollow Marsh first clear|Lần đầu vượt Đầm lầy hoang
%s first clear|Lần đầu vượt %s
Kill %d %s in %s|Hạ %d %s ở %s
Kill %d enemies in %s|Hạ %d quái ở %s
Defeat %s|Hạ %s
the boss of %s|trùm vùng %s
Clear %d waves in a row without dying|Vượt liên tiếp %d đợt mà không chết
Finish a Farm cycle in %s within %d seconds|Hoàn tất một vòng cày tại %s trong %d giây
Complete %d Farm cycles in %s|Hoàn tất %d vòng cày tại %s
Enhance gear %d times|Cường hóa trang bị %d lần
Salvage %d items|Phân giải %d món
Earn %d Mastery XP with %s|Nhận %d KN tinh thông với %s
Earn %d XP|Nhận %d KN
Collect %d gold from enemies|Nhặt %d vàng từ quái
Get %d kills each with %d weapon families|Hạ %d quái mỗi loại với %d loại vũ khí
Kill %d enemies with a weapon skill|Hạ %d quái bằng kỹ năng vũ khí
Kill %d enemies with the mastery splash hit|Hạ %d quái bằng sát thương lan từ tinh thông
Kill 3 enemies within half a second, %d times|Hạ 3 quái trong nửa giây, lặp lại %d lần
Claimed. A new bounty is drawn with your next run.|Đã nhận thưởng. Trận sau sẽ có nhiệm vụ mới.
Reach wave %d in %s|Đạt đợt %d tại %s
Kill %d %s · %s|Hạ %d %s · %s
Kill %d enemies · %s|Hạ %d quái · %s
%d waves without dying|Sống sót qua %d đợt
Farm cycle in %ds · %s|Cày một vòng trong %d giây · %s
%d Farm cycles · %s|%d vòng cày · %s
%d %s Mastery XP|%d KN tinh thông %s
Collect %d gold|Nhặt %d vàng
%d kills each, %d weapon types|Hạ %d quái mỗi loại, %d loại vũ khí
%d weapon skill kills|Hạ %d quái bằng kỹ năng vũ khí
%d mastery splash kills|Hạ %d quái bằng đòn lan tinh thông
%d triple kills in 0.5s|%d lần hạ 3 quái trong 0,5 giây
Reach wave %d · %s|Đạt đợt %d · %s
%d CHEST|%d RƯƠNG
%d CHESTS|%d RƯƠNG
Bounty Board, Milestones and Void Merchant|Bảng nhiệm vụ, cột mốc và thương nhân Hư Không
VOID MERCHANT|THƯƠNG NHÂN HƯ KHÔNG
Milestones|Cột mốc
CLOSE  Esc|ĐÓNG  Esc
%d gold  ·  %d cogs|%d vàng  ·  %d bánh răng
%d / %d   ·   Reward %d gold, %d cogs|%d / %d   ·   Thưởng %d vàng, %d bánh răng
FIGHT BOSS|ĐẤU TRÙM
REROLL  ·  1 TOKEN|ĐỔI  ·  1 VÉ
REROLL  ·  %d GOLD|ĐỔI  ·  %d VÀNG
MILESTONE CHESTS  ·  next in %d claim(s)|RƯƠNG CỘT MỐC  ·  còn %d lần nhận thưởng
No chest waiting.|Không có rương chờ mở.
OPEN CHEST %d|MỞ RƯƠNG %d
%s first-clear item is waiting for a free place.|%s đang chờ chỗ trống để trao thưởng vượt màn lần đầu.
%d more waiting for a free place.|Còn %d món đang chờ chỗ trống.
Void Threshold first clear grants Gold. Other chests grant Silver.|Lần đầu vượt Ngưỡng hư không nhận đồ Vàng. Các rương khác cho đồ Bạc.
%d of %d reached|Đã đạt %d/%d
%d gold|%d vàng
%d cogs|%d bánh răng
EARLIER   %s   ·   reached before milestones, no reward|TỪ TRƯỚC   %s   ·   đã đạt trước khi có cột mốc, không có thưởng
Not available right now. Try again.|Tạm thời không khả dụng. Hãy thử lại.
Stock refreshed.|Đã đổi hàng.
Reroll token added.|Đã nhận vé đổi nhiệm vụ.
Chest opened. Its %s item is in your Pack.|Đã mở rương. Đồ %s đã vào túi.
Refresh|Đổi hàng
Clear Area 02 to unlock the Void Merchant.|Vượt khu vực 02 để mở thương nhân Hư Không.
Rotation|Đợt hàng
Free refresh in %d Farm cycles  ·  Replaces unsold stock|Đổi hàng miễn phí sau %d vòng cày  ·  Thay toàn bộ hàng chưa bán
Replace all unsold stock and restart the 10-cycle timer?|Thay toàn bộ hàng chưa bán và đếm lại 10 vòng?
PAY %d GOLD|TRẢ %d VÀNG
REFRESH  ·  %d GOLD|ĐỔI HÀNG  ·  %d VÀNG
Bounty reroll token  ·  %d / 3|Vé đổi nhiệm vụ  ·  %d / 3
Your next reroll uses one token in place of gold.|Lần đổi tiếp theo dùng một vé thay cho vàng.
%s  ·  %s  ·  Tier %d|%s  ·  %s  ·  Bậc %d
Affix|Thuộc tính phụ
BUY  ·  %d GOLD|MUA  ·  %d VÀNG
Sold|Đã bán
No eligible stock|Không có hàng phù hợp
Token cap|Đã đủ vé
Need %d gold|Cần %d vàng
Reach level %d|Đạt cấp %d
Ready for Rank I|Sẵn sàng lên bậc I
Ready to Rank|Sẵn sàng thăng bậc
Commit a Rank I profession|Chọn nghề bậc I
%s mastery %d|%s tinh thông cấp %d
First Silver item|Món đồ Bạc đầu tiên
First Gold item|Món đồ Vàng đầu tiên
First salvage|Lần đầu phân giải
Claim %d bounties|Nhận thưởng %d nhiệm vụ
Veteran|Cựu binh
Voidwalker|Lữ khách Hư Không
Undiscovered|Chưa khám phá
Wave %d · Tier %d|Đợt %d · Bậc %d
Level %d · %s|Cấp %d · %s
Boss · %s|Trùm · %s
Mastered|Đã tinh thông
Studied|Đã nghiên cứu
Seen|Đã gặp
Miniboss|Trùm phụ
Enemy|Quái
Credited kills · %d|Số lần hạ được tính · %d
Study after %d kills|Nghiên cứu sau %d lần hạ
Base drop chance · %.2f%%   Frontier · %.2f%%|Tỉ lệ rơi cơ bản · %.2f%%   Tiền tuyến · %.2f%%
Tier %d · %s|Bậc %d · %s
Eligible|Đủ điều kiện
Source|Nguồn
%s %s · Range %d–%d · Seen %d–%d|%s %s · Khoảng %d–%d · Đã thấy %d–%d
Earned after %d credited kills. Cosmetic only.|Nhận sau %d lần hạ được tính. Chỉ để trang trí.
Equipped score  %d|Điểm đang mặc  %d
Pinned · %s     Title · %s|Đã ghim · %s     Danh hiệu · %s
Nothing discovered yet.|Chưa khám phá được gì.
Could not save. Close and reopen the Codex to retry.|Lưu thất bại. Đóng rồi mở lại sổ tay để thử lại.
Saved for this character.|Đã lưu cho nhân vật này.
Character rules   ·   Saved on Apply|Quy tắc nhân vật   ·   Lưu khi áp dụng
AUTO ON|BẬT TỰ ĐỘNG
AUTO OFF|TẮT TỰ ĐỘNG
Inactive · Empty slot|Chưa dùng · Ô trống
Priority runs from top to bottom. All conditions in a row must match. Use separate rows for OR.|Ưu tiên từ trên xuống. Mỗi dòng cần thỏa mọi điều kiện. Tách dòng để dùng HOẶC.
Test|Thử
Sample   ·   25% HP, 60 resource, boss and two guards within 100. Equipped slots ready.|Mẫu   ·   25% máu, 60 tài nguyên, trùm và 2 lính trong tầm 100. Các kỹ năng đã gắn đều sẵn sàng.
Replace unsaved rules?|Thay các quy tắc chưa lưu?
Keep editing|Sửa tiếp
Replace rules|Thay quy tắc
Reset to class default|Khôi phục mặc định của nghề
Apply and save|Áp dụng và lưu
+ Add rule|+ Thêm quy tắc
%d× last run|%d lần ở trận trước
New rule|Quy tắc mới
Copy|Sao chép
Remove|Xóa
%d+ enemies within %d|Từ %d quái trong tầm %d
EDIT RULE   %02d|SỬA QUY TẮC   %02d
IF|NẾU
+ Condition|+ Điều kiện
THEN|THÌ
Done|Xong
First %s   ·   Target %s   ·   Blocked %s   ·   %s %s|Ưu tiên %s   ·   Mục tiêu %s   ·   Bị chặn %s   ·   %s %s
Elite|Tinh anh
Ranged|Đánh xa
Fallback|Dự phòng
Cast|Thi triển
Could not apply. Reopen Tactics to refresh the character.|Không thể áp dụng. Mở lại Chiến thuật để cập nhật nhân vật.
Aggressive|Tấn công
Balanced|Cân bằng
Defensive|Phòng thủ
Self HP Below|Máu bản thân dưới
Self HP Above|Máu bản thân trên
Resource At Least|Tài nguyên tối thiểu
Enemies Within|Quái trong tầm
Target Is|Mục tiêu là
Target HP Below|Máu mục tiêu dưới
Target HP Above|Máu mục tiêu trên
Slot Ready|Ô sẵn sàng
Status Missing|Thiếu trạng thái
Class 1|Nghề 1
Class 2|Nghề 2
Hold|Giữ
Retarget|Đổi mục tiêu
Stance|Thế đánh
Any|Bất kỳ
Nearest|Gần nhất
Lowest HP|Ít máu nhất
Highest HP|Nhiều máu nhất
Elite First|Ưu tiên tinh anh
Boss First|Ưu tiên trùm
Close In|Áp sát
Kite|Thả diều
Count|Số lượng
Out of reach|Ngoài tầm
Preview the equipped branch before choosing Rank I.|Xem trước nhánh vũ khí đang dùng trước khi chọn nghề bậc I.
Lv %d / %d|Cấp %d / %d
Boss cleared · saving|Đã hạ trùm · đang lưu
RANK I ARSENAL  ·  LOCKED, COMING IN RANK I|KHO VŨ KHÍ BẬC I  ·  MỞ KHI LÊN BẬC I
Level 30 + Foundation Boss clear (Area 03)|Đạt cấp 30 và hạ trùm cơ bản ở khu 03
Unlocks at Level 30 + Foundation Boss clear (Area 03).|Mở khi đạt cấp 30 và hạ trùm cơ bản ở khu 03.
Unlocks: Level 30 + Foundation Boss clear (Area 03)|Điều kiện mở khóa: Đạt cấp 30 và hạ trùm cơ bản ở khu 03
Not obtainable yet.|Hiện chưa thể nhận.
%s. Not obtainable yet.|%s. Hiện chưa thể nhận.
Mastery Lv.%d|Tinh thông cấp %d
%d%% to Lv %d|%d%% đến cấp %d
%d branch SP|%d điểm nhánh
+%s Physical and Magic ATK|+%s công vật lý và công phép
Normal attacks splash to nearby enemies (%s damage)|Đòn thường gây sát thương lan lên kẻ địch gần đó (%s sát thương)
Slot %d|Ô %d
AUTO-CAST  ·  SLOT 1 FIRST|TỰ DÙNG  ·  ƯU TIÊN Ô 1
Clear Slot 1. If Slot 2 is filled, it moves up to Slot 1.|Gỡ chiêu ở ô 1. Nếu ô 2 có chiêu, chiêu đó sẽ chuyển lên ô 1.
Clear Slot 2.|Gỡ chiêu ở ô 2.
Skill points: %d|Điểm kỹ năng: %d
Core passive, always on: %s|Nội tại luôn có hiệu lực: %s
Rank %d/%d|Mức %d/%d
Rank %d of %d|Mức %d trên %d
Rank I · Lv.%d|Bậc I · Cấp %d
No skill selected|Chưa chọn kỹ năng
Refund all · %d gold|Hoàn toàn bộ điểm · %d vàng
Refund for %d gold|Hoàn điểm với %d vàng
Not available yet|Chưa mở
Max rank|Đã đạt mức tối đa
Skill data cannot be read|Không đọc được dữ liệu kỹ năng
No profession|Chưa chọn nghề
Skills unlock with a Rank I profession.|Chọn nghề bậc I để mở kỹ năng.
%s skills are not available yet. Your points are kept.|Kỹ năng của %s chưa mở. Bạn vẫn giữ nguyên điểm.
Nothing learned to refund|Chưa học kỹ năng nào để hoàn điểm
Needs %d gold, you have %d|Cần %d vàng, bạn có %d
Refund needs %d gold|Cần %d vàng để hoàn điểm
Refund %d learned skills (%d SP) and empty both slots? Costs %d of your %d gold.|Hoàn điểm cho %d kỹ năng đã học (%d điểm) và gỡ chiêu ở cả hai ô? Tốn %d trong số %d vàng bạn có.
Refund %d learned skill (%d SP) and empty both slots? Costs %d of your %d gold.|Hoàn điểm cho %d kỹ năng đã học (%d điểm) và gỡ chiêu ở cả hai ô? Tốn %d trong số %d vàng bạn có.
Defeat Weeping Stag for a Skill Book|Hạ Hươu Than Khóc để nhận sách kỹ năng
Defeat Herald of the Void for a Skill Book|Hạ Sứ Giả Hư Không để nhận sách kỹ năng
Learn: %d SP|Học: %d điểm
Rank up: %d SP|Tăng mức: %d điểm
Learn (%d SP)|Học (%d điểm)
Rank up (%d SP)|Tăng mức (%d điểm)
Already in Slot %d|Đã gán vào ô %d
Only active skills use a slot|Chỉ gán được kỹ năng chủ động
Fill Slot 1 first|Gán chiêu vào ô 1 trước
Cannot be slotted|Không thể gán vào ô
Needs Lv.%d|Cần cấp %d
Needs %d SP spent in this branch|Cần dùng %d điểm trong nhánh này
Learn %s first|Học %s trước
Needs %d SP, you have %d|Cần %d điểm, bạn có %d
Capstone for %s|Tuyệt kỹ của %s
Already known|Đã học
Book %d/1|Sách %d/1
%d books available|Có %d sách
Active · %d %s · %s cooldown|Chủ động · %d %s · Hồi chiêu %s
Kills extend Rampage by 1s each, up to 4s|Mỗi lần hạ địch kéo dài Cuồng nộ thêm 1 giây, tối đa 4 giây
Normal hits strike one extra foe in a 60° cone during Frenzy|Khi Cuồng thú có hiệu lực, đòn thường đánh thêm một kẻ địch trong hình quạt 60°
Kill your marked target to halve remaining Mark for Death and Shadowstep cooldowns.|Hạ mục tiêu đã đánh dấu để giảm một nửa thời gian hồi còn lại của Dấu tử thần và Ảnh bộ.
Traverse up to %d distinct targets.|Lướt qua tối đa %d mục tiêu khác nhau.
%d hits|%d đòn
%d radius|bán kính %d
%s of base damage|%s sát thương cơ bản
%s splash to %d others within %d|Gây %s sát thương lan cho %d mục tiêu khác trong phạm vi %d
Final stun %s|Đòn cuối gây choáng %s
+%s cooldown|Tăng thời gian hồi thêm %s
Rank %d: %s|Mức %d: %s
Next rank: %s|Mức kế: %s
Max rank reached|Đã đạt mức tối đa
Can learn|Học được
Can raise|Tăng được
In a slot|Đã gắn ô
Requires|Yêu cầu
Requires %s|Cần học %s
%d points|%d điểm
%d/%d points|%d/%d điểm
Needs %d SP|Cần %d điểm
Needs a Skill Book|Cần sách kỹ năng
Equip slot %d|Gắn ô %d
In slot %d|Ở ô %d
Equip %d|Gắn ô %d
In %d|Ở ô %d
Replaces %s|Thay %s
Swaps with %s|Đổi chỗ với %s
Attack speed bonus|Tốc độ đánh cộng thêm
+%s to the first hit of your next normal|+%s cho đòn đầu của lần đánh thường kế tiếp
Stun for %s every %d landed normal attacks|Gây choáng %s sau mỗi %d đòn thường trúng đích
+%s timed Mana regeneration|+%s lượng ma lực hồi định kỳ
Second strike deals %s damage without reapplying armor break|Đòn thứ hai gây %s sát thương và không áp dụng lại hiệu ứng phá giáp
%s damage every %s for %s|Gây %s sát thương mỗi %s trong %s
first pulse|đợt đầu
each pulse|mỗi đợt
Stun for %s on first pulse|Gây choáng %s ở đợt đầu
%s Armor Break for %s on each pulse|Phá %s giáp trong %s ở mỗi đợt
+%s attack speed per %s missing HP|+%s tốc độ đánh với mỗi %s máu đã mất
+%s direct damage from %d units or farther|+%s sát thương trực tiếp ở khoảng cách từ %d đơn vị trở lên
+%s direct damage against targets with Slow or Burn|+%s sát thương trực tiếp lên mục tiêu bị làm chậm hoặc thiêu đốt
+%s attack speed per consecutive normal within 1s, up to 5 stacks|+%s tốc độ đánh với mỗi đòn thường liên tiếp trong 1 giây, tối đa 5 cộng dồn
Recover %s max HP after damage below %s HP, once per 30s|Hồi %s máu tối đa khi nhận sát thương khiến máu xuống dưới %s, mỗi 30 giây một lần
+%s direct damage against targets at %s HP or less|+%s sát thương trực tiếp lên mục tiêu còn tối đa %s máu
Blink behind a target within %d. +%s to the first hit of your next normal within %s.|Dịch ra sau mục tiêu trong tầm %d. Cộng %s cho đòn đầu của lần đánh thường kế tiếp trong %s.
Mark one target within %d.|Đánh dấu một mục tiêu trong tầm %d.
%s physical ATK to up to %d distinct targets, %d range per leg|Gây sát thương bằng %s công vật lý lên tối đa %d mục tiêu khác nhau, mỗi lần lướt xa %d
Move Speed (all ranks)|tốc độ di chuyển ở mọi bậc
lunge, %d contact range|lao tới, tầm tiếp xúc %d
cast range %d|tầm thi triển %d
up to %d target|tối đa %d mục tiêu
up to %d targets|tối đa %d mục tiêu
max %d targets|tối đa %d mục tiêu
+%d Rage per normal hit while it lasts|+%d Nộ mỗi đòn thường trúng đích khi hiệu ứng còn tác dụng
+%d Chi per normal hit while it lasts|+%d Khí mỗi đòn thường trúng đích khi hiệu ứng còn tác dụng
Physical ATK on impact and per pulse|công vật lý khi trúng đích và mỗi đợt sau đó
Magic ATK on impact and per pulse|công phép khi trúng đích và mỗi đợt sau đó
Every %s for %s|Mỗi %s trong %s
per hit|mỗi đòn
Impact|Khi trúng đích
Pulse|Mỗi đợt
Slow %s for %ss|Làm chậm %s trong %s giây
Slow %s for %ss per hit|Mỗi đòn làm chậm %s trong %s giây
%d range around you|phạm vi %d quanh bạn
%d radius at target|bán kính %d quanh mục tiêu
%d° cone, %d range|hình quạt %d°, tầm %d
%d° cone|hình quạt %d°
%d range|tầm %d
line %d long|đường thẳng dài %d
ring %d to %d around you|vành đai cách bạn từ %d đến %d
+%s attack speed for %s|+%s tốc độ đánh trong %s
Armor Break -%s Physical DEF for %s|Phá giáp, giảm %s phòng thủ vật lý trong %s
Stun for %s|Gây choáng trong %s
Slow -%s move speed for %s|Giảm %s tốc độ di chuyển trong %s
Burn for %s (%s Magic ATK every %s)|Thiêu đốt trong %s (gây sát thương bằng %s công phép mỗi %s)
Chi|Khí
Menu › Skill Build|Trình đơn › Bộ kỹ năng
Equip Slot %d in Menu › Skill Build|Gán chiêu vào ô %d trong Trình đơn › Bộ kỹ năng
Not enough %s|Không đủ %s
Auto-cast · Slot %d · %s|Tự dùng · Ô %d · %s
Ready in %ss|Sẵn sàng sau %s giây
Waiting for the current action|Đang chờ thao tác hiện tại kết thúc
Not available right now|Hiện không thể sử dụng
Crescent Slash|Trảm nguyệt
Ground Slam|Nện đất
Pounce|Vồ mồi
Shockwave Punch|Quyền xung kích
Bolt Burst|Liên nỏ
Piercing Arrow|Tên xuyên phá
Flurry|Loạn đao
Arcane Sigil|Ấn ma thuật
Chain Lightning|Sét liên hoàn
Spinning Dash|Lướt xoáy
+%s Physical ATK against full HP targets|+%s công vật lý lên mục tiêu đầy máu
+%s life steal on damage dealt|+%s hút máu theo sát thương gây ra
+%s timed Mana regen|+%s lượng ma lực hồi định kỳ
+%s direct damage vs large enemies and bosses|+%s sát thương trực tiếp lên quái lớn và trùm
+%s direct damage from behind|+%s sát thương trực tiếp từ phía sau
%s damage x%d hits|%s sát thương × %d đòn
%s total over %d hits + %s damage|Tổng %s qua %d đòn + %s sát thương
%s damage + %s to up to %d others|%s sát thương + %s lên tối đa %d mục tiêu khác
%s damage ×%d pulses|%s sát thương × %d đợt
on distinct targets|lên các mục tiêu khác nhau
total over %d hits|tổng cộng trong %d đòn
damage to up to %d enemies|sát thương lên tối đa %d kẻ địch
to up to %d others|lên tối đa %d mục tiêu khác
Sword normal attack|Đòn thường của kiếm
Sword active skill|Chiêu chủ động của kiếm
Sword passive|Nội tại của kiếm
Sword skill|Kỹ năng kiếm
Damage is %s stronger with a Sword equipped.|Sát thương tăng thêm %s khi dùng kiếm.
Attack speed bonus is %s stronger with a Sword equipped.|Tốc độ đánh cộng thêm tăng %s khi dùng kiếm.
Wand normal attack|Đòn thường của đũa phép
Wand active skill|Chiêu chủ động của đũa phép
Wand passive|Nội tại của đũa phép
Wand skill|Kỹ năng đũa phép
Damage is %s stronger with a Wand equipped.|Sát thương tăng thêm %s khi dùng đũa phép.
Attack speed bonus is %s stronger with a Wand equipped.|Tốc độ đánh cộng thêm tăng %s khi dùng đũa phép.
Slingshot normal attack|Đòn thường của ná
Slingshot active skill|Chiêu chủ động của ná
Slingshot passive|Nội tại của ná
Slingshot skill|Kỹ năng ná
Damage is %s stronger with a Slingshot equipped.|Sát thương tăng thêm %s khi dùng ná.
Attack speed bonus is %s stronger with a Slingshot equipped.|Tốc độ đánh cộng thêm tăng %s khi dùng ná.
Dagger normal attack|Đòn thường của dao găm
Dagger active skill|Chiêu chủ động của dao găm
Dagger passive|Nội tại của dao găm
Dagger skill|Kỹ năng dao găm
Damage is %s stronger with a Dagger equipped.|Sát thương tăng thêm %s khi dùng dao găm.
Attack speed bonus is %s stronger with a Dagger equipped.|Tốc độ đánh cộng thêm tăng %s khi dùng dao găm.
Stronger with a Dagger equipped|khi dùng dao găm
Gloves normal attack|Đòn thường của găng
Gloves active skill|Chiêu chủ động của găng
Gloves passive|Nội tại của găng
Gloves skill|Kỹ năng găng
Damage is %s stronger with Gloves equipped.|Sát thương tăng thêm %s khi dùng găng.
Attack speed bonus is %s stronger with Gloves equipped.|Tốc độ đánh cộng thêm tăng %s khi dùng găng.
Hammer normal attack|Đòn thường của búa
Hammer active skill|Chiêu chủ động của búa
Hammer passive|Nội tại của búa
Hammer skill|Kỹ năng búa
Damage is %s stronger with a Hammer equipped.|Sát thương tăng thêm %s khi dùng búa.
Attack speed bonus is %s stronger with a Hammer equipped.|Tốc độ đánh cộng thêm tăng %s khi dùng búa.
Stronger with a Hammer equipped|khi dùng búa
Saber normal attack|Đòn thường của đao
Saber active skill|Chiêu chủ động của đao
Saber passive|Nội tại của đao
Saber skill|Kỹ năng đao
Damage is %s stronger with a Saber equipped.|Sát thương tăng thêm %s khi dùng đao.
Attack speed bonus is %s stronger with a Saber equipped.|Tốc độ đánh cộng thêm tăng %s khi dùng đao.
Stronger with a Saber equipped|khi dùng đao
Claws normal attack|Đòn thường của vuốt
Claws active skill|Chiêu chủ động của vuốt
Claws passive|Nội tại của vuốt
Claws skill|Kỹ năng vuốt
Damage is %s stronger with Claws equipped.|Sát thương tăng thêm %s khi dùng vuốt.
Attack speed bonus is %s stronger with Claws equipped.|Tốc độ đánh cộng thêm tăng %s khi dùng vuốt.
Stronger with Claws equipped|khi dùng vuốt
Knuckle Dusters normal attack|Đòn thường của tay gấu
Knuckle Dusters active skill|Chiêu chủ động của tay gấu
Knuckle Dusters passive|Nội tại của tay gấu
Knuckle Dusters skill|Kỹ năng tay gấu
Damage is %s stronger with Knuckle Dusters equipped.|Sát thương tăng thêm %s khi dùng tay gấu.
Attack speed bonus is %s stronger with Knuckle Dusters equipped.|Tốc độ đánh cộng thêm tăng %s khi dùng tay gấu.
Stronger with Knuckle Dusters equipped|khi dùng tay gấu
Rod normal attack|Đòn thường của trượng
Rod active skill|Chiêu chủ động của trượng
Rod passive|Nội tại của trượng
Rod skill|Kỹ năng trượng
Damage is %s stronger with a Rod equipped.|Sát thương tăng thêm %s khi dùng trượng.
Attack speed bonus is %s stronger with a Rod equipped.|Tốc độ đánh cộng thêm tăng %s khi dùng trượng.
Stronger with a Rod equipped|khi dùng trượng
Spellbook normal attack|Đòn thường của sách phép
Spellbook active skill|Chiêu chủ động của sách phép
Spellbook passive|Nội tại của sách phép
Spellbook skill|Kỹ năng sách phép
Damage is %s stronger with a Spellbook equipped.|Sát thương tăng thêm %s khi dùng sách phép.
Attack speed bonus is %s stronger with a Spellbook equipped.|Tốc độ đánh cộng thêm tăng %s khi dùng sách phép.
Stronger with a Spellbook equipped|khi dùng sách phép
Bow normal attack|Đòn thường của cung
Bow active skill|Chiêu chủ động của cung
Bow passive|Nội tại của cung
Bow skill|Kỹ năng cung
Damage is %s stronger with a Bow equipped.|Sát thương tăng thêm %s khi dùng cung.
Attack speed bonus is %s stronger with a Bow equipped.|Tốc độ đánh cộng thêm tăng %s khi dùng cung.
Stronger with a Bow equipped|khi dùng cung
Crossbow normal attack|Đòn thường của nỏ
Crossbow active skill|Chiêu chủ động của nỏ
Crossbow passive|Nội tại của nỏ
Crossbow skill|Kỹ năng nỏ
Damage is %s stronger with a Crossbow equipped.|Sát thương tăng thêm %s khi dùng nỏ.
Attack speed bonus is %s stronger with a Crossbow equipped.|Tốc độ đánh cộng thêm tăng %s khi dùng nỏ.
Stronger with a Crossbow equipped|khi dùng nỏ
Dual Blades normal attack|Đòn thường của song đao
Dual Blades active skill|Chiêu chủ động của song đao
Dual Blades passive|Nội tại của song đao
Dual Blades skill|Kỹ năng song đao
Damage is %s stronger with Dual Blades equipped.|Sát thương tăng thêm %s khi dùng song đao.
Attack speed bonus is %s stronger with Dual Blades equipped.|Tốc độ đánh cộng thêm tăng %s khi dùng song đao.
Stronger with Dual Blades equipped|khi dùng song đao
Curved Sword normal attack|Đòn thường của kiếm cong
Curved Sword active skill|Chiêu chủ động của kiếm cong
Curved Sword passive|Nội tại của kiếm cong
Curved Sword skill|Kỹ năng kiếm cong
Damage is %s stronger with a Curved Sword equipped.|Sát thương tăng thêm %s khi dùng kiếm cong.
Attack speed bonus is %s stronger with a Curved Sword equipped.|Tốc độ đánh cộng thêm tăng %s khi dùng kiếm cong.
Stronger with a Curved Sword equipped|khi dùng kiếm cong
Armor Break for|phá giáp trong
Burn for|thiêu đốt trong
Chi per normal hit while it lasts|Khí mỗi đòn thường trúng đích khi hiệu ứng còn tác dụng
Every|Mỗi
Final stun|Đòn cuối gây choáng
HP or less|máu trở xuống
Kills extend Rampage by|Mỗi lần hạ địch kéo dài Cuồng nộ thêm
Magic ATK every|công phép mỗi
Normal hits strike one extra foe in a|Đòn thường đánh thêm một kẻ địch trong góc
Rage per normal hit while it lasts|Nộ mỗi đòn thường trúng đích khi hiệu ứng còn tác dụng
Recover|Hồi
Second strike deals|Đòn thứ hai gây
Slow|Làm chậm
Traverse up to|Lướt qua tối đa
all ranks|mọi bậc
around you|quanh bạn
attack speed per consecutive normal within|tốc độ đánh mỗi đòn thường liên tiếp trong
cone during Frenzy|khi Cuồng thú có hiệu lực
contact range|tầm tiếp xúc
damage every|sát thương mỗi
damage without reapplying armor break|sát thương và không áp dụng lại phá giáp
direct damage against targets at|sát thương trực tiếp lên mục tiêu còn
direct damage against targets with Slow or Burn|sát thương trực tiếp lên mục tiêu bị làm chậm hoặc thiêu đốt
direct damage from|sát thương trực tiếp từ khoảng cách
distinct targets|mục tiêu khác nhau
landed normal attacks|đòn thường trúng đích
lunge|lao tới
max HP after damage below|máu tối đa khi nhận sát thương khiến máu xuống dưới
move speed for|tốc độ di chuyển trong
of base damage|sát thương cơ bản
once per|một lần mỗi
others within|mục tiêu khác trong phạm vi
physical ATK to up to|công vật lý lên tối đa
range per leg|tầm mỗi lần lướt
s each| giây mỗi lần
s every| giây sau mỗi
s for| giây trong
s on each pulse| giây mỗi đợt
s on first pulse| giây ở đợt đầu
s per hit| giây mỗi đòn
splash to|sát thương lan lên
stacks|cộng dồn
units or farther|đơn vị trở lên
%s normal attack · %s damage|Đòn thường của %s · %s sát thương
+ %s to up to %d others|+ %s lên tối đa %d mục tiêu khác
x%d hits|×%d đòn
%s  ·  AUTO|%s  ·  TỰ ĐỘNG
%s  ·  EQUIPPED|%s  ·  ĐANG DÙNG
Arsenal|Kho vũ khí
Unlocks at %s.|Mở khi đạt %s.
Lv.30|Cấp 30
%s · Tier %s|%s · Bậc %s
%s · Rank I · Lv.%d|%s · Bậc I · Cấp %d
%d SP spent|Đã dùng %d điểm
%s: %d SP|%s: %d điểm
%s (%d SP)|%s (%d điểm)
+%s timed %s regeneration|+%s lượng %s hồi định kỳ
%s damage|%s sát thương
%s damage every %s for %s, %s|Gây %s sát thương mỗi %s trong %s, %s
+%s direct damage against targets with %s|+%s sát thương trực tiếp lên mục tiêu bị %s
Mark one target within %d. %s|Đánh dấu một mục tiêu trong tầm %d. %s
+%d %s per normal hit while it lasts|+%d %s mỗi đòn thường trúng đích khi hiệu ứng còn tác dụng
on impact and per pulse|khi trúng đích và ở mỗi đợt sau đó
%s, cast range %d, max %d targets|%s, tầm thi triển %d, tối đa %d mục tiêu
%s cooldown|hồi chiêu %s
%s cooldown  [Q]|hồi chiêu %s  [Q]
%s damage to up to %d enemies|%s sát thương lên tối đa %d kẻ địch
%s Physical ATK x%d hits|%s công vật lý × %d đòn
%s Magic ATK x%d hits|%s công phép × %d đòn
%s Physical ATK|%s công vật lý
%s Magic ATK|%s công phép
Slow or Burn|làm chậm hoặc thiêu đốt
Magic ATK per pulse|công phép mỗi đợt
Physical ATK per pulse|công vật lý mỗi đợt
Magic ATK on impact|công phép khi trúng đích
Physical ATK on impact|công vật lý khi trúng đích
On impact|khi trúng đích
Ready in|Sẵn sàng sau
Autocast|Tự dùng
Weapon skill|Kỹ năng vũ khí
For|trong
Hasted %s|%s nhanh nhẹn
Armored %s|%s bọc giáp
Vampiric %s|%s hút máu
Volatile %s|%s dễ nổ
Rust Skirmisher %s|%s du kích gỉ sét
Forge Breaker %s|%s phá lò
Cinder Bomber|Lính ném bom
Ash Caller|Kẻ gọi tro
Bell Ringer|Kẻ rung chuông
Undertow|Dòng ngầm
Riveter|Thợ tán đinh
Vent Keeper|Lính gác lò
Turret|Ụ pháo
War Charge|Xung phong
Ember Storm|Bão tàn lửa
Bell Toll|Chuông ngân
Tidal Wave|Sóng thần
Deploy Turrets|Đặt ụ pháo
Overheat|Quá nhiệt
Antler Sweep|Quét sừng
Petal Volley|Mưa cánh hoa
Lament|Ai oán
Shelter inside|Nấp bên trong
Blink Strike|Đòn dịch chuyển
Collapse|Sụp đổ
Stay inside|Ở yên bên trong
Void Bolt|Tia hư không
EXTENDED EXPOSED +30%|KÉO DÀI SUY YẾU +30%
VENT +1S|XẢ NHIỆT +1 GIÂY
Break the rift · %ds|Phá khe nứt · %d giây
Coal Warden|Hộ vệ than
Drowned Prior|Tu sĩ chết đuối
Iron Bailiff|Chấp pháp sắt
Briar Hart|Hươu gai
Rift Keeper|Kẻ giữ khe nứt
Pack full: %s on the floor|Túi đầy, %s ở trên sân
Pack full: %s lost|Túi đầy, mất %s
FOUND %s|NHẶT ĐƯỢC %s
INVENTORY FULL — %s ON THE FLOOR|TÚI ĐẦY — %s TRÊN SÂN
INVENTORY FULL — %s LOST|TÚI ĐẦY — MẤT %s
Target Is %s|Mục tiêu là %s
Slot Ready %s|Ô sẵn sàng %s
Status Missing %s|Thiếu trạng thái %s
Cast %s|Thi triển %s
Hold %s|Giữ %s
Retarget %s|Đổi mục tiêu sang %s
Stance %s|Thế đánh %s
Stun|Choáng
Burn|Thiêu đốt
Haste|Tăng tốc
Pct|Tỉ lệ
class_1|Nghề 1
class_2|Nghề 2
Busy|Đang bận
per pulse|mỗi đợt
Simulation|Mô phỏng
Return to Normal|Về chế độ thường
Simulation · low power|Mô phỏng · tiết kiệm tài nguyên
Arena visuals paused; combat continues.|Tạm tắt hiển thị trận; chiến đấu vẫn tiếp diễn.
Session earnings|Thu được trong phiên
Current profile|Nhân vật hiện tại
Direct Gold|Vàng trực tiếp
Direct Cogs|Bánh răng trực tiếp
Gross XP|Tổng KN kiếm được
Applied XP|KN đã cộng
Reserved XP|KN dự trữ
Capped XP|KN vượt giới hạn
XP breakdown incomplete|Chưa đủ dữ liệu phân loại KN
Currency breakdown incomplete|Chưa đủ dữ liệu phân loại tiền
First-clear bonus|Thưởng vượt lần đầu
Filtered loot bonus|Thưởng lọc đồ
Wallet overflow|Vượt giới hạn ví
Floor pending|Đồ đang trên sân
Floor lost|Đồ trên sân đã mất
Items admitted|Đồ đã thu nhận
Loot rejected|Đồ không nhận được
Rift Cogs|Bánh răng từ khe nứt
Rift Silver|Đồ Bạc từ khe nứt
Pending Silver|Đồ Bạc chờ nhận
Simulation time|Thời gian mô phỏng
Wall time (includes pauses)|Thời gian thực (kể cả tạm dừng)
Checkpoint pending|Đang chờ lưu
Unsaved progress|Tiến trình chưa lưu
Saved|Đã lưu
Return to Normal to use other controls.|Về chế độ thường để dùng chức năng khác.
Close open panels and wait for pending actions.|Đóng bảng đang mở và chờ thao tác hoàn tất.
Visual restore is unavailable.|Chưa thể khôi phục hiển thị trận.
No active session|Không có phiên đang chạy
Frozen session|Phiên đã dừng
Kills|Quái đã hạ
Deaths|Lần tử trận
Current wallet|Ví hiện tại
Cycle|Vòng
Unknown|Chưa rõ
Run|Phiên chiến đấu
Class|Nghề
Class resource|Tài nguyên nghề
Unclassified XP|KN chưa phân loại
Gold / Cogs|Vàng / Bánh răng
Checkpoint|Trạng thái lưu
Items filtered|Đồ đã lọc
Too many active threats to restore safely.|Quá nhiều mối nguy để hiện lại trận an toàn.
Rank II|Bậc II
Rank III|Bậc III
%s · RANK II|%s · BẬC II
%s · RANK III|%s · BẬC III
Lv.%d · Rank II · %s|Cấp %d · Bậc II · %s
Lv.%d · Rank III · %s|Cấp %d · Bậc III · %s
Promote to Rank II|Thăng lên bậc II
Promote to Rank III|Thăng lên bậc III
Promote|Thăng bậc
%d missing|Còn thiếu %d
Level %d / %d|Cấp %d / %d
Void Rift floor %d / %d|Tầng khe nứt hư không %d / %d
Class Fragments %d / %d|Mảnh nghề %d / %d
Gear Score %d / %d|Điểm trang bị %d / %d
Met|Đạt
Missing|Thiếu
Each Herald of the Void clear counts as one Class Fragment.|Mỗi lần hạ Sứ Giả Hư Không được tính một mảnh nghề.
Class, gear and skills are kept. Banked EXP buys at most 5 levels.|Giữ nguyên nghề, trang bị và kỹ năng. EXP dự trữ đổi được tối đa 5 cấp.
The promotion is permanent.|Không thể hoàn tác việc thăng bậc.
Waiting for the save. Try again shortly.|Đang chờ lưu. Hãy thử lại sau giây lát.
Meet every requirement to promote.|Đạt đủ mọi yêu cầu để thăng bậc.
Cannot promote yet. Check the requirements.|Chưa thể thăng bậc. Hãy xem lại yêu cầu.
Promoted to %s. %d points refunded. Place them before you start.|Đã lên %s. Hoàn %d điểm. Hãy cộng điểm trước khi bắt đầu.
%d unspent attribute points. Place them before you start.|Còn %d điểm thuộc tính chưa dùng. Hãy cộng điểm trước khi bắt đầu.
%d unspent attribute point. Place it before you start.|Còn %d điểm thuộc tính chưa dùng. Hãy cộng điểm trước khi bắt đầu.
Could not save. Nothing changed.|Không lưu được. Không có gì thay đổi.
Auto-cast order: slot 1, slot 2, slot 3, weapon skill.|Thứ tự tự thi triển: ô 1, ô 2, ô 3, kỹ năng vũ khí.
Auto-cast order: slot 1, slot 2, slot 3, slot 4, weapon skill.|Thứ tự tự thi triển: ô 1, ô 2, ô 3, ô 4, kỹ năng vũ khí.
Clear Slot %d.|Gỡ chiêu ở ô %d.
Clear Slot %d. Later skills move up one slot.|Gỡ chiêu ở ô %d. Các chiêu phía sau chuyển lên một ô.
Refund %d learned skills (%d SP) and empty all %d slots? Costs %d of your %d gold.|Hoàn điểm cho %d kỹ năng đã học (%d điểm) và gỡ chiêu ở cả %d ô? Tốn %d trong số %d vàng của bạn.
Refund %d learned skill (%d SP) and empty all %d slots? Costs %d of your %d gold.|Hoàn điểm cho %d kỹ năng đã học (%d điểm) và gỡ chiêu ở cả %d ô? Tốn %d trong số %d vàng của bạn.
Promotion not applied: this request is out of date. Nothing changed.|Chưa thăng bậc: yêu cầu này đã cũ. Không có gì thay đổi.
Class 3|Nghề 3
Class 4|Nghề 4
class_3|Nghề 3
class_4|Nghề 4
"""
