# Danh mục task migration

**Tệp theo giai đoạn.** Với task 01, lấy handler/service/repository, worker hoặc migration trong phiếu NV. Task 02 dùng bộ thử của service hoặc fixture cô lập. Task 03 cập nhật bản contract và mẫu payload. Task 04 dùng adapter và màn hình FE trong phiếu, hoặc gọi nội bộ với module nền. Task 05 và 07 dùng kịch bản thao tác đã ghi, có thể mở rộng [test_e2e.py](../test_e2e.py) cho những luồng đi qua Gateway. Task 06 chỉ đụng tới nhánh đã được duyệt loại bỏ. Task 08 lưu biên bản review và bằng chứng vào nhật ký. Các task kiểm chứng có thể hoàn thành chỉ bằng kết quả quan sát và tài liệu.

Mỗi module có tám task tuần tự. Mỗi mã NV bên dưới task là một ca có thể triển khai hoặc chạy riêng, ví dụ M11-01/NV29. Phiếu NV cung cấp danh sách file, API, tiêu chí và test cụ thể cho mã đó. Mục dùng chung có một module chủ trì, các module khác chỉ kiểm phần tích hợp của mình. Đường dẫn legacy là tài liệu đối chứng. Với KEEP hoặc task chỉ kiểm thử, đường dẫn là đối tượng kiểm tra. Chỉ sửa các file của tầng đang xử lý nếu cần thay đổi đã duyệt.

**Phạm vi mỗi task.** Ưu tiên, file, API, nguy cơ và rollback của module cùng phiếu NV áp dụng cho từng task trong bảng. Với task kiểm chứng thất bại, giữ bằng chứng trên fixture, dừng phát hành và quay về checkpoint trước. Chỉ dùng kế hoạch rollback triển khai nếu đã có thay đổi thực tế. Không chạy kiểm thử ghi trên dữ liệu sản xuất.

<a id="m1"></a>

## M1 · Hạ tầng, cấu hình và kiểm thử tích hợp

