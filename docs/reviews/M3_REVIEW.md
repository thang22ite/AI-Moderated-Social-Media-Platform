# M3-08 · Review thư viện Go dùng chung · 06/12/2026

## Checkpoint 1 · Phạm vi và đối chiếu source

Đã đối chiếu chín tài liệu trong yêu cầu với source hiện tại. M3 phụ trách NV59/NV60. Source gốc tại `F:/DoAnTotNghiep - Copy/flutter_instagram_clone/packages/database_client/lib/src/database_client.dart:1201,1524` dùng PowerSync. [Policy cũ](../../legacy_docs/database_schema_master.sql#L236) kiểm membership khi đọc và membership cùng from_id khi tạo tin. Đây là snapshot SQL. Go kiểm người đọc tại [ListMessages](../../backend/services/chat/internal/service/chat_service.go#L95) và giới hạn UPDATE theo tác giả tại [EditMessage](../../backend/services/chat/internal/repository/chat_repo.go#L578). Flutter gọi API, xử lý lỗi và retry tại [GoApiClient](../../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L873).

Identity, Post, Chat và Admin đăng ký pgx và mở pool qua core. [Nhánh Ping lỗi](../../backend/core/config/config.go#L70) đóng handle trước khi trả lỗi. Thư mục database của Identity còn test pool. Mục NV60 trong tài liệu kiểm kê mô tả thời điểm trước cleanup, trạng thái sau xóa theo [M3-06](../CLEANUP_REPORT.md#L64). Git báo backend và frontend/mobile_app nằm ngoài repository, nên chưa xác minh diff theo commit. Rà soát này do cùng trợ lý đã tham gia triển khai thực hiện. Điều kiện người duyệt khác tác giả vẫn cần xác nhận.

## Checkpoint 2 · M3-R01 · High · M3-01/02/05/07, NV59 và M15/NV47

**Lỗi phân quyền khi khóa tài khoản trong cấu hình local tắt Redis.** Đã build lại năm entry. Dùng PostgreSQL m19_init_6569bf2d0c, hai tài khoản thử mới, REDIS_HOST rỗng và HTTP qua Gateway. Sau khi PUT /api/v1/admin/users/{id}/block trả 200/20000 với blocked=true, đăng nhập mới trả 403/30005. Cùng access token có từ trước khi khóa vẫn GET /api/v1/chats/conversations và /api/v1/posts/saved thành công 200/20000. Đã mở khóa qua API, đăng nhập lại đạt 200 và trả tài khoản quản trị thử về user. Đã dừng fixture. Đây là bằng chứng truy cập endpoint bằng token cũ. Chưa đo số bản ghi riêng tư hoặc thời gian tối đa thực tế.

**Nguyên nhân và ảnh hưởng.** [NewRedisClient:27](../../backend/core/cache/redis.go#L27) trả nil khi host trống. [TokenRevocationMiddleware:82](../../backend/core/middleware/ratelimit.go#L82) cho request đi tiếp khi đó. Dòng 103 và 110 cũng chỉ từ chối nếu kiểm Redis thành công và tìm thấy khóa. [AdminRepository:264](../../backend/services/admin/internal/repository/admin_repo.go#L264) cập nhật users, profiles và thu hồi refresh trong transaction. [AdminService:58](../../backend/services/admin/internal/service/admin_service.go#L58) chỉ ghi blacklist nếu đã cấu hình Redis. [AuthMiddleware:39](../../backend/core/middleware/auth.go#L39) kiểm chữ ký và hạn JWT. Vì vậy tài khoản bị khóa vẫn dùng được các quyền của phiên cũ trên hai route đã thử. [Identity:28](../../backend/services/identity/cmd/server/main.go#L28) mặc định phát access token 15 phút. Chưa có diff để quy lỗi cho cleanup.

**Kỳ vọng và hướng sửa M3-F02.** Sau khi khóa đã commit, request bảo vệ tiếp theo của tài khoản đó phải bị từ chối 403/30005. Dùng trạng thái khóa đã commit làm căn cứ tại service có DB, kiểm cả đường đi qua Gateway và trực tiếp. Xử lý cả khi thiếu Redis, mất kết nối hoặc ghi cache thất bại. Tránh truy vấn lặp trong cùng request. Đối chiếu thời hạn cache với JWT. Test thêm refresh cũ, mở khóa, user khác, khóa đồng thời với request, login mới và WS handshake. Tách quyết định xử lý kết nối WS đang mở. Cần duyệt nếu phương án làm thay đổi kiến trúc hoặc contract.

**Giới hạn của M3-07.** Ma trận cũ đăng nhập lại sau thay đổi vai trò. Ca đó không đo hiệu lực phiên đã phát sau khi khóa. M3-07 cần bổ sung ca này trước nghiệm thu.

## Checkpoint 3 · M3-R02 · Medium · M3-01/02/03, NV60

**Lỗi cấu hình pool.** [OpenPostgresPool:55–58](../../backend/core/config/config.go#L55) ghép từng giá trị thô bằng %s vào chuỗi key=value. Dùng pgx.ParseConfig của module Identity với đúng mẫu trên và dữ liệu tổng hợp, mật khẩu một từ giữ đúng cả Password và Database. Thêm khoảng trắng giữa hai từ làm cả hai trường sai. Khi chạy entry [Identity:33–35](../../backend/services/identity/cmd/server/main.go#L33) với giá trị giả đó và fixture đã dừng, log cho thấy database trống. Lỗi kết nối của probe này do cổng đóng. Kết luận sai mapping dựa trên so sánh trực tiếp sau parse. Hai phần mật khẩu giả đều vắng trong log ca thử.

**Ảnh hưởng và kỳ vọng.** Cả bốn service gọi chung hàm này có thể thất bại khi khởi động với mật khẩu hợp lệ chứa khoảng trắng. Driver phải nhận nguyên giá trị nhập. M3-F03 cần mã hóa đúng theo cú pháp pgx, giữ interface và tham số SSL. Kiểm round-trip với khoảng trắng, dấu nháy, gạch chéo ngược, ký tự URL, tên DB và mật khẩu trống. Chạy kết nối thật với tài khoản thử có mật khẩu chứa khoảng trắng, kiểm log và hồi quy SQLSTATE 3D000. Đây là lỗi cấu hình, chưa có bằng chứng lộ mật khẩu.

## Checkpoint 4 · Kiểm thử, giới hạn và kết luận

- Chạy lại go test -count=1 với DSN thật cho core/config, core/middleware, services/identity/internal/database, services/chat/cmd/server và services/gateway/cmd/server. Cả năm package đạt. Test pool bao phủ đóng connector khi Ping lỗi, lỗi DB thiếu và mở lại thành công. Các test dùng credential đơn giản. M3-F01 và việc xóa NewDBPool có bằng chứng hồi quy cho phạm vi này.
- Đã kiểm luồng transaction khóa user, JWT, vai trò, owner và membership, response, lỗi, retry, dữ liệu cũ và đường gọi chung. Không có thay đổi UI trong lượt review. Bằng chứng Flutter 7/7 thuộc M3-07. Chưa chạy lại APK, so ảnh, race detector, benchmark truy vấn, kiểm Redis hoạt động hoặc tái tạo lỗi mạng Redis. Chưa kết luận về các trường hợp đó.
- Khi sửa, tách commit thu hồi phiên và commit mã hóa DSN để có thể hoàn tác riêng. Không cần khôi phục helper cũ cho hai lỗi này. Giữ test thất bại làm bằng chứng và chạy lại ma trận sau sửa.

**FAIL.** M3-R01 chặn nghiệm thu. M3-R02 cần sửa và xác minh. M3-08 còn mở, cần reviewer khác tác giả lặp lại hai ca sau sửa trước khi chuyển M2-01.

## 06/12/2026 · Kiểm chứng sau M3-F02 và M3-F03 · Chờ duyệt độc lập

Người triển khai chạy lại trên bản mới. R01 đã được kiểm ở 4 đường Chat/Post qua Gateway và trực tiếp khi Redis tắt, toàn bộ trả 403/30005 cho JWT cấp trước khóa. Trước đó M3-F02 đã kiểm thêm miniredis. R02 đã qua kết nối SCRAM với tài khoản tạm và mật khẩu đặc biệt, đúng current_user và current_database, sai mật khẩu bị từ chối. Đã gỡ role tạm. Chi tiết ở [sổ task](../MIGRATION_TASKS.md). Go test/vet/build đạt, 12/12 ca quyền và 7/7 ca Flutter đạt. SQL kiểm lại fixture M19 trước cleanup. Chưa có kết luận của reviewer khác tác giả. Giữ kết luận FAIL phía trên làm lịch sử lần đầu. M3-08 đang chờ tái duyệt.

## 06/12/2026 · Tái kiểm nhóm log và WebSocket · M3-R03 · High

**M3-08, M3-F04 · NV59 · Gateway và Chat.** [GoApiClient:129](../../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L129) gửi access token trong query của /ws/chat. [Gateway:40](../../backend/services/gateway/cmd/server/main.go#L40) và [Chat:58](../../backend/services/chat/cmd/server/main.go#L58) dùng gin.Default với logger mặc định. Route tương ứng ở Gateway:161 và Chat:63.

**Bằng chứng.** Trong GIN_MODE=release, GET /ws/chat với giá trị token giả duy nhất ở Gateway trả 502 khi upstream thử đóng. stdout có nguyên chuỗi giả. Test Go overlay tạm gọi newRouter của Chat với token giả trả 401, dòng log Gin in nguyên query. Hai ca cho thấy đường ghi log giữ nguyên giá trị token kể cả khi yêu cầu thất bại. Không dùng token người dùng thật trong phép thử. Chưa xác minh ai đã đọc log hay có phiên thực tế bị sử dụng trái phép.

**Ảnh hưởng và kỳ vọng.** Người có quyền đọc log có thể nhận được thông tin xác thực còn hạn. Cần giữ status, method, path và latency, loại thông tin xác thực khỏi log của cả hai service. Đề xuất lọc query khi ghi access log và rà đường log lỗi/recovery, giữ nguyên request cho xác thực và proxy. Kiểm chuỗi đánh dấu trên stdout và stderr cho 101, 401, 403 và lỗi upstream, kể cả query có tham số lặp. Xác nhận Chat vẫn nhận đúng token và test handshake hoạt động. Đây là phát hiện bảo mật của luồng hiện tại. Chưa có bằng chứng quy nguyên nhân cho thay đổi pool hay middleware vừa triển khai.

## Kết luận tái duyệt 06/12/2026 · FAIL do M3-R03

Reviewer độc lập với tác giả đã build lại năm entry và kiểm lại R01/R02 trong ngữ cảnh riêng. M3-R03 được xác minh riêng ở nhóm kiểm log trên.

- **R01 PASS.** 18/18 request trên DB bản sao fixture M19, Redis tắt. Trước khóa Chat/Post 200. Sau PUT khóa 200, JWT cũ bị từ chối 403/30005 ở Chat và Post trực tiếp và qua Gateway, upload và đăng nhập mới cũng bị từ chối. Actor khác vẫn 200. Mở khóa trả 200, JWT còn hạn và login mới hoạt động. Refresh cũ trả 401/30002 cả khi khóa và sau mở khóa. Xem [middleware](../../backend/core/middleware/ratelimit.go#L82) và [Gateway](../../backend/services/gateway/cmd/server/main.go#L209).
- **R02 PASS.** [Pool](../../backend/core/config/config.go#L54) kết nối SCRAM bằng mật khẩu có khoảng trắng hai đầu và ký tự đặc biệt. Đúng tài khoản, DB và giới hạn 25. Sai mật khẩu trả 28P01, lỗi không chứa chuỗi đánh dấu. Năm package Go đạt, gồm kiểm tra 3D000 và che mật khẩu.
- Đã dừng năm service và PostgreSQL, gỡ DB bản sao, role và file tạm của reviewer. Reviewer chưa chạy riêng Redis thật, AI, WS hoặc tải đồng thời. Không thay đổi source trong review.

Đóng M3-F02 và M3-F03 theo phạm vi local. Cần xử lý M3-F04 và tái kiểm log trước nghiệm thu M3-08.

## 06/12/2026 · Kết luận cuối M3-08 · PASS_WITH_NOTES trên local

M3-R03 đã đóng. Reviewer khác tác giả kiểm [middleware](../../backend/core/middleware/websocket_log.go), hai entry và [thứ tự gửi connected](../../backend/services/chat/internal/handler/chat_handler.go#L548). Reviewer chạy 10 lượt kiểm log, kết nối và hồi quy Gateway. Cả 50 lần kết nối liên tiếp đều có connected ở bản tin đầu, log khi panic và redirect không có ba chuỗi đánh dấu. M3-R01 và M3-R02 đã đạt tái duyệt trước đó.

Người triển khai xác nhận riêng trên năm service local với PostgreSQL. Log stdout và stderr sau khi tiến trình dừng có đủ 101/401/403 ở Gateway và Chat cùng 502 ở Gateway khi Chat tắt. Không thấy query token, JWT hay marker. Kiểm cả tham số token lặp. Kết quả và sự cố bản tin đầu trong lượt chạy đầu được ghi tại [M3-F04](../MIGRATION_TASKS.md#L1519).

Phạm vi là log ứng dụng mới trên local. Chưa kiểm tải đồng thời, proxy ngoài, log lịch sử, APK gốc hoặc Redis server thật. Lượt duyệt độc lập M3-F04 dùng test Go, ma trận endpoint với PostgreSQL do người triển khai chạy. Chưa có Git metadata để so commit. Không còn finding chặn M3 trong phạm vi đã kiểm.
