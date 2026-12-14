# Tiến độ phân định trách nhiệm FE/BE

Ngày 29/11/2026. Mỗi dòng được lưu sau phần phân tích tương ứng trong FE_BE_RESPONSIBILITY.md. Khi tiếp tục, dùng dòng cuối đã ghi và mục “Tiếp theo”. Trạng thái chỉ phản ánh phân tích tĩnh. Các ca nghiệm thu, thay đổi API và thay đổi source chưa thực hiện.

| Module | Phần phân tích | Trạng thái | Nghiệp vụ liên quan | Lũy kế | Tiếp theo |
|---|---|---|---|---:|---|
| M1 | [Hạ tầng, cấu hình và kiểm thử tích hợp](FE_BE_RESPONSIBILITY.md#m1) | Đã đối chiếu | NV57, NV58 | 1/26 | M2 |
| M2 | [Gateway, định tuyến và giới hạn tần suất](FE_BE_RESPONSIBILITY.md#m2) | Đã đối chiếu | NV57, NV59 | 2/26 | M3 |
| M3 | [Thư viện Go dùng chung](FE_BE_RESPONSIBILITY.md#m3) | Đã đối chiếu | NV59, NV60 | 3/26 | M4 |
| M4 | [Phiên, tài khoản và xác thực](FE_BE_RESPONSIBILITY.md#m4) | Đã đối chiếu | NV05, NV06, NV07, NV08, NV09 | 4/26 | M5 |
| M5 | [Hồ sơ, tìm người và quan hệ theo dõi](FE_BE_RESPONSIBILITY.md#m5) | Đã đối chiếu | NV10, NV11, NV12, NV13, NV14, NV15 | 5/26 | M6 |
| M6 | [Tệp tải lên, phân phối và dọn media](FE_BE_RESPONSIBILITY.md#m6) | Đã đối chiếu | NV16 | 6/26 | M7 |
| M7 | [Bài viết, feed, reels và khám phá](FE_BE_RESPONSIBILITY.md#m7) | Đã đối chiếu | NV17, NV18, NV19, NV68 | 7/26 | M8 |
| M8 | [Bình luận và trả lời](FE_BE_RESPONSIBILITY.md#m8) | Đã đối chiếu | NV23, NV24 | 8/26 | M9 |
| M9 | [Lượt thích và bài đã lưu](FE_BE_RESPONSIBILITY.md#m9) | Đã đối chiếu | NV20, NV21, NV22 | 9/26 | M10 |
| M10 | [Stories, người xem và tương tác](FE_BE_RESPONSIBILITY.md#m10) | Đã đối chiếu | NV25, NV26, NV27, NV28, NV61 | 10/26 | M11 |
| M11 | [Hội thoại, nhóm và thành viên](FE_BE_RESPONSIBILITY.md#m11) | Đã đối chiếu | NV29, NV30, NV31, NV32, NV57 | 11/26 | M12 |
| M12 | [Tin nhắn, tệp, chia sẻ và reaction](FE_BE_RESPONSIBILITY.md#m12) | Đã đối chiếu | NV33, NV34, NV35, NV36 | 12/26 | M13 |
| M13 | [WebSocket, typing và trạng thái đọc](FE_BE_RESPONSIBILITY.md#m13) | Đã đối chiếu | NV37, NV38, NV39 | 13/26 | M14 |
| M14 | [Thông báo trong ứng dụng và push](FE_BE_RESPONSIBILITY.md#m14) | Đã đối chiếu | NV42, NV43 | 14/26 | M15 |
| M15 | [Báo cáo và thao tác quản trị](FE_BE_RESPONSIBILITY.md#m15) | Đã đối chiếu | NV44, NV45, NV46, NV47, NV48 | 15/26 | M16 |
| M16 | [Thống kê quản trị, audit và đánh giá AI](FE_BE_RESPONSIBILITY.md#m16) | Đã đối chiếu | NV49, NV50, NV56 | 16/26 | M17 |
| M17 | [Kiểm duyệt văn bản, ảnh và video](FE_BE_RESPONSIBILITY.md#m17) | Đã đối chiếu | NV45, NV49, NV51, NV52, NV53, NV54, NV55 | 17/26 | M18 |
| M18 | [Huấn luyện mô hình văn bản](FE_BE_RESPONSIBILITY.md#m18) | Đã đối chiếu | NV56 | 18/26 | M19 |
| M19 | [PostgreSQL, migration và chính sách cũ](FE_BE_RESPONSIBILITY.md#m19) | Đã đối chiếu | NV58, NV59, NV62 | 19/26 | M20 |
| M20 | [Flutter Mobile, điều hướng và gói giao diện](FE_BE_RESPONSIBILITY.md#m20) | Đã đối chiếu | NV36, NV63, NV64, NV66, NV67, NV68, NV70 | 20/26 | M21 |
| M21 | [Flutter Web và các màn hình](FE_BE_RESPONSIBILITY.md#m21) | Đã đối chiếu | NV63, NV65, NV66, NV67, NV68, NV70 | 21/26 | M22 |
| M22 | [Admin Dashboard và phiên quản trị](FE_BE_RESPONSIBILITY.md#m22) | Đã đối chiếu | NV47, NV48, NV50, NV66 | 22/26 | M23 |
| M23 | [PowerSync, Remote Config, lưu trữ cũ](FE_BE_RESPONSIBILITY.md#m23) | Đã đối chiếu | NV01, NV02, NV03, NV04 | 23/26 | M24 |
| M24 | [Các đối tượng SQL ngoài luồng đã nối](FE_BE_RESPONSIBILITY.md#m24) | Đã đối chiếu | NV28, NV54, NV61, NV62 | 24/26 | M25 |
| M25 | [Báo hiệu cuộc gọi và chế độ tự biến mất](FE_BE_RESPONSIBILITY.md#m25) | Đã đối chiếu | NV40, NV41 | 25/26 | M26 |
| M26 | [Chọn, biên tập media và trạng thái trên thiết bị](FE_BE_RESPONSIBILITY.md#m26) | Đã đối chiếu | NV67, NV68, NV69 | 26/26 | Đã hết module |

## Checkpoint lập kế hoạch toàn dự án · 29/11/2026

Đã hoàn thành bước phân loại trách nhiệm đến M26 theo bảng trên. Bảng dưới theo dõi riêng việc lập kế hoạch. Trạng thái triển khai ban đầu của toàn bộ task là **chưa thực hiện**, đang triển khai **0**. Khi tiếp tục lập kế hoạch, lấy module sau dòng cuối, kiểm tra ba phần tài liệu trước khi nối checkpoint. Khi triển khai, ghi task đang làm, kết quả test, bản contract, quyết định phê duyệt và người review vào nhật ký mới.

| Thứ tự | Module | Phần đã lưu | Lũy kế lập kế hoạch | Module kế |
|---:|---|---|---:|---|
| 1 | M1 | [Kế hoạch](MIGRATION_PLAN.md#m1) · [API](API_CONTRACT.md#m1) · [Task](MIGRATION_TASKS.md#m1) | 1/26 | M19 |
| 2 | M19 | [Kế hoạch](MIGRATION_PLAN.md#m19) · [API](API_CONTRACT.md#m19) · [Task](MIGRATION_TASKS.md#m19) | 2/26 | M3 |
| 3 | M3 | [Kế hoạch](MIGRATION_PLAN.md#m3) · [API](API_CONTRACT.md#m3) · [Task](MIGRATION_TASKS.md#m3) | 3/26 | M2 |
| 4 | M2 | [Kế hoạch](MIGRATION_PLAN.md#m2) · [API](API_CONTRACT.md#m2) · [Task](MIGRATION_TASKS.md#m2) | 4/26 | M4 |
| 5 | M4 | [Kế hoạch](MIGRATION_PLAN.md#m4) · [API](API_CONTRACT.md#m4) · [Task](MIGRATION_TASKS.md#m4) | 5/26 | M5 |
| 6 | M5 | [Kế hoạch](MIGRATION_PLAN.md#m5) · [API](API_CONTRACT.md#m5) · [Task](MIGRATION_TASKS.md#m5) | 6/26 | M6 |
| 7 | M6 | [Kế hoạch](MIGRATION_PLAN.md#m6) · [API](API_CONTRACT.md#m6) · [Task](MIGRATION_TASKS.md#m6) | 7/26 | M18 |
| 8 | M18 | [Kế hoạch](MIGRATION_PLAN.md#m18) · [API](API_CONTRACT.md#m18) · [Task](MIGRATION_TASKS.md#m18) | 8/26 | M17 |
| 9 | M17 | [Kế hoạch](MIGRATION_PLAN.md#m17) · [API](API_CONTRACT.md#m17) · [Task](MIGRATION_TASKS.md#m17) | 9/26 | M7 |
| 10 | M7 | [Kế hoạch](MIGRATION_PLAN.md#m7) · [API](API_CONTRACT.md#m7) · [Task](MIGRATION_TASKS.md#m7) | 10/26 | M8 |
| 11 | M8 | [Kế hoạch](MIGRATION_PLAN.md#m8) · [API](API_CONTRACT.md#m8) · [Task](MIGRATION_TASKS.md#m8) | 11/26 | M9 |
| 12 | M9 | [Kế hoạch](MIGRATION_PLAN.md#m9) · [API](API_CONTRACT.md#m9) · [Task](MIGRATION_TASKS.md#m9) | 12/26 | M10 |
| 13 | M10 | [Kế hoạch](MIGRATION_PLAN.md#m10) · [API](API_CONTRACT.md#m10) · [Task](MIGRATION_TASKS.md#m10) | 13/26 | M11 |
| 14 | M11 | [Kế hoạch](MIGRATION_PLAN.md#m11) · [API](API_CONTRACT.md#m11) · [Task](MIGRATION_TASKS.md#m11) | 14/26 | M12 |
| 15 | M12 | [Kế hoạch](MIGRATION_PLAN.md#m12) · [API](API_CONTRACT.md#m12) · [Task](MIGRATION_TASKS.md#m12) | 15/26 | M13 |
| 16 | M13 | [Kế hoạch](MIGRATION_PLAN.md#m13) · [API](API_CONTRACT.md#m13) · [Task](MIGRATION_TASKS.md#m13) | 16/26 | M14 |
| 17 | M14 | [Kế hoạch](MIGRATION_PLAN.md#m14) · [API](API_CONTRACT.md#m14) · [Task](MIGRATION_TASKS.md#m14) | 17/26 | M15 |
| 18 | M15 | [Kế hoạch](MIGRATION_PLAN.md#m15) · [API](API_CONTRACT.md#m15) · [Task](MIGRATION_TASKS.md#m15) | 18/26 | M16 |
| 19 | M16 | [Kế hoạch](MIGRATION_PLAN.md#m16) · [API](API_CONTRACT.md#m16) · [Task](MIGRATION_TASKS.md#m16) | 19/26 | M23 |
| 20 | M23 | [Kế hoạch](MIGRATION_PLAN.md#m23) · [API](API_CONTRACT.md#m23) · [Task](MIGRATION_TASKS.md#m23) | 20/26 | M24 |
| 21 | M24 | [Kế hoạch](MIGRATION_PLAN.md#m24) · [API](API_CONTRACT.md#m24) · [Task](MIGRATION_TASKS.md#m24) | 21/26 | M25 |
| 22 | M25 | [Kế hoạch](MIGRATION_PLAN.md#m25) · [API](API_CONTRACT.md#m25) · [Task](MIGRATION_TASKS.md#m25) | 22/26 | M26 |
| 23 | M26 | [Kế hoạch](MIGRATION_PLAN.md#m26) · [API](API_CONTRACT.md#m26) · [Task](MIGRATION_TASKS.md#m26) | 23/26 | M20 |
| 24 | M20 | [Kế hoạch](MIGRATION_PLAN.md#m20) · [API](API_CONTRACT.md#m20) · [Task](MIGRATION_TASKS.md#m20) | 24/26 | M21 |
| 25 | M21 | [Kế hoạch](MIGRATION_PLAN.md#m21) · [API](API_CONTRACT.md#m21) · [Task](MIGRATION_TASKS.md#m21) | 25/26 | M22 |
| 26 | M22 | [Kế hoạch](MIGRATION_PLAN.md#m22) · [API](API_CONTRACT.md#m22) · [Task](MIGRATION_TASKS.md#m22) | 26/26 | Đã hết module |

### Bàn giao ngày 30/11/2026

- **Đã hoàn thành lập kế hoạch.** Đối chiếu đủ 26 module theo cùng thứ tự ở ba tài liệu. Kiểm được 208 task, đủ tám bước cho mỗi module. Cả 70 mã từ NV01 đến NV70 đều có đúng một module chủ trì. Đã kiểm các đích liên kết đến file, dòng và mục module/NV.
- **Đang thực hiện.** 0 task triển khai. Chưa có kết quả chạy backend, contract, E2E, regression hoặc independent review trong đợt lập kế hoạch.
- **Chưa thực hiện.** 208 task đang chờ. Điểm bắt đầu khi được giao triển khai là M1-01, tái xác nhận điều kiện khởi động Gateway/Chat trên môi trường thử và thu baseline. Các nhánh thay đổi API, DDL, kiến trúc hoặc hành vi tiếp tục chờ phê duyệt theo từng NV.
- **Cách tiếp tục.** Ghi task ID, trạng thái, bằng chứng và người duyệt sau mỗi bước. Chỉ tăng số task triển khai hoàn thành khi đạt acceptance criteria hoặc có quyết định N/A ghi rõ lý do và phạm vi. Khi bị ngắt, mở lại task đang làm cuối cùng cùng fixture và kết quả đã lưu.

### M1-01 · Triển khai Backend

- **Hoàn thành.** Gateway và Chat đã dựng router và lắng nghe. Gateway health trả HTTP 200. Chat trả 401 cho read thiếu JWT và kết nối được với PostgreSQL 16 thử nạp `database_schema_complete.sql`.
- **File đã sửa.** `backend/services/gateway/cmd/server/main.go`, `backend/services/chat/cmd/server/main.go` và `backend/services/chat/internal/handler/chat_handler.go`. Go cập nhật `backend/go.work.sum` khi tải các dependency đã khai báo.

### M1-02 · Kiểm thử Backend

- **Hoàn thành.** Gateway và Chat đạt `go test ./...`, `go vet ./...` và `go build ./...`. Hai file `cmd/server/main_test.go` kiểm proxy HTTP, JWT và validation. `backend/services/chat/cmd/server/message_routes_integration_test.go` kiểm HTTP và dữ liệu lưu thực tế cho read, thêm/xóa reaction và share với PostgreSQL thử.
- **Môi trường chạy lại.** Đặt `CHAT_TEST_POSTGRES_DSN` trỏ tới PostgreSQL thử nạp schema hiện tại. Khi thiếu biến này, bài thử PostgreSQL sẽ skip. Chi tiết kết quả ở [MIGRATION_TASKS.md](MIGRATION_TASKS.md#m1).

### M1-03 · Hoàn thành xác nhận từ Flutter

- Chạy `GoApiClient` hiện tại bằng Flutter test VM qua Gateway, Identity, Chat và PostgreSQL 16 thử. Đăng ký nhận token, share nhận ID hội thoại và tin nhắn, ghi đã đọc qua hai route, thêm/xóa reaction và tải lại tin nhắn đều đạt. Caller nhận đúng mã 20001, 30003 và 30006 cho dữ liệu sai, thiếu phiên và thiếu quyền.
- Thêm [bài thử hợp đồng](../frontend/mobile_app/test/integration/m1_gateway_contract_test.dart). M1-03 hoàn thành theo bằng chứng runtime. M1-04 đủ điều kiện xác minh wiring và UI hiện có. Tiến độ đến checkpoint này là 3/208 task hoàn thành.

### M1-04 · Kết nối Frontend Flutter đang xác minh

- Sửa [GoDatabaseClient.messagesOf](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L927) để subscriber mới nhận trang tin nhắn ngay sau lần tải HTTP đầu. Ca hồi quy trước sửa timeout. Sau sửa, bài thử tích hợp đạt với Gateway, Identity, Chat và PostgreSQL thật. Bài thử kiểm thêm/xóa reaction qua adapter và ánh xạ emoji vào model ở lần tải đầu.
- `flutter analyze` riêng file bài thử đạt. Analyze toàn Mobile với `--no-pub` còn lỗi package và widget test đã có. `flutter test` toàn Mobile chạy đạt ca hợp đồng nhưng lỗi compile widget test cũ do `notificationsRepository`. Không có thiết bị Android đang kết nối tại thời điểm kiểm tra.
- Build APK debug flavor development đạt từ `lib/main_development.dart` khi dùng cache Gradle hiện có. [APK](../frontend/mobile_app/build/app/outputs/flutter-apk/app-development-debug.apk)
- Giữ M1-04 mở cho phần kiểm thử màn hình, gồm loading, lỗi, empty, timeout, hết phiên và thiếu quyền. M1-05 chờ M1-04. M20/M21 chưa đủ dependency. [Kết quả chi tiết và ứng viên cleanup](MIGRATION_TASKS.md)
- **Lũy kế.** 3/208 task hoàn thành, 1 đang thực hiện, 204 chờ. Schema, hợp đồng công khai và UI giữ theo bản hiện tại.

### Checkpoint rà cleanup · 30/11/2026

- Đã rà điều kiện và ứng viên. M1-06 đang chờ M1-04 và M1-05. Không có mục SAFE_TO_REMOVE. Chưa xóa file, symbol hoặc dependency và chưa chạy test sau xóa.
- Điểm tiếp tục là bằng chứng widget/UI và E2E ở M1-04/M1-05. Sau đó rà lại ứng viên và trình danh sách xác nhận trước khi xóa. Lũy kế triển khai vẫn là 3/208. [Báo cáo cleanup](CLEANUP_REPORT.md)

### M1-04 · Widget và kết nối Backend đã kiểm thử

- Cập nhật fixture App theo DI hiện tại. Mở rộng ca M1 để đưa hai model trước và sau xóa reaction từ Gateway/Chat/PostgreSQL thật vào widget production. Suite Mobile `flutter test --no-pub` với fixture đạt 2/2, gồm App dựng Scaffold và reaction xuất hiện rồi biến mất. [Widget App](../frontend/mobile_app/test/app/view/app_test.dart) · [Kiểm thử M1](../frontend/mobile_app/test/integration/m1_gateway_contract_test.dart)
- Còn chờ luồng qua màn hình Chat thật và các trạng thái UI loading, empty, timeout, hết phiên và thiếu quyền. M1-04 vẫn mở. M1-05 và M1-06 tiếp tục chờ dependency. Chưa có mục SAFE_TO_REMOVE và chưa xóa code production.

### Tiếp tục M1-04/M1-05 · 01/12/2026

- Thêm ca mở `ChatPage` thật, nhấn giữ tin nhắn, thêm/xóa reaction qua menu và mở lại hội thoại. Gateway, Identity, Chat và PostgreSQL là tiến trình thật với fixture riêng. Stories, storage và recorder chỉ được giả lập trong bài kiểm thử. [Ca kiểm thử](../frontend/mobile_app/test/integration/m1_gateway_contract_test.dart)
- Sửa menu emoji bị tràn ngang bằng Wrap. Giữ nguyên sáu lựa chọn và hành vi chọn. Ca khung rộng 320 px đã đạt. Suite Mobile đạt 4/4 với fixture thật, gồm mở ChatPage, nhấn giữ tin nhắn, POST/DELETE reaction HTTP 200 và kiểm hiển thị sau khi mở lại. Đã xử lý timer HTTP trong teardown của widget test. [Menu reaction](../frontend/mobile_app/lib/chats/chat/widgets/message_settings.dart#L77)
- M1-04/M1-05 còn mở cho các trạng thái lỗi ở giao diện, share qua màn hình và bằng chứng end-to-end còn lại. M1-06 tiếp tục chờ. Chưa trình danh sách xóa và chưa xóa code.

### M1-04/M1-05 · Đã đọc và chia sẻ qua Flutter

- Suite Mobile đạt 5/5 với Gateway, Identity, Chat và PostgreSQL thử. Ca Chat dùng hai tài khoản thật trong fixture. Khi tin đến xuất hiện trên màn hình, UI gọi API read và PostgreSQL lưu đúng mốc theo người nhận. Luồng thêm/xóa reaction qua menu tiếp tục đạt.
- Sửa nút chia sẻ để chờ kết quả của PostBloc trước khi đóng sheet. Khi Go từ chối bài không tồn tại, nút giữ sheet mở và BLoC báo thất bại. Ca thành công đóng sheet rồi đọc lại đúng bài được chia sẻ từ lịch sử. Đã chặn bấm lặp khi đang gửi và ghi nhận người nhận đã thành công trong cùng sheet. [Ca tích hợp](../frontend/mobile_app/test/integration/m1_gateway_contract_test.dart)
- Các task vẫn mở. Cần kiểm dấu đã đọc ở phía người gửi, điều kiện tải/lỗi khi mở hội thoại, UI timeout/hết phiên/thiếu quyền và luồng chọn người nhận từ toàn bộ share sheet. Mốc đã đọc còn thiếu từ DTO participant theo NV38. Lời nhắn phụ và kết quả nhiều người nhận thuộc NV36. M1-06 tiếp tục chờ M1-05. Chưa có ứng viên đủ điều kiện xóa.

### Checkpoint M1-04 đến M1-06 · 01/12/2026

- **M1-04 và M1-05 đạt phạm vi M1.** Đã chạy SharePost đầy đủ để tải danh sách theo dõi, chọn người nhận và chia sẻ. Kết hợp ca mở ChatPage, read và reaction qua Backend thật. Suite Flutter đạt 5/5. [Test](../frontend/mobile_app/test/integration/m1_gateway_contract_test.dart)
- **M1-06 N/A.** Sau E2E, không có mã đủ điều kiện đề nghị xóa trong M1. Route Gateway/Chat và adapter dùng chung vẫn có caller. Không xóa mã. [Báo cáo](CLEANUP_REPORT.md)
- **Giữ các hạng mục đúng module chủ trì.** NV36 xử lý nhiều người nhận và lời nhắn phụ. NV38 xử lý dấu đã đọc ở phía người gửi từ DTO/event. NV70 xử lý trạng thái tải và lỗi của adapter/giao diện. M1 nghiệm thu định tuyến và DB thử theo NV57/NV58. M13 phụ thuộc vào M1 theo lịch triển khai, nên kéo NV38 vào gate M1 sẽ tạo phụ thuộc vòng. [Task](MIGRATION_TASKS.md)
- **Tiếp theo.** M1-07 kiểm hồi quy. M1-08 chờ review độc lập theo kế hoạch. Tiến độ 5 task hoàn thành kiểm thử/triển khai, 1 task N/A. Mục N/A không có thay đổi xóa.

### M1-07 · Kiểm thử hồi quy hiện tại đạt

- Suite Flutter đạt 5/5. Analyzer trên hai file test sạch. Gateway và Chat đạt `go test ./... -count=1`, `go vet ./...` và `go build ./...`. Chat integration chạy với PostgreSQL fixture thật. Đối soát DB xác nhận mốc đã đọc và tin chia sẻ đã lưu.
- Build Android debug flavor development đạt sau thay đổi chia sẻ và bộ test đã cập nhật. [APK mới](../frontend/mobile_app/build/app/outputs/flutter-apk/app-development-debug.apk)
- **Đang thực hiện.** M1-07 còn tiêu chí đối chiếu bản client và dữ liệu trước migration. Workspace chưa có bộ đầu vào đó để chạy. M1-08 chưa được reviewer độc lập xác nhận. M1-06 vẫn N/A và không có code bị xóa.

### 02/12/2026 · M1-08 · Review sớm: FAIL

Checkpoint mới thay thế kết luận trạng thái trước đây cho M1-01–05. M1-01/02 mở lại cho mốc đọc sai hội thoại. M1-03 đã xác minh caller hiện tại nhưng còn thiếu baseline và ca lỗi. M1-04/05 cần sửa cache share, xử lý snapshot/realtime rồi kiểm E2E lại. M1-06 vẫn N/A. M1-07 tiếp tục chờ client/dữ liệu cũ. M1-08 chưa đạt. Chưa mở module phụ thuộc.

Đã lưu ba nhóm bằng chứng trong [báo cáo review M1](reviews/M1_REVIEW.md). Go test/vet/build đạt ở Gateway và Chat, test PostgreSQL skip; Flutter 2 đạt, 3 skip do thiếu fixture. Chưa chạy lại E2E với Go/PostgreSQL. Chỉ sửa báo cáo, sổ task và tiến độ. Bước tiếp theo là M1-F01; sau đó xử lý F02/F03, thu baseline F04, chạy regression và tái duyệt.

### 02/12/2026 · M1-F01 đạt kiểm thử Backend

Chat ghi mốc bằng một UPDATE … FROM … RETURNING, kiểm quan hệ participant–message–conversation trong cùng câu lệnh. Alias theo message suy ra hội thoại; alias theo conversation ràng buộc đúng UUID đã gửi. Service chỉ phát receipt sau khi DB trả hàng đã cập nhật. Không thay DDL. File triển khai trong backend/services/chat gồm internal/handler/chat_handler.go, internal/service/chat_service.go và internal/repository/chat_repo.go. File test gồm cmd/server/main_test.go và cmd/server/message_routes_integration_test.go.

Đã chạy go test -count=1 ./... -v trên PostgreSQL portable 16.6 tạm với database_schema_complete.sql; cả TestMessageRoutes, TestConversationReadRequiresMessageID và TestMessageRoutesPostgres đạt, không skip. Đã kiểm giá trị trong participants và payload/số sự kiện ở hàng đợi của Hub thật cho hai alias. Trường hợp sai hội thoại, thiếu tư cách thành viên hoặc UUID hội thoại toàn số 0 trả 403 và giữ mốc cũ. go vet ./... và go build ./... đạt trong module Chat. Đã dừng DB thử. Lượt này kiểm router Chat trực tiếp; chưa chạy lại Flutter qua Gateway. M1-F02 là task tiếp theo; M1-F03, F04 và tái duyệt M1-08 còn mở.

### 02/12/2026 · M1-F02 đạt kiểm thử cache và E2E

Flutter dùng message do Chat trả khi chia sẻ bài, ánh xạ qua mapper chung. HTTP và new_message đưa bản ghi vào cache theo ID server, duy trì thứ tự thời gian. Lời nhắn kèm vẫn gửi qua API; cache nhận bản ghi caption từ realtime hoặc lịch sử Go. Client gửi không tạo ID cục bộ cho hai bản ghi này. File sửa: frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart, frontend/mobile_app/test/share_post_cache_test.dart và frontend/mobile_app/test/integration/m1_gateway_contract_test.dart.

Suite Flutter có 7 ca đạt, 0 skip. Hai ca chủ động đảo thứ tự HTTP/WS, theo dõi stream trước khi gửi, kiểm ID, thứ tự caption và số bản ghi trước khi tải lại. Ca SharePost qua Gateway, Identity, Post, Chat và PostgreSQL 16.6 thực hiện chọn người nhận, kiểm lỗi, gửi thành công rồi so ID trong cache cùng adapter với ID đọc lại qua client khác. Các ca ChatPage, API, menu hẹp và khởi động App cũng đạt. Đã dừng các dịch vụ và DB fixture. Task tiếp theo M1-F03 xử lý snapshot lịch sử có thể ghi đè realtime; F04 và tái duyệt M1-08 còn mở.

Flutter analyze trên hai file test đã sửa báo No issues found; sau chỉnh lint, hai test cache chạy lại đạt 2/2. Build Android development debug từ lib/main_development.dart thành công, artifact frontend/mobile_app/build/app/outputs/flutter-apk/app-development-debug.apk.

### 02/12/2026 · M1-F03 đạt kiểm thử cache và E2E

Trong GoDatabaseClient.messagesOf, các listener cùng hội thoại dùng chung lượt tải đang chạy. Flutter ghi nhận thay đổi trong thời gian tải/hydrate và áp chúng theo ID lên trang HTTP trước khi công bố cache. Khi giao trang đầu, stream đăng ký nhận cập nhật và đọc cache mới nhất trong cùng callback. Nếu GET lỗi, listener vẫn nhận các tin sau đó.

Đã sửa frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart và thêm hai test file frontend/mobile_app/test/message_history_cache_test.dart, frontend/mobile_app/test/integration/m1_message_history_test.dart. Unit test điều khiển thứ tự trả trang, kiểm hai listener, thêm/sửa/xóa trong lúc tải, ID trùng/không trùng, thứ tự, callback, cache khi mở lại và GET thất bại. Ca E2E dùng hai tài khoản thật trên fixture: trang GET đã chụp khi chưa có tin, bên gửi ghi tin, bên nhận nhận đúng ID qua WS, sau đó áp trang cũ và kiểm ID với GET độc lập. Chỉ trì hoãn thời điểm trả page trong test client.

Suite Flutter M1 đạt 11/11, không skip, bao gồm regression F02, SharePost, ChatPage, read/reaction và khởi động App. Gateway và Chat đều đạt go test -count=1 ./..., go vet ./... và go build ./...; Chat test dùng PostgreSQL 16.6 riêng. Các dịch vụ thử đã dừng. F01–F03 đã có bằng chứng với client hiện tại. M1-F04/M1-07 vẫn chờ đối chiếu client và dữ liệu trước migration hoặc quyết định nghiệm thu thay thế; M1-08 chờ tái duyệt.

Sau khi định dạng hai file test mới, flutter analyze --no-pub trên hai file báo No issues found. Ca E2E F03 chạy riêng đạt 1/1. Build APK Android development debug thành công tại frontend/mobile_app/build/app/outputs/flutter-apk/app-development-debug.apk.

### 03/12/2026 · M1-F04 · Đã thu được APK ứng viên và so SQL gốc

Đã đọc source PowerSync ngoài workspace tại F:/DoAnTotNghiep - Copy/flutter_instagram_clone, định danh APK dev 1.0.0+1 bằng aapt và SHA-256, chạy SQL gốc của share/read với SQLite trong bộ nhớ. Share có thể chọn hội thoại nhóm chung, read ghi cờ trên từng tin; Backend hiện tại chọn hội thoại riêng và ghi mốc theo participant. Chưa đủ bằng chứng phiên bản cho reaction. Xem [nguồn, hash, đầu vào và kết quả](reviews/M1_REVIEW.md#checkpoint-4--m1-f04--đối-chiếu-bằng-chứng-trước-migration-03122026). Lượt này chỉ cập nhật tài liệu. M1-F04 tiếp tục chờ xác nhận bản client chuẩn và bản sao dữ liệu đã ẩn danh trước migration, hoặc quyết định nghiệm thu thay thế của chủ dự án. Sau đó chạy đối chiếu và tái duyệt; M1-07/08 còn mở.

### 03/12/2026 · M1-F04 · Kiểm tra APK tự build

Hai truy vấn share/read trong source PowerSync khớp trực tiếp với nội dung kernel của APK cũ. Đã phát lại truy vấn chọn hội thoại trên SQLite với trường hợp đồng thời có nhóm và hội thoại riêng; chi tiết trong docs/reviews/M1_REVIEW.md. Đã build lại APK development debug từ Flutter hiện tại, SHA-256 BACCD8BD41A390E3CBE629F1689D2DCEC33F3E2D9D6F16707F5F7074CC3B9301. Lượt này không chạy APK trên thiết bị. M1-F04 còn mở cho dữ liệu trước migration hoặc quyết định nghiệm thu thay thế.

### 03/12/2026 · M1-F04 · Hoàn thành theo tiêu chí fixture tái tạo

Đã so truy vấn PowerSync trên SQLite với API Go chạy trên PostgreSQL fixture. Ca chia sẻ cùng nhóm ba người kiểm được chính xác tập người nhận và số tin ở nhóm; đã bổ sung vào integration test của Chat. Read/reaction trên Backend đạt. Chưa có bằng chứng reaction UI ở APK cũ hoặc đối soát dữ liệu lịch sử. Chi tiết ở checkpoint 5 trong [báo cáo M1](reviews/M1_REVIEW.md). M1-07 đã thực hiện theo phạm vi fixture; bước kế tiếp là M1-08 tái duyệt độc lập. Lượt này chỉ cập nhật test và tài liệu.

### 03/12/2026 · M1-08 tái kiểm · FAIL

Gateway proxy và Chat/PostgreSQL đạt. Hai test cache share và ba test cache lịch sử đạt. Ca mới phát hiện R05: khi tin bị xóa lúc preview còn tải, adapter chèn lại ID đã xóa. Đã mở M1-F05, M1-07 cần regression bổ sung; M1-08 chưa duyệt và chưa mở module phụ thuộc. Ca mới chạy từ file tạm; lượt review chỉ cập nhật tài liệu. Chi tiết và cách lặp ở checkpoint 6 của docs/reviews/M1_REVIEW.md.

### 03/12/2026 · M1-F05 · Đạt kiểm thử Flutter và E2E

GoDatabaseClient theo dõi các lần xóa theo cặp ID hội thoại/tin nhắn trong thời gian mỗi lần gửi HTTP hoặc tải preview WebSocket còn chờ. Khi xóa trùng ID, kết quả cũ không được thêm vào cache, phát callback new_message hoặc đổi dòng xem trước trong inbox. Trạng thái theo dõi được giải phóng trong finally. File triển khai: frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart.

Đã thêm ba regression vào frontend/mobile_app/test/share_post_cache_test.dart: xóa trước HTTP response, và xóa khi cả HTTP/WS đang chờ preview (thành công/lỗi). Hai ca preview kiểm stream, callback, tin khác và cache khi mở lại. Suite Flutter M1 đạt 14/14 không skip với Gateway/Identity/Post/Chat và PostgreSQL thử; riêng bộ cache share đạt 5/5 khi chạy lại. Đã dừng các tiến trình fixture. Chưa có lượt duyệt độc lập sau bản sửa. M1-08 còn mở.
Analyzer trên share_post_cache_test.dart đạt. Build Android development debug thành công tại frontend/mobile_app/build/app/outputs/flutter-apk/app-development-debug.apk.

### 03/12/2026 · M1-08 hoàn thành · PASS_WITH_NOTES

Agent reviewer độc lập xác nhận R01–R05 trong phạm vi M1, tự chạy 8/8 test cache. Lượt đối chứng chạy Go test/vet cho Gateway và Chat, build bốn service và chạy Flutter 14/14 với Gateway/Identity/Post/Chat/PostgreSQL thật; Gateway healthy, đã dừng fixture. Không sửa source. M1 hoàn thành theo tiêu chí fixture, M1-06 N/A. Phần dữ liệu lịch sử, UI reaction cũ và diễn tập rollback vẫn chưa kiểm chứng. Xem checkpoint 7 trong [báo cáo review](reviews/M1_REVIEW.md). Task kế tiếp theo thứ tự kế hoạch là M19-01 (PostgreSQL); chưa triển khai M19 trong lượt review.

### 04/12/2026 · M19-01 · Đã so hai catalog trên PostgreSQL 16.6

Goose v3.24.1 up đạt version 4. Init và Goose cùng có 23 bảng, 200 cột và 42 FK. Đã lưu [catalog, chênh lệch và bằng chứng NV58/NV59/NV62](M19_SCHEMA_COMPARISON.md). TestMessageRoutesPostgres đạt trên cả hai DB. Ca kiểm updated_at, membership và quyền role mới cũng đạt trên cả hai. Không thay mã ứng dụng, schema hay API. M19-01 còn mở cho metadata/quyền triển khai, số đếm lịch sử và quyết định về consumer bên ngoài; M19-02 chưa đóng dependency.

### 04/12/2026 · Tiếp tục M19-01 · Sáu bảng NV62

Đã xác nhận reader/writer PowerSync của attachments và writer kiểm duyệt legacy; lập ma trận riêng cho cả sáu bảng. Trên cả hai schema, ca fixture tin có hai attachment trả đủ hai hàng qua JOIN nhưng URL inline mà Go đọc trống. Kiểm FK cascade đạt và đã rollback, dừng PostgreSQL. Ghi điểm kiểm M12/NV34 trong sổ task. Thay đổi chỉ ở tài liệu. M19-01 còn mở cho metadata/quyền, số liệu đối soát triển khai và xác nhận consumer/retention bên ngoài. Nếu dự án chỉ có môi trường local, cần chủ dự án xác nhận phạm vi nghiệm thu M19 trước khi đóng.

### 04/12/2026 · M19-01 hoàn thành trong phạm vi local

Chủ dự án xác nhận chỉ chạy local. Chốt phần Backend theo hai fixture init/Goose; giữ nguyên sáu bảng NV62, chuyển ca đọc attachment cũ sang M12/NV34. Đã kiểm lại role, search_path và bốn số đếm attachment trên hai fixture; xem phần cuối docs/M19_SCHEMA_COMPARISON.md. Volume Docker khác nếu có chưa được kiểm kê (engine không kết nối được); không có kết luận về dữ liệu lịch sử. Chỉ cập nhật tài liệu. M19-02 là task kiểm thử tiếp theo; tái sử dụng các kết quả fixture đã lưu.

### 04/12/2026 · M19-02 hoàn thành · Kiểm thử Backend trên hai schema local

Go test của Chat đạt trên cả init SQL và Goose, gồm 5 tác nhân × 2 thao tác đọc/sửa. Test SQL sáu bảng NV62 đạt trên cả hai schema với FK, UNIQUE, CHECK và CASCADE; đã rollback. Go vet/build đạt, PostgreSQL thử đã dừng. Bổ sung backend/tests/m19_schema_test.sql và ma trận quyền trong backend/services/chat/cmd/server/message_routes_integration_test.go. Không sửa mã chạy của ứng dụng hay DDL. Kết quả chi tiết trong docs/M19_SCHEMA_COMPARISON.md, mục M19-02. Bước tiếp theo M19-03 xác nhận contract nội bộ và API được tái sử dụng.

### 04/12/2026 · M19-03 hoàn thành · Contract local

Đã chạy test/integration/m19_contract_test.dart qua GoApiClient, Gateway, Identity và Chat, lần lượt với hai DB M19 init và Goose (mỗi lượt 1/1 đạt, 0 skip). Đã đối chiếu GET lịch sử, hai alias PUT, request body, envelope thành công/lỗi, mã ApiException và trạng thái sau khi từ chối. Đã dừng các tiến trình thử. Analyzer riêng file test đạt sau khi khai báo http là dev_dependency ở frontend/mobile_app/pubspec.yaml và cập nhật nhãn trong pubspec.lock; giữ nguyên phiên bản 1.6.0 đã có. Không thay mã chạy của ứng dụng hoặc DDL. Ca cũ PowerSync đối chiếu bằng source, chưa chạy UI cũ ở lượt này. Xem mục M19-03 trong docs/API_CONTRACT.md. M19-04 là task tiếp theo, xác minh kết nối caller/service hiện hữu.

### 05/12/2026 · M19-04 hoàn thành · Kết nối repository local

Bổ sung ca repository vào frontend/mobile_app/test/integration/m19_contract_test.dart. Đã chạy cả test contract M19-03 và ca mới qua hai fixture M19: init 2/2, Goose 2/2, không skip. Bao phủ empty, đọc/mapping, cache trước và sau retry, từ chối quyền, đọc lại từ một repository mới. Đã dừng các service thử và DB. Chỉ sửa test và tài liệu. Chi tiết ở mục M19-04 trong docs/M19_SCHEMA_COMPARISON.md. Task tiếp theo là M19-05.

### 05/12/2026 · M19-05 hoàn thành · E2E hai schema local

Flutter đạt 6/6 trên init SQL và 6/6 trên Goose, không skip. Xác nhận trực tiếp DB sau thao tác SharePost/ChatPage: đúng 1 tin chia sẻ khớp bài và người nhận, mốc đọc đúng ID, 0 reaction sau xóa. Fixture SQL NV62 đạt trên cả hai DB và rollback. Đã dừng tiến trình thử. Chỉ cập nhật tài liệu. Xem mục M19-05 tại docs/M19_SCHEMA_COMPARISON.md. Bước tiếp theo M19-06 là rà soát cleanup; mọi đề xuất xóa vẫn cần bằng chứng và xác nhận.

### 05/12/2026 · M19-06 · Đã rà cleanup, thao tác xóa N/A

Đủ bằng chứng Backend, caller và E2E trong phạm vi local. Đã rà init/Goose, trigger, quyền, DI/event, fixture/test và cả sáu bảng NV62. 0 mục SAFE_TO_REMOVE. Giữ các bảng, migration, API và dependency test. Chỉ cập nhật CLEANUP_REPORT, MIGRATION_TASKS và MIGRATION_PROGRESS; không xóa gì, không chạy lại test trong lượt rà tài liệu. Bước tiếp theo M19-07, regression trên hai schema local. [Báo cáo cleanup](CLEANUP_REPORT.md).

### 05/12/2026 · M19-07 · Regression local đạt, phần baseline UI còn mở

Init 7/7 và Goose 7/7 trên Flutter, Chat/SQL regression đạt trên cả hai DB. Bổ sung ca đăng nhập và đọc lại đúng tin từ M19-05 trong frontend/mobile_app/test/integration/m19_contract_test.dart. Đã phát lại SQL lịch sử PowerSync trên SQLite; chưa chạy APK cũ với cùng dữ liệu hoặc so ảnh ChatPage. Đã dừng các service và PostgreSQL fixture. Không sửa mã ứng dụng. M19-08 chưa được đánh dấu đủ dependency theo tiêu chí UI cũ; cần baseline phù hợp hoặc quyết định chấp nhận bằng chứng local/SQL thay thế. Xem mục M19-07 trong M19_SCHEMA_COMPARISON.md.

### 05/12/2026 · M19-07 chốt theo tiêu chí local

Tiếp tục theo lựa chọn đã trao đổi: dùng fixture init/Goose và truy vấn lịch sử PowerSync làm baseline hành vi của M19. Chưa đối chiếu ảnh giao diện APK cũ hoặc dữ liệu người dùng trước migration. M19-07 đạt theo phạm vi này; M19-08 chuyển sang review độc lập.

### 05/12/2026 · M19-08 hoàn thành · PASS_WITH_NOTES

Reviewer độc lập chạy SQL NV62 và TestMessageRoutesPostgres trên cả hai schema local; tất cả đạt. Đã dừng PostgreSQL thử. M19 hoàn thành theo phạm vi local, M19-06 N/A. Tồn đọng nhiều attachment thuộc M12/NV34, chưa diễn tập restore backup và chưa xác nhận UI APK cũ. [Báo cáo M19](reviews/M19_REVIEW.md). M3-01 đủ dependency M1-08 và M19-08; chưa triển khai M3 trong lượt này.

### 05/12/2026 · M3-01 hoàn thành trong phạm vi local

Đã kiểm entry của 5 service, đường dùng pool của 4 service DB, JWT/role và quyền theo tài nguyên. Probe pool đạt trên PostgreSQL thật. Test middleware mới đạt 4 ca và kiểm thử Chat fixture đạt 5 nhóm người dùng. Core test/vet/build đạt. Giữ NewDBPool ở NEED_REVIEW; không có patch production, DDL hoặc đổi API. Chi tiết trong mục M3-01 cuối MIGRATION_TASKS.md. Bước tiếp theo M3-02 · Kiểm thử Backend.

### 05/12/2026 · M3-02 đã chạy · M3-F01 còn mở

Đạt 10 ca middleware mới, ma trận role, regression Chat và kiểm thử pool trên PostgreSQL local. Test, vet và build của sáu module Go đạt. Chỉ sửa hai file test và hai tài liệu tiến độ. Các test xác nhận đúng kết quả trả về khi DB lỗi; kiểm tra source phát hiện handle sql.DB chưa được đóng trên nhánh Ping thất bại. Bước tiếp theo là M3-F01 và kiểm thử vòng đời pool, sau đó M3-03 đối chiếu contract. Chưa nghiệm thu toàn bộ M3. Chi tiết và file liên quan trong mục M3-02 cuối MIGRATION_TASKS.md.

### 05/12/2026 · M3-F01 đã đóng · M3-03 sẵn sàng

Đã sửa vòng đời pool dùng chung khi Ping lỗi. Unit test thất bại trước bản sửa và đạt sau bản sửa. Test PostgreSQL thực, regression Chat, test/vet/build của sáu module Go đạt. File sửa và bằng chứng ở checkpoint M3-F01 cuối MIGRATION_TASKS.md. M3-03 tiếp tục đối chiếu contract nội bộ và mã lỗi xác thực. Helper NewDBPool cũ của Identity vẫn thuộc NEED_REVIEW.

### 05/12/2026 · M3-03 hoàn thành local

Đã ghi contract xác thực API v1 và interface pool theo implementation. Kiểm thử Go đạt ở bốn package, gồm quyền Chat và pool trên PostgreSQL local. Mapping Flutter và Dashboard được đối chiếu ở source; bằng chứng Flutter qua Gateway kế thừa từ M19-03. Chưa chạy lại APK hoặc Dashboard ở checkpoint này. Bước tiếp theo M3-04. Xem mục M3-03 trong API_CONTRACT.md và MIGRATION_TASKS.md.

### 05/12/2026 · M3-04 hoàn thành local

Đã build và khởi chạy năm service, xác minh bốn service DB dùng shared pool và đối chiếu sáu GET ở entry thật. Hai request cho khách qua Gateway đến Identity/Post trả 200/20000; bốn request vào route bảo vệ trả 401/30003 đúng contract. Đã dừng fixture và năm tiến trình thử. Chỉ cập nhật tài liệu; bằng chứng và giới hạn ở mục M3-04 cuối MIGRATION_TASKS.md. Tiếp tục M3-05 để kiểm E2E với actor đăng nhập và đọc lại trạng thái.

### 05/12/2026 · M3-05 hoàn thành E2E local

Flutter qua Gateway/Identity/Chat đạt 3/3 ca đã chọn. Đối soát được tin đã sửa, từ chối sửa trái quyền và đọc lại sau restart bằng PostgreSQL và caller Flutter. Bốn request riêng qua Gateway xác nhận quyền user/admin và giới hạn theo membership. Đã dừng fixture cùng các service. Chi tiết ở mục M3-05 cuối MIGRATION_TASKS.md. M3-06 tiếp theo rà dependency của NewDBPool; chưa có quyết định xóa. Chưa chạy APK ở bước này.

### 05/12/2026 · M3-06 chờ xác nhận danh sách xóa

Đã kiểm thử mô phỏng thiếu db.go, build entry Linux và chạy test Identity trên Windows với PostgreSQL fixture. Chỉ cập nhật CLEANUP_REPORT.md, MIGRATION_TASKS.md và MIGRATION_PROGRESS.md. Đề xuất một file ở Identity, giữ test cùng thư mục. Chưa thực hiện cleanup hoặc E2E sau xóa. Bước tiếp theo phụ thuộc quyết định của người dùng về db.go.

### 06/12/2026 · M3-06 hoàn thành local

Đã xóa đúng db.go của Identity theo xác nhận. Test/vet/build Go, build Identity Linux, ba ca E2E Flutter và đối chiếu SQL sau restart đạt. Đã dừng fixture. M3-07 tiếp tục kiểm hồi quy, gồm ma trận quyền Admin qua HTTP. Chưa chạy lại APK.

### 06/12/2026 · M3-07 đạt trong phạm vi local

Năm package Go đạt. Ma trận quyền HTTP đạt 12/12. Flutter M1 và M19 đạt 7/7 sau khi sửa tham số fixture sai ở lần chạy đầu. Đối chiếu SQL xác nhận mốc đọc và tin cũ khớp trước/sau. Chi tiết và cặp ID để chạy lại ở cuối MIGRATION_TASKS.md. Đã dừng fixture. Chỉ cập nhật tài liệu. Chưa so ảnh hoặc chạy APK gốc. M3-08 cần review độc lập trước khi đóng M3.

### 06/12/2026 · M3-08 FAIL · Chưa đóng M3

Năm package Go đạt. Review tái hiện M3-R01 khi Redis tắt, JWT cấp trước lúc khóa vẫn gọi được Chat và Post. M3-R02 xác nhận mật khẩu có khoảng trắng làm pgx nhận sai cả mật khẩu và tên DB. Đã hoàn nguyên trạng thái khóa và quyền thử, dừng các service và DB. Chỉ cập nhật tài liệu. Chưa xác minh diff Git và chưa có phê duyệt của người khác tác giả. Tiếp theo M3-F02 rồi M3-F03, regression và review lại. M2-01 chờ M3-08. [Báo cáo](reviews/M3_REVIEW.md).

### 06/12/2026 · M3-F02 đã sửa và kiểm local

Đạt test/vet/build Go và 39 request ở ba cấu hình Redis (tắt, miniredis hoạt động, miniredis trả lỗi) trên PostgreSQL local. Chi tiết trong M3-F02 cuối MIGRATION_TASKS.md và API_CONTRACT.md. Tiếp tục M3-F03 rồi kiểm hồi quy và duyệt lại M3-08.

### 06/12/2026 · M3-F03 đạt kiểm thử PostgreSQL local

SCRAM với mật khẩu đặc biệt, kiểm lỗi, test/vet/build Go đạt. Đã dừng fixture. M3-F02 và M3-F03 chờ hồi quy ứng dụng và M3-08 duyệt lại.

### 06/12/2026 · Hồi quy sau M3-F02/F03 đạt local · M3-08 chờ tái duyệt

Go test/vet/build đạt, HTTP 12/12 theo vai trò và 4/4 kiểm token cũ sau khóa. Flutter M1/M19 7/7, dữ liệu fixture cũ khớp. Đã dừng các tiến trình thử. Chưa kiểm APK gốc, TLS thật, Redis server thật hoặc phiên WS đang mở. Tiếp theo reviewer khác tác giả kiểm độc lập R01 và R02 theo docs/reviews/M3_REVIEW.md. M2-01 vẫn chờ M3-08.

### 06/12/2026 · M3-08 tái duyệt FAIL · Tiếp theo M3-F04

M3-R01 và M3-R02 đạt tái kiểm độc lập với năm entry local và PostgreSQL. Đã dừng fixture. M3-R03 High xác nhận Gin ghi query token ở cả Gateway và Chat bằng marker giả trong chế độ release. Chỉ cập nhật báo cáo review, task và tiến độ. Bước tiếp theo M3-F04, kiểm lại log lỗi và handshake rồi tái duyệt M3-08. M2-01 còn chờ.

### 06/12/2026 · M3-F04 đạt

Đã xử lý query token ở Gateway và Chat, sửa thứ tự gửi connected và kiểm lại 101/401/403/502 ở log thực. Test Go, Flutter và dữ liệu cũ đạt. Chi tiết ở cuối MIGRATION_TASKS.md.

### 06/12/2026 · M3-08 PASS_WITH_NOTES · M3 hoàn thành local

Reviewer độc lập xác nhận R03 đạt sau sửa và 50/50 lần mở kết nối nhận connected đầu tiên. R01, R02 đã đóng ở lượt duyệt trước. [Kết luận và giới hạn](reviews/M3_REVIEW.md). M2-01 đủ dependency M1-08 và M3-08. Khi tiếp tục, đối chiếu phần route đã xử lý ở M1 trước khi triển khai M2.

### 08/12/2026 · M2-01 hoàn thành trong phạm vi local

NV57 và NV59 đã có implementation từ M1 và M3. Đã xác minh lại health, đích share/read/reaction, quyền khách, người nhận và người ngoài, giới hạn 30/300 theo IP khi Redis tắt. Build ba entry, vet/test Gateway, Chat và core/middleware đạt. Đã dừng fixture. Cập nhật MIGRATION_TASKS.md, API_CONTRACT.md và checkpoint này. M2-02 tiếp tục đối soát PostgreSQL và thời điểm reset giới hạn. Xem mục M2-01 cuối sổ task để dùng lại fixture.

### 08/12/2026 · M2-02 hoàn thành local

Đạt 12/12 mốc SQL và xác minh hai cửa sổ 60 giây đặt lại độc lập khi Redis tắt. Đã chạy build ba entry, test/vet Gateway, Chat và core/middleware. Đã dừng fixture. Chỉ cập nhật MIGRATION_TASKS.md, API_CONTRACT.md và tiến độ. Bước tiếp M2-03 xác nhận API contract với caller hiện hữu. Xem mục M2-02 cuối sổ task.

### 08/12/2026 · M2-03 hoàn thành local

Đã lưu ma trận payload Flutter/Gateway và đối chiếu baseline ở API_CONTRACT.md. Hai ca M2 và ba ca M19 đạt, analyzer ba file test đạt. Chỉ thay test và tài liệu. Đã dừng fixture. Tiếp tục M2-04, dùng lại bằng chứng M1/M3 khi xác minh caller.

### 08/12/2026 · M2-04 hoàn thành trong phạm vi kết nối local

Đã bổ sung test cấu hình ứng dụng và đọc lại reaction trong frontend/mobile_app/test/integration/m2_gateway_contract_test.dart. Flutter 18/18, analyze file này đạt. Build Identity, Chat, Post, Gateway và vet/test Gateway, Chat, core/middleware đạt. Đã dừng dịch vụ thử và PostgreSQL. Không thay code ứng dụng hay API. Xem MIGRATION_TASKS.md mục M2-04 về cách chạy, giới hạn so sánh và ca lỗi đọc tin chuyển M13. Tiếp theo M2-05 kiểm E2E và đối soát SQL. M2-05 đến M2-08 chưa hoàn thành.

### 10/12/2026 · M2-05 · checkpoint sau nhóm kiểm thử giao diện

Bốn ca Flutter qua Gateway local đạt. SQL lọc theo đồng hồ DB ở đầu lượt chạy thấy đúng một tin chia sẻ của tài khoản màn hình, đúng bài và người nhận. Trong hội thoại f56667bc-8037-4a08-b369-e3ca31d73c71, mốc đọc của người nhận trỏ tới tin 04bc38f9-3f6f-46b7-9ddf-a279af28116f và số reaction cuối luồng là 0. Đang kiểm tra đăng nhập và mở lại bằng client mới sau khi khởi động lại bốn service, sau đó đối soát lần ghi bị chặn và lần gửi lại.

### 10/12/2026 · M2-05 hoàn thành local

Sau checkpoint giao diện, đã khởi động lại bốn dịch vụ, mở lại đúng tin bằng Flutter repository và đối soát lần ghi bị Gateway từ chối. Cả 5 ca Flutter đạt. SQL đếm lần lượt 0 reaction sau HTTP 429, 1 sau gửi lại và 0 sau gỡ, mốc đã đọc vẫn đúng. Đã dừng PostgreSQL thử và các service. Chi tiết và ID đối chiếu ở MIGRATION_TASKS.md mục M2-05. M2-06 là task kế tiếp. M2-07 và M2-08 đang chờ dependency.

### 10/12/2026 · M2-06 chờ xác nhận danh sách

Đã rà soát xong và cập nhật CLEANUP_REPORT.md, MIGRATION_TASKS.md và checkpoint này. Có một bản build Gateway Windows đề xuất xóa. Go test Gateway và core/middleware đạt trước cleanup. Chưa xóa file. Khi tiếp tục, đọc quyết định của người dùng và mục M2-06 trong CLEANUP_REPORT.md. M2-07 và M2-08 còn chờ.

### 10/12/2026 · M2-06 · sau khi xóa

Đã xóa backend/services/gateway/server.exe theo xác nhận. SHA-256 của file gốc và bản sao khớp kết quả rà soát. Bản sao ở %TEMP%/m206-backup-d72a5e1037d94ea59990f2f4f51a328f/server.exe. Đã build bốn entry vào thư mục tạm, go vet và go test Gateway/core middleware đạt. Đang chạy Flutter M1/M2 với Gateway mới và PostgreSQL local.

### 10/12/2026 · M2-06 đạt sau cleanup

Đã xóa riêng backend/services/gateway/server.exe theo xác nhận. Bản sao phục hồi ở %TEMP%/m206-backup-d72a5e1037d94ea59990f2f4f51a328f/server.exe, SHA-256 khớp bản gốc. Sau khi xóa, go build bốn entry Identity, Post, Chat, Gateway vào thư mục tạm thành công. Go vet và go test -count=1 đạt cho ./services/gateway/... và ./core/middleware. Flutter test --no-pub --concurrency=1 trên m1_gateway_contract_test.dart và m2_gateway_contract_test.dart qua Gateway mới với PostgreSQL local đạt 7/7. Đã kiểm chia sẻ, đánh dấu đọc, thêm/gỡ reaction, mapping lỗi và giới hạn 429. Đã dừng fixture và xác nhận file đã xóa vẫn vắng mặt trong workspace. M2-07 còn mở để kiểm hồi quy với dữ liệu có trước migration.

### 10/12/2026 · M2-07 · đạt các kiểm thử local

Ba bộ Flutter M19/M1/M2 đạt 10/10 qua bốn service build mới. PostgreSQL giữ nguyên tin, hội thoại, mốc đọc và trạng thái reaction của fixture M2-05 sau lượt chạy. Hai truy vấn PowerSync phát lại trên SQLite khớp baseline M1-F04. Đã dừng fixture và lưu chi tiết trong MIGRATION_TASKS.md mục M2-07. Việc còn lại là xác nhận phạm vi nghiệm thu theo fixture cho M2, hoặc đối chiếu với snapshot và ảnh giao diện trước migration khi có. M2-08 đang chờ.

### 10/12/2026 · M2-07 đóng theo fixture local, M2-08 đang review

Chủ dự án đồng ý tiếp tục theo câu hỏi xác nhận phạm vi local. M2-07 đạt theo 10 ca Flutter, dữ liệu M2-05 và SQL PowerSync. Dữ liệu và ảnh trước migration vẫn chưa được xác minh. Reviewer riêng đã chạy bộ Gateway và core/middleware. Nhóm kiểm tra caller ghi nhận hai ca refresh/retry vượt timeout. Chi tiết trong reviews/M2_REVIEW.md.

### 10/12/2026 · M2-08 đã review · FAIL

M2-04 mở lại. Hai ca Flutter mô phỏng xác nhận reaction còn chờ sau 16 giây khi refresh hoặc gửi lại bị chậm. Task tiếp theo M2-F01 sửa timeout rồi chạy hồi quy và tái duyệt. M2-F02 theo dõi riêng TTL khi bật Redis. Reviewer độc lập kiểm Gateway, middleware và bản sao rollback. Chỉ cập nhật tài liệu, giữ nguyên source ứng dụng.

### 10/12/2026 · M2-F01 đạt, M2-08 PASS_WITH_NOTES

Flutter 9/9 và reviewer chạy độc lập 2/2 ca timeout. Gateway thật xác nhận refresh khôi phục được thao tác reaction, sau khi đọc lại và gỡ vẫn đúng dữ liệu. Chi tiết file sửa và cách chạy ở MIGRATION_TASKS.md mục M2-F01. M2-04 và M2-08 đã đóng trong phạm vi local tắt Redis. M2-F02 còn mở cho Redis. Theo thứ tự kế hoạch, task kế tiếp là M4-01.

**Phân tích tĩnh.** flutter analyze --no-pub trên ba file liên quan kết thúc với mã 1, 165 chẩn đoán. Trong go_api_client.dart, analyzer không phân giải package:flutter/foundation.dart và kIsWeb, đồng thời báo nhiều lint. Hai lỗi import và kIsWeb nằm ngoài phần sửa timeout. Kết luận PASS_WITH_NOTES dựa trên kiểm thử runtime và tái duyệt của reviewer. Chưa chạy build APK.

### 13/12/2026 · M2-F02 đã sửa, đạt kiểm thử local

Đã cập nhật IncrWithExpire và thêm test cache, middleware. Miniredis đạt ca TTL, sửa khóa cũ và đếm đồng thời. Test mất phản hồi và fallback đạt. Test, vet, build core và Gateway đạt. Docker engine chưa chạy nên xác nhận Redis thật còn mở. Xem MIGRATION_TASKS.md mục M2-F02. Phạm vi local tắt Redis tiếp tục theo M4-01.

### 13/12/2026 · M4-01 đang thực hiện

NV05 đạt kiểm thử. NV09 đã giới hạn đúng chủ phiên, tính TTL theo exp và phân biệt lỗi SQL khi rotation. Bốn test Identity, vet và build đạt trên PostgreSQL mới. Cụm M19 cũ thiếu file và có thể còn user thử do lỗi cleanup, xem M19-DB-01 trong MIGRATION_TASKS.md. Cả hai cụm đã dừng. Chờ duyệt phạm vi phone, OAuth, recovery và phản hồi logout khi thu hồi thất bại. Sau quyết định, hoàn tất M4-01 trước M4-02.

### 13/12/2026 · M4-01 hoàn thành Backend local

Đã duyệt NV05 và NV09, tạm hoãn NV06–08 và giữ nguyên code liên quan. Logout trả 500/90001 khi thu hồi lỗi. Test Identity 4/4, vet và build đạt trên PostgreSQL riêng và Miniredis. Xem MIGRATION_TASKS.md và API_CONTRACT.md mục M4-01. M4-02 kiểm entry thật tiếp theo. M4-04 cần cho phép người dùng thử lại trên Flutter, caller hiện vẫn xóa token khi yêu cầu lỗi.

### 13/12/2026 · M4-02 đạt Backend local

Đã chạy qua Gateway và Identity thật, 27 request nghiệp vụ đạt trong hai cấu hình tắt Redis và dùng Miniredis. Đối chiếu PostgreSQL khi rotation, logout, lỗi SQL, lỗi cache, retry và phiên độc lập. Đã dừng fixture. Chỉ cập nhật tài liệu trong workspace. Xem M4-02 ở MIGRATION_TASKS.md và API_CONTRACT.md. M4-03 kiểm hợp đồng với caller Flutter và dashboard, M4-04 xử lý việc Flutter bỏ qua lỗi logout. NV06–08 vẫn DEFERRED.

### 13/12/2026 · M4-03 đã đối chiếu qua Gateway

Đã xác nhận hợp đồng Identity. Phát hiện Flutter và Dashboard gửi lại refresh token cũ sau 401 khi logout, token mới vẫn làm mới phiên được. Flutter bỏ qua lỗi 500 và xóa token. Dashboard chuyển lỗi lên Layout, code UI bỏ qua lỗi. Đã lưu bằng chứng và task M4-04a, M4-04b trong MIGRATION_TASKS.md và API_CONTRACT.md. Hai ca Flutter và hai kịch bản Dashboard là kiểm tra tái hiện. Chưa chạy APK hay UI trình duyệt. Đã dừng fixture. Bắt đầu M4-04a trước M4-04b.

### 13/12/2026 · M4-04a đạt local

Đã sửa logout sau rotation ở Flutter và Dashboard. Gateway xác nhận refresh token mới bị từ chối 401/30002 sau logout cho cả hai. Flutter 4/4, Dashboard adapter và TypeScript đạt. Chưa chạy APK hoặc giao diện trình duyệt. Xem MIGRATION_TASKS.md mục M4-04a. M4-04b còn mở cho lỗi 500 và thao tác thử lại của người dùng.

### 13/12/2026 · M4-04b · kết nối và thử lại đạt local

Flutter và Dashboard giữ phiên sau lỗi 500, cho phép thử lại. Flutter 6/6 gồm widget test, 2 ca qua Gateway và 2 kịch bản Dashboard adapter đạt. TypeScript và ESLint đạt. Xem chi tiết giới hạn lockfile Web trong MIGRATION_TASKS.md. M4-05 tiếp tục E2E trên UI, kiểm lưu phiên sau mở lại. NV06–08 vẫn tạm hoãn.

### 13/12/2026 · M4-05 · checkpoint Dashboard

Chrome headless chạy Dashboard build Vite, proxy cùng nguồn /api/v1 theo cấu hình Nginx. Đăng nhập admin, tải lại, kiểm đủ ba mục localStorage, logout 500 giữ nguyên dữ liệu và hiện Thử lại, khôi phục Miniredis rồi nhấn lại trả 200, ba mục được xóa và tải lại vẫn về /login. Gọi khác cổng bị Chrome chặn do hai giá trị Access-Control-Allow-Origin. Bản Flutter Web gốc lỗi compile. Đang kiểm riêng luồng phiên.

### 13/12/2026 · M4-05 còn mở vì Flutter Web gốc lỗi build

Đã sửa thời điểm kết nối WebSocket khi khôi phục phiên và lưu test tích hợp Mobile. 7/7 test Flutter đạt, handshake 101 và SQL 3/3 revoked. Chrome Dashboard đạt qua proxy cùng nguồn. Bản Web tạm đã kiểm luồng đăng nhập, reload, lỗi 500 và thử lại. Cần xử lý M21-F01 trước khi chạy lại Web gốc và M2-F03 nếu dùng khác cổng. Chi tiết ở MIGRATION_TASKS.md mục M4-05. Chưa mở M4-06. Đã dừng fixture.

### 14/12/2026 · M21-F01 · Build Web đạt

Đã build lib/main.dart thật trong frontend/web_app. Xem thay đổi dependency tại MIGRATION_TASKS. Tiếp theo xác minh CORS và M4-05 trên Chrome.

### 14/12/2026 · M2-F03 · Test Gateway đạt

Đã build lại Gateway sau khi sửa header CORS trùng. Test HTTP và vet đạt. Chờ Chrome kiểm POST 200 khác cổng.

### 14/12/2026 · M4-05 · Đạt kiểm thử phiên local NV05/NV09

M21-F01 và M2-F03 đã xử lý. Flutter Web gốc và Dashboard đạt Chrome khác cổng, gồm reload, lỗi 500 giữ phiên, thử lại 200 xóa phiên và reload về đăng nhập. Mobile dùng kết quả VM ngày 13/12. Chưa chạy APK. Đã dừng fixture. Tiếp theo M4-06 lập danh sách cleanup, chưa xóa code. NV06–08 tiếp tục tạm hoãn.

### 14/12/2026 · M4-06 · Đã rà soát, chờ xác nhận

Đã cập nhật CLEANUP_REPORT.md và MIGRATION_TASKS.md. Chỉ đề xuất M4-C01, bỏ ghi lặp token khi Flutter đăng nhập và đăng ký. Ba test tạm đo 2/2/1 lần lưu cho login/register/refresh, sáu test timeout và logout đạt. Chưa sửa hoặc xóa source, chưa chạy build hay E2E sau cleanup. Khi được duyệt, triển khai riêng M4-C01 và kiểm lại trước M4-07. NV06–08 vẫn tạm hoãn.

### 14/12/2026 · M4-06 · Đã thực hiện M4-C01 sau xác nhận

GoApiClient chỉ gọi callback lưu khi refresh. Thêm session_token_storage_test.dart. Đạt 1/1/1 lần ghi, 12/12 test M4 và E2E Chrome Web. Mobile mặc định 21 đạt, 11 skip. Build Web, Go test/vet/build đạt. Analyzer test mới sạch, analyzer chung còn lỗi cũ M4-ANA01. Chi tiết tại CLEANUP_REPORT.md và MIGRATION_TASKS.md. Đã dừng fixture. Chưa build APK. Tiếp theo M4-07 kiểm dữ liệu và client trước migration, sau đó M4-08. NV06–08 giữ nguyên.

### 14/12/2026 · M4-07 · Checkpoint 1

Đã kiểm adapter Supabase cũ qua HTTP giả lập và GoApiClient 6fa7f28 qua Gateway local với client hiện tại. 1/1 và 2/2 đạt. PostgreSQL xác nhận ID ổn định, thêm 5 hàng refresh và tăng 5 hàng revoked. Đang so ảnh Chrome. Chưa có snapshot nghiệp vụ trước migration.

### 14/12/2026 · M4-07 · PARTIAL

Đã hoàn tất kiểm tra local. Adapter Supabase giả lập 1/1, client Go cũ và mới 2/2, Chrome 2/2 luồng. Ảnh lỗi logout và ảnh /auth sau reload trùng từng byte, lưu tại docs/evidence/M4-07. Không sửa source ứng dụng. Fixture đã dừng. Xem MIGRATION_TASKS.md mục M4-07. Thiếu snapshot và ảnh chuẩn trước migration, chưa chạy APK cũ. M4-08 chờ bằng chứng lịch sử hoặc xác nhận phạm vi nghiệm thu local cho M4-07. M4-ANA01 vẫn mở.

### 14/12/2026 · M4-07 đạt local theo xác nhận

Người dùng chấp nhận bộ bằng chứng M4-07 hiện có cho đồ án local. Không mở rộng sang APK hoặc dữ liệu Supabase thật. Bắt đầu M4-08 với NV05 và NV09. NV06–08 giữ trạng thái DEFERRED.

M4-08 checkpoint 1 đã lưu tại reviews/M4_REVIEW.md. Identity 2/2, Flutter 12/12 đạt. Đang kiểm thêm các ca lỗi của client.

M4-08 checkpoint 2 và 3 · FAIL. Đã lưu reviews/M4_REVIEW.md và reviews/M4_REPRO.md. Năm ca Flutter bổ sung thất bại, Dashboard mất phiên khi refresh 500 ngoài logout. Mở M4-F01 đến M4-F04. Ưu tiên F01 rồi F02, F03, F04. Chưa sửa source, chưa có xác nhận của reviewer khác. Chưa mở M5.

### 14/12/2026 · M4-F01 · Đạt kiểm tra nhánh lỗi

GoApiClient phân biệt refresh 401 với 500, timeout và phản hồi hỏng. apiClient.ts giữ phiên khi lỗi tạm thời và đặt timeout refresh 15 giây. session_recovery_test.dart, session_token_storage_test.dart và gateway_refresh_timeout_test.dart đạt 12/12, gồm thử lại và timeout thực thay cho lỗi 401 cũ. Dashboard test/session.test.mjs đạt 6/6, tsc --noEmit đạt. Tiếp theo F02. Chờ E2E chung.

### 14/12/2026 · M4-F02 · Đạt kiểm tra ghi lỗi

GoApiClient và GoAuthenticationClient dùng chung một lần lưu được chờ trước khi công bố phiên login/register. SharedPreferencesTokenStorage.checked tại ba entry Mobile và main.dart Web kiểm cả kết quả false, thử phục hồi cache. Mở rộng session_token_storage_test và session_recovery_test. 13/13 đạt gồm kiểm token, user ID và Bearer cũ sau khi đổi tài khoản thất bại. Tiếp theo F03.

### 14/12/2026 · M4-F03 · Đạt kiểm tra thứ tự ghi

GoAuthenticationClient xếp hàng ghi và xóa, GoApiClient chờ callback lưu và kiểm phiên. Flutter 16/16 đạt. Ca ghi chậm khởi động logout rồi giải phóng lệnh ghi trước khi chờ logout, vì logout nay phải đợi hàng đợi. Kiểm cả đổi tài khoản và ghi refresh thất bại. Chưa mô phỏng lỗi đĩa trên thiết bị. Tiếp theo F04.

### 14/12/2026 · M4-F04 · Đạt kiểm tra đồng thời

GoApiClient dùng chung Future refresh cho cùng phiên, dùng token đã đổi khi 401 về muộn và chặn retry qua phiên khác. Áp dụng cho HTTP và upload. session_recovery_test, session_token_storage_test và gateway_refresh_timeout_test đạt 21/21 kể cả 401 đồng thời, đến trễ, logout xen giữa, chuyển tài khoản và lỗi tạm thời. Đang chạy xác nhận chung M4-08.

### 14/12/2026 · M4-08 · F01–F04 đạt local, BLOCKED chờ tái duyệt độc lập

Xem reviews/M4_REVIEW.md checkpoint 4 và reviews/M4_REPRO.md. Đã chặn thêm phản hồi refresh cũ đến trong lúc lưu tài khoản mới. Bản cuối Mobile 35 đạt, 10 skip, Dashboard 6/6, Identity 2/2, client Git cũ 2/2 và SQL 5/5 revoked. Web và Dashboard build và Chrome đạt. Chưa build APK. M4-ANA01 còn mở. Không thay Backend hay contract. Tiếp theo reviewer khác tác giả kiểm tra lại M4-08 trước khi mở M5.

### 14/12/2026 · M4-ANA01 · Checkpoint package

Ban đầu dart analyze tại frontend/mobile_app/packages/api_repository báo 5 lỗi, 2 cảnh báo và 155 info. Đã sửa lib/src/go_api_client.dart và test/src/api_repository_test.dart. Không thêm dependency Flutter. Dùng dart.library.io để tránh truy cập Platform.isAndroid trên Web. Hai nhánh cần JSON object dùng _requestMap với requireObject, giữ hành vi cũ ở caller khác. Sau sửa dart analyze trả 0, không còn lỗi hoặc cảnh báo, 152 info. dart test -p vm -p chrome đạt 9/9 mỗi nền tảng. Chờ đối chiếu Flutter, build và hồi quy.

### 14/12/2026 · M4-ANA01 · Đã xử lý lỗi package

api_repository còn 0 lỗi, 0 cảnh báo. dart analyze trả 0, flutter analyze mặc định trả 1 do 152 info. 18/18 ca VM và Chrome đạt. Mobile 35 đạt, 10 bỏ qua, Web debug và Mobile bundle đạt. APK giữ nguyên. Xem chi tiết tại MIGRATION_TASKS.md. M4-08 vẫn BLOCKED chờ reviewer khác tác giả, chưa chuyển M5.

### 14/12/2026 · M4-F05 · Checkpoint kiểm thử

Đã tái hiện trước sửa bằng session_recovery_test.dart và Dashboard test/session.test.mjs. Đã cập nhật GoApiClient và apiClient.ts. Dashboard 8/8 Node đạt. Đang kiểm tra hai client với fixture local. M4-08 vẫn cần reviewer khác tác giả.

### 14/12/2026 · M4-F05 · Đạt local

GoApiClient.logout chờ refresh đang chạy và ngăn refresh nền cùng phiên. Dashboard apiClient.ts chờ refresh, lấy token mới nhất trước logout. Thêm test/session_recovery_test.dart, test/integration/m4_session_test.dart và test/session.test.mjs của Dashboard. Flutter 37 đạt, 10 skip. Gateway thật nhận logout 401, refresh 200, logout 200 rồi từ chối cả hai refresh token. Dashboard 8/8, tsc, ESLint, Vite build đạt. Mobile bundle và Flutter Web build đạt. Chrome Web qua lỗi 500 và thử lại. Chrome Dashboard giữ yêu cầu biểu đồ thay vì chặn xác minh ban đầu, kiểm cả hai thứ tự và token gửi khớp. Phát hiện M4-F01b trong App.tsx, Dashboard reload 401 rồi refresh 500 làm mất cả ba mục storage do ProtectedLayout. Đang xử lý.

### 14/12/2026 · M4-F01b · Đạt local · Dashboard xác minh phiên

App.tsx ProtectedLayout trước đây xóa storage với mọi lỗi getStats. Bản mới giữ phiên khi lỗi tạm thời, chặn hiển thị nội dung quản trị và thêm nút Thử lại. apiClient.ts giữ status của lỗi HTTP và xử lý refresh 403. Dashboard test/session.test.mjs đạt 10/10. TypeScript, ESLint và Vite build đạt. Chrome tái hiện trước sửa 401 rồi 500 mất cả ba mục. Sau sửa giữ đủ ba mục, thử lại thành công qua Gateway thật. Giả lập 403 về /login, storage rỗng. Hai thứ tự M4-F05 đạt lại. Đã dừng fixture. M4-08 vẫn chờ người duyệt khác tác giả, chưa mở M5.

Kiểm tra cuối M4-F05. dart analyze hai test Flutter liên quan đạt. api_repository dart analyze mã 0, còn 151 info và không có lỗi hay cảnh báo. Test package trên VM 9/9. Xem checkpoint 5 tại reviews/M4_REVIEW.md.

### 14/12/2026 · M4-08 · Đang tái duyệt độc lập

Người dùng đã chọn agent khác tác giả để tái duyệt M4-08. Đã kiểm thêm ba phiên cùng tài khoản trên Gateway local, 1/1 đạt. SQL 6/6 hàng revoked, phiên C vẫn hoạt động sau khi A và B đăng xuất. Đã dừng fixture. Xem reviews/M4_REVIEW.md checkpoint 6. Chưa chuyển sang M5.

### 14/12/2026 · M4-08 · FAIL sau duyệt độc lập

Agent độc lập đã chạy 25/25 Flutter và 10/10 Dashboard đạt. Ca bổ sung giả lập lỗi ghi admin_refresh_token sau khi ghi admin_token tái hiện M4-F06 High. Mã băm apiClient.ts khớp bản review. Chưa kiểm nhánh này trên PostgreSQL thật. Đã mở lại riêng phần Dashboard M4-04/05, chưa sửa source trong lượt review. Tiếp tục từ M4-F06 trong MIGRATION_TASKS.md và reviews/M4_INDEPENDENT_REVIEW.md, kiểm retry và SQL rồi tái duyệt trước M5. Không làm lại các ca đã đạt ngoài phạm vi ảnh hưởng.

### 14/12/2026 · M4-F06 đã sửa · M4-08 PASS_WITH_NOTES local

- M4-04 Dashboard React trong frontend/admin_dashboard. src/services/apiClient.ts lưu cả cặp và user vào admin_session, đọc tương thích ba khóa cũ, giữ cặp mới trong RAM và thử lưu sessionStorage khi ghi localStorage lỗi. src/App.tsx, src/components/Layout.tsx và src/pages/Login.tsx cùng đọc qua helper. test/session.test.mjs bổ sung 5 ca. Không đổi Go, API hoặc DB.
- M4-05 Chrome với Gateway Go và PostgreSQL thử local. Đăng nhập hai phiên cùng tài khoản, giả lập 401 cho logout đầu và QuotaExceededError khi ghi localStorage. Refresh thật 200, UI báo lỗi, thử lại ngay hoặc reload cùng tab rồi đăng xuất đều gửi đúng Bearer và refresh mới, trả 200 và xóa khóa phiên. Refresh cũ và mới đều trả 401, phiên thứ hai vẫn refresh 200. SQL theo SHA-256 cho 4 token riêng biệt, cả 4 revoked. Đã dừng fixture.
- M4-07 Node 15/15, tsc --noEmit, ESLint 5 file và Vite build đạt, cảnh báo bundle lớn. Chrome M4-F05 cả hai thứ tự logout/refresh và M4-F01b 401 + 500 rồi retry, 403 đều đạt. Không build APK. Không chạy lại Flutter hoặc Go toàn bộ trong lần sửa riêng Dashboard.
- M4-08 [Tái duyệt độc lập](reviews/M4_INDEPENDENT_REVIEW.md) đạt có ghi chú. Khi cả hai kho trình duyệt đều không ghi được, chỉ có thể thử lại trong bộ nhớ trước khi tải lại hoặc đóng tab. Chưa xác nhận phục hồi qua tab khác.
- M5-01 đủ điều kiện bắt đầu theo M4-08 và M19-08 (05/12/2026), cả hai PASS_WITH_NOTES local. Chưa triển khai M5 trong lượt này. M21 dự kiến chỉ thay Web người dùng bằng Angular, giữ M20 Flutter và M22 React. Đã cập nhật kế hoạch, chưa triển khai Angular.
