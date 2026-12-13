# Kiến trúc Instagram Clone và kiểm duyệt AI

**Kết luận từ workspace.** Ba giao diện dùng chung một gateway HTTP. Bốn dịch vụ nghiệp vụ Go dùng chung PostgreSQL, trong đó Post và Admin gọi Python qua HTTP để chấm nội dung. Bản cũ còn mã xác thực Supabase, đồng bộ PowerSync, tích hợp Firebase, hai worker Python và SQL phân quyền. Các bằng chứng này đủ để phục dựng từng luật, nhưng thiếu một bản ứng dụng cũ có thể chạy trọn luồng.

**Cách đọc.** “Mã” là nhánh thực thi đọc được, “cấu hình” là cách nối được khai báo, “tài liệu” là mô tả của tác giả, “suy luận tĩnh” là hệ quả khi ghép các nguồn. Việc tìm được handler và SQL xác nhận triển khai phía dịch vụ. Khả năng khởi động, trạng thái volume, dữ liệu và tỉ lệ chính xác thực nghiệm chưa được kiểm chứng trong đợt này. Mọi đường dẫn tính từ gốc workspace. Xem [nghiệp vụ](BUSINESS_LOGIC.md) và [phạm vi, tiến độ](MODULE_INVENTORY.md).

## Hệ thống trước migration

| Mắt xích | Có thể xác minh | Giới hạn |
|---|---|---|
| Flutter → Supabase Auth | `legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart:32` lấy user từ stream auth. Các dòng 42, 70, 105, 121, 152, 170, 191 triển khai mật khẩu, Google ID token, GitHub OAuth, đăng ký, khôi phục và đăng xuất. | Có adapter gọi SDK. Thiếu composition root cũ, cấu hình provider thực tế, mã cấp tài khoản phía Supabase. |
| Flutter → SQLite/PowerSync → PostgREST | `legacy_docs/legacy_packages/powersync_repository/lib/src/powersync_repository.dart:41` lấy credential từ phiên, :144 đọc transaction CRUD cục bộ, gửi các thao tác lên Supabase theo thứ tự rồi complete. :264 mở DB bằng shared.schema, :283 nối/ngắt theo sự kiện auth. | Không có server/rule đồng bộ của deployment. Enum `legacy_docs/legacy_packages/env/lib/src/env.dart:3` chỉ còn apiBaseUrl, trong khi connector còn tham chiếu khóa Supabase và PowerSync. Không thể khẳng định bộ backup tự chạy được. |
| DB → quyền người dùng | `legacy_docs/schema_extracted.txt:3` có profiles.id → auth.users. `legacy_docs/database_schema_master.sql:15` có helper SECURITY DEFINER dùng auth.uid(), :177 cấp GRANT, :191 trở đi có DDL RLS. `legacy_docs/database.spl:264` là bảng Markdown về policy và điều kiện. | Một số policy permissive trong bản liệt kê rộng hơn điều kiện trong master SQL. Không có dump policy đang có hiệu lực hoặc lịch sử áp dụng để chọn một phiên bản. |
| Worker → Supabase | `legacy_docs/legacy_ai/moderator.py:170` poll comments rồi ghi kết quả và có thể thêm report. `legacy_docs/legacy_ai/media_moderator.py:110` chấm từng media, upsert kết quả và cập nhật post/story. | Hai chương trình có vòng lặp thật. Thiếu bộ triển khai cũ đầy đủ, bao gồm helper extract_media_items mà worker import. Không thấy Compose hiện tại đăng ký chúng. |
| Thông báo và cấu hình | `legacy_docs/legacy_packages/firebase_notifications_client/lib/src/firebase_notifications_client.dart:18` nhận refresh token FCM, xin quyền và lấy token thiết bị. Remote Config khởi tạo/fetch/activate và nghe cập nhật ở `legacy_docs/legacy_packages/firebase_remote_config_repository/lib/src/firebase_remote_config_repository.dart:82`. | Phần gửi push từ máy chủ, danh sách feature flag đã triển khai và client web/admin cũ chưa khôi phục được. |
| Tài liệu đồ án | `legacy_docs/backup_docs/de_cuong_extracted.txt:23`, :41 và :61 mô tả Angular, Firebase, Supabase và hướng chuyển đổi. Tệp đề cương .docx ở gốc mô tả React và gRPC. | Đề cương, bản sao Word và kế hoạch không chứng minh một ứng dụng Angular hay kênh gRPC từng chạy. |

## Kiến trúc hiện tại và chiều phụ thuộc

~~~mermaid
flowchart LR
  M["Flutter Mobile"] --> D["GoDatabaseClient / GoAuthenticationClient"]
  W["Flutter Web"] --> D
  D --> C["GoApiClient"]
  C -->|HTTP JSON, multipart, WebSocket| G["Gateway :8000"]
  A["React Admin :3000"] -->|Vite hoặc Nginx /api| G
  G --> I["Identity :8001"]
  G --> P["Post :8002"]
  G --> H["Chat :8003 + Hub"]
  G --> S["Admin :8005"]
  G -->|proxy /api/v1/ai| AI["Flask / Gunicorn :5000"]
  P -->|predict, moderate-media| AI
  S -->|predict, moderate-media| AI
  I & P & H & S --> DB[(PostgreSQL)]
  G & I & H & S --> R[(Redis)]
  G -->|ghi, phục vụ /media| U[(backend/uploads)]
  P & S -->|xóa sau thao tác DB| U
  AI -->|đọc| U
~~~

| Thành phần gọi → đích | Điểm khởi chạy, giao thức và dữ liệu | Bằng chứng mã/cấu hình |
|---|---|---|
| Mobile → gói dùng chung | Ba entry development, staging, production gọi bootstrap, khởi tạo SharedPreferences, GoApiClient, auth, adapter DB và các repository. BLoC/Cubit giữ trạng thái màn hình, router điều hướng theo phiên. HydratedBloc lưu state ở thư mục tạm. | `frontend/mobile_app/lib/main_development.dart:18`, `frontend/mobile_app/lib/main_staging.dart:18`, `frontend/mobile_app/lib/main_production.dart:18`, `frontend/mobile_app/lib/bootstrap.dart:37`, `frontend/mobile_app/lib/app/routes/app_router.dart` |
| Web → gói của Mobile | main khởi tạo cùng GoApiClient, GoDatabaseClient, GoAuthenticationClient, các repository và GoRouter. Màn hình gọi repository. Byte ảnh, video/ghi âm hoặc file đi qua upload. | `frontend/web_app/pubspec.yaml` (path dependency), `frontend/web_app/lib/main.dart:32`, :106, `frontend/web_app/lib/src/chats/view/chats_page.dart:567` |
| Flutter → gateway | API_BASE_URL lúc biên dịch, mặc định Android emulator dùng 10.0.2.2, nền tảng khác dùng localhost, cổng 8000 và /api/v1. HTTP bearer, multipart, WS ở /ws/chat. Client dựng URL hiển thị từ /media. | `frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart:53`, :70, :122, :824 |
| Admin Dashboard → gateway | TypeScript/React → fetch qua VITE_API_URL (giá trị đường dẫn trong workspace là /api/v1). Dev proxy /api và /media, production build tĩnh rồi Nginx listen 3000, chuyển /api vào gateway. BrowserRouter có đăng nhập và bảy trang quản trị. | `frontend/admin_dashboard/src/main.tsx`, `frontend/admin_dashboard/src/App.tsx:137`, `frontend/admin_dashboard/src/services/apiClient.ts:180`, `frontend/admin_dashboard/vite.config.ts:9`, `frontend/admin_dashboard/nginx.conf:5`, `frontend/admin_dashboard/Dockerfile:16` |
| Gateway → dịch vụ | Gin + httputil reverse proxy HTTP. IDENTITY_SERVICE_URL nhận auth/users, POST_SERVICE_URL nhận posts/stories/notifications, CHAT_SERVICE_URL nhận chats/ws và share đã viết lại path, ADMIN_SERVICE_URL nhận reports/admin. AI_SERVICE_URL nhận đường dẫn sau khi bỏ prefix. | `backend/services/gateway/cmd/server/main.go:144`, :149, :159, :167, :174, :182, :217 |
| Identity → DB/Redis/core | main ghép AuthHandler → AuthService → IdentityRepository. Ghi users/profiles/refresh_tokens/subscriptions, đếm posts, ghi notifications. bcrypt/JWT từ core, Redis dùng cho thu hồi phiên. | `backend/services/identity/cmd/server/main.go:18`, `backend/services/identity/internal/database/db.go`, `backend/services/identity/internal/repository/identity_repo.go:46`, :197, :272, :333 |
| Post → DB/AI/đĩa | PostHandler → PostService → PostRepository. Feed nối profiles/subscriptions/likes/comments/saved_posts. Chấm ngay khi ghi, xóa file của bài/story khi xóa bản ghi. Đọc/đánh dấu notifications theo recipient. | `backend/services/post/cmd/server/main.go:40`, `backend/services/post/internal/service/post_service.go:35`, `backend/services/post/internal/repository/post_repo.go:146`, :596, :881 |
| Chat → DB/Hub | ChatHandler → ChatService → ChatRepository. Chia sẻ kiểm tra posts/profiles bằng SQL, tạo hoặc lấy hội thoại, ghi message, phát đến các user ID lấy từ participants. Hub giữ kết nối trong tiến trình. | `backend/services/chat/cmd/server/main.go:41`, `backend/services/chat/internal/service/chat_service.go:64`, :325, `backend/services/chat/internal/repository/chat_repo.go:273`, `backend/services/chat/internal/websocket/hub.go:37` |
| Admin → DB/Redis/AI/đĩa | AdminHandler → AdminService → AdminRepository. Dùng chung các bảng nghiệp vụ để thống kê, khóa tài khoản, duyệt/xóa nội dung và ghi audit. Batch gọi AI trực tiếp trong request. | `backend/services/admin/cmd/server/main.go:18`, `backend/services/admin/internal/service/admin_service.go:54`, :124, `backend/services/admin/internal/repository/admin_repo.go:467` |
| Python → model/media | Gunicorn tải api:app, Python nạp joblib khi import. Đọc thư mục upload chung, hoặc lấy URL qua HTTP(S) với kiểm tra địa chỉ. Flask trả JSON, Go quyết định ghi DB. | `ai_service/AIModel/Dockerfile:25`, `ai_service/AIModel/api.py:45`, `ai_service/AIModel/media_moderation.py:64`, :92, :385 |
| Các dịch vụ → core | go.work liên kết các module. config đọc biến môi trường, phân trang và khởi tạo pool. middleware xác thực/CORS/giới hạn, cache dùng Redis qua TCP, response + errcode định dạng kết quả. moderation chuẩn hóa media, tính kết luận và dọn file. | `backend/go.work`, `backend/core/config/config.go:32`, :54, `backend/core/cache/redis.go:40`, `backend/core/middleware/auth.go:22`, `backend/core/response/response.go:42`, `backend/core/errcode/errcode.go:43`, `backend/core/moderation/moderation.go:187`, `backend/core/moderation/media_cleanup.go:11` |

