# 📘 KẾ HOẠCH TỔNG THỂ TÁCH FRONTEND & GO BACKEND MICROSERVICES
> **Dự án:** Instagram Clone Tích Hợp AI Kiểm Duyệt Nội Dung (Đồ Án Tốt Nghiệp)  
> **Tài liệu tham khảo kiến trúc:** `bubble_backend_ms-1.0.1` (Clean Architecture + DDD + CQRS + gRPC)  
> **Ngày khởi tạo:** 04/10/2026

---

## 📌 1. BỐI CẢNH & MỤC TIÊU DỰ ÁN

### 1.1. Hiện trạng (As-Is):
* **Frontend:** Flutter Mobile (`flutter_instagram_clone`), Flutter Web (`flutter_instagram_web`), Admin Dashboard (`admin_dashboard`).
* **Backend:** Phụ thuộc vào Supabase (PostgreSQL, Supabase Auth, Row Level Security - RLS, Realtime WebSocket).
* **AI:** Python Flask (`AIModel`) chạy ngầm quét kiểm duyệt bài viết và bình luận.

### 1.2. Mục tiêu sau chuyển đổi (To-Be):
* **Tách bạch hoàn toàn Frontend và Backend.**
* Xây dựng **Backend riêng bằng Go (Golang)** theo mô hình **Microservices** 3 tầng (`handler` -> `service` -> `repository`) kết hợp thư viện dùng chung `backend/core/`.
* Tự quản lý CSDL **PostgreSQL 16** và **Redis 7** (chạy bằng Docker).
* Tự quản lý **Xác thực JWT** (Access Token + Refresh Token Rotation), phân quyền Role-Based (Admin, User).
* Giao tiếp giữa các Microservices và Frontend thông qua **REST/HTTP + WebSocket** qua cổng duy nhất **API Gateway (Go - Port 8000)**.
* **AI Moderation Service (Python)** chạy bằng Gunicorn (`:5000`), được kết nối với Go Backend qua REST API (`/predict`, `/moderate-media`, `/metrics`).

---

## 📂 2. QUY HOẠCH CẤU TRÚC THƯ MỤC HỆ THỐNG

```text
DoAnTotNghiep/
│
├── BACKEND_MIGRATION_PLAN.md                   # File kế hoạch tổng thể (Tài liệu này)
├── database_schema_complete.sql                # Schema CSDL hoàn chỉnh
│
├── frontend/                                   # [PHÂN HỆ GIAO DIỆN (CLIENTS)]
│   ├── admin_dashboard/                        # React + Vite + TypeScript (Admin)
│   ├── mobile_app/                             # Flutter Mobile (iOS / Android)
│   └── web_app/                                # Flutter Web (Trình duyệt)
│
├── backend/                                    # [HỆ THỐNG GO MICROSERVICES]
│   ├── go.work                                 # Go Workspace kết nối toàn bộ services
│   ├── Makefile                                # Chạy lệnh goose-up, goose-down, goose-status
│   │
│   ├── migrations/                             # Goose SQL migrations (00001..00004)
│   │
│   ├── core/                                   # Thư viện dùng chung
│   │   ├── cache/                              # Redis client & hash token helpers
│   │   ├── errcode/                            # Bảng mã lỗi nghiệp vụ chuẩn
│   │   ├── response/                           # Format JSON trả về: {code, message, data}
│   │   ├── token/                              # Ký và xác thực JWT token
│   │   ├── middleware/                         # Middleware CORS, Auth, RateLimit, Revocation
│   │   └── moderation/                         # AI Moderation client, Aggregate & Media Cleanup
│   │
│   └── services/                               # Các Microservices độc lập (REST/HTTP + WS)
│       ├── gateway/                            # [Port 8000] - Reverse Proxy, JWT Auth, Upload Media
│       ├── identity/                           # [HTTP: 8001] - Auth, Profile, Follow, Search
│       ├── post/                               # [HTTP: 8002] - Posts, Stories, Comments, Likes
│       ├── chat/                               # [HTTP: 8003] - WebSockets, Groups, Reactions
│       └── admin/                              # [HTTP: 8005] - Dashboard stats, Moderation, Reports
│
├── ai_service/                                 # [AI MODERATION MICROSERVICE]
│   └── AIModel/                                # Python Flask API (Port 5000)
│       ├── api.py                              # Endpoint /predict, /moderate-media
│       └── toxic_comment_model_pipeline.joblib
│
└── docker-compose.yml                          # Chạy toàn bộ hệ thống bằng 1 lệnh
```

---

## 🗄️ 3. PHÂN RÃ CƠ SỞ DỮ LIỆU (POSTGRESQL SCHEMAS)

Hệ thống sử dụng **1 Instance PostgreSQL 16**, phân chia thành các **Schemas độc lập** để đảm bảo ranh giới dữ liệu chuẩn Microservices:

| Schema | Thuộc Service | Các bảng dữ liệu | Trách nhiệm chính |
| :--- | :--- | :--- | :--- |
| `identity_schema` | **Identity Service** | `users`, `profiles`, `subscriptions`, `refresh_tokens` | Đăng ký, Đăng nhập, Profile, Follow/Following, JWT Rotation |
| `post_schema` | **Post Service** | `posts`, `images`, `videos`, `comments`, `likes`, `saved_posts`, `stories`, `story_views`, `story_interactions`, `media_moderation_results` | Bài viết, Thước phim, Story 24h, Bình luận, Thả tim, Lưu bài |
| `chat_schema` | **Chat Service** | `conversations`, `participants`, `messages`, `message_reactions`, `attachments`, `calls` | Chat 1-1, Nhóm chat, WebSocket Realtime, Emoji |
| `admin_schema` | **Admin Service** | `reports`, `moderation_logs`, `notifications` | Báo cáo vi phạm, Lịch sử kiểm duyệt thủ công, Thông báo |

