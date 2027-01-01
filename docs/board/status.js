// Tracking state for docs/board/index.html. Edit by hand; no rebuild needed.
// status: fix (needs work) | doing | plan (agreed, not started) | ok
window.BOARD_STATUS = {
  frames: {},
  issues: [
    {id: "vfx-stuck", status: "doing", title: "Hiệu ứng skill dính lại trên màn hình",
     detail: "Bạn báo sau khi chơi Rank I. Log không có lỗi script và không ghi vòng đời hiệu ứng, nên một agent đang tái hiện và sửa."},
    {id: "r01-two-forms", status: "doing", title: "Quái 2 dạng, bỏ nút bật R01 (V101-D106 đến D110)",
     detail: "Quái thường dùng dạng R01 từ đợt 11. Boss Hollow Warden, Mire Matron, Quarry Colossus đổi dạng khi còn 50% máu. Bỏ 2 nút trong Cài đặt."},
    {id: "ui-u1", status: "plan", title: "U1 · Skill build dễ đọc (V101-D117)",
     detail: "4 trạng thái rõ ràng, hiện đủ điều kiện mở, bỏ đường nối giả, gắn skill 1 lần bấm. Chờ bạn comment plan."},
    {id: "ui-u2", status: "plan", title: "U2 · Arena dễ đọc (V101-D118)",
     detail: "Đồ rơi nằm dưới nhân vật, bớt chữ nổi, thanh máu rõ hơn. Chờ bạn comment plan."},
    {id: "ui-u3", status: "plan", title: "U3 · Gọn HUD (V101-D119)",
     detail: "Khoảng 17 khung còn 5, Túi đầy chỉ báo một chỗ. Chờ bạn comment plan."},
    {id: "ui-later", status: "fix", title: "Bug nhỏ thấy trong ảnh (để sau)",
     detail: "Codex ghi trùm khu 1 'chưa khám phá' dù menu ghi đã hạ. Màn Mô phỏng có chữ ĐỢT không kèm số. Ô kỹ năng trống hiện icon ổ khoá trong Chiến thuật."}
  ]
};