**P0.** Khởi động stack thử, ghi phiên bản và hợp đồng đang dùng. Phụ thuộc đầu vào Bộ tài liệu đã đối chiếu và fixture tách biệt. File đầu mối `docker-compose.yml:20` · `backend/Makefile:7` · `test_e2e.py:55`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Compose, Makefile và test_e2e.py thuộc tầng triển khai/kiểm thử. Flutter chỉ cần base URL. Khởi tạo sai schema/volume làm kết quả test thiếu tin cậy.
- **Rollback triển khai.** Quay về image và cấu hình Compose trước đợt, dùng lại volume đã sao lưu.
- **DB.** So init SQL với Goose trên hai DB thử độc lập, lưu catalog và số hàng trước mọi đề xuất DDL.
- **API và các consumer.** [Contract M1](API_CONTRACT.md#m1).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M1-01 | R01 đã sửa ở Backend | Bộ tài liệu đã đối chiếu và fixture tách biệt | Hoàn thành phần server đã duyệt của NV57, NV58. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M1-02 | Regression R01 đạt trên PostgreSQL | M1-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M1-03 | Đã kiểm contract hiện tại và đối chiếu fixture F04 | M1-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M1-04 | R02/R03 đạt với caller hiện tại | M1-03 | Caller Flutter hiện tại dùng đúng contract công khai của NV57. NV58 kiểm kết nối tới schema thử. | SharePost lấy người theo dõi qua Identity, cho chọn người nhận rồi gửi qua Gateway. ChatPage đọc tin và thao tác reaction theo route hiện hành. |
| M1-05 | Đã kiểm lại sau R01–R03 | M1-04 | NV57 đi qua màn hình thật tới Gateway, Go và PostgreSQL. NV58 dùng DB thử khởi tạo bằng init SQL. | Suite M1 Flutter 11/11 sau F03. Share ghi đúng bài, read lưu đúng mốc và reaction thêm/xóa được kiểm sau khi mở lại. |
| M1-06 | Dọn code dư thừa · N/A | M1-05 | Rà lại sau khi E2E M1 đạt. Không có file, symbol hoặc dependency đủ điều kiện đề nghị xóa trong M1. | 0 mục SAFE_TO_REMOVE. Xem [báo cáo cleanup](CLEANUP_REPORT.md). |
| M1-07 | Regression R05 đã đạt | M1-06 N/A | Chấp nhận fixture tái tạo để so hành vi trong phạm vi M1. Khác biệt NV36/NV38 đã chuyển đúng module. Đối soát lịch sử chưa kiểm chứng. | Flutter 11/11 ở checkpoint F03; F04 chạy lại SQL PowerSync và test Chat/PostgreSQL có nhóm ba thành viên. |
| M1-08 | Hoàn thành · PASS_WITH_NOTES · 03/12/2026 | M1-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV57 · Khởi động Gateway và Chat, định tuyến share/read/reaction · COMPLETE_BE.** Chủ trì nghiệp vụ. Gateway và Chat đảm bảo route đăng ký được, forward đúng đích. Flutter dùng contract công khai.

- **File và symbol.** [gateway/cmd/server/main.go:149](../backend/services/gateway/cmd/server/main.go#L149) `main` · [gateway/cmd/server/main.go:159](../backend/services/gateway/cmd/server/main.go#L159) `main` · [chat/cmd/server/main.go:74](../backend/services/chat/cmd/server/main.go#L74) `main` · [chat/cmd/server/main.go:75](../backend/services/chat/cmd/server/main.go#L75) `main` · [test_e2e.py:55](../test_e2e.py#L55) `main`
- **API.** Dùng GET /health và các route share/read/reactions hiện có.
- **Nghiệm thu.** Hai tiến trình phải dựng hết router và phân phối đúng request. Đây là điều kiện chạy của hệ mới, chưa có Gateway cũ tương ứng. Mức cao phản ánh tác động tiềm tàng nếu khởi động lỗi. 
- **Test case.** Khởi động trên cấu hình thử tách biệt, lưu log trước/sau khi listen. Kiểm health rồi đối chiếu route đích của share, read và reaction.
- **Phụ thuộc và điểm dễ lỗi.** Gin, Gateway, Chat, Compose, test_e2e.py. Có hai cặp route POST dùng wildcard chồng lấn ở Gateway và Chat. Nếu Gin từ chối khi dựng cây route, các handler phía sau chưa thể phục vụ. Chưa có log khởi động tái xác nhận.

**NV58 · Khởi tạo schema, migration và trigger · KEEP_BE.** M19 chủ trì nghiệp vụ. M1 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. SQL/migrations và trigger thuộc vận hành DB. Flutter không tham gia khởi tạo schema.

- **File và symbol.** [docker-compose.yml:31](../docker-compose.yml#L31) · [Makefile:7](../backend/Makefile#L7) · [database_schema_complete.sql:457](../database_schema_complete.sql#L457) `public.update_updated_at_column` · [00001_identity_schema.sql:71](../backend/migrations/00001_identity_schema.sql#L71) `update_users_updated_at`
- **API.** Không cần API. Kiểm hai cách dựng schema độc lập.
- **Nghiệm thu.** Hai cách dựng DB cần cho schema tương thích và bảo toàn dữ liệu cũ trong phạm vi cam kết. 
- **Test case.** So catalog từ hai DB thử rỗng độc lập, gồm bảng, FK, unique và trigger. Lấy đối soát số hàng/quan hệ từ đợt migration thực tế.
- **Phụ thuộc và điểm dễ lỗi.** PostgreSQL, Goose, volume, các service Go. Có init SQL, bốn migration Goose và trigger cập nhật thời gian. Compose khởi tạo volume mới theo init SQL. Thiếu bằng chứng nạp dữ liệu nghiệp vụ từ Supabase và đối soát volume đang dùng.

<a id="m19"></a>

## M19 · PostgreSQL, migration và chính sách cũ

**P0.** Chốt schema và quyền hiệu lực. Phụ thuộc đầu vào M1-08. File đầu mối `database_schema_complete.sql:61` · `legacy_docs/database_schema_master.sql:15`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** PostgreSQL giữ FK, unique và transaction. Go kiểm actor trước ghi. DDL khai báo có thể khác schema đang áp dụng.
- **Rollback triển khai.** Phục hồi bản sao sang DB riêng rồi đối soát trước khi đổi kết nối.
- **DB.** Đối chiếu 23 bảng, FK, trigger và quyền tại deployment. Xin bản dump cấu trúc đã ẩn thông tin nhạy cảm.
- **API và các consumer.** [Contract M19](API_CONTRACT.md#m19).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M19-01 | Hoàn thành phần Backend local trên fixture · Giữ 6 bảng NV62 | M1-08 | Hoàn thành phần server đã duyệt của NV58, NV59, NV62. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M19-02 | Đạt trên init SQL và Goose v4 · 04/12/2026 | M19-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M19-03 | Đạt contract nội bộ và Chat v1 trên hai schema local | M19-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M19-04 | Đạt kết nối repository Flutter qua Go trên hai schema local | M19-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M19-05 | Đạt E2E và đối soát SQL trên hai schema local | M19-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M19-06 | Đã rà · N/A · 0 mục SAFE_TO_REMOVE | M19-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M19-07 | Đạt theo tiêu chí local đã thống nhất · 05/12/2026 | M19-06 | Dùng fixture đã lưu và truy vấn PowerSync gốc để nghiệm thu hành vi M19. UI của APK cũ và dữ liệu trước migration chưa xác minh. | Flutter 7/7 trên từng schema, đối soát ID/mốc đọc sau khởi động lại, chạy lại SQL PowerSync trên SQLite. |
| M19-08 | Hoàn thành · PASS_WITH_NOTES · 05/12/2026 | M19-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV58 · Khởi tạo schema, migration và trigger · KEEP_BE.** Chủ trì nghiệp vụ. SQL/migrations và trigger thuộc vận hành DB. Flutter không tham gia khởi tạo schema.

- **File và symbol.** [docker-compose.yml:31](../docker-compose.yml#L31) · [Makefile:7](../backend/Makefile#L7) · [database_schema_complete.sql:457](../database_schema_complete.sql#L457) `public.update_updated_at_column` · [00001_identity_schema.sql:71](../backend/migrations/00001_identity_schema.sql#L71) `update_users_updated_at`
- **API.** Không cần API. Kiểm hai cách dựng schema độc lập.
- **Nghiệm thu.** Hai cách dựng DB cần cho schema tương thích và bảo toàn dữ liệu cũ trong phạm vi cam kết. 
- **Test case.** So catalog từ hai DB thử rỗng độc lập, gồm bảng, FK, unique và trigger. Lấy đối soát số hàng/quan hệ từ đợt migration thực tế.
- **Phụ thuộc và điểm dễ lỗi.** PostgreSQL, Goose, volume, các service Go. Có init SQL, bốn migration Goose và trigger cập nhật thời gian. Compose khởi tạo volume mới theo init SQL. Thiếu bằng chứng nạp dữ liệu nghiệp vụ từ Supabase và đối soát volume đang dùng.

**NV59 · Quyền theo vai trò, owner và membership · KEEP_BE.** M3 chủ trì nghiệp vụ. M19 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Middleware và repository quyết định quyền đối với tài nguyên. FE chỉ ẩn action.

- **File và symbol.** [database_schema_master.sql:15](../legacy_docs/database_schema_master.sql#L15) `public.is_conversation_participant` · [database.spl:264](../legacy_docs/database.spl#L264) · [auth.go:22](../backend/core/middleware/auth.go#L22) `AuthMiddleware` · [auth.go:79](../backend/core/middleware/auth.go#L79) `RequireAdmin` · [chat_repo.go:451](../backend/services/chat/internal/repository/chat_repo.go#L451) `ChatRepository.IsParticipant`
- **API.** Tái sử dụng middleware JWT/role và SQL theo owner/membership tại từng API.
- **Nghiệm thu.** Xác định bộ quyền hiệu lực của đúng release, duyệt riêng thay đổi quyền đọc/ghi theo tài nguyên. 
- **Test case.** Lấy danh sách policy hiệu lực đã bỏ thông tin nhạy cảm. So ma trận khách/chủ/thành viên/người ngoài/admin với handler và kết quả fixture được phép.
- **Phụ thuộc và điểm dễ lỗi.** PostgreSQL, core middleware, Identity, Post, Chat, Admin. RLS theo auth.uid trong DDL cũ, một số policy snapshot cho quyền rộng hơn. Go dùng JWT, middleware và SQL theo caller. Chưa biết tổ hợp policy chạy thực tế.

**NV62 · Bảng SQL có DDL nhưng thiếu đường ghi/đọc · NEED_REVIEW.** M24 chủ trì nghiệp vụ. M19 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Bảng thiếu reader/writer trong Go có thể còn consumer ngoài app. Quyết định thuộc chủ dữ liệu.

- **File và symbol.** [00002_post_schema.sql:114](../backend/migrations/00002_post_schema.sql#L114) `story_interactions` · [00003_chat_schema.sql:88](../backend/migrations/00003_chat_schema.sql#L88) `attachments` · [media_moderator.py:12](../legacy_docs/legacy_ai/media_moderator.py#L12) `_save_media_result` · [chat_repo.go:273](../backend/services/chat/internal/repository/chat_repo.go#L273) `ChatRepository.CreateMessage` · [00003_chat_schema.sql:105](../backend/migrations/00003_chat_schema.sql#L105) `calls` · [00002_post_schema.sql:125](../backend/migrations/00002_post_schema.sql#L125) `media_moderation_results` · [00002_post_schema.sql:30](../backend/migrations/00002_post_schema.sql#L30) `videos` · [00002_post_schema.sql:42](../backend/migrations/00002_post_schema.sql#L42) `images`
- **API.** Không mở CRUD tự động chỉ vì đã có bảng.
- **Nghiệm thu.** Từng bảng cần xác định writer, reader, chủ sở hữu dữ liệu và chính sách lưu. Chưa đủ căn cứ xóa bảng hoặc dữ liệu. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Đối chiếu đủ từng tên bảng với SQL động/tĩnh, FK, danh mục job, thống kê truy cập và dữ liệu cũ được phép xem.
- **Phụ thuộc và điểm dễ lỗi.** PostgreSQL, Goose, backup, BI/worker nếu có. Có DDL cho story_interactions, images/videos, attachments, calls và media_moderation_results. Mã ứng dụng hiện lưu một phần dữ liệu vào posts/media hoặc messages. Job ngoài repo có thể vẫn dùng bảng.

<a id="m3"></a>

## M3 · Thư viện Go dùng chung

**P0.** Giữ cơ chế pool, JWT và mã lỗi dùng chung. Phụ thuộc đầu vào M1-08, M19-08. File đầu mối `backend/core/config/config.go:32` · `backend/core/middleware/auth.go:22` · `backend/core/moderation/moderation.go:64`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** core/config, middleware và moderation cung cấp cơ chế chung cho service Go. Thay helper chung ảnh hưởng mọi service nhập core.
- **Rollback triển khai.** Ghim lại phiên bản core cùng các service đã build tương thích.
- **DB.** Không cần DDL cho kiểm tra caller của NewDBPool.
- **API và các consumer.** [Contract M3](API_CONTRACT.md#m3).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M3-01 | Đạt phần Backend local · giữ middleware/pool hiện hữu | M1-08, M19-08 | Hoàn thành phần server đã duyệt của NV59, NV60. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M3-02 | Kiểm thử Backend | M3-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M3-03 | Xác nhận API contract | M3-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M3-04 | Kết nối Frontend | M3-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M3-05 | Kiểm thử end-to-end | M3-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M3-06 | Dọn code dư thừa | M3-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M3-07 | Kiểm thử regression | M3-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M3-08 | Independent review | M3-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV59 · Quyền theo vai trò, owner và membership · KEEP_BE.** Chủ trì nghiệp vụ. Middleware và repository quyết định quyền đối với tài nguyên. FE chỉ ẩn action.

- **File và symbol.** [database_schema_master.sql:15](../legacy_docs/database_schema_master.sql#L15) `public.is_conversation_participant` · [database.spl:264](../legacy_docs/database.spl#L264) · [auth.go:22](../backend/core/middleware/auth.go#L22) `AuthMiddleware` · [auth.go:79](../backend/core/middleware/auth.go#L79) `RequireAdmin` · [chat_repo.go:451](../backend/services/chat/internal/repository/chat_repo.go#L451) `ChatRepository.IsParticipant`
- **API.** Tái sử dụng middleware JWT/role và SQL theo owner/membership tại từng API.
- **Nghiệm thu.** Xác định bộ quyền hiệu lực của đúng release, duyệt riêng thay đổi quyền đọc/ghi theo tài nguyên. 
- **Test case.** Lấy danh sách policy hiệu lực đã bỏ thông tin nhạy cảm. So ma trận khách/chủ/thành viên/người ngoài/admin với handler và kết quả fixture được phép.
- **Phụ thuộc và điểm dễ lỗi.** PostgreSQL, core middleware, Identity, Post, Chat, Admin. RLS theo auth.uid trong DDL cũ, một số policy snapshot cho quyền rộng hơn. Go dùng JWT, middleware và SQL theo caller. Chưa biết tổ hợp policy chạy thực tế.

**NV60 · Khởi tạo pool PostgreSQL riêng trong Identity · NEED_REVIEW.** Chủ trì nghiệp vụ. NewDBPool chưa có caller trong app. Xác minh consumers ngoài workspace trước khi đề xuất xóa.

- **File và symbol.** [db.go:12](../backend/services/identity/internal/database/db.go#L12) `NewDBPool` · [config.go:54](../backend/core/config/config.go#L54) `OpenPostgresPool` · [identity/cmd/server/main.go:33](../backend/services/identity/cmd/server/main.go#L33) `main`
- **API.** Không cần API. Entry dùng core.OpenPostgresPool.
- **Nghiệm thu.** Giữ một đường khởi tạo rõ ràng. Chỉ kết luận bỏ được sau khi xác minh consumer, build tag và test ngoài repo. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Tra toàn bộ reference NewDBPool, import package database, các entry, CI và công cụ triển khai ngoài workspace.
- **Phụ thuộc và điểm dễ lỗi.** Identity, core/config, pgx, go.work. Entry Identity dùng core.OpenPostgresPool. Chưa tìm thấy lời gọi NewDBPool trong module đang biên dịch.

<a id="m2"></a>

## M2 · Gateway, định tuyến và giới hạn tần suất

**P0.** Tách xung đột đăng ký trong router, giữ nguyên URL công khai. Phụ thuộc đầu vào M1-08, M3-08. File đầu mối `backend/services/gateway/cmd/server/main.go:41`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Gateway chịu reverse proxy, giới hạn tần suất, nhận upload và định tuyến WS. Sai định tuyến có thể chặn nhiều dịch vụ cùng lúc.
- **Rollback triển khai.** Khôi phục cấu hình proxy đã xác nhận khởi động và chuyển traffic về bản hoạt động.
- **DB.** Không cần DDL cho định tuyến.
- **API và các consumer.** [Contract M2](API_CONTRACT.md#m2).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M2-01 | Đạt Backend local · 08/12/2026 | M1-08, M3-08 | Hoàn thành phần server đã duyệt của NV57, NV59. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M2-02 | Đạt kiểm thử Backend local · 08/12/2026 | M2-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M2-03 | Đạt contract v1 local · 08/12/2026 | M2-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M2-04 | Đạt sau M2-F01 · 10/12/2026 | M2-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M2-05 | Đạt E2E local · 10/12/2026 | M2-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M2-06 | Đạt cleanup local · 10/12/2026 | M2-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M2-07 | Đạt theo fixture local đã chấp nhận · 10/12/2026 | M2-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M2-08 | PASS_WITH_NOTES · local tắt Redis · 10/12/2026 | M2-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV57 · Khởi động Gateway và Chat, định tuyến share/read/reaction · COMPLETE_BE.** M1 chủ trì nghiệp vụ. M2 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Gateway và Chat đảm bảo route đăng ký được, forward đúng đích. Flutter dùng contract công khai.

- **File và symbol.** [gateway/cmd/server/main.go:152](../backend/services/gateway/cmd/server/main.go#L152) `main` · [gateway/cmd/server/main.go:238](../backend/services/gateway/cmd/server/main.go#L238) `registerPostRoutes` · [chat/cmd/server/main.go:84](../backend/services/chat/cmd/server/main.go#L84) `newRouter` · [chat/cmd/server/main.go:94](../backend/services/chat/cmd/server/main.go#L94) `newRouter` · [test_e2e.py:55](../test_e2e.py#L55) `main`
- **API.** Dùng GET /health và các route share/read/reactions hiện có.
- **Nghiệm thu.** Hai tiến trình phải dựng hết router và phân phối đúng request. Đây là điều kiện chạy của hệ mới, chưa có Gateway cũ tương ứng. Mức cao phản ánh tác động tiềm tàng nếu khởi động lỗi. 
- **Test case.** Khởi động trên cấu hình thử tách biệt, lưu log trước/sau khi listen. Kiểm health rồi đối chiếu route đích của share, read và reaction.
- **Phụ thuộc và điểm dễ lỗi.** Gin, Gateway, Chat, Compose, test_e2e.py. M1 đã xử lý hai cặp wildcard. M2-01 xác nhận lại bằng log khởi động và request thật ngày 08/12/2026.

**NV59 · Quyền theo vai trò, owner và membership · KEEP_BE.** M3 chủ trì nghiệp vụ. M2 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Middleware và repository quyết định quyền đối với tài nguyên. FE chỉ ẩn action.

- **File và symbol.** [database_schema_master.sql:15](../legacy_docs/database_schema_master.sql#L15) `public.is_conversation_participant` · [database.spl:264](../legacy_docs/database.spl#L264) · [auth.go:22](../backend/core/middleware/auth.go#L22) `AuthMiddleware` · [auth.go:79](../backend/core/middleware/auth.go#L79) `RequireAdmin` · [chat_repo.go:451](../backend/services/chat/internal/repository/chat_repo.go#L451) `ChatRepository.IsParticipant`
- **API.** Tái sử dụng middleware JWT/role và SQL theo owner/membership tại từng API.
- **Nghiệm thu.** Xác định bộ quyền hiệu lực của đúng release, duyệt riêng thay đổi quyền đọc/ghi theo tài nguyên. 
- **Test case.** Lấy danh sách policy hiệu lực đã bỏ thông tin nhạy cảm. So ma trận khách/chủ/thành viên/người ngoài/admin với handler và kết quả fixture được phép.
- **Phụ thuộc và điểm dễ lỗi.** PostgreSQL, core middleware, Identity, Post, Chat, Admin. RLS theo auth.uid trong DDL cũ, một số policy snapshot cho quyền rộng hơn. Go dùng JWT, middleware và SQL theo caller. Chưa biết tổ hợp policy chạy thực tế.

<a id="m4"></a>

## M4 · Phiên, tài khoản và xác thực

**P0.** Giữ phiên hiện có, chốt yêu cầu phục hồi và provider. Phụ thuộc đầu vào M2-08, M3-08, M19-08. File đầu mối `backend/services/identity/internal/service/auth_service.go:57`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Flutter quản form và token storage, Identity xác thực credential, cấp và thu hồi phiên. Có thể làm mất phiên hiện hữu hoặc liên kết sai danh tính.
- **Rollback triển khai.** Ngừng phát challenge mới, giữ đường đăng nhập hiện có và các token đã cấp hợp lệ.
- **DB.** refresh_tokens đã có. Nếu chấp nhận OTP/provider, thiết kế nơi lưu challenge có hạn và liên kết danh tính trước khi xin duyệt.
- **API và các consumer.** [Contract M4](API_CONTRACT.md#m4).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M4-01 | Đạt Backend local · NV05 và NV09 · 13/12/2026 | M2-08, M3-08, M19-08 | Phạm vi đã duyệt gồm NV05 và NV09. NV06–08 DEFERRED. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M4-02 | Đạt Backend local · 13/12/2026 | M4-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M4-03 | Đã xác nhận contract Backend · hai sai lệch client chuyển M4-04 | M4-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M4-04 | Đạt · Dashboard M4-F06 đã sửa · giữ kết quả Flutter | M4-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M4-05 | Đạt · Chrome + Go + SQL M4-F06 · giữ kết quả Mobile và Web | M4-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M4-06 | Đã duyệt và thực hiện M4-C01 · kiểm thử phiên local đạt · xem M4-ANA01 | M4-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M4-07 | Đạt theo phạm vi local được duyệt ngày 14/12/2026 | M4-06 | Dùng fixture M4-05, client trước cleanup và adapter gốc giả lập theo quyết định nghiệm thu local. | Xem bằng chứng M4-07 và docs/evidence/M4-07. Không xác nhận chuyển phiên Supabase thật hoặc tương đương APK cũ. |
| M4-08 | PASS_WITH_NOTES · tái duyệt sau M4-F06 · phạm vi local | M4-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV05 · Đăng ký và đăng nhập bằng email/mật khẩu · KEEP_BE.** Chủ trì nghiệp vụ. Identity tạo danh tính, kiểm mật khẩu và cấp phiên. Flutter chỉ thu form và lưu phiên.

- **File và symbol.** [supabase_authentication_client.dart:42](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L42) `SupabaseAuthenticationClient.logInWithPassword` · [auth_service.go:57](../backend/services/identity/internal/service/auth_service.go#L57) `AuthService.Register` · [identity_repo.go:46](../backend/services/identity/internal/repository/identity_repo.go#L46) `IdentityRepository.CreateUserWithProfile` · [supabase_authentication_client.dart:121](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L121) `SupabaseAuthenticationClient.signUpWithPassword` · [auth_service.go:103](../backend/services/identity/internal/service/auth_service.go#L103) `AuthService.Login`
- **API.** POST /auth/register và /auth/login.
- **Nghiệm thu.** Giữ khả năng tạo tài khoản bằng email, nhận danh tính và đăng nhập lại bằng mật khẩu. Độ tương đương toàn bộ provider được xét riêng. 
- **Test case.** Đăng ký email mới, thoát và đăng nhập lại. Kiểm cùng user ID, từ chối mật khẩu sai và email đã dùng.
- **Phụ thuộc và điểm dễ lỗi.** Identity, bcrypt, PostgreSQL, GoAuthenticationClient. Adapter cũ hỗ trợ email/password. Identity hiện tạo user+profile, kiểm mật khẩu, cấp phiên; Flutter có caller cho cả hai thao tác.

**NV06 · Đăng nhập/đăng ký bằng số điện thoại · DEFERRED.** Chủ trì nghiệp vụ. Nếu giữ phone, FE nhập số/mã, Identity xác minh danh tính và liên kết account.

- **File và symbol.** [supabase_authentication_client.dart:42](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L42) `SupabaseAuthenticationClient.logInWithPassword` · [go_authentication_client.dart:75](../frontend/mobile_app/packages/authentication_client/go_authentication_client/lib/src/go_authentication_client.dart#L75) `GoAuthenticationClient.logInWithPassword` · [auth_handler.go:27](../backend/services/identity/internal/handler/auth_handler.go#L27) `RegisterRequest`
- **API.** Đề xuất challenge/verify số điện thoại sau quyết định phạm vi.
- **Nghiệm thu.** Hỗ trợ danh tính bằng phone nếu đây vẫn là phương thức sản phẩm cam kết. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Truy từ form tới handler bằng phone không có email. So kết quả và ID với provider cũ.
- **Phụ thuộc và điểm dễ lỗi.** Identity, provider xác minh, models Dart. SDK cũ nhận phone; adapter mới gửi email hoặc chuỗi rỗng, handler bắt email.

**NV07 · Google và GitHub OAuth · DEFERRED.** Chủ trì nghiệp vụ. Nếu giữ OAuth, Flutter khởi chạy provider, Identity xác minh kết quả và cấp phiên nội bộ.

- **File và symbol.** [supabase_authentication_client.dart:70](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L70) `SupabaseAuthenticationClient.logInWithGoogle` · [supabase_authentication_client.dart:105](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L105) `SupabaseAuthenticationClient.logInWithGithub` · [identity/cmd/server/main.go:54](../backend/services/identity/cmd/server/main.go#L54) `main`
- **API.** Đề xuất API trao đổi credential/callback cho Google và GitHub.
- **Nghiệm thu.** Mỗi provider còn trong phạm vi phải cấp phiên đúng user, xử lý hủy và callback đúng nền tảng. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Đối chiếu từng provider ở callback thành công, hủy và thiếu token. Kiểm có ánh xạ vào account hiện hữu.
- **Phụ thuộc và điểm dễ lỗi.** Identity, provider Google/GitHub, redirect Flutter. Cũ đổi Google ID token và mở GitHub OAuth có callback. Router hiện chỉ có bốn thao tác mật khẩu/phiên.

**NV08 · Reset bằng email và recovery OTP · DEFERRED.** Chủ trì nghiệp vụ. Identity phụ trách vòng đời recovery, hết hạn và đổi mật khẩu. FE nhập mã và phản hồi lỗi.

- **File và symbol.** [supabase_authentication_client.dart:152](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L152) `SupabaseAuthenticationClient.sendPasswordResetEmail` · [supabase_authentication_client.dart:170](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L170) `SupabaseAuthenticationClient.resetPassword` · [identity/cmd/server/main.go:54](../backend/services/identity/cmd/server/main.go#L54) `main`
- **API.** Đề xuất request-reset và confirm-reset trong /auth.
- **Nghiệm thu.** Khôi phục mật khẩu sau khi chứng minh quyền sử dụng địa chỉ email. 
- **Test case.** Truy đủ ba bước. Kiểm OTP hợp lệ/hết hạn và mật khẩu cũ sau khi đổi.
- **Phụ thuộc và điểm dễ lỗi.** Identity, provider email, màn hình recovery. Cũ gửi thư, xác minh OTP rồi đổi password. Không có route tương ứng trong Identity.

**NV09 · Làm mới và kết thúc phiên · COMPLETE_BE.** Chủ trì nghiệp vụ. Identity và Redis/SQL quyết định rotation và thu hồi. Flutter giữ trách nhiệm dọn phiên local.

- **File và symbol.** [powersync_repository.dart:41](../legacy_docs/legacy_packages/powersync_repository/lib/src/powersync_repository.dart#L41) `SupabaseConnector.fetchCredentials` · [supabase_authentication_client.dart:191](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L191) `SupabaseAuthenticationClient.logOut` · [identity_repo.go:197](../backend/services/identity/internal/repository/identity_repo.go#L197) `IdentityRepository.RotateRefreshToken` · [auth_handler.go:133](../backend/services/identity/internal/handler/auth_handler.go#L133) `AuthHandler.Logout`
- **API.** Tái sử dụng POST /auth/refresh và /auth/logout, bổ sung ngữ nghĩa lỗi thu hồi.
- **Nghiệm thu.** Giữ phiên hợp lệ qua refresh và kết thúc các phiên liên quan theo contract đã chọn. Làm rõ cam kết logout khi kho thu hồi lỗi. 
- **Test case.** Theo dấu refresh cũ sau rotation và sau logout. Đối chiếu trạng thái client, SQL và thời hạn blacklist khi kho lỗi.
- **Phụ thuộc và điểm dễ lỗi.** PostgreSQL, Redis, token storage, OAuth. Cũ refresh session, logout đồng thời dọn DB offline và phiên provider. Go có rotation trong transaction; logout trả 500/90001 khi thu hồi SQL hoặc ghi blacklist Redis đã cấu hình thất bại.

<a id="m5"></a>

## M5 · Hồ sơ, tìm người và quan hệ theo dõi

**P1.** Chốt quyền chủ và giới hạn username với hai form. Phụ thuộc đầu vào M4-08, M19-08. File đầu mối `backend/services/identity/internal/repository/identity_repo.go:272`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Flutter hiển thị hồ sơ và theo dõi, Identity quyết định quyền và quan hệ. Mở rộng quyền hoặc làm đổi tập hồ sơ hiển thị.
- **Rollback triển khai.** Quay về validator đã duyệt và API profile trước đợt. Không xóa profile/dữ liệu để rollback.
- **DB.** Kiểm username cũ vượt giới hạn đề xuất, unique và FK trước khi cân nhắc đổi constraint hoặc xóa hồ sơ.
- **API và các consumer.** [Contract M5](API_CONTRACT.md#m5).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M5-01 | Hoàn thiện Backend | M4-08, M19-08 | Hoàn thành phần server đã duyệt của NV10, NV11, NV12, NV13, NV14, NV15. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M5-02 | Kiểm thử Backend | M5-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M5-03 | Xác nhận API contract | M5-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M5-04 | Kết nối Frontend | M5-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M5-05 | Kiểm thử end-to-end | M5-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M5-06 | Dọn code dư thừa | M5-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M5-07 | Kiểm thử regression | M5-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M5-08 | Independent review | M5-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV10 · Chỉ chủ sửa hồ sơ · KEEP_BE.** Chủ trì nghiệp vụ. Identity dùng caller để quyết định profile được sửa. Flutter giữ form và preview avatar.

- **File và symbol.** [database.spl:272](../legacy_docs/database.spl#L272) · [auth_service.go:224](../backend/services/identity/internal/service/auth_service.go#L224) `AuthService.UpdateProfile` · [identity_repo.go:158](../backend/services/identity/internal/repository/identity_repo.go#L158) `IdentityRepository.UpdateProfile`
- **API.** PUT /users/me.
- **Nghiệm thu.** Giữ quyền sửa trường hồ sơ đã hỗ trợ của chính người đăng nhập. 
- **Test case.** Sửa hồ sơ A và đọc lại cả A/B. Đối chiếu ID đích từ claims với hàng thay đổi.
- **Phụ thuộc và điểm dễ lỗi.** Identity, profiles, upload avatar. Policy cũ gắn update với owner; route /me hiện lấy ID từ claims và ghi đúng profile.

**NV11 · Hợp đồng username · KEEP_BOTH.** Chủ trì nghiệp vụ. Flutter kiểm nhanh trước submit, Go kiểm ràng buộc khi ghi. Thống nhất min/max và ký tự áp dụng khi đăng ký và sửa.

- **File và symbol.** [schema_extracted.txt:6](../legacy_docs/schema_extracted.txt#L6) · [username.dart:17](../frontend/mobile_app/packages/form_fields/lib/src/username.dart#L17) `Username` · [signup_page.dart:175](../frontend/web_app/lib/src/auth/view/signup_page.dart#L175) `_SignUpPageState.build` · [auth_handler.go:27](../backend/services/identity/internal/handler/auth_handler.go#L27) `RegisterRequest` · [database_schema_complete.sql:75](../database_schema_complete.sql#L75) `public.profiles`
- **API.** POST /auth/register và PUT /users/me.
- **Nghiệm thu.** Chốt contract thống nhất, gồm dữ liệu cũ và giới hạn mới nếu chủ đích mở rộng. Server thi hành, FE phản hồi sớm. 
- **Test case.** Đối chiếu tên dài 2, 3, 16, 17, 30, 31 ký tự tại form, register, update và DB.
- **Phụ thuộc và điểm dễ lỗi.** Mobile Formz, Web validator, Identity, profiles. Schema cũ giới hạn 3–16; hai form vẫn áp regex 3–16. Go và DDL mới cho 3–30. Cùng một username có thể được API nhận nhưng form từ chối.

**NV12 · Đọc hồ sơ và phạm vi hiển thị · KEEP_BE.** Chủ trì nghiệp vụ. Identity lọc dữ liệu trả theo người xem. FE render đúng trường API cho phép.

- **File và symbol.** [database.spl:270](../legacy_docs/database.spl#L270) · [auth_service.go:181](../backend/services/identity/internal/service/auth_service.go#L181) `AuthService.GetProfile`
- **API.** GET /users/:id. Xác nhận chính sách với bản triển khai cũ.
- **Nghiệm thu.** Xác nhận thay đổi quyền riêng tư được chấp nhận. Giữ dữ liệu nhạy cảm giới hạn theo người xem. 
- **Test case.** So contract khi xem chính mình, người khác, khách và profile khóa. Cần policy hiệu lực để kết luận quyền production cũ.
- **Phụ thuộc và điểm dễ lỗi.** Identity, profiles, middleware tùy chọn. Snapshot ghi SELECT public true. Hiện ẩn profile bị khóa với người khác và bỏ email/push token khỏi profile công khai.

**NV13 · Chủ tự xóa hồ sơ · NEED_REVIEW.** Chủ trì nghiệp vụ. Chốt xóa profile hay toàn bộ account. Nếu cần thì Identity điều phối cascade, thu hồi phiên và trả kết quả.

- **File và symbol.** [database.spl:273](../legacy_docs/database.spl#L273) · [identity/cmd/server/main.go:62](../backend/services/identity/cmd/server/main.go#L62) `main`
- **API.** Đề xuất DELETE /users/me sau khi chốt retention.
- **Nghiệm thu.** Xác nhận phạm vi xóa profile hay cả tài khoản trước khi định nghĩa thao tác tương ứng. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Đọc luồng xóa gốc và quy tắc cascade. Kiểm danh mục API hiện tại cùng hành vi đối với phiên và nội dung.
- **Phụ thuộc và điểm dễ lỗi.** Identity, khóa ngoại, phiên. Snapshot ghi DELETE profile theo owner. Identity không đăng ký đường xóa profile của chính mình. Chưa biết UI gốc có xóa cả auth.users hay không.

**NV14 · Theo dõi, hủy, gỡ follower · KEEP_BE.** Chủ trì nghiệp vụ. Identity ghi cạnh quan hệ và phát sinh thông báo. FE có thể cập nhật lạc quan rồi hòa lại kết quả.

- **File và symbol.** [database.spl:342](../legacy_docs/database.spl#L342) · [auth_service.go:245](../backend/services/identity/internal/service/auth_service.go#L245) `AuthService.FollowToggle` · [identity_repo.go:458](../backend/services/identity/internal/repository/identity_repo.go#L458) `IdentityRepository.RemoveFollower`
- **API.** POST /users/:id/follow và DELETE /users/followers/:follower_id.
- **Nghiệm thu.** Giữ quyền quản lý cạnh của hai đầu. Đánh giá này chỉ tính hành động đơn lẻ, chưa khẳng định toggle idempotent. 
- **Test case.** Tạo cạnh A→B, lần lượt hủy từ A và gỡ từ B. Đối chiếu hai danh sách và count.
- **Phụ thuộc và điểm dễ lỗi.** subscriptions, profiles, notifications. Theo snapshot, hai đầu có thể hủy quan hệ. Go tạo/xóa cạnh đúng chiều, có route riêng để người được theo dõi gỡ follower.

**NV15 · Tìm người, danh sách và đề xuất · KEEP_BE.** Chủ trì nghiệp vụ. Lọc, xếp và phân trang theo dữ liệu dùng chung thuộc Identity. Flutter giữ từ khóa và debounce.

- **File và symbol.** [identity_repo.go:341](../backend/services/identity/internal/repository/identity_repo.go#L341) `IdentityRepository.SearchUsers` · [identity_repo.go:392](../backend/services/identity/internal/repository/identity_repo.go#L392) `IdentityRepository.GetFollowers` · [identity_repo.go:466](../backend/services/identity/internal/repository/identity_repo.go#L466) `IdentityRepository.GetSuggestedUsers`
- **API.** GET /users/search, /users/suggested, /users/:id/followers và /users/:id/following.
- **Nghiệm thu.** Xác định thứ tự, phạm vi và phân trang cũ trước khi cam kết parity. 
- **Test case.** Lấy query gốc hoặc fixture xếp hạng, so tập ID/ordering với cùng viewer.
- **Phụ thuộc và điểm dễ lỗi.** profiles, subscriptions, SearchRepository. Go lọc khóa, tìm ILIKE, nhận exclude IDs; đề xuất loại mình/người đã theo dõi. Bản cũ còn bảng nhưng thiếu truy vấn tương ứng.

<a id="m6"></a>

## M6 · Tệp tải lên, phân phối và dọn media

**P1.** Giữ upload và kiểm vòng đời tham chiếu. Phụ thuộc đầu vào M2-08, M4-08. File đầu mối `backend/services/gateway/cmd/server/main.go:69` · `backend/core/moderation/media_cleanup.go:11`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Flutter chọn và tải tệp. Gateway kiểm file, Post/Admin quản tham chiếu và dọn tệp. URL cũ và tệp còn được nhiều đối tượng tham chiếu.
- **Rollback triển khai.** Khôi phục reader URL cũ và giữ file còn được tham chiếu.
- **DB.** Dùng URL hiện có, chốt yêu cầu images/videos trước mọi thay đổi metadata.
- **API và các consumer.** [Contract M6](API_CONTRACT.md#m6).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M6-01 | Hoàn thiện Backend | M2-08, M4-08 | Hoàn thành phần server đã duyệt của NV16. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M6-02 | Kiểm thử Backend | M6-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M6-03 | Xác nhận API contract | M6-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M6-04 | Kết nối Frontend | M6-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M6-05 | Kiểm thử end-to-end | M6-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M6-06 | Dọn code dư thừa | M6-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M6-07 | Kiểm thử regression | M6-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M6-08 | Independent review | M6-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV16 · Upload và vòng đời ảnh/video · COMPLETE_BE.** Chủ trì nghiệp vụ. Gateway quản tệp đã upload, Post/Admin chịu vòng đời tham chiếu. FE chỉ đọc/chọn bytes và hiển thị tiến độ.

- **File và symbol.** [database.spl:284](../legacy_docs/database.spl#L284) · [gateway/cmd/server/main.go:69](../backend/services/gateway/cmd/server/main.go#L69) `main` · [media_cleanup.go:11](../backend/core/moderation/media_cleanup.go#L11) `RemoveUploadedMediaFiles` · [go_api_client.dart:196](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L196) `GoApiClient.uploadMediaBytes`
- **API.** POST /storage/upload. Chốt nhu cầu API CRUD metadata trước khi bổ sung.
- **Nghiệm thu.** Chốt liệu cần giữ sửa/xóa metadata theo chủ ngoài vòng đời bài. 
- **Test case.** Lần từ upload đến đối tượng tham chiếu, thử xóa nội dung và kiểm file/thumbnail còn tồn tại.
- **Phụ thuộc và điểm dễ lỗi.** uploads, posts.media, images, videos. Cũ mô tả CRUD metadata ảnh/video với quyền chủ. Hiện gateway lưu file, Post giữ URL, dọn khi xóa bài/story. Thiếu đường quản lý record media độc lập.

<a id="m18"></a>

## M18 · Huấn luyện mô hình văn bản

**P2.** Xác định nguồn metric của model phục vụ. Phụ thuộc đầu vào M1-08. File đầu mối `ai_service/AIModel/trainModel.py:46`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Pipeline Python fit và đánh giá model. Go chỉ tích hợp dịch vụ inference. Metrics có thể thuộc model khác bản đang chạy.
- **Rollback triển khai.** Khôi phục cặp model và bộ metrics đã đối soát.
- **DB.** Không cần DDL, gắn artifact model và metrics theo cùng run nếu được duyệt.
- **API và các consumer.** [Contract M18](API_CONTRACT.md#m18).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M18-01 | Hoàn thiện Backend | M1-08 | Hoàn thành phần server đã duyệt của NV56. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M18-02 | Kiểm thử Backend | M18-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M18-03 | Xác nhận API contract | M18-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M18-04 | Kết nối Frontend | M18-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M18-05 | Kiểm thử end-to-end | M18-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M18-06 | Dọn code dư thừa | M18-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M18-07 | Kiểm thử regression | M18-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M18-08 | Independent review | M18-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV56 · Huấn luyện và nguồn gốc chỉ số · NEED_REVIEW.** Chủ trì nghiệp vụ. Train và đo thuộc pipeline Python. Go không huấn luyện. Dashboard đọc chỉ số đã gắn model/version.

- **File và symbol.** [trainModel.py:46](../ai_service/AIModel/trainModel.py#L46) `main` · [api.py:162](../ai_service/AIModel/api.py#L162) `get_metrics_payload` · [AIEvaluation.tsx:46](../frontend/admin_dashboard/src/pages/AIEvaluation.tsx#L46)
- **API.** Tái sử dụng metrics, đề xuất trường phiên bản và nguồn số liệu.
- **Nghiệm thu.** Liên kết mỗi chỉ số với đúng tập đánh giá, phiên bản model và lần train. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Thu manifest/checksum mẫu, model và metrics của cùng lần train. So API khi có/thiếu tệp với báo cáo của lần chạy.
- **Phụ thuộc và điểm dễ lỗi.** CSV, scikit-learn, joblib, metrics, dashboard. Có chia tập, train và tính nhiều chỉ số. API đọc tệp metrics hoặc trả fallback. Thiếu pipeline cũ và run manifest gắn kết quả với model hiện có.

<a id="m17"></a>

## M17 · Kiểm duyệt văn bản, ảnh và video

**P1.** Chốt policy AI với fixture cố định trước thay đổi visibility. Phụ thuộc đầu vào M3-08, M6-08, M18-08. File đầu mối `ai_service/AIModel/api.py:101` · `ai_service/AIModel/media_moderation.py:385` · `backend/core/moderation/moderation.go:187`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Go điều phối kiểm duyệt, Python chạy model, Flutter hiển thị kết quả. Chính sách fallback có thể thay đổi visibility của nội dung.
- **Rollback triển khai.** Dừng writer/retry mới, phục hồi chính sách và model trước đợt, lưu kết quả đã chấm để đối soát.
- **DB.** Đã có media_moderation_results với khóa target/URL. Chốt retention và writer trước khi ghi.
- **API và các consumer.** [Contract M17](API_CONTRACT.md#m17).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M17-01 | Hoàn thiện Backend | M3-08, M6-08, M18-08 | Hoàn thành phần server đã duyệt của NV45, NV49, NV51, NV52, NV53, NV54, NV55. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M17-02 | Kiểm thử Backend | M17-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M17-03 | Xác nhận API contract | M17-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M17-04 | Kết nối Frontend | M17-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M17-05 | Kiểm thử end-to-end | M17-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M17-06 | Dọn code dư thừa | M17-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M17-07 | Kiểm thử regression | M17-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M17-08 | Independent review | M17-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV45 · AI tạo report khi bình luận bị gắn cờ · COMPLETE_BE.** M15 chủ trì nghiệp vụ. M17 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Post/Admin cần nối sự kiện kiểm duyệt sang tạo report theo đích nếu giữ hành vi worker cũ. FE chỉ truy vấn hàng đợi.

- **File và symbol.** [moderator.py:132](../legacy_docs/legacy_ai/moderator.py#L132) `create_auto_report` · [moderator.py:208](../legacy_docs/legacy_ai/moderator.py#L208) `run_moderator` · [post_service.go:88](../backend/services/post/internal/service/post_service.go#L88) `PostService.CreateComment` · [admin_service.go:124](../backend/services/admin/internal/service/admin_service.go#L124) `AdminService.BatchModerateComments` · [admin_repo.go:576](../backend/services/admin/internal/repository/admin_repo.go#L576) `AdminRepository.CreateReport`
- **API.** Dùng đường ghi nội bộ idempotent. GET /admin/reports để đọc.
- **Nghiệm thu.** Nếu giữ queue cũ, bình luận cần duyệt phải đến được hàng đợi và chấm lại không nhân đôi report. 
- **Test case.** Dùng ba kết quả AI cố định approved/manual_review/blocked. So số report trước/sau tạo và chấm lại cùng comment.
- **Phụ thuộc và điểm dễ lỗi.** AI, Post, Admin, comments, reports. Worker cũ có hàm kiểm report theo đích rồi tạo pending cho blocked/manual_review. Go ghi trạng thái kiểm duyệt nhưng chưa tìm thấy lời gọi tạo report tương ứng. Worker cần cấu hình Supabase để chạy nhánh này.

**NV49 · Chấm lô và nhật ký kiểm duyệt · COMPLETE_BE.** M16 chủ trì nghiệp vụ. M17 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Admin tổng hợp số bản ghi xử lý thật, lỗi từng mục và audit. Python chỉ cung cấp kết quả dự đoán.

- **File và symbol.** [media_moderator.py:12](../legacy_docs/legacy_ai/media_moderator.py#L12) `_save_media_result` · [admin_service.go:124](../backend/services/admin/internal/service/admin_service.go#L124) `AdminService.BatchModerateComments` · [admin_service.go:160](../backend/services/admin/internal/service/admin_service.go#L160) `AdminService.BatchModeratePosts` · [admin_repo.go:567](../backend/services/admin/internal/repository/admin_repo.go#L567) `AdminRepository.UpdateCommentModeration` · [admin_repo.go:744](../backend/services/admin/internal/repository/admin_repo.go#L744) `AdminRepository.UpdatePostModeration` · [admin_repo.go:893](../backend/services/admin/internal/repository/admin_repo.go#L893) `AdminRepository.UpdateStoryModeration`
- **API.** POST batch-moderate theo từng loại. Bổ sung số thành công/bỏ qua/lỗi.
- **Nghiệm thu.** Xác nhận kết quả từng mục, số thành công và chính sách lưu vết nhất quán giữa các target. 
- **Test case.** Chạy bộ mẫu với một lỗi dự đoán/ghi có kiểm soát. So tổng được chọn, số hàng thực đổi và số log theo loại.
- **Phụ thuộc và điểm dễ lỗi.** Dashboard, Admin, AI, moderation_logs. Batch tối đa 100, có nhánh bỏ qua lỗi từng dòng. Count trả về có thể gồm mục chưa cập nhật. Post/story ghi audit, nhánh batch comment không gọi LogModeration.

**NV51 · Nhãn và ngưỡng kiểm duyệt văn bản · KEEP_BE.** Chủ trì nghiệp vụ. Quy tắc nhãn/ngưỡng thuộc dịch vụ AI Python, Go điều phối và lưu quyết định. Không chuyển inference sang Flutter.

- **File và symbol.** [moderator.py:94](../legacy_docs/legacy_ai/moderator.py#L94) `moderate_comment` · [api.py:94](../ai_service/AIModel/api.py#L94) `moderation_status_for` · [moderation.go:64](../backend/core/moderation/moderation.go#L64) `Client.CheckText` · [post_service.go:88](../backend/services/post/internal/service/post_service.go#L88) `PostService.CreateComment`
- **API.** Tái sử dụng predict nội bộ qua Go moderation.
- **Nghiệm thu.** Giữ quy tắc ra quyết định trên cùng tập nhãn và điểm đầu vào. Điểm số cho cùng văn bản cần kiểm riêng. 
- **Test case.** Cho đầu ra model cố định tại 44/45/79/80, có/không nhãn. So status, reason và cờ is_blocked trước/sau.
- **Phụ thuộc và điểm dễ lỗi.** Flask, model joblib, Go moderation, Post. Hai bản áp sáu nhãn, blocked nếu có nhãn hoặc điểm ≥80, manual_review nếu điểm từ 45 dưới 80 và không có nhãn. Cách đọc đầu ra model có khác biệt.

**NV52 · Thời điểm chấm và fallback AI · COMPLETE_BE.** Chủ trì nghiệp vụ. Post/Admin kiểm soát visibility và chấm lại khi AI lỗi. FE hiển thị trạng thái do server trả.

- **File và symbol.** [moderator.py:170](../legacy_docs/legacy_ai/moderator.py#L170) `run_moderator` · [media_moderator.py:142](../legacy_docs/legacy_ai/media_moderator.py#L142) `_fetch_pending` · [post_service.go:35](../backend/services/post/internal/service/post_service.go#L35) `PostService.CreatePost` · [post_service.go:88](../backend/services/post/internal/service/post_service.go#L88) `PostService.CreateComment` · [moderation.go:64](../backend/core/moderation/moderation.go#L64) `Client.CheckText` · [post_repo.go:161](../backend/services/post/internal/repository/post_repo.go#L161) `PostRepository.ListFeedPosts` · [post_service.go:126](../backend/services/post/internal/service/post_service.go#L126) `PostService.CreateStory`
- **API.** Tái sử dụng create/update nội dung và admin batch. Nếu dùng retry nền thì không cần route công khai.
- **Nghiệm thu.** Chốt thời điểm hiển thị, xử lý tồn đọng và cơ chế chấm lại khi AI phục hồi. Chưa xác minh luật hiển thị pending ở bản cũ. 
- **Test case.** Dùng model giả lập lỗi rồi phục hồi. So response tạo/sửa, trạng thái DB, feed người khác và việc chấm lại theo thời gian.
- **Phụ thuộc và điểm dễ lỗi.** Post, Admin, AI, DB, feed. Worker cũ có vòng poll pending/NULL. Go chấm khi ghi, Admin có batch theo yêu cầu. Lỗi AI có thể thành manual_review với điểm 50. Feed lọc is_blocked nên một mục manual_review có thể hiện.

**NV53 · Danh sách media rỗng và tổng hợp nhiều mục · COMPLETE_BE.** Chủ trì nghiệp vụ. Go moderation phải xử lý danh sách rỗng, giảm kết quả album theo luật đã duyệt. Python chấm từng mục.

- **File và symbol.** [media_moderator.py:44](../legacy_docs/legacy_ai/media_moderator.py#L44) `_aggregate_results` · [moderation.go:134](../backend/core/moderation/moderation.go#L134) `Client.CheckMedia` · [moderation.go:187](../backend/core/moderation/moderation.go#L187) `Aggregate` · [moderation.go:323](../backend/core/moderation/moderation.go#L323) `Client.CheckMediaList` · [post_service.go:35](../backend/services/post/internal/service/post_service.go#L35) `PostService.CreatePost`
- **API.** Dùng CheckMediaList trên đường POST /posts và chấm lô.
- **Nghiệm thu.** Xác nhận luật cho mảng rỗng, lỗi từng tệp, max score và union nhãn trên toàn album. 
- **Test case.** Dùng mảng rỗng với caption an toàn và album có hai mục vi phạm khác nhãn. So điểm, nhãn, trạng thái cuối và số lần AI chấm.
- **Phụ thuộc và điểm dễ lỗi.** Go moderation, Flask, Post/Admin. Worker có kết quả rỗng → blocked/80. Go có nhánh media rỗng → approved và có thể dừng ở mục blocked đầu tiên. Chuỗi JSON mảng rỗng khác chuỗi thiếu khi bind.

**NV54 · Lưu bằng chứng kiểm duyệt theo tệp · COMPLETE_BE.** Chủ trì nghiệp vụ. Post/Admin lưu kết quả theo tệp và liên kết target, giữ các bản ghi cần cho audit.

- **File và symbol.** [media_moderator.py:12](../legacy_docs/legacy_ai/media_moderator.py#L12) `_save_media_result` · [moderation.go:323](../backend/core/moderation/moderation.go#L323) `Client.CheckMediaList` · [00002_post_schema.sql:125](../backend/migrations/00002_post_schema.sql#L125) `media_moderation_results` · [post_service.go:35](../backend/services/post/internal/service/post_service.go#L35) `PostService.CreatePost`
- **API.** Bổ sung writer nội bộ, chỉ cân nhắc API đọc theo quyền quản trị.
- **Nghiệm thu.** Nếu cần truy vết quyết định, nhận diện được từng mục và kết quả lần chấm. Cần kiểm schema hiệu lực và dữ liệu cũ. 
- **Test case.** Đối chiếu số record theo target/URL trước và sau chấm lại album. Xem các trường raw_result, labels trong dữ liệu thử đã ẩn danh.
- **Phụ thuộc và điểm dễ lỗi.** media_moderation_results, AI, Post, Admin. Worker chứa nhánh upsert media_url/raw_result/labels khi có DB. Go giữ kết quả tổng trên target. Chưa nối được writer riêng cho kết quả từng tệp. Bản worker lưu lại đặt supabase_client=None.

**NV55 · Phân loại ảnh, video và fallback bộ dò · KEEP_BE.** Chủ trì nghiệp vụ. Phân tích frame/ảnh và fallback thuộc dịch vụ AI, Go chọn input và áp kết quả.

- **File và symbol.** [media_moderator.py:110](../legacy_docs/legacy_ai/media_moderator.py#L110) `_process_record` · [media_moderation.py:212](../ai_service/AIModel/media_moderation.py#L212) `_score_nudenet_detection` · [media_moderation.py:334](../ai_service/AIModel/media_moderation.py#L334) `_moderate_video_url` · [media_moderation.py:385](../ai_service/AIModel/media_moderation.py#L385) `moderate_media`
- **API.** Dùng API kiểm duyệt media nội bộ. Cần fixture để so parity.
- **Nghiệm thu.** Dùng cùng phiên bản model, đầu vào và cấu hình để xác định độ tương đương theo định dạng. 
- **Test case.** Lấy helper/model cũ và tập media được phép dùng. So số frame, MIME, score và trạng thái khi bộ dò lỗi.
- **Phụ thuộc và điểm dễ lỗi.** Flask, OpenCV, detector, upload/first frame. Có lấy frame video, detector và fallback. Worker cũ gọi helper nhưng thiếu đúng phiên bản helper để so đầu ra.

<a id="m7"></a>

## M7 · Bài viết, feed, reels và khám phá

**P1.** Giữ thứ tự feed và quyền chủ, bổ sung kiểu từng media nếu được duyệt. Phụ thuộc đầu vào M5-08, M6-08, M17-08. File đầu mối `backend/services/post/internal/service/post_service.go:35` · `backend/services/post/internal/repository/post_repo.go:146`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Post quyết định quyền đọc/ghi, feed và dữ liệu media chuẩn. Sai kiểu media hoặc phân trang làm mất bài khỏi feed.
- **Rollback triển khai.** Phục hồi serializer/reader cũ, duy trì payload và media cũ.
- **DB.** Ưu tiên đọc được cả chuỗi URL và JSON media cũ. Chưa cần đổi kiểu cột.
- **API và các consumer.** [Contract M7](API_CONTRACT.md#m7).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M7-01 | Hoàn thiện Backend | M5-08, M6-08, M17-08 | Hoàn thành phần server đã duyệt của NV17, NV18, NV19, NV68. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M7-02 | Kiểm thử Backend | M7-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M7-03 | Xác nhận API contract | M7-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M7-04 | Kết nối Frontend | M7-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M7-05 | Kiểm thử end-to-end | M7-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M7-06 | Dọn code dư thừa | M7-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M7-07 | Kiểm thử regression | M7-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M7-08 | Independent review | M7-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV17 · Tạo post nhiều media · COMPLETE_BE.** Chủ trì nghiệp vụ. Post lưu danh sách từng mục, loại và kết quả AI. Flutter chọn thứ tự và gửi danh sách.

- **File và symbol.** [database.spl:14](../legacy_docs/database.spl#L14) · [media_moderator.py:110](../legacy_docs/legacy_ai/media_moderator.py#L110) `_process_record` · [feed_page_controller.dart:56](../frontend/mobile_app/lib/feed/widgets/feed_page_controller.dart#L56) `FeedPageController.processPostMedia` · [post_service.go:35](../backend/services/post/internal/service/post_service.go#L35) `PostService.CreatePost`
- **API.** POST /posts, GET /posts/:id. Bổ sung type trên từng media item.
- **Nghiệm thu.** Bảo toàn media và loại của từng mục, đối chiếu vết kiểm duyệt từng tệp theo nhu cầu cũ. 
- **Test case.** Tạo album ảnh + video cùng thumbnail, đối chiếu JSON lưu, từng phần tử render và số kết quả AI.
- **Phụ thuộc và điểm dễ lỗi.** Post, AI, Flutter, upload. Có đăng bài và chấm danh sách URL. Bản worker cũ lưu kết quả từng mục; client hiện nhận một media_type chung cho cả bài.

**NV18 · Chỉ chủ sửa/xóa bài · KEEP_BE.** Chủ trì nghiệp vụ. Go kiểm tác giả, chấm lại caption, xóa dữ liệu và dọn tệp.

- **File và symbol.** [database.spl:281](../legacy_docs/database.spl#L281) · [post_service.go:242](../backend/services/post/internal/service/post_service.go#L242) `PostService.UpdatePost` · [post_repo.go:596](../backend/services/post/internal/repository/post_repo.go#L596) `PostRepository.DeletePost`
- **API.** PUT và DELETE /posts/:id.
- **Nghiệm thu.** Giữ quyền chủ, không đổi owner trong cập nhật. 
- **Test case.** So hành động của tác giả và người khác. Kiểm trạng thái bài, media sau xóa.
- **Phụ thuộc và điểm dễ lỗi.** JWT, posts, AI, uploads. Cũ kiểm owner. Go kiểm tác giả khi sửa và DELETE theo post_id/user_id; AI có thể chặn caption mới.

**NV19 · Feed, reels, tìm bài và khám phá · KEEP_BE.** Chủ trì nghiệp vụ. Truy vấn feed, reels, tìm bài và ranking thuộc Post. FE sở hữu tab và từ khóa.

- **File và symbol.** [database.spl:279](../legacy_docs/database.spl#L279) · [post_repo.go:146](../backend/services/post/internal/repository/post_repo.go#L146) `PostRepository.ListFeedPosts` · [post_repo.go:495](../backend/services/post/internal/repository/post_repo.go#L495) `PostRepository.ListRecommendedPosts` · [post_repo.go:725](../backend/services/post/internal/repository/post_repo.go#L725) `PostRepository.SearchPosts`
- **API.** GET /posts/feed, /posts/search, /posts/recommended.
- **Nghiệm thu.** Giữ kết quả theo contract xếp hạng/phân trang khi tìm được bộ đối chứng. 
- **Test case.** So ID và thứ tự khi có/không follow, trang cuối, media hỗn hợp trên cùng fixture.
- **Phụ thuộc và điểm dễ lỗi.** posts, profiles, subscriptions, likes. Có lọc khóa, follow, loại video, ILIKE caption và xếp đề xuất theo like. Thiếu truy vấn xếp hạng gốc.

**NV68 · Suy kiểu ảnh/video cho từng mục album · REPLACE_WITH_API.** Chủ trì nghiệp vụ. Flutter đọc type từng item từ server. Chỉ giữ suy đuôi cho dữ liệu legacy chưa có type đến khi backfill xong.

- **File và symbol.** [go_database_client.dart:1280](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1280) `GoDatabaseClient._resolveMediaType` · [go_database_client.dart:1332](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1332) `GoDatabaseClient._extractPostMediaList` · [moderation.go:228](../backend/core/moderation/moderation.go#L228) `DetectMediaType` · [post_service.go:329](../backend/services/post/internal/service/post_service.go#L329) `withPostMediaType`
- **API.** Mở rộng DTO media_items trên GET post/feed/recommended, giữ tương thích DTO cũ.
- **Nghiệm thu.** Mỗi mục của album có loại nhất quán xuyên luồng tối ưu ảnh/video, kiểm duyệt và hiển thị. 
- **Test case.** Dùng album ảnh + video đổi thứ tự, có URL thiếu đuôi, so type từng item từ API tới widget hiển thị.
- **Phụ thuộc và điểm dễ lỗi.** Post, AI, adapter Flutter, renderer Mobile/Web. Cả FE và BE suy media type theo đuôi tệp. Server còn trả một kiểu cho cả post có video, adapter có thể áp kiểu đó cho mọi URL.

<a id="m8"></a>

## M8 · Bình luận và trả lời

**P1.** Chốt parent, quyền sửa và thứ tự replies. Phụ thuộc đầu vào M7-08, M17-08. File đầu mối `backend/services/post/internal/repository/post_repo.go:262`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Post kiểm parent, quyền, trạng thái kiểm duyệt và ghi comment. Mất liên kết cha hoặc hiển thị reply hai lần.
- **Rollback triển khai.** Khôi phục query và mapper trước đợt, giữ quan hệ cha con.
- **DB.** Tái sử dụng FK comment cha. Đối soát reply ở danh sách gốc trước khi đổi truy vấn.
- **API và các consumer.** [Contract M8](API_CONTRACT.md#m8).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M8-01 | Hoàn thiện Backend | M7-08, M17-08 | Hoàn thành phần server đã duyệt của NV23, NV24. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M8-02 | Kiểm thử Backend | M8-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M8-03 | Xác nhận API contract | M8-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M8-04 | Kết nối Frontend | M8-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M8-05 | Kiểm thử end-to-end | M8-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M8-06 | Dọn code dư thừa | M8-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M8-07 | Kiểm thử regression | M8-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M8-08 | Independent review | M8-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV23 · Tạo bình luận và reply cùng bài · COMPLETE_BE.** Chủ trì nghiệp vụ. Post phân trang và trả quan hệ cha/con. Flutter ánh xạ parent ID, hiển thị thread.

- **File và symbol.** [database.spl:67](../legacy_docs/database.spl#L67) · [post_repo.go:262](../backend/services/post/internal/repository/post_repo.go#L262) `PostRepository.CreateComment` · [go_database_client.dart:635](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L635) `GoDatabaseClient.commentsOf`
- **API.** GET/POST /posts/:id/comments, GET /posts/comments/:comment_id/replies. Chốt list gốc có bao gồm reply.
- **Nghiệm thu.** Bảo toàn quan hệ cha/con suốt từ DB đến hiển thị, tránh hiện cùng reply hai lần. 
- **Test case.** Tạo hai cấp reply và một bình luận độc lập. So parent, danh sách gốc và danh sách reply.
- **Phụ thuộc và điểm dễ lỗi.** comments, Post, Flutter. DB có parent; Go xác nhận parent cùng post, ghi moderation. Adapter list không ánh xạ parent vào model được tạo ở nhánh này; danh sách gốc cũng có thể chứa reply.

**NV24 · Quyền sửa/xóa bình luận · COMPLETE_BE.** Chủ trì nghiệp vụ. Post kiểm chủ bình luận/chủ bài theo chính sách đã duyệt. FE hiện action phù hợp.

- **File và symbol.** [database_schema_master.sql:262](../legacy_docs/database_schema_master.sql#L262) `Allow insert for authenticated users` · [database_schema_master.sql:269](../legacy_docs/database_schema_master.sql#L269) `Allow delete for owners` · [post_repo.go:632](../backend/services/post/internal/repository/post_repo.go#L632) `PostRepository.DeleteComment` · [post/cmd/server/main.go:75](../backend/services/post/cmd/server/main.go#L75) `main`
- **API.** Tái sử dụng DELETE /posts/comments/:comment_id. Đề xuất PUT cùng đường cho sửa nội dung.
- **Nghiệm thu.** Duyệt rõ quyền mở rộng của chủ bài và nhu cầu giữ quyền sửa của tác giả. 
- **Test case.** Lập ma trận chủ comment/chủ bài/người khác cho sửa và xóa. Kiểm cả reply.
- **Phụ thuộc và điểm dễ lỗi.** JWT, comments, posts, cascade. DDL cũ cho chủ sửa/xóa. Go cho cả chủ bài xóa bình luận và không có PUT sửa nội dung của tác giả.

<a id="m9"></a>

## M9 · Lượt thích và bài đã lưu

**P1.** Phân biệt ID bài và ID bình luận khi like. Phụ thuộc đầu vào M4-08, M7-08, M8-08. File đầu mối `backend/services/post/internal/repository/post_repo.go:198` · `frontend/mobile_app/lib/comments/comment/bloc/comment_bloc.dart:49`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Post sở hữu các cạnh like/save và số lượng. Flutter giữ trạng thái hiển thị. Retry toggle có thể đảo kết quả hoặc ghi nhầm mục tiêu.
- **Rollback triển khai.** Ngừng gọi đường like comment mới, giữ lịch sử likes đúng đích.
- **DB.** Kiểm constraint cặp user/comment và dữ liệu trùng trong likes trước khi đề xuất unique. Giữ saved_posts.
- **API và các consumer.** [Contract M9](API_CONTRACT.md#m9).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M9-01 | Hoàn thiện Backend | M4-08, M7-08, M8-08 | Hoàn thành phần server đã duyệt của NV20, NV21, NV22. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M9-02 | Kiểm thử Backend | M9-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M9-03 | Xác nhận API contract | M9-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M9-04 | Kết nối Frontend | M9-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M9-05 | Kiểm thử end-to-end | M9-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M9-06 | Dọn code dư thừa | M9-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M9-07 | Kiểm thử regression | M9-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M9-08 | Independent review | M9-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV20 · Thích bài của người dùng · KEEP_BOTH.** Chủ trì nghiệp vụ. Go ghi like và tổng chính thức. Flutter được phép dự đoán số để phản hồi ngay và rollback khi lỗi.

- **File và symbol.** [database.spl:327](../legacy_docs/database.spl#L327) · [post_repo.go:198](../backend/services/post/internal/repository/post_repo.go#L198) `PostRepository.ToggleLike` · [go_database_client.dart:427](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L427) `GoDatabaseClient.like`
- **API.** POST /posts/:id/like. Ưu tiên is_liked/likes_count từ response.
- **Nghiệm thu.** Mỗi cặp user/post có tối đa một like. Tổng trên server quyết định. 
- **Test case.** Like rồi bỏ like. Kiểm unique, count và rollback màn hình khi server trả lỗi.
- **Phụ thuộc và điểm dễ lỗi.** likes, posts, notifications. Cũ có likes theo post/owner; transaction Go thêm/xóa và đếm lại. Flutter dự đoán số để hiển thị rồi hòa với response.

**NV21 · Thích bình luận · REPLACE_WITH_API.** Chủ trì nghiệp vụ. Flutter đang chuyển ID bình luận vào logic thích bài. Post cần hỗ trợ like theo comment_id trước khi nối lại adapter.

- **File và symbol.** [database.spl:84](../legacy_docs/database.spl#L84) · [comment_bloc.dart:49](../frontend/mobile_app/lib/comments/comment/bloc/comment_bloc.dart#L49) `CommentBloc._onCommentLikeRequested` · [go_database_client.dart:427](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L427) `GoDatabaseClient.like` · [post_repo.go:198](../backend/services/post/internal/repository/post_repo.go#L198) `PostRepository.ToggleLike`
- **API.** Đề xuất PUT/DELETE /comments/:id/like cùng trạng thái và count trong DTO.
- **Nghiệm thu.** Nếu giữ like comment, đích ghi và số lượt phải thuộc chính bình luận. 
- **Test case.** Theo một thao tác từ comment tới HTTP và khóa ngoại hàng likes. Kiểm không đổi likes của bài.
- **Phụ thuộc và điểm dễ lỗi.** CommentBloc, PostsRepository, likes. Schema cũ có comment_id. Mobile gửi post=false nhưng adapter vẫn toggle post cùng ID. Chỉ thấy SQL ghi post_id.

**NV22 · Bookmark và danh sách cá nhân · NEED_REVIEW.** Chủ trì nghiệp vụ. Post đã có quyền và lưu bookmark. Chốt UI nào dùng repository trước khi dọn wrapper.

- **File và symbol.** [post_repo.go:769](../backend/services/post/internal/repository/post_repo.go#L769) `PostRepository.ToggleSavePost` · [posts_repository.dart:65](../frontend/mobile_app/packages/posts_repository/lib/src/posts_repository.dart#L65) `PostsRepository.toggleSavePost` · [test_e2e.py:142](../test_e2e.py#L142) `main`
- **API.** POST /posts/:id/save và GET /posts/saved.
- **Nghiệm thu.** Xác nhận bookmark có thuộc release gốc và cần màn hình nào. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Tra source/tag UI cũ và call site hiện tại. Kiểm list theo đúng caller.
- **Phụ thuộc và điểm dễ lỗi.** saved_posts, Post, Flutter. Có API, repository và kịch bản test, chưa thấy nút dùng trong hai app hoặc baseline cũ.

<a id="m10"></a>

## M10 · Stories, người xem và tương tác

**P1.** Giữ archive của chủ, xác định semantics cho viewer. Phụ thuộc đầu vào M5-08, M6-08, M17-08. File đầu mối `backend/services/post/internal/repository/post_repo.go:395` · `backend/migrations/00002_post_schema.sql:114`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Post sở hữu hạn story, archive và lượt xem. Flutter phát media và render viewer. Xóa story hết hạn có thể làm mất archive.
- **Rollback triển khai.** Khôi phục bộ lọc và adapter, giữ toàn bộ archive cùng lượt xem.
- **DB.** Tái sử dụng stories.expires_at và story_views. Quyết định quyền đọc viewer trước DDL.
- **API và các consumer.** [Contract M10](API_CONTRACT.md#m10).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M10-01 | Hoàn thiện Backend | M5-08, M6-08, M17-08 | Hoàn thành phần server đã duyệt của NV25, NV26, NV27, NV28, NV61. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M10-02 | Kiểm thử Backend | M10-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M10-03 | Xác nhận API contract | M10-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M10-04 | Kết nối Frontend | M10-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M10-05 | Kiểm thử end-to-end | M10-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M10-06 | Dọn code dư thừa | M10-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M10-07 | Kiểm thử regression | M10-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M10-08 | Independent review | M10-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV25 · Tạo, sửa, xóa story và hết hạn · COMPLETE_BE.** Chủ trì nghiệp vụ. Post làm chủ expires_at và quyền sửa/xóa. FE xử lý editor và đếm thời gian hiển thị.

- **File và symbol.** [database_schema_master.sql:286](../legacy_docs/database_schema_master.sql#L286) `Allow insert for authenticated users` · [post_repo.go:395](../backend/services/post/internal/repository/post_repo.go#L395) `PostRepository.CreateStory` · [post_repo.go:647](../backend/services/post/internal/repository/post_repo.go#L647) `PostRepository.DeleteStory` · [post/cmd/server/main.go:84](../backend/services/post/cmd/server/main.go#L84) `main`
- **API.** POST /stories, DELETE /stories/:id. Đề xuất PUT /stories/:id nếu giữ sửa.
- **Nghiệm thu.** Xác nhận trường được phép sửa, bảo toàn ownership và hạn đọc. 
- **Test case.** So tạo/xóa hai tác giả, kiểm giới hạn hết hạn và tìm thao tác sửa gốc.
- **Phụ thuộc và điểm dễ lỗi.** stories, AI, uploads. Có tạo, 24h và xóa theo chủ. Cũ có policy owner update; router hiện không có sửa story cho chủ.

**NV26 · Đọc feed story và archive · KEEP_BOTH.** Chủ trì nghiệp vụ. Server lọc archive theo caller. Flutter chỉ dựng tab archive đúng người đang xem và gọi API khi hợp lệ.

- **File và symbol.** [database_schema_master.sql:277](../legacy_docs/database_schema_master.sql#L277) `Allow select for everyone` · [post/cmd/server/main.go:82](../backend/services/post/cmd/server/main.go#L82) `main` · [post_repo.go:461](../backend/services/post/internal/repository/post_repo.go#L461) `PostRepository.ListArchivedStories` · [go_database_client.dart:815](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L815) `GoDatabaseClient.getArchivedStories` · [profile_page.dart:273](../frontend/web_app/lib/src/profile/view/profile_page.dart#L273) `_ProfilePageState.build`
- **API.** GET /stories/feed và /stories/archived.
- **Nghiệm thu.** Ghi nhận thay đổi quyền. UI archive phải thể hiện đúng chủ thể mà API trả về. 
- **Test case.** So khách, A, B. Mở profile B khi đăng nhập A, đối chiếu chủ story archive.
- **Phụ thuộc và điểm dễ lỗi.** stories, JWT, profile Web. DDL cũ cho anon đọc; route hiện yêu cầu JWT. Archive server chỉ lấy của caller, adapter bỏ tham số userId của màn hình.

**NV27 · Ghi view và đọc danh sách viewer · COMPLETE_BE.** Chủ trì nghiệp vụ. Go phân quyền danh sách viewer, quyết định có ghi view và số lượt. Flutter đánh dấu đã xem theo phản hồi.

- **File và symbol.** [database_schema_master.sql:301](../legacy_docs/database_schema_master.sql#L301) `Users can record their own views` · [database_schema_master.sql:317](../legacy_docs/database_schema_master.sql#L317) `Story authors can read views on their stories` · [post_repo.go:542](../backend/services/post/internal/repository/post_repo.go#L542) `PostRepository.RecordStoryView`
- **API.** POST /stories/:id/view. Đề xuất GET /stories/:id/viewers cho chủ story.
- **Nghiệm thu.** Phân biệt lượt mới/lặp/không hợp lệ. Giữ quyền xem chi tiết nếu tính năng cũ còn yêu cầu. 
- **Test case.** Xem hai lần rồi xem khi hết hạn. So viewed_at, count và quyền đọc danh sách theo tác giả.
- **Phụ thuộc và điểm dễ lỗi.** story_views, stories, Post. Cũ cho viewer update view, tác giả đọc các viewer. Go insert một lần, trả seen/count nhưng thiếu danh sách người xem; thành công có thể ghi 0 hàng.

**NV28 · Poll, Q&A, countdown · NEED_REVIEW.** Chủ trì nghiệp vụ. Chốt phạm vi widget. Editor dựng giao diện. Nếu nhận, Post xác nhận mỗi phản hồi và tổng hợp kết quả.

- **File và symbol.** [database_schema_master.sql:436](../legacy_docs/database_schema_master.sql#L436) `public.story_interactions` · [00002_post_schema.sql:114](../backend/migrations/00002_post_schema.sql#L114) `story_interactions` · [post/cmd/server/main.go:84](../backend/services/post/cmd/server/main.go#L84) `main`
- **API.** Đề xuất submit/update và đọc kết quả theo story/widget.
- **Nghiệm thu.** Nếu nhận proposal, giới hạn một phản hồi theo story/user/widget và sửa đúng owner. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Tra màn hình release gốc. Kiểm luồng submit/read/update từng loại widget.
- **Phụ thuộc và điểm dễ lỗi.** story_interactions, Post, editor. Cả hai đời có DDL; mới chưa có adapter ghi/đọc response_data. DDL cũ nằm trong proposal, chưa xác nhận UI đã phát hành. Phần đối chiếu với sản phẩm phát hành vì thế còn mở.

**NV61 · Job dọn story hết hạn · NEED_REVIEW.** Chủ trì nghiệp vụ. Helper dọn story có thể làm mất archive. Giữ quyết định retention ở Post sau kiểm job ngoài repo.

- **File và symbol.** [post_repo.go:938](../backend/services/post/internal/repository/post_repo.go#L938) `PostRepository.CleanupExpiredStories` · [post_repo.go:461](../backend/services/post/internal/repository/post_repo.go#L461) `PostRepository.ListArchivedStories` · [post/cmd/server/main.go:84](../backend/services/post/cmd/server/main.go#L84) `main`
- **API.** GET /stories/archived để nghiệm thu. Không mở API xóa hàng loạt.
- **Nghiệm thu.** Xác định thời hạn giữ archive và file trước khi kết luận số phận của helper. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Tra references, cron/manifest triển khai và quy định archive. Đối chiếu fixture story đã hết hạn ở feed và archive.
- **Phụ thuộc và điểm dễ lỗi.** Post, stories, uploads, scheduler ngoài repo. CleanupExpiredStories có SQL DELETE nhưng chưa thấy scheduler/caller. Archive của chủ còn đọc story hết hạn. Hai hành vi có liên quan trực tiếp đến retention. Kế hoạch gốc pha 25 ghi có background cleanup.

<a id="m11"></a>

## M11 · Hội thoại, nhóm và thành viên

**P0.** Khớp type chat và xử lý leader trên hai đường rời nhóm. Phụ thuộc đầu vào M2-08, M4-08, M5-08. File đầu mối `backend/services/chat/internal/service/chat_service.go:38` · `backend/services/chat/internal/repository/chat_repo.go:519`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Chat kiểm membership, leader và dữ liệu cuộc trò chuyện. Hai đường rời nhóm có thể để lại leader không còn là member.
- **Rollback triển khai.** Trả về adapter type tương thích và transaction membership cũ, đối chiếu lại leader từ snapshot.
- **DB.** Dùng conversations và participants. Kiểm trùng cặp chat trước đề xuất unique hoặc gộp phòng.
- **API và các consumer.** [Contract M11](API_CONTRACT.md#m11).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M11-01 | Hoàn thiện Backend | M2-08, M4-08, M5-08 | Hoàn thành phần server đã duyệt của NV29, NV30, NV31, NV32, NV57. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M11-02 | Kiểm thử Backend | M11-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M11-03 | Xác nhận API contract | M11-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M11-04 | Kết nối Frontend | M11-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M11-05 | Kiểm thử end-to-end | M11-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M11-06 | Dọn code dư thừa | M11-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M11-07 | Kiểm thử regression | M11-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M11-08 | Independent review | M11-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV29 · Mở chat riêng từ Mobile và Web · REPLACE_WITH_API.** Chủ trì nghiệp vụ. Giữ UI chọn người. Chuẩn hóa adapter theo contract one-on-one và để Chat tìm/tạo hội thoại, chống tạo trùng.

- **File và symbol.** [database_schema_master.sql:193](../legacy_docs/database_schema_master.sql#L193) `Allow select for authenticated participants` · [go_database_client.dart:1075](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1075) `GoDatabaseClient.createChat` · [chat_service.go:38](../backend/services/chat/internal/service/chat_service.go#L38) `ChatService.CreateConversation` · [chat_repo.go:97](../backend/services/chat/internal/repository/chat_repo.go#L97) `ChatRepository.CreateConversation`
- **API.** POST /chats/conversations. Dùng ID thật server trả.
- **Nghiệm thu.** Người dùng mở được hội thoại riêng từ cả hai app. Khả năng tái sử dụng đúng một hội thoại cho mỗi cặp cần fixture gốc. 
- **Test case.** Lần giá trị type từ hai nút tạo chat. Trên DB thử, mở cùng cặp hai lần và đối chiếu ID hội thoại, số thành viên.
- **Phụ thuộc và điểm dễ lỗi.** ChatsRepository, ChatService, conversations, participants. Hai app gửi direct. Service chỉ nhận one-on-one hoặc group. Nhánh đổi direct trong repository nằm sau bước từ chối. Đường chia sẻ bài gọi thẳng repository với one-on-one.

**NV30 · Tạo nhóm và đọc trong phạm vi thành viên · KEEP_BE.** Chủ trì nghiệp vụ. Chat tạo nhóm và kiểm membership trước khi đọc lịch sử. Flutter hiển thị danh sách.

- **File và symbol.** [database_schema_master.sql:193](../legacy_docs/database_schema_master.sql#L193) `Allow select for authenticated participants` · [database_schema_master.sql:237](../legacy_docs/database_schema_master.sql#L237) `Allow select for authenticated participants` · [chat_service.go:359](../backend/services/chat/internal/service/chat_service.go#L359) `ChatService.GetConversationByID` · [chat_repo.go:159](../backend/services/chat/internal/repository/chat_repo.go#L159) `ChatRepository.ListConversations` · [chat_repo.go:77](../backend/services/chat/internal/repository/chat_repo.go#L77) `ChatRepository.CreateConversation`
- **API.** POST/GET /chats/conversations và GET /chats/conversations/:id/messages.
- **Nghiệm thu.** Giữ quan hệ thành viên khi tạo nhóm và giới hạn lịch sử ở nhóm đang tham gia. Phạm vi kết luận theo bản master. 
- **Test case.** Tạo nhóm A/B, đọc danh sách và lịch sử từ A rồi từ C ngoài nhóm. So ID người tạo và tập members.
- **Phụ thuộc và điểm dễ lỗi.** Chat, profiles, conversations, participants, messages. Nhóm ghi conversation và memberships cùng transaction. Danh sách, lịch sử và xem chi tiết có kiểm tra thành viên. DDL master có luật tương ứng.

**NV31 · Đổi tên, avatar, thêm và gỡ thành viên · KEEP_BOTH.** Chủ trì nghiệp vụ. Flutter ẩn action cho UX. Chat áp quyền leader/member theo thao tác ghi.

- **File và symbol.** [database_schema_master.sql:202](../legacy_docs/database_schema_master.sql#L202) `Allow insert for authenticated users` · [database_schema_master.sql:221](../legacy_docs/database_schema_master.sql#L221) `Allow delete for participant or leader` · [chat_service.go:196](../backend/services/chat/internal/service/chat_service.go#L196) `ChatService.UpdateConversation` · [chat_service.go:231](../backend/services/chat/internal/service/chat_service.go#L231) `ChatService.AddParticipants` · [chat_service.go:255](../backend/services/chat/internal/service/chat_service.go#L255) `ChatService.RemoveParticipant`
- **API.** PUT /chats/conversations/:id, POST/DELETE participants trên hội thoại.
- **Nghiệm thu.** Chốt quyền từng vai theo policy hiệu lực của bản gốc và ghi nhận quyền trưởng nhóm nếu là thay đổi chủ ý. 
- **Test case.** So bốn thao tác cho leader, thành viên thường và người ngoài trên cùng nhóm. Kiểm quyền sửa biệt danh riêng.
- **Phụ thuộc và điểm dễ lỗi.** Chat, group details Mobile/Web, conversation_participants. DDL master cho participant cập nhật conversation. Go dành sửa thông tin nhóm và thêm thành viên cho leader. Người dùng có thể tự rời.

**NV32 · Rời nhóm, kế nhiệm và đổi biệt danh · COMPLETE_BE.** Chủ trì nghiệp vụ. Chat cần cùng quy tắc rời nhóm và kế nhiệm trên mọi đường gọi. FE hiển thị leader server xác nhận.

- **File và symbol.** [database_schema_master.sql:37](../legacy_docs/database_schema_master.sql#L37) `public.conversations` · [chat_service.go:278](../backend/services/chat/internal/service/chat_service.go#L278) `ChatService.UpdateLeader` · [chat_service.go:432](../backend/services/chat/internal/service/chat_service.go#L432) `ChatService.UpdateNickname` · [chat_repo.go:427](../backend/services/chat/internal/repository/chat_repo.go#L427) `ChatRepository.DeleteConversation` · [chat_repo.go:519](../backend/services/chat/internal/repository/chat_repo.go#L519) `ChatRepository.RemoveParticipant`
- **API.** DELETE conversation hoặc participant, PUT leader/nickname hiện có.
- **Nghiệm thu.** Hai thao tác UI cùng có nghĩa rời nhóm phải giữ cùng quy tắc kế nhiệm. Thiếu quy tắc gốc về cách chọn người kế nhiệm và ai được đổi nickname của ai. 
- **Test case.** Cho leader rời qua mỗi đường trên hai nhóm giống nhau. Kiểm membership, leader_id, quyền của người kế tiếp và thông tin nickname sau tải lại.
- **Phụ thuộc và điểm dễ lỗi.** Chat, leader_id, participants, hub. RemoveParticipant bầu lại leader nếu cần. DeleteConversation bỏ membership của caller mà chưa bầu lại. Có chuyển leader và cập nhật nickname trong nhóm.

**NV57 · Khởi động Gateway và Chat, định tuyến share/read/reaction · COMPLETE_BE.** M1 chủ trì nghiệp vụ. M11 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Gateway và Chat đảm bảo route đăng ký được, forward đúng đích. Flutter dùng contract công khai.

- **File và symbol.** [gateway/cmd/server/main.go:149](../backend/services/gateway/cmd/server/main.go#L149) `main` · [gateway/cmd/server/main.go:159](../backend/services/gateway/cmd/server/main.go#L159) `main` · [chat/cmd/server/main.go:74](../backend/services/chat/cmd/server/main.go#L74) `main` · [chat/cmd/server/main.go:75](../backend/services/chat/cmd/server/main.go#L75) `main` · [test_e2e.py:55](../test_e2e.py#L55) `main`
- **API.** Dùng GET /health và các route share/read/reactions hiện có.
- **Nghiệm thu.** Hai tiến trình phải dựng hết router và phân phối đúng request. Đây là điều kiện chạy của hệ mới, chưa có Gateway cũ tương ứng. Mức cao phản ánh tác động tiềm tàng nếu khởi động lỗi. 
- **Test case.** Khởi động trên cấu hình thử tách biệt, lưu log trước/sau khi listen. Kiểm health rồi đối chiếu route đích của share, read và reaction.
- **Phụ thuộc và điểm dễ lỗi.** Gin, Gateway, Chat, Compose, test_e2e.py. Có hai cặp route POST dùng wildcard chồng lấn ở Gateway và Chat. Nếu Gin từ chối khi dựng cây route, các handler phía sau chưa thể phục vụ. Chưa có log khởi động tái xác nhận.

<a id="m12"></a>

## M12 · Tin nhắn, tệp, chia sẻ và reaction

**P1.** Xác nhận ID tin, từng người nhận và lời nhắn phụ. Phụ thuộc đầu vào M6-08, M7-08, M11-08. File đầu mối `backend/services/chat/internal/repository/chat_repo.go:273` · `backend/services/chat/internal/service/chat_service.go:325`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Chat xác nhận message ID, lịch sử và reaction. Flutter quản composer. Cache tin nhắn có thể khác lịch sử sau tải lại.
- **Rollback triển khai.** Quay về DTO chat cũ, giữ tin gửi thành công và tải lịch sử server để hòa cache.
- **DB.** Kiểm metadata attachments đang dùng. Tái sử dụng messages và reactions trước đề xuất schema mới.
- **API và các consumer.** [Contract M12](API_CONTRACT.md#m12).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M12-01 | Hoàn thiện Backend | M6-08, M7-08, M11-08 | Hoàn thành phần server đã duyệt của NV33, NV34, NV35, NV36. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M12-02 | Kiểm thử Backend | M12-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M12-03 | Xác nhận API contract | M12-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M12-04 | Kết nối Frontend | M12-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M12-05 | Kiểm thử end-to-end | M12-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M12-06 | Dọn code dư thừa | M12-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M12-07 | Kiểm thử regression | M12-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M12-08 | Independent review | M12-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV33 · Gửi, trả lời, sửa và xóa tin của mình · KEEP_BE.** Chủ trì nghiệp vụ. Chat chịu quyền chủ tin, kiểm reply và ghi message. Flutter giữ composer và draft.

- **File và symbol.** [database_schema_master.sql:241](../legacy_docs/database_schema_master.sql#L241) `Allow select for authenticated participants` · [database.spl:349](../legacy_docs/database.spl#L349) · [chat_service.go:64](../backend/services/chat/internal/service/chat_service.go#L64) `ChatService.SendMessage` · [chat_repo.go:273](../backend/services/chat/internal/repository/chat_repo.go#L273) `ChatRepository.CreateMessage` · [chat_repo.go:411](../backend/services/chat/internal/repository/chat_repo.go#L411) `ChatRepository.DeleteMessage` · [chat_repo.go:574](../backend/services/chat/internal/repository/chat_repo.go#L574) `ChatRepository.EditMessage`
- **API.** POST messages trong conversation, PUT/DELETE /chats/messages/:message_id.
- **Nghiệm thu.** Giữ ràng buộc sender và quyền chủ tin. Đánh giá giới hạn ở quyền ghi tin đã mô tả trong snapshot. 
- **Test case.** Đối chiếu send/reply/edit/delete với hai sender và hai hội thoại. Tải lại lịch sử sau xóa mềm.
- **Phụ thuộc và điểm dễ lỗi.** Chat, messages, conversations, Hub. Server kiểm người gửi thuộc nhóm khi gửi, parent hợp lệ cùng hội thoại, ghi tin và cập nhật hội thoại trong transaction. Sửa/xóa tin kiểm chủ tin.

**NV34 · Tệp đính kèm và tìm trong thư viện chat · COMPLETE_BE.** Chủ trì nghiệp vụ. Chat lưu metadata và lọc tệp theo type thống nhất. Flutter chọn/ghi âm rồi upload.

- **File và symbol.** [database.spl:145](../legacy_docs/database.spl#L145) · [chat_handler.go:76](../backend/services/chat/internal/handler/chat_handler.go#L76) `normalizeMessageType` · [chat_repo.go:630](../backend/services/chat/internal/repository/chat_repo.go#L630) `ChatRepository.GetChatMedia` · [chats_page.dart:1018](../frontend/web_app/lib/src/chats/view/chats_page.dart#L1018) `_ChatsPageState._pickFileAndSend`
- **API.** POST /storage/upload, POST messages và GET media trong conversation.
- **Nghiệm thu.** Tệp đã gửi phải tìm lại được qua bộ lọc phù hợp. Chốt các trường attachment, link preview cần bảo toàn. 
- **Test case.** Gửi một tài liệu, ảnh, video và voice. So URL/metadata giữa lịch sử, tìm kiếm và thư viện theo loại.
- **Phụ thuộc và điểm dễ lỗi.** Gateway upload, Web recorder/picker, messages, attachments. Web gửi tệp như tin text có URL. Bộ lọc file ở Go truy vấn loại file. Lịch sử có thể hiện tin trong khi thư viện tệp bỏ qua. Chưa thấy CRUD metadata attachments như schema cũ.

**NV35 · Lưu reaction và quyền người thả · KEEP_BE.** Chủ trì nghiệp vụ. Chat ghi reaction theo caller và tin, dữ liệu tải lại từ server.

- **File và symbol.** [database_schema_master.sql:68](../legacy_docs/database_schema_master.sql#L68) `public.message_reactions` · [database_schema_master.sql:351](../legacy_docs/database_schema_master.sql#L351) `Allow insert reactions for conversation participants` · [chat_service.go:112](../backend/services/chat/internal/service/chat_service.go#L112) `ChatService.AddReaction` · [chat_repo.go:393](../backend/services/chat/internal/repository/chat_repo.go#L393) `ChatRepository.AddReaction` · [chat_repo.go:593](../backend/services/chat/internal/repository/chat_repo.go#L593) `ChatRepository.RemoveReaction`
- **API.** POST/DELETE /chats/messages/:id/reactions.
- **Nghiệm thu.** Giữ tối đa một emoji cho mỗi người/tin và chỉ chủ thay/xóa. Phát tới client được tính ở M13. 
- **Test case.** Hai người thả trên cùng tin. Một người đổi rồi bỏ emoji. So hai hàng và kết quả sau tải lại.
- **Phụ thuộc và điểm dễ lỗi.** Chat, message_reactions, participants. Go kiểm membership rồi upsert theo message/user, xóa reaction theo caller. Luật unique và quyền chủ reaction có trong DDL.

**NV36 · Chia sẻ bài và xác nhận lời nhắn phụ · REPLACE_WITH_API.** Chủ trì nghiệp vụ. Bỏ dựng lịch sử đã gửi từ bản tin cục bộ khi API xác nhận được ID và trạng thái từng lời nhắn. FE được giữ trạng thái đang gửi.

- **File và symbol.** [chat_handler.go:587](../backend/services/chat/internal/handler/chat_handler.go#L587) `ChatHandler.SharePost` · [chat_service.go:325](../backend/services/chat/internal/service/chat_service.go#L325) `ChatService.SharePost` · [chat_service.go:352](../backend/services/chat/internal/service/chat_service.go#L352) `ChatService.SharePost` · [go_database_client.dart:723](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L723) `GoDatabaseClient.sharePost`
- **API.** POST /posts/:id/share. Mở rộng response cho kết quả lời nhắn phụ.
- **Nghiệm thu.** Server xác nhận từng tin và từng người nhận. Client chỉ đánh dấu đã gửi theo ID/kết quả thực tế. Thiếu triển khai gốc để chốt tính nguyên tử của share nhiều người. 
- **Test case.** Chia sẻ với hai người nhận và một lời nhắn trong môi trường thử có lỗi ghi giả lập. So ID, kết quả từng người, cache ngay sau gửi và lịch sử sau mở lại.
- **Phụ thuộc và điểm dễ lỗi.** Chat, PostsRepository, messages, cache Flutter, WS. Go trả tin share đã lưu nhưng bỏ qua lỗi gửi lời nhắn phụ. Adapter dùng tin và ID do client cung cấp để dựng lịch sử trong cache. Màn hình có thể báo gửi lời nhắn dù DB thiếu tin đó.

<a id="m13"></a>

## M13 · WebSocket, typing và trạng thái đọc

**P1.** Đồng bộ socket và mốc đọc ở hai client. Phụ thuộc đầu vào M11-08, M12-08. File đầu mối `backend/services/chat/internal/websocket/hub.go:37` · `frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart:24`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Hub phân phối sự kiện theo user. Flutter quản vòng đời kết nối và cập nhật màn hình. Mất event khi nối lại hoặc chuyển thiết bị.
- **Rollback triển khai.** Khôi phục version Hub/adapter tương thích, tải bù lịch sử và mốc đã lưu.
- **DB.** Tái sử dụng participants.last_read_message_id. Kiểm đúng hội thoại và tính đơn điệu trong transaction.
- **API và các consumer.** [Contract M13](API_CONTRACT.md#m13).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M13-01 | Hoàn thiện Backend | M11-08, M12-08 | Hoàn thành phần server đã duyệt của NV37, NV38, NV39. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M13-02 | Kiểm thử Backend | M13-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M13-03 | Xác nhận API contract | M13-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M13-04 | Kết nối Frontend | M13-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M13-05 | Kiểm thử end-to-end | M13-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M13-06 | Dọn code dư thừa | M13-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M13-07 | Kiểm thử regression | M13-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M13-08 | Independent review | M13-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV37 · Mở socket sau đăng nhập, nhận sự kiện và nhiều thiết bị · KEEP_BOTH.** Chủ trì nghiệp vụ. Flutter mở lại socket và đồng bộ cache khi phiên đổi. Hub chịu đăng ký, fan-out và quy tắc nhiều thiết bị.

- **File và symbol.** [go_api_client.dart:104](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L104) `GoApiClient.setTokens` · [go_api_client.dart:269](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L269) `GoApiClient.register` · [go_api_client.dart:905](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L905) `GoApiClient._saveTokensFromResponse` · [go_database_client.dart:24](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L24) `GoDatabaseClient._initWebSocketListener` · [hub.go:37](../backend/services/chat/internal/websocket/hub.go#L37) `Hub.Run`
- **API.** WS /ws/chat và HTTP lịch sử để tải bù.
- **Nghiệm thu.** Hai entry vào phiên phải có trạng thái kết nối nhất quán. Chốt số thiết bị phải nhận event và cơ chế tải bù theo yêu cầu sản phẩm. 
- **Test case.** Theo chuỗi đăng nhập mới, mở lại và kết nối từ hai thiết bị. Quan sát event phát, event nhận và state sau reconnect cho từng loại.
- **Phụ thuộc và điểm dễ lỗi.** GoApiClient, GoDatabaseClient, Redis/JWT, Chat Hub. Khôi phục qua setTokens có mở WS. Nhánh login/register gán token trực tiếp. Hub giữ một kết nối mỗi user. Adapter chưa xử lý đủ reaction, đọc và đổi leader.

**NV38 · Mốc đã đọc và dấu đã xem · COMPLETE_BE.** Chủ trì nghiệp vụ. Chat kiểm mốc thuộc hội thoại, ghi mốc tiến tới và trả mốc theo participant. Flutter hiển thị từ payload và read_receipt.

- **File và symbol.** [database_schema_master.sql:45](../legacy_docs/database_schema_master.sql#L45) `public.participants` · [chat_repo.go:403](../backend/services/chat/internal/repository/chat_repo.go#L403) `ChatRepository.UpdateLastRead` · [chat_repo.go:462](../backend/services/chat/internal/repository/chat_repo.go#L462) `ChatRepository.GetParticipants` · [go_database_client.dart:1266](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1266) `GoDatabaseClient._mapUser` · [message_bubble.dart:44](../frontend/mobile_app/lib/chats/chat/widgets/message_bubble.dart#L44) `MessageBubble.hasRead`
- **API.** POST /chats/messages/:message_id/read, GET participants, WS /ws/chat.
- **Nghiệm thu.** Một mốc đọc hợp lệ trong đúng hội thoại phải chi phối unread ở inbox và dấu xem trên hai app. 
- **Test case.** Đọc đến tin thứ hai rồi mở lại trên thiết bị khác. So mốc DB, payload participant, badge và dấu xem. Kiểm hành vi với mốc cũ hoặc tin thuộc nhóm khác bằng fixture.
- **Phụ thuộc và điểm dễ lỗi.** participants, messages, WS read_receipt, UI Mobile/Web. Server ghi last_read_message_id, participant API và adapter thiếu trường đó. Flutter suy ra dấu xem từ danh sách tin cục bộ. Đường nhận cả conversation và message chưa bảo đảm cùng nhóm hoặc mốc chỉ tiến.

**NV39 · Đang nhập tin · KEEP_BOTH.** Chủ trì nghiệp vụ. FE phát trạng thái tương tác tạm thời. Chat giới hạn người nhận theo membership, chuyển tiếp tín hiệu.

- **File và symbol.** [chat_service.go:477](../backend/services/chat/internal/service/chat_service.go#L477) `ChatService.BroadcastTyping` · [hub.go:18](../backend/services/chat/internal/websocket/hub.go#L18) `Client` · [go_database_client.dart:24](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L24) `GoDatabaseClient._initWebSocketListener`
- **API.** WS /ws/chat hoặc POST typing của conversation.
- **Nghiệm thu.** Xác định thời điểm bắt đầu/dừng, thời hạn và nhóm người nhận của bản gốc. 
- **Test case.** Thu đặc tả hoặc trace đã ẩn danh của bản gốc. So lúc nhập, dừng, đóng màn hình và mất kết nối.
- **Phụ thuộc và điểm dễ lỗi.** Chat Hub, participants, callback Flutter. Có tín hiệu typing trên REST/WS sau kiểm membership, Flutter nhận user_typing. Thiếu giao thức và quy tắc hết hiệu lực cũ.

<a id="m14"></a>

## M14 · Thông báo trong ứng dụng và push

**P2.** Kiểm inbox và vòng đời token nếu giữ push. Phụ thuộc đầu vào M5-08, M8-08, M9-08. File đầu mối `backend/services/post/internal/repository/post_repo.go:881` · `frontend/mobile_app/lib/feed/widgets/feed_app_bar.dart:23`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Flutter xin quyền thiết bị. Go lưu recipient và quyết định phát thông báo. Token đổi hoặc badge cũ có thể làm mất thông báo.
- **Rollback triển khai.** Tắt đăng ký/gửi push mới, giữ inbox và các trạng thái đã đọc.
- **DB.** notifications đã có. Chỉ đề xuất bảng token đa thiết bị sau khi xác nhận FCM và chính sách revoke.
- **API và các consumer.** [Contract M14](API_CONTRACT.md#m14).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M14-01 | Hoàn thiện Backend | M5-08, M8-08, M9-08 | Hoàn thành phần server đã duyệt của NV42, NV43. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M14-02 | Kiểm thử Backend | M14-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M14-03 | Xác nhận API contract | M14-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M14-04 | Kết nối Frontend | M14-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M14-05 | Kiểm thử end-to-end | M14-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M14-06 | Dọn code dư thừa | M14-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M14-07 | Kiểm thử regression | M14-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M14-08 | Independent review | M14-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV42 · Quyền nhận push và token thiết bị · NEED_REVIEW.** Chủ trì nghiệp vụ. Nếu giữ push, thiết bị xin quyền/lấy token. Backend quản đăng ký thiết bị và giao push, tách khỏi hộp thông báo.

- **File và symbol.** [firebase_notifications_client.dart:18](../legacy_docs/legacy_packages/firebase_notifications_client/lib/src/firebase_notifications_client.dart#L18) `FirebaseNotificationsClient.onTokenRefresh` · [auth_handler.go:27](../backend/services/identity/internal/handler/auth_handler.go#L27) `RegisterRequest` · [notifications_cubit.dart:17](../frontend/mobile_app/lib/notifications/cubit/notifications_cubit.dart#L17) `NotificationsCubit.fetchNotifications` · [firebase_notifications_client.dart:23](../legacy_docs/legacy_packages/firebase_notifications_client/lib/src/firebase_notifications_client.dart#L23) `FirebaseNotificationsClient.requestPermission`
- **API.** Đề xuất API đăng ký/thu hồi token theo thiết bị.
- **Nghiệm thu.** Bảo toàn vòng đời token thiết bị nếu giữ push. Chưa đủ mã gốc để khẳng định hành vi sender phía server. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Đối chiếu cho phép/từ chối, đổi token và đăng xuất. Thu thêm sender cũ trước khi đặt tiêu chí push đầu cuối.
- **Phụ thuộc và điểm dễ lỗi.** FirebaseMessaging, Identity, thiết bị thật, quyền hệ điều hành. SDK Firebase cũ xin quyền, lấy và theo dõi refresh token. Hiện còn trường push_token và hộp tin in-app. Chưa tìm được luồng đăng ký/làm mới token hay gửi FCM trong app mới.

**NV43 · Thông báo trong app và badge · KEEP_BOTH.** Chủ trì nghiệp vụ. Server tạo, đếm, đánh dấu thông báo theo recipient. Cubit hiển thị badge và đồng bộ lại sau thao tác.

- **File và symbol.** [identity_repo.go:272](../backend/services/identity/internal/repository/identity_repo.go#L272) `IdentityRepository.FollowUser` · [post_repo.go:198](../backend/services/post/internal/repository/post_repo.go#L198) `PostRepository.ToggleLike` · [post_repo.go:262](../backend/services/post/internal/repository/post_repo.go#L262) `PostRepository.CreateComment` · [post_repo.go:881](../backend/services/post/internal/repository/post_repo.go#L881) `PostRepository.ListNotifications` · [notifications_cubit.dart:49](../frontend/mobile_app/lib/notifications/cubit/notifications_cubit.dart#L49) `NotificationsCubit.markAsRead`
- **API.** GET /notifications và /notifications/unread-count, PUT read-all hoặc :id/read.
- **Nghiệm thu.** Xác lập sự kiện nào tạo thông báo, cách tính chưa đọc và nền tảng hỗ trợ từ bản gốc. 
- **Test case.** Tạo từng sự kiện với hai user, so danh sách, mark một/tất cả và count sau đăng nhập lại. Truy producer cho từng enum.
- **Phụ thuộc và điểm dễ lỗi.** Identity, Post, notifications, Mobile Cubit. Follow, like và comment có producer. Mobile có list, mark, count. Không thấy producer cho toàn bộ enum hay màn hình tương ứng trên Web. Thiếu bảng/luật in-app cũ.

<a id="m15"></a>

## M15 · Báo cáo và thao tác quản trị

**P1.** Đối soát report từ AI, resolve và audit. Phụ thuộc đầu vào M4-08, M7-08, M8-08, M10-08, M17-08. File đầu mối `backend/services/admin/internal/repository/admin_repo.go:467`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Admin quyết định report, xử lý nội dung và thay đổi trạng thái tài khoản. Resolve lặp có thể tác động hai lần lên đích.
- **Rollback triển khai.** Tắt producer mới, giữ hàng đợi pending. Đối soát tác động lên user/nội dung trước hoàn tác thủ công.
- **DB.** Dùng reports và moderation_logs. Thiết kế chống trùng report tự động phải giữ được report thủ công của nhiều người.
- **API và các consumer.** [Contract M15](API_CONTRACT.md#m15).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M15-01 | Hoàn thiện Backend | M4-08, M7-08, M8-08, M10-08, M17-08 | Hoàn thành phần server đã duyệt của NV44, NV45, NV46, NV47, NV48. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M15-02 | Kiểm thử Backend | M15-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M15-03 | Xác nhận API contract | M15-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M15-04 | Kết nối Frontend | M15-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M15-05 | Kiểm thử end-to-end | M15-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M15-06 | Dọn code dư thừa | M15-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M15-07 | Kiểm thử regression | M15-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M15-08 | Independent review | M15-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV44 · Người dùng tạo report · KEEP_BE.** Chủ trì nghiệp vụ. Admin ghi reporter từ JWT và trạng thái ban đầu. FE thu reason và target.

- **File và symbol.** [database_schema_master.sql:109](../legacy_docs/database_schema_master.sql#L109) `public.reports` · [admin_handler.go:298](../backend/services/admin/internal/handler/admin_handler.go#L298) `AdminHandler.CreateReport` · [admin_repo.go:576](../backend/services/admin/internal/repository/admin_repo.go#L576) `AdminRepository.CreateReport`
- **API.** POST /reports.
- **Nghiệm thu.** Bảo toàn loại target, reason và trạng thái ban đầu. 
- **Test case.** Tạo report thử cho bốn loại, đối chiếu reporter, reason và trạng thái pending trong danh sách quản trị.
- **Phụ thuộc và điểm dễ lỗi.** Flutter report UI, Admin, reports. Handler lấy reporter từ JWT, kiểm loại target/UUID và lưu pending. DDL cũ ghi bốn loại đích và pending. Kiểm tồn tại đích và chống trùng thủ công chưa có chuẩn cũ.

**NV45 · AI tạo report khi bình luận bị gắn cờ · COMPLETE_BE.** Chủ trì nghiệp vụ. Post/Admin cần nối sự kiện kiểm duyệt sang tạo report theo đích nếu giữ hành vi worker cũ. FE chỉ truy vấn hàng đợi.

- **File và symbol.** [moderator.py:132](../legacy_docs/legacy_ai/moderator.py#L132) `create_auto_report` · [moderator.py:208](../legacy_docs/legacy_ai/moderator.py#L208) `run_moderator` · [post_service.go:88](../backend/services/post/internal/service/post_service.go#L88) `PostService.CreateComment` · [admin_service.go:124](../backend/services/admin/internal/service/admin_service.go#L124) `AdminService.BatchModerateComments` · [admin_repo.go:576](../backend/services/admin/internal/repository/admin_repo.go#L576) `AdminRepository.CreateReport`
- **API.** Dùng đường ghi nội bộ idempotent. GET /admin/reports để đọc.
- **Nghiệm thu.** Nếu giữ queue cũ, bình luận cần duyệt phải đến được hàng đợi và chấm lại không nhân đôi report. 
- **Test case.** Dùng ba kết quả AI cố định approved/manual_review/blocked. So số report trước/sau tạo và chấm lại cùng comment.
- **Phụ thuộc và điểm dễ lỗi.** AI, Post, Admin, comments, reports. Worker cũ có hàm kiểm report theo đích rồi tạo pending cho blocked/manual_review. Go ghi trạng thái kiểm duyệt nhưng chưa tìm thấy lời gọi tạo report tương ứng. Worker cần cấu hình Supabase để chạy nhánh này.

**NV46 · Xử lý report và tác động lên đối tượng · COMPLETE_BE.** Chủ trì nghiệp vụ. Admin phải quyết định transition, tác động đích và kết quả lặp. Dashboard chỉ gửi action.

- **File và symbol.** [database_schema_master.sql:116](../legacy_docs/database_schema_master.sql#L116) `public.reports` · [admin_handler.go:234](../backend/services/admin/internal/handler/admin_handler.go#L234) `AdminHandler.ResolveReport` · [admin_repo.go:467](../backend/services/admin/internal/repository/admin_repo.go#L467) `AdminRepository.ResolveReportWithAction`
- **API.** PUT /admin/reports/:id/resolve.
- **Nghiệm thu.** Chốt chuyển trạng thái hợp lệ, kết quả khi target đã mất và hành vi khi thao tác lặp. Audit phải phản ánh tác động thật. 
- **Test case.** Đối chiếu reject, approve giữ đích, approve xóa đích và resolve lặp trên dữ liệu thử. Kiểm hàng, session, file và audit liên quan.
- **Phụ thuộc và điểm dễ lỗi.** Admin, reports, bảng đích, Redis, uploads, audit. Có approved/rejected và resolved_at. Chỉ approved kèm delete_target mới xóa nội dung hoặc khóa user. Update chưa ràng buộc pending. Chưa có handler cũ cho phép kết luận xử lý lại.

**NV47 · Quản lý người dùng và khóa tài khoản · KEEP_BE.** Chủ trì nghiệp vụ. Admin kiểm role/target và thu hồi phiên. Dashboard giữ optimistic state có rollback.

- **File và symbol.** [Users.tsx:82](../frontend/admin_dashboard/src/pages/Users.tsx#L82) · [admin_repo.go:242](../backend/services/admin/internal/repository/admin_repo.go#L242) `AdminRepository.SetUserBlocked` · [admin_service.go:54](../backend/services/admin/internal/service/admin_service.go#L54) `AdminService.SetUserBlocked`
- **API.** GET /admin/users và PUT /admin/users/:id/block.
- **Nghiệm thu.** Xác nhận quyền admin/moderator và phạm vi thu hồi phiên khi khóa/mở khóa. 
- **Test case.** Lập ma trận actor/target và kiểm phiên đã có trước/sau khóa, mở khóa trên DB thử. Thu thêm policy hoặc test gốc.
- **Phụ thuộc và điểm dễ lỗi.** Dashboard, Admin, users/profiles, Redis, Identity. Dashboard đổi state trước. Go chặn tự khóa/khóa admin, ghi hai bảng, thu hồi refresh, cập nhật Redis. Chưa có policy admin gốc để so.

**NV48 · Duyệt tay, tìm và xóa nội dung · KEEP_BE.** Chủ trì nghiệp vụ. Admin áp quyết định tay, xóa và audit. Dashboard hiển thị trạng thái, bộ lọc và xác nhận.

- **File và symbol.** [database.spl:310](../legacy_docs/database.spl#L310) · [database_schema_master.sql:100](../legacy_docs/database_schema_master.sql#L100) `public.comments` · [admin_repo.go:390](../backend/services/admin/internal/repository/admin_repo.go#L390) `AdminRepository.UpdateCommentAction` · [admin_repo.go:731](../backend/services/admin/internal/repository/admin_repo.go#L731) `AdminRepository.UpdatePostAction` · [admin_repo.go:880](../backend/services/admin/internal/repository/admin_repo.go#L880) `AdminRepository.UpdateStoryAction`
- **API.** Tái sử dụng các route action, list, DELETE theo posts/stories/comments của Admin.
- **Nghiệm thu.** Bảo toàn kết quả phân loại và phân biệt quyết định tay với điểm mô hình theo quy ước đã duyệt. 
- **Test case.** Chấm rồi duyệt tay một mẫu mỗi loại, so score/reason, người thao tác, file và kết quả hiển thị sau xóa.
- **Phụ thuộc và điểm dễ lỗi.** Admin UI, Admin, audit, uploads. Có bộ lọc, approve/block và xóa ba loại. Duyệt tay giữ điểm cũ cho comment nhưng ghi 0/100 cho post/story. Snapshot cũ chỉ mô tả một phần quyền và cột.

<a id="m16"></a>

## M16 · Thống kê quản trị, audit và đánh giá AI

**P2.** Chốt định nghĩa chỉ số và số đếm batch. Phụ thuộc đầu vào M15-08, M17-08, M18-08. File đầu mối `backend/services/admin/internal/repository/admin_repo.go:92` · `ai_service/AIModel/api.py:162`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Admin tổng hợp SQL và audit. Dashboard chỉ trình bày. Count thành công và audit có thể lệch nhau.
- **Rollback triển khai.** Phục hồi phép tổng hợp cũ, giữ dữ liệu audit để tính lại.
- **DB.** Dùng moderation_logs và bảng nội dung. So theo loại target, ngày và múi giờ.
- **API và các consumer.** [Contract M16](API_CONTRACT.md#m16).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M16-01 | Hoàn thiện Backend | M15-08, M17-08, M18-08 | Hoàn thành phần server đã duyệt của NV49, NV50, NV56. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M16-02 | Kiểm thử Backend | M16-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M16-03 | Xác nhận API contract | M16-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M16-04 | Kết nối Frontend | M16-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M16-05 | Kiểm thử end-to-end | M16-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M16-06 | Dọn code dư thừa | M16-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M16-07 | Kiểm thử regression | M16-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M16-08 | Independent review | M16-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV49 · Chấm lô và nhật ký kiểm duyệt · COMPLETE_BE.** Chủ trì nghiệp vụ. Admin tổng hợp số bản ghi xử lý thật, lỗi từng mục và audit. Python chỉ cung cấp kết quả dự đoán.

- **File và symbol.** [media_moderator.py:12](../legacy_docs/legacy_ai/media_moderator.py#L12) `_save_media_result` · [admin_service.go:124](../backend/services/admin/internal/service/admin_service.go#L124) `AdminService.BatchModerateComments` · [admin_service.go:160](../backend/services/admin/internal/service/admin_service.go#L160) `AdminService.BatchModeratePosts` · [admin_repo.go:567](../backend/services/admin/internal/repository/admin_repo.go#L567) `AdminRepository.UpdateCommentModeration` · [admin_repo.go:744](../backend/services/admin/internal/repository/admin_repo.go#L744) `AdminRepository.UpdatePostModeration` · [admin_repo.go:893](../backend/services/admin/internal/repository/admin_repo.go#L893) `AdminRepository.UpdateStoryModeration`
- **API.** POST batch-moderate theo từng loại. Bổ sung số thành công/bỏ qua/lỗi.
- **Nghiệm thu.** Xác nhận kết quả từng mục, số thành công và chính sách lưu vết nhất quán giữa các target. 
- **Test case.** Chạy bộ mẫu với một lỗi dự đoán/ghi có kiểm soát. So tổng được chọn, số hàng thực đổi và số log theo loại.
- **Phụ thuộc và điểm dễ lỗi.** Dashboard, Admin, AI, moderation_logs. Batch tối đa 100, có nhánh bỏ qua lỗi từng dòng. Count trả về có thể gồm mục chưa cập nhật. Post/story ghi audit, nhánh batch comment không gọi LogModeration.

**NV50 · Dashboard, biểu đồ, summary và playground · COMPLETE_BE.** Chủ trì nghiệp vụ. Admin định nghĩa dataset, múi giờ và phạm vi biểu đồ. Dashboard chỉ dựng đồ thị. Python cung cấp metrics.

- **File và symbol.** [Dashboard.tsx:57](../frontend/admin_dashboard/src/pages/Dashboard.tsx#L57) · [admin_repo.go:92](../backend/services/admin/internal/repository/admin_repo.go#L92) `AdminRepository.GetDashboardStats` · [admin_repo.go:141](../backend/services/admin/internal/repository/admin_repo.go#L141) `AdminRepository.GetDashboardCharts` · [admin_repo.go:321](../backend/services/admin/internal/repository/admin_repo.go#L321) `AdminRepository.GetModerationSummary` · [AIEvaluation.tsx:46](../frontend/admin_dashboard/src/pages/AIEvaluation.tsx#L46)
- **API.** GET /admin/dashboard/stats, /charts và /admin/moderation/summary.
- **Nghiệm thu.** Định nghĩa các loại nội dung, khoảng ngày, múi giờ và nguồn metrics trước khi so số liệu. 
- **Test case.** Tạo fixture có một vi phạm cho từng loại trong cùng ngày. So tổng, biểu đồ, summary và kết quả playground với định nghĩa chỉ số.
- **Phụ thuộc và điểm dễ lỗi.** Dashboard, Admin SQL, AI API, thời gian hệ thống. Tổng blocked có story, một số chuỗi biểu đồ chỉ lấy post/comment. Playground gọi predict và metrics. Đề cương không đủ công thức gốc.

**NV56 · Huấn luyện và nguồn gốc chỉ số · NEED_REVIEW.** M18 chủ trì nghiệp vụ. M16 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Train và đo thuộc pipeline Python. Go không huấn luyện. Dashboard đọc chỉ số đã gắn model/version.

- **File và symbol.** [trainModel.py:46](../ai_service/AIModel/trainModel.py#L46) `main` · [api.py:162](../ai_service/AIModel/api.py#L162) `get_metrics_payload` · [AIEvaluation.tsx:46](../frontend/admin_dashboard/src/pages/AIEvaluation.tsx#L46)
- **API.** Tái sử dụng metrics, đề xuất trường phiên bản và nguồn số liệu.
- **Nghiệm thu.** Liên kết mỗi chỉ số với đúng tập đánh giá, phiên bản model và lần train. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Thu manifest/checksum mẫu, model và metrics của cùng lần train. So API khi có/thiếu tệp với báo cáo của lần chạy.
- **Phụ thuộc và điểm dễ lỗi.** CSV, scikit-learn, joblib, metrics, dashboard. Có chia tập, train và tính nhiều chỉ số. API đọc tệp metrics hoặc trả fallback. Thiếu pipeline cũ và run manifest gắn kết quả với model hiện có.

<a id="m23"></a>

## M23 · PowerSync, Remote Config, lưu trữ cũ

**P2.** Chốt phạm vi offline, config và kho lưu phiên. Phụ thuộc đầu vào M4-08. File đầu mối `legacy_docs/legacy_packages/powersync_repository/lib/src/powersync_repository.dart:144`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Quyết định giữ PowerSync/Firebase theo chức năng còn cam kết. Storage và config cục bộ thuộc thiết bị. Gỡ adapter có thể làm mất hàng đợi offline hoặc phiên cũ.
- **Rollback triển khai.** Dừng replay có kiểm soát, giữ hàng đợi và phiên cũ cho lần mở lại.
- **DB.** Chỉ đề xuất kho idempotency nếu quyết định giữ replay. Kiểm pending writes trên thiết bị.
- **API và các consumer.** [Contract M23](API_CONTRACT.md#m23).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M23-01 | Hoàn thiện Backend | M4-08 | Hoàn thành phần server đã duyệt của NV01, NV02, NV03, NV04. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M23-02 | Kiểm thử Backend | M23-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M23-03 | Xác nhận API contract | M23-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M23-04 | Kết nối Frontend | M23-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M23-05 | Kiểm thử end-to-end | M23-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M23-06 | Dọn code dư thừa | M23-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M23-07 | Kiểm thử regression | M23-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M23-08 | Independent review | M23-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV01 · Offline và replay · KEEP_FE.** Chủ trì nghiệp vụ. Hàng đợi ghi bền và trạng thái chờ đồng bộ thuộc thiết bị. Go xác nhận mỗi mutation và khử gửi lại.

- **File và symbol.** [powersync_repository.dart:144](../legacy_docs/legacy_packages/powersync_repository/lib/src/powersync_repository.dart#L144) `SupabaseConnector.uploadData` · [go_database_client.dart:129](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L129) `GoDatabaseClient._fetchProfileCached`
- **API.** Đề xuất bổ sung khóa idempotency cho các API ghi nếu giữ offline.
- **Nghiệm thu.** Nếu giữ chế độ offline của bản gốc, thao tác đang chờ phải sống qua việc đóng app và đồng bộ lại theo thứ tự. 
- **Test case.** So một lần ghi offline, mở lại rồi online trên hai phiên bản có dữ liệu thử. Kiểm số lần ghi và xử lý lỗi fatal so với lỗi có thể retry.
- **Phụ thuộc và điểm dễ lỗi.** SQLite/PowerSync, PostgREST cũ, repository Flutter. PowerSync gửi CRUD theo thứ tự và complete transaction sau xử lý. Flutter hiện có cache đọc và gọi HTTP trực tiếp.

**NV02 · Remote Config · NEED_REVIEW.** Chủ trì nghiệp vụ. Xác nhận còn consumer của flag. Nếu giữ, FE kích hoạt và cache, nguồn cấu hình cấp phiên bản.

- **File và symbol.** [firebase_remote_config_repository.dart:82](../legacy_docs/legacy_packages/firebase_remote_config_repository/lib/src/firebase_remote_config_repository.dart#L82) `FirebaseRemoteConfigRepository._initializeRemoteConfig` · [main_development.dart:13](../frontend/mobile_app/lib/main_development.dart#L13) `main`
- **API.** Chưa cần mở API flag trước khi có danh sách khóa đang dùng.
- **Nghiệm thu.** Nếu tiếp tục dùng flag, giá trị và thay đổi phải tới được consumer đang chạy. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Truy enum/key và subscriber cũ. Đổi một flag thử, so hành vi trước/sau activate.
- **Phụ thuộc và điểm dễ lỗi.** Firebase Remote Config, cấu hình Flutter. Gói Firebase cũ fetch/activate, đọc bool/string và phát cập nhật. Entry hiện tại không đăng ký nguồn flag từ xa.

**NV03 · Kho lưu phiên trên thiết bị · KEEP_FE.** Chủ trì nghiệp vụ. Lưu, đọc và xóa token trên thiết bị thuộc adapter phiên. Go chỉ quản lý tính hợp lệ của phiên.

- **File và symbol.** [secure_storage.dart:27](../legacy_docs/legacy_packages/secure_storage/lib/src/secure_storage.dart#L27) `SecureStorage.read` · [main_development.dart:18](../frontend/mobile_app/lib/main_development.dart#L18) `main`
- **API.** Dùng POST /auth/refresh và /auth/logout.
- **Nghiệm thu.** Xác định loại dữ liệu và kho lưu thực sự của bản phát hành gốc trước khi đánh giá tương đương. 
- **Test case.** Lấy composition root và manifest của đúng flavor cũ, đối chiếu đường đọc/ghi khi login và logout.
- **Phụ thuộc và điểm dễ lỗi.** Storage, token_storage, vòng đời phiên. Có implementation secure storage cũ. Entry mới lưu cặp token trong SharedPreferences. Thiếu entry gốc chứng minh adapter nào đã được chọn.

**NV04 · Cấu hình các flavor · KEEP_FE.** Chủ trì nghiệp vụ. Chọn API_BASE_URL theo flavor thuộc build Flutter. URL nội bộ giữa các service thuộc cấu hình triển khai.

- **File và symbol.** [powersync_repository.dart:253](../legacy_docs/legacy_packages/powersync_repository/lib/src/powersync_repository.dart#L253) `PowerSyncRepository._loadSupabase` · [go_api_client.dart:53](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L53) `GoApiClient._defaultBaseUrl` · [env.dart:3](../legacy_docs/legacy_packages/env/lib/src/env.dart#L3)
- **API.** Không cần API.
- **Nghiệm thu.** Chốt danh mục cấu hình cần cho từng flavor từ một bản gốc nhất quán. 
- **Test case.** Đối chiếu tên khóa trong manifest build và entry của cùng commit, không xuất giá trị.
- **Phụ thuộc và điểm dễ lỗi.** env, auth, DB, build Flutter. Connector lưu lại gọi các khóa Supabase/PowerSync. Enum env đi kèm không còn đủ các khóa này. Client hiện dùng API_BASE_URL.

<a id="m24"></a>

## M24 · Các đối tượng SQL ngoài luồng đã nối

**P2.** Tìm owner và consumer của bảng/worker chưa nối. Phụ thuộc đầu vào M10-08, M12-08, M17-08, M19-08. File đầu mối `backend/migrations/00002_post_schema.sql:114` · `backend/migrations/00003_chat_schema.sql:88`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Xác minh bảng và consumer thực tế với chủ dữ liệu trước quyết định giữ hoặc bỏ. Job bên ngoài có thể còn dùng bảng.
- **Rollback triển khai.** Giữ reader/writer cũ và snapshot kiểm được khả năng phục hồi.
- **DB.** Giữ các bảng hiện tại. Mọi đề xuất drop cần kiểm dữ liệu, backup, consumer ngoài repo và phê duyệt riêng.
- **API và các consumer.** [Contract M24](API_CONTRACT.md#m24).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M24-01 | Hoàn thiện Backend | M10-08, M12-08, M17-08, M19-08 | Hoàn thành phần server đã duyệt của NV28, NV54, NV61, NV62. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M24-02 | Kiểm thử Backend | M24-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M24-03 | Xác nhận API contract | M24-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M24-04 | Kết nối Frontend | M24-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M24-05 | Kiểm thử end-to-end | M24-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M24-06 | Dọn code dư thừa | M24-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M24-07 | Kiểm thử regression | M24-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M24-08 | Independent review | M24-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV28 · Poll, Q&A, countdown · NEED_REVIEW.** M10 chủ trì nghiệp vụ. M24 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Chốt phạm vi widget. Editor dựng giao diện. Nếu nhận, Post xác nhận mỗi phản hồi và tổng hợp kết quả.

- **File và symbol.** [database_schema_master.sql:436](../legacy_docs/database_schema_master.sql#L436) `public.story_interactions` · [00002_post_schema.sql:114](../backend/migrations/00002_post_schema.sql#L114) `story_interactions` · [post/cmd/server/main.go:84](../backend/services/post/cmd/server/main.go#L84) `main`
- **API.** Đề xuất submit/update và đọc kết quả theo story/widget.
- **Nghiệm thu.** Nếu nhận proposal, giới hạn một phản hồi theo story/user/widget và sửa đúng owner. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Tra màn hình release gốc. Kiểm luồng submit/read/update từng loại widget.
- **Phụ thuộc và điểm dễ lỗi.** story_interactions, Post, editor. Cả hai đời có DDL; mới chưa có adapter ghi/đọc response_data. DDL cũ nằm trong proposal, chưa xác nhận UI đã phát hành. Phần đối chiếu với sản phẩm phát hành vì thế còn mở.

**NV54 · Lưu bằng chứng kiểm duyệt theo tệp · COMPLETE_BE.** M17 chủ trì nghiệp vụ. M24 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Post/Admin lưu kết quả theo tệp và liên kết target, giữ các bản ghi cần cho audit.

- **File và symbol.** [media_moderator.py:12](../legacy_docs/legacy_ai/media_moderator.py#L12) `_save_media_result` · [moderation.go:323](../backend/core/moderation/moderation.go#L323) `Client.CheckMediaList` · [00002_post_schema.sql:125](../backend/migrations/00002_post_schema.sql#L125) `media_moderation_results` · [post_service.go:35](../backend/services/post/internal/service/post_service.go#L35) `PostService.CreatePost`
- **API.** Bổ sung writer nội bộ, chỉ cân nhắc API đọc theo quyền quản trị.
- **Nghiệm thu.** Nếu cần truy vết quyết định, nhận diện được từng mục và kết quả lần chấm. Cần kiểm schema hiệu lực và dữ liệu cũ. 
- **Test case.** Đối chiếu số record theo target/URL trước và sau chấm lại album. Xem các trường raw_result, labels trong dữ liệu thử đã ẩn danh.
- **Phụ thuộc và điểm dễ lỗi.** media_moderation_results, AI, Post, Admin. Worker chứa nhánh upsert media_url/raw_result/labels khi có DB. Go giữ kết quả tổng trên target. Chưa nối được writer riêng cho kết quả từng tệp. Bản worker lưu lại đặt supabase_client=None.

**NV61 · Job dọn story hết hạn · NEED_REVIEW.** M10 chủ trì nghiệp vụ. M24 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Helper dọn story có thể làm mất archive. Giữ quyết định retention ở Post sau kiểm job ngoài repo.

- **File và symbol.** [post_repo.go:938](../backend/services/post/internal/repository/post_repo.go#L938) `PostRepository.CleanupExpiredStories` · [post_repo.go:461](../backend/services/post/internal/repository/post_repo.go#L461) `PostRepository.ListArchivedStories` · [post/cmd/server/main.go:84](../backend/services/post/cmd/server/main.go#L84) `main`
- **API.** GET /stories/archived để nghiệm thu. Không mở API xóa hàng loạt.
- **Nghiệm thu.** Xác định thời hạn giữ archive và file trước khi kết luận số phận của helper. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Tra references, cron/manifest triển khai và quy định archive. Đối chiếu fixture story đã hết hạn ở feed và archive.
- **Phụ thuộc và điểm dễ lỗi.** Post, stories, uploads, scheduler ngoài repo. CleanupExpiredStories có SQL DELETE nhưng chưa thấy scheduler/caller. Archive của chủ còn đọc story hết hạn. Hai hành vi có liên quan trực tiếp đến retention. Kế hoạch gốc pha 25 ghi có background cleanup.

**NV62 · Bảng SQL có DDL nhưng thiếu đường ghi/đọc · NEED_REVIEW.** Chủ trì nghiệp vụ. Bảng thiếu reader/writer trong Go có thể còn consumer ngoài app. Quyết định thuộc chủ dữ liệu.

- **File và symbol.** [00002_post_schema.sql:114](../backend/migrations/00002_post_schema.sql#L114) `story_interactions` · [00003_chat_schema.sql:88](../backend/migrations/00003_chat_schema.sql#L88) `attachments` · [media_moderator.py:12](../legacy_docs/legacy_ai/media_moderator.py#L12) `_save_media_result` · [chat_repo.go:273](../backend/services/chat/internal/repository/chat_repo.go#L273) `ChatRepository.CreateMessage` · [00003_chat_schema.sql:105](../backend/migrations/00003_chat_schema.sql#L105) `calls` · [00002_post_schema.sql:125](../backend/migrations/00002_post_schema.sql#L125) `media_moderation_results` · [00002_post_schema.sql:30](../backend/migrations/00002_post_schema.sql#L30) `videos` · [00002_post_schema.sql:42](../backend/migrations/00002_post_schema.sql#L42) `images`
- **API.** Không mở CRUD tự động chỉ vì đã có bảng.
- **Nghiệm thu.** Từng bảng cần xác định writer, reader, chủ sở hữu dữ liệu và chính sách lưu. Chưa đủ căn cứ xóa bảng hoặc dữ liệu. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Đối chiếu đủ từng tên bảng với SQL động/tĩnh, FK, danh mục job, thống kê truy cập và dữ liệu cũ được phép xem.
- **Phụ thuộc và điểm dễ lỗi.** PostgreSQL, Goose, backup, BI/worker nếu có. Có DDL cho story_interactions, images/videos, attachments, calls và media_moderation_results. Mã ứng dụng hiện lưu một phần dữ liệu vào posts/media hoặc messages. Job ngoài repo có thể vẫn dùng bảng.

<a id="m25"></a>

## M25 · Báo hiệu cuộc gọi và chế độ tự biến mất

**P2.** Tách signaling khỏi media và thi hành expiry trên server nếu được duyệt. Phụ thuộc đầu vào M11-08, M12-08, M13-08, M19-08. File đầu mối `backend/services/chat/internal/service/chat_service.go:458` · `frontend/mobile_app/lib/chats/chat/view/chat_page.dart:378`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Client điều khiển thiết bị, Chat xác nhận trạng thái dùng chung và áp thời hạn. Hai thiết bị có thể thấy khác trạng thái cuộc gọi hoặc tin hết hạn.
- **Rollback triển khai.** Dừng tạo TTL mới theo quyết định đã duyệt, không tự phục hồi nội dung đã hết quyền xem.
- **DB.** Dùng calls, is_vanish_mode, is_vanish và expires_at hiện có. Chốt retention trước mọi xử lý hết hạn.
- **API và các consumer.** [Contract M25](API_CONTRACT.md#m25).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M25-01 | Hoàn thiện Backend | M11-08, M12-08, M13-08, M19-08 | Hoàn thành phần server đã duyệt của NV40, NV41. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M25-02 | Kiểm thử Backend | M25-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M25-03 | Xác nhận API contract | M25-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M25-04 | Kết nối Frontend | M25-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M25-05 | Kiểm thử end-to-end | M25-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M25-06 | Dọn code dư thừa | M25-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M25-07 | Kiểm thử regression | M25-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M25-08 | Independent review | M25-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV40 · Cuộc gọi và nhật ký cuộc gọi · COMPLETE_BE.** Chủ trì nghiệp vụ. Client giữ mic/camera và media session. Chat xác nhận quyền, call ID và vòng đời bền vững nếu chốt tính năng gọi.

- **File và symbol.** [database_schema_master.sql:393](../legacy_docs/database_schema_master.sql#L393) `public.calls` · [chat_service.go:458](../backend/services/chat/internal/service/chat_service.go#L458) `ChatService.BroadcastCallSignal` · [chat_page.dart:105](../frontend/mobile_app/lib/chats/chat/view/chat_page.dart#L105) `_ChatViewState._setupCallingChannel` · [chats_page.dart:244](../frontend/web_app/lib/src/chats/view/chats_page.dart#L244) `_ChatsPageState._setupWebCallingChannel`
- **API.** Tái sử dụng call_signal và POST call trong conversation. Đề xuất API call history.
- **Nghiệm thu.** Nếu nhận phạm vi thiết kế này, kiểm cả media giữa hai máy và lịch sử trạng thái theo caller/receiver. 
- **Test case.** Dùng hai thiết bị thử để tách việc nhận tín hiệu khỏi việc nhận media. Kiểm history sau accept, reject và hết thời gian.
- **Phụ thuộc và điểm dễ lỗi.** Chat Hub, hai Flutter, calls, media transport. Flutter gửi tín hiệu mời/nhận/ngắt và hiển thị trạng thái. Mã Go chuyển tiếp tới thành viên. Chưa nối được luồng âm thanh/hình ảnh trực tiếp, ghi calls hay lưu missed. DDL calls thuộc proposal.

**NV41 · Chế độ tin tự biến mất · MOVE_TO_BE.** Chủ trì nghiệp vụ. Đưa quy tắc tự hủy, thời hạn và lọc tin hết hạn xuống Chat. Flutter giữ cử chỉ và giao diện bật chế độ.

- **File và symbol.** [database_schema_master.sql:383](../legacy_docs/database_schema_master.sql#L383) `public.conversations` · [chat_page.dart:378](../frontend/mobile_app/lib/chats/chat/view/chat_page.dart#L378) `_ChatViewState._isVanishMode` · [chat_repo.go:308](../backend/services/chat/internal/repository/chat_repo.go#L308) `ChatRepository.CreateMessage` · [chat_repo.go:363](../backend/services/chat/internal/repository/chat_repo.go#L363) `ChatRepository.ListMessages`
- **API.** Đề xuất cập nhật vanish trên conversation và trả expires_at trong message.
- **Nghiệm thu.** Nếu UI cam kết tự biến mất, mọi client phải đọc cùng thời hạn và server phải thi hành khi hết hạn. 
- **Test case.** Bật chế độ, gửi một tin, mở từ thiết bị khác và tải lại lịch sử sau hạn trên fixture có đồng hồ kiểm soát.
- **Phụ thuộc và điểm dễ lỗi.** Mobile ChatPage, messages, clock/expiry, Web. Mobile bật trạng thái và đổi giao diện. CreateMessage không gán TTL, ListMessages chưa xử lý expires_at. Bản thiết kế cũ có cờ và thời hạn, chưa có bằng chứng release.

<a id="m26"></a>

## M26 · Chọn, biên tập media và trạng thái trên thiết bị

**P2.** Giữ picker, nén, draft và editor trên thiết bị. Phụ thuộc đầu vào M6-08, M7-08, M10-08. File đầu mối `frontend/mobile_app/lib/feed/widgets/feed_page_controller.dart:56` · `frontend/mobile_app/lib/app/routes/app_router.dart:333`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Picker, editor, nén, render và draft phụ thuộc thiết bị. Gián đoạn publish có thể để lại upload hoặc mất draft.
- **Rollback triển khai.** Quay về adapter publish trước đợt, giữ draft và media đang chờ.
- **DB.** Không đổi schema draft cục bộ khi chưa có phương án đọc bản cũ.
- **API và các consumer.** [Contract M26](API_CONTRACT.md#m26).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M26-01 | Hoàn thiện Backend | M6-08, M7-08, M10-08 | Hoàn thành phần server đã duyệt của NV67, NV68, NV69. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M26-02 | Kiểm thử Backend | M26-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M26-03 | Xác nhận API contract | M26-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M26-04 | Kết nối Frontend | M26-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M26-05 | Kiểm thử end-to-end | M26-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M26-06 | Dọn code dư thừa | M26-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M26-07 | Kiểm thử regression | M26-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M26-08 | Independent review | M26-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV67 · Chuẩn hóa URL media khi ghi · REMOVE_DUPLICATE.** M20 chủ trì nghiệp vụ. M26 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Khi Go đã chuẩn hóa mọi đầu vào ghi, bỏ phần đổi origin trùng ở client trên đường ghi. Giữ resolve URL để render.

- **File và symbol.** [go_api_client.dart:89](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L89) `GoApiClient.normalizeMediaPath` · [moderation.go:251](../backend/core/moderation/moderation.go#L251) `NormalizeMediaPath`
- **API.** Tái sử dụng API lưu media/profile/chat sau khi xác minh các route đều gọi NormalizeMediaPath.
- **Nghiệm thu.** Server quyết định dạng lưu chuẩn. Hai phía phải tương thích với URL đã lưu và URL từ cấu hình origin khác nhau. 
- **Test case.** Lập bảng URL tương đối, localhost, emulator, origin cấu hình và URL ngoại vi. So kết quả qua từng bộ chuẩn hóa và giá trị ghi DB.
- **Phụ thuộc và điểm dễ lỗi.** Flutter upload, Gateway, Post/AI, mediaOrigin. Flutter và Go đều đổi URL của một số origin thành đường dẫn /media. Tập origin không hoàn toàn giống nhau.

**NV68 · Suy kiểu ảnh/video cho từng mục album · REPLACE_WITH_API.** M7 chủ trì nghiệp vụ. M26 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Flutter đọc type từng item từ server. Chỉ giữ suy đuôi cho dữ liệu legacy chưa có type đến khi backfill xong.

- **File và symbol.** [go_database_client.dart:1280](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1280) `GoDatabaseClient._resolveMediaType` · [go_database_client.dart:1332](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1332) `GoDatabaseClient._extractPostMediaList` · [moderation.go:228](../backend/core/moderation/moderation.go#L228) `DetectMediaType` · [post_service.go:329](../backend/services/post/internal/service/post_service.go#L329) `withPostMediaType`
- **API.** Mở rộng DTO media_items trên GET post/feed/recommended, giữ tương thích DTO cũ.
- **Nghiệm thu.** Mỗi mục của album có loại nhất quán xuyên luồng tối ưu ảnh/video, kiểm duyệt và hiển thị. 
- **Test case.** Dùng album ảnh + video đổi thứ tự, có URL thiếu đuôi, so type từng item từ API tới widget hiển thị.
- **Phụ thuộc và điểm dễ lỗi.** Post, AI, adapter Flutter, renderer Mobile/Web. Cả FE và BE suy media type theo đuôi tệp. Server còn trả một kiểu cho cả post có video, adapter có thể áp kiểu đó cho mọi URL.

**NV69 · Chọn media, tạo thumbnail, biên tập story và lưu draft · KEEP_FE.** Chủ trì nghiệp vụ. Picker, nén, thumbnail, canvas, quyền ảnh và draft cục bộ thuộc thiết bị. Go chịu kết quả publish.

- **File và symbol.** [gallery_media_picker_controller.dart:102](../frontend/mobile_app/packages/gallery_media_picker/lib/src/presentation/pages/gallery_media_picker_controller.dart#L102) `GalleryMediaPickerController.pickEntity` · [feed_page_controller.dart:56](../frontend/mobile_app/lib/feed/widgets/feed_page_controller.dart#L56) `FeedPageController.processPostMedia` · [main_view.dart:180](../frontend/mobile_app/packages/stories_editor/lib/src/presentation/main_view/main_view.dart#L180) `_MainViewState.build` · [create_stories_bloc.dart:44](../frontend/mobile_app/lib/stories/bloc/create_stories_bloc.dart#L44) `CreateStoriesBloc._onStoryCreateRequested`
- **API.** POST /storage/upload rồi POST /posts hoặc /stories.
- **Nghiệm thu.** Giữ các thao tác thiết bị theo yêu cầu đã xác nhận. Chốt xử lý bản nháp và file đã upload nếu publish bị gián đoạn. 
- **Test case.** Mở lại draft, thử bài nhiều mục và gián đoạn giữa upload/publish trên dữ liệu thử. So bản cũ nếu lấy được cùng editor.
- **Phụ thuộc và điểm dễ lỗi.** Picker, StoriesEditor, file thiết bị, Gateway, Post. Picker giới hạn số mục, Mobile nén và tạo thumbnail trước upload. Editor xuất ảnh/draft cục bộ. Chưa có editor bản trước migration để so. Upload và publish là hai thao tác độc lập.

<a id="m20"></a>

## M20 · Flutter Mobile, điều hướng và gói giao diện

**P1.** Nối Flutter Mobile với các contract được duyệt, giữ navigation và tương tác. Phụ thuộc đầu vào M7-08, M8-08, M9-08, M10-08, M12-08, M13-08, M14-08, M23-08, M25-08, M26-08. File đầu mối `frontend/mobile_app/lib/bootstrap.dart:37` · `frontend/mobile_app/lib/app/routes/app_router.dart:37`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** BLoC/Cubit điều phối màn hình, navigation, state tạm, theme và locale trên thiết bị. Đổi adapter chung có thể ảnh hưởng cả Web.
- **Rollback triển khai.** Khôi phục adapter tương thích qua bản Mobile trước, giữ hỗ trợ client cũ trên server.
- **DB.** Không ghi trực tiếp DB server. Giữ phiên và draft khi nâng client.
- **API và các consumer.** [Contract M20](API_CONTRACT.md#m20).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M20-01 | Hoàn thiện Backend | M7-08, M8-08, M9-08, M10-08, M12-08, M13-08, M14-08, M23-08, M25-08, M26-08 | Hoàn thành phần server đã duyệt của NV36, NV63, NV64, NV66, NV67, NV68, NV70. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M20-02 | Kiểm thử Backend | M20-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M20-03 | Xác nhận API contract | M20-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M20-04 | Kết nối Frontend | M20-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M20-05 | Kiểm thử end-to-end | M20-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M20-06 | Dọn code dư thừa | M20-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M20-07 | Kiểm thử regression | M20-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M20-08 | Independent review | M20-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV36 · Chia sẻ bài và xác nhận lời nhắn phụ · REPLACE_WITH_API.** M12 chủ trì nghiệp vụ. M20 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Bỏ dựng lịch sử đã gửi từ bản tin cục bộ khi API xác nhận được ID và trạng thái từng lời nhắn. FE được giữ trạng thái đang gửi.

- **File và symbol.** [chat_handler.go:587](../backend/services/chat/internal/handler/chat_handler.go#L587) `ChatHandler.SharePost` · [chat_service.go:325](../backend/services/chat/internal/service/chat_service.go#L325) `ChatService.SharePost` · [chat_service.go:352](../backend/services/chat/internal/service/chat_service.go#L352) `ChatService.SharePost` · [go_database_client.dart:723](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L723) `GoDatabaseClient.sharePost`
- **API.** POST /posts/:id/share. Mở rộng response cho kết quả lời nhắn phụ.
- **Nghiệm thu.** Server xác nhận từng tin và từng người nhận. Client chỉ đánh dấu đã gửi theo ID/kết quả thực tế. Thiếu triển khai gốc để chốt tính nguyên tử của share nhiều người. 
- **Test case.** Chia sẻ với hai người nhận và một lời nhắn trong môi trường thử có lỗi ghi giả lập. So ID, kết quả từng người, cache ngay sau gửi và lịch sử sau mở lại.
- **Phụ thuộc và điểm dễ lỗi.** Chat, PostsRepository, messages, cache Flutter, WS. Go trả tin share đã lưu nhưng bỏ qua lỗi gửi lời nhắn phụ. Adapter dùng tin và ID do client cung cấp để dựng lịch sử trong cache. Màn hình có thể báo gửi lời nhắn dù DB thiếu tin đó.

**NV63 · Chuyển từ feed sang đề xuất và kết thúc phân trang · REPLACE_WITH_API.** Chủ trì nghiệp vụ. Flutter quyết định lúc chuyển tab nhưng không tự suy còn trang từ độ dài khi server có thể trả has_more.

- **File và symbol.** [feed_bloc.dart:169](../frontend/mobile_app/lib/feed/bloc/feed_bloc.dart#L169) `FeedBloc._onFeedRecommendedPostsPageRequested` · [post_service.go:69](../backend/services/post/internal/service/post_service.go#L69) `PostService.ListFeed` · [post_service.go:217](../backend/services/post/internal/service/post_service.go#L217) `PostService.ListRecommendedPosts` · [go_api_client.dart:380](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L380) `GoApiClient.getFeedPage` · [feed_page.dart:77](../frontend/web_app/lib/src/feed/view/feed_page.dart#L77) `_FeedPageState.build` · [go_database_client.dart:519](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L519) `GoDatabaseClient.watchFeedPosts`
- **API.** GET /posts/feed và /posts/recommended. Bổ sung has_more cho recommended.
- **Nghiệm thu.** Chốt contract hết trang và cập nhật feed theo từng nền tảng. Trang cuối đủ limit cần có kết quả xác định. 
- **Test case.** Tạo tập 0, limit và limit+1 bài rồi chuyển feed → đề xuất. Theo dõi số request, trùng ID, kết quả sau tạo bài ở máy khác.
- **Phụ thuộc và điểm dễ lỗi.** Flutter BLoC/StreamBuilder, GoApiClient, Post. Feed có has_more từ server. Đề xuất có nhánh suy tiếp từ số phần tử. Web đăng ký stream nhưng adapter đọc feed HTTP một lần. Chưa có client gốc để so hành vi realtime.

**NV64 · Ẩn bài và chặn tác giả từ menu · NEED_REVIEW.** Chủ trì nghiệp vụ. Nếu giữ nút ẩn/chặn cá nhân, Post/Identity lưu preference theo viewer. Flutter chỉ gửi lựa chọn.

- **File và symbol.** [post_header.dart:201](../frontend/mobile_app/packages/instagram_blocks_ui/lib/src/post_large/post_header.dart#L201) `PostOptionsButton.build` · [post_header.dart:227](../frontend/mobile_app/packages/instagram_blocks_ui/lib/src/post_large/post_header.dart#L227) `PostOptionsButton.build` · [admin_repo.go:242](../backend/services/admin/internal/repository/admin_repo.go#L242) `AdminRepository.SetUserBlocked`
- **API.** Đề xuất API hide post/block user theo cá nhân, tách khỏi khóa tài khoản quản trị.
- **Nghiệm thu.** Một lựa chọn đang hiển thị phải có tác động rõ ràng. Xác nhận sản phẩm có hỗ trợ ẩn bài hoặc chặn riêng giữa hai user hay không. Đầu ra ở bước này là bằng chứng và quyết định có người duyệt.
- **Test case.** Kích hoạt từng lựa chọn trên fixture A/B. Mở lại feed và xem từ người thứ ba, so preference/quan hệ với hành vi UI.
- **Phụ thuộc và điểm dễ lỗi.** Mobile PostHeader, feed, quan hệ theo viewer. Có mục menu nhưng callback rỗng. Admin khóa user ở phạm vi toàn hệ thống. Thiếu màn hình cũ để khẳng định tính năng cá nhân đã phát hành.

**NV66 · Quyền hiển thị nút và quyền thực thi thao tác · KEEP_BOTH.** Chủ trì nghiệp vụ. Giữ guard UI và kiểm role/owner trên server cho mọi request.

- **File và symbol.** [feed_page.dart:387](../frontend/web_app/lib/src/feed/view/feed_page.dart#L387) `_PostCard._showPostOptions` · [group_details_page.dart:321](../frontend/mobile_app/lib/chats/chat/view/group_details_page.dart#L321) `_GroupDetailsPageState.build` · [post_service.go:247](../backend/services/post/internal/service/post_service.go#L247) `PostService.UpdatePost` · [chat_service.go:231](../backend/services/chat/internal/service/chat_service.go#L231) `ChatService.AddParticipants` · [Login.tsx:43](../frontend/admin_dashboard/src/pages/Login.tsx#L43) · [auth.go:79](../backend/core/middleware/auth.go#L79) `RequireAdmin`
- **API.** Dùng API cập nhật post, participants và các route Admin có RequireAdmin.
- **Nghiệm thu.** Giữ hai trách nhiệm và thống nhất tập vai trò/điều kiện giữa UI và API. 
- **Test case.** Dùng các fixture vai trò để so menu được hiển thị với quyết định của server, kể cả khi role/membership vừa thay đổi.
- **Phụ thuộc và điểm dễ lỗi.** Flutter, React, middleware RequireAdmin, Chat/Post. FE kiểm owner/leader/role để hiện nút hoặc điều hướng. BE kiểm lại khi xử lý request. Đây là trùng điều kiện có chủ đích, quyền ghi vẫn ở BE.

**NV67 · Chuẩn hóa URL media khi ghi · REMOVE_DUPLICATE.** Chủ trì nghiệp vụ. Khi Go đã chuẩn hóa mọi đầu vào ghi, bỏ phần đổi origin trùng ở client trên đường ghi. Giữ resolve URL để render.

- **File và symbol.** [go_api_client.dart:89](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L89) `GoApiClient.normalizeMediaPath` · [moderation.go:251](../backend/core/moderation/moderation.go#L251) `NormalizeMediaPath`
- **API.** Tái sử dụng API lưu media/profile/chat sau khi xác minh các route đều gọi NormalizeMediaPath.
- **Nghiệm thu.** Server quyết định dạng lưu chuẩn. Hai phía phải tương thích với URL đã lưu và URL từ cấu hình origin khác nhau. 
- **Test case.** Lập bảng URL tương đối, localhost, emulator, origin cấu hình và URL ngoại vi. So kết quả qua từng bộ chuẩn hóa và giá trị ghi DB.
- **Phụ thuộc và điểm dễ lỗi.** Flutter upload, Gateway, Post/AI, mediaOrigin. Flutter và Go đều đổi URL của một số origin thành đường dẫn /media. Tập origin không hoàn toàn giống nhau.

**NV68 · Suy kiểu ảnh/video cho từng mục album · REPLACE_WITH_API.** M7 chủ trì nghiệp vụ. M20 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Flutter đọc type từng item từ server. Chỉ giữ suy đuôi cho dữ liệu legacy chưa có type đến khi backfill xong.

- **File và symbol.** [go_database_client.dart:1280](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1280) `GoDatabaseClient._resolveMediaType` · [go_database_client.dart:1332](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1332) `GoDatabaseClient._extractPostMediaList` · [moderation.go:228](../backend/core/moderation/moderation.go#L228) `DetectMediaType` · [post_service.go:329](../backend/services/post/internal/service/post_service.go#L329) `withPostMediaType`
- **API.** Mở rộng DTO media_items trên GET post/feed/recommended, giữ tương thích DTO cũ.
- **Nghiệm thu.** Mỗi mục của album có loại nhất quán xuyên luồng tối ưu ảnh/video, kiểm duyệt và hiển thị. 
- **Test case.** Dùng album ảnh + video đổi thứ tự, có URL thiếu đuôi, so type từng item từ API tới widget hiển thị.
- **Phụ thuộc và điểm dễ lỗi.** Post, AI, adapter Flutter, renderer Mobile/Web. Cả FE và BE suy media type theo đuôi tệp. Server còn trả một kiểu cho cả post có video, adapter có thể áp kiểu đó cho mọi URL.

**NV70 · Cache, dữ liệu tạm và trạng thái khi đọc lỗi · KEEP_FE.** Chủ trì nghiệp vụ. Cache và phản hồi nhanh thuộc Flutter. Tách lỗi tải khỏi danh sách trống và hòa badge/counters theo server.

- **File và symbol.** [go_database_client.dart:129](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L129) `GoDatabaseClient._fetchProfileCached` · [go_database_client.dart:210](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L210) `GoDatabaseClient.profile` · [go_database_client.dart:327](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L327) `GoDatabaseClient.getSuggestedUsers` · [notifications_cubit.dart:49](../frontend/mobile_app/lib/notifications/cubit/notifications_cubit.dart#L49) `NotificationsCubit.markAsRead`
- **API.** Tái sử dụng profile/search và /notifications/unread-count.
- **Nghiệm thu.** Xác định khi nào phải phân biệt lỗi tải, danh sách thực sự rỗng và dữ liệu cache. Server quyết định số liệu đã lưu. 
- **Test case.** So UI khi API trả danh sách rỗng, gặp lỗi tạm thời và phục hồi. Đối chiếu cache với DB sau reload.
- **Phụ thuộc và điểm dễ lỗi.** Flutter cache, Go API, BLoC/Cubit. Khi đọc lỗi, một số nhánh trả user tạm hoặc danh sách rỗng. Số badge và số comment có cập nhật cục bộ. Thiếu contract offline/UI lỗi của bản gốc.

<a id="m21"></a>

## M21 · Web người dùng (Flutter Web hiện tại, dự kiến chuyển sang Angular)

**Định hướng 14/12/2026, chưa triển khai.** M21-03 đối chiếu DTO và lỗi Go với Flutter Web. Trước M21-04 xác nhận thiết kế, ánh xạ route và màn hình sang Angular, ghi rõ file đích khi có dự án. M21-04/05 kiểm tra đăng ký, đăng nhập, refresh, logout, reload, quyền, điều hướng, album hỗn hợp và các luồng Web liên module trên Gateway local. M21-06 giữ bản Flutter Web để rollback cho đến khi được duyệt dọn. M21-07/08 chạy lại hồi quy và duyệt độc lập trên Angular. Kết quả Flutter Web trước đây chỉ là mốc đối chiếu. M20 Flutter và M22 React giữ nguyên.

**P1.** Kiểm phiên Web, reload và album hỗn hợp. Phụ thuộc đầu vào M5-08, M7-08, M10-08, M11-08, M12-08, M13-08, M25-08, M26-08. File đầu mối `frontend/web_app/lib/main.dart:32` · `frontend/web_app/pubspec.yaml:48`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** Flutter Web giữ router, browser picker, form và vòng đời màn hình. Phiên và dữ liệu browser có thể lệch sau reload.
- **Rollback triển khai.** Phục hồi bundle Web và adapter trước đợt, xác nhận phiên cũ sau reload.
- **DB.** Không cần DDL riêng cho Web.
- **API và các consumer.** [Contract M21](API_CONTRACT.md#m21).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M21-01 | Hoàn thiện Backend | M5-08, M7-08, M10-08, M11-08, M12-08, M13-08, M25-08, M26-08 | Hoàn thành phần server đã duyệt của NV63, NV65, NV66, NV67, NV68, NV70. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M21-02 | Kiểm thử Backend | M21-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M21-03 | Xác nhận API contract | M21-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M21-04 | Kết nối Frontend | M21-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M21-05 | Kiểm thử end-to-end | M21-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M21-06 | Dọn code dư thừa | M21-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M21-07 | Kiểm thử regression | M21-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M21-08 | Independent review | M21-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV63 · Chuyển từ feed sang đề xuất và kết thúc phân trang · REPLACE_WITH_API.** M20 chủ trì nghiệp vụ. M21 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Flutter quyết định lúc chuyển tab nhưng không tự suy còn trang từ độ dài khi server có thể trả has_more.

- **File và symbol.** [feed_bloc.dart:169](../frontend/mobile_app/lib/feed/bloc/feed_bloc.dart#L169) `FeedBloc._onFeedRecommendedPostsPageRequested` · [post_service.go:69](../backend/services/post/internal/service/post_service.go#L69) `PostService.ListFeed` · [post_service.go:217](../backend/services/post/internal/service/post_service.go#L217) `PostService.ListRecommendedPosts` · [go_api_client.dart:380](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L380) `GoApiClient.getFeedPage` · [feed_page.dart:77](../frontend/web_app/lib/src/feed/view/feed_page.dart#L77) `_FeedPageState.build` · [go_database_client.dart:519](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L519) `GoDatabaseClient.watchFeedPosts`
- **API.** GET /posts/feed và /posts/recommended. Bổ sung has_more cho recommended.
- **Nghiệm thu.** Chốt contract hết trang và cập nhật feed theo từng nền tảng. Trang cuối đủ limit cần có kết quả xác định. 
- **Test case.** Tạo tập 0, limit và limit+1 bài rồi chuyển feed → đề xuất. Theo dõi số request, trùng ID, kết quả sau tạo bài ở máy khác.
- **Phụ thuộc và điểm dễ lỗi.** Flutter BLoC/StreamBuilder, GoApiClient, Post. Feed có has_more từ server. Đề xuất có nhánh suy tiếp từ số phần tử. Web đăng ký stream nhưng adapter đọc feed HTTP một lần. Chưa có client gốc để so hành vi realtime.

**NV65 · Đăng ký Web, điều hướng và phiên vừa cấp · KEEP_FE.** Chủ trì nghiệp vụ. Flutter Web điều hướng theo auth stream sau signup. Identity đã cấp phiên, hướng dẫn đăng nhập phải khớp phiên.

- **File và symbol.** [signup_page.dart:33](../frontend/web_app/lib/src/auth/view/signup_page.dart#L33) `_SignUpPageState._submit` · [signup_page.dart:48](../frontend/web_app/lib/src/auth/view/signup_page.dart#L48) `_SignUpPageState._submit` · [go_authentication_client.dart:128](../frontend/mobile_app/packages/authentication_client/go_authentication_client/lib/src/go_authentication_client.dart#L128) `GoAuthenticationClient.signUpWithPassword`
- **API.** POST /auth/register hiện có.
- **Nghiệm thu.** Điều hướng và hướng dẫn sau đăng ký phải phù hợp với trạng thái phiên thực do Identity cấp. 
- **Test case.** Đăng ký mới trên Web, kiểm route, token hiện hữu và quyền vào feed trước/sau reload.
- **Phụ thuộc và điểm dễ lỗi.** Web router, Identity, token storage, auth stream. Web thông báo đăng nhập lại sau đăng ký. Adapter lưu token và phát user. Baseline màn hình Web cũ chưa có.

**NV66 · Quyền hiển thị nút và quyền thực thi thao tác · KEEP_BOTH.** M20 chủ trì nghiệp vụ. M21 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Giữ guard UI và kiểm role/owner trên server cho mọi request.

- **File và symbol.** [feed_page.dart:387](../frontend/web_app/lib/src/feed/view/feed_page.dart#L387) `_PostCard._showPostOptions` · [group_details_page.dart:321](../frontend/mobile_app/lib/chats/chat/view/group_details_page.dart#L321) `_GroupDetailsPageState.build` · [post_service.go:247](../backend/services/post/internal/service/post_service.go#L247) `PostService.UpdatePost` · [chat_service.go:231](../backend/services/chat/internal/service/chat_service.go#L231) `ChatService.AddParticipants` · [Login.tsx:43](../frontend/admin_dashboard/src/pages/Login.tsx#L43) · [auth.go:79](../backend/core/middleware/auth.go#L79) `RequireAdmin`
- **API.** Dùng API cập nhật post, participants và các route Admin có RequireAdmin.
- **Nghiệm thu.** Giữ hai trách nhiệm và thống nhất tập vai trò/điều kiện giữa UI và API. 
- **Test case.** Dùng các fixture vai trò để so menu được hiển thị với quyết định của server, kể cả khi role/membership vừa thay đổi.
- **Phụ thuộc và điểm dễ lỗi.** Flutter, React, middleware RequireAdmin, Chat/Post. FE kiểm owner/leader/role để hiện nút hoặc điều hướng. BE kiểm lại khi xử lý request. Đây là trùng điều kiện có chủ đích, quyền ghi vẫn ở BE.

**NV67 · Chuẩn hóa URL media khi ghi · REMOVE_DUPLICATE.** M20 chủ trì nghiệp vụ. M21 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Khi Go đã chuẩn hóa mọi đầu vào ghi, bỏ phần đổi origin trùng ở client trên đường ghi. Giữ resolve URL để render.

- **File và symbol.** [go_api_client.dart:89](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L89) `GoApiClient.normalizeMediaPath` · [moderation.go:251](../backend/core/moderation/moderation.go#L251) `NormalizeMediaPath`
- **API.** Tái sử dụng API lưu media/profile/chat sau khi xác minh các route đều gọi NormalizeMediaPath.
- **Nghiệm thu.** Server quyết định dạng lưu chuẩn. Hai phía phải tương thích với URL đã lưu và URL từ cấu hình origin khác nhau. 
- **Test case.** Lập bảng URL tương đối, localhost, emulator, origin cấu hình và URL ngoại vi. So kết quả qua từng bộ chuẩn hóa và giá trị ghi DB.
- **Phụ thuộc và điểm dễ lỗi.** Flutter upload, Gateway, Post/AI, mediaOrigin. Flutter và Go đều đổi URL của một số origin thành đường dẫn /media. Tập origin không hoàn toàn giống nhau.

**NV68 · Suy kiểu ảnh/video cho từng mục album · REPLACE_WITH_API.** M7 chủ trì nghiệp vụ. M21 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Flutter đọc type từng item từ server. Chỉ giữ suy đuôi cho dữ liệu legacy chưa có type đến khi backfill xong.

- **File và symbol.** [go_database_client.dart:1280](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1280) `GoDatabaseClient._resolveMediaType` · [go_database_client.dart:1332](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1332) `GoDatabaseClient._extractPostMediaList` · [moderation.go:228](../backend/core/moderation/moderation.go#L228) `DetectMediaType` · [post_service.go:329](../backend/services/post/internal/service/post_service.go#L329) `withPostMediaType`
- **API.** Mở rộng DTO media_items trên GET post/feed/recommended, giữ tương thích DTO cũ.
- **Nghiệm thu.** Mỗi mục của album có loại nhất quán xuyên luồng tối ưu ảnh/video, kiểm duyệt và hiển thị. 
- **Test case.** Dùng album ảnh + video đổi thứ tự, có URL thiếu đuôi, so type từng item từ API tới widget hiển thị.
- **Phụ thuộc và điểm dễ lỗi.** Post, AI, adapter Flutter, renderer Mobile/Web. Cả FE và BE suy media type theo đuôi tệp. Server còn trả một kiểu cho cả post có video, adapter có thể áp kiểu đó cho mọi URL.
**NV70 · Cache, dữ liệu tạm và trạng thái khi đọc lỗi · KEEP_FE.** M20 chủ trì nghiệp vụ. M21 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Cache và phản hồi nhanh thuộc Flutter. Tách lỗi tải khỏi danh sách trống và hòa badge/counters theo server.

- **File và symbol.** [go_database_client.dart:129](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L129) `GoDatabaseClient._fetchProfileCached` · [go_database_client.dart:210](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L210) `GoDatabaseClient.profile` · [go_database_client.dart:327](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L327) `GoDatabaseClient.getSuggestedUsers` · [notifications_cubit.dart:49](../frontend/mobile_app/lib/notifications/cubit/notifications_cubit.dart#L49) `NotificationsCubit.markAsRead`
- **API.** Tái sử dụng profile/search và /notifications/unread-count.
- **Nghiệm thu.** Xác định khi nào phải phân biệt lỗi tải, danh sách thực sự rỗng và dữ liệu cache. Server quyết định số liệu đã lưu. 
- **Test case.** So UI khi API trả danh sách rỗng, gặp lỗi tạm thời và phục hồi. Đối chiếu cache với DB sau reload.
- **Phụ thuộc và điểm dễ lỗi.** Flutter cache, Go API, BLoC/Cubit. Khi đọc lỗi, một số nhánh trả user tạm hoặc danh sách rỗng. Số badge và số comment có cập nhật cục bộ. Thiếu contract offline/UI lỗi của bản gốc.

<a id="m22"></a>

## M22 · Admin Dashboard và phiên quản trị

**P2.** Đối chiếu quyền và số liệu React Admin với API. Phụ thuộc đầu vào M4-08, M15-08, M16-08. File đầu mối `frontend/admin_dashboard/src/App.tsx:21` · `frontend/admin_dashboard/src/services/apiClient.ts:180`. Rủi ro và phạm vi rollback của tám task được ghi dưới đây.

- **Rủi ro.** React Admin giữ điều hướng, bộ lọc và rendering. Quyết định quản trị thuộc Go. Guard giao diện có thể lệch quyền server.
- **Rollback triển khai.** Khôi phục bundle React tương thích, đọc lại trạng thái đã commit từ server.
- **DB.** Không cần DDL riêng cho Dashboard.
- **API và các consumer.** [Contract M22](API_CONTRACT.md#m22).

| Task ID | Công việc | Dependency | Điều kiện nghiệm thu | Test case / bằng chứng |
|---|---|---|---|---|
| M22-01 | Hoàn thiện Backend | M4-08, M15-08, M16-08 | Hoàn thành phần server đã duyệt của NV47, NV48, NV50, NV66. Giữ hành vi gốc ở các mục KEEP. Với module thiết bị hoặc UI thuần, ghi API upstream đã sẵn sàng và lý do không cần patch Go. | Đối chiếu actor, điều kiện ghi/đọc và kết quả mong muốn trong từng phiếu NV. |
| M22-02 | Kiểm thử Backend | M22-01 | Mỗi ca server bên dưới có kết quả thực tế, trạng thái DB và lỗi phù hợp. | Chạy fixture hợp lệ và nhánh lỗi theo từng phiếu, ghi đầu vào/đầu ra trước và sau. |
| M22-03 | Xác nhận API contract | M22-02 | Có phiên bản request, response, lỗi và kết quả so client cũ. Mọi thay đổi contract đã được duyệt. | Chụp payload thực tế của caller, đối chiếu từng trường và mã lỗi với API_CONTRACT. Với module nội bộ đối chiếu interface hoặc artifact. |
| M22-04 | Kết nối Frontend | M22-03 | Caller hiện hữu đọc đúng DTO và giữ UI/UX đã ghi nhận. Với module nội bộ, xác nhận đường gọi từ service/job thay cho màn hình. | So hai bản trên cùng luồng, kể cả loading, lỗi, retry và dữ liệu cache nếu có. |
| M22-05 | Kiểm thử end-to-end | M22-04 | Hoàn tất từng ca NV qua entry thật và đối soát kết quả sau mở lại. | Chạy ca cụ thể từng phiếu từ UI hoặc job đến nơi lưu, so ID, dữ liệu và trạng thái hiển thị. |
| M22-06 | Dọn code dư thừa | M22-05 | Chỉ bỏ nhánh đã được chứng minh dư sau khi mọi caller chuyển. Ghi lý do giữ cho từng ứng viên chưa đủ chứng cứ. | Tra entry, import, job deploy và consumer ngoài repo. Chạy lại ca NV trước và sau khi bỏ nhánh trên môi trường thử. |
| M22-07 | Kiểm thử regression | M22-06 | Fixture cũ và bản client trước vẫn hoàn tất các luồng đã cam kết. | Chạy lại ca NV với dữ liệu có trước migration, so kết quả và ảnh giao diện liên quan với baseline. |
| M22-08 | Independent review | M22-07 | Người khác tác giả đối chiếu bằng chứng, phê duyệt hoặc ghi lỗi cần mở lại trước khi phát hành. | Lặp độc lập ít nhất một ca rủi ro cao trong module, kiểm log, chênh lệch và khả năng rollback. |

**NV47 · Quản lý người dùng và khóa tài khoản · KEEP_BE.** M15 chủ trì nghiệp vụ. M22 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Admin kiểm role/target và thu hồi phiên. Dashboard giữ optimistic state có rollback.

- **File và symbol.** [Users.tsx:82](../frontend/admin_dashboard/src/pages/Users.tsx#L82) · [admin_repo.go:242](../backend/services/admin/internal/repository/admin_repo.go#L242) `AdminRepository.SetUserBlocked` · [admin_service.go:54](../backend/services/admin/internal/service/admin_service.go#L54) `AdminService.SetUserBlocked`
- **API.** GET /admin/users và PUT /admin/users/:id/block.
- **Nghiệm thu.** Xác nhận quyền admin/moderator và phạm vi thu hồi phiên khi khóa/mở khóa. 
- **Test case.** Lập ma trận actor/target và kiểm phiên đã có trước/sau khóa, mở khóa trên DB thử. Thu thêm policy hoặc test gốc.
- **Phụ thuộc và điểm dễ lỗi.** Dashboard, Admin, users/profiles, Redis, Identity. Dashboard đổi state trước. Go chặn tự khóa/khóa admin, ghi hai bảng, thu hồi refresh, cập nhật Redis. Chưa có policy admin gốc để so.

**NV48 · Duyệt tay, tìm và xóa nội dung · KEEP_BE.** M15 chủ trì nghiệp vụ. M22 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Admin áp quyết định tay, xóa và audit. Dashboard hiển thị trạng thái, bộ lọc và xác nhận.

- **File và symbol.** [database.spl:310](../legacy_docs/database.spl#L310) · [database_schema_master.sql:100](../legacy_docs/database_schema_master.sql#L100) `public.comments` · [admin_repo.go:390](../backend/services/admin/internal/repository/admin_repo.go#L390) `AdminRepository.UpdateCommentAction` · [admin_repo.go:731](../backend/services/admin/internal/repository/admin_repo.go#L731) `AdminRepository.UpdatePostAction` · [admin_repo.go:880](../backend/services/admin/internal/repository/admin_repo.go#L880) `AdminRepository.UpdateStoryAction`
- **API.** Tái sử dụng các route action, list, DELETE theo posts/stories/comments của Admin.
- **Nghiệm thu.** Bảo toàn kết quả phân loại và phân biệt quyết định tay với điểm mô hình theo quy ước đã duyệt. 
- **Test case.** Chấm rồi duyệt tay một mẫu mỗi loại, so score/reason, người thao tác, file và kết quả hiển thị sau xóa.
- **Phụ thuộc và điểm dễ lỗi.** Admin UI, Admin, audit, uploads. Có bộ lọc, approve/block và xóa ba loại. Duyệt tay giữ điểm cũ cho comment nhưng ghi 0/100 cho post/story. Snapshot cũ chỉ mô tả một phần quyền và cột.

**NV50 · Dashboard, biểu đồ, summary và playground · COMPLETE_BE.** M16 chủ trì nghiệp vụ. M22 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Admin định nghĩa dataset, múi giờ và phạm vi biểu đồ. Dashboard chỉ dựng đồ thị. Python cung cấp metrics.

- **File và symbol.** [Dashboard.tsx:57](../frontend/admin_dashboard/src/pages/Dashboard.tsx#L57) · [admin_repo.go:92](../backend/services/admin/internal/repository/admin_repo.go#L92) `AdminRepository.GetDashboardStats` · [admin_repo.go:141](../backend/services/admin/internal/repository/admin_repo.go#L141) `AdminRepository.GetDashboardCharts` · [admin_repo.go:321](../backend/services/admin/internal/repository/admin_repo.go#L321) `AdminRepository.GetModerationSummary` · [AIEvaluation.tsx:46](../frontend/admin_dashboard/src/pages/AIEvaluation.tsx#L46)
- **API.** GET /admin/dashboard/stats, /charts và /admin/moderation/summary.
- **Nghiệm thu.** Định nghĩa các loại nội dung, khoảng ngày, múi giờ và nguồn metrics trước khi so số liệu. 
- **Test case.** Tạo fixture có một vi phạm cho từng loại trong cùng ngày. So tổng, biểu đồ, summary và kết quả playground với định nghĩa chỉ số.
- **Phụ thuộc và điểm dễ lỗi.** Dashboard, Admin SQL, AI API, thời gian hệ thống. Tổng blocked có story, một số chuỗi biểu đồ chỉ lấy post/comment. Playground gọi predict và metrics. Đề cương không đủ công thức gốc.

**NV66 · Quyền hiển thị nút và quyền thực thi thao tác · KEEP_BOTH.** M20 chủ trì nghiệp vụ. M22 kiểm phần giao tiếp hoặc sử dụng kết quả trong phạm vi module. Giữ guard UI và kiểm role/owner trên server cho mọi request.

- **File và symbol.** [feed_page.dart:387](../frontend/web_app/lib/src/feed/view/feed_page.dart#L387) `_PostCard._showPostOptions` · [group_details_page.dart:321](../frontend/mobile_app/lib/chats/chat/view/group_details_page.dart#L321) `_GroupDetailsPageState.build` · [post_service.go:247](../backend/services/post/internal/service/post_service.go#L247) `PostService.UpdatePost` · [chat_service.go:231](../backend/services/chat/internal/service/chat_service.go#L231) `ChatService.AddParticipants` · [Login.tsx:43](../frontend/admin_dashboard/src/pages/Login.tsx#L43) · [auth.go:79](../backend/core/middleware/auth.go#L79) `RequireAdmin`
- **API.** Dùng API cập nhật post, participants và các route Admin có RequireAdmin.
- **Nghiệm thu.** Giữ hai trách nhiệm và thống nhất tập vai trò/điều kiện giữa UI và API. 
- **Test case.** Dùng các fixture vai trò để so menu được hiển thị với quyết định của server, kể cả khi role/membership vừa thay đổi.
- **Phụ thuộc và điểm dễ lỗi.** Flutter, React, middleware RequireAdmin, Chat/Post. FE kiểm owner/leader/role để hiện nút hoặc điều hướng. BE kiểm lại khi xử lý request. Đây là trùng điều kiện có chủ đích, quyền ghi vẫn ở BE.


### M1-01 đến M1-03 · Kết quả triển khai 30/11/2026

| Task | Trạng thái | Kết quả và việc còn lại |
|---|---|---|
| M1-01 | Hoàn thành | NV57. Gateway gom định tuyến Post vào một catch-all và chuyển riêng POST share sau JWT. Chat thống nhất tên tham số nội bộ. Hai tiến trình Go chạy trên cổng thử 18764 và 18765. Gateway GET /health trả 200, Chat kết nối PostgreSQL và route read thiếu JWT trả 401. NV58 dùng PostgreSQL 16 tạm ở cổng 15432, nạp database_schema_complete.sql qua Docker init. So catalog/Goose thuộc M19. |
| M1-02 | Hoàn thành | Gateway và Chat đều đạt go test ./... (chạy lại không cache), go vet ./... và go build ./.... Test proxy HTTP kiểm share, body/query/JWT và các route Post thường. Test Chat kiểm 401, 400 và các ca 200 với DB thật. Xác nhận mốc đọc trong participants, reaction thêm/xóa trong message_reactions và shared_post_id của tin chia sẻ. Lần chạy đầu của test proxy lỗi do ResponseRecorder thiếu CloseNotify. Đã chuyển sang máy chủ HTTP thử và toàn bộ ca đạt khi chạy lại. |
| M1-03 | Hoàn thành | GoApiClient hiện hữu chạy bằng Flutter test VM qua Gateway, Identity, Chat và PostgreSQL 16 thử. Xác nhận share, hai route read, thêm/xóa reaction, tải lại lịch sử và ánh xạ lỗi 20001, 30003, 30006. Xem phần M1-03 trong API_CONTRACT.md. |

### M1-04 · Xác minh kết nối Flutter

- **Đã xác minh phần API.** Bootstrap Mobile và entry Web cấp GoApiClient cho GoDatabaseClient hiện hữu. Bài thử mới chạy caller thật ở tầng API. Cả share, read và reaction sử dụng contract đã kiểm ở M1-03. [Wiring Mobile](../frontend/mobile_app/lib/bootstrap.dart#L47) · [Wiring Web](../frontend/web_app/lib/main.dart#L32) · [Adapter](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1105)
- **File thay đổi.** [GoDatabaseClient.messagesOf](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L927) giờ trả trang tải lần đầu cho subscriber mới trước khi tiếp tục nghe stream realtime. Trước sửa, bài tích hợp timeout khi đợi trang đầu dù HTTP đã trả dữ liệu. [m1_gateway_contract_test.dart](../frontend/mobile_app/test/integration/m1_gateway_contract_test.dart) dùng `M1_GATEWAY_URL`, `M1_POST_ID`, `M1_RECIPIENT_ID` cho fixture riêng. Bài thử kiểm HTTP, DTO và lần phát đầu tiên của adapter. Loading, empty, timeout, refresh khi token hết hạn và lỗi ở tầng màn hình còn chờ kiểm.
- **Widget test App.** Đã cập nhật fixture từ notificationsRepository sang DatabaseClient qua UserRepository và mock Storage cho HydratedBloc. Suite Mobile `flutter test --no-pub` đạt 2/2 với fixture Go/PostgreSQL. [Test đã cập nhật](../frontend/mobile_app/test/app/view/app_test.dart) · [App](../frontend/mobile_app/lib/app/view/app.dart#L22)
- **Kết quả sau sửa.** Bài tích hợp chạy lại đạt trên Flutter test VM với PostgreSQL thử nạp mới. Thêm reaction qua GoDatabaseClient, tải hội thoại lần đầu nhận model có emoji đúng, sau đó xóa qua adapter và tải lại từ Go để kiểm trạng thái cuối. `flutter analyze --no-pub test/integration/m1_gateway_contract_test.dart` không có lỗi. Analyze toàn Mobile với package state sẵn có còn lỗi dependency và test cũ.
- **Android.** `flutter build apk --debug --no-pub --flavor development --target lib/main_development.dart` thành công với cache Gradle hiện có. Lần chạy sandbox bằng cache trống bị chặn kết nối tải Gradle. [APK debug](../frontend/mobile_app/build/app/outputs/flutter-apk/app-development-debug.apk)
- **Chạy lại.** Dựng PostgreSQL thử từ `database_schema_complete.sql`, tạo một profile đang hoạt động và bài viết đã duyệt. Trỏ Gateway về Identity và Chat của fixture. Chạy `flutter test --no-pub test/integration/m1_gateway_contract_test.dart` từ Mobile với ba `--dart-define` ở trên. URL phải có hậu tố `/api/v1`. Bài thử tự đăng ký hai tài khoản và ghi dữ liệu chat, vì vậy dùng DB tạm để có thể dọn toàn bộ sau lượt chạy.
- **Cleanup và phần còn mở.** Ca M1 xác nhận widget production hiển thị reaction từ API thật và ẩn sau khi tải lại. Fixture notifications cũ đã được thay trong test. M1-04 còn mở ở kiểm thử màn hình Chat thực tế và các trạng thái UI. M1-05 chưa đủ bằng chứng E2E qua tương tác màn hình. [Báo cáo cleanup](CLEANUP_REPORT.md)
- **Ngoài phạm vi hiện tại.** `readMessage` đang nuốt lỗi API. `messagesOf` có thể trả cache hoặc danh sách rỗng khi tải lỗi. Theo dõi hai trường hợp này ở NV38/M13 và NV70/M20 để xử lý ngữ nghĩa trạng thái cùng màn hình liên quan. [Adapter](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1105)

### Bằng chứng M1-04/M1-05 · 01/12/2026

- **Đã đạt.** Suite Flutter 4/4 với Gateway, Identity, Chat và PostgreSQL thử. Ca dùng ChatPage, nhấn giữ tin nhắn, thêm/xóa reaction từ menu, kiểm HTTP và mở lại hội thoại để so kết quả. Ca hẹp 320 px đạt sau khi menu cho phép emoji xuống dòng. [Test](../frontend/mobile_app/test/integration/m1_gateway_contract_test.dart) · [Menu](../frontend/mobile_app/lib/chats/chat/widgets/message_settings.dart#L77)
- **Còn mở.** Chia sẻ bài và mốc đọc đã có ca API, còn thiếu bằng chứng qua màn hình. UI loading, empty, timeout, hết phiên và thiếu quyền chưa nghiệm thu. Khi tải lịch sử lỗi, ChatBloc hiện gọi addError và màn hình vẫn dùng danh sách trong state. Việc thiết kế phản hồi mới cần thuộc task liên quan. [ChatBloc](../frontend/mobile_app/lib/chats/chat/bloc/chat_bloc.dart#L133) · [ChatPage](../frontend/mobile_app/lib/chats/chat/view/chat_page.dart#L438)
- **Kiểm tra khác.** Analyzer trên hai file có lint mức info, chưa có lượt analyzer sạch sau bản cuối. Lượt này chưa build APK hoặc chạy lại Go build/test vì phần sửa chỉ ở Flutter. M1-06 vẫn chờ M1-05. Chưa có mục SAFE_TO_REMOVE.

### Bằng chứng bổ sung M1-04/M1-05 · Đã đọc và chia sẻ

- **Đã đọc qua ChatPage.** Ca tạo tin đến bằng tài khoản khác. Kiểm API đọc trả thành công và đối soát `participants.last_read_message_id` trong PostgreSQL. Chưa kiểm được dấu đã đọc phía người gửi sau tải lại vì ngữ nghĩa DTO participant còn thuộc NV38.
- **Chia sẻ qua nút gửi.** `SharePostButton` giờ đợi kết quả từng `PostShareRequested` ở PostBloc. Lỗi từ Go giữ sheet mở. Thành công đóng sheet sau khi API trả về và tin chia sẻ xuất hiện trong lịch sử. Test dùng GoRouter fixture để vào trực tiếp nút chia sẻ với người nhận định sẵn. Chọn người nhận, nhiều người nhận và lời nhắn phụ còn chờ. [Nút chia sẻ](../frontend/mobile_app/lib/feed/post/widgets/share_post.dart#L292) · [PostBloc](../frontend/mobile_app/lib/feed/post/bloc/post_bloc.dart#L196)
- **Kết quả.** Suite Flutter đạt 5/5 trên fixture thật. M1-04/M1-05 chưa đóng. M1-06 vẫn chờ dependency và chưa có danh sách xóa để trình duyệt.
- **Phạm vi xác nhận.** Test xác nhận nút chia sẻ đóng sau khi lời gọi Go hoàn thành và giữ cửa sổ mở khi bị từ chối. Nó không chứng minh lời nhắn phụ đã được ghi vì hợp đồng Go hiện chưa trả kết quả riêng cho lời nhắn đó. PostgreSQL xác nhận có đúng một tin chia sẻ từ ca nút gửi, cùng mốc đọc của tài khoản nhận tin. Analyzer phạm vi file production vẫn báo lint mức info. Chưa build APK sau thay đổi nút gửi.

### Nghiệm thu phạm vi M1 và đối chiếu dependency

- **M1-04/M1-05 đạt.** Cửa sổ SharePost đầy đủ tải danh sách từ Identity thông qua adapter thực, chọn người nhận trước khi gửi. Trường hợp Go từ chối giữ cửa sổ mở. Ca hợp lệ ghi tin và đọc lại đúng bài. Ca ChatPage xác nhận read và reaction qua Gateway/Chat/PostgreSQL. Suite đạt 5/5.
- **NV36, NV38, NV70 còn mở ở module chủ trì.** Dấu đã đọc phía người gửi khi mở lại cần hợp đồng participant và mapper Flutter của M13. UI trạng thái lỗi/chat, nghĩa của lời nhắn phụ và kết quả nhiều người nhận tiếp tục ở các module liên quan. Các mục này không thuộc nghiệm thu định tuyến NV57. M13 phụ thuộc theo chuỗi vào M1-08, nên không dùng NV38 làm điều kiện đóng M1-05. Không đổi API, schema hay quyền ở bước đối chiếu này.
- **M1-06 N/A.** Gate M1 đã đạt. Khi rà lại, route và adapter liên quan vẫn có caller production. Không có ứng viên xóa thuộc M1. Không áp dụng N/A cho module khác và không dùng quyết định này để xóa code.

### Bằng chứng hồi quy M1-07

- Chạy `go test ./... -count=1`, `go vet ./...`, `go build ./...` trong Gateway và Chat. Cả hai đạt, trong đó Chat kiểm integration với PostgreSQL thử. Suite Flutter hiện tại đạt 5/5. Analyzer trên hai file test Mobile không báo lỗi.
- `flutter build apk --debug --no-pub --flavor development --target lib/main_development.dart` đạt. [APK debug](../frontend/mobile_app/build/app/outputs/flutter-apk/app-development-debug.apk)
- Đối soát DB thử thấy một mốc đã đọc và một tin chia sẻ khớp fixture. Các ca thêm/xóa reaction và route công khai tiếp tục đạt. Fixture được tạo mới từ init SQL hiện tại. Cần bản client cũ hoặc dữ liệu đối soát trước migration để hoàn tất tiêu chí hồi quy lịch sử. M1-08 còn chờ reviewer độc lập.

**File triển khai.** [Gateway](../backend/services/gateway/cmd/server/main.go#L204), [router Chat](../backend/services/chat/cmd/server/main.go#L56), [handler Chat](../backend/services/chat/internal/handler/chat_handler.go#L222). Bài thử ở [Gateway](../backend/services/gateway/cmd/server/main_test.go), [Chat](../backend/services/chat/cmd/server/main_test.go) và [PostgreSQL](../backend/services/chat/cmd/server/message_routes_integration_test.go). Go cập nhật checksum workspace khi tải các dependency đã khai báo.

**Ngoài phạm vi.** Chuyển đổi `direct` thuộc NV29/M11. Đồng bộ mốc đọc trên client thuộc NV38/M13. Kết quả lời nhắn phụ khi share thuộc NV36/M12. Giữ các mục này mở tại task chủ trì hiện có. Chưa chạy ứng dụng Flutter, Redis, WebSocket liên thiết bị hoặc E2E toàn stack trong M1-01/M1-02.


### M1 · Task phát sinh từ review ngày 02/12/2026

| Task ID | Ưu tiên | Phạm vi và nghiệm thu | Trạng thái |
|---|---|---|---|
| M1-F01 | P0 | Chat bảo toàn liên kết mốc đọc–hội thoại. Hai alias được kiểm với hai hội thoại, kiểm DB và sự kiện khi từ chối. | Đạt kiểm thử Backend · 02/12/2026 |
| M1-F02 | P1 | Flutter share dùng ID server, cùng một lần gửi chỉ có một bản ở cache trước reload với cả hai thứ tự HTTP/WS. | Đạt kiểm thử cache và E2E · 02/12/2026 |
| M1-F03 | P1 | Flutter messagesOf giữ tin realtime khi tải trang đầu, kiểm callback và cache với lịch phát có kiểm soát. | Đạt kiểm thử cache và E2E · 02/12/2026 |
| M1-F04 | P1 | Đối chiếu client/dữ liệu trước migration hoặc ghi quyết định nghiệm thu thay thế. Lưu phiên bản và kết quả. | Hoàn thành đối chiếu trên fixture · R04 · Xem checkpoint 5 |

Sau F01–F03 chạy lại Backend, Flutter và E2E thật. Hoàn tất F04 và M1-07 trước khi duyệt lại M1-08. Giữ các bằng chứng lịch sử ở trên. [Finding, vị trí sửa và test tương ứng](reviews/M1_REVIEW.md).

### M1-F05 · P1 · Flutter Chat · Đạt regression, E2E và tái duyệt M1-08

Phụ thuộc F02/F03. Ngăn preview cũ làm xuất hiện lại tin đã xóa. Sửa GoDatabaseClient, bổ sung test stream/cache/callback, chạy lại regression và E2E trước khi tái duyệt M1-08. Xem M1-R05 trong [báo cáo](reviews/M1_REVIEW.md).

### M19-01 / M12-01 · Điểm đối soát NV62/NV34

M19 xác nhận attachment PowerSync có reader/writer và quan hệ một–nhiều. M12-01/NV34 cần kiểm tin cũ có từ hai attachment, giữ ID, metadata và URL từng tệp khi đọc lịch sử/thư viện. Chờ số đếm triển khai trước mọi đề xuất mapping hoặc DDL. Ma trận sáu bảng và kết quả hai DB thử nằm trong [báo cáo M19](M19_SCHEMA_COMPARISON.md).

### M3-01 · 05/12/2026 · Bằng chứng backend local

- NV59 (KEEP_BE): AuthMiddleware xác thực JWT và gắn actor. RequireAdmin cho phép moderator/admin. Admin service đăng ký cả hai middleware; truy cập tin nhắn đi qua kiểm membership/owner của Chat. Test mới backend/core/middleware/auth_test.go kiểm guest=401, user=403, moderator/admin tới handler thử=204 và đúng actor. Đây là status của handler thử; mỗi API nghiệp vụ có payload riêng. TestMessageRoutesPostgres chạy lại trên DB local với đủ năm actor, gồm admin ngoài hội thoại. Đối chiếu policy PowerSync cũ và phạm vi local theo M19.
- NV60 (NEED_REVIEW): Identity/Post/Chat/Admin đều gọi config.OpenPostgresPool ở entry; Gateway dùng core/config cho cấu hình. go list -deps ./cmd/server trên năm service đều không chứa identity/internal/database. Đã rà Dockerfile, go.work, build tag và go:generate trong Identity. NewDBPool vẫn giữ; chưa có bằng chứng hoặc quyết định cho phép xóa. Cả hai helper đặt 25 kết nối mở, 10 idle và lifetime 15 phút theo source. Probe gọi OpenPostgresPool trên PostgreSQL fixture, SELECT 1 thành công và Stats.MaxOpenConnections=25.
- Go core đạt go test -count=1 ./..., go vet ./..., go build ./...; fixture đã dừng. Chỉ thêm test và cập nhật tài liệu. Không phát sinh thay đổi contract cần ghi ở API_CONTRACT. M3-02 sẽ kiểm các nhánh lỗi và regression Backend riêng.

### M3-02 · 05/12/2026 · Kết quả kiểm thử Backend local

- NV59 — `backend/core/middleware/auth_test.go`, TestAuthRequestOutcomes. Đạt cả 10 tổ hợp theo middleware bắt buộc/tùy chọn và header thiếu, sai scheme, token lỗi, hết hạn, hợp lệ. Route bắt buộc trả 401 với mã lần lượt 30003, 30001, 30001, 30002 và dừng trước handler. Route tùy chọn cho bốn ca này vào handler với danh tính khách. Token hợp lệ gắn đúng UUID ở cả hai route. TestAdminRouteRoles và TestMessageRoutesPostgres cũng đạt.
- NV60 — `backend/services/identity/internal/database/shared_pool_test.go`, TestSharedPostgresPool. Trên PostgreSQL local, tên DB ngẫu nhiên chưa tồn tại trả nil và SQLSTATE 3D000. Lần mở kế tiếp thành công trên DB fixture, current_database() đúng và MaxOpenConnections bằng 25. Test pool chỉ đọc dữ liệu. Kết quả này xác nhận giá trị trả về, chưa xác nhận giải phóng tài nguyên bên trong nhánh lỗi.
- Chạy go test -count=1, go vet và go build với toàn bộ package của sáu module trong backend/go.work. Cả ba lệnh exit 0. Đã truyền cả CORE_TEST_POSTGRES_DSN và CHAT_TEST_POSTGRES_DSN; đã dừng fixture. Admin và Post chưa có test Go riêng. Không chạy Flutter/APK ở bước Backend.
- **M3-F01 · P2 · Mở** — config.OpenPostgresPool trong backend/core/config/config.go tạo sql.DB rồi trả về khi Ping lỗi mà chưa gọi Close. Caller nhận nil nên không thể đóng handle đó. NewDBPool trong backend/services/identity/internal/database/db.go có cùng nhánh, vẫn thuộc NEED_REVIEW. Bổ sung kiểm thử vòng đời khi Ping lỗi và đóng pool trước khi trả lỗi ở đường đang dùng; giữ nguyên lỗi bọc, SQLSTATE và kết quả khi thành công. Rollback độc lập phần quản lý handle, chạy lại regression M3. Xử lý trước khi chốt M3-03.

### 05/12/2026 · M3-F01 đã đóng cho đường khởi tạo pool đang dùng

- Sửa `backend/core/config/config.go`. OpenPostgresPool gọi configurePostgresPool để cấu hình và Ping. Khi Ping lỗi, hàm đóng sql.DB trước khi trả nil cùng lỗi gốc bọc bằng %w.
- `backend/core/config/config_test.go` kiểm connector được đóng trước khi hàm trả về và errors.Is nhận diện được lỗi ban đầu. Chạy riêng TestConfigurePostgresPoolClosesOnPingFailure trước bản sửa trả exit 1 vì connector còn mở. Sau bản sửa, package core/config đạt.
- TestSharedPostgresPool đạt trên PostgreSQL local (SQLSTATE 3D000, lần mở hợp lệ kế tiếp và giới hạn 25). Regression Chat dùng cùng fixture. go test -count=1, go vet và go build đạt trên sáu module trong go.work. Fixture đã dừng.
- NewDBPool cũ của Identity tiếp tục thuộc NEED_REVIEW theo NV60. Bước tiếp theo M3-03.

### 05/12/2026 · M3-03 đạt trong phạm vi local

- NV59. Đã bổ sung assertion về trường data và lỗi role trong backend/core/middleware/auth_test.go. Thu năm payload lỗi, xác nhận cả 10 ca required/optional và bốn vai trò. Chat kiểm lại năm nhóm actor với PostgreSQL thật. docs/API_CONTRACT.md mục M3-03 ghi request, response, mapping client JSON/multipart/dashboard và đối chiếu lịch sử M19-03.
- NV60. Đối chiếu interface với bốn entry service. TestConfigurePostgresPoolClosesOnPingFailure và TestSharedPostgresPool đạt. Giữ quyết định NEED_REVIEW cho NewDBPool.
- Chạy go test -count=1 -v cho core/middleware, core/config, services/identity/internal/database và services/chat/cmd/server từ backend. Bốn package đạt, fixture đã dừng. Lượt này chỉ sửa test và tài liệu. Bước tiếp M3-04 xác nhận đường gọi thực tế của module dùng chung.

### 05/12/2026 · M3-04 đạt · Caller của thư viện Go trên local

Đã build mới và chạy cả năm cmd/server từ backend/services với fixture PostgreSQL m19_init_6569bf2d0c. Trong main.go của Identity (:33, :43), Post (:33, :42), Chat (:33, :45) và Admin (:32, :42), mỗi entry gọi config.OpenPostgresPool trước khi lắng nghe HTTP, đăng ký defer db.Close() và truyền cùng handle cho repository. Gateway dùng core/config để đọc địa chỉ upstream và đăng ký middleware trước proxy cho nhóm admin.

| Đường gọi đã chạy (GET, không gửi token) | Kết quả quan sát |
|---|---|
| Gateway → Identity /api/v1/users/search?q=m304localfixture | 200, code 20000, có message và data |
| Gateway → Post /api/v1/posts/feed?limit=1 | 200, code 20000, có message và data |
| Gateway → Post /api/v1/posts/saved | 401, code 30003, có message, vắng data |
| Gateway → Chat /api/v1/chats/conversations | 401, code 30003, cùng dạng lỗi |
| Gateway /api/v1/admin/users | 401, code 30003 tại middleware Gateway |
| Admin trực tiếp /api/v1/admin/users | 401, code 30003 tại middleware Admin |

Các nhánh từ chối kết thúc ở middleware. Kết quả 401 không chứng minh đã thực hiện truy vấn nghiệp vụ. Bằng chứng Flutter về empty, dữ liệu cache, retry và mapping quyền của luồng Chat có ở M19-04; lượt này xác minh caller service theo tiêu chí dành cho module nội bộ. Chưa chạy APK, Dashboard hoặc E2E mới bằng tài khoản đăng nhập ở bước này. Đã dừng năm tiến trình thử và DB. Chỉ cập nhật MIGRATION_TASKS.md và MIGRATION_PROGRESS.md. Bước tiếp M3-05.

### 05/12/2026 · M3-05 đạt E2E local

Dùng PostgreSQL fixture m19_init_6569bf2d0c và entry Go build từ source. Flutter test VM gọi Gateway → Identity/Chat qua HTTP thật. Chạy test/integration/m19_contract_test.dart với M19_GATEWAY_URL. Trước restart chọn hai test theo tên (M19 v1 Chat contract, M19 repository maps); sau restart chọn M19 reopens saved với M19_SAVED_CHAT, M19_SAVED_MESSAGE, M19_SAVED_READER lấy từ fixture. Tổng 3/3 ca được chọn đạt.

| Nghiệp vụ | Kết quả thực tế |
|---|---|
| Quyền đọc và sửa | Thành viên đọc được, tác giả sửa qua cả hai đường dẫn. Khách đọc nhận 401/30003, thành viên sửa tin của người khác nhận 403/30006. GET tiếp theo vẫn thấy nội dung tác giả đã lưu. |
| Retry và mở lại | Khi bỏ token, lần sửa lỗi giữ nguyên nội dung cũ. Sau khôi phục phiên, sửa thành công. Repository mới của thành viên đọc lại đúng ID, nội dung, người gửi và thời điểm tạo. |
| Khởi động lại và pool | Dừng Gateway, Identity, Chat và PostgreSQL rồi khởi động lại. SQL xác nhận cùng ID tin mới, ID hội thoại và tác giả với nội dung saved on retry trước/sau restart. Với tin fixture cũ, SQL đối soát ID tin và mốc đã đọc, không có reaction. Flutter đăng nhập lại và đọc đúng tin cũ với danh sách reaction rỗng. |
| User/admin ngoài hội thoại | Tài khoản fixture mới đăng nhập qua Identity. User nhận 403/30006 khi liệt kê user quản trị và đọc hội thoại ngoài quyền. Đổi role trên riêng fixture, đăng nhập lại: admin gọi danh sách user nhận 200/20000, đọc cùng hội thoại vẫn nhận 403/30006. Đã trả role fixture về user. |

Phạm vi runtime là caller Flutter/repository và HTTP local; chưa chạy APK hoặc kiểm tra giao diện thiết bị ở bước này. Ca moderator ở M3-03. PostgreSQL và các service thử đã dừng. Tài khoản/tin thử được giữ trong fixture để phục vụ regression. Hai tài liệu tiến độ là các file dự án được sửa. Tiếp theo M3-06 rà NewDBPool theo điều kiện cleanup và chờ xác nhận danh sách trước khi xóa.

### 05/12/2026 · M3-06 đã rà · Chờ duyệt một file

Đề xuất xóa riêng backend/services/identity/internal/database/db.go (NewDBPool) cho bản local. go list -deps trên năm entry ở Windows/Linux, build Identity và Go overlay loại file đã xác minh độc lập. TestSharedPostgresPool chạy đạt với overlay và PostgreSQL thật. Giữ shared_pool_test.go, driver pgx và pool dùng chung. Xem mục M3-06 cuối CLEANUP_REPORT.md. Chưa xóa; sau xác nhận mới thực hiện và kiểm thử lại. M3-07 chờ kết quả.

### 06/12/2026 · M3-06 đạt sau cleanup local

Đã được duyệt và xóa backend/services/identity/internal/database/db.go (NewDBPool). Giữ shared_pool_test.go và driver pgx. Sáu module Go đạt test/vet/build, Identity đạt build Linux. Flutter E2E 3/3 qua Gateway, Identity, Chat và PostgreSQL đạt, gồm đăng nhập lại sau restart và xác minh SQL. Xem CLEANUP_REPORT.md mục M3-06. M3-07 tiếp tục regression mở rộng.

### 06/12/2026 · M3-07 đạt hồi quy local sau M3-06

Build mới năm entry Go. Trên m19_init_6569bf2d0c, go test -count=1 đạt ở core/config, core/middleware, Identity internal/database, Chat và Gateway cmd/server với cả hai DSN test. Kiểm GET /api/v1/admin/users?limit=1 qua Gateway và trực tiếp tại Admin. Kiểm GET lịch sử Chat qua Gateway với tài khoản thử ngoài hội thoại. Mỗi lần đổi vai trò trong users đều đăng nhập lại và đã trả vai trò về user sau test.

| Actor | Admin qua Gateway | Admin trực tiếp | Chat ngoài hội thoại |
|---|---|---|---|
| Khách | 401/30003 | 401/30003 | 401/30003 |
| User | 403/30006 | 403/30006 | 403/30006 |
| Moderator | 200/20000 | 200/20000 | 403/30006 |
| Admin | 200/20000 | 200/20000 | 403/30006 |

Cả 12 ca đúng HTTP/code, mọi phản hồi lỗi đều vắng data. So với M3-05, quyền user/admin khớp và đã kiểm thêm moderator, khách và endpoint trực tiếp.

Flutter test --no-pub --concurrency=1 trên test/integration/m19_contract_test.dart và test/integration/m1_gateway_contract_test.dart. Lượt đầu đạt 5/7 do dùng ID người nhận từ seed khác. SQL xác nhận ID 272e4491-ffc1-43c2-a41a-10132a7b7115 vắng trong users. Chọn lại từ posts JOIN profiles JOIN users JOIN messages theo bài approved đã chia sẻ trước 06/12, M1_POST_ID=77024b15-24f3-43bb-a298-929bfa19f37b và M1_RECIPIENT_ID=efaa9fef-defd-4fdd-97fd-c1b3ca6406e9. Chạy lại đạt 7/7, 0 skip. Đã kiểm mở tin cũ, quyền sửa và retry, SharePost, menu hẹp, đọc và reaction ở ChatPage. SQL trước/sau khớp ID hội thoại, tin và người đọc của fixture cũ, last_read_message_id đúng và reaction rỗng.

Phạm vi M3 là thư viện Go nội bộ. Dùng caller Flutter hiện hữu và dữ liệu thử M19 trước cleanup làm baseline. Chưa có snapshot sản phẩm trước migration, ảnh chuẩn hay APK PowerSync để kết luận tương đương giao diện bản gốc. Đã dừng năm service và PostgreSQL. Tiếp theo M3-08.

### 06/12/2026 · M3-08 FAIL · Mở lại phạm vi kiểm thử M3-02 và M3-07

| Task | Ưu tiên và phụ thuộc | Phạm vi, nghiệm thu và kiểm thử |
|---|---|---|
| M3-F02 · M3-R01 | P1 High · NV59, phối hợp M15/NV47 và Identity | core/middleware/ratelimit.go, service sử dụng JWT và trạng thái khóa. Sau khóa, token cũ phải bị từ chối ở Chat/Post, kiểm cả khi Redis tắt, lỗi hoặc đang hoạt động. Kiểm mở khóa, refresh và actor khác. Rủi ro kiểm DB lặp và cache cũ. Tách patch để rollback riêng. |
| M3-F03 · M3-R02 | P2 Medium · NV60, sau M3-F02 theo ưu tiên | core/config/config.go và test pool. Bảo toàn tham số pgx có ký tự đặc biệt. Kiểm parser, đăng nhập PostgreSQL thật, SQLSTATE và log. Rủi ro đổi cách xử lý SSL. Hoàn tác riêng phần tạo DSN nếu có regression. |

Xem [bằng chứng và vị trí source](reviews/M3_REVIEW.md). Sau hai task, chạy lại M3-02/05/07 và yêu cầu reviewer khác tác giả xác nhận M3-08. M3-06 giữ kết quả cleanup.

### 06/12/2026 · M3-F02 · Đạt kiểm thử local, chờ review lại

- Thay đổi backend/core/middleware/ratelimit.go và cmd/server/main.go của Identity, Post, Admin, Chat và Gateway. Các service có DB đọc users.is_blocked theo khóa chính, một lần cho mỗi request có JWT hợp lệ. Giữ kiểm token bị thu hồi qua Redis. Gateway dùng Identity /users/me cho upload và AI bảo vệ, timeout 5 giây. Chat kiểm đúng query token trước upgrade và bỏ kiểm khóa người dùng bằng cache cũ tại internal/handler/chat_handler.go. Admin vẫn ghi blacklist:user cho tương thích, có thể rà riêng khi cleanup.
- Test tại Chat cmd/server/main_test.go, message_routes_integration_test.go và Gateway cmd/server/main_test.go. go test -count=1, go vet, go build đạt trên toàn bộ sáu module. Test bao phủ header khác query khi bắt tay WS và lỗi upstream ở Gateway.
- Chạy năm entry với PostgreSQL thật lần lượt khi Redis tắt, miniredis v2.35.0 hoạt động và miniredis trả ERR. Mỗi lượt 13 request. Chat/Post trực tiếp và qua Gateway, upload và login mới đều 403/30005 trong khi khóa. Actor khác 200. Sau mở khóa, access token còn hạn và login mới đạt 200. Refresh token cũ 401/30002 cả trong và sau khóa. Đã hoàn nguyên role và mở khóa các tài khoản thử, dừng fixture. Miniredis chỉ ở thư mục tạm. Chưa chạy Redis server thật, WS đang kết nối, tải đồng thời hoặc AI thật. Rollback theo nhóm thay đổi middleware và caller. M3-08 vẫn cần tái duyệt.

### 06/12/2026 · M3-F03 đạt local · M3-R02 chờ tái duyệt

backend/core/config/config.go dựng URL PostgreSQL bằng url.UserPassword và url.Values để tách thông tin đăng nhập khỏi host, port, dbname và sslmode. backend/core/config/config_test.go kiểm giá trị rỗng, khoảng trắng, Unicode, dấu nháy, gạch chéo ngược, dấu phân cách URL, IPv6 và SSL require ở bước mã hóa. backend/services/identity/internal/database/shared_pool_test.go kiểm lỗi port sai đã che mật khẩu và giữ ca SQLSTATE 3D000. Probe tạm với SCRAM trên PostgreSQL local xác nhận đúng current_user có khoảng trắng, current_database và mật khẩu Unicode chứa khoảng trắng, nháy, gạch chéo ngược và ký tự URL. Mật khẩu sai bị từ chối. Đã gỡ role tạm. go test -count=1, go vet, go build đạt trên sáu module go.work. Fixture dùng sslmode=disable, chưa bắt tay TLS. Rollback riêng postgresDSN nếu có regression.

### 06/12/2026 · Hồi quy M3-02/05/07 sau F02 và F03

Đã build lại năm entry trên fixture m19_init_6569bf2d0c. Ma trận M3-07 đạt 12/12. Bốn GET bổ sung dùng access token có trước khi khóa trên Chat và Post qua Gateway và trực tiếp đều trả 403/30005 khi tắt Redis. Flutter test VM M19 và M1 đạt 7/7 với cặp ID đã kiểm ở M3-07. Truy vấn trước/sau khớp tin, hội thoại, người đọc và mốc đọc cũ, reaction rỗng. Đã trả role user, mở khóa tài khoản thử và dừng năm service cùng PostgreSQL. M3-08 cần reviewer khác tác giả chạy lại R01/R02.

### 06/12/2026 · M3-F04 · P1 · Mở · M3-R03

Gateway và Chat ghi query token WebSocket vào access log. Phụ thuộc M3-F02, liên quan NV59. Kiểm backend/services/{gateway,chat}/cmd/server/main.go và logger Gin. Lọc dữ liệu xác thực tại điểm ghi log, giữ URL truyền qua proxy. Test 101/401/403/502, stdout/stderr, handshake với token hợp lệ và token tài khoản đã khóa. Rủi ro mất log vận hành hoặc làm thay đổi request. Tách thay đổi logger để rollback riêng. Xem docs/reviews/M3_REVIEW.md mục M3-R03.

### 06/12/2026 · M3-08 tái duyệt FAIL do M3-R03

Reviewer độc lập xác nhận đóng M3-F02 (18/18 HTTP) và M3-F03 (SCRAM, 28P01, 3D000 và redaction). Còn M3-F04 về log WebSocket. Kết quả chi tiết trong [báo cáo](reviews/M3_REVIEW.md).

### 06/12/2026 · M3-F04 đạt · M3-R03 đóng

- Thêm backend/core/middleware/websocket_log.go và websocket_log_test.go. Gateway và Chat dùng WebSocketRouter trong cmd/server/main.go, ghi method, path, status và thời gian của /ws/chat. Nhánh recovery tránh dump URI, thông báo panic và query. Redirect dấu / cuối giữ tham số cho client. Các route khác dùng logger và recovery Gin thông thường.
- Lượt thử đầu trả 101 nhưng hết hạn 5 giây khi chờ connected. RegisterClient gửi qua channel trước khi Hub bảo đảm đã cập nhật map. Chat internal/handler/chat_handler.go đưa xác nhận vào hàng đợi riêng trước khi đăng ký. Test mới services/chat/cmd/server/main_test.go kiểm bản tin đầu qua 5 kết nối liên tiếp. Debug chạy 5 lượt đạt. Reviewer độc lập chạy 10 lượt đạt.
- Năm entry mới, PostgreSQL fixture, Redis tắt, Gin release. WebSocket qua Gateway với hai tham số token trả 401 khi sai, 101 và connected khi hợp lệ, 403 khi bị khóa, 502 khi dừng Chat. File log Gateway bị khóa khi tiến trình đang chạy nên đã đọc lại stdout/stderr sau khi dừng. Đủ 4 status ở Gateway và 3 ở Chat. Không tìm thấy query token, mẫu JWT hoặc hai marker. Test panic và redirect đạt. Go test -count=1, vet, build trên sáu module đạt. HTTP 12/12 và JWT sau khóa 4/4 đạt. Flutter M19 và M1 7/7, SQL fixture cũ khớp. Đã dừng năm service và PostgreSQL. Nếu cần rollback, giữ cơ chế che query khi thay đổi logger và tách riêng phần thứ tự xác nhận.

### 08/12/2026 · M2-01 đạt Backend local · NV57 và NV59

M1-08 và M3-08 đã đạt PASS_WITH_NOTES. Theo MIGRATION_PLAN mục phụ thuộc, tái sử dụng registerPostRoutes của M1 và kiểm quyền đã duyệt ở M3. Đã build lại Identity, Chat, Gateway, chạy go vet và go test -count=1 cho Gateway, Chat và core/middleware. Các lệnh đạt, có CHAT_TEST_POSTGRES_DSN trỏ fixture m19_init_6569bf2d0c. Đã dừng ba tiến trình và PostgreSQL.

- 20:07:03 Chat kết nối PostgreSQL và lắng nghe cổng 59076, Gateway cổng 59077. GET /health trả healthy. 20:07:05 Gateway nhận POST /api/v1/posts/77024b15-24f3-43bb-a298-929bfa19f37b/share?post_id=old&source=feed. Chat nhận POST /api/v1/chats/share-post với post_id từ path và source=feed, trả 200. GET lịch sử qua tài khoản nhận khớp ID tin f5eb33ef-bd65-4def-b2fe-bfd2ce737969 và shared_post_id.
- Thiếu JWT khi share trả 401/30003. Actor ngoài hội thoại bị từ chối read và thêm reaction 403/30006. Người nhận gọi read, thêm và xóa reaction thành công 200/20000, trường read, reacted, removed lần lượt true. Ma trận admin và owner theo M3-07.
- Cùng IP loopback, Redis tắt, 3 lượt đăng ký và 27 login body rỗng qua được bộ giới hạn auth (login bị validation 400/20001). Lượt auth 31 trả 429/20002. Health còn hoạt động tới tổng lượt 300. GET danh sách hội thoại lượt 301 trả 429/20002. Chưa đo reset sau 60 giây hoặc Redis thật.
- Kết quả đủ cho M2-01. Chỉ cập nhật tài liệu. M2-02 kiểm trạng thái DB trước/sau request lỗi và thành công, giới hạn sau khi hết cửa sổ.

### 08/12/2026 · M2-02 đạt Backend local · NV57/NV59

Build mới Gateway, Identity và Chat, PostgreSQL m19_init_6569bf2d0c, Redis tắt, Gin release, cùng IP loopback. Gateway 59219 trả healthy. go vet và go test -count=1 đạt cho Gateway, Chat và core/middleware với CHAT_TEST_POSTGRES_DSN thật. Probe Go tạm đọc SQL qua kết nối riêng. Đã dừng ba service và PostgreSQL.

| Ca | HTTP và kết quả SQL |
|---|---|
| Trước khi chia sẻ, khách và ID bài sai | Ban đầu chưa có tin của người gửi hoặc membership của hai tài khoản mới. Sau 401/30003 và 400/20001 vẫn như ban đầu. |
| POST share có post_id cũ ở query | 200/20000. Đúng một tin 989a68c9-ac45-4808-9f85-f0f8c3bf484c gắn bài 77024b15-24f3-43bb-a298-929bfa19f37b, đúng hai người, mốc đọc người nhận NULL và chưa có reaction. GET lịch sử khớp ID. |
| Người ngoài đọc hoặc thêm reaction | Cả hai 403/30006. Mốc đọc và reaction giữ trạng thái ban đầu. |
| Thành viên đọc, thêm và xóa reaction | 200/20000, last_read_message_id khớp tin. Thêm đúng một hàng cho người nhận và emoji đã gửi. Người ngoài DELETE trả 403/30006, hàng vẫn còn. Người nhận DELETE thành công, còn 0 hàng. |
| Lượt tổng 301 gửi reaction | 429/20002, SQL vẫn 0 hàng. Gửi lại sau reset thành công đúng một hàng. Xóa lại còn 0 và giữ đúng mốc đọc. |

12/12 mốc SQL đạt. Đo bằng Stopwatch, bắt đầu auth sau health khoảng 5 giây. Lượt auth thứ 31 và tổng thứ 301 bị chặn. Tại 58,02 giây GET conversations còn 429. Tại 61,06 giây GET trả 200/20000 trong khi login vẫn 429. Sau 61,02 giây tính từ lúc bắt đầu auth, POST login với JSON rỗng trả đúng lỗi validation 400/20001. Hai cửa sổ 60 giây đặt lại độc lập. Chưa kiểm Redis server thật hoặc tải đồng thời. M2-03 tiếp tục đối chiếu caller và payload.

### 08/12/2026 · M2-03 đạt contract v1 local

Thêm frontend/mobile_app/test/integration/m2_gateway_contract_test.dart. Tách lớp thu request/response trong bộ M19 thành gateway_trace.dart để dùng chung, cập nhật m19_contract_test.dart. Đã kiểm share, hai route read, thêm/xóa reaction và mapping 400/401/403/429. Xem ma trận trong API_CONTRACT.md mục M2-03. Chỉ thay test và tài liệu.

Build Gateway, Identity, Chat, go vet và go test -count=1 cho Gateway, Chat, core/middleware đạt. Flutter analyze --no-pub trên ba file đạt dù bước kiểm phiên bản SDK báo lỗi chứng chỉ Git. Flutter test --no-pub --concurrency=1 chạy M19 trước M2 qua PostgreSQL m19_init_6569bf2d0c và Gateway mới, Redis tắt. M19 3/3 và M2 2/2, 0 skip. Truyền M19_GATEWAY_URL và M2_GATEWAY_URL cùng base /api/v1, M19_SAVED_CHAT/MESSAGE/READER từ fixture cũ, M1_POST_ID như M2-02 và M2_ISOLATED_RATE_TEST=true. Đã dừng ba service và PostgreSQL. M2-04 kiểm caller hiện hữu ở tầng tích hợp.

### 08/12/2026 · M2-04 đạt kết nối Flutter local

NV57 đi từ SharePost và ChatPage qua PostBloc/ChatBloc, PostsRepository/ChatsRepository, GoDatabaseClient và GoApiClient. bootstrap.dart dùng constructor mặc định. Đã thêm ca trong frontend/mobile_app/test/integration/m2_gateway_contract_test.dart dùng API_BASE_URL như ứng dụng, đăng ký hai tài khoản, chia sẻ bài, kiểm ID tin và sharedPostId ở máy nhận. Mỗi lần thêm hoặc gỡ 👍 đều đọc lại qua adapter và repository mới. NV59 xác nhận client nhận đúng 429/20002. Không đổi runtime, giao diện, contract hay schema.

Dùng cấu hình M2-03, thêm Post, đặt API_BASE_URL và M1_GATEWAY_URL cùng URL Gateway /api/v1, M1_RECIPIENT_ID=efaa9fef-defd-4fdd-97fd-c1b3ca6406e9. Flutter test --no-pub --concurrency=1 theo thứ tự share_post_cache_test, message_history_cache_test, integration/m1_gateway_contract_test, integration/m19_contract_test, integration/m2_gateway_contract_test. Đạt 5+3+4+3+3 = 18, không bỏ qua ca nào. Bao gồm share bị từ chối rồi thử lại, menu hẹp, đọc và bật/tắt reaction trên ChatPage, cache HTTP/WS, mở lại lịch sử, 400/401/403/429. Log Chat có share 404 rồi 200 và hai route read 200. Flutter analyze file M2 đạt. Go build bốn entry, vet và test -count=1 Gateway, Chat và core/middleware đạt. Không có Gateway gốc để chạy song song, dùng baseline M1. Chưa chạy APK hoặc so ảnh hai bản.

Theo dõi M13-04/NV38 riêng. GoDatabaseClient.readMessage trong packages/database_client/lib/src/go_database_client.dart dòng 1342 bắt mọi lỗi và không trả lỗi cho caller. Kiểm timeout và 403 khi mở lại, so badge với mốc DB trước khi quyết định cách báo lỗi. Chưa kết luận sai UI. M2-05 cần đối soát trực tiếp SQL sau thao tác UI và mở lại, kể cả khi Gateway từ chối.

### 10/12/2026 · M2-05 đạt E2E local

Build bốn entry Go từ source hiện tại. Chạy Identity, Post, Chat, Gateway với PostgreSQL thử m19_init_6569bf2d0c, Redis tắt. Dùng Flutter test --no-pub và các define M1 trong M2-04. Bốn ca ở test/integration/m1_gateway_contract_test.dart đạt, gồm hai màn hình SharePost và ChatPage. Nhánh chia sẻ bài thiếu hiển thị trạng thái lỗi, sau đó người dùng chọn bài hợp lệ và gửi thành công. Caller cũng xác minh mã từ chối cho khách và người ngoài hội thoại. Ma trận quyền chi tiết theo M3-07.

| Kiểm tra | Bằng chứng thực tế |
|---|---|
| NV57 · Chia sẻ | Truy vấn messages từ thời điểm bắt đầu do DB cấp, nối profiles của người gửi trong ca giao diện. Có đúng 1 tin, shared_post_id bằng 77024b15-24f3-43bb-a298-929bfa19f37b và participants có người nhận efaa9fef-defd-4fdd-97fd-c1b3ca6406e9. |
| NV57 · Đọc và mở lại | Sau khi ChatPage đọc tin và bật/tắt 👍, JOIN participants.last_read_message_id = messages.id trả đúng người nhận của tin 04bc38f9-3f6f-46b7-9ddf-a279af28116f trong hội thoại f56667bc-8037-4a08-b369-e3ca31d73c71. SQL kiểm message_reactions rỗng. Dừng và mở lại cả bốn dịch vụ. Truyền chính bộ ID và email vừa lấy từ SQL vào ca M19 reopens saved ChatPage fixture after service restart. Client Flutter mới đăng nhập, đọc qua ChatsRepository, xác nhận đúng ID, nội dung và danh sách reaction rỗng. Một ca đạt. |
| NV59 · Từ chối và gửi lại | Dùng phiên đăng nhập hợp lệ của người nhận trên cùng tin. Khi hết hạn mức IP local, POST reaction trả 429/20002. Kết nối SQL riêng đếm 0 hàng. Sau khi health trở về 200, gửi lại thành công và SQL đếm đúng 1 hàng. DELETE thành công, truy vấn ban đầu khớp lại cùng tin, mốc đọc và 0 reaction. |

Đã dừng toàn bộ tiến trình thử. Tổng 5 ca Flutter đạt, kèm kiểm tra HTTP/SQL độc lập. Giao diện chạy trong Flutter widget test với Backend thật. Chưa chạy APK trên thiết bị. Chỉ cập nhật tài liệu. M2-06 rà soát ứng viên cleanup theo quy trình xác nhận.

### 10/12/2026 · M2-06 đã rà soát, chờ duyệt

Đề xuất xóa riêng backend/services/gateway/server.exe trong phạm vi các entry local đã kiểm. Đã lưu hash, bằng chứng build và đường gọi trực tiếp/gián tiếp vào CLEANUP_REPORT.md mục M2-06. Các route, middleware và caller Flutter được giữ. Go test Gateway và core/middleware đạt. Đã xóa 0 file. Bước đang chờ là xác nhận danh sách rồi build và chạy E2E sau cleanup.

### 10/12/2026 · M2-06 đạt sau cleanup

Đã xóa riêng backend/services/gateway/server.exe theo xác nhận. Bản sao phục hồi ở %TEMP%/m206-backup-d72a5e1037d94ea59990f2f4f51a328f/server.exe, SHA-256 khớp bản gốc. Sau khi xóa, go build bốn entry Identity, Post, Chat, Gateway vào thư mục tạm thành công. Go vet và go test -count=1 đạt cho ./services/gateway/... và ./core/middleware. Flutter test --no-pub --concurrency=1 trên m1_gateway_contract_test.dart và m2_gateway_contract_test.dart qua Gateway mới với PostgreSQL local đạt 7/7. Đã kiểm chia sẻ, đánh dấu đọc, thêm/gỡ reaction, mapping lỗi và giới hạn 429. Đã dừng fixture và xác nhận file đã xóa vẫn vắng mặt trong workspace. M2-07 còn mở để kiểm hồi quy với dữ liệu có trước migration.

### 10/12/2026 · M2-07 · kết quả hồi quy sau cleanup

| Nhóm kiểm tra | Đầu vào và kết quả |
|---|---|
| Mở lại dữ liệu đã lưu | Dùng chính message ID 04bc38f9-3f6f-46b7-9ddf-a279af28116f và conversation ID f56667bc-8037-4a08-b369-e3ca31d73c71 từ checkpoint M2-05. Trước lượt chạy, đối chiếu PostgreSQL qua messages, participants, users, profiles và message_reactions. Xác nhận nội dung tin, actor fixture, mốc đọc của người nhận và 0 reaction. Sau toàn bộ suite, cùng truy vấn trả đúng bộ ID và tài khoản. |
| Flutter qua Gateway | Build mới Identity, Post, Chat và Gateway. PostgreSQL m19_init_6569bf2d0c, Redis tắt. Chạy flutter test --no-pub --concurrency=1 theo thứ tự integration/m19_contract_test.dart, integration/m1_gateway_contract_test.dart và integration/m2_gateway_contract_test.dart trong thư mục test. Dùng các define M2-04, thay bộ M19_SAVED_CHAT/MESSAGE/READER bằng dữ liệu M2-05. Đạt 3+4+3 = 10 ca. Bao gồm đăng nhập lại và mở tin cũ, share qua màn hình sau lỗi, đánh dấu đọc, thêm/gỡ reaction, menu màn hình hẹp và mapping 429. So với checkpoint trước cleanup, các nhóm ca M1/M2/M19 vẫn đạt. Đã dừng fixture. |
| PowerSync gốc | Trích SELECT trong sharePost và UPDATE trong readMessage từ bản sao Flutter đã nhận diện ở M1-F04. Chạy sqlite3 :memory: với Alice/Bob/Carol chung một nhóm và hai tin chưa đọc. SELECT trả group, đọc m1 cho m1=1, m2=0. Kết quả khớp bảng M1-F04. Khác biệt người nhận và mốc đọc thuộc M12/NV36 và M13/NV38. |

**Phạm vi còn mở.** Fixture M2-05 được tạo sau migration và trước cleanup. Rà soát workspace cùng hai thư mục bản sao được nêu ở M1-F04 chưa tìm được snapshot nghiệp vụ trước migration hoặc cặp ảnh tham chiếu của cùng luồng SharePost/ChatPage. Chưa phát lại giao diện APK cũ trên dữ liệu gốc. Có thể đóng tiêu chí còn lại bằng bộ baseline đã xác minh hoặc khi chủ dự án chấp nhận kết quả fixture local cho riêng M2-07. M2-08 chờ quyết định này.

### 10/12/2026 · M2-08 FAIL · hai task phát sinh

| ID | Phạm vi, ưu tiên và phụ thuộc | File, xử lý và tiêu chí nghiệm thu |
|---|---|---|
| M2-F01 · PASS | P1 · Đã tái duyệt M2-04 và M2-08. | go_api_client.dart · refreshTokens và _request. Áp dụng hạn chờ cho refresh và request gửi lại sau 401, giữ một lần retry. Kiểm hai trường hợp bị chậm, caller nhận lỗi khi hết hạn, nhánh thành công vẫn đạt và không gửi thêm mutation. Chạy lại Flutter M2 qua Gateway thật. Rollback riêng thay đổi timeout nếu có hồi quy. |
| M2-F02 · Đã sửa, đạt Miniredis, chờ Redis thật | P2 · M2/M3 · trước nghiệm thu cấu hình bật Redis. | backend/core/cache/redis.go · IncrWithExpire. Bảo đảm tăng counter và đặt hạn nguyên tử. Kiểm TTL sau lần đầu, đếm trong cửa sổ, hết hạn và fallback khi lỗi. Giữ nguyên ngưỡng/mã 429. Rollback riêng helper nếu cần. |

Đã nghiệm thu M2-07 theo fixture local. Reviewer độc lập kết luận FAIL đối với M2-08 sau khi đối chiếu lỗi timeout với tiêu chí M2-04. Xem reviews/M2_REVIEW.md.

### 10/12/2026 · M2-F01 hoàn thành

Đã sửa frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart, bổ sung test/gateway_refresh_timeout_test.dart và cập nhật test/integration/m2_gateway_contract_test.dart trong mobile_app. Timeout 15 giây áp dụng riêng cho lần gửi đầu, refresh và một lần gửi lại. Khi refresh quá hạn, caller nhận lỗi 401 ban đầu theo cách xử lý refresh thất bại hiện có. Khi gửi lại quá hạn, caller nhận TimeoutException. Client không tự lặp thêm. Backend có thể đã nhận lần gửi khi client hết hạn chờ.

Đã chạy Flutter test --no-pub --concurrency=1 với gateway_refresh_timeout_test, integration/m1_gateway_contract_test và integration/m2_gateway_contract_test theo thứ tự, dùng define M2-04. Đạt 2+4+3 ca. Log Gateway của cùng message ID xác nhận POST reaction 401, POST refresh 200 rồi POST reaction 200. Repository mới đọc đúng một reaction và xác nhận danh sách rỗng sau khi gỡ. Đã dừng fixture PostgreSQL và bốn service. Reviewer tự chạy lại 2 ca timeout và chấp nhận M2-08 theo phạm vi local. M2-F02 còn mở cho cấu hình bật Redis.

**Phân tích tĩnh.** flutter analyze --no-pub trên ba file liên quan kết thúc với mã 1, 165 chẩn đoán. Trong go_api_client.dart, analyzer không phân giải package:flutter/foundation.dart và kIsWeb, đồng thời báo nhiều lint. Hai lỗi import và kIsWeb nằm ngoài phần sửa timeout. Kết luận PASS_WITH_NOTES dựa trên kiểm thử runtime và tái duyệt của reviewer. Chưa chạy build APK.

### 13/12/2026 · M2-F02 · kiểm thử local

backend/core/cache/redis.go dùng EVAL cho cửa sổ có TTL. Khóa mới nhận giá trị 1 và hạn trong cùng SET EX. Khóa cũ thiếu hạn được đặt hạn trước khi tăng. Lượt sau giữ nguyên thời điểm hết hạn. Mất phản hồi thì đóng kết nối và trả lỗi cho middleware để đếm cục bộ, tránh gửi lại lệnh đã có thể thực hiện. API và ngưỡng vẫn như M2-02.

backend/core/cache/redis_test.go kiểm đếm, reset sau 2 giây, sửa khóa cũ, 10 client đồng thời và mất phản hồi. backend/core/middleware/ratelimit_fallback_test.go kiểm chuỗi 200, 200, 429 ở ngưỡng thử 2 khi tắt Redis và khi kết nối thất bại. Đã chạy go test -count=1, go vet và go build cho ./core/... ./services/gateway/... từ backend, tất cả đạt. Dùng Miniredis v2.35.0 tạm chạy FastForward theo đồng hồ thật, đã dừng. Docker Desktop engine chưa chạy. Khi kiểm Redis thật, đặt M2_TEST_REDIS_ADDR trỏ host:port của Redis thử riêng cho phép EVAL rồi chạy go test -count=1 -v ./core/cache để xác nhận TestCounterWindow thực sự chạy. Ca này sẽ skip nếu thiếu biến.

### 13/12/2026 · M4-01 · Identity · PARTIAL

M2-08, M3-08 và M19-08 đủ điều kiện local. NV05 giữ email/mật khẩu như SupabaseAuthenticationClient. NV06 và NV07 chưa có API phone, Google hoặc GitHub. NV08 bản cũ gửi email và xác minh OTP, Identity chưa có contract recovery được duyệt. Chờ quyết định phạm vi local.

NV09 đã cập nhật internal/handler/auth_handler.go, internal/service/auth_service.go và internal/repository/identity_repo.go trong backend/services/identity. Logout giới hạn thu hồi theo user ID từ JWT và hash của refresh token. TTL chặn access tính theo exp, làm tròn lên theo giây. Khi truy vấn rotation lỗi SQL, trả về lỗi nội bộ theo contract hiện có. Kết quả không có hàng hoặc sai chủ vẫn là token không hợp lệ. Lỗi thu hồi hiện chỉ ghi log chung và vẫn trả logged_out theo hành vi cũ. Đề xuất dùng 500/90001 nếu SQL hoặc Redis đã cấu hình báo lỗi và cho phép lặp lại logout. Chờ duyệt trước khi đổi phản hồi.

Thêm internal/handler/session_test.go. Chạy go test -count=1 -v ./..., go vet ./... và go build ./... tại Identity, đạt cả ba lệnh với PostgreSQL 16.6 mới và migration 00001 phần Up. Bốn test đạt. TestSessionPostgres đi qua handler, JWT và SQL thật, kiểm email trùng, mật khẩu sai, đăng nhập lại, logout thiếu JWT, khác chủ, hai refresh đồng thời với một thành công và một 401/30002, từ chối token cũ, logout lặp, giữ phiên khác, 1 hash còn hiệu lực và 2 hàng đã thu hồi. TestRemainingSeconds kiểm TTL âm, 0, phần giây và 30 phút. Chưa kiểm blacklist trên Redis thật. Chưa chạy M4 qua Gateway hoặc Flutter.

M19-DB-01 · Cụm thử cũ m19_init_6569bf2d0c thiếu base/17070/6104, SQLSTATE 58P01. Lần chạy đầu trả 500 và lỗi khi dọn user thử, có thể còn dữ liệu thử. Đã dừng cụm. Không dùng cụm đó cho đến khi kiểm tra lại. Đã tải lại embedded-postgres-binaries-windows-amd64 16.6.0 từ Maven Central vì thiếu initdb.exe. Cụm mới đã dừng, binary trong %TEMP%/m4pg-a44bf1f447ae44d5aa307a33ac952079, dữ liệu riêng trong %TEMP%/m401-d079dd4d8e744459863c86f648e5dc5d/data. Chạy test với IDENTITY_TEST_POSTGRES_DSN và CORE_TEST_POSTGRES_DSN cùng trỏ DB thử postgres.

### 13/12/2026 · M4-01 đạt theo phạm vi đã duyệt

NV05 giữ email/mật khẩu. NV06, NV07 và NV08 DEFERRED theo quyết định của chủ dự án, giữ code hiện có. NV09 đã sửa internal/handler/auth_handler.go và bổ sung internal/handler/session_test.go trong Identity. Xem hợp đồng logout ở API_CONTRACT.md. Không đổi schema. Đã chạy go test -count=1 -v ./..., go vet ./... và go build ./... tại backend/services/identity. Cả 4 test đạt, gồm TestSessionPostgres trên PostgreSQL 16.6 với Miniredis. Đóng pool để kiểm lỗi SQL, dùng cổng local không có listener để kiểm lỗi Redis, chuyển sang Miniredis để xác nhận retry ghi đúng hash. Đã dừng cả hai fixture.

M4-02 kiểm qua entry Gateway/Identity. M4-04 cần xử lý GoApiClient.logout ở frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart dòng 286 đang nuốt lỗi rồi clearTokens. Kiểm tiếp GoAuthenticationClient và caller giao diện trước khi triển khai cho phép thử lại. Khi 401 tự refresh cần kiểm refresh_token trong body gửi lại có khớp phiên mới. Không tự động gửi thêm logout khi trạng thái ghi chưa xác định.

### 13/12/2026 · M4-02 đạt qua Gateway và Identity

Build mới hai entry từ backend/services/{gateway,identity}/cmd/server, chạy health và POST qua Gateway /api/v1/auth trên loopback. PostgreSQL 16.6 dùng cụm riêng của M4-01, kết nối pgx riêng đối chiếu user_id và hash refresh token. Hai lượt cuối đạt 13 request khi tắt Redis và 14 request với Miniredis. Tài khoản thử riêng từng lượt được dọn sau kiểm thử. Đã dừng các tiến trình thử.

| Ca | Kết quả HTTP và dữ liệu |
|---|---|
| NV05 | Đăng ký 200/20000, email trùng 409/50001, sai mật khẩu 401/30004. Đăng nhập trước và sau logout trả cùng ID. |
| NV09 · Điều kiện và rotation | Logout thiếu JWT 401/30003, thiếu refresh_token 400/20001, SQL vẫn active. Refresh thành công, hash cũ revoked và hash mới active. Dùng lại token cũ trả 401/30002. |
| NV09 · Lỗi SQL | Khóa riêng hàng của phiên thử trong transaction, đặt lock_timeout 300ms tại PostgreSQL thử. Logout trả 500/90001, bỏ data. Sau rollback khóa, phiên vẫn active. Khi Redis tắt, gửi lại thành công và logout lặp trả 200/20000. |
| NV09 · Lỗi Redis sau SQL | Miniredis trả lỗi lệnh. Logout 500/90001, bỏ data, SQL đã revoked. Sau phục hồi, thử lại cùng cặp token trả 200/20000, logged_out=true. TTL đo được 1800 giây khi access cấu hình 30 phút. Dùng lại access bị chặn 401/30001. |
| NV09 · Tách phiên | Sau logout, refresh của phiên vừa đóng bị từ chối 401/30002, phiên đăng ký ban đầu vẫn active ở cả hai cấu hình. |

Lượt thăm dò ban đầu hết hạn chờ client vì giới hạn khóa chưa có hiệu lực. Lần đo TTL đầu dùng lệnh inline và bỏ qua lỗi parse, số 0 không hợp lệ. Đã chuyển sang RESP với kiểm lỗi parse và chạy lại cả hai cấu hình. Bộ thử tạm tại %TEMP%/m402-b9ec38fe8986435c9c87ca31c04cd97c gồm probe.go, main.go của Miniredis và log. Chưa kiểm Redis thật hay UI. M4-03 đối chiếu payload và cách xử lý lỗi của caller.

### 13/12/2026 · M4-03 đã đối chiếu · M4-04 còn mở

Đã xác nhận request/response qua Gateway thật. Xem API_CONTRACT mục M4-03. Probe tạm m403_test.dart và dashboard.cjs trong %TEMP%/m403-54a1558331d54657b7d959d2b57e034d. Đã dừng dịch vụ và cụm PostgreSQL thử. Không thay đổi hợp đồng.

| Task | Ưu tiên, nơi xử lý và bằng chứng | Điều kiện kiểm thử |
|---|---|---|
| M4-04a · PASS local 13/12/2026 | P0 · go_api_client.dart dòng 289, 845, 863 và apiClient.ts dòng 195–205, 235. Sau refresh thành công, lần retry dùng body đã serialize trước rotation. Hai client đều tái hiện được phiên còn dùng được sau logout. | Tạo lại body riêng cho logout với refresh mới. Chỉ thử lại một lần. Kiểm cùng phiên, token mới bị từ chối sau logout và các request khác giữ nguyên body. |
| M4-04b · Đạt luồng API local, chờ E2E UI web | P1 · go_api_client.dart dòng 286, go_authentication_client.dart dòng 156, Layout.tsx dòng 201–214. Flutter bỏ qua lỗi, Dashboard có catch ở UI. | Báo lỗi 500 và cho phép retry, xác nhận kết quả trước khi kết thúc phiên theo luồng đã duyệt. Kiểm token storage, trạng thái UI và trường hợp access đã hết hạn. |

Cả hai phụ thuộc M4-03. Rollback theo từng client nếu phát sinh hồi quy. M4-05 chờ kiểm chứng lại M4-04.

### 13/12/2026 · M4-04a đạt local

Sau 401 và refresh thành công, GoApiClient._request trong frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart và apiRequest trong frontend/admin_dashboard/src/services/apiClient.ts tạo lại body riêng cho /auth/logout với refresh_token vừa nhận. Giữ giới hạn một lần gửi lại. Thêm ca kiểm cả hai token trong frontend/mobile_app/test/gateway_refresh_timeout_test.dart.

Môi trường M4-03 dựng lại riêng với Gateway, Identity, PostgreSQL và Miniredis. Cả hai caller nhận 200 sau retry và refresh bằng token vừa cấp bị từ chối 401/30002. Flutter 1 ca tích hợp và 3 ca hồi quy đạt, gồm hai ca timeout. Dashboard chạy adapter TypeScript trong Node với localStorage mô phỏng và HTTP thật, kiểm tsc --noEmit -p tsconfig.app.json đạt. Đã dừng fixture. M4-04b xử lý 500, kiểm UI và storage trước khi đóng M4-04.

### 13/12/2026 · M4-04b · xử lý logout lỗi

- Flutter dùng chung go_api_client.dart và go_authentication_client.dart. Lỗi 500 hoặc lỗi kết nối được chuyển lên caller. Chỉ xóa phiên sau xác nhận logged_out hoặc khi thông tin xác thực đã bị từ chối dứt điểm. Nếu refresh lỗi tạm thời trong lúc logout, giữ token để người dùng thử lại. Mobile lib/app/bloc/app_bloc.dart hiển thị snackbar có thể nhấn. Flutter Web lib/src/app/bloc/app_bloc.dart và home/view/home_layout.dart báo lỗi tại mục đăng xuất. Hai BLoC chặn thao tác trùng khi đang chờ.
- Dashboard src/services/apiClient.ts kiểm logged_out và truyền lỗi refresh tạm thời về thao tác logout. src/components/Layout.tsx giữ localStorage khi lỗi, hiển thị Thử lại và khóa nút khi gửi.
- Sáu ca trong test/gateway_refresh_timeout_test.dart và test/logout_retry_test.dart đạt. Widget test nhấn thông báo, xác nhận trạng thái còn đăng nhập và đúng hai lần gọi gồm một lần thử lại. Hai ca Flutter qua Gateway và hai kịch bản Dashboard Node qua HTTP thật đạt, gồm rotation và 500 do Miniredis, khôi phục rồi retry. GoAuthenticationClient giữ dữ liệu InMemoryTokenStorage sau lỗi và xóa sau thành công. Build lại Gateway và Identity, PostgreSQL 16.6 riêng. Đã dừng fixture.
- Dashboard tsc --noEmit và ESLint hai file đạt. Flutter Web pubspec.lock còn đường dẫn flutter_instagram_clone cũ. Đồng bộ theo pubspec hiện tại cần thay 89 dependency. Chỉ giải dependency trong bản tạm. Analyzer hai file Web ở bản tạm báo một info withOpacity đã có tại home_layout.dart. Theo dõi lockfile tại M21. M4-05 cần kiểm hành vi trên UI Dashboard và Web thật, lưu phiên sau mở lại. Chưa chạy APK.

### 13/12/2026 · M4-05 · E2E local · PARTIAL

Dùng Gateway, Identity, Post, Admin, Chat build từ source, bốn migration phần Up trên PostgreSQL 16.6 riêng và Miniredis. Các tài khoản đều là dữ liệu thử. Đã dừng fixture sau kiểm tra.

| Entry | Bằng chứng |
|---|---|
| Dashboard | Vite build với /api/v1, Chrome headless qua proxy cùng nguồn như nginx.conf. Đăng nhập admin, reload giữ cả ba mục storage. Khi Miniredis lỗi, logout 500 hiện Thử lại và vẫn giữ ba mục. Sau phục hồi, bấm lại trả 200, xóa ba mục và reload về /login. |
| Flutter Web | Entry gốc lỗi build, xem M21-F01. Bản tạm dùng source Web, bổ sung hai import và thay hai route Chat bằng widget trống. Chrome qua proxy cùng nguồn đăng nhập 200, reload GET /users/me 200 giữ đúng giá trị user_access_token. Logout 500 còn storage, thấy thông báo và nút Thử lại. Retry 200 xóa storage, reload vẫn ở /auth. Có một pageerror chung khi reload, chưa xác định nguyên nhân. Đây là lượt trước bản sửa WebSocket. |
| Flutter Mobile | Thêm frontend/mobile_app/test/integration/m4_session_test.dart. Test VM với SharedPreferences giả lập, adapter và repository thật. Tạo user, logout, login, đặt access không hợp lệ rồi tạo lại client. GET me 401, refresh 200, me 200, đúng user ID. Lượt đầu WebSocket dùng token cũ gây lỗi handshake. Sau sửa, kiểm sự kiện connected và log 101 trước khi logout. Mở lại thấy anonymous, storage rỗng, refresh cũ và mới cùng bị từ chối. SQL 3/3 hàng revoked. Cùng gateway_refresh_timeout_test.dart và logout_retry_test.dart đạt 7/7. Chưa thử APK trên thiết bị. |

Sửa tại frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart và packages/authentication_client/go_authentication_client/lib/src/go_authentication_client.dart. Khi khôi phục, đợi lấy được hồ sơ trước khi mở WebSocket để dùng token sau rotation. Xử lý lỗi Future ready của channel và chỉ ngắt đúng channel đó. Chạy lại test bằng flutter test --no-pub với M4_GATEWAY_URL chỉ đến /api/v1 của fixture riêng hỗ trợ Identity, Post, Chat và Gateway.

- M21-F01 · OPEN. Flutter Web pubspec.lock trỏ thư mục cũ. Sau khi giải dependency ở bản tạm, lib/main.dart thiếu import GoApiClient và SharedPreferences. lib/src/chats/view/chats_page.dart thiếu RealtimeChannel, _otherPartyId và tham chiếu ChatInbox.chatType không tồn tại. Cần build lại entry gốc rồi lặp luồng Chrome trước khi đóng M4-05.
- M2-F03 · OPEN. Khi gọi qua cổng khác, Chrome nhận hai giá trị Access-Control-Allow-Origin giống nhau và chặn POST /auth/login dù Gateway ghi 200. Kiểm tra middleware CORS ở Gateway và Identity, kiểm lại cả preflight lẫn phản hồi thực. Các lượt UI đạt ở trên sử dụng proxy cùng nguồn.

### 14/12/2026 · M21-F01 · Build Web đạt

frontend/web_app thay pubspec.yaml (api_repository trực tiếp), pubspec.lock (pub get --offline báo 89 thay đổi), lib/main.dart (GoApiClient và SharedPreferences), lib/src/chats/view/chats_page.dart (RealtimeChannel, khai báo _otherPartyId và nhận diện nhóm theo participant.id == id như phần chi tiết). flutter build web --debug --no-pub --no-wasm-dry-run --no-web-resources-cdn --dart-define=API_BASE_URL=http://127.0.0.1:35851/api/v1 đạt, giữ hai route Chat. Chưa kiểm chức năng gọi hoặc nhắn tin.

### 14/12/2026 · M2-F03 · Test Gateway đạt

backend/services/gateway/cmd/server/main.go bỏ bốn header Access-Control-Allow-* do middleware đã đặt tại Gateway (Origin, Credentials, Methods, Headers). cors_test.go dùng hai httptest server kiểm OPTIONS 204 và POST 401, giữ body và X-Service. go test -count=1 và go vet cho ./services/gateway/... ./core/middleware đạt. go build ./services/gateway/cmd/server ra binary fixture đạt. Chưa thay đổi chính sách origin.

### 14/12/2026 · M4-05 · Đạt kiểm thử phiên local NV05/NV09

Kết quả này thay trạng thái OPEN của M21-F01 (build) và M2-F03 (CORS) ngày 13/12. Chrome headless mở hai bản build trên cổng riêng, gọi trực tiếp Gateway 127.0.0.1:35851/api/v1. Dùng PostgreSQL và Miniredis thử riêng. Đã dừng các tiến trình fixture.

- Web gốc đăng nhập 200, reload /users/me 200, giữ nguyên user_access_token, WebSocket 101. OPTIONS logout 204. Khi giả lập lỗi Miniredis, POST logout 500 giữ token, ảnh màn hình hiện thông báo lỗi và Thử lại. Khôi phục rồi bấm lại được 200, xóa token và reload vẫn ở /auth. Không ghi nhận lại pageerror của bản tạm.
- Dashboard đăng nhập 200. Lần đầu script đợi đăng xuất trước khi mở menu nên timeout. Sau khi mở menu avatar đúng UI, reload giữ nguyên admin_token, admin_refresh_token và admin_user. Logout 500 hiện Thử lại và giữ cả ba giá trị. Retry 200 xóa cả ba, reload về /login. Không chỉnh source Dashboard.
- Mobile dùng bằng chứng 13/12 gồm đăng ký, đăng nhập, phục hồi phiên và thu hồi token (7/7 VM, SQL 3/3). Không chạy lại Mobile hay APK ngày 14/12. Không suy rộng sang đăng ký UI Web, cuộc gọi Chat, NV06–08 hoặc toàn bộ regression.
- M4-06 tiếp theo chỉ kiểm kê và đối chiếu dependency. Không xóa trước khi xác nhận. _otherPartyId hiện chỉ được gán, cần rà riêng ở Chat.

### 14/12/2026 · M4-06 · Chờ duyệt M4-C01

P1 · phụ thuộc M4-05. Xem CLEANUP_REPORT.md mục M4-C01. Đề xuất bỏ lần ghi trùng qua callback cho login và register trong frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart. Giữ lưu có await ở GoAuthenticationClient và callback refresh. Trước cleanup 9/9 test Flutter đạt, số lần gọi save lần lượt 2/2/1. Sau duyệt cần test 1/1/1, lỗi lưu, phục hồi, logout retry và E2E. Nếu sai, phục hồi callback như trước. Chưa thay source, chưa đóng M4-06.

### 14/12/2026 · M4-C01 đã thực hiện sau duyệt

Đã sửa GoApiClient và thêm session_token_storage_test.dart, đạt 1/1/1 lần lưu. 12/12 M4, Chrome Web, build Web và Go test/vet/build đạt. Đối chiếu trước và sau tại CLEANUP_REPORT.md. M4-07 còn cần hồi quy dữ liệu trước migration và client cũ.

**M4-ANA01 · Đã xử lý lỗi và cảnh báo package ngày 14/12/2026 · P2 · Hiện trạng trước sửa.** api_repository/pubspec.yaml không khai báo Flutter dù lib/src/go_api_client.dart import flutter/foundation.dart và dùng kIsWeb. Ngoài hai lỗi này còn bốn return_of_invalid_type trong register, login, getProfile và createComment khi trả dynamic. Tách riêng khỏi M4-C01. Rà phụ thuộc SDK và kiểu dữ liệu trước khi thay đổi, kiểm mapping và chạy lại analyze, test và build hai client. Không thay hợp đồng API.

### 14/12/2026 · M4-07 · Bằng chứng hồi quy NV05/NV09

1. **Adapter gốc, 1/1.** File packages/authentication_client/supabase_authentication_client/lib/src/supabase_authentication_client.dart của F:/DoAnTotNghiep - Copy/flutter_instagram_clone có SHA-256 B342875A01FBA8DBAA0216ED0185FE7904B190901FA754D19E70077FF049A403, trùng legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart. Ba entry main_* dùng InMemoryTokenStorage dòng 33. Adapter lưu user.id ở _onUserChanged, không phải cặp token Go. Chạy bản sao adapter và storage nguyên gốc với Flutter test, supabase_flutter 2.12.0 từ cache (manifest gốc yêu cầu ^2.12.4), Google và PowerSync giả, HTTP MockClient. Đã kiểm metadata đăng ký, email/password, ID trong bộ nhớ, refresh SDK, xóa local rồi signOut Supabase và Google. Không chạy APK, PowerSync hoặc Supabase thật. Bài thử tạm ở %TEMP%/m407-local-54f7d9f0fcf64ac0960a134678d39906/test/legacy_test.dart.
2. **Client Go trước cleanup, 2/2.** git show 6fa7f28:frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart lấy client trước M4-C01. Không phải bản Supabase. Bài thử %TEMP%/m407-cross-43618ca431ac4b57bda8bc855a350b91/cross_test.dart dùng hai bản GoApiClient, tự lưu JSON qua callback cũ, khôi phục bằng GoAuthenticationClient hiện tại, refresh rồi đọc lại JSON bằng client cũ. Qua Gateway, Identity và PostgreSQL riêng với user fixture ngày 13/12, cùng ID và email, refresh cũ bị từ chối, logout xong refresh mới cũng bị từ chối. Ca thứ hai logout một phiên vẫn cho phiên khác refresh và logout. audit.go đọc trước/sau, users.id ổn định, tổng refresh_tokens tăng 5 và số revoked tăng 5. Không ghi token vào tài liệu. Đã dừng fixture.
3. **Chrome local, 2/2 luồng.** Mở lần lượt session_probe.dart build ngày 13/12 (thay hai route Chat bằng widget trống) và main.dart hiện tại ở hai cổng khác Gateway. Cùng viewport 1360 × 850 và fixture. Cả hai login 200, reload giữ token và /users/me 200. Giả lập Miniredis lỗi, logout 500 vẫn giữ phiên. Thử lại trả 200, xóa token và reload về /auth. Đã dừng fixture. Hai cặp PNG giống từng byte, lưu một ảnh mỗi trạng thái trong docs.

| Ảnh | SHA-256 giống nhau ở cả hai bản |
|---|---|
| [Lỗi đăng xuất](evidence/M4-07/error.png) | 03C5FFA12A8485165844C46A86E7BB53AF9634FD110A80499CF85C6E50067A02 |
| [Đăng nhập sau khi tải lại](evidence/M4-07/auth.png) | 9C47538792D3B6D873976831F02DE090B9EF576EE268CB267BAC0DC2DE2D6960 |

**M4-07 · PARTIAL.** Git chỉ có commit 6fa7f28 đã dùng Go. Trong workspace, F:/DoAnTotNghiep - Copy và F:/DoAn/flutter_social_media chưa tìm được snapshot người dùng trước migration có nguồn gốc kiểm chứng hoặc ảnh chuẩn của luồng gốc. Không sử dụng tài khoản Supabase thật. Fixture ngày 13/12 có trước cleanup, sau migration. Chưa chứng minh APK cũ chạy với dữ liệu gốc hoặc chuyển phiên Supabase sang Go. M4-08 chờ đối chiếu với dữ liệu thử lịch sử và ảnh gốc hoặc quyết định nghiệm thu theo phạm vi local của riêng M4-07.

### 14/12/2026 · M4-07 duyệt local, M4-08 FAIL

Quyết định duyệt local thay cho trạng thái PARTIAL của M4-07 ở trên. Cần kiểm lại M4-04 và M4-05 sau sửa. Xem [review](reviews/M4_REVIEW.md) và [ca tái hiện](reviews/M4_REPRO.md). Các task dưới đây còn mở, không thay đổi API hoặc schema.

| ID | Ưu tiên và phạm vi | Điều kiện đạt |
|---|---|---|
| M4-F01 | High · M4-04/05 · GoApiClient, GoAuthenticationClient, Dashboard apiClient.ts | Refresh 500 hoặc timeout giữ phiên và cho thử lại. Refresh bị từ chối thực sự kết thúc phiên. Kiểm me, Dashboard stats và logout. |
| M4-F02 | High · M4-04/C01 · GoApiClient và GoAuthenticationClient | Login và register lỗi lưu không để lại token, ID hoặc Bearer mới trong khi UI báo thất bại. Không phá phiên khác. |
| M4-F03 | Medium · M4-04/C01 · callback lưu sau refresh | Ghi chậm không khôi phục dữ liệu sau logout hoặc ghi đè phiên mới. Kiểm lỗi lưu và duy trì 1/1/1. |
| M4-F04 | Medium · M4-04/05 · GoApiClient | Hai GET cùng phiên gặp 401 chỉ refresh một lần, đều retry thành công, không lặp vô hạn. Kiểm cả 401 đến muộn. |

Tái duyệt M4-08 sau bốn task, kiểm hồi quy M4-07 và kết quả độc lập từ người khác tác giả. Chưa chuyển M5.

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

### 14/12/2026 · M4-ANA01 · Đạt tiêu chí lỗi kiểu và dependency

- frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart dùng dart.library.io trước Platform.isAndroid để package Dart không phụ thuộc Flutter. Giữ API_BASE_URL, địa chỉ emulator Android và localhost. getProfile và createComment dùng _requestMap với requireObject, trả ApiException nếu dữ liệu không phải object. Các caller khác giữ fallback trước đây. Bổ sung kiểu cho subscription và danh sách thông báo rỗng. Không thay request, schema hoặc contract. login/register đã xử lý ở F02.
- test/src/api_repository_test.dart trong cùng package thay test mẫu gọi ApiRepository không tồn tại bằng 9 ca GoApiClient. Kiểm gateway mặc định, hồ sơ lồng/phẳng, ID người xem, bình luận, phản hồi sai kiểu và lỗi kiểm duyệt 50002. dart test -r expanded -p vm -p chrome đạt 18/18. HTTP của package được giả lập.
- dart analyze --format machine từ 5 error, 2 warning, 155 info xuống 0 error, 0 warning, 152 info, mã 0. flutter analyze --no-pub mặc định trả 1 do info, chưa đạt tiêu chí sạch toàn bộ lint. Không đổi quy tắc analyzer. 152 info đều ở go_api_client.dart, gồm 80 public_member_api_docs, 33 lines_longer_than_80_chars, 21 avoid_dynamic_calls và 18 mục khác. Theo dõi riêng việc rà lint đa module, không refactor ngoài M4.
- Mobile flutter test --no-pub --concurrency=1 với M4_GATEWAY_URL trỏ Gateway cổng 35851 đạt 35, bỏ qua 10 ca ngoài M4 không có cấu hình. GET me 401, refresh 200, me 200, logout 200, hai token refresh cũ bị từ chối. Đã dừng PostgreSQL và các service thử. Chưa gửi bình luận thật qua dịch vụ AI.
- Flutter Web build debug từ main.dart với API_BASE_URL local đạt. Mobile flutter build bundle --debug --no-pub --target lib/main_development.dart --asset-dir=build/m4_ana01_assets đạt, cảnh báo 173 chuỗi tiếng Tây Ban Nha chưa dịch. Không đóng gói APK, không chạy thiết bị. M4-08 vẫn chờ tái duyệt độc lập.

### 14/12/2026 · M4-F05 · High · M4-04, M4-05, M4-08 · NV09

Phản hồi refresh xen giữa lúc gửi và nhận logout có thể làm body logout chứa token cũ. Trước sửa, HTTP giả lập cho thấy Flutter vẫn refresh khi logout đang chờ. Dashboard thất bại ở cả hai thứ tự. Đây là bằng chứng về request client, không kết luận đã có phiên thực bị lộ. Điều kiện đạt là chờ refresh đã chạy, chặn refresh nền trong lúc logout, chỉ cho chính logout làm mới một lần khi nhận 401, gửi cặp token hiện hành và cho thử lại sau 500. Không đổi API hoặc schema. Rollback riêng phần đồng bộ của client bị ảnh hưởng nếu phát hiện hồi quy, sau đó chạy lại test đồng thời và E2E trước khi duyệt.

### 14/12/2026 · M4-F05 · Đạt local

GoApiClient.logout chờ refresh đang chạy và ngăn refresh nền cùng phiên. Dashboard apiClient.ts chờ refresh, lấy token mới nhất trước logout. Thêm test/session_recovery_test.dart, test/integration/m4_session_test.dart và test/session.test.mjs của Dashboard. Flutter 37 đạt, 10 skip. Gateway thật nhận logout 401, refresh 200, logout 200 rồi từ chối cả hai refresh token. Dashboard 8/8, tsc, ESLint, Vite build đạt. Mobile bundle và Flutter Web build đạt. Chrome Web qua lỗi 500 và thử lại. Chrome Dashboard giữ yêu cầu biểu đồ thay vì chặn xác minh ban đầu, kiểm cả hai thứ tự và token gửi khớp. Phát hiện M4-F01b trong App.tsx, Dashboard reload 401 rồi refresh 500 làm mất cả ba mục storage do ProtectedLayout. Đang xử lý.

### 14/12/2026 · M4-F01b · Đạt local · Dashboard xác minh phiên

App.tsx ProtectedLayout trước đây xóa storage với mọi lỗi getStats. Bản mới giữ phiên khi lỗi tạm thời, chặn hiển thị nội dung quản trị và thêm nút Thử lại. apiClient.ts giữ status của lỗi HTTP và xử lý refresh 403. Dashboard test/session.test.mjs đạt 10/10. TypeScript, ESLint và Vite build đạt. Chrome tái hiện trước sửa 401 rồi 500 mất cả ba mục. Sau sửa giữ đủ ba mục, thử lại thành công qua Gateway thật. Giả lập 403 về /login, storage rỗng. Hai thứ tự M4-F05 đạt lại. Đã dừng fixture. M4-08 vẫn chờ người duyệt khác tác giả, chưa mở M5.

### 14/12/2026 · M4-F06 · RESOLVED · High · P1 · M4-04/05/07/08 · NV09

**Dashboard có thể báo đăng xuất thành công sau khi chỉ ghi được một phần cặp token.** Xem [tái duyệt độc lập](reviews/M4_INDEPENDENT_REVIEW.md). Trên HTTP và storage giả lập, lỗi ghi admin_refresh_token sau khi đã ghi admin_token làm lần thử lại gửi cặp không khớp. Theo source Identity, thu hồi refresh cũ có thể cập nhật 0 hàng mà không báo lỗi. Chưa có bằng chứng về rò rỉ dữ liệu thật. Ca ba phiên ở checkpoint 6 kiểm đường lưu bình thường, không phủ lỗi ghi từng khóa.

- Sửa frontend/admin_dashboard/src/services/apiClient.ts trong tryRefreshAdminToken, apiRequest và authApi.logout. Đối chiếu components/Layout.tsx, App.tsx và pages/Login.tsx để tránh dùng phiên cũ sau chuyển tài khoản. Thêm ca hồi quy vào frontend/admin_dashboard/test/session.test.mjs.
- Phải dùng nhất quán cặp vừa cấp khi retry trong cùng phiên nếu storage ném lỗi. Không báo thành công dựa trên cặp cũ, không giữ token sau logout và không để phiên dự phòng lẫn giữa tài khoản. Giữ logout lặp an toàn, không đổi API, schema hay cách thu hồi phiên độc lập trên Go.
- Test lỗi ghi khóa thứ nhất, thứ hai và lỗi kéo dài, refresh rồi logout retry, chuyển tài khoản và reload. Kiểm Chrome với tài khoản thử, đối chiếu SQL, bảo đảm phiên khác không bị ảnh hưởng. Chạy lại Node, TypeScript, ESLint, build, M4-F01b và M4-F05 trước khi tái duyệt M4-08.
- Rollback riêng thay đổi Dashboard nếu mất khả năng đăng nhập, thử lại hoặc đăng xuất phiên đúng. Mở lại finding và không chuyển M5 nếu chưa đủ bằng chứng.
- Kết quả M4-04/05/07 ngày 14/12/2026. Dashboard ghi một lần vào admin_session thay hai lần ghi token. Đọc được phiên cũ, kiểm tra phiên gốc trước khi dùng cặp dự phòng. Node 15/15, TypeScript, ESLint trên 5 file và Vite build đạt. Chrome đạt cả hai thứ tự M4-F05, 401/500 và 403 M4-F01b, hai ca M4-F06. PostgreSQL 4/4 đã thu hồi. Xem checkpoint trong MIGRATION_PROGRESS.md và [tái duyệt M4-08](reviews/M4_INDEPENDENT_REVIEW.md).
