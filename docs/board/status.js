// Tracking state for docs/board/index.html. Edit by hand; no rebuild needed.
// status: fix (needs work) | doing | plan (agreed, not started) | ok
window.BOARD_STATUS = {
  frames: {},
  issues: [
    {id: "vfx-stuck", status: "fix", img: "img/stuck-candidate.png", title: "Đồ dính lại trên màn hình: cần bạn xác nhận",
     detail: "Không tái hiện được hiệu ứng skill nào bị kẹt. Thứ nằm lại giống nhất là đồ rơi trong ảnh: túi đầy 50/50 nên tối đa 20 món nằm quanh nhân vật cho tới khi được nhặt. Nếu không phải cái này, gửi giúp một ảnh chụp."},
    {id: "r01-two-forms", status: "ok", title: "Quái 2 dạng, đã bỏ nút bật R01 (V101-D106 đến D110)",
     detail: "Đã vào main. Quái thường có bản R01 dùng dạng đó từ đợt 11 (gồm cả farm). Hollow Warden, Mire Matron, Quarry Colossus đổi dạng khi còn 50% máu, kể cả trong Rift. Chờ bạn chơi thử xem hai dạng có đủ khác nhau không."},
    {id: "ui-u1", status: "ok", title: "U1 · Skill build dễ đọc (V101-D117)",
     detail: "Đã vào main. 4 trạng thái rõ ràng, hiện đủ điều kiện mở, bỏ đường nối giả, gắn skill 1 lần bấm. Chờ bạn nhìn thử."},
    {id: "ui-u2", status: "ok", title: "U2 · Arena dễ đọc (V101-D118)",
     detail: "Đồ rơi nằm dưới nhân vật, bớt chữ nổi, thanh máu rõ hơn. Bạn đã duyệt plan."},
    {id: "ui-u3", status: "ok", title: "U3 · Gọn HUD (V101-D119)",
     detail: "Đã vào main, full gate đạt 140/140. Khoảng 17 khung còn 5, Túi đầy chỉ báo một chỗ. Chờ bạn chơi thử."},
    {id: "boss-bar", status: "ok", title: "Thanh máu nhân vật đè lên boss",
     detail: "Đã vào main. Khi thanh máu sẽ nằm ngang thân boss thì nó chuyển xuống dưới chân. Còn lại: đứng ngay sau lưng boss to thì vẫn có thể chồng. Ảnh trong board chưa chụp lại."},
    {id: "autorun-icon", status: "ok", title: "Icon nút tự chạy giống nút chơi lại",
     detail: "Đã vào main: đổi thành chữ A kèm mũi tên chạy. Đây là icon tạm, chờ bạn duyệt."},
    {id: "ui-later", status: "ok", title: "Bug nhỏ thấy trong ảnh",
     detail: "Đã vào main. Codex ghi tên trùm khi khu đã qua (V101-D121). Màn Mô phỏng hiện ĐỢT kèm số. Ô kỹ năng trống hiện dấu +. Ảnh trong board chưa chụp lại."}
  ]
};
