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
		_words[key] = value
		_words[key.to_upper()] = value.to_upper()
		_words[key.to_lower()] = value.to_lower()


func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var source := String(src_message)
	if _words.has(source):
		return StringName(_words[source])
	if source.contains("\n"):
		var lines := source.split("\n")
		for index: int in lines.size():
			var translated := _get_message(lines[index], _context)
			if not translated.is_empty():
				lines[index] = String(translated)
		return StringName("\n".join(lines))
	var result := ""
	var cursor := 0
	for part: RegExMatch in _parts.search_all(source):
		var token := part.get_string()
		if not _words.has(token):
			token = token.to_lower()
			if not _words.has(token):
				continue
		result += source.substr(cursor, part.get_start() - cursor) + String(_words[token])
		cursor = part.get_end()
	if cursor == 0:
		return &""
	var translated_line := result + source.substr(cursor)
	return StringName(translated_line.replace("Cấp.", "Cấp ").replace("cấp.", "cấp ").replace("CẤP.", "CẤP "))


const MESSAGES := """
Guide|Hướng dẫn
Replay tips|Xem lại hướng dẫn
Choose Rank I Class|Chọn nghề bậc I
Open Pack and equip a supplied Base trial weapon.|Mở túi và trang bị một vũ khí thử nghiệm cơ bản.
Open Pack and equip your class trial weapon.|Mở túi và trang bị vũ khí thử nghiệm của nghề.
Open Pack and equip a Sword or Wand.|Mở túi và trang bị kiếm hoặc đũa phép.
Tier I|Bậc I
Tier II|Bậc II
Tier III|Bậc III
Tier II +|Từ bậc II
Starter|Khởi đầu
Different slot|Khác vị trí
Swap weapons in battle.|Trong trận chỉ có thể đổi vũ khí.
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
Pause|Tạm dừng
Paused|Tạm dừng
Retry|Thử lại
Retry save|Lưu lại
Leave|Rời trận
Stop|Dừng
Return to Menu|Về menu
Retry this wave|Thử lại đợt này
Stop, save and return to the menu|Dừng, lưu và về menu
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
In menu|Trong menu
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
Mana|Mana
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
Rank up|Nâng bậc
Next rank|Bậc tiếp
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
Skill points can be refunded for gold in the menu|Dùng vàng để hoàn điểm trong menu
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
"""
