// Tracking state for docs/board/index.html. Edit by hand; no rebuild needed.
// status: fix (needs work) | doing | plan (agreed, not started) | ok
window.BOARD_STATUS = {
  frames: {},
  issues: [
    {id: "vfx-stuck", status: "fix", img: "img/stuck-candidate.png", title: "Đồ dính lại trên màn hình: cần bạn xác nhận",
     detail: "Không tái hiện được hiệu ứng skill nào bị kẹt. Thứ nằm lại giống nhất là đồ rơi trong ảnh: túi đầy 50/50 nên tối đa 20 món nằm quanh nhân vật cho tới khi được nhặt. Nếu không phải cái này, gửi giúp một ảnh chụp."},
    {id: "r01-two-forms", status: "doing", title: "Quái 2 dạng, bỏ nút bật R01 (V101-D106 đến D110)",
     detail: "Quái thường dùng dạng R01 từ đợt 11. Boss Hollow Warden, Mire Matron, Quarry Colossus đổi dạng khi còn 50% máu. Bỏ 2 nút trong Cài đặt."},
    {id: "ui-u1", status: "doing", title: "U1 · Skill build dễ đọc (V101-D117)",
     detail: "4 trạng thái rõ ràng, hiện đủ điều kiện mở, bỏ đường nối giả, gắn skill 1 lần bấm. Bạn đã duyệt plan."},
    {id: "ui-u2", status: "plan", title: "U2 · Arena dễ đọc (V101-D118)",
     detail: "Đồ rơi nằm dưới nhân vật, bớt chữ nổi, thanh máu rõ hơn. Bạn đã duyệt plan."},
    {id: "ui-u3", status: "plan", title: "U3 · Gọn HUD (V101-D119)",
     detail: "Khoảng 17 khung còn 5, Túi đầy chỉ báo một chỗ. Bạn đã duyệt plan."},
    {id: "ui-later", status: "fix", title: "Bug nhỏ thấy trong ảnh (để sau)",
     detail: "Codex ghi trùm khu 1 'chưa khám phá' dù menu ghi đã hạ. Màn Mô phỏng có chữ ĐỢT không kèm số. Ô kỹ năng trống hiện icon ổ khoá trong Chiến thuật."}
  ]
};
