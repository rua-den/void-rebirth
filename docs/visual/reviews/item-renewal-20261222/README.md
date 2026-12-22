# VOID REBIRTH · Kết quả art vật phẩm · 22/12/2026

**54/56 vật phẩm có mẫu: 34 có revision mới, 20 giữ mẫu cũ sau đối chiếu; 2 thiết kế T3 chưa có bản được chấp nhận trong phạm vi đội này.** 35/35 VFX có dữ liệu: 3 opening đã đổi, 32 pack giữ. Không gọi 2 khoảng trống là hoàn thành; chưa nhập vào game/main.

[21 đồ mặc](WARDROBE_21_NATIVE.png) · [5 vũ khí đang chơi được](FIVE_PLAYABLE_NATIVE_BEFORE_AFTER.png) · [6 diện mạo vừa so lại](SIX_FUTURE_APPEARANCES.png) · [Video thao tác thật](T1_WOODEN_SLINGSHOT_LINUX_PLAYTEST.mp4) · [Danh sách 91 ID cuối](RESULTS.csv)

## Vì sao mở thêm đúng sáu món?

Sau khi niêm phong [mốc 33 revision đầu](CHECKPOINT_33.csv), OC thấy hai vũ khí ngắn của T2 vẫn đọc như hai sợi, còn đường cong và đầu trượng T2/T3 rất mảnh ở 720p. Họa sĩ đối chiếu thêm đúng hai tier của **Dual Blades, Rod và Curved Sword**. Chỉ giữ thay đổi có ích thực sự ở hình hiện ra trong Godot; không đụng hai họ HOLD. Đây là so hình tĩnh và grip/pose của các họ tương lai, không xác nhận animation riêng, vật phẩm trong Pack, kỹ năng hay sát thương.

| Thiết kế | Mẫu trước | Mẫu đem thử | Mẫu chọn | Kết luận | Lý do ở kích thước thật |
|---|---|---|---|---|---|
| Dual Blades T2 | r02 | r03 | r03 | Chọn mới | Hai lưỡi nhạt phân biệt được, không còn như hai sợi; 16→80 pixel sáng ở 720p. |
| Dual Blades T3 | r02 | r03 | r03 | Chọn mới | Hai mấu bẻ ra làm thay đổi đường viền so với T2; 36→91 pixel sáng ở 720p. |
| Rod T2 | r03 | r05 | r03 | Giữ bản trước | Đầu lưỡi liềm rõ hơn nhẹ khi cầm, nhưng tại 32 px vùng tương phản giảm 59→51 và phần sáng chỉ tăng 33→35. Giữ R03. |
| Rod T3 | r02 | r03 | r03 | Chọn mới | Đầu rỗng hiện thành vòng góc cạnh và đoạn trục sáng tách được ở 720p; không dựa riêng vào màu. |
| Curved Sword T2 | r01 | r03 | r03 | Chọn mới | Mặt cong trơn bạc sáng hơn 28→48 ở 720p và 32→48 ở 1080p; không tăng tầm. |
| Curved Sword T3 | r01 | r03 | r01 | Giữ bản trước | R02 bị loại vì nền xám; R03 làm sạch nền nhưng bớt rõ: 66→60 pixel tương phản ở 720p, 69→58 ở 1080p. Giữ mũi sáng R01. |

[Ảnh / số đo trước-sau từng ID](SECOND_TRANCHE.csv) · [33 vũ khí: revision và hash cuối](WEAPONS_FINAL.csv). Người thứ hai đo lại khung hình gốc; không phải một lần chạy engine độc lập mới cho sáu món. Ở 720p, mask T2/3 Curved Sword trùng 0,20 khi giữ R01 nhưng tăng thành 0,41 nếu chọn R03: màu tím đẹp hơn chưa bù được việc hai tier trông giống nhau hơn. Ở Rod, giữ T2 cũ cho chỉ số trùng mask với T3 mới 0,33, thay R05 sẽ thành 0,49. **Tổng sau đối chiếu: 37 revision ưu tiên mới, 52 giữ, 2 HOLD** (91 ID tính cả VFX). Các gói mới: 614 tệp đã xác minh remote, 6,336,380 byte. Đọc [receipt cuối theo từng commit](ART_RECEIPTS.json). Gọi “giữ” không phải “đã vẽ lại”; hai thiết kế T2 Crossbow và T2 Knuckle Dusters vẫn là giữ mẫu cũ với dè dặt về tương phản. T3 Crossbow/T3 Knuckle Dusters chưa có art được đội này xác minh/chấp nhận. Đội không gen, edit hay trám phiên bản khác.

