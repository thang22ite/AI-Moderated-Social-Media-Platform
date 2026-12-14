# Rà soát code dư thừa sau migration

Ngày 30/11/2026. Đã đối chiếu các mục phân loại trong FE_BE_RESPONSIBILITY, thứ tự triển khai trong MIGRATION_PLAN, task và checkpoint, cùng API_CONTRACT và source tại các điểm gọi liên quan. Phạm vi rà lần này là M1 và các ứng viên đã ghi trong kế hoạch. Kiểm kê từng module còn lại tiến hành khi có bằng chứng nghiệm thu tương ứng.

## Điều kiện bắt đầu

| Phạm vi | Backend | Frontend | E2E và dependency | Kết luận |
|---|---|---|---|---|
| M1 · NV57/NV58 | M1-01 và M1-02 đã đạt. | M1-03 và M1-04 đạt. SharePost tải danh sách theo dõi và cho chọn người nhận. ChatPage gửi read/reaction qua Gateway. | M1-05 đạt trong phạm vi định tuyến NV57 và DB thử NV58. | M1-06 N/A · 0 mục SAFE_TO_REMOVE |
| M19 · NV58/NV59/NV62 | M19-01/02 đạt trên hai DB local. | M19-03/04 đạt qua caller hiện hữu. | M19-05 đạt 6/6 trên mỗi schema và đối soát SQL. | M19-06 N/A · 0 mục SAFE_TO_REMOVE |
| M3 · NV59/NV60 | M3-01/02 và M3-F01 đạt. | M3-03/04 đã xác nhận các caller. | M3-05 đạt E2E local. | Đã xóa một file theo xác nhận ngày 06/12/2026. |
| M10, M20/M21, M24, M26 | Các task Backend và kiểm thử tương ứng còn chờ theo thứ tự của kế hoạch. | Các bước kết nối và kiểm thử tương ứng còn chờ. | Chưa có checkpoint nghiệm thu E2E cho các ứng viên dưới đây. | Chưa đủ điều kiện thực hiện |

Suite Flutter đạt 5/5 với Gateway, Identity, Chat và PostgreSQL thử. E2E M1 gồm chọn người nhận trong SharePost, xác nhận chia sẻ thành công hoặc bị từ chối, ghi đã đọc từ ChatPage và lưu/xóa reaction. Nghiệp vụ mở rộng về chia sẻ, dấu đã đọc phía người gửi và trạng thái lỗi tiếp tục theo NV36, NV38 và NV70. [Checkpoint hiện tại](MIGRATION_PROGRESS.md)

## Danh sách rà soát

`SAFE_TO_REMOVE` yêu cầu module đủ điều kiện và chứng cứ về cả caller trực tiếp lẫn gián tiếp. **Đã xóa một file thuộc M3-06. Hiện có 0 mục chờ duyệt.** Các mục cần xác minh dưới đây chưa được đưa vào danh sách xin duyệt xóa.

