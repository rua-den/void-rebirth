# VOID REBIRTH — Independent Game Design & Technical Architecture Review

Ngày review: **2026-12-13, Asia/Bangkok**. Repository: [rua-den/void-rebirth](https://github.com/rua-den/void-rebirth). Nhánh được yêu cầu: **main**. Baseline: **fe81408d8295e2ef883b135420c683927fa7d307**.

**Verdict: CHƯA SẴN SÀNG / CHƯA ĐƯỢC OWNER CHO PHÉP BẮT ĐẦU PHASE 00.** Hướng game và ranh giới kiến trúc đáng tiếp tục; cần đóng đúng cổng F00/F01, không cần thiết kế xong toàn bộ gameplay trước bootstrap. Bản review này chỉ cập nhật tài liệu. Mọi F00–F16 vẫn **DRAFT**; mọi quyết định chưa được owner duyệt vẫn chưa được duyệt.

## 1. Phạm vi, phương pháp và giới hạn bằng chứng

Đã đọc đủ **25/25 Markdown**, gồm 7 tài liệu tổng, 17 feature specifications và feature index. Cây GitHub tại baseline chỉ chứa các tài liệu này: không có project.godot, gameplay, CI hay test runner. main trùng baseline lúc bắt đầu review. Bản sao dùng để đọc được đối chiếu Git blob SHA của cả 25 file với cây GitHub; tổng cộng **70.978 byte, 891 dòng**. Danh sách đầy đủ nằm cuối báo cáo.

Review theo bốn vai trò: Senior Game Designer, Game Technical Director, Senior Godot Developer, QA/Test Architect. Ba lượt phân tích chuyên môn riêng được giao cho các agent gameplay, architecture và QA/workflow; người tổng hợp đọc toàn bộ nguồn, đối chiếu findings và kiểm tra lại bản sửa. Đây là nhiều reviewer trong cùng môi trường agent, không phải chứng nhận của một tổ chức kiểm thử bên ngoài hoặc bằng chứng đã chạy Claude Code.

[REVIEW_REPORT trước][B06] được đọc như một nguồn lịch sử, không dùng verdict của nó để chứng minh review này đúng. Các nguồn Godot/OpenAI/Claude chính thức chỉ hỗ trợ nhận định về công cụ; không thay thế phép đo game. Tất cả số dòng dẫn bên dưới thuộc **baseline đã ghim**, không phải vị trí sau khi sửa.

Phân loại bằng chứng:

- **Xác minh:** điều có trong tài liệu, điều thiếu sau khi đọc toàn bộ phạm vi, hoặc kết quả kiểm tra cấu trúc thực sự đã chạy.
- **Suy luận/rủi ro:** hệ quả có thể xảy ra nếu triển khai theo một cách; không phải bug runtime đã tái hiện.
- **Đề xuất:** cách sửa hoặc lựa chọn cần owner quyết định. Đưa vào spec không đồng nghĩa phê duyệt gameplay.
- **NOT_RUN:** Godot import, test runner, gameplay, rendered smoke, benchmark, playtest và chạy đối chiếu Codex/Claude Code. Không khởi tạo Godot trong lần review này.

## 2. Kết luận theo mục tiêu

| Mảng | Đánh giá độc lập |
|---|---|
| Chất lượng gameplay | Có nền tảng dễ quan sát: Warrior di chuyển/chaining, Mage giữ trung tâm, conquest rồi farm. Chưa có bằng chứng combat thú vị hoặc nhịp thưởng tốt. |
| Progression/retention | Một map chưa kiểm chứng farm-versus-advance; vòng đời item, recovery trước first clear và payoff của level còn mở. Không có dữ liệu retention. |
| MVP feasibility | Hợp lý cho một prototype 2D nếu giữ một arena, hai class, placeholder art và các quyết định tối thiểu. Save/retry/economy là phần công việc đáng kể, không được xem như chi tiết phụ. |
| Kiến trúc | Hướng dependency đúng; cần chỉ rõ host/composition sớm, stat authority và consistency boundary. Chưa có implementation để kết luận đã overengineer. |
| Backlog/parallel | DAG tường minh hợp lệ, nhưng dependency kiểm chứng, task nhỏ và shared-write assignment cần rõ hơn. |
| QA | Có nhiều edge-case đúng hướng; baseline thiếu oracle và điều kiện chống false PASS. Bản sửa bổ sung các ma trận, chưa thực thi. |
| Codex/Claude Code | Có thể chia sẻ một workflow; entry point tài liệu đã bổ sung. Operational parity còn NOT_RUN. |
| Laptop mục tiêu | Hướng 2D có tính khả thi hợp lý trên cấu hình đã nêu; không xác nhận 1080p/60 FPS hoặc enemy cap. |
| Phase 00 | F00 chưa có owner/tooling approval; F01 cần thêm approval và contract/data-ownership slice liên quan. Chưa được phép bắt đầu. |

Mức độ:

- **P0:** chặn việc bắt đầu phạm vi đang xét hoặc cho phép kết luận nghiêm trọng sai. P0 duy nhất ở đây là **cổng readiness/authorization**, không phải lỗi production.
- **P1:** khoảng trống có thể phá core loop, tính nhất quán progression hoặc ranh giới hệ thống; phải đóng trước feature liên quan.
- **P2:** thiếu sót về chất lượng spec, kiểm chứng hoặc giao việc; sửa trước khi giao/duyệt milestone tương ứng.
- **P3:** chỉnh nhỏ về trình bày. Không tạo finding chỉ để đủ cả bốn mức.

Tổng hợp: **1 P0, 8 P1, 8 P2, 0 P3**. Không diễn giải các nhãn P0 trong decision register thành yêu cầu đóng mọi quyết định gameplay trước F00.

## 3. Danh sách findings

| ID | Mức | Finding | Cổng chịu ảnh hưởng |
|---|---|---|---|
| IR-01 | P0 | Chưa có approval và technical pins để bắt đầu Phase 00 | F00 entry; F01 entry/Phase 00 exit |
| IR-02 | P1 | Inventory hữu hạn chưa có vòng đời item sau khi đầy | F10/F11/F14; integration F13/F15 |
| IR-03 | P1 | Retry economy chưa bảo đảm đường phục hồi trước first conquest | F07/F09/F10/F12/F13/F15 |
| IR-04 | P1 | Commit reward, ownership và checkpoint chưa có invariant xuyên hệ thống | F01 ownership slice; F10/F12/F13/F15 |
| IR-05 | P1 | Application host/composition chưa có delivery owner trước first combat | F03/F04; consumers F05/F06/F07 |
| IR-06 | P1 | Combat/stat/HP semantics chưa đủ để hai agent implement cùng hành vi | F02/F03/F05/F06/F11/F12 |
| IR-07 | P1 | Idle session chưa có policy pause/minimize/suspend/backlog | F03 live adapter và consumers |
| IR-08 | P1 | Farm vô hạn mới giới hạn entity, chưa giới hạn lịch sử/state/save | F09/F10/F12/F13/F15/F16 |
| IR-09 | P1 | Mục tiêu kiểm chứng farm-versus-advance vượt phạm vi một-map MVP | GAME_DESIGN, D08, F15/F16 |
| IR-10 | P2 | F01 có nguy cơ freeze quá nhiều contract quá sớm | Phase 00/F01 |
| IR-11 | P2 | So sánh Mage/Warrior có prerequisite kiểm chứng bị ẩn | F06 acceptance |
| IR-12 | P2 | Task T02 quá rộng; PASS chưa gắn đủ chặt với integration candidate | Task dispatch/integration |
| IR-13 | P2 | Bootstrap có thể false green khi không discover test hoặc chỉ smoke headless | F00 |
| IR-14 | P2 | Workflow chung chưa có entry point/parity evidence giữa hai công cụ | Agent setup/handoff |
| IR-15 | P2 | Hardware target chưa thành workload/budget kiểm chứng được | D08/D11; F04–F07/F16 |
| IR-16 | P2 | F16 có thể tạo nguồn tuning thứ hai hoặc vượt ownership | F16 |
| IR-17 | P2 | Boss/readability/meaningful choice chưa có oracle playtest cụ thể | D08/D15; F07/F14/F15/F16 |

### IR-01 — P0: chưa được bắt đầu Phase 00

**Xác minh:** [INDEX, dòng 3 và 25][B25] giữ toàn bộ feature DRAFT; [DECISIONS, dòng 27, 33–37][B02] chưa ghi approval engine/tooling; [ROADMAP, dòng 7 và 19][B07] định nghĩa Phase 00 gồm F00 rồi F01. User chỉ cho phép review/cập nhật docs trong task này.

**Hệ quả:** review hoàn tất không làm F00 READY. F00 cần exact engine patch/distribution, renderer, runner/tool version, local/CI execution contract và owner approval. F01 cần F00 đã verified, scope approval, D11 contract slice và phần D07 ownership/data tối thiểu.

**Sửa tài liệu:** ROADMAP tách start F00, start F01 và exit Phase 00. D01–D06 cùng các gameplay slice khác chặn đúng consumer, không chặn một empty-project bootstrap bằng yêu cầu thiết kế toàn bộ game. **Closure còn mở:** chỉ owner có thể phê duyệt; không có approval nào được tạo trong review.

### IR-02 — P1: full inventory có thể làm loot mất tác dụng lâu dài

**Xác minh:** [D06, dòng 22][B02] đề xuất bounded inventory và reject item khi đầy; [F10, dòng 22–29][B18] chỉ có capacity/overflow; [F11, dòng 6 và 22][B19] chỉ có equip/unequip. Không có disposal/replacement policy trong 25 file, trong khi [F09][B17] cho farm vô hạn.

**Rủi ro có điều kiện:** nếu owner chọn capacity hữu hạn + reject mà không cho giải phóng tổng item đang sở hữu, inventory và equipment có thể cùng bão hòa; equip không tự xóa đồ cũ. Đây chưa phải bug đã chạy.

**Đề xuất:** thêm **D14, chưa duyệt**, để chọn một vòng đời item tối thiểu: ví dụ discard hoặc atomic replacement, hoặc chủ ý chấp nhận giới hạn. Không tự thêm shop, currency hay crafting. Acceptance phải kiểm tra full → hành động hợp lệ → outcome, cancellation/failure, item đang equip và không mất/nhân đôi item. F10 dùng ownership fixture trước F11; integration thật ở F15, tránh tạo vòng dependency F10 ↔ F11.

### IR-03 — P1: chưa bảo đảm đường thoát khi first conquest thất bại

**Xác minh:** farm dành cho area đã chinh phục ([F09, dòng 6 và 29][B17]); restart wave/attempt và reward entitlement còn là candidate ([D02/D03/D06, dòng 18–22 và 33][B02]).

**Rủi ro có điều kiện:** nếu retry không tạo phần thưởng mới, người chơi thiếu sức mạnh có thể chết lặp mà không có đường tăng progression. Nếu retry cho thưởng mới vô điều kiện, lặp failed wave/boss có thể trở thành cách kiếm thưởng vượt farm. Không thể kết luận một trong hai đã xảy ra.

**Đề xuất/cổng:** owner chốt chung điểm restart, HP khi retry, reward được giữ, ý nghĩa attempt mới và cách recovery trước first clear. Test một fixture thiếu sức mạnh và một fixture retry hợp lệ; đồng thời duplicate event vẫn không được thưởng lại. Không tự cho pre-conquest farm, auto-respawn hay thay 30 waves để giải quyết.

### IR-04 — P1: atomic save file chưa đủ bảo đảm progression nhất quán

**Xác minh:** [D02][B02] nói giữ reward đã commit, [D06/D07][B02] phối hợp per-kill delivery với safe checkpoints; [F10][B18] và [F12][B20] nhận effect riêng, [F13, dòng 22–29][B21] yêu cầu temp/replace/roundtrip nhưng chưa định nghĩa commit trong RAM hay trên đĩa. Profile/class ownership vẫn là câu hỏi mở.

**Rủi ro:** snapshot có item nhưng thiếu EXP/receipt, hoặc unlock chưa đi cùng checkpoint. Ghi nguyên một file hợp lệ không tự chứng minh các trường đến từ cùng một gameplay boundary. Đổi Warrior/Mage có thể vô tình chia sẻ hoặc tách inventory, level và unlock theo ý agent.

**Đề xuất:** D07 ghi ownership từng trường, thời điểm checkpoint, loss window và success acknowledgement. Application điều phối snapshot nhất quán giữa item/EXP/level/equipment/unlock/checkpoint/consumed identity; exact preserve/rollback rule vẫn chờ owner. F13/F15 có fault matrix tại từng điểm sau death, từng effect, unlock, receipt, trước/sau temp write và replacement; thêm class switch/reload, corrupt/unsupported/full-storage cases. Local snapshot đủ cho MVP; không đòi event store hoặc transaction framework phân tán.

### IR-05 — P1: host và composition đến quá muộn trong phân công baseline

**Xác minh:** [ARCHITECTURE, dòng 9–10][B01] giao simulation clock/command routing cho application; [F03, dòng 15–16][B11] chỉ liệt kê domain paths; [F05, dòng 15][B13] nói đi qua F03; [F15, dòng 15–16][B23] mới sở hữu composition, nhưng Phase 01 đã cần debug arena chạy được ([ROADMAP][B07]).

**Rủi ro:** mỗi controller/debug scene tạo một vòng tick hoặc một cách khởi tạo riêng, rồi F15 phải hợp nhất các hệ thống đã lệch nhau. Baseline đã yêu cầu serialize shared files; thiếu là delivery owner và thời điểm giao, không phải hoàn toàn không có quy trình.

**Sửa đề xuất:** F03 giao minimal application host + clock adapter; pure rules nhận explicit steps. F04 giao composition đầu tiên bằng một writer được Orchestrator chỉ định. F05/F06 gửi intents qua host; F15 mở rộng integration. Không thêm generic bus, DI container hoặc custom physics framework. Các ranh giới kỹ thuật mới vẫn nằm trong tài liệu DRAFT.

### IR-06 — P1: chưa có một bộ oracle combat/stat thống nhất

**Xác minh:** [F03][B11] chưa chọn attack delivery/collision semantics; [F05, dòng 34][B13] còn hỏi pursuit so với patrol; [F06, dòng 26][B14] cần center tolerance được duyệt. [F11, dòng 15 và 29][B19] nêu HP policy nhưng D09 chỉ có modifier math; [F12, dòng 15–26][B20] chưa nói level tăng stats gì hoặc ảnh hưởng HP ra sao.

**Rủi ro:** hai agent chọn instant/projectile, damage lúc bắt đầu/lúc hit hoặc HP absolute/proportional/heal khác nhau; repeated equip vô tình hồi máu; level và gear tự recalc hai lần. Đây là thiếu quyết định, chưa phải yêu cầu phải thêm projectile hay knockback.

**Đề xuất:** **D15, chưa duyệt**, chia slice combat và progression. F02 giữ final-stat/HP authority; F11/F12 chỉ cung cấp contribution được duyệt. Ghi rounding/clamps, mutation timing, current-HP rule, hành vi khi đã chết và cùng step có damage/equip/level. Core slice cần trước consumer đầu tiên, không bắt xây modifier engine tổng quát trong F01.

### IR-07 — P1: “idle” chưa xác định thời gian khi app không hoạt động bình thường

**Xác minh:** không có policy pause/menu/focus/minimize/OS suspend trong 25 file; [ARCHITECTURE, dòng 23 và 29][B01] chỉ có fixed step/bounded updates; [GAME_DESIGN, dòng 43][B04] chưa cho offline rewards.

**Rủi ro:** tiếp tục chạy nền, pause hoặc catch-up sau sleep đều tạo trải nghiệm và kinh tế khác nhau. Một delta lớn không phải owner approval cho offline progression.

**Đề xuất:** **D16, chưa duyệt**, chọn từng trạng thái, quy tắc backlog và ý nghĩa simulation time/real time. Live adapter phải có expected outcome trước khi triển khai. Test cooldown, spawn, HP, reward, save acknowledgement và command availability khi pause/resume hoặc bị stall. Không cần chọn chính sách này để chỉ tạo empty project ở F00.

### IR-08 — P1: bounded enemies chưa làm farm vô hạn an toàn

**Xác minh:** [F09, dòng 26–29][B17] chỉ nêu no unbounded entities; stable idempotent entitlements được yêu cầu trong [ARCHITECTURE, dòng 24 và 29][B01]. Baseline chưa quy định phạm vi giữ receipt và save growth.

**Rủi ro:** lưu mọi killed spawn/consumed reward ID khiến RAM/save tăng mãi dù số enemy sống cố định; queue và log cũng có thể tích lũy. Chưa có leak nào được đo.

**Đề xuất:** owner/technical contract xác định scope run/attempt/cycle, retention/compaction và rejection của stale work. Giới hạn active/retained nodes, pending spawn, command/event backlog, receipts/history, logs và serialized save. Sau compact/reload, thử lại event cũ và event mới hợp lệ. F09 chỉ chứng minh state mình sở hữu; F15/F16 kiểm tra toàn hệ thống với F10/F12/F13 thật. Không mặc định giữ lifetime journal.

### IR-09 — P1: MVP không thể chứng minh farm-versus-advance như mục tiêu sản phẩm

**Xác minh:** [GAME_DESIGN, dòng 12, 25, 27 và 37][B04] nêu lựa chọn farm/advance; dòng 31 chỉ có một playable area, [F08, dòng 8 và 26][B16] cấm chạy placeholder.

**Hệ quả:** unlock status không phải một lựa chọn giữa hai challenge có rủi ro/thu nhập khác nhau. Một lần clear seeded scenario không chứng minh retention, chiều sâu build hoặc lý do quay lại ngày sau.

**Sửa tài liệu:** giữ một-map MVP và giới hạn claim: readability, useful reward/gear feedback, hiểu thất bại, retry và conquest→farm continuity, ý định replay ngắn hạn. Milestone kiểm chứng progression giữa area/retention cần scope riêng. Không tự thêm map, skill tree hoặc rebirth để làm pillar trông hoàn chỉnh.

### IR-10 — P2: F01 có thể biến thành thiết kế toàn hệ thống trước prototype

**Xác minh:** [ARCHITECTURE, dòng 16–27][B01] gom Definition/Runtime/Command/Event/Progression/RNG/Save vào freeze F01; [F01, dòng 22][B09] chỉ có một task schema/fixture rộng. [DECISIONS, dòng 33][B02] đã cho phép slices nhưng chưa map rõ deliverable và consumer.

**Sửa đề xuất:** register bốn slice: first combat, run/wave/farm, reward/progression, durable checkpoint. Phase 00 chỉ giao core cần ngay và minimum D07 identity/ownership; save/economy cụ thể chưa dùng vẫn pending. Mỗi slice có owner/version/approved refs/fixture/consumers. Việc hoàn tất F01 core không phê duyệt mọi contract về sau.

### IR-11 — P2: F06 có prerequisite kiểm chứng ngoài implementation DAG

**Xác minh:** [F06, dòng 11][B14] phụ thuộc F03/F04; dòng 22/29/34 đòi so Warrior. [FEATURE_BREAKDOWN, dòng 29][B03] cho F05/F06 làm song song.

**Sửa đề xuất:** giữ code song song; F06 comparative criterion chờ versioned verified F05 fixture, ghi BLOCKED khi thiếu. Không gọi full F06 VERIFIED khi mới chạy Mage local smoke. F15/F16 chạy lại hai class trong integration thật. Đây là verification edge, không phải cycle hoặc lý do thêm runtime dependency giữa controllers.

### IR-12 — P2: task ID có nhưng work package còn quá lớn

**Xác minh:** baseline có **51 task ID duy nhất**, ba task/feature. T02 của [F04][B12] gộp spawn/AI/lifecycle counts/smoke, của [F13][B21] gộp DTO/I/O/load/recovery. Handoff đã đòi owned paths và exact tested SHA ([REVIEW_HANDOFF, dòng 15–37][B05]).

**Sửa đề xuất:** giữ ID cũ; T02 thu nhỏ, T04+ tách các phần có thể review, ghi thứ tự acceptance. Trước dispatch mới gán file allowlist, contract version, prerequisites, fixtures và integration owner. Sau rebase/conflict/dependency change phải kiểm chứng candidate mới; không chuyển PASS của SHA cũ sang integration chưa chạy. Không cần tạo hàng chục feature mới hoặc framework orchestration.

### IR-13 — P2: bootstrap cần kiểm tra false-green ngoài intentional failure

**Xác minh:** [F00, dòng 26–29][B08] có intentional failing test, chưa nêu zero tests, timeout/hang, wrong engine version hay clean-cache import. Headless scene smoke chưa chứng minh renderer hoạt động trên Windows.

**Sửa đề xuất:** tách import, runner, headless startup và rendered Windows startup. Zero discovered/skipped execution/missing or wrong engine/timeout không được PASS. Negative fixture tách normal suite và vẫn được chạy như control. D11 phải chọn exact command/tool contract; không phát minh command đã chạy hoặc runner version trong review.

### IR-14 — P2: shared workflow chưa được kiểm chứng giữa Codex và Claude Code

**Xác minh:** [REVIEW_HANDOFF][B05] có role/result protocol chung, nhưng baseline không có root instruction entry points hay adapter/parity evidence.

**Sửa tài liệu:** thêm root AGENTS.md dẫn tới canonical handoff và CLAUDE.md import cùng file. Cách import là phương án tài liệu phù hợp để không lệ thuộc việc direct AGENTS discovery có bật trong một phiên bản/môi trường Claude cụ thể; xem nguồn chính thức bên dưới. Không sao chép gameplay rules thành hai bộ.

**Còn mở:** khi được phép setup, mỗi tool ghi version, loaded instructions, working directory, OS/shell và chạy cùng positive/negative fixtures. So cùng behavior/evidence schema, không đòi model viết code hoặc prose giống hệt. Review này không chạy hai công cụ để chứng minh parity.

### IR-15 — P2: 1080p/60 chưa phải benchmark contract

**Xác minh:** [GAME_DESIGN, dòng 39][B04], [D08][B02] và [F16][B24] thừa nhận target chưa đo; thiếu workload/cap/duration/budget và CPU/power/driver thực tế.

**Đề xuất:** pin môi trường và normal/boss/stress/long-farm workload; đo frame-time tails và simulation progress, RAM/VRAM, state/save growth cùng FPS. Rendered Windows release/exported build mới cung cấp evidence cho GPU/frame time trên laptop. Headless throughput là loại bằng chứng khác. Giữ profiling sớm F04–F07 vốn đã có trong baseline; không dời mọi phép đo đến F16.

### IR-16 — P2: tuning phải giữ một nguồn dữ liệu canonical

**Xác minh:** [F16, dòng 16][B24] sở hữu game/content/balance/, trong khi class/wave/item/equipment/progression data thuộc các feature khác ([F05][B13], [F06][B14], [F07][B15], [F10][B18], [F11][B19], [F12][B20]).

**Rủi ro:** thêm balance override trùng giá trị hoặc tự sửa file của owner khác. Baseline không chứng minh lỗi đã xảy ra.

**Sửa đề xuất:** F16 nhận path assignment tạm thời/serialized cho definition đang là nguồn thật; không tạo directory hoặc override chỉ vì cây thư mục đề xuất có tên balance. Thay mechanic cần decision mới; tuning hợp lệ phải rerun affected regressions.

### IR-17 — P2: boss và “meaningful” progression cần bằng chứng người chơi

**Xác minh:** [F07, dòng 6, 22, 26][B15] chủ yếu định nghĩa boss bằng wave 30 và terminal events. [GAME_DESIGN, dòng 37][B04] có hướng đo, [F14, dòng 34][B22] và [F15, dòng 26/34][B23] chưa có oracle usability/playtest đủ cụ thể.

**Đề xuất:** D08/D15 phê duyệt một boss fixture quan sát được, cách hiểu vì sao chết và pacing; stat-only boss là một lựa chọn được phép cân nhắc, không mặc định thêm telegraph/skill system. Khi có combat và khi có gear, quan sát người chơi nhận ra target, giải thích death, mô tả hiệu quả gear/level và quyết định thử lại. F14 kiểm tra 1080p, input/window matrix đã khai báo, stale screens, repeated clicks và failure feedback. Các threshold cần owner duyệt; không tự đặt retention score.

## 4. Gameplay, progression và scope: nên kiểm chứng điều gì?

Không có căn cứ kết luận game đã hay hoặc đã thất bại. Điểm mạnh thiết kế nằm ở hai hành vi class có thể nhận ra trên cùng arena, trận đấu ít yêu cầu asset và việc không tự ép người chơi chuyển map. Điểm yếu lớn là nhịp quan sát có thể vượt nhịp quyết định: nếu gear chỉ lớn số hơn, level không có payoff và map sau không chơi được, phần lớn phiên chơi là chờ.

| Mốc | Bằng chứng nên thu trong scope hiện tại | Không được suy ra |
|---|---|---|
| Combat F05/F06 | Người chơi thấy khác nhau giữa patrol/chaining và center casting; đọc được target/damage/death | Hai class cân bằng hoặc có build depth |
| Reward/gear F10–F12 | Reward có tác động quan sát được; full-inventory policy không vô tình chặn tiến triển; biết lựa chọn nào để retry | Cần thêm affix tree, shop hoặc crafting |
| Boss/conquest F07/F15 | 30-wave flow đúng; boss payoff và failure/retry dễ hiểu dưới policy được duyệt | Một lượt seeded clear chứng minh pacing cho mọi người |
| Farm/save F09/F13/F15 | Stable difficulty, stop/reload đúng, reward còn ý nghĩa trong phạm vi được duyệt | Offline retention hoặc farm/advance trade-off giữa hai map |
| Validation F16 | Pacing/class metrics theo fixtures và quan sát người chơi có giới hạn rõ | D1/D7 retention hay market success |

**Giữ scope:** một arena, Warrior/Mage, canonical 30 waves, farm riêng, basic inventory/equip/EXP, minimal HUD và checkpoint persistence nếu D07 được duyệt. Cho phép debug short fixture, không thay canonical test.

**Chưa kéo vào MVP:** playable map thứ hai, evolution forms, wings, rebirth, additional classes, action mode, offline reward, monetization, multiplayer, complex affix/crafting và final-art pipeline. Các khoảng trống của core loop phải được giải quyết bằng policy tối thiểu hoặc scope decision rõ ràng, không bằng hệ thống mới tự phát.

Không ước lượng số tuần từ một inventory 17 feature. Khối lượng thực tế phụ thuộc policy save/retry, actor workload, input/support matrix và chất lượng hình ảnh owner chọn.

## 5. Kiến trúc và phát triển song song

**Điểm đã kiểm chứng tốt ở baseline:** 17 feature, **51 cạnh dependency tường minh**, không cycle hoặc dependency ID không tồn tại; ba bảng dependency tương ứng nhất quán. Các proposed subtree ban đầu không có prefix collision giữa feature. Domain/presentation/persistence đã có hướng phụ thuộc đúng, Resource/runtime separation, shared-file serialization và chống ECS/DI/network framework không cần thiết.

Điều này chưa chứng minh parallel implementation an toàn: schema và runtime state vẫn có thể xung đột dù file không trùng. Đề xuất ranh giới nhỏ nhất:

| Authority | Delivery/consumer | Giới hạn |
|---|---|---|
| Content/contract custody | F01, mở rộng theo slice | Chỉ interface đang cần; không sinh schema economy/save chưa duyệt |
| HP/final stats | F02; F11/F12 cung cấp contribution | Một authority; formulas/HP timing theo D09/D10/D15 |
| Step/command/run-generation host | F03 | Clock adapter riêng; pure rules nhận explicit steps; không xây physics engine mới |
| Spawn + composition đầu | F04 | Một writer cho shared composition; controllers tái sử dụng |
| Reward/checkpoint consistency | Application phối hợp F10/F12/F13 | Một boundary theo policy; atomic file I/O không thay invariant gameplay |
| Full loop | F15 | Mở rộng hệ thống đã chạy, không chờ F15 mới wiring |
| Tuning | F16 nhận path lease phù hợp | Không nhân đôi nguồn authored values |

F05/F06/F07 có thể triển khai song song sau prerequisites; comparison F06 đợi verified F05 fixture. F10/F12 có thể song song sau shared entitlement contract; dùng contract fixture cho consumer chưa tồn tại và kiểm chứng thật tại F15. F10 không chờ implementation F11 vì F11 đã phụ thuộc F10. Tương tự F04 dùng spawn-accounting fixture của mình, không chờ F07; F02 test pure rule trước, host rejection thật ở F03/F15.

Orchestrator gán một writer cho project config, CI, shared contracts, fixtures và composition. Worktree, writable test saves, logs/evidence và process state phải riêng. Thay contract hoặc resolve conflict làm thay đổi candidate phải lấy evidence ở SHA mới. Một compatible interface fixture không phải bằng chứng rằng feature tương lai đã hoạt động.

## 6. QA: bộ evidence tối thiểu cần có sau khi được phép triển khai

| Loại kiểm chứng | Cases then chốt | Trạng thái hiện tại |
|---|---|---|
| Bootstrap | Clean import; normal/intentional failure; zero-test; timeout; wrong version; headless và rendered startup riêng | NOT_RUN |
| Pure contracts/combat | Nested mutation isolation; invalid/non-finite data; exact/overkill damage; dead/invalid targets; range/cooldown/tie/order | NOT_RUN, oracle còn pending |
| Run lifecycle | Pending spawn khi live=0; deferred/failure accounting; 29→30; boss/player same step; stop/retry/stale callbacks | NOT_RUN |
| Progression | Full inventory; approved disposal/replacement; duplicate vs new attempt; loot rejected + EXP; equip/level/damage ordering | NOT_RUN, D14/D15 chưa duyệt |
| Persistence | Profile/class ownership; receipt/progression consistency; mọi crash boundary; corrupt/unsupported/full storage; valid recovery | NOT_RUN |
| UI/playtest | Repeated clicks; obsolete profile/actor screen; real failure feedback; input/readability; lý do retry | NOT_RUN |
| Long run/performance | Active và retained state, queues/receipts/log/save size, p95/p99 frame time, simulation time, resume | NOT_RUN |
| Tool parity | Hai công cụ đọc cùng rules/task manifest và giữ cùng failure/evidence contract | NOT_RUN |

Test phải có expected outcome từ approved decision. “Đã thêm một dòng test plan” chưa phải coverage đã chạy. Negative fixtures, missing tools hay skipped execution không được đổi thành PASS. Recovery/persistence test dùng dữ liệu riêng, không dùng save thật của người chơi.

## 7. Khả thi trên RTX A1000 Mobile 4 GB VRAM, 32 GB RAM

**Suy luận kỹ thuật:** scope 2D stickman, flat arena và effects giới hạn là hướng hợp lý để thử trên laptop này. **Chưa xác minh:** CPU cụ thể, driver, power/TGP/thermal behavior, actual workload và mức 60 FPS. Tên GPU + RAM không đủ để hứa số lượng enemy.

Godot liệt kê Compatibility như điểm bắt đầu phù hợp cho 2D không cần advanced features; đây là **ứng viên D11**, chưa phải renderer đã chọn hoặc benchmark của VOID REBIRTH ([Godot renderers](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)). Godot cũng nói nhu cầu phần cứng phụ thuộc scope/renderer/resolution/settings và khuyến nghị đo project trên máy thật ([system requirements](https://docs.godotengine.org/en/stable/about/system_requirements.html)).

**Khuyến nghị đo sau approval:** workload normal, boss/adds nếu được duyệt, stress và sustained farm, ghi số actor, spawn rate, effects, HUD, inventory và save load. Dùng rendered Windows release/exported build; ghi CPU/GPU/driver, engine/renderer, resolution, VSync/cap, AC/power mode, background workload, warm-up, duration và repeated runs. Báo mean FPS, p95/p99 frame time, hitches, CPU/GPU timing khi có, RAM/VRAM và growth của queues/receipt/save. Counter không đo được phải ghi unavailable.

60 FPS tương ứng khoảng **16,67 ms mỗi frame** về toán học; đây không phải percentile budget đã được duyệt. Fixed-step simulation có thể chạy chậm dưới overload khi số physics steps/frame bị giới hạn, nên phải đo simulation progress cùng frame time ([ProjectSettings](https://docs.godotengine.org/en/stable/classes/class_projectsettings.html#class-projectsettings-property-physics-common-max-physics-steps-per-frame)). Không dùng headless result để kết luận GPU đủ nhanh.

Trước khi thêm spatial partitioning, pooling hay multithreading, đo xem targeting/updates, draw/material changes, transparency/effects hoặc state retention thực sự là bottleneck. Dùng lại material/texture hợp lý và hạn chế visual noise là ứng viên tối ưu rẻ; Godot giải thích batching/state-change cost trong [GPU optimization](https://docs.godotengine.org/en/stable/tutorials/performance/gpu_optimization.html). Không yêu cầu chuyển 3D hoặc mua công cụ.

## 8. Codex và Claude Code: tương thích ở mức nào?

Baseline đã có một canonical role/task/result contract. Bản sửa thêm **AGENTS.md** và **CLAUDE.md → @AGENTS.md**, giữ nội dung workflow ở REVIEW_HANDOFF. [OpenAI guide](https://developers.openai.com/codex/guides/agents-md/) mô tả project instruction discovery; [Claude Code guide](https://code.claude.com/docs/en/memory) mô tả CLAUDE/AGENTS và import. Các quy tắc discovery phụ thuộc phiên bản/config; entry point không tự chứng minh hai phiên chạy đã load đúng.

Tiêu chuẩn tương thích đề xuất: cùng approved decisions, base/prerequisite SHA, owned paths, fixtures, command outcomes và result fields. Không đòi hai model tạo file/code/text giống từng byte. Nếu native subagent khác nhau, dùng role handoff tuần tự và ghi hạn chế independence. Người nhận handoff kiểm tra current source thay vì tin tóm tắt của người trước.

Sau setup được phép, chạy cùng positive fixture và negative controls trên từng tool: intentional failure, zero tests, missing/wrong engine, timeout, unresolved decision và exact-SHA handoff. Tool thiếu Windows/GPU ghi NOT_RUN cho evidence đó; không bịa thành công bằng headless Linux. Không tạo paid-service dependency hoặc role-skill framework trong review.

## 9. Quyết định cuối về Phase 00

| Cổng | Điều kiện tối thiểu để mở | Tình trạng sau review |
|---|---|---|
| Start F00 | Owner phê duyệt scope F00; D11 exact engine/tooling/renderer/test contract; assigned base, paths, verifier | **BLOCKED; chưa approval** |
| Start F01 | F00 verified; F01 scope approved; D11 core contracts + minimum D07 identity/ownership; chỉ D15 slice thật sự cần cho current interface | **BLOCKED; prerequisites chưa có** |
| Exit Phase 00 | Evidence thật cho F00 và core F01; deferred slice registry và next-consumer gates rõ | **NOT_RUN** |
| Begin gameplay | Approval riêng và relevant D01–D16 slices của feature tiếp theo | **Chưa được phép** |

Đường tiến ngắn nhất là quyết định riêng F00 + tooling, sau đó F01 core. Không cần chốt rebirth, evolution, offline, toàn bộ economy hoặc mọi D01–D10 để mở empty-project bootstrap. Đồng thời việc owner duyệt F00 không tự authorize gameplay hay Phase 01.

## 10. Những gì đã sửa và những gì chưa được đóng

| Nhóm tài liệu | Thay đổi trong review |
|---|---|
| DECISIONS | Mở rộng commit/ownership/HP/payoff questions; thêm D14 item lifecycle, D15 combat/stat semantics, D16 session time; tất cả là candidate |
| GAME_DESIGN | Tách product loop khỏi giới hạn một-map validation; thêm câu hỏi recovery và playtest sớm |
| ARCHITECTURE + F01–F04 | Staged contracts; one stat/HP authority; minimal host và composition delivery trước first combat |
| F05–F12 | Task nhỏ, conditional oracles, comparison/fixture prerequisites, retry/overflow/HP/lifecycle/bounded-state coverage |
| F13–F16 | Crash-point matrix, UI behavior, full-loop verification, rendered benchmark và state growth |
| ROADMAP/FEATURE_BREAKDOWN/INDEX | F00/F01 gates và verification dependencies; giữ implementation DAG và toàn bộ DRAFT |
| REVIEW_HANDOFF + root entry points | Một workflow, shared-path leases, exact-SHA retest và tool-parity boundary |
| REVIEW_REPORT | Giữ nguyên lịch sử, thêm link tới review độc lập này |
| INDEPENDENT_REVIEW | Báo cáo hiện tại, evidence và final verdict |

**Đã xử lý ở mức tài liệu:** thiếu delivery ownership, thiếu explicit verification gates, task/AC còn quá thô, traceability và giới hạn claim. **Chưa đóng gameplay blockers:** lựa chọn inventory/retry/save/HP/lifecycle, numeric workload/balance targets và owner approval. Cập nhật đề xuất không phải runtime fix, approval hoặc PASS.

### Kiểm tra tài liệu sau sửa

Đã chạy static checker bằng Python và git diff --check trên bộ tài liệu sau sửa, exit code 0. Đã có lượt đọc consistency độc lập thứ hai để kiểm tra dependency ẩn, shared ownership và approval gates. Kết quả:

| Kiểm tra thực sự đã chạy | Kết quả |
|---|---|
| Coverage và tính đúng nguồn | 25/25 baseline files đọc đầy đủ; 25/25 Git blob SHA khớp cây GitHub; 70.978 byte, 891 dòng |
| Scope diff | 25 Markdown cũ được cập nhật; 3 Markdown mới: AGENTS.md, CLAUDE.md, INDEPENDENT_REVIEW.md; tổng 28 Markdown; không tạo project.godot hoặc gameplay file |
| Feature/decision status | 17/17 feature giữ đúng dòng DRAFT ban đầu; B01–B05 không thay; D01–D16 đều nằm trong register candidate, không có owner approval mới |
| Dependencies | 51 cạnh implementation giữ nguyên; feature specs, breakdown và index nhất quán; không cycle; thêm verification edge F06→F05 vẫn không cycle |
| Task IDs | 82/82 ID duy nhất; giữ đủ 51 ID cũ; các task bổ sung vẫn DRAFT |
| Link/format | 141 relative Markdown links và heading targets hợp lệ; table columns nhất quán; git diff --check sạch |
| Findings | 17 ID duy nhất: 1 P0, 8 P1, 8 P2, 0 P3 |
| Shared paths / prerequisite review | F03 host, F04/F15 composition theo lượt một writer; backward waits F02→F03, F04→F07 và F10→F11 được thay bằng contract fixtures, live integration kiểm chứng đúng giai đoạn |

Đây là kết quả kiểm tra tài liệu. Mọi engine/runtime/rendering/performance/playtest/tool-parity check vẫn NOT_RUN. Không chuyển các kết quả cấu trúc trên thành feature VERIFIED hoặc gameplay PASS.

## 11. Coverage: toàn bộ 25 tài liệu baseline

| # | Tài liệu | Coverage |
|---|---|---|
| 01 | [docs/ARCHITECTURE.md](ARCHITECTURE.md) | Đã đọc toàn bộ; [baseline][B01] |
| 02 | [docs/DECISIONS.md](DECISIONS.md) | Đã đọc toàn bộ; [baseline][B02] |
| 03 | [docs/FEATURE_BREAKDOWN.md](FEATURE_BREAKDOWN.md) | Đã đọc toàn bộ; [baseline][B03] |
| 04 | [docs/GAME_DESIGN.md](GAME_DESIGN.md) | Đã đọc toàn bộ; [baseline][B04] |
| 05 | [docs/REVIEW_HANDOFF.md](REVIEW_HANDOFF.md) | Đã đọc toàn bộ; [baseline][B05] |
| 06 | [docs/REVIEW_REPORT.md](REVIEW_REPORT.md) | Đã đọc toàn bộ; [baseline][B06] |
| 07 | [docs/ROADMAP.md](ROADMAP.md) | Đã đọc toàn bộ; [baseline][B07] |
| 08 | [docs/features/F00-bootstrap.md](features/F00-bootstrap.md) | Đã đọc toàn bộ; [baseline][B08] |
| 09 | [docs/features/F01-content-contracts.md](features/F01-content-contracts.md) | Đã đọc toàn bộ; [baseline][B09] |
| 10 | [docs/features/F02-combat-health.md](features/F02-combat-health.md) | Đã đọc toàn bộ; [baseline][B10] |
| 11 | [docs/features/F03-targeting-movement.md](features/F03-targeting-movement.md) | Đã đọc toàn bộ; [baseline][B11] |
| 12 | [docs/features/F04-arena-spawn.md](features/F04-arena-spawn.md) | Đã đọc toàn bộ; [baseline][B12] |
| 13 | [docs/features/F05-warrior-idle.md](features/F05-warrior-idle.md) | Đã đọc toàn bộ; [baseline][B13] |
| 14 | [docs/features/F06-mage-idle.md](features/F06-mage-idle.md) | Đã đọc toàn bộ; [baseline][B14] |
| 15 | [docs/features/F07-conquest-waves.md](features/F07-conquest-waves.md) | Đã đọc toàn bộ; [baseline][B15] |
| 16 | [docs/features/F08-world-selection.md](features/F08-world-selection.md) | Đã đọc toàn bộ; [baseline][B16] |
| 17 | [docs/features/F09-endless-farm.md](features/F09-endless-farm.md) | Đã đọc toàn bộ; [baseline][B17] |
| 18 | [docs/features/F10-loot-inventory.md](features/F10-loot-inventory.md) | Đã đọc toàn bộ; [baseline][B18] |
| 19 | [docs/features/F11-equipment.md](features/F11-equipment.md) | Đã đọc toàn bộ; [baseline][B19] |
| 20 | [docs/features/F12-exp-leveling.md](features/F12-exp-leveling.md) | Đã đọc toàn bộ; [baseline][B20] |
| 21 | [docs/features/F13-persistence.md](features/F13-persistence.md) | Đã đọc toàn bộ; [baseline][B21] |
| 22 | [docs/features/F14-hud-selection.md](features/F14-hud-selection.md) | Đã đọc toàn bộ; [baseline][B22] |
| 23 | [docs/features/F15-vertical-slice.md](features/F15-vertical-slice.md) | Đã đọc toàn bộ; [baseline][B23] |
| 24 | [docs/features/F16-balance-performance.md](features/F16-balance-performance.md) | Đã đọc toàn bộ; [baseline][B24] |
| 25 | [docs/features/INDEX.md](features/INDEX.md) | Đã đọc toàn bộ; [baseline][B25] |

Nguồn công cụ bên ngoài được đọc ngày 2026-12-13: Godot renderers, system requirements, command-line tutorial, ProjectSettings, GPU optimization và Resource; OpenAI AGENTS guide; Claude Code memory/instruction guide. Stable docs là nguồn tham khảo tại ngày review, không pin engine cho D11. [Godot CLI](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html) phân biệt import/headless/scene commands; [Resource](https://docs.godotengine.org/en/stable/classes/class_resource.html) là cơ sở để kiểm tra nested mutation isolation. Mọi command thực thi và exact API phải được đối chiếu lại với version owner chọn.

[B01]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/ARCHITECTURE.md
[B02]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/DECISIONS.md
[B03]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/FEATURE_BREAKDOWN.md
[B04]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/GAME_DESIGN.md
[B05]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/REVIEW_HANDOFF.md
[B06]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/REVIEW_REPORT.md
[B07]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/ROADMAP.md
[B08]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F00-bootstrap.md
[B09]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F01-content-contracts.md
[B10]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F02-combat-health.md
[B11]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F03-targeting-movement.md
[B12]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F04-arena-spawn.md
[B13]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F05-warrior-idle.md
[B14]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F06-mage-idle.md
[B15]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F07-conquest-waves.md
[B16]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F08-world-selection.md
[B17]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F09-endless-farm.md
[B18]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F10-loot-inventory.md
[B19]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F11-equipment.md
[B20]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F12-exp-leveling.md
[B21]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F13-persistence.md
[B22]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F14-hud-selection.md
[B23]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F15-vertical-slice.md
[B24]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/F16-balance-performance.md
[B25]: https://github.com/rua-den/void-rebirth/blob/fe81408d8295e2ef883b135420c683927fa7d307/docs/features/INDEX.md
