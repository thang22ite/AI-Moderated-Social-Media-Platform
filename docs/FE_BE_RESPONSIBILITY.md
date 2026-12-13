# Ranh giới trách nhiệm Frontend và Backend

Ngày đối chiếu 29/11/2026. Phạm vi gồm các symbol tham gia 70 nghiệp vụ và phát hiện của M1–M26. Nhãn gắn với trách nhiệm cụ thể của symbol. KEEP_BE bao gồm công việc phía server giao cho PostgreSQL hoặc Python theo mô tả. Với M22, phía giao diện là React. Route HTTP viết dưới tiền tố /api/v1, trừ health và WebSocket. API được ghi “đề xuất” chưa được coi là đã triển khai.

Các mục dùng chung có một bản phân tích và được liên kết từ từng module liên quan. Điều kiện trước khi bỏ logic luôn bao gồm tìm lại caller, kiểm cả Mobile/Web và đối chiếu dữ liệu đã lưu. Với nhãn KEEP, không có đề xuất xóa. REMOVE_DEAD_CODE chỉ áp dụng khi có bằng chứng đủ để loại cả consumer ngoài entry chính. Đợt này chưa xác nhận trường hợp nào đạt mức đó.

<a id="m1"></a>

## M1 · Hạ tầng, cấu hình và kiểm thử tích hợp

**KEEP_BE** — Compose, Makefile và test_e2e.py thuộc tầng triển khai/kiểm thử. Flutter chỉ cần base URL. Khởi tạo sai schema/volume làm kết quả test thiếu tin cậy.

<a id="nv57"></a>

### NV57 · Khởi động Gateway và Chat, định tuyến share/read/reaction — COMPLETE_BE