## Cấu hình vận hành và mức xác minh

- Compose khai báo chín container trên một mạng. PostgreSQL 16 và Redis 7 có volume riêng, publish 5432 và 6379. Gateway publish 8000, Admin Dashboard publish 3000. Bốn dịch vụ Go nghiệp vụ và Python expose cổng nội bộ. Hai ứng dụng Flutter chạy riêng. Post và Admin có quyền ghi thư mục upload, AI mount chỉ đọc. Xem `docker-compose.yml:20`, :42, :60, :83, :113, :144, :174, :210, :244.
- DB dùng POSTGRES_HOST/PORT/USER/PASSWORD/DB/SSLMODE, Redis dùng REDIS_HOST/PORT/PASSWORD, JWT dùng JWT_ACCESS_SECRET, JWT_REFRESH_SECRET, JWT_ACCESS_DURATION_MINUTES, JWT_REFRESH_DURATION_DAYS. Các service đọc biến môi trường qua config.GetEnv/GetEnvInt. Có tệp `backend/.env` và `backend/.env.example`. Compose khai báo biến theo container. Riêng Post khởi tạo Redis với host mặc định rỗng nhưng khối post_service ở dòng 113 không cấp REDIS_HOST. Gateway vẫn kiểm tra yêu cầu đi qua nó. Không suy rộng cấu hình này sang deployment khác.
- PostgreSQL dùng init SQL khi khởi tạo volume mới (`docker-compose.yml:31`). Goose là đường vận hành riêng qua `backend/Makefile:7`. Không có container chạy Goose, mã sqlc sinh ra, .proto hoặc lời gọi gRPC trong năm entry Go. `BACKEND_MIGRATION_PLAN.md:159` và :173 mô tả thêm Goose/sqlc/proto. Các repository thực tế viết SQL qua database/sql, các service chia sẻ bảng và khóa ngoại.
- **Hai xung đột đăng ký route cần phân biệt với logic handler.** Với Gin được chọn trong go.mod, gateway đăng ký POST /posts/:id/share trước Any /posts/*path (Any gồm POST). Chat đăng ký POST /messages/:message_id/read và POST /messages/:id/reactions, hai tên wildcard khác nhau cùng vị trí của cây POST. Cặp khai báo có thể làm Gin panic khi dựng router trước r.Run. Đây là kết luận tĩnh từ cấu trúc route và quy tắc kiểm tra wildcard của Gin, chưa quan sát log khởi động. Mọi đường nối qua hai router trong tài liệu là đường đã khai báo. `backend/services/gateway/cmd/server/main.go:149`, :159, `backend/services/chat/cmd/server/main.go:74`, :75.
- `test_e2e.py:55` mô tả health → hai user → follow/search → post, like, save, comment, story → chat, report, notification, refresh, metrics, share và leader. Quyền admin phụ thuộc biến môi trường. Hàm print_test ở :27 in kết quả, không gom lỗi thành exit code. Payload direct tại :175 không qua được kiểm tra loại hội thoại của ChatService. Chưa chạy script vì nó ghi dữ liệu và yêu cầu stack đang hoạt động. Các sơ đồ trong `SYSTEM_DESIGN_AND_OPERATIONS_MANUAL.md:82`–:214 là thiết kế, không phải kết quả chạy.

## PostgreSQL, migrations và ràng buộc

Hai nguồn hiện tại khai báo cùng 23 bảng với các định nghĩa cột, FK và unique tương ứng sau khi bỏ tiền tố public. Bốn tệp Goose lần lượt là `backend/migrations/00001_identity_schema.sql`, `00002_post_schema.sql`, `00003_chat_schema.sql`, `00004_admin_schema.sql` cùng thư mục. Bảng dưới chỉ dòng CREATE trong `database_schema_complete.sql` rồi đến số migration và dòng CREATE. Mỗi bảng có PK id. C là ON DELETE CASCADE, N là SET NULL. Các quan hệ đa hình có thêm kiểm tra ở ứng dụng.

| Bảng | SQL gốc / Goose | Quan hệ, ràng buộc đáng chú ý | Module truy cập thực tế |
|---|---|---|---|
| `users` | 61 / 00001:17 | — · UNIQUE email | Identity tạo/xác thực, Admin khóa và thu hồi phiên. |
| `profiles` | 72 / 00001:28 | id→users (C) · UNIQUE email / username | Identity tạo/sửa/tìm, Post và Chat đọc tác giả/thành viên, Admin đọc/khóa. |
| `refresh_tokens` | 87 / 00001:43 | user_id→users (C) · UNIQUE token | Identity ghi hash, khóa hàng, xoay/thu hồi; Admin thu hồi theo user. |
| `subscriptions` | 97 / 00001:53 | subscriber_id→profiles (C), subscribed_to_id→profiles (C) · UNIQUE subscriber_id, subscribed_to_id | Identity ghi quan hệ; Post chọn feed, story và liker trong followings. |
| `posts` | 110 / 00002:14 | user_id→profiles (C) | Post ghi/sửa/xóa/đọc; Chat kiểm share, Identity đếm, Admin duyệt/xóa. |
| `videos` | 126 / 00002:30 | owner_id→profiles (C), post_id→posts (C) | Có schema metadata video; route đăng bài ghi posts.media. |
| `images` | 138 / 00002:42 | owner_id→profiles (C), post_id→posts (C) | Có schema metadata ảnh; route upload ghi file, post ghi posts.media. |
| `comments` | 148 / 00002:52 | post_id→posts (C), user_id→profiles (C), replied_to_comment_id→comments (C) | Post ghi/đọc reply/xóa; Admin đọc, duyệt, xóa; post đếm. |
| `likes` | 164 / 00002:68 | user_id→profiles (C), post_id→posts (C), comment_id→comments (C) · UNIQUE user_id, post_id / user_id, comment_id | Post toggle theo post_id và đếm; nhánh comment_id chưa có route. |
| `saved_posts` | 175 / 00002:79 | user_id→profiles (C), post_id→posts (C) · UNIQUE user_id, post_id | Post toggle và đọc theo caller. |
| `stories` | 188 / 00002:88 | user_id→profiles (C) | Post tạo, lọc hạn, archive, xóa; Admin rà soát/xóa. |
| `story_views` | 205 / 00002:105 | story_id→stories (C), viewer_id→profiles (C) · UNIQUE story_id, viewer_id | Post ghi một lượt duy nhất, tính số lượt và is_seen. |
| `story_interactions` | 214 / 00002:114 | story_id→stories (C), user_id→profiles (C) · UNIQUE story_id, user_id, widget_type | Có DDL poll/qa/countdown; chưa thấy truy vấn Go. |
| `conversations` | 229 / 00003:26 | leader_id→profiles (N) | Chat tạo, đổi tên/avatar/leader, cập nhật updated_at khi gửi. |
| `participants` | 241 / 00003:38 | conversation_id→conversations (C), user_id→profiles (C), last_read_message_id→messages (N, ALTER :276) · UNIQUE conversation_id, user_id | Chat thêm/bỏ, nickname, last_read_message_id, kiểm membership và danh sách ID để phát. |
| `messages` | 252 / 00003:49 | conversation_id→conversations (C), from_id→profiles (C), reply_message_id→messages (N), shared_post_id→posts (N) | Chat ghi/đọc/sửa/xóa mềm/tìm; reply tự tham chiếu và share liên kết post. |
| `message_reactions` | 281 / 00003:78 | message_id→messages (C), user_id→profiles (C) · UNIQUE message_id, user_id | Chat upsert emoji, xóa theo user, gộp khi đọc lịch sử. |
| `attachments` | 291 / 00003:88 | message_id→messages (C) | Có DDL metadata chi tiết; Chat ghi attachment URL vào messages.reply_message_attachment_url. |
| `calls` | 308 / 00003:105 | conversation_id→conversations (C), caller_id→profiles (C), receiver_id→profiles (C) | Có DDL lịch sử; báo hiệu Chat chỉ phát sự kiện. |
| `reports` | 325 / 00004:18 | reporter_id→profiles (N) | Admin tạo/đọc/resolve; target_type + target_id đa hình, không có FK theo target. |
| `media_moderation_results` | 338 / 00002:125 | post_id→posts (C), story_id→stories (C) · UNIQUE target_type, target_id, media_url | Worker media cũ có upsert; Post/Admin hiện ghi lại kết quả trên đối tượng. |
| `notifications` | 357 / 00004:31 | recipient_id→users (C), sender_id→users (N) | Identity ghi follow; Post ghi like/comment, đọc và đánh dấu theo recipient. |
| `moderation_logs` | 371 / 00004:45 | moderator_id→users (N) | Admin ghi thao tác kiểm duyệt. LogModeration bỏ qua lỗi INSERT. |

- DB hiện tại định nghĩa user/admin/moderator, trạng thái kiểm duyệt pending/approved/manual_review/blocked, loại và trạng thái report. FK replies xóa theo comment cha, còn reply tin nhắn và shared_post_id giữ tin gốc với FK rỗng khi đối tượng liên quan bị xóa. Unique của likes áp dụng riêng hai cặp, không có CHECK đúng một trong post_id/comment_id. DDL story mặc định một ngày, ứng dụng cũng gửi expires_at. Các chỉ mục cho tác giả, feed, ngày tạo/hết hạn, target, recipient và trạng thái ở `database_schema_complete.sql` ngay sau bảng moderation_logs.
- Helper `is_conversation_participant(uuid,uuid)` ở SQL gốc :444 và Goose 00003:128 nhận user tường minh. ChatRepository.IsParticipant (:451) chạy SELECT EXISTS riêng. Bản Supabase dùng function một đối số, SECURITY DEFINER và auth.uid() (master:15). DDL hiện tại không tạo RLS/policy. Quyền trong ứng dụng đi qua JWT/SQL của handler, service và repository.
- Trigger BEFORE UPDATE của users, profiles, posts, conversations, messages gọi update_updated_at_column() (SQL gốc :457–469); Goose dùng set_updated_at() trong 00001, trigger tại 00001:71, 00002:163, 00003:141. Đây là trigger thời gian, không tìm được trigger tự ghi notification, chạy AI hoặc dọn story. Hai nguồn đều có ALTER thêm FK last_read_message_id. Tệp init và migration là hai cách tạo schema riêng, không có bằng chứng máy đang chạy đã áp dụng cả hai.
- RLS legacy dạng DDL tại `legacy_docs/database_schema_master.sql`: conversations :193–205 (đọc/sửa theo membership, insert nếu authenticated); participants :211–231 (đọc theo membership, insert authenticated, delete mình hoặc leader); messages :237–246 (đọc theo membership, ghi từ chính mình). Comments :253–272 và stories :277–296 cho đọc rộng, sửa/xóa theo chủ. Story views :301–326 có quyền riêng của viewer và tác giả. Reactions :339–375 đọc/insert theo membership, update/delete theo owner. Calls :415–433 xét caller/receiver/thành viên; story_interactions :454–467 cho đọc anon/authenticated và ghi/sửa theo user hiện tại.
- Bản mô tả `legacy_docs/database.spl:270`–:404 còn liệt kê profiles, posts, images, videos, likes, subscriptions, attachments với các biểu thức USING/WITH CHECK. Ví dụ policy mô tả update moderation của comments cho anon và authenticated dùng true (:311), policy SELECT messages cũng có true (:348) cùng policy kiểm membership (:352). Nhiều policy permissive tồn tại đồng thời có thể mở rộng tập hàng. Master chỉ DROP các tên cụ thể. Không thể tái dựng quyền hiệu lực tại thời điểm migration từ tên policy.
- Ranh giới transaction quan trọng: Identity tạo user+profile (:46) rồi lưu refresh riêng (:175); xoay refresh khóa FOR UPDATE (:197). Post toggle like kèm notification và đếm (:198), comment kèm notification (:262), toggle save (:769). Identity follow ghi notification qua lệnh DB riêng (:272). Chat tạo conversation và participants (:77), message và cập nhật thời điểm hội thoại (:273), thêm/bỏ nhóm (:492/:519). Admin khóa user/profile/thu hồi refresh (:242) và xử lý report (:467). Audit, dọn file, ghi blacklist và broadcast có thể xảy ra sau commit; một response thành công không xác nhận mọi tác động phụ.

## Phiên, phân quyền và realtime

- Register/Login phát JWT HS256, jti riêng, user_id, email, role, sub, iat, nbf, exp. Access và refresh dùng khóa và TTL riêng; mặc định 15 phút / 7 ngày trong main. Parse kiểm họ chữ ký HMAC và claims thời gian. Mật khẩu bcrypt; refresh lưu SHA-256. RotateRefreshToken xác minh hash chưa revoke/chưa hết hạn, khóa hàng, đối chiếu user, kiểm profile khóa và ghi token mới trong cùng transaction. Logout yêu cầu bearer và refresh trong JSON; blacklist access TTL cố định 15 phút. Redis lỗi không chặn middleware thu hồi; việc kiểm chữ ký vẫn do middleware auth thực hiện. `backend/core/token/jwt.go:44`, :98, :121, `backend/core/cache/redis.go:187`, `backend/services/identity/internal/repository/identity_repo.go:175`, :197, `backend/services/identity/internal/handler/auth_handler.go:133`, `backend/core/middleware/ratelimit.go:80`.
- AuthMiddleware đưa claims vào Gin context. OptionalAuth bỏ qua bearer vắng/sai, cho phép đọc như khách nếu route cho phép. /users/me yêu cầu danh tính ngay trong handler. RequireAdmin chấp nhận cả admin và moderator. Gateway và Admin đều kiểm tra role cho /admin; POST reports cho người dùng đăng nhập. CORS phản chiếu Origin, bật credentials nếu có Origin, xử lý OPTIONS. Rate limit chung 300/60 giây/IP, nhánh auth thêm 30/60 giây/IP, vượt ngưỡng trả 429. Redis lỗi dùng bộ đếm riêng của tiến trình. `backend/core/middleware/auth.go:22`, :60, :79, :113, `backend/core/middleware/ratelimit.go:23`, `backend/services/gateway/cmd/server/main.go:41`, :144.
- Flutter phục hồi JSON access/refresh hoặc thử chuỗi cũ như access, GET /users/me. Lỗi auth xóa token, lỗi mạng giữ bản lưu. Request JSON và upload thử lại một lần sau HTTP 401. Dashboard lưu token/refresh/user trong localStorage, dùng chung promise refresh cho các fetch đồng thời. ProtectedLayout gọi stats để kiểm quyền; lỗi khi kiểm này cũng xóa phiên local. Logout Dashboard gọi backend trước khi dọn local. `frontend/mobile_app/packages/authentication_client/go_authentication_client/lib/src/go_authentication_client.dart:16`, :30, :146, `frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart:196`, :802, :862, `frontend/admin_dashboard/src/services/apiClient.ts:138`, `frontend/admin_dashboard/src/App.tsx:26`, `frontend/admin_dashboard/src/components/Layout.tsx:201`.
- **WebSocket có hai điều kiện để nhận dữ liệu**. ChatHandler xác thực query token, kiểm Redis, upgrade rồi đăng ký user vào Hub. Các thao tác chat sau đó tìm participants trong DB và gửi cho user đang online. Hub giữ một socket/user/tiến trình, kết nối mới thay socket cũ. Buffer đầy bỏ qua bản tin, không có replay/Redis pub-sub. ReadPump/WritePump dùng pong và ping để phát hiện ngắt. Lệnh typing/call từ socket hoặc REST kiểm membership của người gửi. Không thấy kiểm lại TTL/blacklist định kỳ cho kết nối đã mở. `backend/services/chat/internal/handler/chat_handler.go:508`, `backend/services/chat/internal/websocket/hub.go:37`, :63, :104, :151, `backend/services/chat/internal/service/chat_service.go:458`, :477.
- Server phát new_message/message_updated (message), message_deleted (conversation_id/message_id), message_reaction/message_reaction_removed, read_receipt, leader_updated, user_typing và call_signal. Adapter Flutter lắng nghe new_message, message_deleted, message_updated, user_typing, call_signal, phân phối qua cache/callback/kênh hội thoại. Không thấy nhánh nhận bốn loại reaction, read_receipt và leader_updated trong listener này. Dữ liệu reaction vẫn có thể lấy từ lịch sử HTTP. setTokens mở socket khi khôi phục phiên; login/register/refresh gọi _saveTokensFromResponse, hàm này không gọi connectWebSocket. onDone/onError cũng không tự nối lại. Vì vậy luồng đăng nhập mới có thể gửi/đọc HTTP mà chưa nhận sự kiện. `frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart:104`, :122, :269, :281, :814, :905, `frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart:24`.

## Tác vụ nền, AI và hệ thống ngoài

| Tác vụ/điểm kích hoạt | Đọc → ghi hoặc phản hồi | Khi lỗi và giới hạn xác minh |
|---|---|---|
| Legacy worker comment, run_moderator | `legacy_docs/legacy_ai/moderator.py:170` lấy tối đa 20 comments có is_blocked NULL hoặc status pending, chấm 6 nhãn, ghi cờ/điểm/nhãn/trạng thái/lý do/thời điểm; thiếu cột có nhánh ghi tối giản. blocked/manual_review tạo reports.pending nếu chưa có report cùng target. | Ngủ 2 giây, lỗi vòng lặp ngủ 5 giây. Workspace đặt model hiện tại ở AIModel, worker tìm joblib cạnh tệp legacy. SUPABASE_URL, SUPABASE_KEY hoặc SUPABASE_SERVICE_ROLE_KEY dùng khi cấu hình có mặt. |
| Legacy worker media, run_media_moderator | `legacy_docs/legacy_ai/media_moderator.py:12`, :110, :142, :153 đọc tối đa 20 từng bảng posts/stories có status NULL/pending, chấm và upsert theo target_type/target_id/media_url, rồi ghi kết quả tổng hợp. | Ngủ 5 giây, lỗi ngủ 8 giây. Bản lưu đặt supabase_client=None và import extract_media_items chưa tìm thấy. Đã xác minh thuật toán trong thân hàm, chưa xác minh worker từng chạy thành công từ bản lưu này. |
| Go Post gọi AI đồng bộ | `backend/services/post/internal/service/post_service.go:28`, :35, :88, :126, :242. POST /predict nhận comment, /moderate-media nhận media_url/media_type; chấm trước insert/update. Go dùng hạn 5 giây mỗi request; Admin dùng 10 giây. Text/media rỗng có nhánh approved, lỗi mạng/HTTP/JSON → manual_review, điểm 50, Reachable=false. Aggregate ưu tiên blocked hoặc max điểm ≥80, sau đó manual_review hoặc ≥45. | blocked vẫn ghi bản ghi rồi trả lỗi AI. manual_review không tự đặt is_blocked và các query feed lọc is_blocked. Không thấy Post tự tạo report hay lưu raw_result từng media. `backend/core/moderation/moderation.go:64`, :134, :187, :323. |
| Admin bấm batch | Ba route POST batch trong admin main.go:68, :76, :81 gọi AdminService.BatchModerate* xử lý tối đa 100 pending/manual_review, cũ trước, cập nhật từng dòng. | Bỏ qua dòng khi AI không reachable hoặc ghi lỗi. total_processed lấy len(pending), số approved/blocked/review đếm thành công. Không thấy lịch cron hoặc hàng đợi retry độc lập; có thể chạy lại từ dashboard. |
| Dọn story | Feed lọc expires_at, archive đọc story hết hạn. `backend/services/post/internal/repository/post_repo.go:938` còn hàm CleanupExpiredStories(olderThanHours) dùng DELETE. | Pha 25 mô tả lịch chạy mỗi giờ. Pha 60 ghi đã gỡ cron xóa cứng sau 48 giờ để giữ archive, phù hợp với việc không tìm thấy caller trong Post Service. Khi chủ xóa story, DeleteStory dọn tệp riêng. [Pha 25](../BACKEND_MIGRATION_PLAN.md#L645) · [Pha 60](../BACKEND_MIGRATION_PLAN.md#L996) |
| Tác vụ hạ tầng | RateLimitMiddleware khởi tạo goroutine dọn bộ đếm local mỗi phút. Chat main.go:41 chạy Hub.Run; mỗi WS có hai pump. Compose dùng healthcheck cho DB/Redis/AI. | Hub trong RAM, mất kết nối thì xóa client. Healthcheck, ping/pong và bộ đếm rate limit không làm công việc kiểm duyệt. |
| Train ngoại tuyến | `ai_service/AIModel/trainModel.py:46` đọc translated_toxic_comment.csv, xử lý văn bản trống, bỏ dòng thiếu nhãn, chia 80/20 với random_state=42, TF-IDF ngram 1–2/tối đa 5000, OneVsRestClassifier(MultinomialNB). Ghi joblib, model_metrics.json, classification_report.txt. | Không thấy Compose gọi train. Có CSV và joblib; thiếu hai đầu ra đánh giá. Không suy ra chất lượng thực nghiệm từ số hiển thị sẵn. |
| Suy luận Python | `ai_service/AIModel/api.py:48`, :69, :94, :101 dùng 6 nhãn và xác suất lớn nhất ×100. Có nhãn dương hoặc ≥80 → blocked, ≥45 → manual_review. Chuỗi trắng trả approved; không đúng kiểu/JSON trả 400; lỗi dự đoán trả 500. | Không nạp được model thì dừng module. /metrics ưu tiên JSON đánh giá, khi thiếu/lỗi trả các số mặc định (:162–198). /health chỉ trả trạng thái tiến trình (:206). |
| Ảnh và video | `ai_service/AIModel/media_moderation.py:64`, :139, :194, :247, :298, :334, :385. Đọc /media từ mount hoặc dùng GATEWAY_INTERNAL_URL. HTTP(S) ngoài qua kiểm host/IP; điểm lấy từ từ khóa URL, MIME, NudeNet hoặc ước lượng vùng da. Video lấy tối đa 8 khung hình đại diện, ưu tiên điểm cao nhất, có fallback first_frame_url khi được cấp. | Giới hạn tải tạm ảnh 12 MiB/video 120 MiB; dọn tệp tạm. Thiếu khung hình/ngoại lệ mô hình đưa điểm tối thiểu 45. MEDIA_MODERATION_ENABLE_NUDENET bật/tắt detector; lỗi nội bộ Python trả kết quả manual_review khác với lỗi HTTP mà Go thấy là unreachable. |

## Danh mục API đã lần đến phần thực thi

Các bảng sau có **86 đăng ký** trong bốn dịch vụ nghiệp vụ, gồm cả alias và handshake WS. Dòng route tính trong main.go của dịch vụ. F là dòng định nghĩa phương thức ở `frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart` dùng chung bởi Flutter; A là `frontend/admin_dashboard/src/services/apiClient.ts`. Đây là điểm nối ở tầng adapter. Màn hình thực sự gọi, những wrapper chưa có UI và khác biệt Mobile/Web được chỉ ra trong BUSINESS_LOGIC.md. Dấu * là trường bắt buộc khi bind. Các :id trong path là UUID trừ trường hợp users/me. Các mã lỗi phía dưới chưa bao gồm rate limit/thu hồi/JWT của middleware.

HTTP thành công Go thường là 200, JSON gồm code=20000, message và data. data lỗi nil được serialize theo tag của ResponseData. 20001 → 400 (binding, UUID, loại hoặc thao tác sai); 20002 → 429; 30001–30004 → 401 (token sai/hết hạn/thiếu hoặc sai thông tin đăng nhập); 30005–30006 → 403 (khóa/quyền); 40001–40005 → 404 (đối tượng tương ứng); 50001 → 409 (đã tồn tại); 50002/50003 → 400 (AI chặn); 90001 → 500 (lỗi nội bộ). C là nhánh chung respondChatError ở chat_handler.go:45, ánh xạ lỗi membership/leader/owner thành 403, thao tác sai 400, user/post/conversation thiếu thành 404, lỗi khác 500. Xem errcode.go:73.

| Điểm vào riêng tại gateway/AI | Request, phản hồi và điều kiện |
|---|---|
| GET /health | gateway main.go:46 trả status/gateway trực tiếp; test_e2e.py:61 gọi. |
| GET, HEAD /media/*filepath | Static tại gateway main.go:60, đọc file đã lưu, thiếu file → 404. URL được dùng trong các màn hình ảnh/video, không yêu cầu JWT ở route. |
| POST /api/v1/storage/upload | JWT; multipart file hoặc media, trả data.url/filename/size. Thiếu file, extension/size/MIME không hợp lệ → 400, lỗi lưu đĩa → 500. F:196, gateway main.go:69. |
| POST /api/v1/posts/:id/share | JWT; gateway main.go:149 đổi thành POST /api/v1/chats/share-post?post_id=... rồi giữ body. Flutter F:730; ChatHandler ưu tiên post_id trong JSON nếu có. |
| GET /api/v1/ai/health, GET /api/v1/ai/metrics | Gateway main.go:182 cho đọc công khai, bỏ prefix, Python trả JSON ngoài envelope Go. /health trả status, /metrics trả model, số mẫu, subset_accuracy, hamming_loss, jaccard_weighted và phân bố nhãn. Dashboard `frontend/admin_dashboard/src/services/aiModeration.ts:16`. |
| POST /api/v1/ai/predict | Gateway kiểm admin/moderator; nội bộ Post và Admin gọi trực tiếp POST /predict. JSON comment → predictions, labels, toxicity_score, moderation_status/reason. 400/500 như trên. Dashboard playground dùng aiModeration.ts:28. |
| POST /api/v1/ai/moderate-media | Qua gateway cần admin/moderator, Go gọi trực tiếp Python. JSON media_url bắt buộc, media_type, first_frame_url tùy chọn → is_safe, media_type, moderation_score/status/labels/reason, content_type, provider, raw_result. JSON/URL thiếu hoặc sai kiểu → 400. ai_service/AIModel/api.py:227. |

### identity

Đăng ký tại `backend/services/identity/cmd/server/main.go`. H = `backend/services/identity/internal/handler/auth_handler.go`, S = `backend/services/identity/internal/service/auth_service.go`, R = `backend/services/identity/internal/repository/identity_repo.go`. Các số sau tên hàm là dòng bắt đầu.

| Method và route | Quyền | Đầu vào ngoài path | data thành công | Mã lỗi handler | Dòng route · đường thực thi | Adapter gọi |
|---|---|---|---|---|---|---|
| POST `/api/v1/auth/register` | mở | JSON email*, password*, username*, full_name, avatar_url, push_token | AuthResponse | 20001, 50001, 90001 | 56 · H Register:53 → S Register:57 → R GetUserByEmail:102, UsernameExists:119, CreateUserWithProfile:46, SaveRefreshToken:175 | F:252 |
| POST `/api/v1/auth/login` | mở | JSON email*, password* | AuthResponse | 20001, 30004, 30005, 90001 | 57 · H Login:77 → S Login:103 → R GetUserByEmail:102, GetProfileByID:136, SaveRefreshToken:175 | F:273 + A:230 |
| POST `/api/v1/auth/refresh` | mở | JSON refresh_token* | AuthResponse | 20001, 30005, 40001, 30002, 90001 | 58 · H Refresh:101 → S Refresh:142 → R RotateRefreshToken:197 | F:802 + A:143 |
| POST `/api/v1/auth/logout` | JWT | JSON refresh_token* | logged_out | 20001 | 59 · H Logout:133 → S Logout:177 → R RevokeRefreshToken:183 | F:285 + A:235 |
| GET `/api/v1/users/search` | tùy chọn | ? q, limit, offset, exclude_ids, exclude_user_ids | items, count | 90001 | 65 · H SearchUsers:250 → S SearchUsers:272 → R SearchUsers:341 | F:330 |
| GET `/api/v1/users/suggested` | tùy chọn | ? limit, offset | items, count | 90001 | 66 · H GetSuggestedUsers:359 → S GetSuggestedUsers:288 → R GetSuggestedUsers:466 | F:360 |
| GET `/api/v1/users/:id` | tùy chọn | — | ProfileDetailResponse | 20001, 40001, 90001 | 67 · H GetProfile:152 → S GetProfile:181 → R GetProfileByID:136, GetFollowersCount:311, GetFollowingCount:322, GetPostsCount:333, IsFollowing:300 | F:297 |
| GET `/api/v1/users/:id/followers` | tùy chọn | ? limit, offset | items, count | 20001, 90001 | 68 · H GetFollowers:285 → S GetFollowers:276 → R GetFollowers:392 | F:346 |
| GET `/api/v1/users/:id/following` | tùy chọn | ? limit, offset | items, count | 20001, 90001 | 69 · H GetFollowing:311 → S GetFollowing:280 → R GetFollowing:425 | F:351 |
| PUT `/api/v1/users/me` | JWT | JSON username, full_name, bio, avatar_url, push_token | Profile | 20001, 50001, 90001 | 74 · H UpdateProfile:185 → S UpdateProfile:224 → R UsernameExistsExcluding:128, UpdateProfile:158 | F:309 |
| POST `/api/v1/users/:id/follow` | JWT | — | is_following, message | 20001, 40001, 90001 | 75 · H FollowToggle:211 → S FollowToggle:245 → R GetProfileByID:136, IsFollowing:300, UnfollowUser:292, FollowUser:272 | F:325 |
| DELETE `/api/v1/users/followers/:follower_id` | JWT | — | removed | 20001, 90001 | 76 · H RemoveFollower:337 → S RemoveFollower:284 → R RemoveFollower:458 | F:356 |

### post

Đăng ký tại `backend/services/post/cmd/server/main.go`. H = `backend/services/post/internal/handler/post_handler.go`, S = `backend/services/post/internal/service/post_service.go`, R = `backend/services/post/internal/repository/post_repo.go`. Các số sau tên hàm là dòng bắt đầu.

| Method và route | Quyền | Đầu vào ngoài path | data thành công | Mã lỗi handler | Dòng route · đường thực thi | Adapter gọi |
|---|---|---|---|---|---|---|
| GET `/api/v1/posts/feed` | tùy chọn | ? only_reels, limit, offset | items, count, has_more | 90001 | 55 · H ListFeed:93 → S ListFeed:69 → R ListFeedPosts:146 | F:372 |
| GET `/api/v1/posts/recommended` | tùy chọn | ? limit, offset | items, count | 90001 | 56 · H ListRecommendedPosts:301 → S ListRecommendedPosts:217 → R ListRecommendedPosts:495 | F:384 |
| GET `/api/v1/posts/search` | tùy chọn | ? q, limit, offset | items, count | 90001 | 57 · H SearchPosts:536 → S SearchPosts:299 → R SearchPosts:725 | F:483 |
| GET `/api/v1/posts/user/:user_id` | tùy chọn | ? limit, offset | items, count | 20001, 90001 | 58 · H ListUserPosts:370 → S ListUserPosts:233 → R ListPostsByUserID:553 | F:389 |
| GET `/api/v1/posts/saved` | JWT | ? limit, offset | items, count | 90001 | 59 · H ListSavedPosts:583 → S ListSavedPosts:308 → R ListSavedPosts:821 | F:431 |
| GET `/api/v1/posts/:id` | tùy chọn | — | Post | 20001, 40002, 90001 | 60 · H GetPost:70 → S GetPost:58 → R GetPostByID:113 | F:414 |
| GET `/api/v1/posts/:id/likes` | tùy chọn | ? limit, offset | items, count | 20001, 90001 | 61 · H ListPostLikers:483 → S ListPostLikers:291 → R ListPostLikers:662 | F:436 |
| GET `/api/v1/posts/:id/likers-in-followings` | tùy chọn | ? limit, offset | items, count | 20001, 90001 | 62 · H ListPostLikersInFollowings:505 → S ListPostLikersInFollowings:295 → R ListPostLikersInFollowings:693 | F:441 |
| GET `/api/v1/posts/:id/comments` | tùy chọn | ? limit, offset | items, count | 20001, 90001 | 63 · H ListComments:179 → S ListComments:112 → R ListCommentsByPostID:330 | F:465 |
| GET `/api/v1/posts/comments/:comment_id/replies` | tùy chọn | ? limit, offset | items, count | 20001, 90001 | 64 · H ListCommentReplies:201 → S ListCommentReplies:119 → R ListRepliesByCommentID:361 | F:470 |
| POST `/api/v1/posts` | JWT | JSON caption, media* | Post | 20001, 50003, 90001 | 70 · H CreatePost:44 → S CreatePost:35 → R CreatePost:88, GetPostByID:113 | F:394 |
| PUT `/api/v1/posts/:id` | JWT | JSON caption* | Post | 20001, 50003, 30006, 90001 | 71 · H UpdatePost:420 → S UpdatePost:242 → R GetPostByID:113, UpdatePost:611 | F:404 |
| DELETE `/api/v1/posts/:id` | JWT | — | deleted | 20001, 30006, 90001 | 72 · H DeletePost:394 → S DeletePost:238 → R DeletePost:596 | F:410 |
| POST `/api/v1/posts/:id/like` | JWT | — | is_liked, likes_count | 20001, 40002, 90001 | 73 · H ToggleLike:112 → S ToggleLike:84 → R ToggleLike:198 | F:418 |
| POST `/api/v1/posts/:id/save` | JWT | — | is_saved | 20001, 40002, 90001 | 74 · H ToggleSavePost:554 → S ToggleSavePost:304 → R ToggleSavePost:769 | F:426 |
| POST `/api/v1/posts/:id/comments` | JWT | JSON content*, replied_to_comment_id | Comment | 20001, 50002, 40002, 90001 | 75 · H CreateComment:142 → S CreateComment:88 → R CreateComment:262 | F:446 |
| DELETE `/api/v1/posts/:id/comments/:comment_id` | JWT | — | deleted | 20001, 30006, 90001 | 76 · H DeleteComment:457 → S DeleteComment:287 → R DeleteComment:632 | F:475 |
| DELETE `/api/v1/posts/comments/:comment_id` | JWT | — | deleted | 20001, 30006, 90001 | 77 · H DeleteComment:457 → S DeleteComment:287 → R DeleteComment:632 | F:475 |
| GET `/api/v1/stories/feed` | JWT | ? grouped, user_id | items, count | 90001 | 84 · H ListStories:249 → S ListGroupedStories:160, ListStories:156 → R ListActiveStories:422 | F:506 |
| GET `/api/v1/stories/archived` | JWT | ? limit, offset | items, count | 90001 | 85 · H ListArchivedStories:281 → S ListArchivedStories:213 → R ListArchivedStories:461 | F:519 |
| POST `/api/v1/stories` | JWT | JSON content_type*, content_url*, duration | Story | 20001, 50003, 90001 | 86 · H CreateStory:223 → S CreateStory:126 → R CreateStory:395 | F:490 |
| POST `/api/v1/stories/:id/view` | JWT | — | viewed | 20001, 90001 | 87 · H RecordStoryView:317 → S RecordStoryView:225 → R RecordStoryView:542 | F:524 |
| DELETE `/api/v1/stories/:id` | JWT | — | deleted | 20001, 30006, 90001 | 88 · H DeleteStory:340 → S DeleteStory:229 → R DeleteStory:647 | F:502 |
| GET `/api/v1/notifications` | JWT | ? limit, offset | items, count, unread_count | 90001 | 94 · H ListNotifications:606 → S ListNotifications:313, GetUnreadNotificationsCount:325 → R ListNotifications:881, GetUnreadNotificationsCount:930 | F:783 |
| GET `/api/v1/notifications/unread-count` | JWT | — | unread_count | 90001 | 95 · H GetUnreadNotificationsCount:666 → S GetUnreadNotificationsCount:325 → R GetUnreadNotificationsCount:930 | F:788 |
| PUT `/api/v1/notifications/read-all` | JWT | — | all_marked_read | 90001 | 96 · H MarkAllNotificationsRead:651 → S MarkAllNotificationsRead:321 → R MarkAllNotificationsRead:923 | F:797 |
| PUT `/api/v1/notifications/:id/read` | JWT | — | marked_read | 20001, 90001 | 97 · H MarkNotificationRead:630 → S MarkNotificationRead:317 → R MarkNotificationRead:916 | F:793 |

### chat

Đăng ký tại `backend/services/chat/cmd/server/main.go`. H = `backend/services/chat/internal/handler/chat_handler.go`, S = `backend/services/chat/internal/service/chat_service.go`, R = `backend/services/chat/internal/repository/chat_repo.go`. Các số sau tên hàm là dòng bắt đầu.

| Method và route | Quyền | Đầu vào ngoài path | data thành công | Mã lỗi handler | Dòng route · đường thực thi | Adapter gọi |
|---|---|---|---|---|---|---|
| GET `/ws/chat` | JWT query | ? token | 101 → JSON sự kiện | HTTP 401/403 | 54 · H HandleWebSocket:508 → S BroadcastTyping:477, BroadcastCallSignal:458 → R IsParticipant:451, GetParticipantIDs:244 | F:122 |
| GET `/api/v1/chats/conversations` | JWT | ? limit, offset | Conversation[] | C | 59 · H ListConversations:123 → S ListConversations:60 → R ListConversations:159 | F:530 |
| POST `/api/v1/chats/conversations` | JWT | JSON type*, name, avatar_url, participant_ids* | Conversation | 20001, C | 60 · H CreateConversation:140 → S CreateConversation:38 → R CreateConversation:77 | F:535 |
| GET `/api/v1/chats/conversations/:id` | JWT | — | Conversation | 20001, C | 61 · H GetConversation:677 → S GetConversationByID:359 → R IsParticipant:451, GetConversationByID:559 | F:638 |
| PUT `/api/v1/chats/conversations/:id` | JWT | JSON name, avatar_url | updated | 20001, C | 62 · H UpdateConversation:305 → S UpdateConversation:196 → R IsParticipant:451, GetConversationByID:559, UpdateConversation:434 | F:599 |
| DELETE `/api/v1/chats/conversations/:id` | JWT | — | deleted | 20001, C | 63 · H DeleteConversation:278 → S DeleteConversation:185 → R IsParticipant:451, DeleteConversation:427 | F:585 |
| GET `/api/v1/chats/conversations/:id/messages` | JWT | ? limit, offset | Message[] | 20001, C | 64 · H ListMessages:162 → S ListMessages:94 → R IsParticipant:451, ListMessages:363 | F:549 |
| GET `/api/v1/chats/conversations/:id/messages/search` | JWT | ? q, limit, offset | Message[] | 20001, C | 65 · H SearchMessages:746 → S SearchMessages:410 → R IsParticipant:451, SearchMessages:601 | F:665 |
| GET `/api/v1/chats/conversations/:id/media` | JWT | ? type, limit, offset | Message[] | 20001, C | 66 · H GetChatMedia:767 → S GetChatMedia:421 → R IsParticipant:451, GetChatMedia:630 | F:678 |
| GET `/api/v1/chats/messages/:message_id` | JWT | — | Message | 20001, 30006, 40005 | 67 · H GetMessageByID:844 → S GetMessageByID:443 → R GetMessageByID:682, IsParticipant:451 | F:554 |
| POST `/api/v1/chats/conversations/:id/messages` | JWT | JSON content*, type, attachment_url, reply_message_id | Message | 20001, C | 68 · H SendMessage:187 → S SendMessage:64 → R IsParticipant:451, GetUsernameByID:264, CreateMessage:273, GetParticipantIDs:244 | F:559 |
| PUT `/api/v1/chats/conversations/:id/messages/:message_id` | JWT | JSON content* | Message | 20001, C | 69 · H EditMessage:696 → S EditMessage:370 → R EditMessage:574, GetParticipantIDs:244 | F:643 |
| PUT `/api/v1/chats/messages/:message_id` | JWT | JSON content* | Message | 20001, C | 70 · H EditMessage:696 → S EditMessage:370 → R EditMessage:574, GetParticipantIDs:244 | F:643 |
| DELETE `/api/v1/chats/conversations/:id/messages/:message_id` | JWT | — | deleted | 20001, C | 71 · H DeleteMessage:256 → S DeleteMessage:171 → R DeleteMessage:411, GetParticipantIDs:244 | F:577 |
| DELETE `/api/v1/chats/messages/:message_id` | JWT | — | deleted | 20001, C | 72 · H DeleteMessage:256 → S DeleteMessage:171 → R DeleteMessage:411, GetParticipantIDs:244 | F:577 |
| POST `/api/v1/chats/conversations/:id/read` | JWT | JSON message_id* | read | 20001, C | 73 · H MarkAsRead:337 → S UpdateLastRead:141 → R GetConversationIDByMessageID:445, IsParticipant:451, UpdateLastRead:403, GetParticipantIDs:244 | F:589 |
| POST `/api/v1/chats/messages/:message_id/read` | JWT | — | read | 20001, C | 74 · H MarkMessageRead:365 → S UpdateLastRead:141 → R GetConversationIDByMessageID:445, IsParticipant:451, UpdateLastRead:403, GetParticipantIDs:244 | F:589 |
| POST `/api/v1/chats/messages/:id/reactions` | JWT | JSON conversation_id, emoji* | reacted | 20001, C | 75 · H AddReaction:222 → S AddReaction:112 → R GetConversationIDByMessageID:445, IsParticipant:451, AddReaction:393, GetParticipantIDs:244 | F:606 |
| DELETE `/api/v1/chats/messages/:id/reactions` | JWT | ? conversation_id | removed | 20001, C | 76 · H RemoveReaction:722 → S RemoveReaction:383 → R GetConversationIDByMessageID:445, IsParticipant:451, RemoveReaction:593, GetParticipantIDs:244 | F:655 |
| GET `/api/v1/chats/conversations/:id/participants` | JWT | — | Participant[] | 20001, C | 77 · H ListParticipants:387 → S GetParticipants:220 → R IsParticipant:451, GetParticipants:462 | F:617 |
| POST `/api/v1/chats/conversations/:id/participants` | JWT | JSON user_ids* | added | 20001, C | 78 · H AddParticipants:410 → S AddParticipants:231 → R IsParticipant:451, GetConversationByID:559, AddParticipants:492 | F:622 |
| PUT `/api/v1/chats/conversations/:id/participants/:user_id/nickname` | JWT | JSON nickname | updated | 20001, C | 79 · H UpdateNickname:788 → S UpdateNickname:432 → R IsParticipant:451, UpdateNickname:667 | F:692 |
| DELETE `/api/v1/chats/conversations/:id/participants/:user_id` | JWT | — | removed | 20001, C | 80 · H RemoveParticipant:440 → S RemoveParticipant:255 → R IsParticipant:451, GetConversationLeaderID:548, RemoveParticipant:519 | F:628 |
| PUT `/api/v1/chats/conversations/:id/leader` | JWT | JSON leader_id* | updated, leader_id | 20001, C | 81 · H UpdateLeader:473 → S UpdateLeader:278 → R IsParticipant:451, GetConversationLeaderID:548, UpdateLeader:554, GetParticipantIDs:244 | F:632 |
| POST `/api/v1/chats/conversations/:id/typing` | JWT | JSON is_typing | status | 20001, C | 82 · H SetTyping:562 → S BroadcastTyping:477 → R IsParticipant:451, GetParticipantIDs:244 | F:749 |
| POST `/api/v1/chats/conversations/:id/call` | JWT | JSON signal_event*, payload | sent | 20001, C | 83 · H SendCallSignal:818 → S BroadcastCallSignal:458 → R IsParticipant:451, GetParticipantIDs:244 | F:704 |
| POST `/api/v1/chats/share-post` | JWT | JSON post_id, recipient_id, recipient_ids, message · ? post_id | conversation_id, message (+ results, count nếu nhiều người) | 20001, C | 84 · H SharePost:587 → S SharePost:325 → R IsPostShareable:698, IsUserActive:711, CreateConversation:77 | F:730 qua gateway /posts/:id/share |

### admin

Đăng ký tại `backend/services/admin/cmd/server/main.go`. H = `backend/services/admin/internal/handler/admin_handler.go`, S = `backend/services/admin/internal/service/admin_service.go`, R = `backend/services/admin/internal/repository/admin_repo.go`. Các số sau tên hàm là dòng bắt đầu.

| Method và route | Quyền | Đầu vào ngoài path | data thành công | Mã lỗi handler | Dòng route · đường thực thi | Adapter gọi |
|---|---|---|---|---|---|---|
| POST `/api/v1/reports` | JWT | JSON target_type*, target_id*, reason*, description | ReportItem | 20001, 90001 | 54 · H CreateReport:298 → S CreateReport:96 → R CreateReport:576 | F:767 |
| GET `/api/v1/admin/dashboard/stats` | quản trị | — | DashboardStats | 90001 | 62 · H GetDashboardStats:79 → S GetDashboardStats:38 → R GetDashboardStats:92 | A:244 |
| GET `/api/v1/admin/dashboard/charts` | quản trị | — | DashboardCharts | 90001 | 63 · H GetDashboardCharts:88 → S GetDashboardCharts:42 → R GetDashboardCharts:141 | A:245 |
| GET `/api/v1/admin/moderation/summary` | quản trị | — | ModerationSummary | 90001 | 64 · H GetModerationSummary:141 → S GetModerationSummary:46 → R GetModerationSummary:321 | A:246 |
| GET `/api/v1/admin/users` | quản trị | ? search, limit, offset | items, count, total | 90001 | 65 · H ListUsers:97 → S ListUsers:50 → R ListUsers:193 | A:249 |
| PUT `/api/v1/admin/users/:id/block` | quản trị | JSON blocked | blocked | 20001, 30006, 40001, 90001 | 66 · H SetUserBlocked:113 → S SetUserBlocked:54 → R SetUserBlocked:242 | A:254 |
| GET `/api/v1/admin/comments/moderation` | quản trị | ? status, search, limit, offset | items, count, total | 90001 | 67 · H ListCommentsModeration:150 → S ListCommentsModeration:69 → R ListCommentsModeration:338 | A:261 |
| POST `/api/v1/admin/comments/batch-moderate` | quản trị | — | total_processed, approved_count, blocked_count, review_count | 90001 | 68 · H BatchModerateComments:271 → S BatchModerateComments:124 → R GetPendingComments:541, UpdateCommentModeration:567 | A:266 |
| PUT `/api/v1/admin/comments/:id/action` | quản trị | JSON action* | action, is_blocked, moderation_status, moderation_reason | 20001, 40002, 90001 | 69 · H UpdateCommentAction:168 → S UpdateCommentAction:73 → R UpdateCommentAction:390 | A:272 |
| DELETE `/api/v1/admin/comments/:id` | quản trị | — | deleted | 20001, 90001 | 70 · H DeleteComment:197 → S DeleteComment:77 → R DeleteComment:945 | A:335 |
| GET `/api/v1/admin/reports` | quản trị | ? status, search, limit, offset | items, count, total | 20001, 90001 | 71 · H ListReports:212 → S ListReports:81 → R ListReports:414 | A:279 |
| PUT `/api/v1/admin/reports/:id/resolve` | quản trị | JSON status*, delete_target | status, target_deleted | 20001, 40002, 40001, 30006, 90001 | 72 · H ResolveReport:234 → S ResolveReport:85 → R ResolveReportWithAction:467 | A:284 |
| GET `/api/v1/admin/posts` | quản trị | ? status, search, limit, offset | items, count, total | 90001 | 75 · H ListPosts:326 → S ListPosts:100 → R ListPosts:661 | A:291 |
| POST `/api/v1/admin/posts/batch-moderate` | quản trị | — | total_processed, approved_count, blocked_count, review_count | 90001 | 76 · H BatchModeratePosts:280 → S BatchModeratePosts:160 → R GetPendingPosts:760, UpdatePostModeration:744 | A:296 |
| DELETE `/api/v1/admin/posts/:id` | quản trị | — | deleted | 20001, 90001 | 77 · H DeletePost:344 → S DeletePost:104 → R DeletePost:718 | A:302 |
| PUT `/api/v1/admin/posts/:id/action` | quản trị | JSON action* | action, is_blocked, moderation_status, moderation_reason, moderation_score | 20001, 90001 | 78 · H UpdatePostAction:359 → S UpdatePostAction:108 → R UpdatePostAction:731 | A:307 |
| GET `/api/v1/admin/stories` | quản trị | ? status, search, limit, offset | items, count, total | 90001 | 80 · H ListStories:384 → S ListStories:112 → R ListStories:813 | A:313 |
| POST `/api/v1/admin/stories/batch-moderate` | quản trị | — | total_processed, approved_count, blocked_count, review_count | 90001 | 81 · H BatchModerateStories:289 → S BatchModerateStories:198 → R GetPendingStories:909, UpdateStoryModeration:893 | A:318 |
| DELETE `/api/v1/admin/stories/:id` | quản trị | — | deleted | 20001, 90001 | 82 · H DeleteStory:402 → S DeleteStory:116 → R DeleteStory:867 | A:324 |
| PUT `/api/v1/admin/stories/:id/action` | quản trị | JSON action* | action, is_blocked, moderation_status, moderation_reason, moderation_score | 20001, 90001 | 83 · H UpdateStoryAction:417 → S UpdateStoryAction:120 → R UpdateStoryAction:880 | A:329 |

## Đối chiếu chi tiết với sơ đồ vận hành

| Mô tả trong tài liệu | Luồng nối được và mức xác minh |
|---|---|
| Manual :204–209 mô tả send_message vào socket và message_sent_ack. | **Mã.** GoApiClient.sendMessage gửi HTTP POST, ChatRepository ghi tin rồi ChatService phát new_message với object message. Hub.ReadPump xử lý typing/call_signal; không có nhánh send_message/ack như sơ đồ. `frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart:559`, `backend/services/chat/internal/service/chat_service.go:64`, `backend/services/chat/internal/websocket/hub.go:132`. |
| Manual :228 và :235–238 mô tả role admin và phê duyệt report làm post bị block. | **Mã.** RequireAdmin cho admin/moderator. Phê duyệt với delete_target=false chỉ giải quyết report. Với true, target post bị DELETE, target user mới đi qua nhánh khóa. Trang Reports cung cấp cả hai thao tác. `backend/core/middleware/auth.go:79`, `backend/services/admin/internal/repository/admin_repo.go:486`, `frontend/admin_dashboard/src/pages/Reports.tsx:121`. |
| Manual :369 gắn 30006 với tài khoản bị khóa. | **Mã.** errcode.go:20 và :82 ánh xạ 30005 cho user bị khóa; 30006 dành cho thiếu quyền. Cả hai trả HTTP 403. |
| Migration plan :291, :500, :637 và các mục hoàn thành về frontend, thông báo, story. | **Mã/cấu hình.** Ba frontend đã có đường Go; cache và một số luật vẫn nằm ở client. Notification trong DB có producer thật, FCM không có sender hiện tại. CleanupExpiredStories có hàm nhưng chưa có lịch gọi. Xem các mục M9–M14, M20–M23 trong BUSINESS_LOGIC và MODULE_INVENTORY. |

Identity, Post, Chat và Admin đều đăng ký driver pgx tại main.go:7 và dùng pool ở core/config/config.go:54; helper identity/internal/database/db.go:12 chưa tìm thấy caller. Định dạng lỗi Go bỏ trường data khi nil (response.go:11, tag omitempty). GET /users/me là trường hợp cần JWT của route đọc profile. CheckOrigin của WebSocket cho phép mọi origin (chat_handler.go:25), danh tính được kiểm trước khi upgrade. gofmt đọc thành công 28 tệp Go; kiểm tra này chỉ xác nhận cú pháp.

## Những API mà hai ứng dụng Flutter sử dụng khác nhau

Cột F ở danh mục API dẫn đến adapter dùng chung. Bảng này chỉ ra các trường hợp cần phân biệt giữa phương thức trong adapter, thao tác trên màn hình và đường gọi qua alias.

| API hoặc nhóm | Mobile | Web / Dashboard |
|---|---|---|
| Followers/following, gỡ follower | UserProfileBloc lấy danh sách và xử lý gỡ tại `frontend/mobile_app/lib/user_profile/bloc/user_profile_bloc.dart:138`, :150, :183. | Web mở danh sách qua `frontend/web_app/lib/src/profile/view/profile_page.dart:27`; trang chat đọc following tại chats_page.dart:186. Chưa thấy Web gỡ follower. |
| Likes, likers, replies, saved | PostBloc đọc likers ở `frontend/mobile_app/lib/feed/post/bloc/post_bloc.dart:124`; CommentBloc gọi list replies ở `frontend/mobile_app/lib/comments/comment/bloc/comment_bloc.dart:114`. | Web feed/reels gọi thích bài, post detail lấy comments. Hai wrapper saved có E2E nhưng chưa tìm thấy nút gọi trong hai app. |
| Stories | `frontend/mobile_app/lib/stories/bloc/stories_bloc.dart:27`, :60 lấy nhóm/xóa. UserStoriesBloc lấy story theo tác giả. | `frontend/web_app/lib/src/home/widgets/stories_carousel.dart:39` lấy nhóm; stories_viewer_dialog.dart:76 ghi lượt; profile_page.dart:273 đọc archive. Xóa story trong React đi qua /admin/stories/:id. |
| Tin nhắn, hội thoại, mốc đọc | `frontend/mobile_app/lib/chats/chat/bloc/chat_bloc.dart:140`, :196, :209 lấy lịch sử, đánh dấu đọc qua message ID và sửa tin. ChatsBloc gọi rời hội thoại tại `frontend/mobile_app/lib/chats/bloc/chats_bloc.dart:52`. | `frontend/web_app/lib/src/chats/view/chats_page.dart:1091`, :1378, :1399 xóa tin, đọc thành viên và ghi mốc theo message. Adapter dùng alias message khi không có conversationId. |
| Thành viên, gallery media và file | `frontend/mobile_app/lib/chats/chat/view/group_details_page.dart:41`, :50 lấy leader và thành viên. `frontend/mobile_app/lib/chats/chat/widgets/chat_media_gallery_view.dart:29`, `frontend/mobile_app/lib/chats/chat/widgets/chat_files_gallery_view.dart:29` chọn loại media/file. | `frontend/web_app/lib/src/chats/view/chats_page.dart:2158`, :2167, :2197 lấy leader, member, media/file qua cùng repository. |
| Notifications và unread-count | Mobile NotificationsCubit dùng unread_count trong response danh sách, cập nhật sau PUT. Có wrapper GET /unread-count, chưa tìm thấy màn hình gọi riêng. | Chưa thấy màn hình Web/Admin dùng hộp thông báo cá nhân. Dashboard dùng moderation/summary cho badge quản trị. |
| AI và thao tác quản trị | Flutter gửi nội dung người dùng đến Post và gửi report sang Admin qua gateway. Không tìm thấy frontend Flutter gọi Python trực tiếp. | React gọi /ai/metrics và /ai/predict qua gateway. Mọi route /admin trong danh mục có adapter A; bằng chứng từng màn hình ở M22 của BUSINESS_LOGIC.md. |

