# Kiểm kê module

[Kế hoạch kiểm chứng migration](#ke-hoach-kiem-chung) · [Ma trận đối chiếu theo nghiệp vụ](BUSINESS_LOGIC.md#doi-chieu-migration)

**26/26 module đã kiểm tra bằng phân tích tĩnh.** Trạng thái rà soát đếm module theo ranh giới dưới đây. Trạng thái migration tóm tắt cả module, còn kết luận từng quy tắc, kể cả các luật đã chuyển, ở [BUSINESS_LOGIC.md](BUSINESS_LOGIC.md). [ARCHITECTURE.md](ARCHITECTURE.md) chứa schema, ma trận API và các điều kiện vận hành.

| ID | Module | Vị trí triển khai | Chức năng và chiều phụ thuộc | Trạng thái migration và căn cứ | Rà soát |
|---|---|---|---|---|---|
| M1 | Hạ tầng, cấu hình và kiểm thử tích hợp | `docker-compose.yml:20`<br>`backend/Makefile:7`<br>`test_e2e.py:55` | Compose → PostgreSQL/Redis/AI/5 Go/Dashboard; E2E → gateway, ghi dữ liệu test. | Chưa đủ bằng chứng đối chiếu. Thiếu kết quả chạy và cấu hình triển khai cũ. | Đã kiểm tra |
| M2 | Gateway, định tuyến và giới hạn tần suất | `backend/services/gateway/cmd/server/main.go:41` | Client → proxy HTTP/WS → bốn service hoặc AI; Redis đếm IP, đĩa nhận upload. | Chưa đủ bằng chứng đối chiếu. Có mã proxy; không có gateway cũ tương ứng. Có khai báo route chồng lấn. | Đã kiểm tra |
| M3 | Thư viện Go dùng chung | `backend/core/config/config.go:32`<br>`backend/core/middleware/auth.go:22`<br>`backend/core/moderation/moderation.go:64` | Năm module Go → core qua import; config, JWT, quyền, cache, mã lỗi, AI, xóa file. | Chưa đủ bằng chứng đối chiếu. Thư viện dùng chung của kiến trúc mới. | Đã kiểm tra |
| M4 | Phiên, tài khoản và xác thực | `backend/services/identity/internal/service/auth_service.go:57` | Auth Flutter/Admin → Identity → bcrypt/JWT, users, profiles, refresh_tokens và Redis. | Chuyển một phần. Có nhánh email, thiếu provider xã hội, phone và reset OTP. | Đã kiểm tra |
| M5 | Hồ sơ, tìm người và quan hệ theo dõi | `backend/services/identity/internal/repository/identity_repo.go:272` | Mobile/Web → Identity → profiles, subscriptions, posts, notifications. | Chuyển một phần. Có quyền sửa của owner và hai chiều hủy follow, chưa thấy owner xóa tài khoản. | Đã kiểm tra |
| M6 | Tệp tải lên, phân phối và dọn media | `backend/services/gateway/cmd/server/main.go:69`<br>`backend/core/moderation/media_cleanup.go:11` | Flutter → gateway multipart → thư mục dùng chung; Post/Admin xóa, AI đọc. | Chuyển một phần. Có upload và dọn theo nội dung, thiếu CRUD images/videos riêng. | Đã kiểm tra |
| M7 | Bài viết, feed, reels và khám phá | `backend/services/post/internal/service/post_service.go:35`<br>`backend/services/post/internal/repository/post_repo.go:146` | Hai Flutter → Post → AI + posts; feed đọc profiles, subscriptions, likes, comments, saved_posts. | Chuyển một phần. Giữ ownership và hiển thị nội dung; thiếu thuật toán feed gốc và kết quả media chi tiết. | Đã kiểm tra |
| M8 | Bình luận và trả lời | `backend/services/post/internal/repository/post_repo.go:262` | Flutter → Post → AI → comments, posts, notifications; Admin can thiệp. | Chuyển một phần. Có reply và kiểm cha, thiếu sửa nội dung của chủ và auto-report. | Đã kiểm tra |
| M9 | Lượt thích và bài đã lưu | `backend/services/post/internal/repository/post_repo.go:198`<br>`frontend/mobile_app/lib/comments/comment/bloc/comment_bloc.dart:49` | Client → Post → likes, notifications, saved_posts; Post đếm lại trong transaction. | Chuyển một phần. Có thích bài, bookmark có adapter; gọi thích comment lại đi theo ID bài. | Đã kiểm tra |
| M10 | Stories, người xem và tương tác | `backend/services/post/internal/repository/post_repo.go:395`<br>`backend/migrations/00002_post_schema.sql:114` | Client → Post → AI/stories/story_views; feed theo quan hệ và mốc hết hạn. | Chuyển một phần. Ghi seen, nhóm và archive có mã; thiếu viewer list, API tương tác, lịch cleanup. | Đã kiểm tra |
| M11 | Hội thoại, nhóm và thành viên | `backend/services/chat/internal/service/chat_service.go:38`<br>`backend/services/chat/internal/repository/chat_repo.go:519` | Flutter → Chat → profiles/conversations/participants; Hub báo đổi leader. | Chuyển một phần. Tạo nhóm và kiểm leader có mã; direct khác hợp đồng. Hai đường rời nhóm có tác động khác. | Đã kiểm tra |
| M12 | Tin nhắn, tệp, chia sẻ và reaction | `backend/services/chat/internal/repository/chat_repo.go:273`<br>`backend/services/chat/internal/service/chat_service.go:325` | Chat → messages, participants, reactions, posts; upload dùng gateway, sau commit phát WS. | Chuyển một phần. Có xác nhận sender và membership, thiếu CRUD attachments, phần nhận reaction còn thiếu. | Đã kiểm tra |
| M13 | WebSocket, typing và trạng thái đọc | `backend/services/chat/internal/websocket/hub.go:37`<br>`frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart:24` | Hub → socket của member; REST/WS typing và mốc đọc → trạng thái màn hình. | Chuyển một phần. Có tín hiệu và lưu mốc đọc; thiếu nối lại và nhánh nhận một số sự kiện. | Đã kiểm tra |
| M14 | Thông báo trong ứng dụng và push | `backend/services/post/internal/repository/post_repo.go:881`<br>`frontend/mobile_app/lib/feed/widgets/feed_app_bar.dart:23` | Identity/Post → notifications → Mobile; legacy FirebaseMessaging → token thiết bị. | Chuyển một phần. Có hộp thông báo; không tìm thấy nhận/cập nhật token và gửi push FCM. | Đã kiểm tra |
| M15 | Báo cáo và thao tác quản trị | `backend/services/admin/internal/repository/admin_repo.go:467` | Flutter → reports; Dashboard → Admin → bảng target, audit, Redis và đĩa. | Chuyển một phần. Có trạng thái report, duyệt và xử lý theo target; thiếu report tự sinh kiểu worker cũ. | Đã kiểm tra |
| M16 | Thống kê quản trị, audit và đánh giá AI | `backend/services/admin/internal/repository/admin_repo.go:92`<br>`ai_service/AIModel/api.py:162` | Admin → SQL thống kê/audit; Dashboard → gateway → AI metrics/predict. | Chưa đủ bằng chứng đối chiếu. Có triển khai, thiếu mã màn hình/tính toán cũ và kết quả metrics thực đo. | Đã kiểm tra |
| M17 | Kiểm duyệt văn bản, ảnh và video | `ai_service/AIModel/api.py:101`<br>`ai_service/AIModel/media_moderation.py:385`<br>`backend/core/moderation/moderation.go:187` | Post/Admin → Flask → model hoặc media → điểm/trạng thái → PostgreSQL. | Chuyển một phần. Giữ ngưỡng; cách kích hoạt và lưu vết từng media khác worker cũ. | Đã kiểm tra |
| M18 | Huấn luyện mô hình văn bản | `ai_service/AIModel/trainModel.py:46` | Chương trình train → CSV → joblib/metrics/report; Flask nạp model lúc import. | Chưa đủ bằng chứng đối chiếu. Có script hiện tại, thiếu artifact chỉ số và pipeline huấn luyện cũ. | Đã kiểm tra |
| M19 | PostgreSQL, migration và chính sách cũ | `database_schema_complete.sql:61`<br>`legacy_docs/database_schema_master.sql:15` | Compose → DDL gốc; Goose → 4 migrations; dịch vụ truy cập chung bằng SQL/pgx. | Chuyển một phần. Đối chiếu 23 bảng; RLS đã chuyển một phần sang quyền ứng dụng, chưa biết DB triển khai. | Đã kiểm tra |
| M20 | Flutter Mobile, điều hướng và gói giao diện | `frontend/mobile_app/lib/bootstrap.dart:37`<br>`frontend/mobile_app/lib/app/routes/app_router.dart:37` | Mobile → BLoC, repositories, GoApiClient → gateway; state giao diện trên thiết bị. | Chuyển một phần. Đã nối Go ở các luồng chính; một số thao tác UI, phiên và realtime còn chênh lệch. | Đã kiểm tra |
| M21 | Flutter Web và các màn hình | `frontend/web_app/lib/main.dart:32`<br>`frontend/web_app/pubspec.yaml:48` | Web → gói Dart dùng chung của Mobile → gateway; browser đọc bytes, ghi âm và phát media. | Chưa đủ bằng chứng đối chiếu. Có mã Flutter Web; không có bản Web trước migration để đối chiếu đầy đủ. | Đã kiểm tra |
| M22 | Admin Dashboard và phiên quản trị | `frontend/admin_dashboard/src/App.tsx:21`<br>`frontend/admin_dashboard/src/services/apiClient.ts:180` | React → Vite/Nginx → gateway → Identity/Admin/AI; phiên ở localStorage. | Chưa đủ bằng chứng đối chiếu. Mã React có thật; Angular chỉ xuất hiện trong đề cương. | Đã kiểm tra |
| M23 | PowerSync, Remote Config, lưu trữ cũ | `legacy_docs/legacy_packages/powersync_repository/lib/src/powersync_repository.dart:144` | PowerSync → Supabase/PostgREST; Remote Config → Firebase; SecureStorage → key store thiết bị. | Chuyển một phần. Lưu phiên đã thay cơ chế, chưa tìm thấy đồng bộ offline và Remote Config tương ứng. | Đã kiểm tra |
| M24 | Các đối tượng SQL ngoài luồng đã nối | `backend/migrations/00002_post_schema.sql:114`<br>`backend/migrations/00003_chat_schema.sql:88` | DDL → story_interactions, images/videos, attachments, calls, media_moderation_results; xem từng bảng ở ARCHITECTURE. | Chưa tìm thấy trong phạm vi đã kiểm tra. Không nối được reader/writer Go chuyên biệt cho các bảng nêu ở đây. Một số dữ liệu nằm trong posts/media hoặc messages. | Đã kiểm tra |
| M25 | Báo hiệu cuộc gọi và chế độ tự biến mất | `backend/services/chat/internal/service/chat_service.go:458`<br>`frontend/mobile_app/lib/chats/chat/view/chat_page.dart:378` | Hai Flutter → call_signal → Hub → participants; vanish hiện là state giao diện Mobile. | Chuyển một phần. Có báo hiệu, chưa thấy media transport, lịch sử calls hoặc tự xóa tin. | Đã kiểm tra |
| M26 | Chọn, biên tập media và trạng thái trên thiết bị | `frontend/mobile_app/lib/feed/widgets/feed_page_controller.dart:56`<br>`frontend/mobile_app/lib/app/routes/app_router.dart:333` | Picker/editor → file/bytes/thumbnail → upload → Post; draft lưu trên thiết bị. | Chưa đủ bằng chứng đối chiếu. Có mã local và ranh giới server, thiếu editor phiên bản trước migration. | Đã kiểm tra |

## Phạm vi theo cây thư mục

- `backend/go.work:3` liệt kê core và đúng năm service. M1–M3, M4–M17 và M19 bao phủ cấu hình, gateway, các tầng Go, migrations, AI, các bảng dùng chung và thành phần đăng ký. Không thấy service notification/storage độc lập; Post xử lý notification, Gateway xử lý storage. Identity dùng core/config.OpenPostgresPool trong main.go:33. Hàm NewDBPool trong internal/database/db.go còn khai báo nhưng chưa thấy entry nào gọi.
- `frontend/mobile_app/lib/` có app/auth, home/navigation, feed/timeline/reels, comments, stories, search, user_profile, chats, notifications, selector và l10n. Từ `app/routes/app_router.dart:37` có thể lần các route độc lập profile/chat/post/story, :158 trở đi là các nhánh feed/timeline/search/reels/user, :277–440 là phần tạo/sửa bài/story, hồ sơ, thống kê. Các trang mở bằng Navigator hoặc PageView được tính vào cùng module cha.
- **20 package Dart cục bộ** trong `frontend/mobile_app/packages/`. Nhóm vận chuyển/dữ liệu gồm api_repository, database_client, user_repository, posts_repository, chats_repository, stories_repository, search_repository (M4–M14). Nhóm phiên/lưu trữ gồm authentication_client/{authentication_client,go_authentication_client,token_storage} và storage/{storage,persistent_storage} (M4, M20, M23). PersistentStorage bọc SharedPreferences; entry dùng callback SharedPreferencesTokenStorage trực tiếp. Nhóm trình bày gồm app_ui (theme, widget), form_fields (Formz), shared (model và tiện ích), insta_blocks (model block), instagram_blocks_ui (render/callback), gallery_media_picker, image_picker_plus và stories_editor (M20/M26). Bằng chứng wiring tại `frontend/mobile_app/lib/main_development.dart:18` và `frontend/mobile_app/lib/app/view/app_init_utilities.dart:18`.
- `frontend/web_app/lib/main.dart:109`–:177 nối các thư mục `src/auth/view`, `src/feed/view`, `src/search/view`, `src/explore/view`, `src/reels/view`, `src/chats/view`, `src/profile/view` và `src/home` (layout, carousel, editor, viewer story). `src/app/bloc/app_bloc.dart:91` gọi logout. Toàn bộ `frontend/admin_dashboard/src/pages/` gồm Login, Dashboard, Users, Posts, Stories, Comments, Reports và AIEvaluation. `components/` có Layout và ModerationScoreChip, `services/` có apiClient và aiModeration. Xem bằng chứng từng trang ở M21/M22 trong BUSINESS_LOGIC.
- `ai_service/AIModel/` chứa Python phục vụ API, xử lý media, train, Dockerfile, requirements, tập CSV và model joblib. `legacy_docs/legacy_packages/` giữ tám nhóm: env, firebase_notifications_client, firebase_remote_config_repository, notifications_client (gói con cùng tên), notifications_repository, powersync_repository, secure_storage, supabase_authentication_client. Có cả implementation thật và lớp interface/local no-op. `legacy_docs/legacy_ai/` chứa hai script worker. `legacy_docs/backup_docs/` chứa ba bản sao đề cương Word, docx_text.txt và de_cuong_extracted.txt; chúng cung cấp bối cảnh thiết kế.
- Ở gốc, đã đối chiếu Compose, SQL, migration plan, manual, script E2E và nội dung đề cương Word. `legacy_docs/schema.docx`, `schema_extracted.txt`, `database.spl` và `database_schema_master.sql` lần lượt là tài liệu schema, bản trích, danh mục dạng Markdown và DDL Supabase. `stitch-skills-main/README.md:84` mô tả ba plugin thiết kế/build/utilities. Không có tham chiếu từ Compose, go.work hay manifest frontend nối chúng vào ứng dụng nên loại khỏi số module.

## Phần chưa đọc chi tiết và dữ liệu còn thiếu

| Nguồn hoặc phạm vi | Phạm vi đã xem và giới hạn kết luận |
|---|---|
| Dependency, cache và build | Bỏ qua nội dung node_modules, dist, .dart_tool, build, __pycache__, mã sinh serializer/localization, lockfile theo từng dependency, ảnh/icon/font/badge, metadata IDE và template CI. Các shell Android/iOS/macOS/Windows/Web và các package widget thuần trình bày được xét vai trò trong cây, không kiểm từng tệp nền tảng/pixel/bản dịch. Không xác nhận build/release cho từng OS. |
| Model/dataset | Xác nhận tệp joblib, header CSV có translated_comment_text và sáu nhãn, đối chiếu đường dẫn train/load. Không deserialize model, đọc toàn bộ mẫu, chạy train hay chấm benchmark. Thiếu model_metrics.json và classification_report.txt. |
| Bản cũ | Thiếu checkout ứng dụng gốc với entry Mobile/Web/Admin, full repository dữ liệu/domains, cấu hình sync server, policy đang hiệu lực, bucket/storage, provider OAuth và worker gửi push. Các bản Word/SQL không xác định được commit, thứ tự triển khai, tài khoản thật hoặc UI cũ nào đã gọi từng tính năng. Bản media worker đặt client bằng None; không tìm thấy helper extract_media_items. Worker comment tìm joblib cạnh moderator.py, thư mục legacy_ai không có tệp này. |
| Môi trường và test | Kiểm tra cú pháp 28 tệp Go bằng gofmt ở chế độ đọc. Đối chiếu logic test_e2e.py với route và handler, không chạy script vì nó tạo tài khoản, tin và nội dung. Test Flutter Web ở test/widget_test.dart:4 chỉ kiểm true, test Mobile ở test/app/view/app_test.dart:49 kiểm Scaffold. Các test package/legacy không được coi là bằng chứng tích hợp. Không có log khởi động, snapshot DB, kết quả chạy 3 client/AI hoặc bản cấu hình production để chứng minh deployment. |
| Tệp cấu hình nhạy cảm | Xét tên khóa, nơi đọc và đường kết nối từ Compose/manifest; không ghi giá trị JWT, mật khẩu, khóa Supabase/Firebase hoặc nội dung phiên. |

## Nhật ký và điểm tiếp tục

| Đợt | Hoàn tất / điều chỉnh | Chưa kiểm tra | Đang kiểm tra | Đã kiểm tra | Tiếp theo |
|---|---|---:|---:|---:|---|
| 1 | Lập 24 mục từ cây | 24 | 0 | 0 | M1–M3, M23 |
| 2 | M1–M3, M23 | 20 | 0 | 4 | Identity, Post, SQL |
| Mở rộng | Bổ sung M25, M26 | 22 | 0 | 4 | M4–M10, M19 |
| 3 | M4–M10, M19 | 14 | 0 | 12 | Chat/Admin/AI |
| 4 | M11–M18, M24, M25 | 4 | 0 | 22 | M20 |
| 5 | M20 | 3 | 0 | 23 | M21 |
| 6 | M21 | 2 | 0 | 24 | M22 |
| 7 | M22 | 1 | 0 | 25 | M26 |
| 8 | M26 | 0 | 0 | 26 | Không còn module trong phạm vi |

**Mốc hiện tại.** 0 chưa kiểm tra, 0 đang kiểm tra, 26 đã kiểm tra. Không còn module chờ rà soát. Những kết luận cần mã cũ hoặc kết quả chạy vẫn giữ giới hạn bằng chứng ghi ở trên.

<a id="ke-hoach-kiem-chung"></a>

## Kế hoạch kiểm chứng migration cập nhật ngày 29/11/2026

**Đã đối chiếu 26/26 module.** Không còn module đang phân tích hoặc chờ phân tích tĩnh. Cả 70 mục trong ma trận đều có vị trí, mô tả hiện tại, tiêu chí mong muốn, mức độ, phụ thuộc và cách kiểm chứng. Các ca chạy dưới đây đang chờ thực hiện. Những pha ghi “Đã hoàn thành” trong kế hoạch lịch sử được dùng để truy ngược quyết định thiết kế. Kết luận từng nghiệp vụ lấy theo [ma trận đối chiếu](BUSINESS_LOGIC.md#doi-chieu-migration).

| Thứ tự | Phạm vi và lý do | Điều kiện kết thúc đợt kiểm chứng |
|---|---|---|
| 1. Xác nhận hệ thống khởi động | M1, M2, M11, M19. Hai cặp đăng ký route có nguy cơ cản Gateway và Chat khởi động. Init SQL và Goose là hai đường tạo schema. [NV57](BUSINESS_LOGIC.md#nv57), [NV58](BUSINESS_LOGIC.md#nv58). | Có log listen của cả hai tiến trình, health thành công, request hợp lệ đến đúng handler, catalog DB thử nêu rõ cách khởi tạo. Ghi nhận riêng từng router nếu chỉ một service khởi động được. |
| 2. Kiểm tra chat từ hai thiết bị | M11–M13, M20, M21. Ưu tiên chat riêng, leader rời, kết nối sau login, read receipt và lời nhắn kèm share. [NV29](BUSINESS_LOGIC.md#nv29), [NV32](BUSINESS_LOGIC.md#nv32), [NV36](BUSINESS_LOGIC.md#nv36), [NV37](BUSINESS_LOGIC.md#nv37), [NV38](BUSINESS_LOGIC.md#nv38). | Hai app thống nhất ID conversation, tin và mốc đã đọc sau tải lại. Mỗi lần rời nhóm có kết quả leader được xác định. Nếu khác, lưu payload, hàng DB và ảnh trạng thái theo cùng thao tác. |
| 3. Kiểm tra kiểm duyệt và hàng đợi quản trị | M7, M8, M15–M18, M22, M24. Tách lúc chấm, dữ liệu đã lưu, khả năng hiển thị, report và audit. [NV45](BUSINESS_LOGIC.md#nv45), [NV46](BUSINESS_LOGIC.md#nv46), [NV49](BUSINESS_LOGIC.md#nv49), [NV52](BUSINESS_LOGIC.md#nv52), [NV53](BUSINESS_LOGIC.md#nv53), [NV54](BUSINESS_LOGIC.md#nv54). | Có bảng kết quả cho approved/manual_review/blocked, lỗi AI, album rỗng/nhiều mục và chấm lại một target. Đối chiếu từng trạng thái DB, visibility, số report và log. Xác định thay đổi nào được chấp nhận. |
| 4. Chốt phạm vi tương thích với bản gốc | M4, M5, M14, M19, M23, M25. Phone, OAuth, recovery, tự xóa profile, offline, push và calls cần đối chiếu phiên bản phát hành hoặc quyết định phạm vi. [NV01](BUSINESS_LOGIC.md#nv01), [NV06](BUSINESS_LOGIC.md#nv06), [NV07](BUSINESS_LOGIC.md#nv07), [NV08](BUSINESS_LOGIC.md#nv08), [NV09](BUSINESS_LOGIC.md#nv09), [NV13](BUSINESS_LOGIC.md#nv13), [NV40](BUSINESS_LOGIC.md#nv40), [NV41](BUSINESS_LOGIC.md#nv41), [NV42](BUSINESS_LOGIC.md#nv42), [NV59](BUSINESS_LOGIC.md#nv59). | Mỗi nhánh có bằng chứng đúng phiên bản hoặc quyết định sản phẩm kèm tiêu chí nghiệm thu. Giữ UNKNOWN đối với phần chưa xác nhận. Ghi rõ các quyền nào chỉ có trong schema/proposal. |
| 5. Đối chiếu các thao tác và dữ liệu còn lại | M5–M10, M12, M16, M20–M22, M26. Dùng mã NV ở bảng tra bên dưới để xác minh các quyền, filter, archive, like comment, phân trang, media hỗn hợp, biểu đồ, cache và editor. | Có kết quả cho từng NV theo ca kiểm chứng tương ứng. Với quy tắc COMPLETE, dùng ca đó làm kiểm tra hồi quy. Với DUPLICATED, ghi riêng điều kiện phục vụ UI và điều kiện server cưỡng chế. |
| 6. Xác minh các ứng viên dọn dẹp | M3, M10, M19, M24. Pool riêng, cleanup story và bảng chưa tìm thấy consumer có thể được dùng qua deployment ngoài repo. [NV60](BUSINESS_LOGIC.md#nv60), [NV61](BUSINESS_LOGIC.md#nv61), [NV62](BUSINESS_LOGIC.md#nv62). | Đã tra caller trong/ngoài repo, lịch job, dữ liệu hiện hữu và nhu cầu giữ archive. Mỗi đối tượng có kết luận giữ, cần thêm bằng chứng hoặc đề xuất xử lý riêng. |

**Ghi nhận kết quả từng nghiệp vụ.** Khi có bằng chứng mới, cập nhật ngay mục NV tương ứng với phiên bản nguồn, dữ liệu thử, kết quả thực tế và nhãn sau đối chiếu. Khi có điều chỉnh phạm vi, ghi rõ chức năng được chấp nhận thay đổi cùng căn cứ. Không suy ra tỷ lệ hoàn thành migration từ số module đã đọc.

### Tra từ module đến mục kiểm chứng

| Module trong bảng kiểm kê | Mục nghiệp vụ và phát hiện | Tiến độ phân tích |
|---|---|---|
| M1 | [NV57](BUSINESS_LOGIC.md#nv57), [NV58](BUSINESS_LOGIC.md#nv58) | Đã đối chiếu |
| M2 | [NV57](BUSINESS_LOGIC.md#nv57), [NV59](BUSINESS_LOGIC.md#nv59) | Đã đối chiếu |
| M3 | [NV59](BUSINESS_LOGIC.md#nv59), [NV60](BUSINESS_LOGIC.md#nv60) | Đã đối chiếu |
| M4 | [NV05](BUSINESS_LOGIC.md#nv05), [NV06](BUSINESS_LOGIC.md#nv06), [NV07](BUSINESS_LOGIC.md#nv07), [NV08](BUSINESS_LOGIC.md#nv08), [NV09](BUSINESS_LOGIC.md#nv09) | Đã đối chiếu |
| M5 | [NV10](BUSINESS_LOGIC.md#nv10), [NV11](BUSINESS_LOGIC.md#nv11), [NV12](BUSINESS_LOGIC.md#nv12), [NV13](BUSINESS_LOGIC.md#nv13), [NV14](BUSINESS_LOGIC.md#nv14), [NV15](BUSINESS_LOGIC.md#nv15) | Đã đối chiếu |
| M6 | [NV16](BUSINESS_LOGIC.md#nv16) | Đã đối chiếu |
| M7 | [NV17](BUSINESS_LOGIC.md#nv17), [NV18](BUSINESS_LOGIC.md#nv18), [NV19](BUSINESS_LOGIC.md#nv19), [NV68](BUSINESS_LOGIC.md#nv68) | Đã đối chiếu |
| M8 | [NV23](BUSINESS_LOGIC.md#nv23), [NV24](BUSINESS_LOGIC.md#nv24) | Đã đối chiếu |
| M9 | [NV20](BUSINESS_LOGIC.md#nv20), [NV21](BUSINESS_LOGIC.md#nv21), [NV22](BUSINESS_LOGIC.md#nv22) | Đã đối chiếu |
| M10 | [NV25](BUSINESS_LOGIC.md#nv25), [NV26](BUSINESS_LOGIC.md#nv26), [NV27](BUSINESS_LOGIC.md#nv27), [NV28](BUSINESS_LOGIC.md#nv28), [NV61](BUSINESS_LOGIC.md#nv61) | Đã đối chiếu |
| M11 | [NV29](BUSINESS_LOGIC.md#nv29), [NV30](BUSINESS_LOGIC.md#nv30), [NV31](BUSINESS_LOGIC.md#nv31), [NV32](BUSINESS_LOGIC.md#nv32), [NV57](BUSINESS_LOGIC.md#nv57) | Đã đối chiếu |
| M12 | [NV33](BUSINESS_LOGIC.md#nv33), [NV34](BUSINESS_LOGIC.md#nv34), [NV35](BUSINESS_LOGIC.md#nv35), [NV36](BUSINESS_LOGIC.md#nv36) | Đã đối chiếu |
| M13 | [NV37](BUSINESS_LOGIC.md#nv37), [NV38](BUSINESS_LOGIC.md#nv38), [NV39](BUSINESS_LOGIC.md#nv39) | Đã đối chiếu |
| M14 | [NV42](BUSINESS_LOGIC.md#nv42), [NV43](BUSINESS_LOGIC.md#nv43) | Đã đối chiếu |
| M15 | [NV44](BUSINESS_LOGIC.md#nv44), [NV45](BUSINESS_LOGIC.md#nv45), [NV46](BUSINESS_LOGIC.md#nv46), [NV47](BUSINESS_LOGIC.md#nv47), [NV48](BUSINESS_LOGIC.md#nv48) | Đã đối chiếu |
| M16 | [NV49](BUSINESS_LOGIC.md#nv49), [NV50](BUSINESS_LOGIC.md#nv50), [NV56](BUSINESS_LOGIC.md#nv56) | Đã đối chiếu |
| M17 | [NV45](BUSINESS_LOGIC.md#nv45), [NV49](BUSINESS_LOGIC.md#nv49), [NV51](BUSINESS_LOGIC.md#nv51), [NV52](BUSINESS_LOGIC.md#nv52), [NV53](BUSINESS_LOGIC.md#nv53), [NV54](BUSINESS_LOGIC.md#nv54), [NV55](BUSINESS_LOGIC.md#nv55) | Đã đối chiếu |
| M18 | [NV56](BUSINESS_LOGIC.md#nv56) | Đã đối chiếu |
| M19 | [NV58](BUSINESS_LOGIC.md#nv58), [NV59](BUSINESS_LOGIC.md#nv59), [NV62](BUSINESS_LOGIC.md#nv62) | Đã đối chiếu |
| M20 | [NV36](BUSINESS_LOGIC.md#nv36), [NV63](BUSINESS_LOGIC.md#nv63), [NV64](BUSINESS_LOGIC.md#nv64), [NV66](BUSINESS_LOGIC.md#nv66), [NV67](BUSINESS_LOGIC.md#nv67), [NV68](BUSINESS_LOGIC.md#nv68), [NV70](BUSINESS_LOGIC.md#nv70) | Đã đối chiếu |
| M21 | [NV63](BUSINESS_LOGIC.md#nv63), [NV65](BUSINESS_LOGIC.md#nv65), [NV66](BUSINESS_LOGIC.md#nv66), [NV67](BUSINESS_LOGIC.md#nv67), [NV68](BUSINESS_LOGIC.md#nv68), [NV70](BUSINESS_LOGIC.md#nv70) | Đã đối chiếu |
| M22 | [NV47](BUSINESS_LOGIC.md#nv47), [NV48](BUSINESS_LOGIC.md#nv48), [NV50](BUSINESS_LOGIC.md#nv50), [NV66](BUSINESS_LOGIC.md#nv66) | Đã đối chiếu |
| M23 | [NV01](BUSINESS_LOGIC.md#nv01), [NV02](BUSINESS_LOGIC.md#nv02), [NV03](BUSINESS_LOGIC.md#nv03), [NV04](BUSINESS_LOGIC.md#nv04) | Đã đối chiếu |
| M24 | [NV28](BUSINESS_LOGIC.md#nv28), [NV54](BUSINESS_LOGIC.md#nv54), [NV61](BUSINESS_LOGIC.md#nv61), [NV62](BUSINESS_LOGIC.md#nv62) | Đã đối chiếu |
| M25 | [NV40](BUSINESS_LOGIC.md#nv40), [NV41](BUSINESS_LOGIC.md#nv41) | Đã đối chiếu |
| M26 | [NV67](BUSINESS_LOGIC.md#nv67), [NV68](BUSINESS_LOGIC.md#nv68), [NV69](BUSINESS_LOGIC.md#nv69) | Đã đối chiếu |

**Bước tiếp theo.** Kiểm tra khởi động Gateway/Chat theo NV57 trên môi trường thử và đối chiếu schema theo NV58. Mốc hiện tại gồm 26 đã đối chiếu, 0 đang đối chiếu, 0 chưa đối chiếu. Kết quả chạy và bản gốc thiếu được theo dõi ở từng mục.

### Các pha trong kế hoạch gốc cần đọc cùng kết quả đối chiếu

| Pha đã ghi nhận | Kết quả rà theo source và tác động đến kế hoạch |
|---|---|
| [23 · Trạng thái đã đọc](../BACKEND_MIGRATION_PLAN.md#L597) | Chat phát read_receipt. Participant API và adapter còn thiếu mốc để hai giao diện khôi phục dấu đã xem. Kiểm tra hai máy ở [NV38](BUSINESS_LOGIC.md#nv38). |
| [24 · Chia sẻ bài](../BACKEND_MIGRATION_PLAN.md#L620) | Kế hoạch mô tả tin share và lời nhắn phụ được ghi nguyên tử. Service hiện gửi bằng hai lần gọi, bỏ qua lỗi của lời nhắn phụ. Đối soát từng ID theo [NV36](BUSINESS_LOGIC.md#nv36). |
| [25 · Lịch xóa story](../BACKEND_MIGRATION_PLAN.md#L645) và [60 · Giữ archive](../BACKEND_MIGRATION_PLAN.md#L996) | Pha 60 ghi rõ lý do gỡ cron. Kiểm chứng tính đúng của archive và caller của hàm còn lại theo [NV61](BUSINESS_LOGIC.md#nv61). |
| [25 · Remote Config](../BACKEND_MIGRATION_PLAN.md#L650) và [47 · Push token](../BACKEND_MIGRATION_PLAN.md#L881) | Kế hoạch đã ghi việc gỡ phụ thuộc. Việc thiếu khả năng tương ứng với SDK cũ là chênh lệch về phạm vi. Cần xác định yêu cầu giữ hoặc bỏ trước khi xếp việc phát triển cho [NV02](BUSINESS_LOGIC.md#nv02) và [NV42](BUSINESS_LOGIC.md#nv42). |
| [46 · Nhiều media](../BACKEND_MIGRATION_PLAN.md#L867) và [47 · Phân trang](../BACKEND_MIGRATION_PLAN.md#L881) | Đã thấy chuẩn hóa danh sách URL và has_more ở feed. Album hỗn hợp và trang đề xuất còn dùng quy tắc riêng cần kiểm tại [NV68](BUSINESS_LOGIC.md#nv68) và [NV63](BUSINESS_LOGIC.md#nv63). |