**Nhánh chung có đóng góp ngoài đội.** Trong khi làm, một writer khác thêm revision riêng cho T3 Knuckle Dusters ở `f85398b45a6eede0aa0da53b2f2a667b348278b7`. OC kiểm tra đúng parent và 15 đường dẫn không giao nhau, bảo toàn commit đó bằng fast-forward; không đọc/nhận pixel, không tạo mẫu thay thế, không tính nó vào kết quả hay đưa vào W2. Trạng thái HOLD là trạng thái **chưa được đội xác minh/nhận**, không phải tuyên bố toàn nhánh vắng mọi file.

**Đưa vào sản phẩm:** chỉ 5 template vũ khí Base và FX Dagger Base có đường W2 hiện có. Không nhận tier theo quality, không sửa save/drop/rig, không ghi đè W1. Main và PR3 vẫn chưa nhận art mới. [Phạm vi, điều kiện và đường thử](ADOPTION_GATES.md). Head art ngay sau gói cuối: `ea5fd9a47798ff19f01bad39e3dc63ac009f512e`. Kết quả ở đây là Linux Godot 4.8; owner visual approval, build đã tích hợp, cold-use trên thiết bị Windows/iGPU chưa có.

## Những gì còn lại trong bộ

- **21 đồ dùng chung:** 7 món đổi cả phần mặc + icon, 8 đổi icon nhưng giữ sprite mặc cũ, 6 dây chuyền/nhẫn là icon-only. Trong 28 bộ phận đã có, 12 đổi hình, 16 giữ; transform không đổi. [Manifest từng món](WARDROBE_21_MANIFEST.json) · [Kết quả mount/đế giày ở hai kích thước](WARDROBE_BODY_QA.json).
- **5 starter:** cả 5 có atlas + icon mới, chưa thay hình shipped. Kiếm mới giữ cùng silhouette; găng R04 sáng và rõ hơn R03 đã loại; Dagger bớt móc ở chuôi; Wand R03 rõ trong Pack nhưng thân cầm mảnh hơn R02. [Găng: ba mẫu trên khung đánh thật](EMBERGUARD_NATIVE_R01_R03_R04.png) · [Pack thật: kiếm và gậy](W2_SWORD_WAND_PACK_HD.png). Không suy từ màn dựng tĩnh rằng các tier tương lai đã có động tác.
- **VFX:** 3 opening mới là điểm chạm của ná T2/T3 và Dagger Base. 35 pack/153 ô là tổng kho (không phải 153 hình mới): 5 Base, 10 biến thể chạy thử trên sự kiện Base, 20 concept chỉ dựng rời. [Clip năm họ](BASE_FX_5_FAMILIES_AUDITION.mp4) dùng Dagger R01 ban đầu; [clip riêng Dagger R02 cuối](BASE_DAGGER_FX_FINAL_AUDITION.mp4). [Ma trận FX](FX_35_PER_ID.json) giữ mốc Base Dagger R01 đang tích hợp; [RESULTS.csv](RESULTS.csv) ghi đề xuất R02. Găng starter R04 và Dagger FX R02 đã được người khác kiểm lại frame gốc, không tuyên bố chạy một lần thứ hai độc lập.
- **49 glyph UI** (15 skill, 24 utility, 2 wallet, 8 slot trống) được [đo riêng ở đúng 32 px](UI_49_NATIVE.csv), không tính là 49 hình vẽ mới. 6 suite mục tiêu tại PR3 cũ: 260/260 bài, 13.973 assertion và 7 negative control. Không gọi đó là CI của art đã nhập.
- [Mốc 33 bất biến](https://github.com/rua-den/void-rebirth/blob/267fd6c5902da7f08442e8c1ebd07311f2ceba16/docs/visual/reviews/item-renewal-20261222/README.md) · [Census lúc bắt đầu](INTAKE.csv). Hai sheet tham khảo được dùng để quan sát hình khối/chất liệu; không sao chép hoặc đăng lại ảnh gốc.
