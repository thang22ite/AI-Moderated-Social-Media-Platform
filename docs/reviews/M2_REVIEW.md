# M2-08 · Review Gateway trên môi trường local

**Checkpoint 1 · 10/12/2026.** Đã đối chiếu nhiệm vụ NV57/NV59 với ARCHITECTURE, BUSINESS_LOGIC, MODULE_INVENTORY, FE_BE_RESPONSIBILITY, MIGRATION_PLAN, MIGRATION_TASKS, API_CONTRACT, MIGRATION_PROGRESS và CLEANUP_REPORT. M2-07 đã được chấp nhận theo fixture local. Reviewer của M19 tham gia với tư cách người kiểm tra riêng và xác nhận chưa triển khai M2.

| Nhóm | Bằng chứng |
|---|---|
| Định tuyến, hợp đồng và quyền | Reviewer chạy go test -count=1 -v ./... trong Gateway. TestPostRoutesProxy đạt cả bảy ca, gồm chuyển share sang Chat, giữ body và Bearer, ghi đè post_id ở query, từ chối khách và chuyển các route Post khác đúng đích. TestAccountActive đạt cả năm trạng thái. Bộ test core/middleware đạt cho auth, role và xử lý log WebSocket. GoApiClient.sharePost, registerPostRoutes và ChatHandler.SharePost giữ ranh giới FE gọi, Gateway định tuyến và Chat thực thi. |
| DB, đồng thời, UI và cleanup | M2-05 đối chiếu SQL mốc đọc và reaction sau khi mở lại, bị từ chối rồi gửi lại. M2-07 chạy lại fixture cũ và 10 ca Flutter, gồm menu hẹp và trạng thái share lỗi. Đây là bằng chứng từ các checkpoint trước. Gateway giới hạn theo IP bằng mutex ở chế độ local. Reviewer xác minh server.exe đã được xóa và hash bản sao khớp báo cáo. |
| Dự án gốc, Git và độ phủ | Bản PowerSync cũ không có Gateway Go. Các khác biệt chọn hội thoại và biểu diễn mốc đọc đã ghi ở M12/NV36 và M13/NV38. git rev-parse trong backend và frontend/mobile_app đều không tìm được repository để quy thay đổi cho commit. Chưa có phép so ảnh hai APK, số liệu tải hoặc đo hiệu năng DB trong lượt review. |

**Checkpoint 2 · Kiểm tra lỗi ở caller.** Hai ca Flutter dùng GoApiClient thật, HTTP giả lập và đồng hồ test. Request addReaction đầu nhận 401. Lần thứ nhất trì hoãn response của refresh. Lần thứ hai refresh thành công rồi trì hoãn response của POST gửi lại. Sau 16 giây giả lập, cả hai Future vẫn pending. Cả hai hoàn tất sau khi test cấp response. Đây là hai ca tái hiện hành vi hiện tại, chưa phải test xác nhận đã sửa.

## Kết luận · FAIL

**M2-R01 · Medium · M2-04, M2-08 · Caller Flutter.** [refreshTokens dòng 805](../../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L805) và [nhánh retry dòng 873](../../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L873) chờ HTTP trực tiếp. Lần gửi đầu có timeout 15 giây ở dòng 847. Hai ca ở checkpoint 2 xác minh riêng từng nhánh. Caller khi thêm reaction có thể đợi quá hạn chờ thông thường sau khi phiên hết hạn. Tác động đo được ở Future của API, chưa đo trạng thái màn hình hoặc việc ghi DB khi mất response. Mong muốn mỗi chặng kết thúc trong thời hạn hữu hạn và trả kết quả hoặc lỗi cho caller. Tái sử dụng timeout hiện có cho refresh và lần gửi lại, giữ tối đa một lần retry. Thêm hai regression test dùng đồng hồ giả, kiểm caller nhận lỗi khi hết hạn và kiểm nhánh thành công vẫn hoạt động. Reviewer độc lập đã đọc lại test cùng source và kết luận mở lại M2-04 vì acceptance criteria bao gồm xử lý lỗi và retry. Theo dõi M2-F01.

**M2-R02 · Medium · M2-02, M2-08 · Bộ đếm Redis tùy cấu hình.** [IncrWithExpire dòng 172–184](../../backend/core/cache/redis.go#L172) dùng INCR rồi EXPIRE khi count bằng 1 và bỏ qua lỗi EXPIRE. Nếu Redis thực hiện INCR nhưng không đặt được hạn, lần sau count lớn hơn 1 nên key có thể tiếp tục gây 429 sau cửa sổ. Kết luận dựa trên source. Các lượt kiểm local chạy nhánh bộ nhớ. Mong muốn bộ đếm có TTL và báo lỗi để middleware áp dụng fallback khi cần. Theo dõi M2-F02 để cập nhật key và hạn nguyên tử, kiểm thời hạn sau lần đầu, sau lỗi kết nối và sau hết cửa sổ khi chạy Redis. Phát hiện này không chặn phạm vi local tắt Redis đã duyệt.

Bằng chứng cleanup M2-06 và hồi quy fixture M2-07 vẫn có hiệu lực trong phạm vi đã ghi. Sau M2-F01, chạy lại caller với Gateway local và giao reviewer xác nhận trước khi đóng M2-08.

## Tái duyệt M2-F01 · 10/12/2026 · PASS_WITH_NOTES

Reviewer độc lập tự chạy lại hai ca trong test/gateway_refresh_timeout_test.dart và xác nhận đủ hạn chờ 15 giây ở từng chặng, tối đa một lần gửi lại. Hai ca kiểm cả response tới muộn, số request và nội dung mutation. Lượt tích hợp riêng chạy 9/9 qua bộ test timeout và hai bộ M1/M2. Gateway ghi nhận reaction 401, refresh 200 rồi gửi lại reaction 200. Reviewer đọc ca tích hợp và dùng kết quả lượt chạy này. M2-R01 đóng, M2-04 đạt trở lại. Kết luận hiện hành cho M2-08 là PASS_WITH_NOTES ở cấu hình local tắt Redis. M2-R02 theo dõi tại M2-F02 khi bật Redis. Các giới hạn đối chiếu dữ liệu và UI gốc vẫn như M2-07.

**Phân tích tĩnh.** flutter analyze --no-pub trên ba file liên quan kết thúc với mã 1, 165 chẩn đoán. Trong go_api_client.dart, analyzer không phân giải package:flutter/foundation.dart và kIsWeb, đồng thời báo nhiều lint. Hai lỗi import và kIsWeb nằm ngoài phần sửa timeout. Kết luận PASS_WITH_NOTES dựa trên kiểm thử runtime và tái duyệt của reviewer. Chưa chạy build APK.

### 13/12/2026 · M2-F02 đã sửa, đạt kiểm thử local

Đã cập nhật IncrWithExpire và thêm test cache, middleware. Miniredis đạt ca TTL, sửa khóa cũ và đếm đồng thời. Test mất phản hồi và fallback đạt. Test, vet, build core và Gateway đạt. Docker engine chưa chạy nên xác nhận Redis thật còn mở. Xem MIGRATION_TASKS.md mục M2-F02. Phạm vi local tắt Redis tiếp tục theo M4-01.
