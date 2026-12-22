# VOID REBIRTH · Hình vật phẩm ngày 22/12/2026

**Đã đối chiếu 54/56 thiết kế vật phẩm ở kích thước thật: 30 có hình mới, 24 giữ mẫu sau đối chiếu. Hai mẫu T3 chưa có. Đây là nhánh xem art, không phải bản đã vào main.**

[**Xem 21 món mặc**](WARDROBE_21_NATIVE.png) · [**Năm vũ khí Base trước / sau**](FIVE_PLAYABLE_NATIVE_BEFORE_AFTER.png) · [**Video thao tác thật Pack → equip → đánh**](T1_WOODEN_SLINGSHOT_LINUX_PLAYTEST.mp4) · [**Danh sách đầy đủ từng ID**](RESULTS.csv)

| Nội dung | Yêu cầu | Có art | Đổi ở lượt này | Giữ mẫu cũ | Thiếu |
|:---|---:|---:|---:|---:|---:|
| Đồ dùng chung, 7 slot × 3 tier | 21 | 21 | 21 | 0 | 0 |
| Vũ khí Base T1 đang chơi được | 5 | 5 | 5 | 0 | 0 |
| Vũ khí T2/T3 tương lai | 30 | 28 | 4 | 24 | 2 |
| **Tổng vật phẩm** | **56** | **54** | **30** | **24** | **2** |
| Hiệu ứng (đếm riêng; một pack = một ID, không phải một vật phẩm) | 35 | 35 | 3 | 32 | 0 |
| **Tổng đối chiếu, không gộp số frame** | **91** | **89** | **33** | **56** | **2** |

**Mốc 1 đã niêm phong.** Sáu trường hợp vẫn mảnh ở ảnh 720p (Dual Blades, Rod và Curved Sword ở T2/T3) được đưa vào một lượt đối chiếu có giới hạn; chưa tính bản mới nào cho tới khi có ảnh và checksum. [Kết quả bất biến mốc 33](CHECKPOINT_33.csv).

**Hai khoảng trống:** T3 Crossbow và T3 Knuckle Dusters. Không có sprite game đã được xác nhận, không gen lại, không trám bằng FX cũ/tier khác. 24 vũ khí giữ lại có **hai dè dặt riêng**: T2 Crossbow và T2 Knuckle Dusters vẫn tối ở 32 px. Giữ có lý do không có nghĩa là mọi mẫu đều tốt như nhau. 18 revision của đợt trước không đếm vào 33 revision mới.

## Hãy nhìn những chỗ này