| Module và ứng viên | Phân loại | Bằng chứng và dependency | Điều kiện xem lại |
|---|---|---|---|
| M1 · M1-06 · Phần định tuyến và lấy tin nhắn đã sửa trong migration | KEEP_REQUIRED | E2E M1 dùng chính các route và adapter này. API contract không ghi nhận caller production nào đã chuyển khỏi chúng. [Task](MIGRATION_TASKS.md#m1) · [Contract](API_CONTRACT.md#m1) | Giữ các điểm vào hiện hành. Chỉ rà lại khi đã chuyển hết caller sang contract được phê duyệt. |
| M1 · Fixture widget test khởi động App | KEEP_REQUIRED | Test đã chuyển sang DatabaseClient qua UserRepository và Storage cho HydratedBloc. Bài kiểm tra dựng Scaffold đạt. Test cũ dùng notificationsRepository đã được cập nhật trong bước xác minh, không còn là một đề xuất cleanup. [Test](../frontend/mobile_app/test/app/view/app_test.dart) · [App](../frontend/mobile_app/lib/app/view/app.dart#L22) · [NotificationsPage](../frontend/mobile_app/lib/notifications/view/notifications_page.dart#L16) | Giữ bài kiểm tra wiring và luồng notifications production. |
| M20/M21/M26 · NV67 · `GoApiClient.normalizeMediaPath` và `moderation.NormalizeMediaPath` · REMOVE_DUPLICATE | BLOCKED_BY_DEPENDENCY | Flutter gọi ở register, profile, post, story, avatar hội thoại và gửi tin. Flutter nhận origin động từ cấu hình và chuẩn hóa nội dung tin khác text. Go nhận thêm origin nội bộ gateway và trim khoảng trắng. ChatService chuẩn hóa attachmentURL trước INSERT nhưng chuyển nguyên content vào repository. Xóa nhánh Flutter có thể đổi đường dẫn được lưu trong message. [Dart](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L89) · [Nội dung tin](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L567) · [Go](../backend/core/moderation/moderation.go#L251) · [Chat](../backend/services/chat/internal/service/chat_service.go#L64) | Chốt bên sở hữu dạng lưu chuẩn theo từng trường. Kiểm origin khác nhau, URL cũ, album JSON, upload, đọc lại, phát media và xử lý xóa trên Mobile/Web trước khi đề nghị bỏ từng call site. |
| M3 · NV60 · Identity internal/database/db.go, NewDBPool | SAFE_TO_REMOVE trong bản local đã kiểm | Năm entry đều nằm ngoài package legacy. Go overlay bỏ toàn bộ file vẫn build được entry Identity cho Linux và chạy được test pool trên Windows với PostgreSQL. | Đã xóa riêng db.go. Xem checkpoint M3-06 bên dưới. |
| M10/M24 · NV61 · `PostRepository.CleanupExpiredStories` | NEED_REVIEW | Trong workspace chỉ tìm được khai báo Go. Kế hoạch pha 60 ghi đã gỡ cron xóa cứng sau 48 giờ để giữ archive. Tài liệu triển khai và policy retention ngoài repo chưa được kiểm. [Helper](../backend/services/post/internal/repository/post_repo.go#L938) · [Archive](../backend/services/post/internal/repository/post_repo.go#L461) · [Pha 60](../BACKEND_MIGRATION_PLAN.md#L996) | Xác nhận job ngoài repo và test archive với story đã hết hạn. Không bật lại cron trong lúc rà cleanup. |
| M19/M24 · NV62 · Các bảng có DDL nhưng chưa tìm được đường ghi/đọc đủ | NEED_REVIEW | RLS, FK, lịch retention, dữ liệu tồn tại và consumer ngoài repo cần bằng chứng trên môi trường áp dụng. DDL là phần của đường dựng schema và hồ sơ migration. [NV62](FE_BE_RESPONSIBILITY.md#nv62) | Kiểm catalog, job, tích hợp và lịch sử schema ở M19/M24. Mọi đề xuất DDL cần phê duyệt riêng. Không trình xóa file migration trong đợt này. |
| M1/M11/M12/M13 · Route read, reactions, share, WS, `registerPostRoutes`, `newRouter`, `GoDatabaseClient.messagesOf` và các test hợp đồng | KEEP_REQUIRED | Gateway main dùng registerPostRoutes. Chat main dùng newRouter, đăng ký JWT/WS và các handler. Cả Mobile lẫn Web đi qua DI đến cùng adapter. ChatsRepository.messagesOf chuyển tiếp qua interface DatabaseClient. Web trực tiếp đăng ký stream. Test giữ bằng chứng định tuyến và lần phát trang đầu. [Gateway](../backend/services/gateway/cmd/server/main.go#L148) · [Chat](../backend/services/chat/cmd/server/main.go#L56) · [Repository](../frontend/mobile_app/packages/chats_repository/lib/src/chats_repository.dart#L58) · [Web caller](../frontend/web_app/lib/src/chats/view/chats_page.dart#L1383) · [Test hợp đồng](../frontend/mobile_app/test/integration/m1_gateway_contract_test.dart) | Giữ route, middleware, cache, trang tải đầu và luồng broadcast. Dùng bài tích hợp để kiểm hồi quy cho thay đổi sau này. |
| M7/M20/M21 · NV66/NV68 · Kiểm quyền UI và suy kiểu media | KEEP_REQUIRED | NV66 là KEEP_BOTH vì UI và BE có trách nhiệm kiểm khác nhau. NV68 là REPLACE_WITH_API và còn chờ dữ liệu từng media item đã xác nhận từ API. [NV66](FE_BE_RESPONSIBILITY.md#nv66) · [NV68](FE_BE_RESPONSIBILITY.md#nv68) | Chỉ rà fallback NV68 sau khi API đã được duyệt, kiểm payload dữ liệu cũ và tất cả caller đã chuyển. |

FE_BE_RESPONSIBILITY ghi một mục REMOVE_DUPLICATE chính là NV67 và chưa xác nhận mục nào đạt REMOVE_DEAD_CODE. Kiểm tra trong workspace đã đối chiếu bootstrap/DI, route và middleware, interface, stream/callback, bản dựng Docker và các dấu hiệu đăng ký lịch. Các dependency triển khai nằm ngoài workspace chưa xác minh được. Do đó việc thiếu tham chiếu tĩnh chỉ được dùng để khoanh phạm vi rà, chưa đủ làm bằng chứng xóa.

## Checkpoint và trình tự sau khi đủ điều kiện

- **Đã hoàn thành rà điều kiện và ứng viên M1.** Có 0 mục SAFE_TO_REMOVE và 0 file, symbol hoặc dependency bị xóa. Các chỉnh sửa Flutter phục vụ nghiệm thu route và xử lý phản hồi từ Backend đã được ghi trong checkpoint migration. Các module khác cần đủ điều kiện tương ứng trước khi trình danh sách xóa.
- **Sau xác nhận.** Trước mỗi thay đổi, ghi baseline và kiểm caller, DI, route, callback, interface, code generation, job, realtime, cấu hình và module dùng chung. Sau đó chạy kiểm tra tương ứng gồm flutter analyze, flutter test và build target của FE, hoặc go test ./..., go vet ./... và go build ./... trong module Go bị ảnh hưởng. Chạy lại regression và E2E của luồng liên quan, ghi kết quả sau mỗi task. Nếu có regression, dừng task, xác định nguyên nhân và chỉ hoàn tác thay đổi cleanup liên quan nếu cần.
- **Kết quả 01/12/2026.** Suite Flutter đạt 5/5 trên fixture Go/PostgreSQL, gồm menu reaction ở khung hẹp, read từ ChatPage và chọn người nhận trong SharePost. M1-06 là N/A theo phạm vi NV57/NV58. Các ứng viên ngoài M1 giữ phân loại tại bảng. [Checkpoint](MIGRATION_PROGRESS.md)

## M19-06 · 05/12/2026 · Rà sau E2E local

Đã đối chiếu NV58/NV59 (KEEP_BE), NV62 (NEED_REVIEW) và danh mục ứng viên xóa toàn dự án. NV67 thuộc M20/M21/M26. Không có mục REMOVE_DEAD_CODE đã được xác nhận trong M19. Kết quả theo dependency:

| File, symbol hoặc dữ liệu | Phân loại | Bằng chứng và điều kiện xem lại |
|---|---|---|
| database_schema_complete.sql, backend/migrations/00001–00004, postgres_data | KEEP_REQUIRED | Compose mount init SQL và volume tại dòng 31–32; backend/Makefile gọi Goose up/down/status. Hai đường dựng DB được thực thi riêng ở M19-01. Trigger đăng ký trong catalog PostgreSQL gọi hàm updated_at trên năm bảng. |
| AuthMiddleware, kiểm membership/owner trong Chat; GoDatabaseClient, ChatsRepository và ChatBloc | KEEP_REQUIRED | DI ở entry Mobile/Web, route Chat và các BLoC event đọc/sửa/reaction có caller. Test M19-04/05 đi qua các lớp này. M19 không bổ sung luồng production song song để thay thế. |
| backend/tests/m19_schema_test.sql, TestMessageRoutesPostgres, test/integration/m19_contract_test.dart và dev_dependency http | KEEP_REQUIRED | Fixture SQL được gọi trực tiếp khi kiểm NV62; router test kiểm quyền/DB; caller Flutter kiểm envelope và state. _Trace dùng http.BaseClient để quan sát request trước khi giải mã. Các điểm vào test được giữ cho regression M19-07. |
| attachments | BLOCKED_BY_DEPENDENCY | PowerSync gốc JOIN/ghi/sửa/xóa theo message_id; hai attachment có thể thuộc cùng một tin dù URL inline trống. Phải giải quyết NV34/M12 và xác minh dữ liệu cũ trước khi xem lại. |
| media_moderation_results | BLOCKED_BY_DEPENDENCY | Worker legacy gọi _save_media_result và upsert theo từng media; PowerSync gốc khai báo bảng. Cần xác nhận vòng đời worker và dữ liệu trước mọi đề xuất dọn ở M24. |
| images, videos, calls, story_interactions | NEED_REVIEW | Có FK; schema PowerSync khai báo images/videos. Phát call_signal qua WebSocket và ghi story_views là nghiệp vụ riêng. Dấu vết này chưa chứng minh lịch sử cuộc gọi, media hoặc tương tác widget có thể bỏ. Giữ cả bốn bảng. |

[Ma trận theo từng bảng và bằng chứng fixture](M19_SCHEMA_COMPARISON.md). SAFE_TO_REMOVE: 0. Danh sách đề xuất xóa rỗng; không có thay đổi cần rollback. Lượt rà chỉ cập nhật tài liệu. Bằng chứng chạy gần nhất là M19-05 trên init/Goose; không phát sinh test sau xóa. M19-06 N/A cho thao tác xóa, M19-07 tiếp tục kiểm hồi quy.

## M3-06 · 05/12/2026 · Đánh giá trước khi xóa

| Đối tượng | Quyết định | Bằng chứng |
|---|---|---|
| `db.go` · `NewDBPool` (đã xóa) | SAFE_TO_REMOVE trong phạm vi đồ án local | Đây là hàm tự do duy nhất trong file. Năm entry Windows và Linux (CGO_ENABLED=0) đều không phụ thuộc package này theo go list -deps. Đã tra cả mã Go, build tags, go:generate, linkname, script, Compose, Dockerfile và Makefile trong workspace. Không có caller, callback hay đăng ký job cho helper. |
| [shared_pool_test.go · TestSharedPostgresPool](../backend/services/identity/internal/database/shared_pool_test.go) | KEEP_REQUIRED | Test nằm cùng thư mục và gọi config.OpenPostgresPool. Khi ẩn riêng db.go bằng overlay, go list vẫn phát hiện external test và test chạy đạt với DB thật. Giữ thư mục internal/database. |
| [OpenPostgresPool](../backend/core/config/config.go), pgx/stdlib, middleware xác thực và kiểm quyền | KEEP_REQUIRED | Bốn entry DB dùng pool và có driver trong đồ thị dependency; Identity đăng ký driver ngay trong main. Gateway gọi middleware và không cần driver. Caller Flutter/Chat và kiểm owner/membership đã chạy qua entry thật tại M3-05. |

**Kiểm chứng trước khi xóa.** Build Identity Windows đạt ở baseline. Overlay chỉ ẩn db.go trong quá trình chạy Go. Build Linux của cmd/server/main.go với GOWORK=off và CGO_ENABLED=0 theo tham số Dockerfile đạt. Trên Windows, go test -count=1 -v ./... của Identity với overlay đạt, TestSharedPostgresPool chạy trên fixture local và fixture đã dừng. Các package còn lại của Identity báo chưa có file test. Chưa chạy lại toàn bộ E2E với overlay. Bằng chứng chỉ áp dụng cho các entry local đã kiểm; script hoặc overlay riêng ngoài workspace chưa được khảo sát.

**06/12/2026 · Thực hiện theo xác nhận của người dùng.** Đã xóa riêng `backend/services/identity/internal/database/db.go`. Identity dùng config.OpenPostgresPool và tự đăng ký pgx. Đã chạy go vet, go build, go test -count=1 trên sáu module và build Linux riêng cho Identity với GOWORK=off, CGO_ENABLED=0. Tất cả đạt, gồm test pool với PostgreSQL thật. Nếu có regression liên quan, khôi phục riêng db.go và kiểm tra lại ca lỗi.

**M3-06 đạt sau xóa.** Flutter test VM chạy m19_contract_test.dart qua Gateway, Identity và Chat build mới. Hai ca contract và repository đạt trước restart, một ca đăng nhập và mở lại đạt sau restart. SQL xác nhận tin đã sửa và dữ liệu fixture cũ khớp qua hai lần khởi động. Đã dừng các service và PostgreSQL thử. Phạm vi kiểm tra tập trung vào pool và caller Identity/Chat, chưa chạy lại APK hoặc ma trận HTTP Admin riêng.

## M2-06 · 10/12/2026 · Gateway local

M2-05 đã đạt qua Flutter, Gateway, Chat và PostgreSQL. Đối chiếu FE_BE_RESPONSIBILITY mục M2 cho thấy NV57 thuộc COMPLETE_BE và NV59 thuộc KEEP_BE. Mục REMOVE_DUPLICATE cho NV67 thuộc phạm vi media. Đã kiểm tra thêm artifact của Gateway được nêu trong kế hoạch Backend cũ.

| File hoặc symbol | Phân loại | Bằng chứng và điều kiện |
|---|---|---|
| [server.exe](../backend/services/gateway/server.exe) | SAFE_TO_REMOVE đối với các entry trong workspace | go version -m xác nhận đây là bản build Windows của instagram_clone/services/gateway/cmd/server, 14.403.584 byte. Dockerfile dòng 15, 23, 29 build source cho Linux rồi khởi chạy /app/gateway_bin. Compose dòng 213 dùng Dockerfile này. M2-05 build Gateway riêng để chạy E2E local. Makefile chỉ có các target Goose. Tra script và cấu hình khởi động trong workspace, không thấy entry phụ thuộc đường dẫn Windows này. Khi kiểm tra có 0 tiến trình server đang chạy từ file. [Kế hoạch cũ dòng 993](../BACKEND_MIGRATION_PLAN.md#L993) đánh dấu đã xóa, nhưng file hiện diện khi kiểm kê. Nếu còn dùng shortcut hoặc khởi động thủ công bằng đúng đường dẫn này thì giữ lại. |
| [main.go](../backend/services/gateway/cmd/server/main.go#L238) · registerPostRoutes, createReverseProxy và các callback Gin | KEEP_REQUIRED | POST share đổi đích sang Chat, các request bài viết còn lại tới Post. Đăng ký cả đường dẫn gốc và wildcard hỗ trợ client gọi các URL khác nhau. Các route chat, upload, media và admin còn phục vụ Flutter và Nginx của dashboard. M2-05 kiểm share qua entry thật. |
| [Chat router](../backend/services/chat/cmd/server/main.go#L83) · MarkAsRead, MarkMessageRead, AddReaction, RemoveReaction, SharePost | KEEP_REQUIRED | Callback đăng ký theo method và path. Hai API read có input khác nhau, Flutter gọi qua markConversationAsRead. E2E và contract M2 đã thực thi các nhánh này. |
| [RateLimitMiddleware](../backend/core/middleware/ratelimit.go#L24), xác thực, kiểm role và membership | KEEP_REQUIRED | Hai middleware tại Gateway dòng 43 và 148 có key, ngưỡng và phạm vi khác nhau. M2-02 đo được hai cửa sổ riêng. Chế độ local dùng nhánh bộ nhớ khi Redis tắt. M3 xử lý quyền theo tài nguyên. |
| WebSocketRouter, RedirectChatSocket và /ws/chat | KEEP_REQUIRED | Gateway đăng ký proxy và callback chuyển hướng. Chat đăng ký handler và redirect. Flutter xây URL WebSocket trong go_api_client.dart dòng 129. Đây là đường gọi realtime ngoài HTTP CRUD. |
| GoApiClient, GoDatabaseClient, PostsRepository, ChatsRepository và callback màn hình | KEEP_REQUIRED | bootstrap.dart dòng 47 và main_production.dart dòng 29 nối client thật với adapter. M2-04 kiểm cấu hình và mapping khi đọc qua repository mới. M2-05 kiểm thao tác trên SharePost và ChatPage. Test helper và fixture được các bộ test M1/M2/M19 sử dụng. |

**Đề xuất duyệt** chỉ gồm server.exe nêu trên. SHA-256 tại thời điểm kiểm tra là 2A782BEBEDE170DC2248992AA3B9CCBF52187DDB77C997A2EF2A105D68BEC542. Đã chạy go test -count=1 ./services/gateway/... ./core/middleware từ backend, cả hai package đạt. Chờ người dùng xác nhận trước khi xóa. Sau xác nhận, kiểm tra lại hash, giữ bản sao có thể phục hồi, build Gateway từ source và chạy lại E2E liên quan trước khi đóng task. APK do người dùng build nằm ngoài danh sách.

### 10/12/2026 · M2-06 đạt sau cleanup

Đã xóa riêng backend/services/gateway/server.exe theo xác nhận. Bản sao phục hồi ở %TEMP%/m206-backup-d72a5e1037d94ea59990f2f4f51a328f/server.exe, SHA-256 khớp bản gốc. Sau khi xóa, go build bốn entry Identity, Post, Chat, Gateway vào thư mục tạm thành công. Go vet và go test -count=1 đạt cho ./services/gateway/... và ./core/middleware. Flutter test --no-pub --concurrency=1 trên m1_gateway_contract_test.dart và m2_gateway_contract_test.dart qua Gateway mới với PostgreSQL local đạt 7/7. Đã kiểm chia sẻ, đánh dấu đọc, thêm/gỡ reaction, mapping lỗi và giới hạn 429. Đã dừng fixture và xác nhận file đã xóa vẫn vắng mặt trong workspace. M2-07 còn mở để kiểm hồi quy với dữ liệu có trước migration.

## 14/12/2026 · M4-06 · Phiên và tài khoản · đã duyệt và thực hiện M4-C01

M4-01 đến M4-05 có bằng chứng local cho NV05 và NV09. Phạm vi gồm Flutter Mobile VM, Web và Dashboard Chrome, Gateway và Identity. Không có APK trong đợt này. FE_BE_RESPONSIBILITY giữ NV05 ở BE, NV09 cần hoàn thiện BE và giữ quản lý phiên ở hai phía. Không có chỉ định REMOVE_DEAD_CODE hoặc REMOVE_DUPLICATE cho M4 trước lượt rà này. NV67 thuộc M20.

### M4-C01 · Đề xuất trước khi duyệt · SAFE_TO_REMOVE trong hai luồng đã kiểm tra

Chỉ bỏ lần gọi lưu qua callback khi GoApiClient xử lý **login và register**. Giữ nguyên cập nhật token trong bộ nhớ, currentUserId, hai lệnh lưu có await trong adapter và callback khi refresh. Không xóa file, class, package, API hay toàn bộ callback. Chưa thực hiện.

- frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart dòng 280, 292, 835, 921–938. register, login và _refreshTokens đều gọi _saveTokensFromResponse. Khi có access token, hàm gọi onTokensUpdated kiểu void (dòng 44).
- frontend/mobile_app/packages/authentication_client/go_authentication_client/lib/src/go_authentication_client.dart dòng 16–21, 88–98, 128–141. Callback lưu JSON qua TokenStorage và bắt lỗi. logInWithPassword và signUpWithPassword sau đó tự chờ lưu cùng JSON trước khi phát user. Xóa lệnh có await sẽ mất bảo đảm thứ tự và báo lỗi ghi. Xóa callback toàn cục sẽ làm mất lần lưu duy nhất khi refresh.
- Trong workspace chỉ GoAuthenticationClient gán callback. Các test integration M1, M2, M4, M19 còn gọi GoApiClient trực tiếp. Giữ API và kiểm tra caller trực tiếp vẫn nhận token trong bộ nhớ. Nếu có consumer ngoài repo cần callback lúc login/register, dừng thay đổi và rà lại trước khi triển khai.
- Kiểm chứng 14/12 bằng flutter test --no-pub --reporter expanded với test tạm %TEMP%/m406_9d9f76e491584235af9ae99832b94f84_test.dart, test/gateway_refresh_timeout_test.dart và test/logout_retry_test.dart từ frontend/mobile_app. 9/9 đạt, gồm ba ca mô tả hiện trạng và sáu ca hồi quy. Tạo client mới mỗi ca, MockClient trả user và cặp token giả, SharedPreferencesTokenStorage đọc null và đếm các lần gọi save. Login 2 lần, register 2 lần, mỗi ca chỉ một giá trị khác biệt. Refresh với setTokens(connect: false) ghi 1 lần. Đây là số lời gọi adapter, chưa đo số lần ghi vật lý hay chứng minh mất phiên.
- Sau duyệt, giới hạn thông báo lưu ở nhánh refresh trong GoApiClient, chuyển ba ca thành test hồi quy kỳ vọng 1/1/1. Thử thêm ghi chậm và lỗi ghi trước khi phát user, khôi phục sau refresh, logout 500 rồi thử lại, kiểm Web và Mobile qua Gateway cùng DB riêng. Chạy analyze, test, build phù hợp và đối chiếu M4-05. Nếu hồi quy, phục hồi điểm gọi callback chung và dừng cleanup. Không thay schema hay contract HTTP.

### Các mục giữ lại hoặc cần thêm bằng chứng

| Vị trí và thành phần | Phân loại | Bằng chứng và lý do |
|---|---|---|
| frontend/mobile_app/lib/bootstrap.dart:47, main_development.dart, main_staging.dart, main_production.dart:18–24 và frontend/web_app/lib/main.dart:34–44 | KEEP_REQUIRED | Các entry độc lập tạo adapter và gắn SharedPreferences cho user_access_token. pubspec.yaml Mobile:67–70 và Web:62–65 trỏ cùng package. Không gỡ DI, import hoặc khóa lưu phiên. |
| frontend/mobile_app/packages/user_repository/lib/src/user_repository.dart:34–76, lib/auth của Mobile, frontend/web_app/lib/src/auth/view/login_page.dart:37 và signup_page.dart:42 | KEEP_REQUIRED | Form và Cubit gọi repository qua AuthenticationClient. Hai AppBloc Mobile:25,61 và Web:69,97 lắng nghe user và xử lý logout. Không thay BLoC, route, DTO, validation hay nút thử lại. |
| GoAuthenticationClient._restoreSession:30–65, GoApiClient.setTokens, connectWebSocket, clearTokens, refreshTokens, _request | KEEP_REQUIRED | Đọc phiên cũ và JSON, lấy hồ sơ trước handshake Chat, xoay token khi 401 và gửi lại logout. Test integration/m4_session_test.dart dùng refreshTokens trực tiếp. Không bỏ tương thích phiên cũ khi chưa nghiệm thu M4-07. |
| frontend/mobile_app/packages/authentication_client/token_storage/lib/src/token_storage.dart:18–51, test/gateway_refresh_timeout_test.dart:30 | KEEP_REQUIRED | InMemoryTokenStorage dùng trong test. SharedPreferencesTokenStorage là implementation thật và được dùng trong test phiên. |
| frontend/admin_dashboard/src/pages/Login.tsx:47–51, services/apiClient.ts:138–158,196–210,246–249 và components/Layout.tsx:205–223 | KEEP_REQUIRED | Dashboard có storage riêng. Lần đầu và retry sau 401 dùng token khác nhau. 500 phải giữ phiên để bấm lại. Chrome M4-05 đã kiểm lỗi và khôi phục. |
| backend/services/gateway/cmd/server/main.go:148 và backend/services/identity/cmd/server/main.go:44–59, internal/handler/auth_handler.go:55–157 | KEEP_REQUIRED | Gateway giới hạn tần suất và proxy. Identity đăng ký 4 POST, kiểm JWT logout, gọi service và ghi blacklist Redis được core/middleware/ratelimit.go:106 đọc. docker-compose.yml:83,210,220 và test_e2e.py:78,225,242 còn dùng các entry này. |
| backend/services/identity/internal/service/auth_service.go:81–178 và internal/repository/identity_repo.go:46,175–197, backend/services/admin/internal/repository/admin_repo.go:273,515 | KEEP_REQUIRED | Tạo tài khoản, cấp mới, xoay trong transaction và thu hồi theo phiên có tác dụng khác nhau. Admin thu hồi theo user. Giữ bảng, migration, cấu hình TTL, Redis, session_test.go và shared_pool_test.go. |
| legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart:42–191, tham số phone của AuthenticationClient | BLOCKED_BY_DEPENDENCY | NV06–08 tạm hoãn theo quyết định phạm vi. Adapter gốc dùng làm đối chiếu, phone còn trong interface. Chỉ xét lại khi chốt provider và recovery. |
| frontend/mobile_app/packages/authentication_client/authentication_client/lib/src/authentication_client.dart:30 LogInWithPasswordCanceled | KEEP_REQUIRED | Kiểu exception công khai được UserRepository.logInWithPassword bắt ở user_repository.dart:58. Giữ cùng interface. |
| Consumer ngoài workspace của GoApiClient.onTokensUpdated | NEED_REVIEW | Chưa có bằng chứng về ứng dụng ngoài đồ án. Không xóa callback công khai hoặc mở rộng M4-C01 ra ngoài hai luồng local. |

Không thấy đường ghi phiên bổ sung trong mã sinh đã rà hoặc job ở entry Identity. Điều này không đủ để loại consumer ngoài repo. _otherPartyId nằm ở Chat, ngoài M4. Chưa xóa gì, chưa chạy kiểm thử sau cleanup. M4-07 và M4-08 chưa bắt đầu.

### M4-C01 · Kết quả sau xác nhận ngày 14/12/2026

Đã chuyển lời gọi onTokensUpdated khỏi _saveTokensFromResponse vào _refreshTokens sau khi nhận access token hợp lệ ở frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart. Adapter vẫn chờ lưu trước khi phát người dùng đăng nhập. Không xóa file, dependency, callback công khai hoặc chức năng tạm hoãn. Consumer trực tiếp của GoApiClient.login/register vẫn nhận token trong bộ nhớ nhưng không còn nhận callback ở hai thao tác này.

- Thêm frontend/mobile_app/test/session_token_storage_test.dart. Năm ca kiểm login và register khi lưu chậm hoặc ném lỗi, không phát user quá sớm, giữ ID và cặp token khi thành công, refresh ghi cặp mới. Số lần gọi lưu từ 2/2/1 xuống 1/1/1.
- Chạy cùng gateway_refresh_timeout_test.dart, logout_retry_test.dart và integration/m4_session_test.dart với M4_GATEWAY_URL=http://127.0.0.1:35851/api/v1. 12/12 đạt trên Flutter VM, gồm PostgreSQL riêng, Miniredis và Gateway thật cho ca tích hợp. Hồ sơ 401, refresh 200, hồ sơ 200, WebSocket 101, logout 200, hai lần dùng lại refresh đều 401.
- Web debug build lại từ lib/main.dart. Chrome khác cổng đếm đúng một lần localStorage.setItem cho user_access_token lúc login. Reload giữ phiên, logout 500 giữ token, thử lại 200 xóa token, reload về /auth. Đã dừng fixture. Không chạy lại Dashboard, không build APK.
- Mobile flutter test --no-pub --concurrency=1 mặc định đạt 21, bỏ qua 11 ca theo cấu hình. Không cộng với bộ M4 vì có ca trùng. Go test -count=1, vet và build trên sáu module go.work đạt trong cấu hình mặc định.
- flutter analyze --no-pub cho hai file trả 1. Kiểm riêng test mới bằng dart analyze đạt. So sánh bản trước tái dựng từ thay đổi nhỏ này và bản sau trong thư mục tạm cùng cấu hình api_repository cho thấy cùng sáu lỗi, chỉ giảm một cảnh báo độ dài dòng. Xem M4-ANA01. Không khẳng định analyzer toàn dự án đạt.

### 14/12/2026 · M4-C01 sau sửa M4-F02 và M4-F03

Giữ tiêu chí ghi đúng một lần cho login, register và refresh. Mô tả trước đây về callback chỉ dùng cho refresh là lịch sử. GoApiClient._acceptSession nay chờ onTokensUpdated của adapter lưu trước khi nhận phiên, thay cho hai lệnh saveToken trong logInWithPassword và signUpWithPassword. Refresh chờ cùng callback. GoAuthenticationClient._writeStorage xếp hàng ghi/xóa. Client không gắn adapter vẫn nhận token trong bộ nhớ. Không xóa API hay package. Xem reviews/M4_REVIEW.md checkpoint 4.