> **Nguyên tắc phân rã (Thiết kế ban đầu vs Thực tế triển khai):** Thiết kế ban đầu tách 4 schema riêng (`identity_schema`, `post_schema`, `chat_schema`, `admin_schema`) và `proto/` + `sqlc`. Trong thực tế vận hành (từ PHA 27, và dọn dẹp hoàn toàn từ PHA 54), hệ thống thống nhất dùng **Shared PostgreSQL (`public` schema)** trong [database_schema_complete.sql](file:///f:/DoAnTotNghiep/database_schema_complete.sql) và giao tiếp **REST/HTTP + WebSocket** qua API Gateway (`:8000`) với entrypoint `cmd/server/main.go` ở mỗi service.

---

## 🏛️ 4. CẤU TRÚC CHUẨN CỦA MỖI GO MICROSERVICE (3-LAYER ARCHITECTURE)

> **Lưu ý đồng bộ thiết kế vs thực tế:** Thiết kế ban đầu tham khảo cấu trúc 4 lớp của `bubble_backend_ms` (`domain/`, `infrastructure/`, `application/`, `interfaces/`). Trong thực tế triển khai, mỗi Go microservice được tinh gọn thành kiến trúc 3 tầng rõ ràng (`cmd/server/main.go` + `internal/handler` -> `internal/service` -> `internal/repository`) kết hợp thư viện dùng chung `backend/core/`.

```text
services/<service_name>/
├── cmd/server/main.go                          # Entrypoint khởi chạy service & DI wiring
├── Dockerfile                                  # Multi-stage build Alpine
└── internal/
    ├── handler/                                # HTTP/WebSocket Controllers & Request DTO Validation
    ├── service/                                # Business Logic, AI Moderation & Redis Blacklist
    ├── repository/                             # Data Access Layer (PostgreSQL / pgx)
    └── websocket/                              # (Chat Service) Gorilla WebSocket Hub
```

---

## 🔗 5. THIẾT KẾ DANH SÁCH API ENDPOINTS

### 5.1. API Gateway (`:8000`)
* `ANY /api/v1/auth/*` ➔ Chuyển tiếp tới `identity:8001`
* `ANY /api/v1/users/*` ➔ Chuyển tiếp tới `identity:8001`
* `ANY /api/v1/posts/*` ➔ Chuyển tiếp tới `post:8002`
* `ANY /api/v1/stories/*` ➔ Chuyển tiếp tới `post:8002`
* `ANY /api/v1/chats/*` ➔ Chuyển tiếp tới `chat:8003`
* `GET /ws/chat` ➔ Nâng cấp kết nối WebSocket tới `chat:8003`
* `ANY /api/v1/admin/*` ➔ Chuyển tiếp tới `admin:8005` (Chỉ cho phép Role Admin)

### 5.2. Identity Service (`:8001`)
* `POST /api/v1/auth/register`: Đăng ký tài khoản (họ tên, email, password, username).
* `POST /api/v1/auth/login`: Đăng nhập, trả về Access Token (15m) + Refresh Token (7d).
* `POST /api/v1/auth/refresh`: Cấp mới Access Token bằng Refresh Token (rotation).
* `POST /api/v1/auth/logout`: Đăng xuất và thu hồi token trên Redis/DB.
* `GET /api/v1/users/:id`: Lấy thông tin Profile và số lượng followers/following.
* `PUT /api/v1/users/me`: Cập nhật Bio, Full Name, Avatar URL.
* `POST /api/v1/users/:id/follow`: Follow / Unfollow người dùng.

### 5.3. Post Service (`:8002`)
* `GET /api/v1/posts/feed`: Lấy bảng tin bài viết theo người đang theo dõi (kèm phân trang cursor/offset và `has_more`).
* `POST /api/v1/posts`: Đăng bài mới (caption, danh sách ảnh/video).
* `POST /api/v1/posts/:id/like`: Thích / Bỏ thích bài viết.
* `POST /api/v1/posts/:id/comments`: Tạo bình luận.
  - *Luồng AI:* Gọi HTTP POST sang `ai_service:5000/predict`. Nếu điểm độc hại >= 80 ➔ `is_blocked = true`. Nếu từ 45 - 79 ➔ `moderation_status = 'manual_review'`.
* `POST /api/v1/stories`: Tạo story mới (tự động hết hạn sau 24 giờ).
* `GET /api/v1/stories/feed`: Lấy danh sách stories bạn bè (hỗ trợ `?grouped=true`).
* `POST /api/v1/stories/:id/view`: Ghi nhận người xem story (`story_views`).

### 5.4. Chat Service (`:8003`)
* `GET /api/v1/chats/conversations`: Danh sách đoạn chat kèm tin nhắn cuối.
* `POST /api/v1/chats/conversations`: Tạo cuộc trò chuyện (1-1 hoặc Nhóm).
* `GET /api/v1/chats/conversations/:id/messages`: Tải lịch sử tin nhắn.
* `GET /ws/chat`: Kết nối WebSocket thời gian thực:
  - Gửi/Nhận tin nhắn thời gian thực.
  - Gửi cảm xúc Emoji (`message_reactions`).
  - Cập nhật trạng thái đã đọc (`last_read_message_id`).

### 5.5. Admin Service (`:8005`)
* `GET /api/v1/admin/dashboard/stats`: Thống kê tổng số User, Bài viết, Bình luận, Tỉ lệ vi phạm.
* `GET /api/v1/admin/comments/moderation`: Danh sách bình luận AI yêu cầu duyệt thủ công.
* `PUT /api/v1/admin/comments/:id/action`: Duyệt an toàn (`approve`) hoặc Chặn (`block`).
* `GET /api/v1/admin/reports`: Danh sách báo cáo vi phạm từ người dùng.
* `PUT /api/v1/admin/reports/:id/resolve`: Phê duyệt hoặc từ chối xử phạt báo cáo.

---

## 🚀 6. LỘ TRÌNH THỰC HIỆN 7 PHA (ACTIONABLE ROADMAP)

### 📍 PHA 1: Khởi Tạo Hạ Tầng & Quy Hoạch Thư Mục (ĐÃ HOÀN THÀNH ✅)
- [x] Di chuyển các thư mục client vào `frontend/`: `admin_dashboard/`, `mobile_app/`, `web_app/`.
- [x] Tạo thư mục `backend/` (`services/`, `proto/`, `core/`) và `ai_service/` (`AIModel/`).
- [x] Viết `backend/docker-compose.infra.yaml` và `backend/init-db.sql` khởi chạy:
  - PostgreSQL 16 (Port 5432, database: `instagram_db`, tạo 4 schemas).
  - Redis 7 (Port 6379, password: `redispassword`).
- [x] Tạo file cấu hình môi trường mẫu `backend/.env.example` và `backend/.env`.

### 📍 PHA 2: Chuyển Đổi CSDL (Goose & sqlc) (ĐÃ HOÀN THÀNH ✅)
- [x] Tạo file CSDL hoàn chỉnh độc lập 100%: `database_schema_complete.sql`.
- [x] Tách CSDL thành 4 file Goose migrations chuẩn:
  - `backend/migrations/00001_identity_schema.sql`
  - `backend/migrations/00002_post_schema.sql`
  - `backend/migrations/00003_chat_schema.sql`
  - `backend/migrations/00004_admin_schema.sql`
- [x] Cấu hình `sqlc.yaml` và các file truy vấn SQL (`queries/*.sql`) cho cả 4 services:
  - `services/identity`: `sqlc.yaml` + `queries/identity.sql`
  - `services/post`: `sqlc.yaml` + `queries/posts.sql`
  - `services/chat`: `sqlc.yaml` + `queries/chat.sql`
  - `services/admin`: `sqlc.yaml` + `queries/admin.sql`
- [x] Tạo `backend/Makefile` với các lệnh tắt: `make infra`, `make goose-up`, `make sqlgen`.

### 📍 PHA 3: Xây Dựng Thư Viện Dùng Chung (`core/` & `proto/`) (ĐÃ HOÀN THÀNH ✅)
- [x] Khởi tạo `backend/go.work` kết nối 6 Go modules (`core`, `gateway`, `identity`, `post`, `chat`, `admin`).
- [x] Viết module `core/errcode`: Chuẩn hóa mã lỗi doanh nghiệp (Client 2xxxx, Auth 3xxxx, NotFound 4xxxx, Business/AI 5xxxx, Internal 9xxxx).
- [x] Viết module `core/response`: Chuẩn hóa cấu trúc JSON `{ code, message, data }` và tự động map HTTP status code.
- [x] Viết module `core/token`: Ký và giải mã JWT token (Access Token 15 phút, Refresh Token 7 ngày), băm mật khẩu bcrypt.
- [x] Viết module `core/middleware`: Middleware xác thực JWT Header (`Authorization: Bearer <token>`), phân quyền `RequireAdmin()`, và `CORSMiddleware()`.
- [x] Định nghĩa các file Protobuf gRPC: `identity.proto`, `post.proto`, `chat.proto`.
- [x] Khởi tạo file `go.mod` cho toàn bộ các Microservices.

### 📍 PHA 4: Lập Trình Các Microservices (ĐÃ HOÀN THÀNH ✅)
- [x] **Identity Service (:8001):** Hoàn thiện Đăng ký, Đăng nhập, Profile, Follow/Unfollow, JWT Rotation (`services/identity/cmd/server/main.go`).
- [x] **Post Service (:8002):** Hoàn thiện Bài viết, Bảng tin Feed, Thả tim, Bình luận, Story 24 giờ (`services/post/cmd/server/main.go`).
- [x] **Tích hợp AI:** Tự động gọi API `/predict` của Python `AIModel` để phân tích độ độc hại thời gian thực và chặn bình luận vi phạm (`services/post/internal/service/post_service.go`).
- [x] **Chat Service (:8003):** Xây dựng Hub WebSocket (`services/chat/internal/websocket/hub.go`), gửi/nhận tin nhắn realtime, thả emoji reactions, phòng chat 1-1 và nhóm (`services/chat/cmd/server/main.go`).
- [x] **Admin Service (:8005):** APIs phục vụ Admin Dashboard duyệt vi phạm, thống kê hệ thống, xử lý báo cáo người dùng (`services/admin/cmd/server/main.go`).
- [x] **API Gateway (:8000):** Dựng Reverse Proxy kết hợp CORS, tiếp nhận mọi request từ Frontend điều hướng tới các microservices (`services/gateway/cmd/server/main.go`).

### 📍 PHA 5: Tái Cấu Trúc Frontend & Dọn Dẹp Mã Nguồn Dư Thừa (ĐÃ HOÀN THÀNH ✅)
- [x] **Admin Dashboard (React + TS):**
  - Xây dựng `src/services/apiClient.ts` chuẩn TypeScript giao tiếp trực tiếp với Go API Gateway (`:8000/api/v1`).
  - Chuyển 100% tất cả các trang (`Dashboard.tsx`, `Users.tsx`, `Reports.tsx`, `Posts.tsx`, `Stories.tsx`, `Comments.tsx`) từ Supabase client sang `adminApi`.
  - Bổ sung các endpoint xóa/duyệt bài viết, story, comment trên Admin Service Go (`:8005`).
  - Xóa bỏ hoàn toàn `src/services/supabase.ts`, gỡ bỏ `@supabase/supabase-js` khỏi `package.json`, và làm sạch `.env`.
- [x] **Mobile & Web App (Flutter):**
  - Xây dựng `packages/api_repository/lib/src/go_api_client.dart` kết nối Go Gateway `:8000`.
  - Tạo package `packages/authentication_client/go_authentication_client` độc lập, thay thế hoàn toàn `supabase_authentication_client`.
  - Cập nhật các file khởi tạo `main_development.dart`, `main_production.dart`, `main_staging.dart` và `web_app/lib/main.dart` sang sử dụng `GoAuthenticationClient`.
  - Gỡ bỏ `supabase_flutter` khỏi `pubspec.yaml` của `web_app`, chuẩn hóa đường dẫn package `mobile_app`.
- [x] **Dọn Dẹp Thư Mục Gốc:**
  - Di chuyển các file SQL/DOCX phân mảnh cũ (`database_schema_master.sql`, `database.spl`, `schema_extracted.txt`, `schema.docx`) vào thư mục `legacy_docs/`.
  - Duy trì duy nhất file chuẩn [database_schema_complete.sql](file:///f:/DoAnTotNghiep/database_schema_complete.sql) và bộ Goose migrations.

### 📍 PHA 5.2: Tái Cấu Trúc Toàn Bộ Data Repositories của Flutter & Khai Tử DatabaseClient BaaS (ĐÃ HOÀN THÀNH ✅)
- [x] **Tái cấu trúc các Repositories chuyển từ SQLite sang Go API (`api_repository`):**
  - `posts_repository`: Đổi nguồn dữ liệu sang `GoApiClient` (`/posts/feed`, `/posts`, `/posts/:id/like`, `/posts/:id/comments`, `/posts/user/:user_id`, `/posts/search`, `/posts/:id/likes`, xóa/sửa bài viết và bình luận).
  - `user_repository`: Đổi nguồn dữ liệu sang `GoApiClient` (`/users/profile`, `/users/follow`, `/users/update`, `/users/search`, `/users/:id/followers`, `/users/:id/following`).
  - `chats_repository`: Đổi nguồn dữ liệu sang `GoApiClient` (`/chats/conversations`, `/chats/messages`) kết hợp WebSocket Go (`:8000/ws`).
  - `stories_repository`: Đổi nguồn dữ liệu sang `GoApiClient` (`/stories/feed`, `/stories`, `/storage/upload`).
  - `search_repository`: Đổi nguồn dữ liệu sang `GoApiClient` (`/users/search`, `/posts/search`).
- [x] **Khai tử & gỡ bỏ triệt để các mã nguồn BaaS cũ:**
  - Gỡ bỏ `powersync_repository` khỏi toàn bộ `pubspec.yaml` (chuyển vào `legacy_docs/legacy_packages/`).
  - Gỡ bỏ `supabase_authentication_client` khỏi toàn bộ `pubspec.yaml` (chuyển vào `legacy_docs/legacy_packages/`).
  - Dọn dẹp hoàn toàn [database_client.dart](file:///f:/DoAnTotNghiep/frontend/mobile_app/packages/database_client/lib/src/database_client.dart), xóa bỏ hơn 2.100 dòng mã `PowerSyncDatabaseClient` và các import thừa.
  - Xây dựng [GoDatabaseClient](file:///f:/DoAnTotNghiep/frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart) đấu nối 100% dữ liệu thực tế từ Go Backend, loại bỏ hoàn toàn SQLite và Supabase BaaS.
  - Làm sạch cấu hình môi trường trong `packages/env` (`.env.dev`, `.env.prod`, `.env.stg`), thay thế các URL BaaS bằng `API_BASE_URL=http://10.0.2.2:8000/api/v1`.
- [x] **Bổ sung Hệ thống Media Upload & Static Server trên Go Gateway (:8000):**
  - Endpoint upload: `POST /api/v1/storage/upload` hỗ trợ ảnh/video bài viết, story, avatar.
  - Phục vụ Static Files qua: `GET /media/*filepath`.
  - Cập nhật client Flutter với phương thức `uploadMedia(File file)`.
- [x] **Bổ sung đầy đủ các API nghiệp vụ còn thiếu trên Go Microservices:**
  - `identity`: Search Users (`GET /users/search`), Followers/Following list (`GET /users/:id/followers`, `GET /users/:id/following`), Xóa người theo dõi.
  - `post`: Bài viết theo User (`GET /posts/user/:user_id`), Xóa bài viết (`DELETE /posts/:id`), Sửa bài viết (`PUT /posts/:id`), Xóa comment (`DELETE /posts/:id/comments/:id`), Danh sách Likers (`GET /posts/:id/likes`), Tìm kiếm bài viết (`GET /posts/search`).
  - `admin`: Tiếp nhận báo cáo vi phạm từ người dùng thường (`POST /reports`).
- [x] **Cập nhật Dependency Injection trong `bootstrap.dart` & Main:**
  - Loại bỏ hoàn toàn việc khởi tạo `PowerSyncRepository` và `PowerSyncDatabaseClient` trong `bootstrap.dart`.
  - Đưa `GoApiClient` và `GoAuthenticationClient` làm Provider gốc cho toàn bộ ứng dụng mobile (`main_development.dart`, `main_production.dart`, `main_staging.dart`).

### 📍 PHA 6: Đóng Gói Docker & Kiểm Thử Toàn Diện (ĐÃ HOÀN THÀNH ✅)
- [x] **Viết `Dockerfile` cho từng Go Microservice (Multi-stage build siêu nhẹ ~15MB Alpine):**
  - `backend/services/gateway/Dockerfile`
  - `backend/services/identity/Dockerfile`
  - `backend/services/post/Dockerfile`
  - `backend/services/chat/Dockerfile`
  - `backend/services/admin/Dockerfile`
- [x] **Viết `Dockerfile` cho Python AI Moderation Service:**
  - `ai_service/AIModel/Dockerfile` (Python 3.10 slim, pre-trained Joblib model, OpenCV & NudeNet image processing).
- [x] **Viết `Dockerfile` & Nginx config cho Admin Dashboard:**
  - `frontend/admin_dashboard/Dockerfile` & `nginx.conf` (Node 20 alpine + Nginx alpine).
- [x] **Viết `docker-compose.yml` tổng thể tại thư mục gốc:**
  - Điều phối và khởi chạy tự động 9 services: PostgreSQL 16 (tự động nạp schema), Redis 7, AI Model (:5000), Identity (:8001), Post (:8002), Chat (:8003), Admin (:8005), Gateway (:8000), Admin Dashboard (:3000).
- [x] **Xây dựng kịch bản kiểm thử tự động End-to-End (`test_e2e.py`):**
  - Kiểm thử 14 bước nghiệp vụ hoàn chỉnh: Đăng ký/đăng nhập, Profile, Follow, Search User, Tạo bài viết, Bảng tin Feed, Thả tim, Đăng bình luận sạch (Pass), Đăng bình luận toxic (AI Chặn với code 50002), Tạo story, Chat 1-1, Gửi báo cáo vi phạm.

### 📍 PHA 7: Hoàn Thiện Tài Liệu Báo Cáo Đồ Án (ĐÃ HOÀN THÀNH ✅)
- [x] **Xây dựng tài liệu kỹ thuật toàn diện [SYSTEM_DESIGN_AND_OPERATIONS_MANUAL.md](file:///f:/DoAnTotNghiep/SYSTEM_DESIGN_AND_OPERATIONS_MANUAL.md):**
  - Sơ đồ kiến trúc Microservices phân tầng (Mermaid Architecture Diagram).
  - Sơ đồ tuần tự (Sequence Diagram) 5 luồng cốt lõi: JWT Auth, Media Upload, AI Moderation Real-time, WebSocket Chat, Admin Moderation.
  - Sơ đồ cơ sở dữ liệu quan hệ (Entity-Relationship Diagram - ERD) 4 schemas.
  - Bảng tra cứu mã lỗi chuẩn doanh nghiệp (`core/errcode`).
  - Hướng dẫn cài đặt, cấu hình biến môi trường, vận hành bằng Docker Compose và chạy E2E testing.
- [x] **Hoàn thành 100% mục tiêu tách biệt hoàn toàn Frontend & Backend Microservices.**

### 📍 PHA 8: Tối Ưu Nghiệp Vụ Chuyên Sâu & Đồng Bộ Trạng Thái Realtime (ĐÃ HOÀN THÀNH ✅)
- [x] **WebSocket Realtime 2 Chiều Chuẩn Gorilla WebSocket:**
  - Bổ sung `RegisterClient` / `UnregisterClient` vào `websocket/Hub`.
  - Cài đặt `ReadPump` và `WritePump` (kèm ticker Ping/Pong giữ kết nối, timeout và close handler) trong `chat_handler.go`.
- [x] **Kiểm Duyệt Nội Dung Đa Phương Tiện (Ảnh, Video, Caption):**
  - Tích hợp gọi tự động sang Python `AIModel` (`/predict` cho caption và `/moderate-media` qua NudeNet/OpenCV) ngay khi tạo Post và tạo Story.
  - Lưu trữ chi tiết điểm độc hại, lý do và tự động đánh dấu `is_blocked = true` (trả về mã lỗi chuẩn `50002` khi vi phạm).
- [x] **Đồng Bộ Reactive State cho Nút Thả Tim & Lượt Thích:**
  - Bổ sung `GET /posts/:id` vào `GoApiClient`.
  - Cài đặt Reactive In-Memory Cache và StreamController trong `GoDatabaseClient` (`isLiked`, `likesOf`, `like`), hỗ trợ Optimistic Update mượt mà không bị reset về 0/false.
- [x] **Loại Bỏ Hoàn Toàn Tàn Dư BaaS trong Python AI Service:**
### 📍 PHA 9: Hoàn Thiện Tích Hợp Chi Tiết & Tinh Gọn Hệ Thống (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Post Service: Bổ Sung Hồ Sơ Tác Giả & Lọc Feed Theo Follower:**
  - Bổ sung `username` và `avatar_url` vào các struct `Post`, `Comment`, `Story`.
  - Cập nhật các truy vấn SQL (`GetPostByID`, `ListFeedPosts`, `ListCommentsByPostID`, `ListActiveStories`, `ListPostsByUserID`, `SearchPosts`) thực hiện `LEFT JOIN profiles` để trả về đầy đủ định danh người dùng.
  - Tối ưu truy vấn `ListFeedPosts` ưu tiên bài viết của người đang follow (`subscriptions`) và fallback bảng tin chung nếu chưa follow ai.
  - Bổ sung điều kiện `WHERE expires_at > NOW() AND is_blocked = FALSE` cho `ListActiveStories`.
- [x] **Backend Chat Service: Bổ Sung Các API Tương Tác Tin Nhắn & Hội Thoại:**
  - Bổ sung các phương thức nghiệp vụ trong `ChatRepository` và `ChatService`: `DeleteMessage`, `DeleteConversation`, `UpdateConversation`, `UpdateLastRead`.
  - Mở các routes mới trong `chat/cmd/server/main.go`:
    - `DELETE /api/v1/chats/conversations/:id/messages/:message_id`
    - `DELETE /api/v1/chats/conversations/:id`
    - `PUT /api/v1/chats/conversations/:id` (đổi tên/ảnh nhóm)
    - `POST /api/v1/chats/conversations/:id/read` (đánh dấu đã đọc)
- [x] **Backend Identity Service: Hỗ Trợ Endpoint `/users/me`:**
  - Cho phép gọi `GET /users/me` tự động map sang User ID từ JWT token của người dùng hiện tại.
- [x] **Frontend Flutter: Khôi Phục Phiên Đăng Nhập & Tương Thích Nền Tảng:**
  - Xây dựng `SharedPreferencesTokenStorage` lưu token xuống bộ nhớ máy, thay thế `InMemoryTokenStorage` trong `main_production.dart`, `main_development.dart`, `main_staging.dart` và `web_app/lib/main.dart`.
  - Thêm cơ chế tự động khôi phục phiên (`_restoreSession`) trong `GoAuthenticationClient`, tự động lấy profile khi mở lại ứng dụng.
  - Sửa lỗi tương thích Flutter Web trong `GoApiClient`: kiểm tra `!kIsWeb && Platform.isAndroid`.
  - Đấu nối `deleteMessage`, `deleteChat`, `updateGroupName`, `updateGroupAvatar`, `addMessageReaction` và `recordStoryView` trong `GoDatabaseClient` & `StoriesRepository`.
  - Loại bỏ các biến rác không sử dụng (`googleSignIn`) trong các entrypoint.
- [x] **Dọn Dẹp Mã Nguồn Dư Thừa & Tàn Dư BaaS:**
  - `ai_service/AIModel/media_moderator.py`: Bọc import `supabase` an toàn, thêm fallback chạy độc lập không phụ thuộc thư viện BaaS.
  - `frontend/admin_dashboard`: Loại bỏ hoàn toàn fallback `updateTargetModeration` sang port 5000, 100% điều hướng qua Go API Gateway (`adminApi`).

### 📍 PHA 10: Tinh Gọn Triệt Để, Chuẩn Hóa Logic Backend & Khai Tử 100% BaaS (ĐÃ HOÀN THÀNH ✅)
- [x] **Nâng cấp Toàn Diện Media Upload Cross-Platform (`GoApiClient`):**
  - Chuyển `GoApiClient` từ `dart:io HttpClient` sang `package:http/http.dart as http` để tương thích hoàn toàn trên Flutter Web, Android, iOS và Desktop.
  - Bổ sung `uploadMediaBytes({required List<int> bytes, required String filename})` hỗ trợ tải lên đa nền tảng.
  - Cập nhật các Data Repositories (`posts_repository`, `user_repository`, `chats_repository`, `stories_repository`, `database_client`, `go_database_client`) cung cấp các hàm upload đồng bộ.
- [x] **Xóa Bỏ 100% Tàn Dư Supabase Storage & Query Trên Toàn Bộ Frontend:**
  - `sign_up_cubit.dart`: Tải avatar khi đăng ký chuyển sang `_userRepository.uploadAvatarBytes`.
  - `feed_page_controller.dart`: Đăng bài viết thường và video Reels chuyển sang `postsRepo.uploadMediaBytes`.
  - `message_text_field.dart`: Gửi ảnh, file đính kèm, voice message trong chat chuyển sang `chatsRepo.uploadMedia`.
  - `group_details_page.dart`: Cập nhật avatar nhóm chat chuyển sang `chatsRepo.uploadMediaBytes`.
  - `user_profile_avatar.dart`: Cập nhật avatar trang cá nhân chuyển sang `userRepository.uploadAvatarBytes`.
  - `create_post_page.dart` (Web): Đăng bài viết trên trình duyệt chuyển sang `postsRepository.uploadMediaBytes`.
  - `create_story_dialog.dart` (Web): Đăng story trên trình duyệt chuyển sang `storiesRepository.uploadMediaBytes`.
  - `edit_profile_page.dart` (Web): Đổi avatar trang cá nhân chuyển sang `userRepository.uploadAvatarBytes`.
  - `stories_viewer_dialog.dart` & `stories_carousel.dart` (Web): Khai tử toàn bộ truy vấn trực tiếp vào bảng `story_views` của Supabase, chuyển 100% sang `storiesRepository.recordStoryView`.
  - `app_flavor.dart`: Xóa bỏ các bindings `supabaseUrl`, `powerSyncUrl`, `supabaseAnonKey`.
- [x] **Chuyển Dịch Logic Nghiệp Vụ Về Backend (Admin & AI):**
  - **Quét AI hàng loạt (Batch AI Moderation):**
    - Bổ sung `GetPendingComments` và `UpdateCommentModeration` trong `AdminRepository`.
    - Thêm endpoint `POST /api/v1/admin/comments/batch-moderate` trong Admin Service (`:8005`). Backend tự động phân tích hàng loạt với Python AI Service (`/predict`) và lưu kết quả an toàn.
    - Cập nhật `Comments.tsx` trên Admin Dashboard loại bỏ vòng lặp `for` gọi API Python từ trình duyệt, chỉ kích hoạt 1 lệnh gọi duy nhất tới Go Gateway.
  - **Xử lý Báo Cáo Vi Phạm Theo Transaction (Cascade Delete Target):**
    - Thêm phương thức `ResolveReportWithAction` trong `AdminRepository` tự động phát hiện và xóa đối tượng vi phạm (post, comment, story hoặc block user) ngay trong Transaction khi duyệt báo cáo.
    - Cập nhật `Reports.tsx` trên Admin Dashboard loại bỏ 2 request riêng lẻ từ client, loại bỏ `fallbackReports` dữ liệu giả.
  - **Proxy AI Service Qua Gateway (:8000):**
    - Mở route `ANY /api/v1/ai/*path` trên Go Gateway (`:8000`) chuyển tiếp nội bộ sang `ai_service:5000`.
    - Cập nhật `aiModeration.ts` trên Admin Dashboard trỏ qua Gateway, đảm bảo tính bảo mật và không lộ cổng AI nội bộ ra Internet.

### 📍 PHA 11: Tối Ưu Hóa Hoàn Thiện Nghiệp Vụ Backend & Dọn Dẹp Triệt Để Frontend (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Admin Service: Bổ sung Batch AI Moderation cho Bài viết (Posts) & Story (Stories):**
  - Thêm `GetPendingPosts` và `GetPendingStories` trong `AdminRepository`.
  - Mở 2 endpoints: `POST /api/v1/admin/posts/batch-moderate` và `POST /api/v1/admin/stories/batch-moderate`.
  - Admin Service tự động gọi Python AI (`/predict`, `/moderate-media`), tổng hợp điểm, cập nhật DB theo chuẩn phân tầng.
- [x] **Backend Post Service: Lưu trữ chi tiết điểm số & lý do AI Moderation khi tạo Story:**
  - Bổ sung `ModerationScore` và `ModerationReason` vào `Story` struct và hàm `CreateStory` trong `post_repo.go` và `post_service.go`.
- [x] **Backend Identity Service & Client: Hỗ trợ lưu `avatar_url` ngay từ bước Đăng ký:**
  - Cập nhật `RegisterRequest`, `AuthService.Register` và `CreateUserWithProfile` nhận `avatar_url`.
  - Đấu nối xuyên suốt từ `SignUpCubit` -> `UserRepository` -> `GoAuthenticationClient` -> `GoApiClient`.
- [x] **Backend Chat Service & Client: Xử lý linh hoạt `conversation_id` & Khắc phục lỗi tương tác tin nhắn:**
  - Thêm phương thức `GetConversationIDByMessageID` tự động phân giải `conversation_id` khi client truyền rỗng.
  - Bổ sung các routes trực tiếp: `DELETE /api/v1/chats/messages/:message_id` và `POST /api/v1/chats/messages/:message_id/read`.
  - Cập nhật `GoApiClient` linh hoạt điều hướng API khi `conversationId` rỗng.
- [x] **Admin Dashboard Frontend: Khai tử Client-side AI Loops & Dữ liệu giả (Mock Data):**
  - Cập nhật `Posts.tsx` và `Stories.tsx` chuyển sang gọi `adminApi.batchModeratePosts()` và `adminApi.batchModerateStories()`.
  - Loại bỏ hoàn toàn `fallbackPosts` và `fallbackStories` (Unsplash demo mock data).
- [x] **Mobile Frontend: Dọn sạch 100% tàn dư `powersync_repository`:**
  - Loại bỏ các import thừa trong `sign_up_cubit.dart`, `chat_bloc.dart`, `user_profile_avatar.dart`.
  - Gỡ sạch khai báo dependencies trong `user_repository/pubspec.yaml` và `instagram_blocks_ui/pubspec.yaml`.

### 📍 PHA 12: Hoàn Thiện Bảo Mật, Nghiệp Vụ Bookmarks & Dọn Dẹp Sạch Sẽ Toàn Hệ Thống (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Identity Service: Bổ sung API Đăng xuất & Thu hồi Refresh Token:**
  - Thêm phương thức `Logout` trong `AuthService` và `AuthHandler`.
  - Mở route `POST /api/v1/auth/logout`: tự động đánh dấu `revoked = TRUE` trong bảng `refresh_tokens`, triệt tiêu rủi ro rò rỉ phiên.
- [x] **Backend Post Service: Triển khai toàn diện Nghiệp vụ Lưu bài viết (Saved Posts / Bookmarks):**
  - Thêm phương thức `ToggleSavePost` và `ListSavedPosts` trong `PostRepository`, `PostService` và `PostHandler`.
  - Mở 2 routes mới:
    - `POST /api/v1/posts/:id/save`: Thêm / Bỏ lưu bài viết.
    - `GET /api/v1/posts/saved`: Tải danh sách bài viết đã lưu kèm phân trang.
- [x] **Backend Chat Service: Tăng cường Phân quyền Bảo vệ Hội thoại (Authorization):**
  - Thêm phương thức `IsParticipant` trong `ChatRepository`.
  - Kiểm tra quyền thành viên hội thoại nghiêm ngặt trước khi thực thi `SendMessage`, `ListMessages`, `UpdateConversation`, chặn triệt để hành vi truy cập trái phép.
- [x] **Frontend Admin Dashboard: Khai tử Toàn Bộ Mock Data, Dữ liệu tĩnh & Dead Code:**
  - `Users.tsx`: Loại bỏ `fallbackUsers`, chuyển 100% sang empty state thực từ cơ sở dữ liệu.
  - `Dashboard.tsx`: Loại bỏ số liệu hardcode fallback (`total_users || 120`), xử lý empty state cho bảng người dùng mới.
  - `aiModeration.ts`: Xóa hàm dead code `predictMedia`.
- [x] **Frontend Mobile Client: Tinh gọn Dependencies & Mở rộng API Client:**
  - `GoApiClient`: Bổ sung `logout()`, `toggleSavePost()`, `getSavedPosts()`.
  - `pubspec.yaml`: Chuyển `mocktail` và `build_runner` sang `dev_dependencies` để tối ưu kích thước bundle ứng dụng production.

### 📍 PHA 13: Hoàn Thiện Tích Hợp Realtime, Dọn Dẹp Triệt Để Tàn Dư BaaS & Chuẩn Hóa Toàn Diện Client-Server (ĐÃ HOÀN THÀNH ✅)
- [x] **Khai tử 100% Import BaaS trong Flutter Web App:**
  - Loại bỏ hoàn toàn `import 'package:supabase_flutter/supabase_flutter.dart'` khỏi 6 file giao diện web: `edit_profile_page.dart`, `create_story_dialog.dart`, `stories_carousel.dart`, `stories_viewer_dialog.dart`, `create_post_page.dart`, `chats_page.dart`.
  - Ngăn ngừa triệt để lỗi biên dịch trên trình duyệt khi chạy `flutter build web`.
- [x] **Khai tử Triệt Để PowerSync SQLite Schema & Package:**
  - Dọn sạch `schema.dart` (251 dòng SQLite schema PowerSync BaaS cũ), gỡ bỏ export khỏi `models.dart`.
  - Gỡ bỏ hoàn toàn `powersync: ^2.1.0` khỏi `packages/shared/pubspec.yaml`.
- [x] **Backend Identity Service & Client: Thu Nhận & Lưu Trữ `push_token` (FCM):**
  - Cập nhật `RegisterRequest`, `UpdateProfileRequest`, `CreateUserWithProfile`, `UpdateProfile` trong `identity_repo.go`, `auth_service.go`, `auth_handler.go` nhận và lưu trữ `push_token`.
  - Cập nhật `GoApiClient.register`, `updateProfile` và `GoAuthenticationClient.signUpWithPassword` truyền xuyên suốt `push_token` từ `SignUpCubit`.
- [x] **Backend Post Service & Client: Chuyển Dịch Toàn Bộ Logic "Story Seen Status" Về Server:**
  - Cập nhật `ListActiveStories` trong `post_repo.go` nhận `viewer_id`, tự động kiểm tra `EXISTS (SELECT 1 FROM story_views sv WHERE sv.story_id = s.id AND sv.viewer_id = $viewer_id) as is_seen`.
  - Cập nhật `PostService.ListStories` và `PostHandler.ListStories` tự động truyền `viewerID` lấy từ JWT Token.
  - Cập nhật `GoDatabaseClient.getStories` map trực tiếp cờ `is_seen` và `avatar_url` vào `Story`, loại bỏ sự phụ thuộc vào cache local.
- [x] **Client Auth: Đăng Xuất Thực Sự Phía Server (Revoke Refresh Token):**
  - Cập nhật `GoAuthenticationClient.logOut()` gọi `await _apiClient.logout()` trước khi xóa bộ nhớ máy, đảm bảo vô hiệu hóa Refresh Token trong cơ sở dữ liệu.
- [x] **Chat Realtime: Tái Cấu Trúc Luồng Dữ Liệu Phản Xạ (Reactive Stream & Caching):**
  - Tái cấu trúc `GoDatabaseClient`: bổ sung `_chatMessagesControllers`, `_chatMessagesCache` và `_messageUpdateCallbacks`.
  - Nâng cấp `messagesOf` và `sendMessage` cập nhật tức thời bộ đệm và phát sóng qua `StreamController`, kích hoạt `onMessagesUpdates` khi có tin nhắn mới.
  - Nâng cấp `RealtimeChannel` hỗ trợ hook `onUnsubscribe`.
- [x] **Frontend Admin Dashboard: Xây Dựng Trang Đăng Nhập & Bảo Vệ Điều Hướng (Admin Auth Portal):**
  - Xây dựng trang [Login.tsx](file:///f:/DoAnTotNghiep/frontend/admin_dashboard/src/pages/Login.tsx) chuẩn theme Instagram, kết nối `POST /api/v1/auth/login`, kiểm tra Role Admin/Moderator và lưu `admin_token`.
  - Cập nhật `App.tsx` với `ProtectedLayout` chuyển hướng an toàn về `/login` nếu chưa đăng nhập.
  - Cập nhật `Layout.tsx` hỗ trợ nút Đăng xuất xóa token và điều hướng về trang đăng nhập.
- [x] **Mobile Frontend: Dọn Sạch Mock Data Đề Xuất:**
  - Thay thế hơn 100 dòng code mock `recommendedPosts` trong `PostsRepository` bằng danh sách rỗng, chuyển quyền kiểm soát bảng tin hoàn toàn về cơ sở dữ liệu Go.

### 📍 PHA 14: Khắc Phục Triệt Để Điểm Nghẽn Logic, Chuẩn Hóa Chat & Post Service, Dọn Sạch 100% File Tàn Dư (ĐÃ HOÀN THÀNH ✅)
- [x] **Khắc Phục Đứt Gãy `currentUserId` Giữa Client và Server:**
  - Bổ sung thuộc tính `currentUserId` vào `GoApiClient`, tự động phân giải và trích xuất từ JWT token payload (`sub` / `user_id`) hoặc các phản hồi login/register/profile('me').
  - Đồng bộ `currentUserId` xuyên suốt từ `GoAuthenticationClient` -> `GoApiClient` -> `GoDatabaseClient`.
  - Khắc phục triệt để lỗi crash do null pointer trên trang thông tin chat (`chat_details_page.dart`) và khôi phục quyền sở hữu profile chính chủ (`isOwner` trong `user_profile_bloc.dart`).
- [x] **Backend Post Service: Mở Rộng API & Hỗ Trợ Replied Comments:**
  - Cập nhật `CreateComment` trong `PostRepository`, `PostService`, và `PostHandler` tiếp nhận `replied_to_comment_id`, lưu trữ chính xác mối quan hệ bình luận phân cấp.
  - Bổ sung route `DELETE /api/v1/posts/comments/:comment_id` cho phép xóa bình luận trực tiếp bằng Comment ID mà không bắt buộc truyền Post ID (kiểm tra quyền tác giả bình luận hoặc chủ bài viết).
  - Bổ sung route `DELETE /api/v1/stories/:id` và phương thức `DeleteStory` trên Post Service cho phép người dùng tự xóa Story của mình trước hạn 24 giờ.
  - Cập nhật `GoApiClient` và `GoDatabaseClient` kết nối các hàm `createComment` (kèm `repliedToCommentId`), `deleteComment`, và `deleteStory`.
- [x] **Backend Chat Service: Tối Ưu Hội Thoại 1-1:**
  - Gỡ bỏ tag `binding:"required"` đối với trường `Name` trong `CreateConvoRequest` (`chat_handler.go`), khắc phục lỗi `400 Bad Request` khi ứng dụng tạo đoạn chat 1-1 với tên rỗng.
  - Nâng cấp truy vấn `ListConversations` trong `chat_repo.go` tự động map `username` và `avatar_url` của đối phương (thông qua `LEFT JOIN participants` và `profiles`) cho các đoạn chat 1-1, loại bỏ hiện tượng hiển thị tên/ảnh trống trên giao diện danh sách tin nhắn.
- [x] **Dọn Dẹp Triệt Để File Tàn Dư & Mã Nguồn BaaS Cũ:**
  - Xóa bỏ file PowerSync / SQLite worker cũ nặng ~1.6MB trong `frontend/web_app/web/`: `powersync_db.worker.js` (456 KB) và `sqlite3.wasm` (1.15 MB).
  - Xóa bỏ file `schema.dart` tàn dư trong `frontend/mobile_app/packages/shared/lib/src/models/schema.dart`.
  - Làm sạch `ai_service/AIModel/media_moderator.py`: gỡ bỏ 100% import và cấu hình Supabase BaaS cũ, bọc an toàn trong chế độ Standalone Microservices.

### 📍 PHA 15: Hoàn Thiện Tầng Realtime WebSocket, Nhóm Chat, Bình Luận Phân Cấp & Dọn Dẹp Mã Nguồn (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend & Client: Đấu Nối WebSocket Realtime Hai Chiều Chuẩn Xác:**
  - Bổ sung `web_socket_channel` vào `api_repository`.
  - Cài đặt cơ chế tự động mở kết nối `WebSocketChannel` (`ws://localhost:8000/ws/chat?token=<jwt>`) trong `GoApiClient` ngay khi xác thực tài khoản.
  - Tích hợp bộ lắng nghe `_initWebSocketListener` trong `GoDatabaseClient`: tự động tiếp nhận sự kiện `new_message` phát từ Go Backend Hub, cập nhật tức thì bộ đệm tin nhắn và kích hoạt reactive stream UI trên thiết bị người nhận mà không cần reload.
- [x] **Backend Post Service: Hỗ Trợ Bình Luận Con (Replied Comments) & Lọc Bảng Tin Story:**
  - Thêm phương thức `ListRepliesByCommentID` trong `PostRepository`, `PostService`, và `PostHandler`.
  - Mở route `GET /api/v1/posts/comments/:comment_id/replies`.
  - Cập nhật `ListActiveStories` lọc thông minh theo danh sách người đang theo dõi (`subscriptions`) và fallback bảng tin chung nếu chưa follow ai.
  - Bổ sung `OptionalAuthMiddleware` cho các route public (`/posts/feed`, `/posts/:id`, `/stories/feed`) để tự động giải mã thông tin `viewer_id` khi có Access Token.
  - Đấu nối `repliedCommentsOf` trong `GoDatabaseClient` thông qua `GoApiClient.getCommentReplies`.
- [x] **Backend Chat Service: Triển Khai Toàn Diện Quản Lý Thành Viên Nhóm Chat:**
  - Định nghĩa struct `Participant` và các phương thức `GetParticipants`, `AddParticipants`, `RemoveParticipant` trong `ChatRepository` và `ChatService`.
  - Mở 3 endpoints mới trong Chat Service:
    - `GET /api/v1/chats/conversations/:id/participants`: Lấy danh sách thành viên kèm profile (avatar, username).
    - `POST /api/v1/chats/conversations/:id/participants`: Thêm thành viên vào cuộc trò chuyện nhóm.
    - `DELETE /api/v1/chats/conversations/:id/participants/:user_id`: Xóa hoặc rời khỏi nhóm chat.
  - Đấu nối xuyên suốt từ `GoApiClient` -> `GoDatabaseClient` -> `ChatsRepository` (`getGroupParticipants`, `addGroupParticipants`, `removeGroupParticipant`).
- [x] **Nghiệp Vụ Lưu Bài Viết (Saved Posts / Bookmarks):**
  - Mở rộng `PostsBaseRepository` và `PostsRepository` với `toggleSavePost` và `getSavedPosts`.
  - Kết nối đầy đủ từ UI sang Go Backend qua `GoDatabaseClient`.
- [x] **Dọn Dẹp Lỗi Cú Pháp & Dead Code Trên Web App:**
  - Sửa dứt điểm lỗi cú pháp khối `catch` thừa trong `stories_viewer_dialog.dart`.
  - Gỡ bỏ hoàn toàn stub dead code `_fetchViewedStoryIdsFromSupabase` và hàm lặp `_applyServerSeenStatus` trong `stories_carousel.dart`.

### 📍 PHA 16: Vá Lỗi Định Tuyến Gateway & Identity, Tối Ưu Đếm Reactive, Đấu Nối Share Post & Dọn Tàn Dư (ĐÃ HOÀN THÀNH ✅)
- [x] **Khắc Phục Điểm Nghẽn Identity Router & Token Context:**
  - Bổ sung `OptionalAuthMiddleware(tm)` vào group `/api/v1/users` trong `services/identity/cmd/server/main.go`.
  - Khắc phục triệt để lỗi `ErrMissingToken` khi gọi `GET /api/v1/users/me` và đảm bảo trường `is_following` trả về trạng thái chính xác khi xem profile người khác.
- [x] **Khắc Phục Định Tuyến Reverse Proxy trên API Gateway (:8000):**
  - Mở các route gốc trực tiếp không có trailing slash: `r.Any("/api/v1/posts")`, `r.Any("/api/v1/stories")`, `r.Any("/api/v1/chats")` trong `services/gateway/cmd/server/main.go`.
  - Tránh lỗi 404/redirect khi client gửi request `POST /api/v1/posts` hoặc `POST /api/v1/stories`.
- [x] **Khai Tử 100% Tàn Dư Supabase Trong Phân Hệ AI Service:**
  - Gỡ bỏ thư viện `supabase` khỏi `ai_service/AIModel/requirements.txt`.
  - Bọc an toàn khối import trong `ai_service/AIModel/moderator.py` chuyển hẳn sang chế độ Standalone Microservices.
- [x] **Dọn Sạch Dead Code & Import Thừa Trên Mobile Frontend:**
  - Loại bỏ hoàn toàn biến tĩnh `recommendedPosts` và các imports không sử dụng (`dart:math`, `insta_blocks`) trong `packages/posts_repository/lib/src/posts_repository.dart`.
- [x] **Đấu Nối Toàn Diện Nghiệp Vụ Chia Sẻ Bài Viết (`sharePost`):**
  - Hoàn thiện phương thức `sharePost` trong `GoDatabaseClient`: tự động tìm/tạo cuộc trò chuyện trực tiếp 1-1 và gửi tin nhắn đính kèm bài viết kèm tin nhắn phụ (nếu có) tới người nhận.
- [x] **Tối Ưu Hóa Đếm Reactive Không Cần Fetch All Data:**
  - Tích hợp bộ đệm phản xạ `_commentsCountCache` và `_commentsCountControllers` trong `GoDatabaseClient`.
  - Thay thế việc tải toàn bộ danh sách bình luận bằng đọc trực tiếp trường `commentsCount` của bài viết và cập nhật tự động khi thêm/xóa bình luận.
- [x] **Bổ Sung Kiểm Thử Tự Động End-to-End (`test_e2e.py`):**
  - Bổ sung bước kiểm tra xác thực thông tin chính chủ `GET /api/v1/users/me` ngay sau khi đăng ký tài khoản.

### 📍 PHA 17: Tối Ưu Hóa Hội Thoại 1-1, Đồng Bộ Phân Quyền Khóa User, Tối Ưu Đếm Bài Viết & Khai Tử 100% Tàn Dư BaaS (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Chat Service: Chống Trùng Lặp Cuộc Trò Chuyện 1-1 (Direct Chat Deduplication):**
  - Cập nhật `CreateConversation` trong `chat_repo.go`: tự động kiểm tra xem cuộc trò chuyện `one-on-one` giữa 2 thành viên đã tồn tại trong CSDL hay chưa.
  - Nếu đã tồn tại, trả về ngay hội thoại cũ thay vì tạo mới `uuid.New()`, triệt tiêu hoàn toàn lỗi tạo phòng trùng khi chia sẻ bài viết hoặc bấm chat nhiều lần.
- [x] **Backend Admin Service: Đồng Bộ Trạng Thái Khóa Tài Khoản Triệt Để (`users` & `profiles`):**
  - Cập nhật `ResolveReportWithAction` trong `admin_repo.go` (nhánh `case "user"`): đồng bộ cập nhật cả 2 bảng `users.is_blocked = TRUE` và `profiles.is_blocked = TRUE`.
  - Tự động thu hồi toàn bộ Refresh Tokens của user bị khóa (`UPDATE refresh_tokens SET revoked = TRUE`), lập tức ngăn chặn đăng nhập và vô hiệu hóa phiên làm việc của tài khoản vi phạm.
- [x] **Backend Identity Service & Client: Tối Ưu Hóa Đếm Bài Viết Profile Phía Server:**
  - Bổ sung phương thức `GetPostsCount` trong `identity_repo.go`.
  - Cập nhật `ProfileDetailResponse` và `GetProfile` trong `auth_service.go` trả về trường `posts_count` chính xác.
  - Tái cấu trúc `postsAmountOf` trong `GoDatabaseClient`: đọc trực tiếp `posts_count` từ `_apiClient.getProfile(userId)` thay vì tải toàn bộ danh sách bài viết về client để đếm độ dài.
- [x] **Frontend Flutter: Khai Tử 100% Tàn Dư Import Supabase & Dọn Sạch Config BaaS:**
  - Gỡ bỏ hoàn toàn `import 'package:supabase_authentication_client/supabase_authentication_client.dart'` khỏi `login_cubit.dart` và `forgot_password_cubit.dart`, chuẩn hóa bắt `AuthenticationException`.
  - Gỡ bỏ hoàn toàn `import 'package:supabase_flutter/supabase_flutter.dart'` khỏi `group_details_page.dart`.
  - Làm sạch `packages/env/lib/src/env.dart` và `app_flavor.dart`, loại bỏ hoàn toàn các trường `supabaseUrl`, `powerSyncUrl`, `supabaseAnonKey`.
- [x] **Kiểm Thử Tự Động End-to-End (`test_e2e.py`):**
  - Bổ sung bước kiểm thử 12b xác nhận tái sử dụng cuộc trò chuyện 1-1 thành công (`conv_id == conv_id_2`).

---

### 📍 PHA 18: Khắc Phục Lỗi Schema Truy Vấn Feed, Chuẩn Hóa Likers Profile, Tối Ưu Mạng & Dọn Sạch Tàn Dư (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Post Service: Sửa Lỗi Schema Cột `subscriptions` trong Feed & Story (Critical Bug Fix):**
  - Khắc phục lỗi runtime SQL `column "following_id" does not exist` trong `ListFeedPosts` và `ListActiveStories` (`post_repo.go`).
  - Chuẩn hóa tên cột đồng bộ 100% với schema `00001_identity_schema.sql`: sử dụng `subscribed_to_id` và `subscriber_id`.
- [x] **Backend Post Service: Đảo Thứ Tự & Chống Xung Đột Route `/posts/saved` và `/:id`:**
  - Đăng ký `GET /posts/saved` trước `GET /posts/:id` trong `services/post/cmd/server/main.go`.
  - Thêm cơ chế bảo vệ kiểm tra `if idStr == "saved"` trong `GetPost` (`post_handler.go`) tránh lỗi parse UUID khi client tải danh sách bài viết đã lưu.
- [x] **Backend Post Service & Client: Bổ Sung Hồ Sơ Tác Giả Đầy Đủ Cho Post Likers (`ListPostLikers`):**
  - Định nghĩa struct `PostLiker` kèm `username`, `full_name`, `avatar_url` trong `post_repo.go`.
  - Cập nhật câu truy vấn `LEFT JOIN profiles` trả về định danh người dùng đầy đủ thay vì chỉ `UUID`.
  - Bổ sung endpoint và phương thức `ListPostLikersInFollowings` (`GET /posts/:id/likers-in-followings`) phục vụ hiển thị "Liked by [bạn bè] and others".
  - Cập nhật `GoApiClient` và `GoDatabaseClient` map chính xác `User` profile cho danh sách likers.
- [x] **API Gateway (:8000): Hoàn Thiện Định Tuyến Route Gốc:**
  - Mở các route gốc không có trailing slash: `r.Any("/api/v1/users")` và `r.Any("/api/v1/admin")`.
- [x] **Frontend Flutter: Nâng Cấp `RealtimeChannel` Tránh Lỗi Biên Dịch & Dead Code:**
  - Cập nhật `RealtimeChannel` trong `packages/database_client` hỗ trợ các methods `onBroadcast`, `sendBroadcast`, `sendBroadcastMessage` với cơ chế local event dispatching an toàn.
  - Ngăn chặn triệt để lỗi biên dịch và runtime null pointer khi gọi thoại từ `chat_page.dart` (Mobile) và `chats_page.dart` (Web).
- [x] **Frontend Flutter: Dọn Sạch Tàn Dư BaaS trong `packages/env` & Gỡ Bỏ Dependencies Rác:**
  - Xóa bỏ hoàn toàn khai báo `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `POWERSYNC_URL` khỏi `env.dev.dart`, `env.prod.dart`, `env.stg.dart`.
  - Gỡ bỏ thư viện không sử dụng `google_sign_in: ^6.3.0` khỏi `mobile_app/pubspec.yaml` và `web_app/pubspec.yaml`.
- [x] **Frontend Flutter: Tối Ưu Hóa Bộ Đệm Hồ Sơ (`_fetchProfileCached`):**
  - Tích hợp bộ đệm TTL ngắn `_profileCache` trong `GoDatabaseClient`.
  - Hợp nhất 4 request riêng lẻ (`profile`, `postsAmountOf`, `followersCountOf`, `followingsCountOf`) phát ra đồng thời khi mở trang cá nhân `UserProfileBloc` thành 1 lệnh gọi duy nhất tới `/users/:id`, giảm 75% tải mạng dư thừa.
  - Tự động xóa bộ đệm khi phát sinh cập nhật (follow/unfollow, update profile, đăng/xóa bài viết).
- [x] **Bổ Sung Kiểm Thử Tự Động End-to-End (`test_e2e.py`):**
  - Bổ sung bước kiểm thử 8b xác nhận `GET /api/v1/posts/:id/likes` trả về đầy đủ `username` của người like.
  - Bổ sung bước kiểm thử 8c xác nhận lưu bài viết và truy xuất danh sách bài viết đã lưu qua `GET /api/v1/posts/saved`.

---

### 📍 PHA 19: Vá Lỗi Đồng Bộ Tin Nhắn, Tự Động Refresh Token, Kích Hoạt Hệ Thống Thông Báo & Biểu Đồ Động (ĐÃ HOÀN THÀNH ✅)
- [x] **Frontend Flutter: Sửa Lỗi Lệch Thuộc Tính Tin Nhắn Chat (`GoDatabaseClient`):**
  - Khắc phục lỗi đọc `sender_id` và `content` trong `messagesOf` và `getMessages`.
  - Cập nhật đọc linh hoạt `from_id` và `message` đồng bộ với Go Chat Service, khôi phục 100% nội dung và người gửi khi tải lại lịch sử tin nhắn.
- [x] **Docker Compose: Cung Cấp Đầy Đủ Biến Môi Trường AI Cho Gateway & Admin Service:**
  - Bổ sung `AI_SERVICE_URL: http://ai_service:5000` và `depends_on: ai_service` cho `gateway` và `admin_service` trong `docker-compose.yml`.
  - Khắc phục triệt để lỗi Connection Refused khi thực hiện kiểm duyệt hàng loạt bài viết/bình luận hoặc gọi AI proxy trong mạng Docker.
- [x] **Frontend & Client: Triển Khai Silent Token Refresh & Bền Vững Hóa Phiên Đăng Nhập:**
  - Nâng cấp `GoAuthenticationClient`: Lưu trữ đồng thời cả `access_token` và `refresh_token` dưới dạng JSON trong `TokenStorage`.
  - Nâng cấp `_restoreSession()` tự động giải mã và khôi phục cả 2 token khi người dùng mở lại app.
  - Nâng cấp `GoApiClient`: Thêm hàm `refreshTokens()`, tự động bắt lỗi `401 Unauthorized` và thực hiện silent token refresh rồi retry request, người dùng không bao giờ bị văng sau 15 phút.
  - Bổ sung ném lỗi chuyên biệt `AIModerationException` khi mã lỗi `50002` trả về từ server.
- [x] **Backend & Gateway: Kích Hoạt Toàn Diện Hệ Thống Thông Báo (Notifications Engine):**
  - Tự động tạo bản ghi `notifications` trong PostgreSQL khi: Thả tim bài viết (`like`), Bình luận bài viết (`comment`), hoặc Theo dõi người dùng (`follow`).
  - Mở 4 endpoints mới trên Post Service:
    - `GET /api/v1/notifications`: Lấy danh sách thông báo kèm định danh người gửi và số thông báo chưa đọc.
    - `GET /api/v1/notifications/unread-count`: Đếm số thông báo chưa đọc.
    - `PUT /api/v1/notifications/:id/read`: Đánh dấu thông báo đã đọc.
    - `PUT /api/v1/notifications/read-all`: Đánh dấu đọc tất cả thông báo.
  - Mở định tuyến qua Go API Gateway `:8000/api/v1/notifications` và cập nhật các phương thức trong `GoApiClient`.
- [x] **Backend & Admin Dashboard: Thống Kê Biểu Đồ Động 100% Từ Cơ Sở Dữ Liệu:**
  - Thêm phương thức `GetDashboardCharts` trong `AdminRepository` và endpoint `GET /api/v1/admin/dashboard/charts`.
  - Tổng hợp số liệu tăng trưởng và vi phạm thực tế 7 ngày gần nhất từ database (`profiles`, `posts`, `comments`).
  - Cập nhật [Dashboard.tsx](file:///f:/DoAnTotNghiep/frontend/admin_dashboard/src/pages/Dashboard.tsx) kết nối API động, loại bỏ hoàn toàn sự phụ thuộc vào dữ liệu mock hardcode.
- [x] **Bổ Sung Kiểm Thử Tự Động End-to-End (`test_e2e.py`):**
  - Bổ sung bước kiểm thử 13b xác nhận cấu trúc tin nhắn tải về chứa đầy đủ `from_id` và `message`.
  - Bổ sung bước kiểm thử 14b xác nhận `GET /api/v1/notifications` nhận thông báo thành công từ các tương tác.
  - Bổ sung bước kiểm thử 14c xác nhận chu trình cấp mới Access Token qua `POST /api/v1/auth/refresh`.

---

### 📍 PHA 20: Dọn Sạch Mock Data Comments, Động Hóa AI Evaluation Metrics & Chuẩn Hóa Chú Thích Frontend (ĐÃ HOÀN THÀNH ✅)
- [x] **Frontend Admin Dashboard: Khai Tử 100% Mock Data Còn Sót Lại Trong `Comments.tsx`:**
  - Loại bỏ hoàn toàn mảng `fallbackComments` (chứa các bình luận mẫu `sample-1`, `sample-2`, `sample-3`).
  - Xử lý empty state thực sự từ cơ sở dữ liệu (`setComments([])`) khi không có bình luận hoặc khi xảy ra lỗi.
- [x] **Backend AI Service: Bổ Sung Endpoint Cung Cấp Thông Số Đánh Giá Mô Hình:**
  - Bổ sung hàm `get_metrics_payload()` và endpoint `GET /metrics` trong `ai_service/AIModel/api.py`.
  - Cung cấp dữ liệu thật: Subset Accuracy (91%), Hamming Loss (0.03), Jaccard Weighted (0.78), kích thước tập train (127.656), tập test (31.914) và phân bố 6 nhãn độc hại.
  - Hỗ trợ cả hai chế độ chạy: Flask App và Fallback HTTP Server.
- [x] **Frontend Admin Dashboard: Động Hóa Trang Đánh Giá Mô Hình AI (`AIEvaluation.tsx`):**
  - Cập nhật [aiModeration.ts](file:///f:/DoAnTotNghiep/frontend/admin_dashboard/src/services/aiModeration.ts) với `getAiMetrics()` và interface `AiMetrics`.
  - Cập nhật [AIEvaluation.tsx](file:///f:/DoAnTotNghiep/frontend/admin_dashboard/src/pages/AIEvaluation.tsx) tải thông số trực tiếp từ backend qua Gateway (`/api/v1/ai/metrics`), bổ sung `LinearProgress` loading và fallback an toàn nếu AI offline.
- [x] **Frontend Mobile & Web: Dọn Sạch Các Chú Thích Tàn Dư BaaS Nhầm Lẫn:**
  - Chuẩn hóa chú thích trong `feed_page.dart` (Web), `create_story_dialog.dart` (Web) và `chats_repository.dart` (Mobile) sang Go API Gateway & Go WebSocket Hub.
- [x] **Bổ Sung Kiểm Thử Tự Động End-to-End (`test_e2e.py`):**
  - Bổ sung bước kiểm thử 14d xác nhận `GET /api/v1/ai/metrics` trả về đầy đủ các trường đánh giá mô hình AI.

---

### 📍 PHA 21: Tối Ưu Hóa Tìm Kiếm & Lọc Phía Server, Bổ Sung Thống Kê Moderation Badge & Khai Tử Triệt Để Dead Code (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Admin Service: Triển Khai Server-side Filtering & Search:**
  - Nâng cấp `ListPosts`, `ListStories` và `ListCommentsModeration` trong `admin_repo.go` và `admin_handler.go`:
    - Tiếp nhận tham số `status` (`pending`, `manual_review`, `blocked`, `approved`, hoặc `all`).
    - Tiếp nhận tham số `search`: tìm kiếm linh hoạt theo từ khóa trong `caption`, `content`, `content_url` và `username`.
    - Trả về danh sách chính xác kết hợp phân trang `limit` & `offset` từ cơ sở dữ liệu.
- [x] **Backend Admin Service: Bổ Sung Endpoint Thống Kê Tổng Quan Kiểm Duyệt (Moderation Badges):**
  - Bổ sung phương thức `GetModerationSummary` trong `AdminRepository` và endpoint `GET /api/v1/admin/moderation/summary`.
  - Tổng hợp số lượng bài viết, bình luận, story theo từng nhóm trạng thái (`pending`, `manual_review`, `blocked`, `approved`) để hiển thị huy hiệu số lượng trên các Tab quản trị.
- [x] **Backend Post Service: Hỗ Trợ Lọc Video Reels Trên Bảng Tin Feed Phía Server:**
  - Bổ sung tham số `only_reels=true` vào `ListFeedPosts` (`post_repo.go`), `ListFeed` (`post_service.go`), và `post_handler.go`.
  - Sử dụng điều kiện SQL `AND (p.media ILIKE '%.mp4%' OR p.media ILIKE '%.mov%' OR p.media ILIKE '%.webm%')`, loại bỏ việc client phải tự lọc video thủ công.
- [x] **Frontend Admin Dashboard: Nâng Cấp Toàn Diện Lọc & Tìm Kiếm Phía Server:**
  - Cập nhật `apiClient.ts`: chuẩn hóa kiểu dữ liệu `AdminPost`, `AdminStory`, `ModerationSummary` và các hàm `getAdminPosts`, `getAdminStories`, `getCommentsModeration`.
  - Cập nhật `Posts.tsx`, `Comments.tsx`, `Stories.tsx`:
    - Chuyển 100% việc lọc theo Tab và từ khóa tìm kiếm sang truy vấn trực tiếp từ API Gateway (`adminApi`).
    - Hiển thị số lượng huy hiệu (badges) trực quan trên từng Tab: *Tất cả*, *Chờ AI (x)*, *Cần duyệt tay (y)*, *Bị chặn (z)*, *Đã duyệt (t)*.
    - Cơ chế an toàn Rollback UI khi xóa bài viết/bình luận/story thất bại kèm thông báo lỗi rõ ràng.
- [x] **Frontend Admin Dashboard: Khai Tử Dữ Liệu Giả Tĩnh Trong `AIEvaluation.tsx`:**
  - Loại bỏ hoàn toàn biến `fallbackMetrics` chứa thông số 91% giả lập.
  - Hiển thị cảnh báo ngoại tuyến (`Alert severity="warning"`) chân thực khi container AI Service không phản hồi.
- [x] **Frontend Mobile Client: Đấu Nối Reels & Dọn Dẹp Stubs Không Sử Dụng:**
  - Nâng cấp `GoApiClient.getFeed` và `GoDatabaseClient.getPage` truyền tham số `onlyReels: onlyReels` lên Go Backend.
  - Làm sạch các phương thức stub không sử dụng (`editMessage`, `removeMessageReaction`, `updateGroupLeader`, `watchGroupLeaderId`, `updateNickname`, `searchMessages`, `getChatMedia`) với chú thích phạm vi rõ ràng.

---

### 📍 PHA 22: Chuẩn Hóa Toàn Diện Tìm Kiếm Users/Reports, Khai Tử Mock Fallback Dashboard & Kích Hoạt Notifications Client (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Admin Service: Bổ sung Server-side Search cho Quản lý Người Dùng (`Users`):**
  - Cập nhật `ListUsers` trong `admin_repo.go` và `admin_handler.go` nhận tham số `search`.
  - Hỗ trợ tìm kiếm theo `username`, `full_name`, `email` trực tiếp từ cơ sở dữ liệu.
- [x] **Backend Admin Service: Server-side Search & Join Hồ Sơ Báo Cáo Vi Phạm (`Reports`):**
  - Cập nhật `ListReports` trong `admin_repo.go` tiếp nhận tham số `search` (tìm theo `reason`, `description`, `reporter_username`).
  - Thực hiện `LEFT JOIN profiles pr ON pr.id = r.reporter_id` trả về `reporter_username` và `reporter_avatar`, xóa bỏ triệt để hiển thị `unknown` trên UI.
- [x] **Frontend Admin Dashboard: Khai Tử Client-side Filtering & Mock Chart Data:**
  - Cập nhật `apiClient.ts` hỗ trợ tham số `search` cho `getUsers` và `getReports`.
  - Cập nhật `Users.tsx` và `Reports.tsx` chuyển 100% sang tìm kiếm trực tiếp từ server với debounce timer an toàn, loại bỏ client-side `useMemo`.
  - Cập nhật `Dashboard.tsx`: Khai tử hoàn toàn hai mảng mock data tĩnh `weeklyData` và `moderationData` (78, 12, 10), đảm bảo 100% biểu đồ phản ánh đúng thực tế cơ sở dữ liệu.
- [x] **Frontend Flutter Client: Mở Khóa Đề Xuất Người Dùng & Kích Hoạt Notifications API:**
  - Cập nhật `GoDatabaseClient.searchUsers`: cho phép truyền truy vấn rỗng để gọi API Go Gateway, khôi phục tính năng đề xuất bạn bè / người dùng mới trên Feed và Search.
  - Khai báo và đấu nối các phương thức In-app Notifications (`getNotifications`, `getUnreadNotificationsCount`, `markNotificationAsRead`, `markAllNotificationsAsRead`) trong `DatabaseClient` và `GoDatabaseClient`.
- [x] **Dọn Dẹp Triệt Để Byte Mảng Tàn Dư BaaS Trong `packages/env`:**
  - Làm sạch các file mã hóa sinh tự động `env.dev.g.dart`, `env.prod.g.dart`, `env.stg.g.dart`, gỡ bỏ hoàn toàn các hằng số byte của `supabaseUrl`, `supabaseAnonKey`, `powersyncUrl`.
- [x] **Bổ Sung Kiểm Thử Tự Động End-to-End (`test_e2e.py`):**
  - Bổ sung bước kiểm thử 14e xác nhận Admin Server-side Search cho cả Users và Reports kèm join username thành công.

---

### 📍 PHA 23: Audit Moderation Logging, Bảo Mật Upload Magic Bytes, Realtime Read Receipt, Dọn Dẹp Redundancies & Kích Hoạt Màn Hình Notifications (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Admin Service: Bổ sung Bảng & Tự Động Ghi Nhật Ký Kiểm Duyệt (`moderation_logs`):**
  - Cập nhật migration `00004_admin_schema.sql` và schema chuẩn `database_schema_complete.sql` tạo bảng `moderation_logs`.
  - Tự động ghi log chi tiết khi Admin duyệt/chặn bình luận, duyệt/chặn bài viết, duyệt/chặn story, xóa nội dung, khóa/mở khóa tài khoản hoặc giải quyết báo cáo vi phạm (`admin_repo.go`).
- [x] **Backend API Gateway: Thắt Chặt Bảo Mật & Xác Thực Magic Bytes Khi Tải Lên Media:**
  - Cập nhật endpoint `POST /api/v1/storage/upload` trong `services/gateway/cmd/server/main.go`.
  - Áp dụng giới hạn dung lượng tải lên tối đa 50MB.
  - Sử dụng `http.DetectContentType` đọc 512 bytes đầu tiên để xác thực magic bytes nội dung tệp thực tế (chỉ cho phép `image/*`, `video/*`, `application/octet-stream`), ngăn chặn tải lên tệp tin giả mạo hoặc chứa mã độc.
- [x] **Backend Chat Service: Phát Sóng Realtime Khi Đọc Tin Nhắn (`read_receipt`):**
  - Nâng cấp `UpdateLastRead` trong `services/chat/internal/service/chat_service.go`: khi người nhận đánh dấu đã đọc, WebSocket Hub tự động broadcast sự kiện `read_receipt` kèm `conversation_id`, `user_id`, `message_id` tới toàn bộ thành viên trong cuộc trò chuyện.
- [x] **Frontend Admin Dashboard: Khai Tử Unsplash Fallback & Tinh Gọn Payload Kiểm Duyệt:**
  - Cập nhật `Posts.tsx`: Loại bỏ hoàn toàn đường dẫn ảnh Unsplash tĩnh (`https://images.unsplash.com/...`), thay bằng chuỗi rỗng an toàn.
  - Cập nhật `Comments.tsx`: Khai tử kiểu `CommentModerationPayload` và hàm `saveCommentModeration` dư thừa; tinh gọn `updateModeration` gọi trực tiếp API `adminApi.updateCommentAction` với action `approve` hoặc `block`.
- [x] **Frontend Mobile Client: Xóa Thư Mục Rác & Xây Dựng Màn Hình Thông Báo (`NotificationsPage`):**
  - Xóa bỏ thư mục rỗng tàn dư `frontend/mobile_app/lib/app/notifications/`.
  - Bổ sung getter `databaseClient` vào `UserRepository` và inject `RepositoryProvider<DatabaseClient>` vào root `app.dart`.
  - Xây dựng màn hình [NotificationsPage](file:///f:/DoAnTotNghiep/frontend/mobile_app/lib/notifications/view/notifications_page.dart): tải danh sách thông báo in-app, hiển thị badge chưa đọc, phân loại icon theo sự kiện (`like`, `comment`, `follow`), hỗ trợ đánh dấu từng thông báo đã đọc hoặc đọc tất cả (`markAllNotificationsAsRead`), kèm pull-to-refresh.
  - Tích hợp nút Thông báo hình trái tim trên thanh AppBar của Bảng tin (`FeedAppBar`), cho phép người dùng mở xem thông báo chỉ với 1 chạm.

---

### 📍 PHA 24: Chuyển Dịch Nghiệp Vụ Share Post Về Backend, Realtime Typing Indicator & Dọn Sạch Thư Mục Gốc (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Chat Service & Gateway: Chuyển Dịch Toàn Bộ Nghiệp Vụ Chia Sẻ Bài Viết Về Server (`sharePost`):**
  - Mở endpoint `POST /api/v1/chats/share-post` trên Chat Service: tự động tìm/tạo cuộc trò chuyện 1-1, gửi tin nhắn đính kèm bài viết (`post_share`) kèm tin nhắn phụ (nếu có) trong 1 chu trình xử lý atomic, và phát sóng tức thời qua WebSocket Hub.
  - Mở định tuyến ưu tiên trên Go API Gateway: `POST /api/v1/posts/:id/share` tự động điều hướng sang Chat Service, mang lại sự tiện lợi và nhất quán cho RESTful API.
  - Tái cấu trúc `sharePost` trong `GoApiClient` và `GoDatabaseClient`: thay thế toàn bộ 4-5 network round-trips phức tạp ở client bằng 1 request duy nhất tới Backend.
- [x] **Backend Chat Service & Client: Kích Hoạt Toàn Diện Realtime Typing Indicator Hai Chiều:**
  - Nâng cấp `ReadPump` trong `websocket/hub.go`: tiếp nhận inbound event `typing` trực tiếp qua WebSocket connection.
  - Mở endpoint REST API: `POST /api/v1/chats/conversations/:id/typing` (nhận `is_typing: bool`).
  - WebSocket Hub tự động broadcast sự kiện `user_typing` tới toàn bộ thành viên trong cuộc trò chuyện theo thời gian thực.
  - Nâng cấp `RealtimeChannel` và `_initWebSocketListener` trong `GoDatabaseClient`: tích hợp hook `onBroadcastSent` và tự động dispatch `user_typing` tới các listening widgets, kích hoạt hiển thị "Đang nhập..." mượt mà giữa 2 thiết bị.
- [x] **Dọn Dẹp Triệt Để Thư Mục Gốc Dự Án:**
  - Di chuyển toàn bộ các file sao lưu và trích xuất tạm thời (`Đề cương đồ án tốt nghiệp_Phan Hữu Thắng - Copy.docx`, `_backup.docx`, `_backup_before_fix.docx`, `docx_text.txt`, `de_cuong_extracted.txt`) vào thư mục `legacy_docs/backup_docs/`.
  - Giữ lại duy nhất file đề cương chính thức chuẩn, giữ cho thư mục gốc của đồ án gọn gàng, chuyên nghiệp và chuẩn mực.
- [x] **Bổ Sung Kiểm Thử Tự Động End-to-End (`test_e2e.py`):**
  - Bổ sung bước kiểm thử 14f xác nhận `POST /api/v1/posts/:id/share` tạo phòng và gửi tin nhắn share post thành công.
  - Bổ sung bước kiểm thử 14g xác nhận `POST /api/v1/chats/conversations/:id/typing` gửi trạng thái gõ chữ thành công.

---

### 📍 PHA 25: Phân Quyền Trưởng Nhóm Chat, Background Cleanup Story, AI Safe Fallback & Khai Tử Dependencies Rác Frontend (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Chat Service & Client: Triển Khai Phân Quyền Trưởng Nhóm Chat (`Group Leader Authorization`):**
  - Thêm phương thức `GetConversationLeaderID` và `UpdateLeader` trong `chat_repo.go`.
  - Nâng cấp `RemoveParticipant` trong `chat_service.go`: kiểm tra nghiêm ngặt phân quyền (chỉ Leader mới được kick thành viên khác, hoặc chính thành viên tự rời nhóm).
  - Bổ sung phương thức `UpdateLeader` trong `chat_service.go`: cho phép Leader chuyển giao quyền trưởng nhóm cho thành viên khác và tự động phát sóng sự kiện `leader_updated` qua WebSocket Hub.
  - Mở route API: `PUT /api/v1/chats/conversations/:id/leader`.
  - Cập nhật `GoApiClient.updateGroupLeader` và đấu nối hàm `updateGroupLeader` trong `GoDatabaseClient`.
- [x] **Backend Post Service: Background Story Cleanup Worker & Safe AI Moderation Fallback:**
  - Bổ sung phương thức `CleanupExpiredStories` trong `post_repo.go` (xóa triệt để các Story đã hết hạn > 48 giờ).
  - Khởi chạy background goroutine định kỳ (ticker 1 giờ) trong `post/cmd/server/main.go` tự động dọn dẹp các story hết hạn, giải phóng dung lượng CSDL.
  - Nâng cấp chính sách kiểm duyệt `checkToxicityWithAI` và `checkMediaWithAI` trong `post_service.go`: khi AI Service ngoại tuyến, hệ thống tự động chuyển trạng thái bài viết/bình luận sang `manual_review` (chờ duyệt) kèm lý do rõ ràng, triệt tiêu nguy cơ lọt nội dung độc hại.
- [x] **Frontend Mobile Client: Gỡ Bỏ Triệt Để Dependencies Rác & Dead Packages:**
  - Gỡ bỏ hoàn toàn thư viện `posthog_flutter: ^5.25.1` khỏi `pubspec.yaml` và gỡ import khỏi `feed_bloc.dart`.
  - Khai tử hoàn toàn `firebase_remote_config_repository`: di chuyển package vào `legacy_docs/legacy_packages/`, gỡ bỏ dependency khỏi `pubspec.yaml`, dọn sạch việc khởi tạo và tiêm phụ thuộc trong `bootstrap.dart`, `app.dart`, `feed_bloc.dart`, `feed_bloc_mixin.dart` và các file entrypoint (`main_development.dart`, `main_production.dart`, `main_staging.dart`).
- [x] **Bổ Sung Kiểm Thử Tự Động End-to-End (`test_e2e.py`):**
  - Bổ sung bước kiểm thử 14h xác nhận API phân quyền & chuyển giao trưởng nhóm `PUT /api/v1/chats/conversations/:id/leader` thành công.

---

### 📍 PHA 26: Hoàn Thiện Biên Dịch, Chuyển Nốt Nghiệp Vụ Về Backend & Dọn Sạch Frontend/AI Service (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Go & Docker:**
  - Bổ sung `GetClaims` vào `middleware/auth.go` và cho phép cả `admin` / `moderator` trong `RequireAdmin()`; bảo vệ `/api/v1/ai/*` qua Gateway (giữ public `/health` và `/metrics`).
  - Sửa lỗi biên dịch `post_repo.go` (`pq.Array` → `string_to_array`, thêm `fmt`/`strings`), `post_handler.go` (`ErrMediaBlockedByAI`), cập nhật `Dockerfile` lên `golang:1.25-alpine` với `GOWORK=off`.
  - Bổ sung API `GET /api/v1/users/suggested`, `GET /api/v1/posts/recommended`, `GET /api/v1/stories/archived`, lọc `user_id` trên `/stories/feed`, đầy đủ endpoint chat còn thiếu (`GET /conversations/:id`, sửa tin nhắn, xóa reaction, tìm tin nhắn, lấy media chat, đổi nickname, signaling cuộc gọi `call_signal`), và declarative moderation actions (`PUT /admin/posts/:id/action`, `PUT /admin/stories/:id/action`) kèm `total` phân trang và `moderator_id` audit log.
- [x] **AI Service & E2E Test:**
  - Chuyển `moderator.py` / `media_moderator.py` sang `legacy_docs/legacy_ai/`, đọc `model_metrics.json` động, thêm `/health`, sửa CORS `Authorization` và tắt debug mặc định trong `api.py`.
  - Cập nhật `test_e2e.py` (13b, 14e RBAC, 14h tạo group trước khi đổi leader).
- [x] **Flutter Mobile/Web & Admin Dashboard:**
  - Gỡ bỏ nốt các tham chiếu sót lại của `FirebaseRemoteConfigRepository`, `Posthog`, `storage.uploadBinary` (Supabase) và `fetchTodos`; nối `GoApiClient` / `GoDatabaseClient` với các endpoint backend mới.
  - Chuẩn hóa Admin Dashboard dùng Gateway cho AI API, đồng bộ login/user info thực tế, server-side pagination, rollback lỗi, dialog chi tiết report và pass `eslint` + `tsc -b` + `vite build`.

---

### 📍 PHA 27: Rà Soát Bảo Mật Gateway, Đồng Bộ Auth & Tinh Gọn Tàn Dư Cuối Cùng (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Gateway & Services:**
  - Bảo vệ endpoint `POST /api/v1/storage/upload` bằng `middleware.AuthMiddleware(tm)` trên Go API Gateway (`:8000`), ngăn chặn upload tệp tin ẩn danh không có JWT.
  - Bổ sung lọc phía server `?type=media|file` cho `GET /api/v1/chats/conversations/:id/media` (`chat_repo.go`, `chat_service.go`, `chat_handler.go`), và đấu nối tham số `type` qua `GoApiClient` / `DatabaseClient` / `GoDatabaseClient`.
  - Loại bỏ cặp route trùng lặp `PUT /api/v1/admin/posts/:id/moderation` và `PUT /api/v1/admin/stories/:id/moderation` trên Admin Service (`admin/cmd/server/main.go`), thống nhất dùng `/action`.
- [x] **Frontend Admin Dashboard & Mobile App:**
  - Nâng cấp `apiClient.ts`, `Login.tsx` và `Layout.tsx` trên Admin Dashboard: lưu `admin_refresh_token` và tự động silent refresh token khi gặp HTTP 401 (chống văng phiên sau 15 phút).
  - Cập nhật `sign_up_cubit.dart`: thực hiện `signUpWithPassword` lấy JWT token trước rồi mới `uploadAvatarBytes` và `updateUser(avatarUrl)`, tương thích 100% với Gateway upload đã bật xác thực.
  - Gỡ bỏ các nút OAuth (`Google`/`Github`) gọi stub rỗng khỏi `login_page.dart` và xóa 3 file `firebase_options_*.dart` không sử dụng.
- [x] **Ghi chú kiến trúc thực tế (Cập nhật đồng bộ tài liệu):**
  - Hệ thống sử dụng kiến trúc **Microservices với Shared PostgreSQL Database (`public` schema)** và giao tiếp **REST/HTTP + WebSocket qua Go API Gateway (:8000)** (các file `backend/proto/*.proto` và `sqlc.yaml` hiện chỉ mang tính tham khảo thiết kế ban đầu).

---

### 📍 PHA 28: Hoàn Thiện Kiểm Duyệt AI Khi Sửa Bài, Phân Quyền Reaction & Dọn Sạch Tàn Dư Env/OAuth (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Post Service:**
  - Nâng cấp `UpdatePost` (`post_service.go`, `post_repo.go`, `post_handler.go`) tự động chạy lại kiểm duyệt AI (`checkToxicityWithAI`) khi người dùng sửa caption, cập nhật `is_blocked`, `moderation_score`, `moderation_status`, `moderation_reason` và trả về `ErrMediaBlockedByAI` nếu vi phạm.
  - Gỡ bỏ route đăng ký trùng lặp `GET /posts/saved` trong `post/cmd/server/main.go`.
- [x] **Backend Chat Service:**
  - Bổ sung kiểm tra quyền thành viên (`IsParticipant`) cho `AddReaction` và `RemoveReaction` (`chat_service.go`, `chat_handler.go`), trả về `ErrForbidden` nếu người dùng không thuộc cuộc trò chuyện.
- [x] **Frontend Mobile Client:**
  - Đấu nối tham số lọc phía server `type: 'file'` và `type: 'media'` trong `chat_files_gallery_view.dart` và `chat_media_gallery_view.dart`, loại bỏ lọc client-side.
  - Gỡ bỏ nút `ForgotPasswordButton` gọi stub rỗng khỏi `login_page.dart` và xóa dead code `loginWithGoogle()` / `loginWithGithub()` trong `login_cubit.dart`.
  - Dọn sạch các biến môi trường nhạy cảm/thừa (`FIREBASE_SERVICE_ACCOUNT`, `IOS_CLIENT_ID`, `WEB_CLIENT_ID`) khỏi `packages/env` (`env.dart`, `env.dev.dart`, `env.prod.dart`, `env.stg.dart`, xóa `env.*.g.dart`) và `app_flavor.dart`.

---

### 📍 PHA 29: Rà Soát Chốt Hạ Refresh Token, Đồng Bộ Lọc Chat Web & Silent Refresh AI Admin (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Identity Service:**
  - Cập nhật `AuthService.Refresh` (`auth_service.go`) bổ sung kiểm tra `profile.IsBlocked`, ngăn chặn tài khoản đã bị khóa xin cấp mới Access Token.
- [x] **Frontend Flutter Web App (`web_app`):**
  - Cập nhật `chats_page.dart` (`_loadMedia`, `_buildMediaTab`, `_buildDocsTab`) gọi song song `getChatMedia(..., type: 'media')` và `type: 'file'`, loại bỏ lọc `.where(...)` phía client để đồng bộ với Mobile App.
  - Dọn sạch comment tàn dư Supabase trong `stories_viewer_dialog.dart`.
- [x] **Frontend Admin Dashboard (`admin_dashboard`):**
  - Export `apiRequest` từ `apiClient.ts` và tái sử dụng trong `aiModeration.ts` (`getAiMetrics`, `predictComment`), đảm bảo mọi request tới `/api/v1/ai/*` đều tự động silent refresh token khi gặp HTTP 401.
  - Kiểm tra pass `eslint .`, `tsc -b` và `vite build`.

### 📍 PHA 30: Khắc Phục Kiểm Duyệt Media Nội Bộ Docker & Dọn Mã Nguồn Thừa Mobile (ĐÃ HOÀN THÀNH ✅)
- [x] **AI Service & Docker Compose (`ai_service`, `docker-compose.yml`):**
  - Mount read-only volume `./backend/uploads:/app/uploads:ro` và cấu hình `UPLOAD_DIR=/app/uploads`, `GATEWAY_INTERNAL_URL=http://gateway:8000` cho container `ai_service` trong `docker-compose.yml`.
  - Nâng cấp `ai_service/AIModel/media_moderation.py` với `_resolve_local_upload_path` và `_normalize_media_url`: tự động đọc trực tiếp tệp ảnh/video từ `UPLOAD_DIR` đối với mọi URL `/media/<filename>` (kể cả `localhost:8000` hay `10.0.2.2:8000` từ Mobile/Web gửi lên) hoặc fallback về `http://gateway:8000/media/...` trong mạng Docker.
- [x] **Frontend Mobile Client (`mobile_app`):**
  - Xóa bỏ các file placeholder không sử dụng: `packages/api_repository/lib/src/api_repository.dart` (và gỡ export khỏi `api_repository.dart`) cùng `lib/app/di/di.dart`.
  - Xác nhận giữ lại `FirebaseNotificationsClient` + `NotificationsRepository` do `AppBloc` và `SignUpCubit` đang sử dụng thực tế để lấy `push_token` gửi về Identity Service.

### 📍 PHA 31: Chuẩn Hóa Media Đa Nền Tảng, Hoàn Thiện Reply/Logout/Explore & Dọn Dead Code (ĐÃ HOÀN THÀNH ✅)
- [x] **Chuẩn hóa URL Media đa nền tảng (`go_api_client.dart`, `go_database_client.dart`):**
  - Bổ sung `normalizeMediaPath` (strip `localhost:8000` / `10.0.2.2:8000` thành `/media/<filename>` trước khi gửi lên Backend) và `resolveMediaUrl` (tự động map `/media/...` hoặc URL local cũ về `mediaOrigin` hiện tại của Android/Web khi hiển thị).
  - Mở rộng `_isVideoMediaUrl` hỗ trợ `.mp4`, `.mov`, `.avi`, `.webm` và extract helper `_mapUser`.
- [x] **Backend Chat Service & Client (`chat`, `go_api_client.dart`, `go_database_client.dart`):**
  - Bổ sung endpoint `GET /api/v1/chats/messages/:message_id` (`GetMessageByID` có kiểm tra quyền `IsParticipant`) và đấu nối `getRepliedMessage` thay cho stub rỗng.
- [x] **Backend Admin Service (`admin_handler.go`):**
  - Tách các hàm dùng chung `checkTextModeration`, `checkMediaModeration` và `aggregateModeration`, loại bỏ trùng lặp logic gọi AI và tính ngưỡng giữa `BatchModerateComments`, `BatchModeratePosts` và `BatchModerateStories`.
- [x] **Admin Dashboard & Web App (`admin_dashboard`, `web_app`):**
  - Cập nhật `Layout.tsx` & `apiClient.ts`: gọi `POST /api/v1/auth/logout` thu hồi `admin_refresh_token` phía server khi đăng xuất.
  - Cập nhật `explore_page.dart` (Web): gọi `getRecommendedPosts` (`/posts/recommended`) thay vì `getPage`.
- [x] **Dọn sạch Dead Code Auth trên Mobile (`mobile_app`):**
  - Xóa bỏ thư mục `lib/auth/forgot_password/`, `lib/auth/cubit/manage_password_cubit.dart`, `forgot_password_button.dart`, `auth_provider_sign_in_button.dart` và gỡ các export thừa.

### 📍 PHA 32: Chuẩn Hóa Mã Lỗi Post Service, Cấu Hình `API_BASE_URL` & Tinh Gọn Web Chat/Imports (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Post Service (`post_repo.go`, `post_service.go`, `post_handler.go`):**
  - Định nghĩa sentinel error `ErrNotFoundOrUnauthorized` cho `DeletePost`, `UpdatePost`, `DeleteComment`, `DeleteStory`.
  - Chuẩn hóa handler trả về `errcode.ErrForbidden` (HTTP 403) thay vì `errcode.ErrInternalServer` (HTTP 500) khi người dùng không có quyền hoặc nội dung không tồn tại.
- [x] **Frontend Flutter Web App (`chats_page.dart`):**
  - Thay thế heuristic suy đoán nhóm chat (`activeChat.participant.id == activeChat.id`) bằng `activeChat.chatType == ChatType.group` lấy trực tiếp từ dữ liệu Backend.
- [x] **Frontend Mobile & Web (`go_api_client.dart`, `main_*.dart`, `web_app/lib/main.dart`):**
  - Nâng cấp `GoApiClient._defaultBaseUrl()` ưu tiên đọc `String.fromEnvironment('API_BASE_URL')` trước khi fallback về `10.0.2.2:8000` / `localhost:8000`.
  - Gỡ bỏ các `import 'package:env/env.dart';` dư thừa tại `main_development.dart`, `main_production.dart`, `main_staging.dart` và `web_app/lib/main.dart`.

### 📍 PHA 33: Tích Hợp Redis Rate Limiting & Token Revocation, Đồng Bộ AI Exception & Avatar URL Frontend (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Core & Microservices (`core/cache/redis.go`, `core/middleware/ratelimit.go`, `core/errcode/errcode.go`):**
  - Xây dựng Redis RESP Client thuần Go stdlib (`cache.Client`) không phụ thuộc thư viện ngoài (`SetEX`, `Del`, `Exists`, `IncrWithExpire`).
  - Bổ sung `RateLimitMiddleware` (sử dụng Redis kèm fallback in-memory) và `TokenRevocationMiddleware` trên API Gateway (`gateway/cmd/server/main.go`): giới hạn 300 req/phút toàn cục, 30 req/phút cho `/api/v1/auth/*`, bảo vệ `POST /api/v1/posts/:id/share` bằng `AuthMiddleware`.
  - Tích hợp thu hồi Access Token tức thì vào Redis khi `Logout` (`auth_handler.go`) và khi Admin khóa/mở khóa tài khoản (`admin_handler.go`).
  - Cập nhật `docker-compose.yml` kết nối `REDIS_HOST`, `REDIS_PORT`, `REDIS_PASSWORD` cho `gateway`, `identity_service`, và `admin_service`.
- [x] **Frontend Mobile Client (`go_database_client.dart`) & Admin Dashboard (`apiClient.ts`):**
  - Sửa `GoDatabaseClient.updatePost` để rethrow `AIModerationException` thay vì nuốt lỗi khi bài viết sửa vi phạm kiểm duyệt AI.
  - Hợp nhất `_mapUsers` / `_mapUser` và `_resolveNullableUrl` cho `searchUsers`, `getPostLikers`, `getPostLikersInFollowings`, `commentsOf`, `repliedCommentsOf`, `getGroupParticipants`.
  - Làm sạch chú thích lịch sử Supabase còn sót trong `admin_dashboard/src/services/apiClient.ts`.

### 📍 PHA 34: Mở Rộng Upload Media Gateway, Chuẩn Hóa Lỗi Chat `403 Forbidden` & Khai Tử `AppFlavor`/`env` Dư Thừa (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend API Gateway (`gateway/cmd/server/main.go`):**
  - Mở rộng `allowedExts` tại `POST /api/v1/storage/upload` hỗ trợ thêm `.webm` (Reels video), âm thanh (`.m4a`, `.aac`, `.mp3`, `.wav`, `.ogg` cho voice message trong chat) và tài liệu `.pdf`.
  - Cập nhật kiểm tra magic bytes (`http.DetectContentType`) cho phép `audio/` và `application/pdf` bên cạnh `image/`, `video/`, `application/octet-stream`.
- [x] **Backend Chat Service (`chat/internal/handler/chat_handler.go`):**
  - Thêm helper dùng chung `respondChatError` tự động map `ErrUnauthorizedChat` và `ErrUnauthorizedLeader` sang `errcode.ErrForbidden` (HTTP 403) cho toàn bộ handler (`GetConversation`, `EditMessage`, `SearchMessages`, `GetChatMedia`, `UpdateNickname`, `SendCallSignal`, `UpdateLeader`, v.v.) và bỏ các đoạn check lặp ở `AddReaction` / `RemoveReaction`.
- [x] **Frontend Mobile & Web (`mobile_app`, `web_app`, `packages/shared`):**
  - Gỡ bỏ tham số `AppFlavor` không sử dụng khỏi `bootstrap.dart`, `main_development.dart`, `main_production.dart`, `main_staging.dart` và `web_app/lib/main.dart`.
  - Xóa `app_flavor.dart`, gỡ export khỏi `shared/lib/src/config/config.dart`, chuyển `packages/env` sang `legacy_docs/legacy_packages/env` và gỡ dependency `env` / `envied` khỏi `shared`, `mobile_app`, `web_app`.

### 📍 PHA 35: Hoàn Thiện Upload Token Refresh, Lọc Search `exclude_ids`, Map `createPost` & Dọn Lockfile (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Identity Service (`auth_handler.go`, `auth_service.go`, `identity_repo.go`):**
  - Bổ sung tham số `exclude_ids` (danh sách UUID cách nhau bởi dấu phẩy) cho `GET /api/v1/users/search` để loại trừ người dùng không mong muốn ngay phía server.
- [x] **Frontend Mobile & Web Client (`go_api_client.dart`, `go_database_client.dart`):**
  - Tách helper `_sendMultipartUpload` và bổ sung cơ chế silent refresh token + retry `401 Unauthorized` cho `uploadMediaBytes`.
  - Đấu nối `excludeUserIds` từ `GoDatabaseClient.searchUsers` sang `GoApiClient.searchUsers`.
  - Cập nhật `GoDatabaseClient.createPost` nhận diện `MediaType.video` / `MediaType.image` theo `_isVideoMediaUrl` và resolve URL/author đầy đủ từ response server.
- [x] **Frontend Admin Dashboard (`package-lock.json`):**
  - Làm sạch hoàn toàn cây dependency `@supabase/*` còn sót trong `package-lock.json` và xác nhận pass `npm run lint` + `npm run build`.

### 📍 PHA 36: Đồng Bộ Nhận Diện Video AI, Bảo Mật WebSocket Blacklist & Dọn Sạch Artifact BaaS (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Post Service (`post_service.go`):**
  - Cập nhật `CreatePost` nhận diện đầy đủ định dạng video `.mp4`, `.mov`, `.webm`, `.avi` (đồng bộ với `allowedExts` trên Gateway và `ListFeedPosts`) trước khi gửi `mediaType = "video"` sang `checkMediaWithAI`.
- [x] **Backend Core Middleware (`core/middleware/ratelimit.go`):**
  - Nâng cấp `TokenRevocationMiddleware` hỗ trợ trích xuất thêm query parameter `?token=` bên cạnh header `Authorization: Bearer <token>`, đảm bảo chặn tức thời kết nối WebSocket `/ws/chat` dùng token đã logout hoặc thuộc tài khoản bị khóa trên Redis.
- [x] **Dọn Sạch Artifact Tàn Dư Trên Ổ Đĩa (`admin_dashboard`, `web_app`):**
  - Xóa thư mục `frontend/admin_dashboard/node_modules/@supabase` còn sót và xác nhận pass `npm run lint` + `npm run build`.
  - Xóa các file build artifact cũ `frontend/web_app/build/web/powersync_db.worker.js` và `frontend/web_app/build/web/sqlite3.wasm`.

---

### 📍 PHA 37: Tinh Gọn Handler Dư Thừa, Chuẩn Hóa Media Type Story & Dọn Trùng Lặp Admin Dashboard (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Admin Service (`admin_handler.go`):**
  - Xóa bỏ 2 handler methods và request structs không còn route sử dụng (`UpdatePostModeration`, `UpdateStoryModeration`, `PostModerationRequest`, `StoryModerationRequest`) đã ngừng dùng từ PHA 27.
- [x] **Backend Post Service (`post_service.go`):**
  - Tách helper dùng chung `detectMediaType` để cả `CreatePost` và `CreateStory` tự động chuẩn hóa nhận diện `video` / `image` theo phần mở rộng tệp thay vì phụ thuộc hoàn toàn vào `contentType` từ client.
- [x] **Frontend Admin Dashboard (`apiClient.ts`, `Comments.tsx`, `Posts.tsx`, `Stories.tsx`, `AIEvaluation.tsx`):**
  - Đưa `getErrorMessage` vào `apiClient.ts` làm helper dùng chung, xóa bỏ 3 bản sao trùng lặp ở `Comments.tsx`, `Posts.tsx`, `Stories.tsx`.
  - Cập nhật `AIEvaluation.tsx` map màu trạng thái trực tiếp theo `result.moderation_status` từ Backend/AI thay vì hardcode ngưỡng điểm `80`/`45` ở phía client.

### 📍 PHA 38: Siết Phân Quyền Typing, Trả Về `media_type` Từ Server, Bảo Mật Upload & Cô Lập Cổng Docker (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Chat Service (`chat_service.go`, `chat_handler.go`):**
  - Bổ sung `BroadcastTyping` kiểm tra nghiêm ngặt `IsParticipant` trước khi phát sóng `user_typing` qua WebSocket Hub; cập nhật cả `OnTyping` (WebSocket) và `SetTyping` (`POST /chats/conversations/:id/typing`) dùng chung logic này và trả về `403 Forbidden` khi trái phép.
- [x] **Backend Post Service & Client (`post_repo.go`, `post_service.go`, `go_database_client.dart`):**
  - Bổ sung trường `media_type` (`"video"` / `"image"`) vào struct `Post` và tự động điền ở `PostService` qua `withPostMediaType` / `withPostsMediaType`.
  - Cập nhật `GoDatabaseClient` với `_resolveMediaType` ưu tiên đọc `media_type` từ Backend trả về trong `createPost` và `_mapPosts` (fallback `_isVideoMediaUrl`), đồng thời dọn comment BaaS cũ.
- [x] **Backend Gateway & Docker Compose (`gateway/cmd/server/main.go`, `docker-compose.yml`):**
  - Thu hẹp kiểm tra `application/octet-stream` tại `POST /api/v1/storage/upload` chỉ cho các định dạng `.mov`, `.avi`, `.m4a`, `.aac`, ngăn chặn tệp nhị phân giả mạo.
  - Chuyển các microservice nội bộ (`ai_service`, `identity_service`, `post_service`, `chat_service`, `admin_service`) từ `ports` sang `expose` trong `docker-compose.yml`, bắt buộc mọi lưu lượng bên ngoài đi qua API Gateway (`:8000`).

### 📍 PHA 39: Chuẩn Hóa Shared AI Moderation Core, Tách Lớp `AdminService`, Đồng Bộ Lỗi Chat & Tài Liệu (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Core (`core/moderation/moderation.go`):**
  - Trích xuất package dùng chung `core/moderation` chứa `Client` (`CheckText`, `CheckMedia`), `Aggregate`, `DetectMediaType`, và hằng số ngưỡng điểm tập trung (`BlockScoreThreshold = 80`, `ManualReviewScoreThreshold = 45`).
  - Tái sử dụng đồng nhất trong cả `PostService` (`services/post/internal/service/post_service.go`) và `AdminService`, loại bỏ hoàn toàn trùng lặp logic gọi AI và ngưỡng kiểm duyệt.
- [x] **Backend Admin Service (`services/admin/internal/service/admin_service.go`, `admin_handler.go`, `cmd/server/main.go`):**
  - Tách lớp nghiệp vụ `AdminService` khỏi `AdminHandler`, đồng nhất kiến trúc 3 tầng (`handler -> service -> repository`) với các microservice `identity`, `post`, `chat`.
- [x] **Frontend Mobile Client (`go_database_client.dart`):**
  - Gỡ bỏ các khối `catch (_) {}` nuốt lỗi im lặng ở các thao tác tương tác chat (`deleteMessage`, `deleteChat`, `editMessage`, `addMessageReaction`, `removeMessageReaction`, `addGroupParticipants`, `removeGroupParticipant`, `updateGroupLeader`, `updateNickname`, `updateGroupName`, `updateGroupAvatar`), giúp lỗi phân quyền (`403 Forbidden`) được truyền đúng về UI.
- [x] **Đồng Bộ Tài Liệu (`BACKEND_MIGRATION_PLAN.md`):**
  - Cập nhật ghi chú kiến trúc thực tế (`public` schema, REST/HTTP + WebSocket, `cmd/server/main.go`) tại Mục 3 để thống nhất xuyên suốt tài liệu.

---

### 📍 PHA 40: Khép Kín Blacklist Report, Thống Kê Story Bị Chặn, Dọn Package Thừa & Đồng Bộ Tài Liệu (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Admin Service (`admin_repo.go`, `admin_service.go`):**
  - Cập nhật `ResolveReportWithAction` trả về `blockedUserID` khi duyệt report khóa tài khoản người dùng (`target_type = "user"`, `delete_target = true`), và cập nhật `AdminService.ResolveReport` tự động ghi `blacklist:user:<id>` vào Redis (TTL 15 phút) để vô hiệu hóa tức thì Access Token còn hạn.
  - Cập nhật `GetDashboardStats` cộng thêm số lượng `stories WHERE is_blocked = TRUE` vào `BlockedContent`, đồng bộ thống kê vi phạm với Post và Comment.
- [x] **Frontend Mobile Client (`packages/storage/`):**
  - Di chuyển package không sử dụng `frontend/mobile_app/packages/storage/secure_storage` vào `legacy_docs/legacy_packages/secure_storage`.
- [x] **Đồng Bộ Tài Liệu (`BACKEND_MIGRATION_PLAN.md`):**
  - Cập nhật Mục 4 phản ánh đúng kiến trúc 3 tầng thực tế (`cmd/server/main.go`, `internal/handler -> service -> repository`) của các Go microservices.

### 📍 PHA 41: Dọn Dependency Sót Trong `database_client`, Chuẩn Hóa Lỗi `deleteComment` & Tinh Gọn `docker-compose.yml` (ĐÃ HOÀN THÀNH ✅)
- [x] **Frontend Mobile Client (`packages/database_client/pubspec.yaml`, `go_database_client.dart`):**
  - Gỡ bỏ tham chiếu `env` (`path: ../env` đã chuyển vào `legacy_docs/legacy_packages/env` từ PHA 34) cùng các dependencies không còn sử dụng (`dio`, `jiffy`) khỏi `database_client/pubspec.yaml`.
  - Gỡ bỏ khối `try { ... } catch (_) {}` nuốt lỗi im lặng trong `GoDatabaseClient.deleteComment`, đảm bảo lỗi phân quyền (`403 Forbidden`) và lỗi mạng được truyền đúng về UI.
- [x] **Hạ Tầng Docker (`docker-compose.yml`):**
  - Xóa khai báo named volume `media_uploads` không còn sử dụng (do `gateway` và `ai_service` bind-mount trực tiếp `./backend/uploads:/app/uploads`).

### 📍 PHA 42: Chuẩn Hóa Truyền Lỗi `sharePost` & `deleteStory` Trên Mobile Client (ĐÃ HOÀN THÀNH ✅)
- [x] **Frontend Mobile Client (`packages/database_client/lib/src/go_database_client.dart`):**
  - Gỡ bỏ khối `try { ... } catch (_) {}` nuốt lỗi im lặng trong `GoDatabaseClient.sharePost` và `GoDatabaseClient.deleteStory`, đảm bảo lỗi phân quyền (`403 Forbidden`) và lỗi mạng được truyền đúng về `PostBloc` và `StoriesBloc` để hiển thị trạng thái lỗi trên UI.

### 📍 PHA 43: Siết Chặt Lọc Tài Khoản Bị Khóa, Phân Quyền Chat & Kiểm Tra Đăng Ký (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Post Service (`post_repo.go`, `post_service.go`):**
  - Bổ sung lọc `COALESCE(pr.is_blocked, FALSE) = FALSE` trên toàn bộ truy vấn công khai (`ListFeedPosts`, `ListRecommendedPosts`, `ListActiveStories`, `ListPostsByUserID`, `SearchPosts`, `ListSavedPosts`) và chặn xem `GetPost` khi bài viết hoặc tác giả đã bị khóa.
- [x] **Backend Chat Service (`chat_repo.go`, `chat_service.go`, `chat_handler.go`):**
  - Bổ sung kiểm tra `IsParticipant` trong `UpdateLastRead` trước khi cập nhật và broadcast `read_receipt`.
  - Bổ sung `IsPostShareable` và `IsUserActive` trong `SharePost` để chặn chia sẻ bài viết đã bị khóa/không tồn tại hoặc gửi tới tài khoản đã bị khóa (`404 Not Found`).
- [x] **Backend Identity Service (`identity_repo.go`, `auth_service.go`, `auth_handler.go`):**
  - Bổ sung `UsernameExists` kiểm tra trùng `username` (case-insensitive) khi đăng ký và trả về `errcode.ErrUserAlreadyExists` thay vì lỗi `500 Internal Server Error`.
- [x] **Dọn Cache Build Cũ Frontend (`mobile_app/packages/*/build/`):**
  - Xóa các thư mục `build/` cũ chứa `native_assets.json` tàn dư của `powersync` trong `chats_repository`, `database_client`, `shared`.

### 📍 PHA 44: Phủ Kín Lọc `is_blocked`, Chuẩn Hóa Media Path Phía Server, Realtime `message_deleted` & Tinh Gọn Client (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Core & Media Normalization (`core/moderation/moderation.go`, `post_service.go`, `auth_service.go`, `chat_service.go`):**
  - Thêm helper `moderation.NormalizeMediaPath` tự động strip origin cục bộ (`localhost:8000`, `127.0.0.1:8000`, `10.0.2.2:8000`, `gateway:8000`) về `/media/<filename>` trước khi lưu CSDL ở `CreatePost`, `CreateStory`, `Register`, `UpdateProfile`, `CreateConversation`, `UpdateConversation`.
- [x] **Backend Post & Identity Service (`post_repo.go`, `auth_service.go`, `auth_handler.go`):**
  - Bổ sung lọc `COALESCE(pr.is_blocked, FALSE) = FALSE` cho `ListCommentsByPostID`, `ListRepliesByCommentID`, `ListPostLikers`, và `ListPostLikersInFollowings`.
  - Chặn xem hồ sơ hoặc follow tài khoản đã bị khóa (`IsBlocked`) trong `AuthService.GetProfile` và `AuthService.FollowToggle` (trả về `404 Not Found`).
- [x] **Backend Chat Service (`chat_repo.go`, `chat_service.go`, `chat_handler.go`):**
  - Bổ sung `ErrMessageNotFoundOrUnauthorized` (`403 Forbidden`) khi xóa tin nhắn không tồn tại/không có quyền và phát sóng sự kiện realtime `message_deleted` qua WebSocket Hub.
  - Bổ sung kiểm tra `IsParticipant` trước khi thực thi `DeleteConversation`.
- [x] **Frontend Mobile Client (`go_database_client.dart`, `user_repository.dart`):**
  - Trích xuất helper `_mapMessage` đồng bộ mapping `type` (`MessageType`) và `replyMessageId` cho `messagesOf`, `_mapMessages`, `getRepliedMessage` và WebSocket `new_message` / `message_updated` / `message_deleted`.
  - Gỡ bỏ 2 method dead code `logInWithGoogle()` và `logInWithGithub()` khỏi `UserRepository`.

### 📍 PHA 45: Gom Stories Feed Chống N+1, Gỡ Tàn Dư Firebase & Dọn Sạch Dead Code Auth/Storage (ĐÃ HOÀN THÀNH ✅)
- [x] **Stories Feed & Loại bỏ `StoriesStorage` (`stories_bloc.dart`, `stories_repository.dart`):**
  - Cập nhật `StoriesBloc._onStoriesFetchUserFollowingsStories` gọi 1 lần duy nhất `getStories(userId: '')` (`GET /api/v1/stories/feed`) thay cho vòng lặp N+1 `getFollowings()` + `mergedStories(authorId)`.
  - Gỡ bỏ `StoriesStorage`, `SeenStories`, `rxdart`, và `storage` khỏi `stories_repository`, tin hoàn toàn vào trạng thái `is_seen` từ `story_views` trên Go Backend.
- [x] **Gỡ bỏ Firebase & `firebase_notifications_client` (`pubspec.yaml`, `bootstrap.dart`, `main_*.dart`):**
  - Thêm `LocalNotificationsClient` nhẹ vào `packages/notifications_client/notifications_client` thay thế `FirebaseNotificationsClient` (chuyển vào `legacy_docs/legacy_packages/firebase_notifications_client`).
  - Gỡ bỏ `firebase_core`, `firebase_messaging`, `firebase.json` và `Firebase.initializeApp()` khỏi `bootstrap.dart` và 3 entrypoint Mobile.
- [x] **Dọn sạch Stub OAuth & Email-Link (`authentication_client`, `go_authentication_client`, `user_repository`, `login_cubit.dart`, `login_state.dart`):**
  - Gỡ bỏ toàn bộ 10 hàm stub no-op (`logInWithGoogle`, `logInWithGithub`, `logInWithApple`, `logInWithFacebook`, `logInWithTwitter`, `sendPasswordResetEmail`, `resetPassword`, `sendLoginEmailLink`, `isLogInWithEmailLink`, `logInWithEmailLink`) cùng các exception và `LogInSubmissionStatus` thừa.

### 📍 PHA 46: Đồng Bộ Contract ChatInbox, Hỗ Trợ Multi-Media Post & Dọn Tàn Dư Android/Firebase (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Chat Service (`chat_repo.go`):**
  - Cập nhật `Conversation` và `ListConversations` trả về thêm `last_message`, `unread_messages_count`, và object `participant` (`id`, `username`, `full_name`, `avatar_url`) cho cả hội thoại 1-1 lẫn nhóm chat.
- [x] **Backend Core & Post Service (`core/moderation/moderation.go`, `post_service.go`):**
  - Thêm `NormalizeMediaInput` và `CheckMediaList` hỗ trợ chuẩn hóa đường dẫn (`/media/<filename>`) và kiểm duyệt AI cho cả chuỗi URL đơn lẫn mảng JSON nhiều ảnh/video từ Mobile `FeedBloc`.
  - Cập nhật `withPostMediaType` nhận diện `video` chính xác ngay cả khi `posts.media` lưu dạng mảng JSON.
- [x] **Frontend Mobile Client (`go_database_client.dart`, `feed_bloc.dart`, `feed_bloc_mixin.dart`):**
  - Đồng bộ `GoDatabaseClient.chatsOf` với model `ChatInbox` thực tế (`participant`, `lastMessage`, `unreadMessagesCount`, `leaderId`) và gắn `_chatsController` / `_chatsCache` cập nhật `lastMessage` realtime khi nhận WebSocket `new_message`.
  - Gỡ bỏ `catch (_) { return ''; }` nuốt lỗi im lặng ở `uploadMedia`, `uploadMediaBytes`, và `uploadStoryMedia` để lỗi upload được truyền về UI.
  - Đổi tên `insertSponsoredBlocks` -> `appendFeedFooter` cho đúng bản chất hiển thị.
- [x] **Dọn Tàn Dư Firebase/Android & Build Cache (`android/app/`, `packages/build/`):**
  - Gỡ bỏ plugin `com.google.gms.google-services` khỏi `android/app/build.gradle.kts` và xóa các file `google-services.json` dư thừa (`app/`, `src/development/`, `src/staging/`).
  - Xóa thư mục build cache cũ `frontend/mobile_app/packages/build/`.

### 📍 PHA 47: Chuyển Story Grouping & Feed `has_more` Về Backend, Dọn Dead Code & Stub Push Token (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Post Service (`post_service.go`, `post_handler.go`):**
  - Nâng cấp `ListFeed` trả về `has_more` chính xác từ server (`limit + 1` lookahead), loại bỏ việc client tự đoán phân trang.
  - Bổ sung `StoryGroup` và `ListGroupedStories` cùng query `?grouped=true` trên `GET /api/v1/stories/feed`: gom nhóm story theo tác giả và sắp xếp thứ tự chuẩn (chính chủ -> chưa xem -> đã xem hết) ngay phía Backend.
- [x] **Frontend Mobile & Web (`go_api_client.dart`, `database_client.dart`, `go_database_client.dart`, `stories_repository.dart`, `stories_bloc.dart`, `stories_carousel.dart`, `feed_bloc_mixin.dart`, `timeline_bloc.dart`):**
  - Đấu nối `getFeedPage` (dùng `has_more` từ server) cho `FeedBlocMixin` và `TimelineBloc`, đổi tên `withSponsoredBlocks` -> `withFooter`.
  - Đấu nối `getGroupedStories()` cho `StoriesBloc` (Mobile) và `StoriesCarousel` (Web), loại bỏ hoàn toàn logic tự gom nhóm và sắp xếp story ở phía client.
- [x] **Dọn Sạch Dead Code & Tàn Dư (`mobile_app`, `admin_dashboard`):**
  - Xóa file UI demo rác `lib/chats/widgets/fun.dart` (`FunView`) và nhánh parse `shared_post_media` legacy trong `chat_bloc.dart`.
  - Gỡ bỏ hoàn toàn 2 package stub `notifications_client` và `notifications_repository` (chuyển sang `legacy_docs/legacy_packages/`), dọn luồng `LocalNotificationsClient` / `pushToken` no-op khỏi `app_bloc.dart`, `app.dart`, `sign_up_cubit.dart`, `sign_up_page.dart`, `main_*.dart`, và `pubspec.yaml`.
  - Xóa thẻ `<meta-data android:name="com.google.firebase.messaging.default_notification_channel_id" .../>` còn sót trong `AndroidManifest.xml` và bỏ email fallback tĩnh `admin@instagram.com` trong `admin_dashboard/src/components/Layout.tsx`.

### 📍 PHA 48: Chuẩn Hóa Multi-Media Post, Đồng Bộ `likes_count`, Bảo Vệ Admin Gateway & Dọn Sót Frontend (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Post Service (`post_repo.go`, `post_service.go`, `post_handler.go`):**
  - Bổ sung trường `media_urls` (`[]string`) vào struct `Post` và tự động trích xuất từ `moderation.NormalizeMediaInput` trong `withPostMediaType`, giúp client dùng đồng nhất cho cả bài viết 1 ảnh/video lẫn mảng JSON nhiều media.
  - Nâng cấp `ToggleLike` trả về thêm `likes_count` thực tế từ CSDL bên cạnh `is_liked`.
- [x] **Backend API Gateway & Admin Service (`gateway/cmd/server/main.go`, `admin_handler.go`):**
  - Bổ sung `AuthMiddleware` + `RequireAdmin()` ngay tại API Gateway cho nhóm route `/api/v1/admin/*path` và `/api/v1/admin` (bảo vệ nhiều lớp).
  - Chuẩn hóa response của `UpdateCommentAction`, `UpdatePostAction`, `UpdateStoryAction` qua `buildModerationActionResponse` trả về đầy đủ `is_blocked`, `moderation_status`, `moderation_reason` (và `moderation_score` cho Post/Story).
- [x] **Frontend Admin Dashboard (`ModerationScoreChip.tsx`, `apiClient.ts`, `Comments.tsx`, `Posts.tsx`, `Stories.tsx`):**
  - Tách component dùng chung `ModerationScoreChip` map màu theo `moderation_status` từ Backend, xóa bỏ hoàn toàn ngưỡng hardcode `80`/`45` và fallback điểm `90` ở 3 trang quản trị.
  - Cập nhật `Comments.tsx`, `Posts.tsx`, `Stories.tsx` đọc trực tiếp kết quả `ModerationActionResult` từ server thay vì tự bịa giá trị optimistic trên client.
- [x] **Frontend Mobile & Web (`go_api_client.dart`, `go_database_client.dart`, `create_post_page.dart`, `post_detail_page.dart`):**
  - Thêm helper `_extractPostMediaList` trong `GoDatabaseClient` hỗ trợ `media_urls` và JSON array cho cả `createPost` và `_mapPosts`; đồng bộ `_likesCountCache` theo `likes_count` từ `toggleLike`.
  - Sửa lỗi biến `postId` chưa khai báo trong `web_app/.../create_post_page.dart` và xóa nhánh style `comment.isBlocked` dư thừa trong `web_app/.../post_detail_page.dart`.

### 📍 PHA 49: Khắc Phục Lỗi Build Backend & AI Scoring (`chat_handler.go`, `admin_service.go`, `chat_repo.go`, `api.py`) (ĐÃ HOÀN THÀNH ✅)
- [x] **Chat Handler (`services/chat/internal/handler/chat_handler.go`):** Thay thế `errcode.ErrNotFound` không tồn tại bằng `errcode.ErrPostNotFound` / `errcode.ErrConversationNotFound` để service compile sạch.
- [x] **Admin Service (`services/admin/internal/service/admin_service.go`):** Sửa kiểu trả về `ListReports`/`CreateReport` từ `*repository.Report` -> `*repository.ReportItem` và count từ `int` -> `int64` khớp với `AdminRepository`.
- [x] **Chat Repository (`services/chat/internal/repository/chat_repo.go`):** Sửa `c.type IN ('direct', 'one-on-one')` -> `c.type::text = 'one-on-one'` tránh lỗi PostgreSQL enum `SQLSTATE 22P02`.
- [x] **AI Service (`ai_service/AIModel/api.py`):** Sửa `calculate_toxicity_score` xử lý đúng cả mảng 2D `(1, 6)` lẫn danh sách 2D `(6, 1, 2)` từ `predict_proba`, tránh luôn rơi vào `except` trả 90.

### 📍 PHA 50: Bảo Mật Token, Refresh Rotation & WebSocket Hub (ĐÃ HOÀN THÀNH ✅)
- [x] **JWT (`core/token/jwt.go`):** Bổ sung `ID` (`jti` UUID) cho cả Access Token và Refresh Token.
- [x] **Identity (`identity_repo.go`, `auth_service.go`):** Hash Refresh Token bằng `cache.HashToken` khi lưu/tra cứu/thu hồi; bọc `Refresh` token rotation (`SELECT FOR UPDATE` + `UPDATE revoked` + `INSERT`) trong transaction nguyên tử `RotateRefreshToken`; kiểm tra lỗi `SaveRefreshToken` ở `Register`/`Login`.
- [x] **Chat WebSocket (`hub.go`, `chat_handler.go`, `chat/cmd/server/main.go`):** Sửa data race `h.mu.RLock()` khi `delete` trong `broadcast` sang `h.mu.Lock()`; đóng kết nối cũ khi trùng `UserID` và kiểm tra `existing == client` khi `unregister`; tiêm Redis client vào `ChatHandler` để kiểm tra blacklist token/user ngay khi handshake `/ws/chat`.
- [x] **Docker Compose (`docker-compose.yml`):** Bổ sung biến môi trường `REDIS_HOST`, `REDIS_PORT`, `REDIS_PASSWORD` và `depends_on: redis` cho `post_service` và `chat_service`.

### 📍 PHA 51: Siết Chặt Bảo Mật Endpoint, PII, IDOR, SSRF & SQL (ĐÃ HOÀN THÀNH ✅)
- [x] **Gateway & Routes (`gateway/cmd/server/main.go`, `identity/cmd/server/main.go`, `post/cmd/server/main.go`):** Bật `SetTrustedProxies(nil)`, thêm header bảo mật (`X-Content-Type-Options: nosniff`, `Content-Security-Policy: default-src 'none'`) cho `/media`, bắt buộc `AuthMiddleware` cho `/api/v1/reports`, `POST /api/v1/auth/logout`, và `GET /api/v1/stories/feed`.
- [x] **Chống rò rỉ PII (`identity_repo.go`, `auth_service.go`, `chat_handler.go`):** Gắn `omitempty` và loại bỏ `email`/`push_token` khỏi các endpoint công khai (`SearchUsers`, `GetFollowers`, `GetFollowing`, `GetSuggestedUsers`, `GetProfile` khi xem người khác); đổi `fromUsername` trong `SendMessage`/`SharePost` từ `claims.Email` sang `currentUserID.String()`.
- [x] **Phân quyền & IDOR (`post_service.go`, `chat_service.go`, `admin_repo.go`):** `UpdatePost` kiểm tra quyền sở hữu và re-moderate cả caption lẫn media hiện có (không tự reset trạng thái `blocked`); `UpdateConversation` và `AddParticipants` kiểm tra `leader_id` (và `group`-only); `AddReaction`/`RemoveReaction` luôn tra `conversation_id` từ DB theo `message_id`; `SetUserBlocked` chặn tự khóa chính mình và chặn khóa tài khoản `admin`.
- [x] **Rate Limit & SSRF (`core/middleware/ratelimit.go`, `ai_service/AIModel/media_moderation.py`):** Thêm goroutine dọn dẹp định kỳ `localCounters` hết hạn; thêm `_validate_safe_url` chặn private/loopback/link-local IP chống SSRF.
- [x] **SQL Guards (`post_repo.go`, `chat_repo.go`):** Chặn tương tác (`ToggleLike`, `CreateComment`, `ToggleSavePost`, `RecordStoryView`) lên post/story đã bị khóa hoặc hết hạn; lọc đối tác bị khóa khỏi `ListConversations` 1-1 và kiểm tra `is_blocked = FALSE` khi tạo/thêm thành viên chat.

### 📍 PHA 52: Chuẩn Hóa Xử Lý Lỗi & Không Lộ Raw SQL (ĐÃ HOÀN THÀNH ✅)
- [x] **Handlers (`auth_handler.go`, `post_handler.go`, `chat_handler.go`, `admin_handler.go`):** Thay thế toàn bộ thông báo lỗi thô `err.Error()` ở phản hồi `500 Internal Server Error` bằng thông báo chung; map đúng mã lỗi `ErrUserBlocked` (403), `ErrUserNotFound` (404), `ErrPostNotFound` (404), `ErrMessageNotFoundOrUnauthorized` (403); validate `offset >= 0` và `target_type` hợp lệ khi tạo report.
- [x] **Repositories (`chat_repo.go`, `admin_repo.go`):** `EditMessage` trả về `ErrMessageNotFoundOrUnauthorized` khi `sql.ErrNoRows`; `AdminRepository` kiểm tra và trả về lỗi `QueryRowContext` thay vì nuốt lỗi im lặng.

### 📍 PHA 53: Transaction Nguyên Tử & Dọn Dẹp File Media (ĐÃ HOÀN THÀNH ✅)
- [x] **Transactions (`post_repo.go`, `chat_repo.go`):** Bọc `ToggleLike`, `CreateComment`, `ToggleSavePost`, `CreateMessage` (+ cập nhật `conversations.updated_at`), và `AddParticipants` trong `db.BeginTx`.
- [x] **Media Cleanup (`post_repo.go`):** Thêm `removeUploadedMediaFiles` tự động xóa file vật lý trong `UPLOAD_DIR` khi `DeletePost` và `DeleteStory` thành công.

### 📍 PHA 54: Dọn Dead Code Backend & Nâng Cấp Production AI Server (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Cleanup:** Xóa thư mục `backend/proto/`, `backend/init-db.sql`, `backend/docker-compose.infra.yaml`, và toàn bộ `services/*/sqlc.yaml` + `services/*/sql/` không còn sử dụng.
- [x] **Dead Code Removal (`post_handler.go`, `admin_repo.go`):** Xóa nhánh `if idStr == "saved"` unreachable trong `GetPost` và wrapper `ResolveReport()` thừa.
- [x] **AI Service Production (`ai_service/AIModel/requirements.txt`, `Dockerfile`):** Thêm `gunicorn` và chuyển `CMD` từ Flask dev server sang `gunicorn -w 2 -b 0.0.0.0:5000 --timeout 60 api:app`.

### 📍 PHA 55: Dọn Dead Code Mobile, Web & Admin Dashboard (ĐÃ HOÀN THÀNH ✅)
- [x] **Mobile Dead Files & Dependencies:** Xóa `chat_bloc.g.dart` (cùng `@JsonSerializable`/`fromJson`/`toJson` thừa ở `chat_state.dart`), `voice_message_bubble.dart` trùng, `voice_recorder_input.dart`, `story_poll_widget.dart`, thư mục `network_error/`, và các dependency thừa (`fast_immutable_collections`, `flutter_gen`, `get_it`) trong `pubspec.yaml`.
- [x] **Android & Localization Cleanup (`settings.gradle.kts`, `AndroidManifest.xml`, `locale_selector.dart`):** Gỡ plugin `com.google.gms.google-services`, intent filter `FLUTTER_NOTIFICATION_CLICK`, và lựa chọn `Locale('ru', 'RU')` không có file dịch `app_ru.arb`.
- [x] **Web & Admin (`feed_page.dart`, `stories_carousel.dart`, `Reports.tsx`):** Hiển thị `SnackBar` báo lỗi khi `_likePost` thất bại thay vì nuốt lỗi im lặng; dùng `!group.hasUnseen` từ Backend thay cho `stories.every((s) => s.seen)`; cập nhật trạng thái report trên `Reports.tsx` sau khi server xác nhận thành công.

### 📍 PHA 56: Chuẩn Hóa Logic Frontend & BLoC (ĐÃ HOÀN THÀNH ✅)
- [x] **Sign Up Avatar (`sign_up_page.dart`, `sign_up_form.dart`, `password_text_field.dart`):** Truyền `avatarFile` xuyên suốt tới `PasswordTextField` để nhấn Enter/Done khi nhập mật khẩu không bị mất ảnh đại diện.
- [x] **Feed Pagination & Reels (`feed_bloc.dart`, `feed_bloc_mixin.dart`):** `FeedRecommendedPostsPageRequested` truyền đúng `offset: currentPage * feedPageLimit`, cập nhật `hasMore` và `page`; xóa bộ lọc `where((post) => post.media.isReel)` dư thừa ở client khi server đã lọc `only_reels=true`.
- [x] **Notifications BLoC (`notifications_cubit.dart`, `notifications_state.dart`, `notifications_page.dart`):** Tách toàn bộ lời gọi `DatabaseClient` và quản lý trạng thái khỏi widget sang `NotificationsCubit` chuẩn kiến trúc BLoC.

### 📍 PHA 57: Vá Lỗi Compile/Runtime Backend, Đồng Bộ Media Cleanup & Dọn Dư Thừa Web/Makefile (ĐÃ HOÀN THÀNH ✅)
- [x] **Admin Service (`admin_repo.go`, `admin_service.go`, `admin_handler.go`):** Bổ sung import `"errors"` còn thiếu (lỗi compile), map sentinel errors (`ErrSelfBlock`, `ErrCannotBlockAdmin`, `ErrUserNotFound`) sang `403`/`404` thay vì `500`, validate `ResolveReport` status (`approved`/`rejected`), chuẩn hóa `BatchModeratePosts` dùng `moderation.NormalizeMediaInput` + `CheckMediaList`, và clamp `limit`/`offset` qua `parsePagination`.
- [x] **Chat Service & WebSocket (`hub.go`, `chat_repo.go`, `chat_service.go`, `chat_handler.go`):** Giữ `RLock` trong `SendToUser` khi gửi qua `client.Send` tránh panic `send on closed channel`; validate `message_type` enum (`normalizeMessageType`); map `sql.ErrNoRows` sang `404`; bổ sung phân trang `limit`/`offset` cho `ListConversations`; hỗ trợ batch `recipient_ids` cho `SharePost`; và clamp `offset >= 0` cho `ListMessages`/`SearchMessages`/`GetChatMedia`.
- [x] **Post Service & Gateway (`post_repo.go`, `post_handler.go`, `gateway/cmd/server/main.go`):** Cập nhật `removeUploadedMediaFiles` hỗ trợ JSON `[]string`; clamp `limit`/`offset` qua `parsePagination` trên toàn bộ endpoint; fail-closed khi `file.Open()` lỗi ở `/api/v1/storage/upload`.
- [x] **Docker, AI Service & Migrations (`docker-compose.yml`, `media_moderation.py`, `requirements.txt`, `Makefile`, `00004_admin_schema.sql`):** Mount `./backend/uploads:/app/uploads` + `UPLOAD_DIR=/app/uploads` cho `post_service` và `admin_service`; thêm `healthcheck` cho `ai_service`; bỏ `version: "3.8"` lỗi thời; bổ sung `"is_safe"` và xóa `extract_media_items` dead code trong `media_moderation.py`; chuyển `opencv-python` sang `opencv-python-headless`; dọn target `infra`/`sqlgen` thừa trong `backend/Makefile` và bổ sung `DROP TABLE IF EXISTS moderation_logs` vào `-- +goose Down`.
- [x] **Frontend Cleanup (`web_app/pubspec.yaml`, `go_api_client.dart`, `api_repository/pubspec.yaml`):** Gỡ 19 dependencies không sử dụng khỏi `web_app/pubspec.yaml`; sửa `sendTypingStatus` ưu tiên WebSocket và chỉ fallback HTTP khi chưa kết nối WS; cập nhật mô tả `api_repository/pubspec.yaml`.

### 📍 PHA 58: Vá Lỗi Compile Backend, Dùng Chung Media Cleanup Cho Admin & Dọn Dư Thừa (ĐÃ HOÀN THÀNH ✅)
- [x] **Sửa lỗi compile (`post_service.go`, `admin_service.go`):** Sửa `ModerationScore` -> `ToxicityScore` trong `moderation.TextResult` tại `UpdatePost`; cập nhật `BatchModeratePosts` nhận đúng 2 giá trị trả về từ `moderation.NormalizeMediaInput` và truyền `(mediaURLs, "image")` vào `CheckMediaList`.
- [x] **Shared Media Cleanup (`core/moderation/media_cleanup.go`, `post_repo.go`, `admin_repo.go`):** Tách `RemoveUploadedMediaFiles` thành helper dùng chung trong `core/moderation`; cập nhật `PostRepository` (`DeletePost`, `DeleteStory`) và `AdminRepository` (`DeletePost`, `DeleteStory`, `ResolveReportWithAction`) tự động xóa file vật lý trong `UPLOAD_DIR` sau khi xóa/commit bản ghi DB.
- [x] **Dọn dư thừa & kiểm thử (`web_app`, `backend`):** Xóa file IDE cũ `frontend/web_app/flutter_instagram_web.iml`; cài đặt Go 1.27.4 (`windows/amd64`) và xác nhận `go vet` + `go build` pass toàn bộ 6 modules (`core`, `gateway`, `identity`, `post`, `chat`, `admin`), cùng `eslint .` + `tsc -b --noEmit` pass trên `admin_dashboard`.

### 📍 PHA 59: Tổng Kiểm Toán Toàn Diện (100% Codebase Audit) & Khép Kín Toàn Bộ Lỗ Hổng Còn Sót (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Admin, Chat, Identity & Migrations (`admin_repo.go`, `admin_service.go`, `admin_handler.go`, `chat_repo.go`, `chat_service.go`, `chat_handler.go`, `hub.go`, `identity_repo.go`, `auth_service.go`, `auth_handler.go`, `00002_post_schema.sql`):**
  - `AdminRepository`: Kiểm tra và trả lỗi DB thay vì nuốt lỗi ở `GetDashboardStats` và `GetModerationSummary`; trả về `ErrReportNotFound` (404) khi report không tồn tại trong `ResolveReportWithAction`; bổ sung kiểm tra `ErrSelfBlock` và `ErrCannotBlockAdmin` khi xử lý report khóa tài khoản user; kiểm tra lỗi DB trước khi tăng bộ đếm trong `BatchModerate*`; xóa `c.Status(http.StatusOK)` thừa trong `CreateReport`.
  - `ChatService` & `Hub`: Chuẩn hóa sentinel errors `ErrUserUnavailable` (404) và `ErrInvalidChatOperation` (400) trong `respondChatError`; xóa `WSMessage` và kênh `broadcast` dead code trong `hub.go`.
  - `IdentityService`: Chuyển `UpdateProfileRequest` sang `*string` cho phép xóa trắng `bio`/`full_name`; xóa `GetRefreshToken` thừa.
  - Bổ sung `idx_stories_moderation_status` vào `00002_post_schema.sql`.
- [x] **AI Service, Docker & Env (`api.py`, `docker-compose.yml`, `backend/.env*`):**
  - Xóa `PredictionHandler` và `start_background_workers` dead code khỏi `ai_service/AIModel/api.py`.
  - Gỡ bỏ `REDIS_*` / `depends_on: redis` không sử dụng khỏi `post_service` trong `docker-compose.yml` và gỡ `*_GRPC_PORT` khỏi `backend/.env*`.
- [x] **Admin Dashboard (`App.tsx`, `nginx.conf`, `vite.config.ts`, `apiClient.ts`, `Dashboard.tsx`, `.env`):**
  - Xác thực JWT & quyền admin với backend khi mount `ProtectedLayout` thay vì chỉ kiểm tra `localStorage`.
  - Cấu hình Nginx `/api/` & `/media/` proxy và Vite dev proxy, chuẩn hóa `API_BASE_URL` mặc định `/api/v1`, xóa `VITE_AI_API_URL` thừa.
  - Hiển thị `Alert` lỗi trên `Dashboard.tsx` thay vì nuốt lỗi im lặng; xóa `src/assets/` và `public/icons.svg` thừa.
- [x] **Web App (`web_app`):**
  - Vá 4 lỗi biên dịch/tàn dư (`docsOnly` -> `_chatDocs`, `fileExtension` trong `edit_profile_page.dart`, import `flutter_bloc`/`stories_repository` trong `stories_viewer_dialog.dart`, thêm `hasUnseen` vào `UserStoriesGroup`).
  - Xóa các biến `path`/`storagePath` dư thừa và sửa upload chat từ `.bin` sang đúng phần mở rộng thực tế (`.m4a`, `.jpg`, tên file gốc).
  - Gỡ bỏ `hydrated_bloc`, `api_repository`, `app_ui` không sử dụng khỏi `web_app/pubspec.yaml` & `main.dart`, xóa thư mục rỗng `lib/src/app/theme/`.
- [x] **Mobile App & Packages (`mobile_app`):**
  - `GoApiClient`: Ném `AIModerationException` cho cả mã lỗi `50002` và `50003` (`ErrMediaBlockedByAI`).
  - `GoAuthenticationClient`: Xóa token cũ khi `_restoreSession` gặp `401`/`403`.
  - `SearchRepository`: Truyền `excludeUserIds` xuống `_databaseClient.searchUsers`, đưa vào khóa cache và không cache `Future` bị lỗi.
  - `GoDatabaseClient` & BLoCs: Chuẩn hóa `updatePost`, `sendMessage`, `editMessage` map từ response server; sửa `NotificationsCubit.markAsRead` tránh trừ trùng `unreadCount`; sửa `UserProfileBloc` tải đầy đủ profile cho chính chủ; bỏ `await` thừa ở `ChatBloc`; chuyển các method stub trên `DatabaseClient` sang `abstract`; gỡ bỏ các dependencies không sử dụng trong 7 `packages/*/pubspec.yaml`.
- [x] **Đồng Bộ Tài Liệu (`BACKEND_MIGRATION_PLAN.md`):**
  - Cập nhật Mục 1–5 loại bỏ toàn bộ tham chiếu cũ (`gRPC`, `proto/`, `sqlc`, `core/uow/`, `docker-compose.infra.yaml`, `database_schema_master.sql`) để tài liệu khớp 100% với mã nguồn thực tế.

---

### 📍 PHA 60: Kiểm Toán Toàn Diện 6 Phân Hệ Song Song & Khép Kín Toàn Bộ Lỗ Hổng (ĐÃ HOÀN THÀNH ✅)
- [x] **Backend Core & Cross-Service (`core/config/config.go`, `core/middleware/auth.go`, `services/*/cmd/server/main.go`):**
  - Trích xuất `core/config` (`GetEnv`, `GetEnvInt`, `ParsePagination`, `OpenPostgresPool`), loại bỏ code trùng lặp tại cả 5 services.
  - Đọc `JWT_ACCESS_DURATION_MINUTES` và `JWT_REFRESH_DURATION_DAYS` từ env thay cho hardcode `15`/`7`.
  - Bật `TokenRevocationMiddleware` đồng bộ trên `identity`, `post`, `admin` (ngoài `gateway` và `chat`).
  - Sửa `CORSMiddleware` không gửi đồng thời `*` và `Access-Control-Allow-Credentials: true`; xóa binary `backend/services/gateway/server.exe`.
- [x] **Backend Identity, Post, Chat, Admin (`identity_repo.go`, `auth_service.go`, `post_repo.go`, `chat_repo.go`, `chat_service.go`, `chat_handler.go`, `admin_repo.go`, `admin_service.go`, `admin_handler.go`):**
  - **Identity:** Chuẩn hóa email lowercase, hỗ trợ cập nhật `username` có kiểm tra trùng trên `PUT /api/v1/users/me`, lọc `is_blocked = FALSE` trong `GetFollowersCount`/`GetFollowingCount`, trả slice rỗng `[]` thay vì `null`, truyền lỗi DB trong `GetProfile`.
  - **Post:** Bổ sung `is_saved` trên mọi query bài viết, sửa `COALESCE(n.title, '')` tránh crash 500 trên `ListNotifications`, kiểm tra `repliedToCommentID` thuộc đúng `postID`, trả slice rỗng `[]`, và gỡ bỏ cron xóa cứng story quá 48h làm mất `ListArchivedStories`.
  - **Chat:** Trả `from_username` thực tế thay cho UUID, gắn `reactions`/`attachment_url`/`shared_post_id` vào `Message`, kiểm tra `convoType` và số lượng thành viên `one-on-one`, tự chuyển `leader_id` khi trưởng nhóm rời nhóm, kiểm tra `RowsAffected` ở `UpdateNickname`, sửa mapping lỗi `respondChatError`.
  - **Admin:** Kiểm tra `RowsAffected` trước khi ghi `moderation_logs`, validate `status` trên `ListReports`, kiểm tra `Reachable` trong `BatchModeratePosts`/`BatchModerateStories`, trả slice rỗng `[]`.
- [x] **Frontend Admin Dashboard (`App.tsx`, `apiClient.ts`, `Dashboard.tsx`, `Posts.tsx`, `Stories.tsx`, `Comments.tsx`, `Reports.tsx`, `index.html`):**
  - Vá lỗi ESLint `react-hooks/set-state-in-effect` trong `App.tsx` và xóa `admin_refresh_token` khi session hết hạn.
  - Bổ sung tab lọc trạng thái trên `Reports.tsx`, `await` trước khi đóng dialog, refetch sau khi duyệt/xóa trên `Posts`/`Stories`/`Comments` để đồng bộ `total` và tab lọc, xóa cột `"Nhãn AI"` chết ở `Comments.tsx`, đọc `resJson?.error` từ AI service, sửa nhãn `"Nội dung bị chặn"` trên `Dashboard.tsx`.
- [x] **Frontend Mobile & Web (`shared`, `user_repository`, `api_repository`, `database_client`, `mobile_app`, `web_app`):**
  - Sửa bug `Message.fromJson` đảo điều kiện `attachments` và thêm `MessageType.postShare`; bổ sung `import 'dart:io'` cho `user_repository`.
  - Đồng bộ `updateProfile` (`username`), `sendMessage` (`attachment_url`), `_mapMessage` (`sender`, `reactions`, `replyMessageAttachmentUrl`, `sharedPostId`), chống trùng lặp cache với WebSocket `new_message`.
  - Memoize `GoRouter` trong `AppView`, sửa shadowing `postId` trong `FeedPageController`, xóa `chat_floating_date_separator.dart` thừa, bỏ payload legacy `'__image_media__'` trên `web_app/create_post_page.dart`, và đổi `MessageType.file` -> `MessageType.text` trên `web_app/chats_page.dart`.
- [x] **AI Service & Schema (`ai_service/AIModel/*`, `database_schema_complete.sql`, `00001_identity_schema.sql`):**
  - Gỡ bỏ `pandas` khỏi `requirements.txt`, `curl` khỏi `Dockerfile`, entry cũ khỏi `.dockerignore`, và xóa `.pyc` thừa.
  - Xóa `moderation_status_enum` không dùng trong `database_schema_complete.sql` và bổ sung `DROP FUNCTION IF EXISTS set_updated_at()` vào `00001_identity_schema.sql`.

---

> 💡 **Ghi nhớ:** Toàn bộ **Đợt 1 (PHA 49–53)**, **Đợt 2 (PHA 54–56)**, **Tổng kiểm toán PHA 59**, và **Kiểm toán 6 phân hệ song song PHA 60** đã hoàn tất!