- **Đồ mặc:** cả 21 chân dung đều mới. Bảy món thay cả phần đeo thật: T1 áo + giáp cổ tay, T2 áo + ống đùi + giáp cổ tay, T3 giáp cổ tay + bốt. Tám món thay chân dung nhưng giữ phần đeo cũ; sáu dây chuyền/nhẫn chỉ có icon theo thiết kế, không bịa mount. Trong 28 bộ phận đã có, đổi pixel của 12, giữ 16 và giữ toàn bộ transform. Ở 720p, giáp cổ tay T2 từng lọt kỹ thuật nhưng mất nét trong cú đấm: bản chọn R04 lấy lại 12/13 pixel theo hai hướng, so với 7/7 ở R03 bị loại và 11/13 ở ảnh cũ. [Đối chiếu từng icon và hàm băm](WARDROBE_21_MANIFEST.json) · [Kiểm tra mount/đế giày](WARDROBE_BODY_QA.json).
- **Năm vũ khí Base:** kiếm và găng rõ mảng sáng nhưng giữ kích thước. Ở 32 px/720p, số pixel sáng của găng tăng 81→163; thử R03 tối đến mức chỉ còn 10, nên chọn R04. [Ảnh ba đời găng](EMBERGUARD_NATIVE_R01_R03_R04.png). Găng và FX Dagger có người thứ hai đo lại khung thật; **chưa** chạy độc lập lần thứ hai cho đúng revision đó. Ná giữ nguyên hai dây/túi động; Dagger sáng hơn nhưng mất chút cá tính ở móc chuôi. Gậy R03 rõ ở Pack, thân cầm **mảnh hơn R02**; luồng phép vẫn xuất gần thân người như trước, không phải từ chóp gậy. [Lý do từng vũ khí](WEAPON_RENEWAL_33_AUDIT.csv) · [Các họ dự kiến, 720p, trước lượt kiểm tra thêm](WEAPONS_PLANNED_CHECKPOINT_33_HD.png) · [Kiếm/gậy trong Pack thực](W2_SWORD_WAND_PACK_HD.png). Bow T2, Bow T3 và Claws T2 thử tư thế **tĩnh** hai hướng; không có animation kéo cung mới.
- **Hiệu ứng:** 3 opening đổi thực sự là điểm chạm ná T2/T3 và vết chém Dagger Base; các phase khác của ba pack này giữ nguồn cũ. Dagger ở điểm chạm đầu 720p: pixel đổi màu trước→sau tăng 4→21 ở hướng trái, 3→21 ở hướng phải; 144 khung tắt riêng cue khớp hoàn toàn. [Video R01/R02 thật](BASE_DAGGER_FX_FINAL_AUDITION.mp4) · [Video năm họ](BASE_FX_5_FAMILIES_AUDITION.mp4), video năm họ có Dagger R01 làm mốc cũ. 35 pack có 153 ô; không phải 153 hình mới. 5 Base dùng action đã có, 10 biến thể higher-tier mượn các action đó trong cảnh thử, 20 họ khác chỉ xem các pha tách rời. [Ma trận FX có số đo](FX_35_PER_ID.json) giữ mốc Base Dagger **R01 đang tích hợp**; [RESULTS.csv](RESULTS.csv) và video Dagger riêng ghi lựa chọn **R02**.
- **UI:** 49 semantic icon, gồm 15 skill, 24 utility, 2 wallet và 8 slot trống; đo riêng, không tăng mẫu số và không đếm là vẽ lại. [Kết quả ở 32 pixel vật lý](UI_49_NATIVE.csv). Không suy kết quả test card thành việc đã thử từng trạng thái hiếm trong menu thực.

## Bản đúng để kiểm tra

33 gói mới đọc đối chiếu từng byte từ remote: **548 tệp / 5,797,694 byte** (không tính các báo cáo/video trong thư mục này). [Biên bản cho từng revision và checksum](ART_RECEIPTS.json). Đầu nhánh art sau gói cuối: `e02590136a22e4e8941ed21fb271b23b5f80fe81`; hiện tại bạn đang xem các bằng chứng tổng hợp xuất bản sau nó. Các SHA kết luận theo ID nằm trong [RESULTS.csv](RESULTS.csv); [census ban đầu](INTAKE.csv) giữ nguyên để đối chiếu.

Hai sheet của Huy tại `f1e12ca14c76d480e7a2d08a876c2e32d2431c65` được dùng để quan sát đường viền, mặt sáng và lớp vật liệu. Không đưa pixel/bố cục gốc vào các gói. Phần art mới sử dụng nguồn hình mới theo quy trình `void-production-art`, có provenance, đóng gói, kiểm tra và so với bản đang chọn ở 1920×1080/1280×720 bằng Godot 4.8 Linux. Đây là hình game trong cảnh thật/fixture được ghi rõ, không phải phiên bản mọi món đã bật trong F5.

**Trạng thái phát hành:** PR #3 vẫn là draft; main/dev không đổi. Build tích hợp 33 gói, owner duyệt art và thử vật lý Windows/iGPU đều **chưa có**. Giữ nguyên W1/rollback, damage/balance, drop, save, rig và skill. [Kế hoạch đưa vào game, phép ghi tệp và đủ điều kiện mới merge](ADOPTION_GATES.md). Chỉ 5 vũ khí Base và 1 FX mới có danh tính sẵn trong gameplay hiện tại; T2/3 và đồ mặc chưa thể trở thành đồ game bằng cách đổi ảnh.
