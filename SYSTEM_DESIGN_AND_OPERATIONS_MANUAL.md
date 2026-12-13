# 🏛️ TÀI LIỆU THIẾT KẾ KIẾN TRÚC & HƯỚNG DẪN VẬN HÀNH HỆ THỐNG
> **Đồ Án Tốt Nghiệp:** Hệ Thống Mạng Xã Hội (Instagram Clone) Tích Hợp Trí Tuệ Nhân Tạo Kiểm Duyệt Nội Dung Thời Gian Thực  
> **Kiến trúc:** Microservices (Go 1.25) + Machine Learning Service (Python Flask) + Clean Architecture + DDD + CQRS  
> **Giao diện:** Flutter Mobile App (Android/iOS) + React Admin Dashboard  
> **Ngày hoàn thiện:** 04/10/2026  

---

## 📑 MỤC LỤC
1. [Tổng Quan Kiến Trúc Hệ Thống (System Architecture)](#1-tổng-quan-kiến-trúc-hệ-thống)
2. [Sơ Đồ Tuần Tự Các Luồng Nghiệp Vụ Cốt Lõi (Sequence Diagrams)](#2-sơ-đồ-tuần-tự-các-luồng-nghiệp-vụ-cốt-lõi)
   - 2.1. Xác thực và Cấp phát Token (JWT Rotation Flow)
   - 2.2. Tải lên tệp đa phương tiện (Media Upload Flow)
   - 2.3. Đăng bình luận & Kiểm duyệt AI thời gian thực (AI Moderation Flow)
   - 2.4. Nhắn tin thời gian thực qua WebSocket (Real-time Chat Flow)
   - 2.5. Xử lý báo cáo vi phạm trên Admin Dashboard (Admin Moderation Flow)
3. [Sơ Đồ Cơ Sở Dữ Liệu Quan Hệ (Database ERD Diagram)](#3-sơ-đồ-cơ-sở-dữ-liệu-quan-hệ)
4. [Bảng Tra Cứu Mã Lỗi Chuẩn Doanh Nghiệp (Standard Error Codes)](#4-bảng-tra-cứu-mã-lỗi-chuẩn-doanh-nghiệp)
5. [Hướng Dẫn Cài Đặt & Vận Hành Hệ Thống (Deployment & Operations)](#5-hướng-dẫn-cài-đặt--vận-hành-hệ-thống)

---

## 1. TỔNG QUAN KIẾN TRÚC HỆ THỐNG

Hệ thống được thiết kế theo mô hình **Microservices Architecture** hiện đại, tách bạch hoàn toàn giữa tầng Client (Frontend) và tầng Service xử lý (Backend):

```mermaid
graph TB
    subgraph Clients["PHÂN HỆ GIAO DIỆN (CLIENTS)"]
        MobileApp["📱 Flutter Mobile App<br/>(iOS / Android)"]
        AdminDashboard["💻 Admin Dashboard<br/>(React + Vite + TypeScript)"]
    end

    subgraph GatewayLayer["CỔNG GIAO TIẾP DUY NHẤT (API GATEWAY)"]
        Gateway["🛡️ Go API Gateway (:8000)<br/>- Reverse Proxy & CORS<br/>- Static Media Server (/media)<br/>- File Upload Endpoint (/storage/upload)"]
    end

    subgraph Microservices["HỆ THỐNG GO MICROSERVICES"]
        IdentityService["🔑 Identity Service (:8001)<br/>Auth, JWT, Profile, Follow"]
        PostService["📸 Post Service (:8002)<br/>Posts, Feed, Stories 24h, Comments, Likes"]
        ChatService["💬 Chat Service (:8003)<br/>WebSocket Hub, 1-1 Chat, Groups"]
        AdminService["⚖️ Admin Service (:8005)<br/>Dashboard Stats, Moderation, Reports"]
    end

    subgraph AIServiceLayer["PHÂN HỆ TRÍ TUỆ NHÂN TẠO"]
        AIModel["🧠 Python AI Service (:5000)<br/>- Scikit-learn Pipeline (Joblib)<br/>- Multi-label Toxicity Classifier<br/>- Computer Vision Moderation"]
    end

    subgraph DataStorage["TẦNG LƯU TRỮ DỮ LIỆU"]
        PostgreSQL[("🐘 PostgreSQL 16<br/>- identity_schema<br/>- post_schema<br/>- chat_schema<br/>- admin_schema")]
        Redis[("⚡ Redis 7<br/>Session Cache & Blacklist")]
        LocalMedia[("📁 Persistent Volume<br/>/app/uploads (Images/Videos)")]
    end

    %% Client traffic
    MobileApp -->|HTTP / WebSocket| Gateway
    AdminDashboard -->|REST API| Gateway

    %% Gateway Routing
    Gateway -->|/api/v1/auth & /users| IdentityService
    Gateway -->|/api/v1/posts & /stories| PostService
    Gateway -->|/api/v1/chats & /ws/chat| ChatService
    Gateway -->|/api/v1/admin & /reports| AdminService
    Gateway -.->|Lưu trữ file| LocalMedia

    %% Inter-service & AI
    PostService -->|HTTP POST /predict| AIModel

    %% DB Connections
    IdentityService --> PostgreSQL
    PostService --> PostgreSQL
    ChatService --> PostgreSQL
    AdminService --> PostgreSQL
    IdentityService -.-> Redis
    ChatService -.-> Redis
```

---

## 2. SƠ ĐỒ TUẦN TỰ CÁC LUỒNG NGHIỆP VỤ CỐT LÕI

### 2.1. Xác thực và Cấp phát Token (JWT Rotation Flow)
Quá trình cấp mới Access Token (15 phút) và Refresh Token (7 ngày) xoay vòng:

```mermaid
sequenceDiagram
    autonumber
    actor User as Người dùng Mobile
    participant Client as Flutter App
    participant GW as API Gateway (:8000)
    participant Identity as Identity Service (:8001)
    participant DB as PostgreSQL (identity_schema)

    User->>Client: Nhập Email & Mật khẩu
    Client->>GW: POST /api/v1/auth/login
    GW->>Identity: Proxy request tới Identity Service
    Identity->>DB: SELECT * FROM users WHERE email = ?
    DB-->>Identity: Trả về User & PasswordHash
    Identity->>Identity: Verify bcrypt(Password, Hash)
    alt Mật khẩu không đúng
        Identity-->>GW: Error 30002 (ErrInvalidCredentials)
        GW-->>Client: HTTP 400 "Email hoặc mật khẩu không đúng"
    else Mật khẩu chính xác
        Identity->>Identity: Ký JWT Access Token (15m) & Refresh Token (7d)
        Identity->>DB: INSERT INTO refresh_tokens (user_id, token, expires_at)
        Identity-->>GW: HTTP 200 { access_token, refresh_token, user }
        GW-->>Client: Trả về Token Pair & User Profile
        Client->>Client: Lưu trữ Token an toàn vào TokenStorage
    end
```

---

### 2.2. Tải lên tệp đa phương tiện (Media Upload Flow)
Quy trình người dùng tải ảnh/video bài viết hoặc story lên hệ thống:

```mermaid
sequenceDiagram
    autonumber
    actor User as Người dùng Mobile
    participant Client as Flutter App
    participant GW as API Gateway (:8000)
    participant Disk as Persistent Volume (/app/uploads)
    participant PostSvc as Post Service (:8002)

    User->>Client: Chọn ảnh từ máy ảnh / Thư viện
    Client->>GW: POST /api/v1/storage/upload (multipart/form-data)
    GW->>GW: Kiểm tra định dạng (jpg, png, webp, mp4...)
    GW->>GW: Sinh mã ngẫu nhiên: <timestamp>_<random>.<ext>
    GW->>Disk: Lưu file vật lý vào thư mục ./uploads
    Disk-->>GW: Ghi tệp thành công
    GW-->>Client: HTTP 200 { url: "/media/1728000_abc.jpg" }
    
    User->>Client: Nhập Caption và bấm "Đăng bài"
    Client->>GW: POST /api/v1/posts { caption, media: "/media/1728000_abc.jpg" }
    GW->>PostSvc: Chuyển tiếp tới Post Service
    PostSvc-->>GW: HTTP 200 (Bài viết được tạo thành công)
    GW-->>Client: Cập nhật giao diện Bảng tin
```

---

### 2.3. Đăng bình luận & Kiểm duyệt AI thời gian thực (AI Moderation Flow)
Luồng tích hợp trực tiếp giữa Go Microservice và Python AI Model để phát hiện và ngăn chặn nội dung độc hại:

```mermaid
sequenceDiagram
    autonumber
    actor User as Người dùng
    participant Client as Flutter Mobile
    participant GW as API Gateway (:8000)
    participant PostSvc as Post Service (:8002)
    participant AI as AI Model Service (:5000)
    participant DB as PostgreSQL (post_schema)

    User->>Client: Gửi bình luận vào bài viết
    Client->>GW: POST /api/v1/posts/:id/comments { content }
    GW->>PostSvc: Proxy request kèm User JWT
    PostSvc->>PostSvc: Xác thực JWT lấy currentUserID
    
    %% AI Inspection
    rect rgb(240, 248, 255)
        note right of PostSvc: Giai đoạn AI quét thời gian thực
        PostSvc->>AI: POST /predict { "comment": content }
        AI->>AI: Tiền xử lý văn bản (Regex, Tokenize, TF-IDF)
        AI->>AI: Pipeline Joblib tính xác suất các nhãn độc hại
        AI-->>PostSvc: HTTP 200 { toxicity_score, moderation_status, labels }
    end

    alt Điểm độc hại >= 80 (Bị AI Chặn)
        PostSvc->>DB: INSERT INTO comments (is_blocked = true, toxicity_score, status = 'blocked')
        PostSvc-->>GW: Error 50002 (ErrCommentBlockedByAI)
        GW-->>Client: HTTP 400 "Bình luận đã bị AI chặn do vi phạm tiêu chuẩn cộng đồng"
        Client->>User: Hiển thị cảnh báo màu đỏ trên màn hình
    else Điểm độc hại < 80 (Hợp lệ)
        PostSvc->>DB: INSERT INTO comments (is_blocked = false, status = 'approved')
        DB-->>PostSvc: Comment Record đã tạo
        PostSvc-->>GW: HTTP 200 { comment }
        GW-->>Client: Hiển thị bình luận ngay lập tức
    end
```

---

### 2.4. Nhắn tin thời gian thực qua WebSocket (Real-time Chat Flow)

```mermaid
sequenceDiagram
    autonumber
    actor A as Người dùng A
    actor B as Người dùng B
    participant GW as API Gateway (:8000)
    participant ChatHub as Chat Service Hub (:8003)
    participant DB as PostgreSQL (chat_schema)

    A->>GW: Nâng cấp kết nối WebSocket (/ws/chat?token=JWT_A)
    GW->>ChatHub: Upgrade HTTP sang WebSocket Connection
    ChatHub->>ChatHub: Đăng ký Client A vào Connection Hub (Memory)

    B->>GW: Nâng cấp kết nối WebSocket (/ws/chat?token=JWT_B)
    GW->>ChatHub: Upgrade HTTP sang WebSocket Connection
    ChatHub->>ChatHub: Đăng ký Client B vào Connection Hub (Memory)

    A->>ChatHub: Gửi JSON { event: "send_message", conversation_id, content: "Chào bạn!" }
    ChatHub->>DB: INSERT INTO messages (conversation_id, sender_id, content)
    DB-->>ChatHub: Message ID đã lưu
    ChatHub->>ChatHub: Tìm socket kết nối của Người dùng B
    ChatHub-->>B: Broadcast JSON { event: "new_message", message_id, content: "Chào bạn!" }
    ChatHub-->>A: Phản hồi { event: "message_sent_ack", status: "delivered" }
```

---

### 2.5. Xử lý báo cáo vi phạm trên Admin Dashboard (Admin Moderation Flow)

```mermaid
sequenceDiagram
    autonumber
    actor Admin as Quản Trị Viên
    participant ReactUI as React Admin Dashboard (:3000)
    participant GW as API Gateway (:8000)
    participant AdminSvc as Admin Service (:8005)
    participant DB as PostgreSQL (admin_schema + post_schema)

    Admin->>ReactUI: Mở trang "Quản lý Báo cáo vi phạm" (/reports)
    ReactUI->>GW: GET /api/v1/admin/reports?status=pending (Bearer AdminToken)
    GW->>AdminSvc: Forward request
    AdminSvc->>AdminSvc: Middleware RequireAdmin() kiểm tra role == 'admin'
    AdminSvc->>DB: SELECT * FROM reports WHERE status = 'pending'
    DB-->>AdminSvc: Danh sách báo cáo
    AdminSvc-->>ReactUI: Trả về danh sách Reports
    ReactUI->>Admin: Hiển thị bảng dữ liệu (DataGrid)

    Admin->>ReactUI: Nhấp "Phê duyệt xử phạt" (Approve Report)
    ReactUI->>GW: PUT /api/v1/admin/reports/:id/resolve { status: "approved" }
    GW->>AdminSvc: Forward request
    AdminSvc->>DB: UPDATE reports SET status = 'approved', resolved_at = NOW()
    AdminSvc->>DB: UPDATE posts SET is_blocked = TRUE WHERE id = target_id
    AdminSvc-->>ReactUI: HTTP 200 { status: "approved" }
    ReactUI->>Admin: Thông báo thành công và xóa báo cáo khỏi danh sách chờ
```

---

## 3. SƠ ĐỒ CƠ SỞ DỮ LIỆU QUAN HỆ

Kiến trúc CSDL phân rã thành **4 Schemas độc lập** trong PostgreSQL 16:

```mermaid
erDiagram
    %% Identity Schema
    USERS {
        uuid id PK
        string email UK
        string password_hash
        string role
        boolean is_blocked
        timestamp created_at
    }
    PROFILES {
        uuid id PK,FK
        string username UK
        string full_name
        string avatar_url
        string bio
        timestamp updated_at
    }
    SUBSCRIPTIONS {
        uuid id PK
        uuid subscriber_id FK
        uuid subscribed_to_id FK
        timestamp created_at
    }

    %% Post Schema
    POSTS {
        uuid id PK
        uuid user_id FK
        string caption
        string media
        boolean is_blocked
        int moderation_score
        string moderation_status
        timestamp created_at
    }
    COMMENTS {
        uuid id PK
        uuid post_id FK
        uuid user_id FK
        string content
        boolean is_blocked
        int toxicity_score
        string moderation_status
        timestamp created_at
    }
    LIKES {
        uuid id PK
        uuid post_id FK
        uuid user_id FK
        timestamp created_at
    }
    STORIES {
        uuid id PK
        uuid user_id FK
        string content_type
        string content_url
        int duration
        boolean is_blocked
        timestamp created_at
        timestamp expires_at
    }

    %% Chat Schema
    CONVERSATIONS {
        uuid id PK
        string type
        string name
        string avatar_url
        timestamp created_at
    }
    MESSAGES {
        uuid id PK
        uuid conversation_id FK
        uuid sender_id FK
        string content
        string type
        timestamp created_at
    }

    %% Admin Schema
    REPORTS {
        uuid id PK
        uuid reporter_id FK
        string target_type
        uuid target_id
        string reason
        string description
        string status
        timestamp created_at
        timestamp resolved_at
    }

    %% Relationships
    USERS ||--|| PROFILES : "has"
    USERS ||--o{ SUBSCRIPTIONS : "follows"
    USERS ||--o{ POSTS : "creates"
    POSTS ||--o{ COMMENTS : "contains"
    POSTS ||--o{ LIKES : "receives"
    USERS ||--o{ STORIES : "shares"
    CONVERSATIONS ||--o{ MESSAGES : "includes"
    USERS ||--o{ REPORTS : "files"
```

---

## 4. BẢNG TRA CỨU MÃ LỖI CHUẨN DOANH NGHIỆP

Hệ thống kế thừa chuẩn mã lỗi nghiệp vụ từ `core/errcode`:

| Mã lỗi (Code) | HTTP Status | Định danh hằng số | Mô tả chi tiết |
| :--- | :---: | :--- | :--- |
| `20000` | 200 OK | `ErrCodeSuccess` | Yêu cầu xử lý thành công. |
| `20001` | 400 Bad Request | `ErrParamInvalid` | Tham số truyền vào không hợp lệ hoặc thiếu dữ liệu bắt buộc. |
| `30001` | 401 Unauthorized | `ErrMissingToken` | Yêu cầu thiếu Header Authorization Bearer token. |
| `30002` | 400 Bad Request | `ErrInvalidCredentials` | Email hoặc mật khẩu đăng nhập không chính xác. |
| `30003` | 401 Unauthorized | `ErrExpiredToken` | Token đã hết hạn, yêu cầu refresh token. |
| `30004` | 403 Forbidden | `ErrPermissionDenied` | Người dùng không có quyền truy cập (yêu cầu quyền Admin). |
| `30005` | 409 Conflict | `ErrUserAlreadyExists` | Email hoặc Username đã được sử dụng. |
| `30006` | 403 Forbidden | `ErrUserBlocked` | Tài khoản đã bị khóa do vi phạm chính sách. |
| `40001` | 404 Not Found | `ErrUserNotFound` | Không tìm thấy thông tin người dùng. |
| `40002` | 404 Not Found | `ErrPostNotFound` | Bài viết không tồn tại hoặc đã bị xóa. |
| `40003` | 404 Not Found | `ErrCommentNotFound` | Bình luận không tồn tại. |
| `50001` | 502 Bad Gateway | `ErrAIServiceUnavailable` | Dịch vụ AI kiểm duyệt tạm thời không phản hồi. |
| `50002` | 400 Bad Request | `ErrCommentBlockedByAI` | **Nội dung bị AI chặn do chứa ngôn từ độc hại.** |
| `90000` | 500 Internal Error | `ErrInternalServer` | Lỗi máy chủ nội bộ. |

---

## 5. HƯỚNG DẪN CÀI ĐẶT & VẬN HÀNH HỆ THỐNG

### 5.1. Yêu cầu tiên quyết (Prerequisites)
* **Docker Desktop** (hoặc Docker Engine 24+) đã bật hỗ trợ Docker Compose.
* **Git** để quản lý mã nguồn.
* **Python 3.10+** (nếu muốn chạy kịch bản test E2E ngoài máy chủ).

---

### 5.2. Khởi chạy toàn bộ hệ thống bằng Docker Compose (1 lệnh duy nhất)

Mở Terminal (PowerShell hoặc Bash) tại thư mục gốc `DoAnTotNghiep`:

```bash
# Bước 1: Khởi tạo và build toàn bộ 9 container
docker compose up -d --build

# Bước 2: Kiểm tra trạng thái toàn bộ containers
docker compose ps
```

Khi khởi chạy thành công, kết quả hiển thị 9 containers đều ở trạng thái `healthy` hoặc `running`:
* `instagram-postgres` (:5432)
* `instagram-redis` (:6379)
* `instagram-ai-moderation` (:5000)
* `instagram-identity-service` (:8001)
* `instagram-post-service` (:8002)
* `instagram-chat-service` (:8003)
* `instagram-admin-service` (:8005)
* `instagram-api-gateway` (:8000)
* `instagram-admin-dashboard` (:3000)

---

### 5.3. Địa chỉ truy cập các dịch vụ

| Dịch vụ | URL | Mô tả |
| :--- | :--- | :--- |
| **API Gateway** | `http://localhost:8000` | Cổng API chung cho tất cả các dịch vụ |
| **Admin Dashboard UI** | `http://localhost:3000` | Giao diện Web quản trị viên |
| **Media Server** | `http://localhost:8000/media/...` | Truy cập ảnh/video đã tải lên |
| **AI Moderation API** | `http://localhost:5000/predict` | API kiểm duyệt văn bản độc hại |
| **PostgreSQL** | `localhost:5432` | CSDL (User: `postgres`, Pass: `postgres`) |

---

### 5.4. Chạy kiểm thử tự động End-to-End (E2E Test)

Khi Docker đã sẵn sàng, chạy file script kiểm thử tự động:

```bash
python test_e2e.py
```

Kịch bản sẽ tự động chạy qua **14 bước**:
1. Health check Gateway
2. Đăng ký User 1
3. Đăng ký User 2
4. User 1 Theo dõi User 2
5. Tìm kiếm người dùng
6. Đăng bài viết
7. Lấy Feed bài viết
8. Thả tim bài viết
9. **Đăng bình luận sạch (AI Duyệt qua ✅)**
10. **Đăng bình luận độc hại (AI Chặn với mã lỗi 50002 🚫)**
11. Đăng Story 24h
12. Tạo cuộc trò chuyện Chat 1-1
13. Gửi tin nhắn Chat
14. Gửi báo cáo vi phạm

---

### 5.5. Cấu hình Mobile App kết nối với Backend

* **Chạy trên Android Emulator:** Sử dụng địa chỉ Loopback `http://10.0.2.2:8000/api/v1` (đã được cấu hình tự động trong `GoApiClient`).
* **Chạy trên Điện thoại thật (Cùng mạng WiFi):**
  1. Mở cmd gõ `ipconfig` để lấy địa chỉ IPv4 máy tính (ví dụ: `192.168.1.15`).
  2. Truy cập [packages/env/.env.dev](file:///f:/DoAnTotNghiep/frontend/mobile_app/packages/env/.env.dev) và cập nhật:
     ```env
     API_BASE_URL=http://192.168.1.15:8000/api/v1
     ```
  3. Khởi chạy app:
     ```bash
     flutter run -t lib/main_development.dart
     ```