- **Hiện tại.** Có hai cặp route POST dùng wildcard chồng lấn ở Gateway và Chat. Nếu Gin từ chối khi dựng cây route, các handler phía sau chưa thể phục vụ. Chưa có log khởi động tái xác nhận.
- **Trách nhiệm đích và lý do.** Gateway và Chat đảm bảo route đăng ký được, forward đúng đích. Flutter dùng contract công khai.
- **API.** Dùng GET /health và các route share/read/reactions hiện có.
- **Phụ thuộc.** Gin, Gateway, Chat, Compose, test_e2e.py. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Khởi động trên cấu hình thử tách biệt, lưu log trước/sau khi listen. Kiểm health rồi đối chiếu route đích của share, read và reaction.
- **Vị trí.** [gateway/cmd/server/main.go:149](../backend/services/gateway/cmd/server/main.go#L149) `main` · [gateway/cmd/server/main.go:159](../backend/services/gateway/cmd/server/main.go#L159) `main` · [chat/cmd/server/main.go:74](../backend/services/chat/cmd/server/main.go#L74) `main` · [chat/cmd/server/main.go:75](../backend/services/chat/cmd/server/main.go#L75) `main` · [test_e2e.py:55](../test_e2e.py#L55) `main`

<a id="nv58"></a>

### NV58 · Khởi tạo schema, migration và trigger — KEEP_BE

- **Hiện tại.** Có init SQL, bốn migration Goose và trigger cập nhật thời gian. Compose khởi tạo volume mới theo init SQL. Thiếu bằng chứng nạp dữ liệu nghiệp vụ từ Supabase và đối soát volume đang dùng.
- **Trách nhiệm đích và lý do.** SQL/migrations và trigger thuộc vận hành DB. Flutter không tham gia khởi tạo schema.
- **API.** Không cần API. Kiểm hai cách dựng schema độc lập.
- **Phụ thuộc.** PostgreSQL, Goose, volume, các service Go. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. So catalog từ hai DB thử rỗng độc lập, gồm bảng, FK, unique và trigger. Lấy đối soát số hàng/quan hệ từ đợt migration thực tế.
- **Vị trí.** [docker-compose.yml:31](../docker-compose.yml#L31) · [Makefile:7](../backend/Makefile#L7) · [database_schema_complete.sql:457](../database_schema_complete.sql#L457) `public.update_updated_at_column` · [00001_identity_schema.sql:71](../backend/migrations/00001_identity_schema.sql#L71) `update_users_updated_at`

<a id="m2"></a>

## M2 · Gateway, định tuyến và giới hạn tần suất

**KEEP_BE** — Gateway chịu reverse proxy, giới hạn tần suất, nhận upload và định tuyến WS. Sai định tuyến có thể chặn nhiều dịch vụ cùng lúc.

- [NV57 · Khởi động Gateway và Chat, định tuyến share/read/reaction](#nv57) — COMPLETE_BE, xem M1.

<a id="nv59"></a>

### NV59 · Quyền theo vai trò, owner và membership — KEEP_BE

- **Hiện tại.** RLS theo auth.uid trong DDL cũ, một số policy snapshot cho quyền rộng hơn. Go dùng JWT, middleware và SQL theo caller. Chưa biết tổ hợp policy chạy thực tế.
- **Trách nhiệm đích và lý do.** Middleware và repository quyết định quyền đối với tài nguyên. FE chỉ ẩn action.
- **API.** Tái sử dụng middleware JWT/role và SQL theo owner/membership tại từng API.
- **Phụ thuộc.** PostgreSQL, core middleware, Identity, Post, Chat, Admin. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Lấy danh sách policy hiệu lực đã bỏ thông tin nhạy cảm. So ma trận khách/chủ/thành viên/người ngoài/admin với handler và kết quả fixture được phép.
- **Vị trí.** [database_schema_master.sql:15](../legacy_docs/database_schema_master.sql#L15) `public.is_conversation_participant` · [database.spl:264](../legacy_docs/database.spl#L264) · [auth.go:22](../backend/core/middleware/auth.go#L22) `AuthMiddleware` · [auth.go:79](../backend/core/middleware/auth.go#L79) `RequireAdmin` · [chat_repo.go:451](../backend/services/chat/internal/repository/chat_repo.go#L451) `ChatRepository.IsParticipant`

<a id="m3"></a>

## M3 · Thư viện Go dùng chung

**KEEP_BE** — core/config, middleware và moderation cung cấp cơ chế chung cho service Go. Thay helper chung ảnh hưởng mọi service nhập core.

- [NV59 · Quyền theo vai trò, owner và membership](#nv59) — KEEP_BE, xem M2.

<a id="nv60"></a>

### NV60 · Khởi tạo pool PostgreSQL riêng trong Identity — NEED_REVIEW

- **Hiện tại.** Entry Identity dùng core.OpenPostgresPool. Chưa tìm thấy lời gọi NewDBPool trong module đang biên dịch.
- **Trách nhiệm đích và lý do.** NewDBPool chưa có caller trong app. Xác minh consumers ngoài workspace trước khi đề xuất xóa.
- **API.** Không cần API. Entry dùng core.OpenPostgresPool.
- **Phụ thuộc.** Identity, core/config, pgx, go.work. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ mã cho tới khi xác định được consumer, phạm vi sản phẩm và dữ liệu cần bảo toàn. Tra toàn bộ reference NewDBPool, import package database, các entry, CI và công cụ triển khai ngoài workspace.
- **Vị trí.** [db.go:12](../backend/services/identity/internal/database/db.go#L12) `NewDBPool` · [config.go:54](../backend/core/config/config.go#L54) `OpenPostgresPool` · [identity/cmd/server/main.go:33](../backend/services/identity/cmd/server/main.go#L33) `main`

<a id="m4"></a>

## M4 · Phiên, tài khoản và xác thực

**KEEP_BOTH** — Flutter quản form và token storage, Identity xác thực credential, cấp và thu hồi phiên. Có thể làm mất phiên hiện hữu hoặc liên kết sai danh tính.

<a id="nv05"></a>

### NV05 · Đăng ký và đăng nhập bằng email/mật khẩu — KEEP_BE

- **Hiện tại.** Adapter cũ hỗ trợ email/password. Identity hiện tạo user+profile, kiểm mật khẩu, cấp phiên; Flutter có caller cho cả hai thao tác.
- **Trách nhiệm đích và lý do.** Identity tạo danh tính, kiểm mật khẩu và cấp phiên. Flutter chỉ thu form và lưu phiên.
- **API.** POST /auth/register và /auth/login.
- **Phụ thuộc.** Identity, bcrypt, PostgreSQL, GoAuthenticationClient. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Đăng ký email mới, thoát và đăng nhập lại; kiểm cùng user ID, từ chối mật khẩu sai và email đã dùng.
- **Vị trí.** [supabase_authentication_client.dart:42](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L42) `SupabaseAuthenticationClient.logInWithPassword` · [auth_service.go:57](../backend/services/identity/internal/service/auth_service.go#L57) `AuthService.Register` · [identity_repo.go:46](../backend/services/identity/internal/repository/identity_repo.go#L46) `IdentityRepository.CreateUserWithProfile` · [supabase_authentication_client.dart:121](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L121) `SupabaseAuthenticationClient.signUpWithPassword` · [auth_service.go:103](../backend/services/identity/internal/service/auth_service.go#L103) `AuthService.Login`

<a id="nv06"></a>

### NV06 · Đăng nhập/đăng ký bằng số điện thoại — NEED_REVIEW

- **Hiện tại.** SDK cũ nhận phone; adapter mới gửi email hoặc chuỗi rỗng, handler bắt email.
- **Trách nhiệm đích và lý do.** Nếu giữ phone, FE nhập số/mã, Identity xác minh danh tính và liên kết account.
- **API.** Đề xuất challenge/verify số điện thoại sau quyết định phạm vi.
- **Phụ thuộc.** Identity, provider xác minh, models Dart. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ mã cho tới khi xác định được consumer, phạm vi sản phẩm và dữ liệu cần bảo toàn. Truy từ form tới handler bằng phone không có email; so kết quả và ID với provider cũ.
- **Vị trí.** [supabase_authentication_client.dart:42](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L42) `SupabaseAuthenticationClient.logInWithPassword` · [go_authentication_client.dart:75](../frontend/mobile_app/packages/authentication_client/go_authentication_client/lib/src/go_authentication_client.dart#L75) `GoAuthenticationClient.logInWithPassword` · [auth_handler.go:27](../backend/services/identity/internal/handler/auth_handler.go#L27) `RegisterRequest`

<a id="nv07"></a>

### NV07 · Google và GitHub OAuth — NEED_REVIEW

- **Hiện tại.** Cũ đổi Google ID token và mở GitHub OAuth có callback. Router hiện chỉ có bốn thao tác mật khẩu/phiên.
- **Trách nhiệm đích và lý do.** Nếu giữ OAuth, Flutter khởi chạy provider, Identity xác minh kết quả và cấp phiên nội bộ.
- **API.** Đề xuất API trao đổi credential/callback cho Google và GitHub.
- **Phụ thuộc.** Identity, provider Google/GitHub, redirect Flutter. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ mã cho tới khi xác định được consumer, phạm vi sản phẩm và dữ liệu cần bảo toàn. Đối chiếu từng provider ở callback thành công, hủy và thiếu token; kiểm có ánh xạ vào account hiện hữu.
- **Vị trí.** [supabase_authentication_client.dart:70](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L70) `SupabaseAuthenticationClient.logInWithGoogle` · [supabase_authentication_client.dart:105](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L105) `SupabaseAuthenticationClient.logInWithGithub` · [identity/cmd/server/main.go:54](../backend/services/identity/cmd/server/main.go#L54) `main`

<a id="nv08"></a>

### NV08 · Reset bằng email và recovery OTP — COMPLETE_BE

- **Hiện tại.** Cũ gửi thư, xác minh OTP rồi đổi password. Không có route tương ứng trong Identity.
- **Trách nhiệm đích và lý do.** Identity phụ trách vòng đời recovery, hết hạn và đổi mật khẩu. FE nhập mã và phản hồi lỗi.
- **API.** Đề xuất request-reset và confirm-reset trong /auth.
- **Phụ thuộc.** Identity, provider email, màn hình recovery. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Truy đủ ba bước; kiểm OTP hợp lệ/hết hạn và mật khẩu cũ sau khi đổi.
- **Vị trí.** [supabase_authentication_client.dart:152](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L152) `SupabaseAuthenticationClient.sendPasswordResetEmail` · [supabase_authentication_client.dart:170](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L170) `SupabaseAuthenticationClient.resetPassword` · [identity/cmd/server/main.go:54](../backend/services/identity/cmd/server/main.go#L54) `main`

<a id="nv09"></a>

### NV09 · Làm mới và kết thúc phiên — COMPLETE_BE

- **Hiện tại.** Cũ refresh session, logout đồng thời dọn DB offline và phiên provider. Go có rotation trong transaction; logout trả thành công cả khi revoke SQL/Redis lỗi.
- **Trách nhiệm đích và lý do.** Identity và Redis/SQL quyết định rotation và thu hồi. Flutter giữ trách nhiệm dọn phiên local.
- **API.** Tái sử dụng POST /auth/refresh và /auth/logout, bổ sung ngữ nghĩa lỗi thu hồi.
- **Phụ thuộc.** PostgreSQL, Redis, token storage, OAuth. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Theo dấu refresh cũ sau rotation và sau logout; đối chiếu trạng thái client, SQL và thời hạn blacklist khi kho lỗi.
- **Vị trí.** [powersync_repository.dart:41](../legacy_docs/legacy_packages/powersync_repository/lib/src/powersync_repository.dart#L41) `SupabaseConnector.fetchCredentials` · [supabase_authentication_client.dart:191](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L191) `SupabaseAuthenticationClient.logOut` · [identity_repo.go:197](../backend/services/identity/internal/repository/identity_repo.go#L197) `IdentityRepository.RotateRefreshToken` · [auth_handler.go:133](../backend/services/identity/internal/handler/auth_handler.go#L133) `AuthHandler.Logout`

<a id="m5"></a>

## M5 · Hồ sơ, tìm người và quan hệ theo dõi

**KEEP_BOTH** — Flutter hiển thị hồ sơ và theo dõi, Identity quyết định quyền và quan hệ. Mở rộng quyền hoặc làm đổi tập hồ sơ hiển thị.

<a id="nv10"></a>

### NV10 · Chỉ chủ sửa hồ sơ — KEEP_BE

- **Hiện tại.** Policy cũ gắn update với owner; route /me hiện lấy ID từ claims và ghi đúng profile.
- **Trách nhiệm đích và lý do.** Identity dùng caller để quyết định profile được sửa. Flutter giữ form và preview avatar.
- **API.** PUT /users/me.
- **Phụ thuộc.** Identity, profiles, upload avatar. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Sửa hồ sơ A và đọc lại cả A/B. Đối chiếu ID đích từ claims với hàng thay đổi.
- **Vị trí.** [database.spl:272](../legacy_docs/database.spl#L272) · [auth_service.go:224](../backend/services/identity/internal/service/auth_service.go#L224) `AuthService.UpdateProfile` · [identity_repo.go:158](../backend/services/identity/internal/repository/identity_repo.go#L158) `IdentityRepository.UpdateProfile`

<a id="nv11"></a>

### NV11 · Hợp đồng username — KEEP_BOTH

- **Hiện tại.** Schema cũ giới hạn 3–16; hai form vẫn áp regex 3–16. Go và DDL mới cho 3–30. Cùng một username có thể được API nhận nhưng form từ chối.
- **Trách nhiệm đích và lý do.** Flutter kiểm nhanh trước submit, Go kiểm ràng buộc khi ghi. Thống nhất min/max và ký tự áp dụng khi đăng ký và sửa.
- **API.** POST /auth/register và PUT /users/me.
- **Phụ thuộc.** Mobile Formz, Web validator, Identity, profiles. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Đối chiếu tên dài 2, 3, 16, 17, 30, 31 ký tự tại form, register, update và DB.
- **Vị trí.** [schema_extracted.txt:6](../legacy_docs/schema_extracted.txt#L6) · [username.dart:17](../frontend/mobile_app/packages/form_fields/lib/src/username.dart#L17) `Username` · [signup_page.dart:175](../frontend/web_app/lib/src/auth/view/signup_page.dart#L175) `_SignUpPageState.build` · [auth_handler.go:27](../backend/services/identity/internal/handler/auth_handler.go#L27) `RegisterRequest` · [database_schema_complete.sql:75](../database_schema_complete.sql#L75) `public.profiles`

<a id="nv12"></a>

### NV12 · Đọc hồ sơ và phạm vi hiển thị — KEEP_BE

- **Hiện tại.** Snapshot ghi SELECT public true. Hiện ẩn profile bị khóa với người khác và bỏ email/push token khỏi profile công khai.
- **Trách nhiệm đích và lý do.** Identity lọc dữ liệu trả theo người xem. FE render đúng trường API cho phép.
- **API.** GET /users/:id. Xác nhận chính sách với bản triển khai cũ.
- **Phụ thuộc.** Identity, profiles, middleware tùy chọn. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. So contract khi xem chính mình, người khác, khách và profile khóa; cần policy hiệu lực để kết luận quyền production cũ.
- **Vị trí.** [database.spl:270](../legacy_docs/database.spl#L270) · [auth_service.go:181](../backend/services/identity/internal/service/auth_service.go#L181) `AuthService.GetProfile`

<a id="nv13"></a>

### NV13 · Chủ tự xóa hồ sơ — NEED_REVIEW

- **Hiện tại.** Snapshot ghi DELETE profile theo owner. Identity không đăng ký đường xóa profile của chính mình. Chưa biết UI gốc có xóa cả auth.users hay không.
- **Trách nhiệm đích và lý do.** Chốt xóa profile hay toàn bộ account. Nếu cần thì Identity điều phối cascade, thu hồi phiên và trả kết quả.
- **API.** Đề xuất DELETE /users/me sau khi chốt retention.
- **Phụ thuộc.** Identity, khóa ngoại, phiên. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ mã cho tới khi xác định được consumer, phạm vi sản phẩm và dữ liệu cần bảo toàn. Đọc luồng xóa gốc và quy tắc cascade. Kiểm danh mục API hiện tại cùng hành vi đối với phiên và nội dung.
- **Vị trí.** [database.spl:273](../legacy_docs/database.spl#L273) · [identity/cmd/server/main.go:62](../backend/services/identity/cmd/server/main.go#L62) `main`

<a id="nv14"></a>

### NV14 · Theo dõi, hủy, gỡ follower — KEEP_BE

- **Hiện tại.** Theo snapshot, hai đầu có thể hủy quan hệ. Go tạo/xóa cạnh đúng chiều, có route riêng để người được theo dõi gỡ follower.
- **Trách nhiệm đích và lý do.** Identity ghi cạnh quan hệ và phát sinh thông báo. FE có thể cập nhật lạc quan rồi hòa lại kết quả.
- **API.** POST /users/:id/follow và DELETE /users/followers/:follower_id.
- **Phụ thuộc.** subscriptions, profiles, notifications. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Tạo cạnh A→B, lần lượt hủy từ A và gỡ từ B; đối chiếu hai danh sách và count.
- **Vị trí.** [database.spl:342](../legacy_docs/database.spl#L342) · [auth_service.go:245](../backend/services/identity/internal/service/auth_service.go#L245) `AuthService.FollowToggle` · [identity_repo.go:458](../backend/services/identity/internal/repository/identity_repo.go#L458) `IdentityRepository.RemoveFollower`

<a id="nv15"></a>

### NV15 · Tìm người, danh sách và đề xuất — KEEP_BE

- **Hiện tại.** Go lọc khóa, tìm ILIKE, nhận exclude IDs; đề xuất loại mình/người đã theo dõi. Bản cũ còn bảng nhưng thiếu truy vấn tương ứng.
- **Trách nhiệm đích và lý do.** Lọc, xếp và phân trang theo dữ liệu dùng chung thuộc Identity. Flutter giữ từ khóa và debounce.
- **API.** GET /users/search, /users/suggested, /users/:id/followers và /users/:id/following.
- **Phụ thuộc.** profiles, subscriptions, SearchRepository. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Lấy query gốc hoặc fixture xếp hạng, so tập ID/ordering với cùng viewer.
- **Vị trí.** [identity_repo.go:341](../backend/services/identity/internal/repository/identity_repo.go#L341) `IdentityRepository.SearchUsers` · [identity_repo.go:392](../backend/services/identity/internal/repository/identity_repo.go#L392) `IdentityRepository.GetFollowers` · [identity_repo.go:466](../backend/services/identity/internal/repository/identity_repo.go#L466) `IdentityRepository.GetSuggestedUsers`

<a id="m6"></a>

## M6 · Tệp tải lên, phân phối và dọn media

**KEEP_BOTH** — Flutter chọn và tải tệp. Gateway kiểm file, Post/Admin quản tham chiếu và dọn tệp. URL cũ và tệp còn được nhiều đối tượng tham chiếu.

<a id="nv16"></a>

### NV16 · Upload và vòng đời ảnh/video — COMPLETE_BE

- **Hiện tại.** Cũ mô tả CRUD metadata ảnh/video với quyền chủ. Hiện gateway lưu file, Post giữ URL, dọn khi xóa bài/story. Thiếu đường quản lý record media độc lập.
- **Trách nhiệm đích và lý do.** Gateway quản tệp đã upload, Post/Admin chịu vòng đời tham chiếu. FE chỉ đọc/chọn bytes và hiển thị tiến độ.
- **API.** POST /storage/upload. Chốt nhu cầu API CRUD metadata trước khi bổ sung.
- **Phụ thuộc.** uploads, posts.media, images, videos. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Lần từ upload đến đối tượng tham chiếu, thử xóa nội dung và kiểm file/thumbnail còn tồn tại.
- **Vị trí.** [database.spl:284](../legacy_docs/database.spl#L284) · [gateway/cmd/server/main.go:69](../backend/services/gateway/cmd/server/main.go#L69) `main` · [media_cleanup.go:11](../backend/core/moderation/media_cleanup.go#L11) `RemoveUploadedMediaFiles` · [go_api_client.dart:196](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L196) `GoApiClient.uploadMediaBytes`

<a id="m7"></a>

## M7 · Bài viết, feed, reels và khám phá

**KEEP_BE** — Post quyết định quyền đọc/ghi, feed và dữ liệu media chuẩn. Sai kiểu media hoặc phân trang làm mất bài khỏi feed.

<a id="nv17"></a>

### NV17 · Tạo post nhiều media — COMPLETE_BE

- **Hiện tại.** Có đăng bài và chấm danh sách URL. Bản worker cũ lưu kết quả từng mục; client hiện nhận một media_type chung cho cả bài.
- **Trách nhiệm đích và lý do.** Post lưu danh sách từng mục, loại và kết quả AI. Flutter chọn thứ tự và gửi danh sách.
- **API.** POST /posts, GET /posts/:id. Bổ sung type trên từng media item.
- **Phụ thuộc.** Post, AI, Flutter, upload. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Tạo album ảnh + video cùng thumbnail, đối chiếu JSON lưu, từng phần tử render và số kết quả AI.
- **Vị trí.** [database.spl:14](../legacy_docs/database.spl#L14) · [media_moderator.py:110](../legacy_docs/legacy_ai/media_moderator.py#L110) `_process_record` · [feed_page_controller.dart:56](../frontend/mobile_app/lib/feed/widgets/feed_page_controller.dart#L56) `FeedPageController.processPostMedia` · [post_service.go:35](../backend/services/post/internal/service/post_service.go#L35) `PostService.CreatePost`

<a id="nv18"></a>

### NV18 · Chỉ chủ sửa/xóa bài — KEEP_BE

- **Hiện tại.** Cũ kiểm owner. Go kiểm tác giả khi sửa và DELETE theo post_id/user_id; AI có thể chặn caption mới.
- **Trách nhiệm đích và lý do.** Go kiểm tác giả, chấm lại caption, xóa dữ liệu và dọn tệp.
- **API.** PUT và DELETE /posts/:id.
- **Phụ thuộc.** JWT, posts, AI, uploads. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. So hành động của tác giả và người khác; kiểm trạng thái bài, media sau xóa.
- **Vị trí.** [database.spl:281](../legacy_docs/database.spl#L281) · [post_service.go:242](../backend/services/post/internal/service/post_service.go#L242) `PostService.UpdatePost` · [post_repo.go:596](../backend/services/post/internal/repository/post_repo.go#L596) `PostRepository.DeletePost`

<a id="nv19"></a>

### NV19 · Feed, reels, tìm bài và khám phá — KEEP_BE

- **Hiện tại.** Có lọc khóa, follow, loại video, ILIKE caption và xếp đề xuất theo like. Thiếu truy vấn xếp hạng gốc.
- **Trách nhiệm đích và lý do.** Truy vấn feed, reels, tìm bài và ranking thuộc Post. FE sở hữu tab và từ khóa.
- **API.** GET /posts/feed, /posts/search, /posts/recommended.
- **Phụ thuộc.** posts, profiles, subscriptions, likes. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. So ID và thứ tự khi có/không follow, trang cuối, media hỗn hợp trên cùng fixture.
- **Vị trí.** [database.spl:279](../legacy_docs/database.spl#L279) · [post_repo.go:146](../backend/services/post/internal/repository/post_repo.go#L146) `PostRepository.ListFeedPosts` · [post_repo.go:495](../backend/services/post/internal/repository/post_repo.go#L495) `PostRepository.ListRecommendedPosts` · [post_repo.go:725](../backend/services/post/internal/repository/post_repo.go#L725) `PostRepository.SearchPosts`

<a id="nv68"></a>

### NV68 · Suy kiểu ảnh/video cho từng mục album — REPLACE_WITH_API

- **Hiện tại.** Cả FE và BE suy media type theo đuôi tệp. Server còn trả một kiểu cho cả post có video, adapter có thể áp kiểu đó cho mọi URL.
- **Trách nhiệm đích và lý do.** Flutter đọc type từng item từ server. Chỉ giữ suy đuôi cho dữ liệu legacy chưa có type đến khi backfill xong.
- **API.** Mở rộng DTO media_items trên GET post/feed/recommended, giữ tương thích DTO cũ.
- **Phụ thuộc.** Post, AI, adapter Flutter, renderer Mobile/Web. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Dùng album ảnh + video đổi thứ tự, có URL thiếu đuôi, so type từng item từ API tới widget hiển thị.
- **Vị trí.** [go_database_client.dart:1280](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1280) `GoDatabaseClient._resolveMediaType` · [go_database_client.dart:1332](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1332) `GoDatabaseClient._extractPostMediaList` · [moderation.go:228](../backend/core/moderation/moderation.go#L228) `DetectMediaType` · [post_service.go:329](../backend/services/post/internal/service/post_service.go#L329) `withPostMediaType`

<a id="m8"></a>

## M8 · Bình luận và trả lời

**KEEP_BE** — Post kiểm parent, quyền, trạng thái kiểm duyệt và ghi comment. Mất liên kết cha hoặc hiển thị reply hai lần.

<a id="nv23"></a>

### NV23 · Tạo bình luận và reply cùng bài — COMPLETE_BE

- **Hiện tại.** DB có parent; Go xác nhận parent cùng post, ghi moderation. Adapter list không ánh xạ parent vào model được tạo ở nhánh này; danh sách gốc cũng có thể chứa reply.
- **Trách nhiệm đích và lý do.** Post phân trang và trả quan hệ cha/con. Flutter ánh xạ parent ID, hiển thị thread.
- **API.** GET/POST /posts/:id/comments, GET /posts/comments/:comment_id/replies. Chốt list gốc có bao gồm reply.
- **Phụ thuộc.** comments, Post, Flutter. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Tạo hai cấp reply và một bình luận độc lập; so parent, danh sách gốc và danh sách reply.
- **Vị trí.** [database.spl:67](../legacy_docs/database.spl#L67) · [post_repo.go:262](../backend/services/post/internal/repository/post_repo.go#L262) `PostRepository.CreateComment` · [go_database_client.dart:635](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L635) `GoDatabaseClient.commentsOf`

<a id="nv24"></a>

### NV24 · Quyền sửa/xóa bình luận — COMPLETE_BE

- **Hiện tại.** DDL cũ cho chủ sửa/xóa. Go cho cả chủ bài xóa bình luận và không có PUT sửa nội dung của tác giả.
- **Trách nhiệm đích và lý do.** Post kiểm chủ bình luận/chủ bài theo chính sách đã duyệt. FE hiện action phù hợp.
- **API.** Tái sử dụng DELETE /posts/comments/:comment_id. Đề xuất PUT cùng đường cho sửa nội dung.
- **Phụ thuộc.** JWT, comments, posts, cascade. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Lập ma trận chủ comment/chủ bài/người khác cho sửa và xóa; kiểm cả reply.
- **Vị trí.** [database_schema_master.sql:262](../legacy_docs/database_schema_master.sql#L262) `Allow insert for authenticated users` · [database_schema_master.sql:269](../legacy_docs/database_schema_master.sql#L269) `Allow delete for owners` · [post_repo.go:632](../backend/services/post/internal/repository/post_repo.go#L632) `PostRepository.DeleteComment` · [post/cmd/server/main.go:75](../backend/services/post/cmd/server/main.go#L75) `main`

<a id="m9"></a>

## M9 · Lượt thích và bài đã lưu

**KEEP_BE** — Post sở hữu các cạnh like/save và số lượng. Flutter giữ trạng thái hiển thị. Retry toggle có thể đảo kết quả hoặc ghi nhầm mục tiêu.

<a id="nv20"></a>

### NV20 · Thích bài của người dùng — KEEP_BOTH

- **Hiện tại.** Cũ có likes theo post/owner; transaction Go thêm/xóa và đếm lại. Flutter dự đoán số để hiển thị rồi hòa với response.
- **Trách nhiệm đích và lý do.** Go ghi like và tổng chính thức. Flutter được phép dự đoán số để phản hồi ngay và rollback khi lỗi.
- **API.** POST /posts/:id/like. Ưu tiên is_liked/likes_count từ response.
- **Phụ thuộc.** likes, posts, notifications. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Like rồi bỏ like; kiểm unique, count và rollback màn hình khi server trả lỗi.
- **Vị trí.** [database.spl:327](../legacy_docs/database.spl#L327) · [post_repo.go:198](../backend/services/post/internal/repository/post_repo.go#L198) `PostRepository.ToggleLike` · [go_database_client.dart:427](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L427) `GoDatabaseClient.like`

<a id="nv21"></a>

### NV21 · Thích bình luận — REPLACE_WITH_API

- **Hiện tại.** Schema cũ có comment_id. Mobile gửi post=false nhưng adapter vẫn toggle post cùng ID. Chỉ thấy SQL ghi post_id.
- **Trách nhiệm đích và lý do.** Flutter đang chuyển ID bình luận vào logic thích bài. Post cần hỗ trợ like theo comment_id trước khi nối lại adapter.
- **API.** Đề xuất PUT/DELETE /comments/:id/like cùng trạng thái và count trong DTO.
- **Phụ thuộc.** CommentBloc, PostsRepository, likes. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Theo một thao tác từ comment tới HTTP và khóa ngoại hàng likes; kiểm không đổi likes của bài.
- **Vị trí.** [database.spl:84](../legacy_docs/database.spl#L84) · [comment_bloc.dart:49](../frontend/mobile_app/lib/comments/comment/bloc/comment_bloc.dart#L49) `CommentBloc._onCommentLikeRequested` · [go_database_client.dart:427](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L427) `GoDatabaseClient.like` · [post_repo.go:198](../backend/services/post/internal/repository/post_repo.go#L198) `PostRepository.ToggleLike`

<a id="nv22"></a>

### NV22 · Bookmark và danh sách cá nhân — NEED_REVIEW

- **Hiện tại.** Có API, repository và kịch bản test, chưa thấy nút dùng trong hai app hoặc baseline cũ.
- **Trách nhiệm đích và lý do.** Post đã có quyền và lưu bookmark. Chốt UI nào dùng repository trước khi dọn wrapper.
- **API.** POST /posts/:id/save và GET /posts/saved.
- **Phụ thuộc.** saved_posts, Post, Flutter. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ mã cho tới khi xác định được consumer, phạm vi sản phẩm và dữ liệu cần bảo toàn. Tra source/tag UI cũ và call site hiện tại; kiểm list theo đúng caller.
- **Vị trí.** [post_repo.go:769](../backend/services/post/internal/repository/post_repo.go#L769) `PostRepository.ToggleSavePost` · [posts_repository.dart:65](../frontend/mobile_app/packages/posts_repository/lib/src/posts_repository.dart#L65) `PostsRepository.toggleSavePost` · [test_e2e.py:142](../test_e2e.py#L142) `main`

<a id="m10"></a>

## M10 · Stories, người xem và tương tác

**KEEP_BE** — Post sở hữu hạn story, archive và lượt xem. Flutter phát media và render viewer. Xóa story hết hạn có thể làm mất archive.

<a id="nv25"></a>

### NV25 · Tạo, sửa, xóa story và hết hạn — COMPLETE_BE

- **Hiện tại.** Có tạo, 24h và xóa theo chủ. Cũ có policy owner update; router hiện không có sửa story cho chủ.
- **Trách nhiệm đích và lý do.** Post làm chủ expires_at và quyền sửa/xóa. FE xử lý editor và đếm thời gian hiển thị.
- **API.** POST /stories, DELETE /stories/:id. Đề xuất PUT /stories/:id nếu giữ sửa.
- **Phụ thuộc.** stories, AI, uploads. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. So tạo/xóa hai tác giả, kiểm giới hạn hết hạn và tìm thao tác sửa gốc.
- **Vị trí.** [database_schema_master.sql:286](../legacy_docs/database_schema_master.sql#L286) `Allow insert for authenticated users` · [post_repo.go:395](../backend/services/post/internal/repository/post_repo.go#L395) `PostRepository.CreateStory` · [post_repo.go:647](../backend/services/post/internal/repository/post_repo.go#L647) `PostRepository.DeleteStory` · [post/cmd/server/main.go:84](../backend/services/post/cmd/server/main.go#L84) `main`

<a id="nv26"></a>

### NV26 · Đọc feed story và archive — KEEP_BOTH

- **Hiện tại.** DDL cũ cho anon đọc; route hiện yêu cầu JWT. Archive server chỉ lấy của caller, adapter bỏ tham số userId của màn hình.
- **Trách nhiệm đích và lý do.** Server lọc archive theo caller. Flutter chỉ dựng tab archive đúng người đang xem và gọi API khi hợp lệ.
- **API.** GET /stories/feed và /stories/archived.
- **Phụ thuộc.** stories, JWT, profile Web. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. So khách, A, B; mở profile B khi đăng nhập A, đối chiếu chủ story archive.
- **Vị trí.** [database_schema_master.sql:277](../legacy_docs/database_schema_master.sql#L277) `Allow select for everyone` · [post/cmd/server/main.go:82](../backend/services/post/cmd/server/main.go#L82) `main` · [post_repo.go:461](../backend/services/post/internal/repository/post_repo.go#L461) `PostRepository.ListArchivedStories` · [go_database_client.dart:815](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L815) `GoDatabaseClient.getArchivedStories` · [profile_page.dart:273](../frontend/web_app/lib/src/profile/view/profile_page.dart#L273) `_ProfilePageState.build`

<a id="nv27"></a>

### NV27 · Ghi view và đọc danh sách viewer — COMPLETE_BE

- **Hiện tại.** Cũ cho viewer update view, tác giả đọc các viewer. Go insert một lần, trả seen/count nhưng thiếu danh sách người xem; thành công có thể ghi 0 hàng.
- **Trách nhiệm đích và lý do.** Go phân quyền danh sách viewer, quyết định có ghi view và số lượt. Flutter đánh dấu đã xem theo phản hồi.
- **API.** POST /stories/:id/view. Đề xuất GET /stories/:id/viewers cho chủ story.
- **Phụ thuộc.** story_views, stories, Post. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Xem hai lần rồi xem khi hết hạn; so viewed_at, count và quyền đọc danh sách theo tác giả.
- **Vị trí.** [database_schema_master.sql:301](../legacy_docs/database_schema_master.sql#L301) `Users can record their own views` · [database_schema_master.sql:317](../legacy_docs/database_schema_master.sql#L317) `Story authors can read views on their stories` · [post_repo.go:542](../backend/services/post/internal/repository/post_repo.go#L542) `PostRepository.RecordStoryView`

<a id="nv28"></a>

### NV28 · Poll, Q&A, countdown — NEED_REVIEW

- **Hiện tại.** Cả hai đời có DDL; mới chưa có adapter ghi/đọc response_data. DDL cũ nằm trong proposal, chưa xác nhận UI đã phát hành. Phần đối chiếu với sản phẩm phát hành vì thế còn mở.
- **Trách nhiệm đích và lý do.** Chốt phạm vi widget. Editor dựng giao diện. Nếu nhận, Post xác nhận mỗi phản hồi và tổng hợp kết quả.
- **API.** Đề xuất submit/update và đọc kết quả theo story/widget.
- **Phụ thuộc.** story_interactions, Post, editor. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ mã cho tới khi xác định được consumer, phạm vi sản phẩm và dữ liệu cần bảo toàn. Tra màn hình release gốc; kiểm luồng submit/read/update từng loại widget.
- **Vị trí.** [database_schema_master.sql:436](../legacy_docs/database_schema_master.sql#L436) `public.story_interactions` · [00002_post_schema.sql:114](../backend/migrations/00002_post_schema.sql#L114) `story_interactions` · [post/cmd/server/main.go:84](../backend/services/post/cmd/server/main.go#L84) `main`

<a id="nv61"></a>

### NV61 · Job dọn story hết hạn — NEED_REVIEW

- **Hiện tại.** CleanupExpiredStories có SQL DELETE nhưng chưa thấy scheduler/caller. Archive của chủ còn đọc story hết hạn. Hai hành vi có liên quan trực tiếp đến retention. Kế hoạch gốc pha 25 ghi có background cleanup.
- **Trách nhiệm đích và lý do.** Helper dọn story có thể làm mất archive. Giữ quyết định retention ở Post sau kiểm job ngoài repo.
- **API.** GET /stories/archived để nghiệm thu. Không mở API xóa hàng loạt.
- **Phụ thuộc.** Post, stories, uploads, scheduler ngoài repo. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ mã cho tới khi xác định được consumer, phạm vi sản phẩm và dữ liệu cần bảo toàn. Tra references, cron/manifest triển khai và quy định archive. Đối chiếu fixture story đã hết hạn ở feed và archive.
- **Vị trí.** [post_repo.go:938](../backend/services/post/internal/repository/post_repo.go#L938) `PostRepository.CleanupExpiredStories` · [post_repo.go:461](../backend/services/post/internal/repository/post_repo.go#L461) `PostRepository.ListArchivedStories` · [post/cmd/server/main.go:84](../backend/services/post/cmd/server/main.go#L84) `main`

<a id="m11"></a>

## M11 · Hội thoại, nhóm và thành viên

**KEEP_BE** — Chat kiểm membership, leader và dữ liệu cuộc trò chuyện. Hai đường rời nhóm có thể để lại leader không còn là member.

<a id="nv29"></a>

### NV29 · Mở chat riêng từ Mobile và Web — REPLACE_WITH_API

- **Hiện tại.** Hai app gửi direct. Service chỉ nhận one-on-one hoặc group. Nhánh đổi direct trong repository nằm sau bước từ chối. Đường chia sẻ bài gọi thẳng repository với one-on-one.
- **Trách nhiệm đích và lý do.** Giữ UI chọn người. Chuẩn hóa adapter theo contract one-on-one và để Chat tìm/tạo hội thoại, chống tạo trùng.
- **API.** POST /chats/conversations. Dùng ID thật server trả.
- **Phụ thuộc.** ChatsRepository, ChatService, conversations, participants. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Lần giá trị type từ hai nút tạo chat. Trên DB thử, mở cùng cặp hai lần và đối chiếu ID hội thoại, số thành viên.
- **Vị trí.** [database_schema_master.sql:193](../legacy_docs/database_schema_master.sql#L193) `Allow select for authenticated participants` · [go_database_client.dart:1075](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1075) `GoDatabaseClient.createChat` · [chat_service.go:38](../backend/services/chat/internal/service/chat_service.go#L38) `ChatService.CreateConversation` · [chat_repo.go:97](../backend/services/chat/internal/repository/chat_repo.go#L97) `ChatRepository.CreateConversation`

<a id="nv30"></a>

### NV30 · Tạo nhóm và đọc trong phạm vi thành viên — KEEP_BE

- **Hiện tại.** Nhóm ghi conversation và memberships cùng transaction. Danh sách, lịch sử và xem chi tiết có kiểm tra thành viên. DDL master có luật tương ứng.
- **Trách nhiệm đích và lý do.** Chat tạo nhóm và kiểm membership trước khi đọc lịch sử. Flutter hiển thị danh sách.
- **API.** POST/GET /chats/conversations và GET /chats/conversations/:id/messages.
- **Phụ thuộc.** Chat, profiles, conversations, participants, messages. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Tạo nhóm A/B, đọc danh sách và lịch sử từ A rồi từ C ngoài nhóm. So ID người tạo và tập members.
- **Vị trí.** [database_schema_master.sql:193](../legacy_docs/database_schema_master.sql#L193) `Allow select for authenticated participants` · [database_schema_master.sql:237](../legacy_docs/database_schema_master.sql#L237) `Allow select for authenticated participants` · [chat_service.go:359](../backend/services/chat/internal/service/chat_service.go#L359) `ChatService.GetConversationByID` · [chat_repo.go:159](../backend/services/chat/internal/repository/chat_repo.go#L159) `ChatRepository.ListConversations` · [chat_repo.go:77](../backend/services/chat/internal/repository/chat_repo.go#L77) `ChatRepository.CreateConversation`

<a id="nv31"></a>

### NV31 · Đổi tên, avatar, thêm và gỡ thành viên — KEEP_BOTH

- **Hiện tại.** DDL master cho participant cập nhật conversation. Go dành sửa thông tin nhóm và thêm thành viên cho leader. Người dùng có thể tự rời.
- **Trách nhiệm đích và lý do.** Flutter ẩn action cho UX. Chat áp quyền leader/member theo thao tác ghi.
- **API.** PUT /chats/conversations/:id, POST/DELETE participants trên hội thoại.
- **Phụ thuộc.** Chat, group details Mobile/Web, conversation_participants. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. So bốn thao tác cho leader, thành viên thường và người ngoài trên cùng nhóm. Kiểm quyền sửa biệt danh riêng.
- **Vị trí.** [database_schema_master.sql:202](../legacy_docs/database_schema_master.sql#L202) `Allow insert for authenticated users` · [database_schema_master.sql:221](../legacy_docs/database_schema_master.sql#L221) `Allow delete for participant or leader` · [chat_service.go:196](../backend/services/chat/internal/service/chat_service.go#L196) `ChatService.UpdateConversation` · [chat_service.go:231](../backend/services/chat/internal/service/chat_service.go#L231) `ChatService.AddParticipants` · [chat_service.go:255](../backend/services/chat/internal/service/chat_service.go#L255) `ChatService.RemoveParticipant`

<a id="nv32"></a>

### NV32 · Rời nhóm, kế nhiệm và đổi biệt danh — COMPLETE_BE

- **Hiện tại.** RemoveParticipant bầu lại leader nếu cần. DeleteConversation bỏ membership của caller mà chưa bầu lại. Có chuyển leader và cập nhật nickname trong nhóm.
- **Trách nhiệm đích và lý do.** Chat cần cùng quy tắc rời nhóm và kế nhiệm trên mọi đường gọi. FE hiển thị leader server xác nhận.
- **API.** DELETE conversation hoặc participant, PUT leader/nickname hiện có.
- **Phụ thuộc.** Chat, leader_id, participants, hub. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Cho leader rời qua mỗi đường trên hai nhóm giống nhau. Kiểm membership, leader_id, quyền của người kế tiếp và thông tin nickname sau tải lại.
- **Vị trí.** [database_schema_master.sql:37](../legacy_docs/database_schema_master.sql#L37) `public.conversations` · [chat_service.go:278](../backend/services/chat/internal/service/chat_service.go#L278) `ChatService.UpdateLeader` · [chat_service.go:432](../backend/services/chat/internal/service/chat_service.go#L432) `ChatService.UpdateNickname` · [chat_repo.go:427](../backend/services/chat/internal/repository/chat_repo.go#L427) `ChatRepository.DeleteConversation` · [chat_repo.go:519](../backend/services/chat/internal/repository/chat_repo.go#L519) `ChatRepository.RemoveParticipant`

- [NV57 · Khởi động Gateway và Chat, định tuyến share/read/reaction](#nv57) — COMPLETE_BE, xem M1.

<a id="m12"></a>

## M12 · Tin nhắn, tệp, chia sẻ và reaction

**KEEP_BE** — Chat xác nhận message ID, lịch sử và reaction. Flutter quản composer. Cache tin nhắn có thể khác lịch sử sau tải lại.

<a id="nv33"></a>

### NV33 · Gửi, trả lời, sửa và xóa tin của mình — KEEP_BE

- **Hiện tại.** Server kiểm người gửi thuộc nhóm khi gửi, parent hợp lệ cùng hội thoại, ghi tin và cập nhật hội thoại trong transaction. Sửa/xóa tin kiểm chủ tin.
- **Trách nhiệm đích và lý do.** Chat chịu quyền chủ tin, kiểm reply và ghi message. Flutter giữ composer và draft.
- **API.** POST messages trong conversation, PUT/DELETE /chats/messages/:message_id.
- **Phụ thuộc.** Chat, messages, conversations, Hub. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Đối chiếu send/reply/edit/delete với hai sender và hai hội thoại. Tải lại lịch sử sau xóa mềm.
- **Vị trí.** [database_schema_master.sql:241](../legacy_docs/database_schema_master.sql#L241) `Allow select for authenticated participants` · [database.spl:349](../legacy_docs/database.spl#L349) · [chat_service.go:64](../backend/services/chat/internal/service/chat_service.go#L64) `ChatService.SendMessage` · [chat_repo.go:273](../backend/services/chat/internal/repository/chat_repo.go#L273) `ChatRepository.CreateMessage` · [chat_repo.go:411](../backend/services/chat/internal/repository/chat_repo.go#L411) `ChatRepository.DeleteMessage` · [chat_repo.go:574](../backend/services/chat/internal/repository/chat_repo.go#L574) `ChatRepository.EditMessage`

<a id="nv34"></a>

### NV34 · Tệp đính kèm và tìm trong thư viện chat — COMPLETE_BE

- **Hiện tại.** Web gửi tệp như tin text có URL. Bộ lọc file ở Go truy vấn loại file. Lịch sử có thể hiện tin trong khi thư viện tệp bỏ qua. Chưa thấy CRUD metadata attachments như schema cũ.
- **Trách nhiệm đích và lý do.** Chat lưu metadata và lọc tệp theo type thống nhất. Flutter chọn/ghi âm rồi upload.
- **API.** POST /storage/upload, POST messages và GET media trong conversation.
- **Phụ thuộc.** Gateway upload, Web recorder/picker, messages, attachments. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Gửi một tài liệu, ảnh, video và voice. So URL/metadata giữa lịch sử, tìm kiếm và thư viện theo loại.
- **Vị trí.** [database.spl:145](../legacy_docs/database.spl#L145) · [chat_handler.go:76](../backend/services/chat/internal/handler/chat_handler.go#L76) `normalizeMessageType` · [chat_repo.go:630](../backend/services/chat/internal/repository/chat_repo.go#L630) `ChatRepository.GetChatMedia` · [chats_page.dart:1018](../frontend/web_app/lib/src/chats/view/chats_page.dart#L1018) `_ChatsPageState._pickFileAndSend`

<a id="nv35"></a>

### NV35 · Lưu reaction và quyền người thả — KEEP_BE

- **Hiện tại.** Go kiểm membership rồi upsert theo message/user, xóa reaction theo caller. Luật unique và quyền chủ reaction có trong DDL.
- **Trách nhiệm đích và lý do.** Chat ghi reaction theo caller và tin, dữ liệu tải lại từ server.
- **API.** POST/DELETE /chats/messages/:id/reactions.
- **Phụ thuộc.** Chat, message_reactions, participants. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Hai người thả trên cùng tin. Một người đổi rồi bỏ emoji. So hai hàng và kết quả sau tải lại.
- **Vị trí.** [database_schema_master.sql:68](../legacy_docs/database_schema_master.sql#L68) `public.message_reactions` · [database_schema_master.sql:351](../legacy_docs/database_schema_master.sql#L351) `Allow insert reactions for conversation participants` · [chat_service.go:112](../backend/services/chat/internal/service/chat_service.go#L112) `ChatService.AddReaction` · [chat_repo.go:393](../backend/services/chat/internal/repository/chat_repo.go#L393) `ChatRepository.AddReaction` · [chat_repo.go:593](../backend/services/chat/internal/repository/chat_repo.go#L593) `ChatRepository.RemoveReaction`

<a id="nv36"></a>

### NV36 · Chia sẻ bài và xác nhận lời nhắn phụ — REPLACE_WITH_API

- **Hiện tại.** Go trả tin share đã lưu nhưng bỏ qua lỗi gửi lời nhắn phụ. Adapter dùng tin và ID do client cung cấp để dựng lịch sử trong cache. Màn hình có thể báo gửi lời nhắn dù DB thiếu tin đó.
- **Trách nhiệm đích và lý do.** Bỏ dựng lịch sử đã gửi từ bản tin cục bộ khi API xác nhận được ID và trạng thái từng lời nhắn. FE được giữ trạng thái đang gửi.
- **API.** POST /posts/:id/share. Mở rộng response cho kết quả lời nhắn phụ.
- **Phụ thuộc.** Chat, PostsRepository, messages, cache Flutter, WS. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Chia sẻ với hai người nhận và một lời nhắn trong môi trường thử có lỗi ghi giả lập. So ID, kết quả từng người, cache ngay sau gửi và lịch sử sau mở lại.
- **Vị trí.** [chat_handler.go:587](../backend/services/chat/internal/handler/chat_handler.go#L587) `ChatHandler.SharePost` · [chat_service.go:325](../backend/services/chat/internal/service/chat_service.go#L325) `ChatService.SharePost` · [chat_service.go:352](../backend/services/chat/internal/service/chat_service.go#L352) `ChatService.SharePost` · [go_database_client.dart:723](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L723) `GoDatabaseClient.sharePost`

<a id="m13"></a>

## M13 · WebSocket, typing và trạng thái đọc

**KEEP_BOTH** — Hub phân phối sự kiện theo user. Flutter quản vòng đời kết nối và cập nhật màn hình. Mất event khi nối lại hoặc chuyển thiết bị.

<a id="nv37"></a>

### NV37 · Mở socket sau đăng nhập, nhận sự kiện và nhiều thiết bị — KEEP_BOTH

- **Hiện tại.** Khôi phục qua setTokens có mở WS. Nhánh login/register gán token trực tiếp. Hub giữ một kết nối mỗi user. Adapter chưa xử lý đủ reaction, đọc và đổi leader.
- **Trách nhiệm đích và lý do.** Flutter mở lại socket và đồng bộ cache khi phiên đổi. Hub chịu đăng ký, fan-out và quy tắc nhiều thiết bị.
- **API.** WS /ws/chat và HTTP lịch sử để tải bù.
- **Phụ thuộc.** GoApiClient, GoDatabaseClient, Redis/JWT, Chat Hub. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Theo chuỗi đăng nhập mới, mở lại và kết nối từ hai thiết bị. Quan sát event phát, event nhận và state sau reconnect cho từng loại.
- **Vị trí.** [go_api_client.dart:104](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L104) `GoApiClient.setTokens` · [go_api_client.dart:269](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L269) `GoApiClient.register` · [go_api_client.dart:905](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L905) `GoApiClient._saveTokensFromResponse` · [go_database_client.dart:24](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L24) `GoDatabaseClient._initWebSocketListener` · [hub.go:37](../backend/services/chat/internal/websocket/hub.go#L37) `Hub.Run`

<a id="nv38"></a>

### NV38 · Mốc đã đọc và dấu đã xem — COMPLETE_BE

- **Hiện tại.** Server ghi last_read_message_id, participant API và adapter thiếu trường đó. Flutter suy ra dấu xem từ danh sách tin cục bộ. Đường nhận cả conversation và message chưa bảo đảm cùng nhóm hoặc mốc chỉ tiến.
- **Trách nhiệm đích và lý do.** Chat kiểm mốc thuộc hội thoại, ghi mốc tiến tới và trả mốc theo participant. Flutter hiển thị từ payload và read_receipt.
- **API.** POST /chats/messages/:message_id/read, GET participants, WS /ws/chat.
- **Phụ thuộc.** participants, messages, WS read_receipt, UI Mobile/Web. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Đọc đến tin thứ hai rồi mở lại trên thiết bị khác. So mốc DB, payload participant, badge và dấu xem. Kiểm hành vi với mốc cũ hoặc tin thuộc nhóm khác bằng fixture.
- **Vị trí.** [database_schema_master.sql:45](../legacy_docs/database_schema_master.sql#L45) `public.participants` · [chat_repo.go:403](../backend/services/chat/internal/repository/chat_repo.go#L403) `ChatRepository.UpdateLastRead` · [chat_repo.go:462](../backend/services/chat/internal/repository/chat_repo.go#L462) `ChatRepository.GetParticipants` · [go_database_client.dart:1266](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1266) `GoDatabaseClient._mapUser` · [message_bubble.dart:44](../frontend/mobile_app/lib/chats/chat/widgets/message_bubble.dart#L44) `MessageBubble.hasRead`

<a id="nv39"></a>

### NV39 · Đang nhập tin — KEEP_BOTH

- **Hiện tại.** Có tín hiệu typing trên REST/WS sau kiểm membership, Flutter nhận user_typing. Thiếu giao thức và quy tắc hết hiệu lực cũ.
- **Trách nhiệm đích và lý do.** FE phát trạng thái tương tác tạm thời. Chat giới hạn người nhận theo membership, chuyển tiếp tín hiệu.
- **API.** WS /ws/chat hoặc POST typing của conversation.
- **Phụ thuộc.** Chat Hub, participants, callback Flutter. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Thu đặc tả hoặc trace đã ẩn danh của bản gốc. So lúc nhập, dừng, đóng màn hình và mất kết nối.
- **Vị trí.** [chat_service.go:477](../backend/services/chat/internal/service/chat_service.go#L477) `ChatService.BroadcastTyping` · [hub.go:18](../backend/services/chat/internal/websocket/hub.go#L18) `Client` · [go_database_client.dart:24](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L24) `GoDatabaseClient._initWebSocketListener`

<a id="m14"></a>

## M14 · Thông báo trong ứng dụng và push

**KEEP_BOTH** — Flutter xin quyền thiết bị. Go lưu recipient và quyết định phát thông báo. Token đổi hoặc badge cũ có thể làm mất thông báo.

<a id="nv42"></a>

### NV42 · Quyền nhận push và token thiết bị — NEED_REVIEW

- **Hiện tại.** SDK Firebase cũ xin quyền, lấy và theo dõi refresh token. Hiện còn trường push_token và hộp tin in-app. Chưa tìm được luồng đăng ký/làm mới token hay gửi FCM trong app mới.
- **Trách nhiệm đích và lý do.** Nếu giữ push, thiết bị xin quyền/lấy token. Backend quản đăng ký thiết bị và giao push, tách khỏi hộp thông báo.
- **API.** Đề xuất API đăng ký/thu hồi token theo thiết bị.
- **Phụ thuộc.** FirebaseMessaging, Identity, thiết bị thật, quyền hệ điều hành. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ mã cho tới khi xác định được consumer, phạm vi sản phẩm và dữ liệu cần bảo toàn. Đối chiếu cho phép/từ chối, đổi token và đăng xuất. Thu thêm sender cũ trước khi đặt tiêu chí push đầu cuối.
- **Vị trí.** [firebase_notifications_client.dart:18](../legacy_docs/legacy_packages/firebase_notifications_client/lib/src/firebase_notifications_client.dart#L18) `FirebaseNotificationsClient.onTokenRefresh` · [auth_handler.go:27](../backend/services/identity/internal/handler/auth_handler.go#L27) `RegisterRequest` · [notifications_cubit.dart:17](../frontend/mobile_app/lib/notifications/cubit/notifications_cubit.dart#L17) `NotificationsCubit.fetchNotifications` · [firebase_notifications_client.dart:23](../legacy_docs/legacy_packages/firebase_notifications_client/lib/src/firebase_notifications_client.dart#L23) `FirebaseNotificationsClient.requestPermission`

<a id="nv43"></a>

### NV43 · Thông báo trong app và badge — KEEP_BOTH

- **Hiện tại.** Follow, like và comment có producer. Mobile có list, mark, count. Không thấy producer cho toàn bộ enum hay màn hình tương ứng trên Web. Thiếu bảng/luật in-app cũ.
- **Trách nhiệm đích và lý do.** Server tạo, đếm, đánh dấu thông báo theo recipient. Cubit hiển thị badge và đồng bộ lại sau thao tác.
- **API.** GET /notifications và /notifications/unread-count, PUT read-all hoặc :id/read.
- **Phụ thuộc.** Identity, Post, notifications, Mobile Cubit. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Tạo từng sự kiện với hai user, so danh sách, mark một/tất cả và count sau đăng nhập lại. Truy producer cho từng enum.
- **Vị trí.** [identity_repo.go:272](../backend/services/identity/internal/repository/identity_repo.go#L272) `IdentityRepository.FollowUser` · [post_repo.go:198](../backend/services/post/internal/repository/post_repo.go#L198) `PostRepository.ToggleLike` · [post_repo.go:262](../backend/services/post/internal/repository/post_repo.go#L262) `PostRepository.CreateComment` · [post_repo.go:881](../backend/services/post/internal/repository/post_repo.go#L881) `PostRepository.ListNotifications` · [notifications_cubit.dart:49](../frontend/mobile_app/lib/notifications/cubit/notifications_cubit.dart#L49) `NotificationsCubit.markAsRead`

<a id="m15"></a>

## M15 · Báo cáo và thao tác quản trị

**KEEP_BE** — Admin quyết định report, xử lý nội dung và thay đổi trạng thái tài khoản. Resolve lặp có thể tác động hai lần lên đích.

<a id="nv44"></a>

### NV44 · Người dùng tạo report — KEEP_BE

- **Hiện tại.** Handler lấy reporter từ JWT, kiểm loại target/UUID và lưu pending. DDL cũ ghi bốn loại đích và pending. Kiểm tồn tại đích và chống trùng thủ công chưa có chuẩn cũ.
- **Trách nhiệm đích và lý do.** Admin ghi reporter từ JWT và trạng thái ban đầu. FE thu reason và target.
- **API.** POST /reports.
- **Phụ thuộc.** Flutter report UI, Admin, reports. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Tạo report thử cho bốn loại, đối chiếu reporter, reason và trạng thái pending trong danh sách quản trị.
- **Vị trí.** [database_schema_master.sql:109](../legacy_docs/database_schema_master.sql#L109) `public.reports` · [admin_handler.go:298](../backend/services/admin/internal/handler/admin_handler.go#L298) `AdminHandler.CreateReport` · [admin_repo.go:576](../backend/services/admin/internal/repository/admin_repo.go#L576) `AdminRepository.CreateReport`

<a id="nv45"></a>

### NV45 · AI tạo report khi bình luận bị gắn cờ — COMPLETE_BE

- **Hiện tại.** Worker cũ có hàm kiểm report theo đích rồi tạo pending cho blocked/manual_review. Go ghi trạng thái kiểm duyệt nhưng chưa tìm thấy lời gọi tạo report tương ứng. Worker cần cấu hình Supabase để chạy nhánh này.
- **Trách nhiệm đích và lý do.** Post/Admin cần nối sự kiện kiểm duyệt sang tạo report theo đích nếu giữ hành vi worker cũ. FE chỉ truy vấn hàng đợi.
- **API.** Dùng đường ghi nội bộ idempotent. GET /admin/reports để đọc.
- **Phụ thuộc.** AI, Post, Admin, comments, reports. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Dùng ba kết quả AI cố định approved/manual_review/blocked. So số report trước/sau tạo và chấm lại cùng comment.
- **Vị trí.** [moderator.py:132](../legacy_docs/legacy_ai/moderator.py#L132) `create_auto_report` · [moderator.py:208](../legacy_docs/legacy_ai/moderator.py#L208) `run_moderator` · [post_service.go:88](../backend/services/post/internal/service/post_service.go#L88) `PostService.CreateComment` · [admin_service.go:124](../backend/services/admin/internal/service/admin_service.go#L124) `AdminService.BatchModerateComments` · [admin_repo.go:576](../backend/services/admin/internal/repository/admin_repo.go#L576) `AdminRepository.CreateReport`

<a id="nv46"></a>

### NV46 · Xử lý report và tác động lên đối tượng — COMPLETE_BE

- **Hiện tại.** Có approved/rejected và resolved_at. Chỉ approved kèm delete_target mới xóa nội dung hoặc khóa user. Update chưa ràng buộc pending. Chưa có handler cũ cho phép kết luận xử lý lại.
- **Trách nhiệm đích và lý do.** Admin phải quyết định transition, tác động đích và kết quả lặp. Dashboard chỉ gửi action.
- **API.** PUT /admin/reports/:id/resolve.
- **Phụ thuộc.** Admin, reports, bảng đích, Redis, uploads, audit. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Đối chiếu reject, approve giữ đích, approve xóa đích và resolve lặp trên dữ liệu thử. Kiểm hàng, session, file và audit liên quan.
- **Vị trí.** [database_schema_master.sql:116](../legacy_docs/database_schema_master.sql#L116) `public.reports` · [admin_handler.go:234](../backend/services/admin/internal/handler/admin_handler.go#L234) `AdminHandler.ResolveReport` · [admin_repo.go:467](../backend/services/admin/internal/repository/admin_repo.go#L467) `AdminRepository.ResolveReportWithAction`

<a id="nv47"></a>

### NV47 · Quản lý người dùng và khóa tài khoản — KEEP_BE

- **Hiện tại.** Dashboard đổi state trước. Go chặn tự khóa/khóa admin, ghi hai bảng, thu hồi refresh, cập nhật Redis. Chưa có policy admin gốc để so.
- **Trách nhiệm đích và lý do.** Admin kiểm role/target và thu hồi phiên. Dashboard giữ optimistic state có rollback.
- **API.** GET /admin/users và PUT /admin/users/:id/block.
- **Phụ thuộc.** Dashboard, Admin, users/profiles, Redis, Identity. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Lập ma trận actor/target và kiểm phiên đã có trước/sau khóa, mở khóa trên DB thử. Thu thêm policy hoặc test gốc.
- **Vị trí.** [Users.tsx:82](../frontend/admin_dashboard/src/pages/Users.tsx#L82) · [admin_repo.go:242](../backend/services/admin/internal/repository/admin_repo.go#L242) `AdminRepository.SetUserBlocked` · [admin_service.go:54](../backend/services/admin/internal/service/admin_service.go#L54) `AdminService.SetUserBlocked`

<a id="nv48"></a>

### NV48 · Duyệt tay, tìm và xóa nội dung — KEEP_BE

- **Hiện tại.** Có bộ lọc, approve/block và xóa ba loại. Duyệt tay giữ điểm cũ cho comment nhưng ghi 0/100 cho post/story. Snapshot cũ chỉ mô tả một phần quyền và cột.
- **Trách nhiệm đích và lý do.** Admin áp quyết định tay, xóa và audit. Dashboard hiển thị trạng thái, bộ lọc và xác nhận.
- **API.** Tái sử dụng các route action, list, DELETE theo posts/stories/comments của Admin.
- **Phụ thuộc.** Admin UI, Admin, audit, uploads. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Chấm rồi duyệt tay một mẫu mỗi loại, so score/reason, người thao tác, file và kết quả hiển thị sau xóa.
- **Vị trí.** [database.spl:310](../legacy_docs/database.spl#L310) · [database_schema_master.sql:100](../legacy_docs/database_schema_master.sql#L100) `public.comments` · [admin_repo.go:390](../backend/services/admin/internal/repository/admin_repo.go#L390) `AdminRepository.UpdateCommentAction` · [admin_repo.go:731](../backend/services/admin/internal/repository/admin_repo.go#L731) `AdminRepository.UpdatePostAction` · [admin_repo.go:880](../backend/services/admin/internal/repository/admin_repo.go#L880) `AdminRepository.UpdateStoryAction`

<a id="m16"></a>

## M16 · Thống kê quản trị, audit và đánh giá AI

**KEEP_BE** — Admin tổng hợp SQL và audit. Dashboard chỉ trình bày. Count thành công và audit có thể lệch nhau.

<a id="nv49"></a>

### NV49 · Chấm lô và nhật ký kiểm duyệt — COMPLETE_BE

- **Hiện tại.** Batch tối đa 100, có nhánh bỏ qua lỗi từng dòng. Count trả về có thể gồm mục chưa cập nhật. Post/story ghi audit, nhánh batch comment không gọi LogModeration.
- **Trách nhiệm đích và lý do.** Admin tổng hợp số bản ghi xử lý thật, lỗi từng mục và audit. Python chỉ cung cấp kết quả dự đoán.
- **API.** POST batch-moderate theo từng loại. Bổ sung số thành công/bỏ qua/lỗi.
- **Phụ thuộc.** Dashboard, Admin, AI, moderation_logs. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Chạy bộ mẫu với một lỗi dự đoán/ghi có kiểm soát. So tổng được chọn, số hàng thực đổi và số log theo loại.
- **Vị trí.** [media_moderator.py:12](../legacy_docs/legacy_ai/media_moderator.py#L12) `_save_media_result` · [admin_service.go:124](../backend/services/admin/internal/service/admin_service.go#L124) `AdminService.BatchModerateComments` · [admin_service.go:160](../backend/services/admin/internal/service/admin_service.go#L160) `AdminService.BatchModeratePosts` · [admin_repo.go:567](../backend/services/admin/internal/repository/admin_repo.go#L567) `AdminRepository.UpdateCommentModeration` · [admin_repo.go:744](../backend/services/admin/internal/repository/admin_repo.go#L744) `AdminRepository.UpdatePostModeration` · [admin_repo.go:893](../backend/services/admin/internal/repository/admin_repo.go#L893) `AdminRepository.UpdateStoryModeration`

<a id="nv50"></a>

### NV50 · Dashboard, biểu đồ, summary và playground — COMPLETE_BE

- **Hiện tại.** Tổng blocked có story, một số chuỗi biểu đồ chỉ lấy post/comment. Playground gọi predict và metrics. Đề cương không đủ công thức gốc.
- **Trách nhiệm đích và lý do.** Admin định nghĩa dataset, múi giờ và phạm vi biểu đồ. Dashboard chỉ dựng đồ thị. Python cung cấp metrics.
- **API.** GET /admin/dashboard/stats, /charts và /admin/moderation/summary.
- **Phụ thuộc.** Dashboard, Admin SQL, AI API, thời gian hệ thống. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Tạo fixture có một vi phạm cho từng loại trong cùng ngày. So tổng, biểu đồ, summary và kết quả playground với định nghĩa chỉ số.
- **Vị trí.** [Dashboard.tsx:57](../frontend/admin_dashboard/src/pages/Dashboard.tsx#L57) · [admin_repo.go:92](../backend/services/admin/internal/repository/admin_repo.go#L92) `AdminRepository.GetDashboardStats` · [admin_repo.go:141](../backend/services/admin/internal/repository/admin_repo.go#L141) `AdminRepository.GetDashboardCharts` · [admin_repo.go:321](../backend/services/admin/internal/repository/admin_repo.go#L321) `AdminRepository.GetModerationSummary` · [AIEvaluation.tsx:46](../frontend/admin_dashboard/src/pages/AIEvaluation.tsx#L46)

<a id="nv56"></a>

### NV56 · Huấn luyện và nguồn gốc chỉ số — NEED_REVIEW

- **Hiện tại.** Có chia tập, train và tính nhiều chỉ số. API đọc tệp metrics hoặc trả fallback. Thiếu pipeline cũ và run manifest gắn kết quả với model hiện có.
- **Trách nhiệm đích và lý do.** Train và đo thuộc pipeline Python. Go không huấn luyện. Dashboard đọc chỉ số đã gắn model/version.
- **API.** Tái sử dụng metrics, đề xuất trường phiên bản và nguồn số liệu.
- **Phụ thuộc.** CSV, scikit-learn, joblib, metrics, dashboard. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ mã cho tới khi xác định được consumer, phạm vi sản phẩm và dữ liệu cần bảo toàn. Thu manifest/checksum mẫu, model và metrics của cùng lần train. So API khi có/thiếu tệp với báo cáo của lần chạy.
- **Vị trí.** [trainModel.py:46](../ai_service/AIModel/trainModel.py#L46) `main` · [api.py:162](../ai_service/AIModel/api.py#L162) `get_metrics_payload` · [AIEvaluation.tsx:46](../frontend/admin_dashboard/src/pages/AIEvaluation.tsx#L46)

<a id="m17"></a>

## M17 · Kiểm duyệt văn bản, ảnh và video

**KEEP_BE** — Go điều phối kiểm duyệt, Python chạy model, Flutter hiển thị kết quả. Chính sách fallback có thể thay đổi visibility của nội dung.

- [NV45 · AI tạo report khi bình luận bị gắn cờ](#nv45) — COMPLETE_BE, xem M15.

- [NV49 · Chấm lô và nhật ký kiểm duyệt](#nv49) — COMPLETE_BE, xem M16.

<a id="nv51"></a>

### NV51 · Nhãn và ngưỡng kiểm duyệt văn bản — KEEP_BE

- **Hiện tại.** Hai bản áp sáu nhãn, blocked nếu có nhãn hoặc điểm ≥80, manual_review nếu điểm từ 45 dưới 80 và không có nhãn. Cách đọc đầu ra model có khác biệt.
- **Trách nhiệm đích và lý do.** Quy tắc nhãn/ngưỡng thuộc dịch vụ AI Python, Go điều phối và lưu quyết định. Không chuyển inference sang Flutter.
- **API.** Tái sử dụng predict nội bộ qua Go moderation.
- **Phụ thuộc.** Flask, model joblib, Go moderation, Post. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Cho đầu ra model cố định tại 44/45/79/80, có/không nhãn. So status, reason và cờ is_blocked trước/sau.
- **Vị trí.** [moderator.py:94](../legacy_docs/legacy_ai/moderator.py#L94) `moderate_comment` · [api.py:94](../ai_service/AIModel/api.py#L94) `moderation_status_for` · [moderation.go:64](../backend/core/moderation/moderation.go#L64) `Client.CheckText` · [post_service.go:88](../backend/services/post/internal/service/post_service.go#L88) `PostService.CreateComment`

<a id="nv52"></a>

### NV52 · Thời điểm chấm và fallback AI — COMPLETE_BE

- **Hiện tại.** Worker cũ có vòng poll pending/NULL. Go chấm khi ghi, Admin có batch theo yêu cầu. Lỗi AI có thể thành manual_review với điểm 50. Feed lọc is_blocked nên một mục manual_review có thể hiện.
- **Trách nhiệm đích và lý do.** Post/Admin kiểm soát visibility và chấm lại khi AI lỗi. FE hiển thị trạng thái do server trả.
- **API.** Tái sử dụng create/update nội dung và admin batch. Nếu dùng retry nền thì không cần route công khai.
- **Phụ thuộc.** Post, Admin, AI, DB, feed. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Dùng model giả lập lỗi rồi phục hồi. So response tạo/sửa, trạng thái DB, feed người khác và việc chấm lại theo thời gian.
- **Vị trí.** [moderator.py:170](../legacy_docs/legacy_ai/moderator.py#L170) `run_moderator` · [media_moderator.py:142](../legacy_docs/legacy_ai/media_moderator.py#L142) `_fetch_pending` · [post_service.go:35](../backend/services/post/internal/service/post_service.go#L35) `PostService.CreatePost` · [post_service.go:88](../backend/services/post/internal/service/post_service.go#L88) `PostService.CreateComment` · [moderation.go:64](../backend/core/moderation/moderation.go#L64) `Client.CheckText` · [post_repo.go:161](../backend/services/post/internal/repository/post_repo.go#L161) `PostRepository.ListFeedPosts` · [post_service.go:126](../backend/services/post/internal/service/post_service.go#L126) `PostService.CreateStory`

<a id="nv53"></a>

### NV53 · Danh sách media rỗng và tổng hợp nhiều mục — COMPLETE_BE

- **Hiện tại.** Worker có kết quả rỗng → blocked/80. Go có nhánh media rỗng → approved và có thể dừng ở mục blocked đầu tiên. Chuỗi JSON mảng rỗng khác chuỗi thiếu khi bind.
- **Trách nhiệm đích và lý do.** Go moderation phải xử lý danh sách rỗng, giảm kết quả album theo luật đã duyệt. Python chấm từng mục.
- **API.** Dùng CheckMediaList trên đường POST /posts và chấm lô.
- **Phụ thuộc.** Go moderation, Flask, Post/Admin. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Dùng mảng rỗng với caption an toàn và album có hai mục vi phạm khác nhãn. So điểm, nhãn, trạng thái cuối và số lần AI chấm.
- **Vị trí.** [media_moderator.py:44](../legacy_docs/legacy_ai/media_moderator.py#L44) `_aggregate_results` · [moderation.go:134](../backend/core/moderation/moderation.go#L134) `Client.CheckMedia` · [moderation.go:187](../backend/core/moderation/moderation.go#L187) `Aggregate` · [moderation.go:323](../backend/core/moderation/moderation.go#L323) `Client.CheckMediaList` · [post_service.go:35](../backend/services/post/internal/service/post_service.go#L35) `PostService.CreatePost`

<a id="nv54"></a>

### NV54 · Lưu bằng chứng kiểm duyệt theo tệp — COMPLETE_BE

- **Hiện tại.** Worker chứa nhánh upsert media_url/raw_result/labels khi có DB. Go giữ kết quả tổng trên target. Chưa nối được writer riêng cho kết quả từng tệp. Bản worker lưu lại đặt supabase_client=None.
- **Trách nhiệm đích và lý do.** Post/Admin lưu kết quả theo tệp và liên kết target, giữ các bản ghi cần cho audit.
- **API.** Bổ sung writer nội bộ, chỉ cân nhắc API đọc theo quyền quản trị.
- **Phụ thuộc.** media_moderation_results, AI, Post, Admin. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Đối chiếu số record theo target/URL trước và sau chấm lại album. Xem các trường raw_result, labels trong dữ liệu thử đã ẩn danh.
- **Vị trí.** [media_moderator.py:12](../legacy_docs/legacy_ai/media_moderator.py#L12) `_save_media_result` · [moderation.go:323](../backend/core/moderation/moderation.go#L323) `Client.CheckMediaList` · [00002_post_schema.sql:125](../backend/migrations/00002_post_schema.sql#L125) `media_moderation_results` · [post_service.go:35](../backend/services/post/internal/service/post_service.go#L35) `PostService.CreatePost`

<a id="nv55"></a>

### NV55 · Phân loại ảnh, video và fallback bộ dò — KEEP_BE

- **Hiện tại.** Có lấy frame video, detector và fallback. Worker cũ gọi helper nhưng thiếu đúng phiên bản helper để so đầu ra.
- **Trách nhiệm đích và lý do.** Phân tích frame/ảnh và fallback thuộc dịch vụ AI, Go chọn input và áp kết quả.
- **API.** Dùng API kiểm duyệt media nội bộ. Cần fixture để so parity.
- **Phụ thuộc.** Flask, OpenCV, detector, upload/first frame. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Lấy helper/model cũ và tập media được phép dùng. So số frame, MIME, score và trạng thái khi bộ dò lỗi.
- **Vị trí.** [media_moderator.py:110](../legacy_docs/legacy_ai/media_moderator.py#L110) `_process_record` · [media_moderation.py:212](../ai_service/AIModel/media_moderation.py#L212) `_score_nudenet_detection` · [media_moderation.py:334](../ai_service/AIModel/media_moderation.py#L334) `_moderate_video_url` · [media_moderation.py:385](../ai_service/AIModel/media_moderation.py#L385) `moderate_media`

<a id="m18"></a>

## M18 · Huấn luyện mô hình văn bản

**KEEP_BE** — Pipeline Python fit và đánh giá model. Go chỉ tích hợp dịch vụ inference. Metrics có thể thuộc model khác bản đang chạy.

- [NV56 · Huấn luyện và nguồn gốc chỉ số](#nv56) — NEED_REVIEW, xem M16.

<a id="m19"></a>

## M19 · PostgreSQL, migration và chính sách cũ

**KEEP_BE** — PostgreSQL giữ FK, unique và transaction. Go kiểm actor trước ghi. DDL khai báo có thể khác schema đang áp dụng.

- [NV58 · Khởi tạo schema, migration và trigger](#nv58) — KEEP_BE, xem M1.

- [NV59 · Quyền theo vai trò, owner và membership](#nv59) — KEEP_BE, xem M2.

<a id="nv62"></a>

### NV62 · Bảng SQL có DDL nhưng thiếu đường ghi/đọc — NEED_REVIEW

- **Hiện tại.** Có DDL cho story_interactions, images/videos, attachments, calls và media_moderation_results. Mã ứng dụng hiện lưu một phần dữ liệu vào posts/media hoặc messages. Job ngoài repo có thể vẫn dùng bảng.
- **Trách nhiệm đích và lý do.** Bảng thiếu reader/writer trong Go có thể còn consumer ngoài app. Quyết định thuộc chủ dữ liệu.
- **API.** Không mở CRUD tự động chỉ vì đã có bảng.
- **Phụ thuộc.** PostgreSQL, Goose, backup, BI/worker nếu có. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ mã cho tới khi xác định được consumer, phạm vi sản phẩm và dữ liệu cần bảo toàn. Đối chiếu đủ từng tên bảng với SQL động/tĩnh, FK, danh mục job, thống kê truy cập và dữ liệu cũ được phép xem.
- **Vị trí.** [00002_post_schema.sql:114](../backend/migrations/00002_post_schema.sql#L114) `story_interactions` · [00003_chat_schema.sql:88](../backend/migrations/00003_chat_schema.sql#L88) `attachments` · [media_moderator.py:12](../legacy_docs/legacy_ai/media_moderator.py#L12) `_save_media_result` · [chat_repo.go:273](../backend/services/chat/internal/repository/chat_repo.go#L273) `ChatRepository.CreateMessage` · [00003_chat_schema.sql:105](../backend/migrations/00003_chat_schema.sql#L105) `calls` · [00002_post_schema.sql:125](../backend/migrations/00002_post_schema.sql#L125) `media_moderation_results` · [00002_post_schema.sql:30](../backend/migrations/00002_post_schema.sql#L30) `videos` · [00002_post_schema.sql:42](../backend/migrations/00002_post_schema.sql#L42) `images`

<a id="m20"></a>

## M20 · Flutter Mobile, điều hướng và gói giao diện

**KEEP_FE** — BLoC/Cubit điều phối màn hình, navigation, state tạm, theme và locale trên thiết bị. Đổi adapter chung có thể ảnh hưởng cả Web.

- [NV36 · Chia sẻ bài và xác nhận lời nhắn phụ](#nv36) — REPLACE_WITH_API, xem M12.

<a id="nv63"></a>

### NV63 · Chuyển từ feed sang đề xuất và kết thúc phân trang — REPLACE_WITH_API

- **Hiện tại.** Feed có has_more từ server. Đề xuất có nhánh suy tiếp từ số phần tử. Web đăng ký stream nhưng adapter đọc feed HTTP một lần. Chưa có client gốc để so hành vi realtime.
- **Trách nhiệm đích và lý do.** Flutter quyết định lúc chuyển tab nhưng không tự suy còn trang từ độ dài khi server có thể trả has_more.
- **API.** GET /posts/feed và /posts/recommended. Bổ sung has_more cho recommended.
- **Phụ thuộc.** Flutter BLoC/StreamBuilder, GoApiClient, Post. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Tạo tập 0, limit và limit+1 bài rồi chuyển feed → đề xuất. Theo dõi số request, trùng ID, kết quả sau tạo bài ở máy khác.
- **Vị trí.** [feed_bloc.dart:169](../frontend/mobile_app/lib/feed/bloc/feed_bloc.dart#L169) `FeedBloc._onFeedRecommendedPostsPageRequested` · [post_service.go:69](../backend/services/post/internal/service/post_service.go#L69) `PostService.ListFeed` · [post_service.go:217](../backend/services/post/internal/service/post_service.go#L217) `PostService.ListRecommendedPosts` · [go_api_client.dart:380](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L380) `GoApiClient.getFeedPage` · [feed_page.dart:77](../frontend/web_app/lib/src/feed/view/feed_page.dart#L77) `_FeedPageState.build` · [go_database_client.dart:519](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L519) `GoDatabaseClient.watchFeedPosts`

<a id="nv64"></a>

### NV64 · Ẩn bài và chặn tác giả từ menu — NEED_REVIEW

- **Hiện tại.** Có mục menu nhưng callback rỗng. Admin khóa user ở phạm vi toàn hệ thống. Thiếu màn hình cũ để khẳng định tính năng cá nhân đã phát hành.
- **Trách nhiệm đích và lý do.** Nếu giữ nút ẩn/chặn cá nhân, Post/Identity lưu preference theo viewer. Flutter chỉ gửi lựa chọn.
- **API.** Đề xuất API hide post/block user theo cá nhân, tách khỏi khóa tài khoản quản trị.
- **Phụ thuộc.** Mobile PostHeader, feed, quan hệ theo viewer. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ mã cho tới khi xác định được consumer, phạm vi sản phẩm và dữ liệu cần bảo toàn. Kích hoạt từng lựa chọn trên fixture A/B. Mở lại feed và xem từ người thứ ba, so preference/quan hệ với hành vi UI.
- **Vị trí.** [post_header.dart:201](../frontend/mobile_app/packages/instagram_blocks_ui/lib/src/post_large/post_header.dart#L201) `PostOptionsButton.build` · [post_header.dart:227](../frontend/mobile_app/packages/instagram_blocks_ui/lib/src/post_large/post_header.dart#L227) `PostOptionsButton.build` · [admin_repo.go:242](../backend/services/admin/internal/repository/admin_repo.go#L242) `AdminRepository.SetUserBlocked`

<a id="nv66"></a>

### NV66 · Quyền hiển thị nút và quyền thực thi thao tác — KEEP_BOTH

- **Hiện tại.** FE kiểm owner/leader/role để hiện nút hoặc điều hướng. BE kiểm lại khi xử lý request. Đây là trùng điều kiện có chủ đích, quyền ghi vẫn ở BE.
- **Trách nhiệm đích và lý do.** Giữ guard UI và kiểm role/owner trên server cho mọi request.
- **API.** Dùng API cập nhật post, participants và các route Admin có RequireAdmin.
- **Phụ thuộc.** Flutter, React, middleware RequireAdmin, Chat/Post. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Dùng các fixture vai trò để so menu được hiển thị với quyết định của server, kể cả khi role/membership vừa thay đổi.
- **Vị trí.** [feed_page.dart:387](../frontend/web_app/lib/src/feed/view/feed_page.dart#L387) `_PostCard._showPostOptions` · [group_details_page.dart:321](../frontend/mobile_app/lib/chats/chat/view/group_details_page.dart#L321) `_GroupDetailsPageState.build` · [post_service.go:247](../backend/services/post/internal/service/post_service.go#L247) `PostService.UpdatePost` · [chat_service.go:231](../backend/services/chat/internal/service/chat_service.go#L231) `ChatService.AddParticipants` · [Login.tsx:43](../frontend/admin_dashboard/src/pages/Login.tsx#L43) · [auth.go:79](../backend/core/middleware/auth.go#L79) `RequireAdmin`

<a id="nv67"></a>

### NV67 · Chuẩn hóa URL media khi ghi — REMOVE_DUPLICATE

- **Hiện tại.** Flutter và Go đều đổi URL của một số origin thành đường dẫn /media. Tập origin không hoàn toàn giống nhau.
- **Trách nhiệm đích và lý do.** Khi Go đã chuẩn hóa mọi đầu vào ghi, bỏ phần đổi origin trùng ở client trên đường ghi. Giữ resolve URL để render.
- **API.** Tái sử dụng API lưu media/profile/chat sau khi xác minh các route đều gọi NormalizeMediaPath.
- **Phụ thuộc.** Flutter upload, Gateway, Post/AI, mediaOrigin. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Lập bảng URL tương đối, localhost, emulator, origin cấu hình và URL ngoại vi. So kết quả qua từng bộ chuẩn hóa và giá trị ghi DB.
- **Vị trí.** [go_api_client.dart:89](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L89) `GoApiClient.normalizeMediaPath` · [moderation.go:251](../backend/core/moderation/moderation.go#L251) `NormalizeMediaPath`

- [NV68 · Suy kiểu ảnh/video cho từng mục album](#nv68) — REPLACE_WITH_API, xem M7.

<a id="nv70"></a>

### NV70 · Cache, dữ liệu tạm và trạng thái khi đọc lỗi — KEEP_FE

- **Hiện tại.** Khi đọc lỗi, một số nhánh trả user tạm hoặc danh sách rỗng. Số badge và số comment có cập nhật cục bộ. Thiếu contract offline/UI lỗi của bản gốc.
- **Trách nhiệm đích và lý do.** Cache và phản hồi nhanh thuộc Flutter. Tách lỗi tải khỏi danh sách trống và hòa badge/counters theo server.
- **API.** Tái sử dụng profile/search và /notifications/unread-count.
- **Phụ thuộc.** Flutter cache, Go API, BLoC/Cubit. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. So UI khi API trả danh sách rỗng, gặp lỗi tạm thời và phục hồi. Đối chiếu cache với DB sau reload.
- **Vị trí.** [go_database_client.dart:129](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L129) `GoDatabaseClient._fetchProfileCached` · [go_database_client.dart:210](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L210) `GoDatabaseClient.profile` · [go_database_client.dart:327](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L327) `GoDatabaseClient.getSuggestedUsers` · [notifications_cubit.dart:49](../frontend/mobile_app/lib/notifications/cubit/notifications_cubit.dart#L49) `NotificationsCubit.markAsRead`

<a id="m21"></a>

## M21 · Flutter Web và các màn hình

**KEEP_FE** — Flutter Web giữ router, browser picker, form và vòng đời màn hình. Phiên và dữ liệu browser có thể lệch sau reload.

- [NV63 · Chuyển từ feed sang đề xuất và kết thúc phân trang](#nv63) — REPLACE_WITH_API, xem M20.

<a id="nv65"></a>

### NV65 · Đăng ký Web, điều hướng và phiên vừa cấp — KEEP_FE

- **Hiện tại.** Web thông báo đăng nhập lại sau đăng ký. Adapter lưu token và phát user. Baseline màn hình Web cũ chưa có.
- **Trách nhiệm đích và lý do.** Flutter Web điều hướng theo auth stream sau signup. Identity đã cấp phiên, hướng dẫn đăng nhập phải khớp phiên.
- **API.** POST /auth/register hiện có.
- **Phụ thuộc.** Web router, Identity, token storage, auth stream. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Đăng ký mới trên Web, kiểm route, token hiện hữu và quyền vào feed trước/sau reload.
- **Vị trí.** [signup_page.dart:33](../frontend/web_app/lib/src/auth/view/signup_page.dart#L33) `_SignUpPageState._submit` · [signup_page.dart:48](../frontend/web_app/lib/src/auth/view/signup_page.dart#L48) `_SignUpPageState._submit` · [go_authentication_client.dart:128](../frontend/mobile_app/packages/authentication_client/go_authentication_client/lib/src/go_authentication_client.dart#L128) `GoAuthenticationClient.signUpWithPassword`

- [NV66 · Quyền hiển thị nút và quyền thực thi thao tác](#nv66) — KEEP_BOTH, xem M20.

- [NV67 · Chuẩn hóa URL media khi ghi](#nv67) — REMOVE_DUPLICATE, xem M20.

- [NV68 · Suy kiểu ảnh/video cho từng mục album](#nv68) — REPLACE_WITH_API, xem M7.

- [NV70 · Cache, dữ liệu tạm và trạng thái khi đọc lỗi](#nv70) — KEEP_FE, xem M20.

<a id="m22"></a>

## M22 · Admin Dashboard và phiên quản trị

**KEEP_FE** — React Admin giữ điều hướng, bộ lọc và rendering. Quyết định quản trị thuộc Go. Guard giao diện có thể lệch quyền server.

- [NV47 · Quản lý người dùng và khóa tài khoản](#nv47) — KEEP_BE, xem M15.

- [NV48 · Duyệt tay, tìm và xóa nội dung](#nv48) — KEEP_BE, xem M15.

- [NV50 · Dashboard, biểu đồ, summary và playground](#nv50) — COMPLETE_BE, xem M16.

- [NV66 · Quyền hiển thị nút và quyền thực thi thao tác](#nv66) — KEEP_BOTH, xem M20.

<a id="m23"></a>

## M23 · PowerSync, Remote Config, lưu trữ cũ

**NEED_REVIEW** — Quyết định giữ PowerSync/Firebase theo chức năng còn cam kết. Storage và config cục bộ thuộc thiết bị. Gỡ adapter có thể làm mất hàng đợi offline hoặc phiên cũ.

<a id="nv01"></a>

### NV01 · Offline và replay — KEEP_FE

- **Hiện tại.** PowerSync gửi CRUD theo thứ tự và complete transaction sau xử lý. Flutter hiện có cache đọc và gọi HTTP trực tiếp.
- **Trách nhiệm đích và lý do.** Hàng đợi ghi bền và trạng thái chờ đồng bộ thuộc thiết bị. Go xác nhận mỗi mutation và khử gửi lại.
- **API.** Đề xuất bổ sung khóa idempotency cho các API ghi nếu giữ offline.
- **Phụ thuộc.** SQLite/PowerSync, PostgREST cũ, repository Flutter. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. So một lần ghi offline, mở lại rồi online trên hai phiên bản có dữ liệu thử. Kiểm số lần ghi và xử lý lỗi fatal so với lỗi có thể retry.
- **Vị trí.** [powersync_repository.dart:144](../legacy_docs/legacy_packages/powersync_repository/lib/src/powersync_repository.dart#L144) `SupabaseConnector.uploadData` · [go_database_client.dart:129](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L129) `GoDatabaseClient._fetchProfileCached`

<a id="nv02"></a>

### NV02 · Remote Config — NEED_REVIEW

- **Hiện tại.** Gói Firebase cũ fetch/activate, đọc bool/string và phát cập nhật. Entry hiện tại không đăng ký nguồn flag từ xa.
- **Trách nhiệm đích và lý do.** Xác nhận còn consumer của flag. Nếu giữ, FE kích hoạt và cache, nguồn cấu hình cấp phiên bản.
- **API.** Chưa cần mở API flag trước khi có danh sách khóa đang dùng.
- **Phụ thuộc.** Firebase Remote Config, cấu hình Flutter. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ mã cho tới khi xác định được consumer, phạm vi sản phẩm và dữ liệu cần bảo toàn. Truy enum/key và subscriber cũ. Đổi một flag thử, so hành vi trước/sau activate.
- **Vị trí.** [firebase_remote_config_repository.dart:82](../legacy_docs/legacy_packages/firebase_remote_config_repository/lib/src/firebase_remote_config_repository.dart#L82) `FirebaseRemoteConfigRepository._initializeRemoteConfig` · [main_development.dart:13](../frontend/mobile_app/lib/main_development.dart#L13) `main`

<a id="nv03"></a>

### NV03 · Kho lưu phiên trên thiết bị — KEEP_FE

- **Hiện tại.** Có implementation secure storage cũ. Entry mới lưu cặp token trong SharedPreferences. Thiếu entry gốc chứng minh adapter nào đã được chọn.
- **Trách nhiệm đích và lý do.** Lưu, đọc và xóa token trên thiết bị thuộc adapter phiên. Go chỉ quản lý tính hợp lệ của phiên.
- **API.** Dùng POST /auth/refresh và /auth/logout.
- **Phụ thuộc.** Storage, token_storage, vòng đời phiên. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Lấy composition root và manifest của đúng flavor cũ, đối chiếu đường đọc/ghi khi login và logout.
- **Vị trí.** [secure_storage.dart:27](../legacy_docs/legacy_packages/secure_storage/lib/src/secure_storage.dart#L27) `SecureStorage.read` · [main_development.dart:18](../frontend/mobile_app/lib/main_development.dart#L18) `main`

<a id="nv04"></a>

### NV04 · Cấu hình các flavor — KEEP_FE

- **Hiện tại.** Connector lưu lại gọi các khóa Supabase/PowerSync. Enum env đi kèm không còn đủ các khóa này. Client hiện dùng API_BASE_URL.
- **Trách nhiệm đích và lý do.** Chọn API_BASE_URL theo flavor thuộc build Flutter. URL nội bộ giữa các service thuộc cấu hình triển khai.
- **API.** Không cần API.
- **Phụ thuộc.** env, auth, DB, build Flutter. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Đối chiếu tên khóa trong manifest build và entry của cùng commit, không xuất giá trị.
- **Vị trí.** [powersync_repository.dart:253](../legacy_docs/legacy_packages/powersync_repository/lib/src/powersync_repository.dart#L253) `PowerSyncRepository._loadSupabase` · [go_api_client.dart:53](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L53) `GoApiClient._defaultBaseUrl` · [env.dart:3](../legacy_docs/legacy_packages/env/lib/src/env.dart#L3)

<a id="m24"></a>

## M24 · Các đối tượng SQL ngoài luồng đã nối

**NEED_REVIEW** — Xác minh bảng và consumer thực tế với chủ dữ liệu trước quyết định giữ hoặc bỏ. Job bên ngoài có thể còn dùng bảng.

- [NV28 · Poll, Q&A, countdown](#nv28) — NEED_REVIEW, xem M10.

- [NV54 · Lưu bằng chứng kiểm duyệt theo tệp](#nv54) — COMPLETE_BE, xem M17.

- [NV61 · Job dọn story hết hạn](#nv61) — NEED_REVIEW, xem M10.

- [NV62 · Bảng SQL có DDL nhưng thiếu đường ghi/đọc](#nv62) — NEED_REVIEW, xem M19.

<a id="m25"></a>

## M25 · Báo hiệu cuộc gọi và chế độ tự biến mất

**KEEP_BOTH** — Client điều khiển thiết bị, Chat xác nhận trạng thái dùng chung và áp thời hạn. Hai thiết bị có thể thấy khác trạng thái cuộc gọi hoặc tin hết hạn.

<a id="nv40"></a>

### NV40 · Cuộc gọi và nhật ký cuộc gọi — COMPLETE_BE

- **Hiện tại.** Flutter gửi tín hiệu mời/nhận/ngắt và hiển thị trạng thái. Mã Go chuyển tiếp tới thành viên. Chưa nối được luồng âm thanh/hình ảnh trực tiếp, ghi calls hay lưu missed. DDL calls thuộc proposal.
- **Trách nhiệm đích và lý do.** Client giữ mic/camera và media session. Chat xác nhận quyền, call ID và vòng đời bền vững nếu chốt tính năng gọi.
- **API.** Tái sử dụng call_signal và POST call trong conversation. Đề xuất API call history.
- **Phụ thuộc.** Chat Hub, hai Flutter, calls, media transport. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Dùng hai thiết bị thử để tách việc nhận tín hiệu khỏi việc nhận media. Kiểm history sau accept, reject và hết thời gian.
- **Vị trí.** [database_schema_master.sql:393](../legacy_docs/database_schema_master.sql#L393) `public.calls` · [chat_service.go:458](../backend/services/chat/internal/service/chat_service.go#L458) `ChatService.BroadcastCallSignal` · [chat_page.dart:105](../frontend/mobile_app/lib/chats/chat/view/chat_page.dart#L105) `_ChatViewState._setupCallingChannel` · [chats_page.dart:244](../frontend/web_app/lib/src/chats/view/chats_page.dart#L244) `_ChatsPageState._setupWebCallingChannel`

<a id="nv41"></a>

### NV41 · Chế độ tin tự biến mất — MOVE_TO_BE

- **Hiện tại.** Mobile bật trạng thái và đổi giao diện. CreateMessage không gán TTL, ListMessages chưa xử lý expires_at. Bản thiết kế cũ có cờ và thời hạn, chưa có bằng chứng release.
- **Trách nhiệm đích và lý do.** Đưa quy tắc tự hủy, thời hạn và lọc tin hết hạn xuống Chat. Flutter giữ cử chỉ và giao diện bật chế độ.
- **API.** Đề xuất cập nhật vanish trên conversation và trả expires_at trong message.
- **Phụ thuộc.** Mobile ChatPage, messages, clock/expiry, Web. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Chỉ bỏ nhánh hiện tại khi contract thay thế hoạt động trên các client liên quan, dữ liệu cũ đọc được và ca sau đạt. Bật chế độ, gửi một tin, mở từ thiết bị khác và tải lại lịch sử sau hạn trên fixture có đồng hồ kiểm soát.
- **Vị trí.** [database_schema_master.sql:383](../legacy_docs/database_schema_master.sql#L383) `public.conversations` · [chat_page.dart:378](../frontend/mobile_app/lib/chats/chat/view/chat_page.dart#L378) `_ChatViewState._isVanishMode` · [chat_repo.go:308](../backend/services/chat/internal/repository/chat_repo.go#L308) `ChatRepository.CreateMessage` · [chat_repo.go:363](../backend/services/chat/internal/repository/chat_repo.go#L363) `ChatRepository.ListMessages`

<a id="m26"></a>

## M26 · Chọn, biên tập media và trạng thái trên thiết bị

**KEEP_FE** — Picker, editor, nén, render và draft phụ thuộc thiết bị. Gián đoạn publish có thể để lại upload hoặc mất draft.

- [NV67 · Chuẩn hóa URL media khi ghi](#nv67) — REMOVE_DUPLICATE, xem M20.

- [NV68 · Suy kiểu ảnh/video cho từng mục album](#nv68) — REPLACE_WITH_API, xem M7.

<a id="nv69"></a>

### NV69 · Chọn media, tạo thumbnail, biên tập story và lưu draft — KEEP_FE

- **Hiện tại.** Picker giới hạn số mục, Mobile nén và tạo thumbnail trước upload. Editor xuất ảnh/draft cục bộ. Chưa có editor bản trước migration để so. Upload và publish là hai thao tác độc lập.
- **Trách nhiệm đích và lý do.** Picker, nén, thumbnail, canvas, quyền ảnh và draft cục bộ thuộc thiết bị. Go chịu kết quả publish.
- **API.** POST /storage/upload rồi POST /posts hoặc /stories.
- **Phụ thuộc.** Picker, StoriesEditor, file thiết bị, Gateway, Post. Rủi ro cụ thể cần kiểm bằng ca dưới đây.
- **Trước khi bỏ mã cũ.** Giữ phần thực thi hiện tại. Nếu đổi adapter, nghiệm thu theo ca dưới đây. Mở lại draft, thử bài nhiều mục và gián đoạn giữa upload/publish trên dữ liệu thử. So bản cũ nếu lấy được cùng editor.
- **Vị trí.** [gallery_media_picker_controller.dart:102](../frontend/mobile_app/packages/gallery_media_picker/lib/src/presentation/pages/gallery_media_picker_controller.dart#L102) `GalleryMediaPickerController.pickEntity` · [feed_page_controller.dart:56](../frontend/mobile_app/lib/feed/widgets/feed_page_controller.dart#L56) `FeedPageController.processPostMedia` · [main_view.dart:180](../frontend/mobile_app/packages/stories_editor/lib/src/presentation/main_view/main_view.dart#L180) `_MainViewState.build` · [create_stories_bloc.dart:44](../frontend/mobile_app/lib/stories/bloc/create_stories_bloc.dart#L44) `CreateStoriesBloc._onStoryCreateRequested`
