// Tracking state for docs/board/index.html. Edit by hand; no rebuild needed.
// status: fix (needs work) | doing | plan (agreed, not started) | ok
window.BOARD_STATUS = {
  frames: {},
  issues: [
    {id: "vfx-stuck", status: "doing", title: "Hiệu ứng skill dính lại trên màn hình",
     detail: "Bạn báo sau khi chơi Rank I. Log không có lỗi script và không ghi vòng đời hiệu ứng, nên một agent đang tái hiện và sửa."},
    {id: "r01-toggle-dead", status: "fix", title: "Nút 'Animated enemies (R01)' không có tác dụng",
     detail: "Khi 'High-detail enemies' bật (mặc định) thì art rõ nét đè lên R01. Save của bạn đang bật cả hai. Sẽ bỏ nút và cho R01 thành dạng thứ hai xuất hiện theo đợt."},
    {id: "hud-clutter", status: "plan", title: "HUD và màn hình nhìn rối",
     detail: "Đang chờ review UI/UX và chốt plan với Advisor."},
    {id: "skill-tree", status: "plan", title: "Skill tree khó đọc",
     detail: "Đang chờ review UI/UX và chốt plan với Advisor."}
  ]
};
