# Làm mới hình vật phẩm: mốc bàn giao đầu vào 22/12/2026

Mở [danh sách từng ID](INTAKE.csv). Đây là **mốc trước khi vẽ**, không phải báo cáo hoàn tất. Kết quả mới phải ghi riêng từng ID là **đã đổi**, **giữ có đối chiếu**, **không đạt** hoặc **HOLD**; không cộng lại 18 revision của [lượt trước](../tier-art-20261222-second-style-pass/README.md) vào tiến độ mới.

| Khi so sánh tại cùng kích thước | T1 | T2 | T3 | Tổng yêu cầu / có mẫu |
|---|---:|---:|---:|---:|
| Đồ dùng chung (7 slot) | 7 | 7 | 7 | 21 / 21 |
| Vũ khí (hình cầm + icon đi chung một ID) | 5 | 15 | 15 | 35 / 33 |
| Gói VFX (không phải vật phẩm, không đếm từng frame) | 5 | 15 | 15 | 35 / 35 |
| **Tất cả** | **17** | **37** | **37** | **91 / 89** |

**Vật phẩm thật sự là 56 thiết kế, hiện có 54 mẫu.** Mẫu T3 Crossbow và T3 Knuckle Dusters vẫn thiếu; giữ nguyên HOLD, không giao vẽ lại, không ghép stand-in. Hiệu ứng trừu tượng đã có không lấp hai khoảng trống. 15 biểu tượng kỹ năng và giao diện kho sẽ đối chiếu riêng, không tăng tổng số vật phẩm. Woodcrest Bow lưu trữ không phải vũ khí Base. Không đếm Bronze/Silver/Gold thành tier.

## Phần thay đổi cần nhìn thấy

- Nhóm đồ mặc: icon phải nhận ra trên nền ô kho thật ở **32 pixel vật lý**, không cần nhờ màu rarity. T1 giữ một hình khối chính; T2 cho thấy lớp vật liệu thứ hai; T3 đổi đường viền. Kiểm tra phần thật sự đeo được lên rig trong cảnh thử, cả hai hướng ở 720p/1080p; nhẫn và dây chuyền là icon-only. Pilot: giáp bảo vệ cẳng tay T3 chìm ở 32px, không được biến thành vũ khí Gloves.
- Nhóm vũ khí: so hình đang cầm **và** biểu tượng riêng. Giữ grip, độ dài, lớp và góc; hình trên diện tích thật quyết định, không dựa vào zoom. Pilot: Bow T3 quá tối và mảnh so với Bow T2. Với họ chưa có động tác, chỉ kết luận tư thế tĩnh.
- Nhóm hiệu ứng: so hình riêng ở lúc mở, di chuyển, chạm và tan khi những pha đó có thật. Pilot: điểm chạm đầu T3 Slingshot thiếu lõi sáng ở 720p. Phân biệt thử bằng sự kiện thật với phase deck tách rời; không dựng kỹ năng hoặc tác động chiến đấu mới để làm ảnh.
- Hai sheet của chủ dự án ở commit `f1e12ca14c76d480e7a2d08a876c2e32d2431c65` chỉ để tham khảo tương phản, mặt sáng và khoảng trống. Không chép hình, icon, viền, bố cục hay đưa sheet vào gói game.
- Mỗi bản mới phải có provenance, revision riêng, pack và validator của `void-production-art`, so với bản được chọn trước đó. **Ảnh đẹp, pass cấu trúc, pass cảnh trình diễn, được chủ dự án duyệt, và đã vào game** là năm trạng thái khác nhau.

## Ranh giới đưa vào game

Baseline art `d51c980600257b6d6018f5862975ab5f007cdfcf`. Main `04761928f20d847de56c902ccd579ecd0ae5971d`; dev `2c60371d8a960e60fdf294a39571361044039f90`. [PR #3](https://github.com/rua-den/void-rebirth/pull/3) là draft ở `6abb61ec164973bc1cbfcf1ead94b74bfeba9acf`; CI #106 xanh cho bản cũ, không phải kiểm thử thay đổi của lượt này. Native Windows/iGPU chưa chạy.

1. Ba họa sĩ gom art vào **một** nhánh review `art/production-assets`; mỗi ID/revision là một commit nguyên tử được xác minh byte từ remote. Không đưa cả nhánh art hay các reference vào main.
2. Hai dev ở chế độ đọc đến mốc nghiệm thu art: một người xem hiển thị Pack/Stash/loadout/tooltip, người còn lại xem vật cầm, VFX và đường kiểm thử. W2 hiện nhận đúng năm template vũ khí T1; bảy slot khác không có vật phẩm thực tế vào game. Rarity không chọn art T2/3. Không sửa drop, cơ chế trang bị, save, damage, mốc sự kiện hay rig. Bản xem riêng không được gọi là “đã mặc trong game”.
3. Khi đã đủ điều kiện, tách các bản **được duyệt** vào nhánh tích hợp đang có, giữ nguyên đối chiếu W1 và đường quay về hình stock. Chạy CI, regression, F5, Pack/Stash/loadout và các sự kiện đánh thật trên *đúng SHA*; tách kết quả Linux khỏi native Windows/iGPU, build xuất và chấp thuận hình của chủ dự án. Giữ main/PR ở HOLD trước khi qua đủ cổng. Hai thiết kế còn thiếu ngăn kết luận hoàn tất toàn bộ.
