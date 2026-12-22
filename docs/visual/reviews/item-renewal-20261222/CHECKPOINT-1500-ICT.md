# Mốc 15:00 ICT · xem hình thật trước và sau

**4 hình vật phẩm và 1 gói hiệu ứng** đã có bản mới trên nhánh art. Đây là phần đã đưa lên và xác minh từ remote trong đợt mới, không phải toàn bộ kết quả đang làm hay nội dung đang chạy trên main. Các gói đang vẽ, baseline cũ và các lần xuất file không được cộng vào đây.

| Ảnh A/B trên Godot | Revision mới | Commit bất biến | File xác minh |
|---|---|---|---:|
| [Ná T3 · hiệu ứng chạm](https://github.com/rua-den/void-rebirth/blob/d87f1fffcb686e953647e256404ed5666dd71550/docs/visual/art_candidates/vfx_archer_t3_slingshot_active/r02/style_preview.png) | R02 | [d87f1fff](https://github.com/rua-den/void-rebirth/commit/d87f1fffcb686e953647e256404ed5666dd71550) | 23 |
| [Dao găm T1 · Pack và ba nhịp đánh](https://github.com/rua-den/void-rebirth/blob/62d6af78926fbb5254a2a45710642bc27494f190/docs/visual/art_candidates/assassin_t1_bronze_shadow_dagger/r03/style_preview.png) | R03 | [62d6af78](https://github.com/rua-den/void-rebirth/commit/62d6af78926fbb5254a2a45710642bc27494f190) | 16 |
| [Cung T2 · hình cầm tĩnh và icon](https://github.com/rua-den/void-rebirth/blob/f5bd5d4373c7d8497f483aa753e3393712ec8b1a/docs/visual/art_candidates/weapon_archer_t2_bow/r02/style_preview.png) | R02 | [f5bd5d43](https://github.com/rua-den/void-rebirth/commit/f5bd5d4373c7d8497f483aa753e3393712ec8b1a) | 16 |
| [Cung T3 · hình cầm tĩnh và icon](https://github.com/rua-den/void-rebirth/blob/cded7d53c947027113aa81e792994b2d238ba642/docs/visual/art_candidates/weapon_archer_t3_bow/r02/style_preview.png) | R02 | [cded7d53](https://github.com/rua-den/void-rebirth/commit/cded7d53c947027113aa81e792994b2d238ba642) | 16 |
| [Wand T2 · icon, tung chiêu và hướng bay](https://github.com/rua-den/void-rebirth/blob/61d9e5acde71096e1cefc8f6849e7ce7f336e65f/docs/visual/art_candidates/weapon_wizard_t2_wand/r02/style_preview.png) | R02 | [61d9e5ac](https://github.com/rua-den/void-rebirth/commit/61d9e5acde71096e1cefc8f6849e7ce7f336e65f) | 16 |

- **Đáng xem trước: dao găm T1**. Lưỡi thép có một mặt sáng liền, rõ hơn cả trong Pack và trong tay lúc đánh. Ở nhịp trúng đầu tiên, hướng phải, phần nổi lên so với nền tăng từ 47 lên 69 pixel tại 720p (104 lên 157 tại 1080p). Mẫu cũ có chắn tay hình móc rõ hơn. 12 tư thế va chạm không lệch socket trong cảnh thử. R03 vẫn chỉ là ứng viên, không thay đổi bản stock R01.
- **Cung T2/T3** được so đúng 32px và cả hai hướng ở tư thế tĩnh. T2 có một dải đồng liền, T3 có mặt bạc tím và khoảng trống thay cho nét tối. Bow chưa phải một động tác Base; không có xác nhận kéo/bắn bằng hai cung này.
- **Wand T2** được gắn thử vào chuyển động Base có sẵn; không thêm item hay chiêu. **Ná T3** chỉ vẽ mới một trong chín ô FX, dành cho frame đầu chạm mục tiêu thật. Các frame nhả và bay giữ nguyên từng byte; không làm hiệu ứng chạm khi mất mục tiêu.
- **Chặn thay vì cộng điểm:** giáp tay T2 đầu tiên của lượt này mất diện tích thép trên cổ tay (tại 720p hướng phải, idle từ 16 xuống 8 pixel). Không chọn bản đó dù đủ cấu trúc; đang sửa. Hai mẫu vật cầm chưa có nguồn hoàn chỉnh vẫn HOLD riêng, hiệu ứng của chúng không có giá trị thay thế.

[91 dòng phạm vi và mốc ban đầu](INTAKE.csv) · [điều kiện đưa vào game](README.md). Đếm 56 thiết kế vật phẩm và 35 gói FX riêng. Main, dữ liệu save, loot, kỹ năng, rig không chỉnh. PR #3 chưa merge; chấp thuận hình cuối, smoke xuất bản trên đúng phiên bản và Windows/iGPU là các cổng riêng.
