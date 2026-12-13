# Hợp đồng API phục vụ migration

Ngày 29/11/2026. Các route hiện hành, request, quyền, response, lỗi và adapter được chốt làm **mốc đối chiếu tĩnh** theo danh mục trong [ARCHITECTURE.md](ARCHITECTURE.md). Mốc này cần được xác nhận bằng ca chạy ở bước 02–03 của từng module. Bảng sau dùng cùng tiền tố /api/v1, trừ /ws/chat, /health và các đường được ghi đầy đủ. Các đề xuất là bản nháp chờ duyệt.



Các bảng sau có **86 đăng ký** trong bốn dịch vụ nghiệp vụ, gồm cả alias và handshake WS. Dòng route tính trong main.go của dịch vụ. F là dòng định nghĩa phương thức ở `frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart` dùng chung bởi Flutter; A là `frontend/admin_dashboard/src/services/apiClient.ts`. Đây là điểm nối ở tầng adapter. Màn hình thực sự gọi, những wrapper chưa có UI và khác biệt Mobile/Web được chỉ ra trong BUSINESS_LOGIC.md. Dấu * là trường bắt buộc khi bind. Các :id trong path là UUID trừ trường hợp users/me. Các mã lỗi phía dưới chưa bao gồm rate limit/thu hồi/JWT của middleware.

HTTP thành công Go thường là 200, JSON gồm code=20000, message và data. data lỗi nil được serialize theo tag của ResponseData. 20001 → 400 (binding, UUID, loại hoặc thao tác sai); 20002 → 429; 30001–30004 → 401 (token sai/hết hạn/thiếu hoặc sai thông tin đăng nhập); 30005–30006 → 403 (khóa/quyền); 40001–40005 → 404 (đối tượng tương ứng); 50001 → 409 (đã tồn tại); 50002/50003 → 400 (AI chặn); 90001 → 500 (lỗi nội bộ). C là nhánh chung respondChatError ở chat_handler.go:45, ánh xạ lỗi membership/leader/owner thành 403, thao tác sai 400, user/post/conversation thiếu thành 404, lỗi khác 500. Xem errcode.go:73.

| Điểm vào riêng tại gateway/AI | Request, phản hồi và điều kiện |
|---|---|
| GET /health | gateway main.go:46 trả status/gateway trực tiếp; test_e2e.py:61 gọi. |
| GET, HEAD /media/*filepath | Static tại gateway main.go:60, đọc file đã lưu, thiếu file → 404. URL được dùng trong các màn hình ảnh/video, không yêu cầu JWT ở route. |
| POST /api/v1/storage/upload | JWT; multipart file hoặc media, trả data.url/filename/size. Thiếu file, extension/size/MIME không hợp lệ → 400, lỗi lưu đĩa → 500. F:196, gateway main.go:69. |
| POST /api/v1/posts/:id/share | JWT; registerPostRoutes đổi thành POST /api/v1/chats/share-post?post_id=... rồi giữ body. Flutter F:730; ChatHandler ưu tiên post_id trong JSON nếu có. |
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
| POST `/api/v1/auth/logout` | JWT | JSON refresh_token* | logged_out | 20001, 90001 | 59 · H Logout:133 → S Logout:177 → R RevokeRefreshToken:183 | F:285 + A:235 |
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
| POST `/api/v1/chats/messages/:message_id/read` | JWT | — | read | 20001, C | 82 · H MarkMessageRead:365 → S UpdateLastRead:141 → R GetConversationIDByMessageID:445, IsParticipant:451, UpdateLastRead:403, GetParticipantIDs:244 | F:589 |
| POST `/api/v1/chats/messages/:message_id/reactions` | JWT | JSON conversation_id, emoji* | reacted | 20001, C | 83 · H AddReaction:222 → S AddReaction:112 → R GetConversationIDByMessageID:445, IsParticipant:451, AddReaction:393, GetParticipantIDs:244 | F:606 |
| DELETE `/api/v1/chats/messages/:message_id/reactions` | JWT | ? conversation_id | removed | 20001, C | 84 · H RemoveReaction:722 → S RemoveReaction:383 → R GetConversationIDByMessageID:445, IsParticipant:451, RemoveReaction:593, GetParticipantIDs:244 | F:655 |
| GET `/api/v1/chats/conversations/:id/participants` | JWT | — | Participant[] | 20001, C | 77 · H ListParticipants:387 → S GetParticipants:220 → R IsParticipant:451, GetParticipants:462 | F:617 |
| POST `/api/v1/chats/conversations/:id/participants` | JWT | JSON user_ids* | added | 20001, C | 78 · H AddParticipants:410 → S AddParticipants:231 → R IsParticipant:451, GetConversationByID:559, AddParticipants:492 | F:622 |
| PUT `/api/v1/chats/conversations/:id/participants/:user_id/nickname` | JWT | JSON nickname | updated | 20001, C | 79 · H UpdateNickname:788 → S UpdateNickname:432 → R IsParticipant:451, UpdateNickname:667 | F:692 |
| DELETE `/api/v1/chats/conversations/:id/participants/:user_id` | JWT | — | removed | 20001, C | 80 · H RemoveParticipant:440 → S RemoveParticipant:255 → R IsParticipant:451, GetConversationLeaderID:548, RemoveParticipant:519 | F:628 |
| PUT `/api/v1/chats/conversations/:id/leader` | JWT | JSON leader_id* | updated, leader_id | 20001, C | 81 · H UpdateLeader:473 → S UpdateLeader:278 → R IsParticipant:451, GetConversationLeaderID:548, UpdateLeader:554, GetParticipantIDs:244 | F:632 |
| POST `/api/v1/chats/conversations/:id/typing` | JWT | JSON is_typing | status | 20001, C | 82 · H SetTyping:562 → S BroadcastTyping:477 → R IsParticipant:451, GetParticipantIDs:244 | F:749 |
| POST `/api/v1/chats/conversations/:id/call` | JWT | JSON signal_event*, payload | sent | 20001, C | 83 · H SendCallSignal:818 → S BroadcastCallSignal:458 → R IsParticipant:451, GetParticipantIDs:244 | F:704 |
| POST `/api/v1/chats/share-post` | JWT | JSON post_id, recipient_id, recipient_ids, message · ? post_id | conversation_id, message (+ results, count nếu nhiều người) | 20001, C | 92 · H SharePost:587 → S SharePost:325 → R IsPostShareable:698, IsUserActive:711, CreateConversation:77 | F:730 qua gateway /posts/:id/share |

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


## Quyết định theo module

### Các contract cần xác nhận trước khi nối client

| Ca | Mốc hiện tại cần bảo toàn | Bản thử và bằng chứng cần ghi |
|---|---|---|
| NV29, NV57 · Tạo chat riêng | Flutter gọi POST /api/v1/chats/conversations. Trường JSON là `participant_ids`. Service nhận `type: one-on-one`. Chú thích ở handler có nhắc `direct` nhưng service từ chối giá trị này. | Thử tạo từ từng app, rồi mở lại cùng cặp. So ID hội thoại và tập participant. Xác nhận Gateway GET /health và một request Chat thực sự tới handler sau khi dựng router. [DTO](../backend/services/chat/internal/handler/chat_handler.go#L94) · [Service](../backend/services/chat/internal/service/chat_service.go#L38) |
| NV36 · Share | Với một người nhận, phản hồi hiện tại có `data.conversation_id` và `data.message`. Nhiều người nhận có cấu trúc kết quả riêng. | Dùng cùng bài, một rồi hai người nhận, có và thiếu lời nhắn phụ. So ID từng tin trong response, WebSocket và lịch sử sau reload. Bản Flutter cũ vẫn phải đọc được phản hồi một người. [Handler](../backend/services/chat/internal/handler/chat_handler.go#L587) |
| NV38 · Đã đọc | Có route ghi mốc và event read_receipt. Đề xuất thêm trường nullable vào participant response. | Fixture có hai hội thoại và hai thiết bị. Bỏ trường, trả null và trả UUID hợp lệ đều phải parse được ở client tương ứng. Dấu xem sau reload khớp mốc bền vững. [Repository](../backend/services/chat/internal/repository/chat_repo.go#L403) |
| NV21 · Thích bình luận | DB đã khai báo unique trên (user_id, comment_id). Kiểm catalog thực tế trước khi dự tính migration. | Thử PUT hai lần rồi DELETE hai lần trên contract đề xuất. Lượt thích bài giữ nguyên, một user có tối đa một like trên comment sau retry. [DDL](../backend/migrations/00002_post_schema.sql#L68) |
| NV45 · Auto-report | reporter_id cho phép NULL và có ON DELETE SET NULL. Một report của người dùng đã bị xóa cũng có thể thành NULL. | Không dùng riêng điều kiện reporter_id IS NULL để suy nguồn report. Nếu cần thêm cột định danh nguồn hoặc unique có điều kiện, trình bản thiết kế DB cùng đối soát dữ liệu cũ. Chạy hai lần chấm đồng thời trên cùng comment, kiểm report thủ công vẫn tồn tại. [DDL](../backend/migrations/00004_admin_schema.sql#L18) |

**Biên bản phê duyệt contract.** Ghi mã NV/task, phiên bản client/server, request và response đã ẩn thông tin nhạy cảm cho nhánh thành công/lỗi, thay đổi so với mốc trên, consumer bị ảnh hưởng, kết quả chạy với bản cũ và người phê duyệt. Với phần xử lý nội bộ, xác nhận SQL, event hoặc artifact tại điểm trao đổi đã nêu.

Với mỗi đề xuất, chốt method/path, quyền của actor và target, input, output, mã lỗi, side effect, retry và tính tương thích ở bước 03. Backend triển khai thay đổi contract ở bước 01 chỉ sau phê duyệt thiết kế. Bước 03 xác nhận lại bản triển khai với các consumer. Giữ client đã phát hành hoạt động suốt thời gian chuyển đổi.

<a id="m1"></a>

## M1 · Hạ tầng, cấu hình và kiểm thử tích hợp

- **NV57 · Khởi động Gateway và Chat, định tuyến share/read/reaction.** Dùng GET /health và các route share/read/reactions hiện có. 
- **NV58 · Khởi tạo schema, migration và trigger.** Không cần API. Kiểm hai cách dựng schema độc lập.

<a id="m19"></a>

## M19 · PostgreSQL, migration và chính sách cũ

- **NV58 · Khởi tạo schema, migration và trigger.** Không cần API. Kiểm hai cách dựng schema độc lập. 
- **NV59 · Quyền theo vai trò, owner và membership.** Tái sử dụng middleware JWT/role và SQL theo owner/membership tại từng API. 
- **NV62 · Bảng SQL có DDL nhưng thiếu đường ghi/đọc.** Không mở CRUD tự động chỉ vì đã có bảng.

### M19-03 · Contract xác nhận ngày 04/12/2026

NV58 dùng giao diện nội bộ PostgreSQL 16.6: init SQL hoặc Goose schema version 4; consumer Go dựa vào tên bảng, cột, FK, trigger và truy vấn membership. Tên hàm trigger khác nhau nhưng cả hai cập nhật updated_at trong fixture. NV62 giữ sáu bảng và FK; chưa có API CRUD mới. Hai attachment cũ có thể cùng trỏ tới một message, trong khi Chat hiện đọc URL inline. Theo dõi bảo toàn dữ liệu ở M12/NV34. [Catalog và kiểm thử nội bộ](M19_SCHEMA_COMPARISON.md)

NV59 dùng API Chat v1 qua Gateway. Các đường dẫn dưới đây tính từ /api/v1. Caller GoApiClient dùng JSON và gửi Bearer token khi đã đăng nhập. Bài thử chặn bản sao request/response trong bộ nhớ để kiểm tra trước và sau khi caller giải mã, với hai tài khoản riêng trên mỗi schema. [Test contract](../frontend/mobile_app/test/integration/m19_contract_test.dart)

| Caller / tình huống | Request đã kiểm | Response và trạng thái dữ liệu |
|---|---|---|
| Thành viên đọc lịch sử | GET /chats/conversations/{chat}/messages?limit=50&offset=0 | 200, code 20000, data là mảng; caller trả đúng mảng của envelope và ID tin khớp bản đã gửi. |
| Tác giả sửa khi biết ID hội thoại | PUT /chats/conversations/{chat}/messages/{id}, JSON {"content":"scoped"} | 200, code 20000, data là object có id, conversation_id, from_id, message="scoped". |
| Tác giả sửa khi caller chưa có ID hội thoại | PUT /chats/messages/{id}, JSON {"content":"alias"} | 200, code 20000, cùng dạng object. GET sau đó trả message="alias". |
| Khách đọc lịch sử | GET như trên, thiếu JWT | 401, code 30003; message là chuỗi, không có trường data, Flutter ném ApiException(code: 30003). |
| Thành viên sửa tin người khác | PUT theo hội thoại với content="denied" | 403, code 30006, cùng dạng lỗi; caller giữ mã lỗi, GET độc lập xác nhận nội dung vẫn là "alias". |

PowerSync gốc theo dõi lịch sử bằng SQL watch và sửa bản ghi trực tiếp (packages/database_client/lib/src/database_client.dart trong bản sao gốc, dòng 1201 và 1524). Dạng so sánh phù hợp là ID/nội dung lưu và quyền của caller hiện tại; bản gốc không có HTTP envelope Chat v1. Phạm vi runtime ở đây là tin văn bản. Quyền của outsider/admin trong fixture đã được kiểm ở M19-02. Không thay schema hoặc contract để phục vụ bài thử.

<a id="m3"></a>

## M3 · Thư viện Go dùng chung

- **NV59 · Quyền theo vai trò, owner và membership.** Tái sử dụng middleware JWT/role và SQL theo owner/membership tại từng API. 
- **NV60 · Pool PostgreSQL dùng chung.** Identity, Post, Chat và Admin gọi `config.OpenPostgresPool(host, port, user, password, dbname, sslmode string) (*sql.DB, error)`. Caller cần đăng ký driver pgx. Thành công trả pool đã Ping và caller chịu trách nhiệm Close. Khi Ping lỗi, hàm đóng pool và trả nil cùng lỗi bọc bằng `%w`. Fixture DB thiếu giữ SQLSTATE 3D000. Giới hạn mở 25 đã đo qua Stats; 10 idle và lifetime 15 phút theo cấu hình trong source. [Implementation](../backend/core/config/config.go) · [Test PostgreSQL](../backend/services/identity/internal/database/shared_pool_test.go)

### M3-03 · Contract xác thực API v1 trên local · 05/12/2026

Route bắt buộc nhận header `Authorization: Bearer <access_token>`. Các phản hồi dưới đây được thu từ Gin qua httptest. JSON lỗi có `code` kiểu số và `message` kiểu chuỗi, trường `data` được lược bỏ. [Test middleware](../backend/core/middleware/auth_test.go)

| Request | HTTP | code | message sau khi giải mã JSON |
|---|---:|---:|---|
| Thiếu Authorization | 401 | 30003 | Yêu cầu cung cấp Authorization Header |
| Sai scheme | 401 | 30001 | Định dạng token phải là 'Bearer &lt;token&gt;' |
| Bearer có token sai | 401 | 30001 | Token không hợp lệ hoặc đã bị thay đổi |
| Bearer có token hết hạn | 401 | 30002 | Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại |
| Vai trò user vào route RequireAdmin | 403 | 30006 | Chỉ quản trị viên mới có quyền truy cập chức năng này |

Token hợp lệ cung cấp UUID cho handler. RequireAdmin cho moderator/admin đi tiếp. Status thành công do handler quyết định. Với OptionalAuthMiddleware, bốn trường hợp đầu đi tiếp dưới danh tính khách. API Chat kiểm membership và owner riêng; fixture xác nhận admin ngoài hội thoại nhận 403 khi đọc và sửa tin. Đối chiếu hành vi PowerSync cũ và payload qua Gateway đã lưu ở M19-03 ngay phía trên.

Flutter gửi Bearer khi có token. Qua đường JSON, HTTP 401 kích hoạt thử refresh một lần ngoài login/refresh. Khi còn lỗi, caller chuyển code/message sang ApiException; HTTP 403 đi thẳng đến nhánh lỗi. Upload multipart dùng HTTP status làm mã ngoại lệ. Dashboard thử refresh một lần trên 401 ngoài login/refresh, dọn phiên nếu refresh thất bại và dùng message cho Error. Đây là đối chiếu source của các caller; bằng chứng chạy Flutter cho 30003/30006 nằm ở M19-03. [Flutter](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart) · [Dashboard](../frontend/admin_dashboard/src/services/apiClient.ts)

<a id="m2"></a>

## M2 · Gateway, định tuyến và giới hạn tần suất

- **NV57 · Khởi động Gateway và Chat, định tuyến share/read/reaction.** Dùng GET /health và các route share/read/reactions hiện có. 
- **NV59 · Quyền theo vai trò, owner và membership.** Tái sử dụng middleware JWT/role và SQL theo owner/membership tại từng API.

<a id="m4"></a>

## M4 · Phiên, tài khoản và xác thực

- **NV05 · Đăng ký và đăng nhập bằng email/mật khẩu.** POST /auth/register và /auth/login. 
- **NV06 · Đăng nhập/đăng ký bằng số điện thoại.** Đề xuất challenge/verify số điện thoại sau quyết định phạm vi. **Điểm cần duyệt hoặc xác nhận.** Ứng viên POST /auth/phone/challenge và /auth/phone/verify. Chốt provider, thời hạn, giới hạn thử và AuthResponse khi xác minh thành công.
- **NV07 · Google và GitHub OAuth.** Đề xuất API trao đổi credential/callback cho Google và GitHub. **Điểm cần duyệt hoặc xác nhận.** Ứng viên POST /auth/oauth/:provider/exchange. Chốt callback từng nền tảng, xử lý hủy và cách liên kết danh tính hiện hữu trước khi cấp AuthResponse.
- **NV08 · Reset bằng email và recovery OTP.** Đề xuất request-reset và confirm-reset trong /auth. **Điểm cần duyệt hoặc xác nhận.** Ứng viên POST /auth/request-reset nhận email, trả xác nhận chung. POST /auth/confirm-reset nhận bằng chứng recovery và mật khẩu mới. Chốt hạn dùng, dùng một lần và tác động lên phiên.
- **NV09 · Làm mới và kết thúc phiên.** Tái sử dụng POST /auth/refresh và /auth/logout, bổ sung ngữ nghĩa lỗi thu hồi. Đã duyệt cách trả lỗi và thử lại ở mục M4-01 ngày 13/12/2026.

<a id="m5"></a>

## M5 · Hồ sơ, tìm người và quan hệ theo dõi

- **NV10 · Chỉ chủ sửa hồ sơ.** PUT /users/me. 
- **NV11 · Hợp đồng username.** POST /auth/register và PUT /users/me. **Điểm cần duyệt hoặc xác nhận.** Đồng thuận charset và biên độ dài username ở đăng ký và cập nhật, kể cả tên cũ 17–30 ký tự. Chốt mã lỗi trước khi siết validate.
- **NV12 · Đọc hồ sơ và phạm vi hiển thị.** GET /users/:id. Xác nhận chính sách với bản triển khai cũ. 
- **NV13 · Chủ tự xóa hồ sơ.** Đề xuất DELETE /users/me sau khi chốt retention. **Điểm cần duyệt hoặc xác nhận.** Ứng viên DELETE /users/me dùng JWT chủ. Chốt khác biệt giữa xóa profile và tài khoản, cascade, phiên cùng quy tắc khôi phục.
- **NV14 · Theo dõi, hủy, gỡ follower.** POST /users/:id/follow và DELETE /users/followers/:follower_id. 
- **NV15 · Tìm người, danh sách và đề xuất.** GET /users/search, /users/suggested, /users/:id/followers và /users/:id/following.

<a id="m6"></a>

## M6 · Tệp tải lên, phân phối và dọn media

- **NV16 · Upload và vòng đời ảnh/video.** POST /storage/upload. Chốt nhu cầu API CRUD metadata trước khi bổ sung.

<a id="m18"></a>

## M18 · Huấn luyện mô hình văn bản

- **NV56 · Huấn luyện và nguồn gốc chỉ số.** Tái sử dụng metrics, đề xuất trường phiên bản và nguồn số liệu. **Điểm cần duyệt hoặc xác nhận.** Metrics nên chỉ rõ nguồn thực nghiệm/fallback và phiên bản artifact nếu duyệt mở rộng DTO. Bảo toàn các khóa mà Dashboard đang đọc.

<a id="m17"></a>

## M17 · Kiểm duyệt văn bản, ảnh và video

- **NV45 · AI tạo report khi bình luận bị gắn cờ.** Dùng đường ghi nội bộ idempotent. GET /admin/reports để đọc. **Điểm cần duyệt hoặc xác nhận.** Luồng nội bộ khi ghi kết quả AI. Chốt nghiệp vụ một report hệ thống/target, giữ report thủ công riêng. Không cần công khai API tạo report hệ thống.
- **NV49 · Chấm lô và nhật ký kiểm duyệt.** POST batch-moderate theo từng loại. Bổ sung số thành công/bỏ qua/lỗi. **Điểm cần duyệt hoặc xác nhận.** Đề xuất trả selected, succeeded, skipped, failed cùng các trường batch hiện có. Quy định tổng khớp từng record và audit.
- **NV51 · Nhãn và ngưỡng kiểm duyệt văn bản.** Tái sử dụng predict nội bộ qua Go moderation. 
- **NV52 · Thời điểm chấm và fallback AI.** Tái sử dụng create/update nội dung và admin batch. Nếu dùng retry nền thì không cần route công khai. **Điểm cần duyệt hoặc xác nhận.** Chốt khả năng hiển thị manual_review và điều kiện chấm lại sau lỗi. Thay đổi visibility cần quyết định sản phẩm trước khi lập trình.
- **NV53 · Danh sách media rỗng và tổng hợp nhiều mục.** Dùng CheckMediaList trên đường POST /posts và chấm lô. **Điểm cần duyệt hoặc xác nhận.** Chốt semantics mảng rỗng và kết quả nhiều mục, kể cả thứ tự item blocked. Xác nhận trạng thái DB và mã lỗi public.
- **NV54 · Lưu bằng chứng kiểm duyệt theo tệp.** Bổ sung writer nội bộ, chỉ cân nhắc API đọc theo quyền quản trị. **Điểm cần duyệt hoặc xác nhận.** Writer nội bộ lưu theo target/URL. Nếu cần truy xuất chi tiết, duyệt quyền admin, retention và các trường an toàn được trả trước khi thiết kế GET.
- **NV55 · Phân loại ảnh, video và fallback bộ dò.** Dùng API kiểm duyệt media nội bộ. Cần fixture để so parity.

<a id="m7"></a>

## M7 · Bài viết, feed, reels và khám phá

- **NV17 · Tạo post nhiều media.** POST /posts, GET /posts/:id. Bổ sung type trên từng media item. **Điểm cần duyệt hoặc xác nhận.** Nếu duyệt, trả media_items theo thứ tự kèm url và type mỗi mục, tiếp tục trả media_urls và media_type cũ.
- **NV18 · Chỉ chủ sửa/xóa bài.** PUT và DELETE /posts/:id. 
- **NV19 · Feed, reels, tìm bài và khám phá.** GET /posts/feed, /posts/search, /posts/recommended. 
- **NV68 · Suy kiểu ảnh/video cho từng mục album.** Mở rộng DTO media_items trên GET post/feed/recommended, giữ tương thích DTO cũ. **Điểm cần duyệt hoặc xác nhận.** Dùng cùng đề xuất media_items của NV17 cho get/feed/recommended. Reader cũ vẫn đọc được album đồng nhất và hỗn hợp.

<a id="m8"></a>

## M8 · Bình luận và trả lời

- **NV23 · Tạo bình luận và reply cùng bài.** GET/POST /posts/:id/comments, GET /posts/comments/:comment_id/replies. Chốt list gốc có bao gồm reply. **Điểm cần duyệt hoặc xác nhận.** Xác nhận replied_to_comment_id đi xuyên DTO. Chốt quy tắc phân trang list gốc và reply để mỗi comment chỉ xuất hiện một lần trong luồng UI hiện hữu.
- **NV24 · Quyền sửa/xóa bình luận.** Tái sử dụng DELETE /posts/comments/:comment_id. Đề xuất PUT cùng đường cho sửa nội dung. **Điểm cần duyệt hoặc xác nhận.** Ứng viên PUT /posts/comments/:comment_id nhận nội dung mới từ tác giả. Chốt quyền, chấm lại AI và kết quả nếu bị chặn trước khi cho phép sửa.

<a id="m9"></a>

## M9 · Lượt thích và bài đã lưu

- **NV20 · Thích bài của người dùng.** POST /posts/:id/like. Ưu tiên is_liked/likes_count từ response. 
- **NV21 · Thích bình luận.** Đề xuất PUT/DELETE /comments/:id/like cùng trạng thái và count trong DTO. **Điểm cần duyệt hoặc xác nhận.** Ứng viên PUT/DELETE /comments/:id/like theo JWT. Response đề xuất is_liked, likes_count của comment. Chốt semantics khi retry và khi target không tồn tại.
- **NV22 · Bookmark và danh sách cá nhân.** POST /posts/:id/save và GET /posts/saved.

<a id="m10"></a>

## M10 · Stories, người xem và tương tác

- **NV25 · Tạo, sửa, xóa story và hết hạn.** POST /stories, DELETE /stories/:id. Đề xuất PUT /stories/:id nếu giữ sửa. **Điểm cần duyệt hoặc xác nhận.** Ứng viên PUT /stories/:id. Xác nhận trường được sửa bởi chủ, kiểm duyệt lại, quyền đối với story hết hạn và tác động lên expires_at.
- **NV26 · Đọc feed story và archive.** GET /stories/feed và /stories/archived. 
- **NV27 · Ghi view và đọc danh sách viewer.** POST /stories/:id/view. Đề xuất GET /stories/:id/viewers cho chủ story. **Điểm cần duyệt hoặc xác nhận.** Ứng viên GET /stories/:id/viewers dành cho chủ, phân trang. Chốt viewed_at khi xem lặp và kết quả ghi khi story hết hạn.
- **NV28 · Poll, Q&A, countdown.** Đề xuất submit/update và đọc kết quả theo story/widget. **Điểm cần duyệt hoặc xác nhận.** Nếu xác nhận widget đã phát hành, đề xuất PUT /stories/:id/interactions/:widget và GET kết quả. Chốt visibility, một phản hồi/user/widget và kiểu response_data.
- **NV61 · Job dọn story hết hạn.** GET /stories/archived để nghiệm thu. Không mở API xóa hàng loạt.

<a id="m11"></a>

## M11 · Hội thoại, nhóm và thành viên

- **NV29 · Mở chat riêng từ Mobile và Web.** POST /chats/conversations. Dùng ID thật server trả. **Điểm cần duyệt hoặc xác nhận.** Dùng POST /chats/conversations với type one-on-one và participants theo DTO hiện tại. Nếu cần nhận cả direct, xin duyệt alias và kiểm cả client cũ.
- **NV30 · Tạo nhóm và đọc trong phạm vi thành viên.** POST/GET /chats/conversations và GET /chats/conversations/:id/messages. 
- **NV31 · Đổi tên, avatar, thêm và gỡ thành viên.** PUT /chats/conversations/:id, POST/DELETE participants trên hội thoại. 
- **NV32 · Rời nhóm, kế nhiệm và đổi biệt danh.** DELETE conversation hoặc participant, PUT leader/nickname hiện có. **Điểm cần duyệt hoặc xác nhận.** Chốt hai đường rời nhóm cùng quy tắc kế nhiệm. Phản hồi và event phải cho phép tải lại đúng leader khi người cuối rời.
- **NV57 · Khởi động Gateway và Chat, định tuyến share/read/reaction.** Dùng GET /health và các route share/read/reactions hiện có.

<a id="m12"></a>

## M12 · Tin nhắn, tệp, chia sẻ và reaction

- **NV33 · Gửi, trả lời, sửa và xóa tin của mình.** POST messages trong conversation, PUT/DELETE /chats/messages/:message_id. 
- **NV34 · Tệp đính kèm và tìm trong thư viện chat.** POST /storage/upload, POST messages và GET media trong conversation. **Điểm cần duyệt hoặc xác nhận.** Chốt loại file được phép, URL upload và metadata khi gửi. Đối chiếu tin text có đính kèm từ bản cũ với kết quả bộ lọc media.
- **NV35 · Lưu reaction và quyền người thả.** POST/DELETE /chats/messages/:id/reactions. 
- **NV36 · Chia sẻ bài và xác nhận lời nhắn phụ.** POST /posts/:id/share. Mở rộng response cho kết quả lời nhắn phụ. **Điểm cần duyệt hoặc xác nhận.** Đề xuất kết quả riêng từng recipient, conversation_id, ID tin share và trạng thái/ID lời nhắn phụ. Giữ trường cũ. Chốt lỗi một phần, retry và khả năng gửi trùng.

<a id="m13"></a>

## M13 · WebSocket, typing và trạng thái đọc

- **NV37 · Mở socket sau đăng nhập, nhận sự kiện và nhiều thiết bị.** WS /ws/chat và HTTP lịch sử để tải bù. **Điểm cần duyệt hoặc xác nhận.** Chốt một hay nhiều kết nối/user, event cần phát lại và điểm tải bù sau reconnect. Kiểm login mới và restore với cùng quyền.
- **NV38 · Mốc đã đọc và dấu đã xem.** POST /chats/messages/:message_id/read, GET participants, WS /ws/chat. **Điểm cần duyệt hoặc xác nhận.** Đề xuất thêm last_read_message_id nullable vào participant DTO. Sự kiện read_receipt khớp DB và payload sau tải lại. Chốt việc bỏ qua mốc lùi hoặc sai hội thoại.
- **NV39 · Đang nhập tin.** WS /ws/chat hoặc POST typing của conversation.

<a id="m14"></a>

## M14 · Thông báo trong ứng dụng và push

- **NV42 · Quyền nhận push và token thiết bị.** Đề xuất API đăng ký/thu hồi token theo thiết bị. **Điểm cần duyệt hoặc xác nhận.** Nếu giữ push, đề xuất PUT/DELETE /users/me/devices/:id/push-token. Chốt quyền sở hữu token, rotation và thu hồi khi logout.
- **NV43 · Thông báo trong app và badge.** GET /notifications và /notifications/unread-count, PUT read-all hoặc :id/read.

<a id="m15"></a>

## M15 · Báo cáo và thao tác quản trị

- **NV44 · Người dùng tạo report.** POST /reports. 
- **NV45 · AI tạo report khi bình luận bị gắn cờ.** Dùng đường ghi nội bộ idempotent. GET /admin/reports để đọc. **Điểm cần duyệt hoặc xác nhận.** Luồng nội bộ khi ghi kết quả AI. Chốt nghiệp vụ một report hệ thống/target, giữ report thủ công riêng. Không cần công khai API tạo report hệ thống.
- **NV46 · Xử lý report và tác động lên đối tượng.** PUT /admin/reports/:id/resolve. **Điểm cần duyệt hoặc xác nhận.** Chốt chỉ resolve pending hay cho xử lý lại. Phản hồi phải phản ánh tác động thực lên target khi target đã mất hoặc khi lặp cùng quyết định.
- **NV47 · Quản lý người dùng và khóa tài khoản.** GET /admin/users và PUT /admin/users/:id/block. 
- **NV48 · Duyệt tay, tìm và xóa nội dung.** Tái sử dụng các route action, list, DELETE theo posts/stories/comments của Admin.

<a id="m16"></a>

## M16 · Thống kê quản trị, audit và đánh giá AI

- **NV49 · Chấm lô và nhật ký kiểm duyệt.** POST batch-moderate theo từng loại. Bổ sung số thành công/bỏ qua/lỗi. **Điểm cần duyệt hoặc xác nhận.** Đề xuất trả selected, succeeded, skipped, failed cùng các trường batch hiện có. Quy định tổng khớp từng record và audit.
- **NV50 · Dashboard, biểu đồ, summary và playground.** GET /admin/dashboard/stats, /charts và /admin/moderation/summary. **Điểm cần duyệt hoặc xác nhận.** Chốt tập target, định nghĩa blocked và múi giờ theo từng series. Giữ tên trường dashboard đến khi React đã xác nhận.
- **NV56 · Huấn luyện và nguồn gốc chỉ số.** Tái sử dụng metrics, đề xuất trường phiên bản và nguồn số liệu. **Điểm cần duyệt hoặc xác nhận.** Metrics nên chỉ rõ nguồn thực nghiệm/fallback và phiên bản artifact nếu duyệt mở rộng DTO. Bảo toàn các khóa mà Dashboard đang đọc.

<a id="m23"></a>

## M23 · PowerSync, Remote Config, lưu trữ cũ

- **NV01 · Offline và replay.** Đề xuất bổ sung khóa idempotency cho các API ghi nếu giữ offline. **Điểm cần duyệt hoặc xác nhận.** Nếu giữ offline, client gửi khóa cho cùng thao tác qua các lần retry. Server trả lại cùng kết quả sau khi commit. Chốt thời hạn lưu khóa và xử lý hai payload khác nhau cùng khóa.
- **NV02 · Remote Config.** Chưa cần mở API flag trước khi có danh sách khóa đang dùng. 
- **NV03 · Kho lưu phiên trên thiết bị.** Dùng POST /auth/refresh và /auth/logout. 
- **NV04 · Cấu hình các flavor.** Không cần API.

<a id="m24"></a>

## M24 · Các đối tượng SQL ngoài luồng đã nối

- **NV28 · Poll, Q&A, countdown.** Đề xuất submit/update và đọc kết quả theo story/widget. **Điểm cần duyệt hoặc xác nhận.** Nếu xác nhận widget đã phát hành, đề xuất PUT /stories/:id/interactions/:widget và GET kết quả. Chốt visibility, một phản hồi/user/widget và kiểu response_data.
- **NV54 · Lưu bằng chứng kiểm duyệt theo tệp.** Bổ sung writer nội bộ, chỉ cân nhắc API đọc theo quyền quản trị. **Điểm cần duyệt hoặc xác nhận.** Writer nội bộ lưu theo target/URL. Nếu cần truy xuất chi tiết, duyệt quyền admin, retention và các trường an toàn được trả trước khi thiết kế GET.
- **NV61 · Job dọn story hết hạn.** GET /stories/archived để nghiệm thu. Không mở API xóa hàng loạt. 
- **NV62 · Bảng SQL có DDL nhưng thiếu đường ghi/đọc.** Không mở CRUD tự động chỉ vì đã có bảng.

<a id="m25"></a>

## M25 · Báo hiệu cuộc gọi và chế độ tự biến mất

- **NV40 · Cuộc gọi và nhật ký cuộc gọi.** Tái sử dụng call_signal và POST call trong conversation. Đề xuất API call history. **Điểm cần duyệt hoặc xác nhận.** Nếu duyệt lịch sử cuộc gọi, dự thảo GET /chats/conversations/:id/calls với phân trang, chỉ member. Chốt chuyển trạng thái, timeout và yêu cầu media trực tiếp.
- **NV41 · Chế độ tin tự biến mất.** Đề xuất cập nhật vanish trên conversation và trả expires_at trong message. **Điểm cần duyệt hoặc xác nhận.** Đề xuất trường vanish trên PUT conversation và expires_at nullable trong DTO tin. Chốt clock server, lịch sử, thiết bị offline và quyền đọc sau hạn.

<a id="m26"></a>

## M26 · Chọn, biên tập media và trạng thái trên thiết bị

- **NV67 · Chuẩn hóa URL media khi ghi.** Tái sử dụng API lưu media/profile/chat sau khi xác minh các route đều gọi NormalizeMediaPath. 
- **NV68 · Suy kiểu ảnh/video cho từng mục album.** Mở rộng DTO media_items trên GET post/feed/recommended, giữ tương thích DTO cũ. **Điểm cần duyệt hoặc xác nhận.** Dùng cùng đề xuất media_items của NV17 cho get/feed/recommended. Reader cũ vẫn đọc được album đồng nhất và hỗn hợp.
- **NV69 · Chọn media, tạo thumbnail, biên tập story và lưu draft.** POST /storage/upload rồi POST /posts hoặc /stories.

<a id="m20"></a>

## M20 · Flutter Mobile, điều hướng và gói giao diện

- **NV36 · Chia sẻ bài và xác nhận lời nhắn phụ.** POST /posts/:id/share. Mở rộng response cho kết quả lời nhắn phụ. **Điểm cần duyệt hoặc xác nhận.** Đề xuất kết quả riêng từng recipient, conversation_id, ID tin share và trạng thái/ID lời nhắn phụ. Giữ trường cũ. Chốt lỗi một phần, retry và khả năng gửi trùng.
- **NV63 · Chuyển từ feed sang đề xuất và kết thúc phân trang.** GET /posts/feed và /posts/recommended. Bổ sung has_more cho recommended. **Điểm cần duyệt hoặc xác nhận.** Đề xuất has_more trên GET /posts/recommended. Kiểm trang cuối đúng bằng limit, giữ items cho bản Flutter đang dùng.
- **NV64 · Ẩn bài và chặn tác giả từ menu.** Đề xuất API hide post/block user theo cá nhân, tách khỏi khóa tài khoản quản trị. **Điểm cần duyệt hoặc xác nhận.** Nếu duyệt ẩn cá nhân, đề xuất PUT/DELETE /users/me/hidden-posts/:id và /users/me/blocked-users/:id. Chốt tác động từng viewer và tương thích feed.
- **NV66 · Quyền hiển thị nút và quyền thực thi thao tác.** Dùng API cập nhật post, participants và các route Admin có RequireAdmin. 
- **NV67 · Chuẩn hóa URL media khi ghi.** Tái sử dụng API lưu media/profile/chat sau khi xác minh các route đều gọi NormalizeMediaPath. 
- **NV68 · Suy kiểu ảnh/video cho từng mục album.** Mở rộng DTO media_items trên GET post/feed/recommended, giữ tương thích DTO cũ. **Điểm cần duyệt hoặc xác nhận.** Dùng cùng đề xuất media_items của NV17 cho get/feed/recommended. Reader cũ vẫn đọc được album đồng nhất và hỗn hợp.
- **NV70 · Cache, dữ liệu tạm và trạng thái khi đọc lỗi.** Tái sử dụng profile/search và /notifications/unread-count.

<a id="m21"></a>

## M21 · Flutter Web và các màn hình

- **NV63 · Chuyển từ feed sang đề xuất và kết thúc phân trang.** GET /posts/feed và /posts/recommended. Bổ sung has_more cho recommended. **Điểm cần duyệt hoặc xác nhận.** Đề xuất has_more trên GET /posts/recommended. Kiểm trang cuối đúng bằng limit, giữ items cho bản Flutter đang dùng.
- **NV65 · Đăng ký Web, điều hướng và phiên vừa cấp.** POST /auth/register hiện có. 
- **NV66 · Quyền hiển thị nút và quyền thực thi thao tác.** Dùng API cập nhật post, participants và các route Admin có RequireAdmin. 
- **NV67 · Chuẩn hóa URL media khi ghi.** Tái sử dụng API lưu media/profile/chat sau khi xác minh các route đều gọi NormalizeMediaPath. 
- **NV68 · Suy kiểu ảnh/video cho từng mục album.** Mở rộng DTO media_items trên GET post/feed/recommended, giữ tương thích DTO cũ. **Điểm cần duyệt hoặc xác nhận.** Dùng cùng đề xuất media_items của NV17 cho get/feed/recommended. Reader cũ vẫn đọc được album đồng nhất và hỗn hợp.
- **NV70 · Cache, dữ liệu tạm và trạng thái khi đọc lỗi.** Tái sử dụng profile/search và /notifications/unread-count.

<a id="m22"></a>

## M22 · Admin Dashboard và phiên quản trị

- **NV47 · Quản lý người dùng và khóa tài khoản.** GET /admin/users và PUT /admin/users/:id/block. 
- **NV48 · Duyệt tay, tìm và xóa nội dung.** Tái sử dụng các route action, list, DELETE theo posts/stories/comments của Admin. 
- **NV50 · Dashboard, biểu đồ, summary và playground.** GET /admin/dashboard/stats, /charts và /admin/moderation/summary. **Điểm cần duyệt hoặc xác nhận.** Chốt tập target, định nghĩa blocked và múi giờ theo từng series. Giữ tên trường dashboard đến khi React đã xác nhận.
- **NV66 · Quyền hiển thị nút và quyền thực thi thao tác.** Dùng API cập nhật post, participants và các route Admin có RequireAdmin.


### M1-03 · Đối chiếu hợp đồng sau sửa NV57

- Gateway duy trì POST /api/v1/posts/:id/share kèm JWT. Test qua HTTP xác nhận có đúng path nội bộ, query post_id và body. Chat với PostgreSQL thật trả 200 và data.conversation_id cùng data.message.id khi chia sẻ cho một người.
- Chat dùng tên tham số nội bộ message_id trên cả POST read và POST/DELETE reactions. Đường dẫn client là chuỗi UUID tại cùng vị trí. JSON và quyền giữ theo hợp đồng hiện hữu, với data.read, data.reacted và data.removed. Test xác nhận 200, thiếu JWT 401 và UUID sai 400.
- Đã chạy caller Dart hiện tại bằng Flutter test VM qua Gateway, Identity, Chat và PostgreSQL 16 thử. Share gửi `recipient_id` và đọc `data.conversation_id`, `data.message.id`, `data.message.shared_post_id`. Read dùng cả alias theo message và body `message_id` theo conversation. Add reaction gửi `emoji`, `conversation_id`. Remove gửi `conversation_id` trong query. Tải lại lịch sử xác nhận thêm và xóa reaction.
- Runtime trả lỗi HTTP 400 với code 20001 cho UUID sai, HTTP 401 với code 30003 khi thiếu JWT, và HTTP 403 với code 30006 khi tài khoản khác không thuộc hội thoại. Caller ánh xạ cả ba thành `ApiException` có đúng mã. [Bài thử](../frontend/mobile_app/test/integration/m1_gateway_contract_test.dart)


### M1-F01 · Mốc đã đọc, xác minh trên PostgreSQL 16.6

POST /api/v1/chats/conversations/:id/read nhận message_id trong JSON. POST /api/v1/chats/messages/:message_id/read suy ra hội thoại từ tin nhắn. Cả hai trả HTTP 200 với data.read=true khi cập nhật thành công. Hội thoại chỉ định phải khớp với tin, và người gọi phải là thành viên. Nếu không có bản ghi thỏa điều kiện, handler dùng lỗi Forbidden hiện có (HTTP 403), giữ mốc trước và không phát read_receipt. Khi thành công sự kiện mang ID hội thoại, người dùng và tin nhắn đã ghi. Hai route và payload công khai giữ nguyên.

### 06/12/2026 · M3-F02 · Hiệu lực khóa tài khoản

Sau khi transaction khóa đã commit, token hợp lệ của tài khoản bị khóa nhận HTTP 403/30005 ở service có DB và handshake Chat. WebSocket kiểm đúng token query. Gateway dùng GET /api/v1/users/me của Identity cho upload và AI cần đăng nhập. Trạng thái DB không xác minh được trả 500/90001. Tài khoản đã mở khóa có thể dùng lại access token còn hạn. Refresh token đã thu hồi vẫn bị từ chối 401/30002. Không có endpoint mới. Kết nối WS đã mở trước lúc khóa nằm ngoài kiểm tra handshake.

### 06/12/2026 · M3-F03 · Tham số pool nội bộ

OpenPostgresPool nhận sáu giá trị nguyên gốc. Caller truyền trực tiếp mật khẩu và tên database, kể cả ký tự đặc biệt. core/config thực hiện mã hóa URL một lần trước khi chuyển pgx. Đã kiểm SCRAM với PostgreSQL local và lỗi DSN có mật khẩu được che.

### 08/12/2026 · M2-01 · Gateway local

[Gateway](../backend/services/gateway/cmd/server/main.go#L43) giới hạn theo IP, 300 request trong 60 giây trên router chung gồm /health và thêm 30 request trong 60 giây cho /api/v1/auth/*path. Khi tắt Redis, bộ đếm nằm trong tiến trình. Đã đo lỗi HTTP 429 với code 20002 tại lượt 301 và lượt auth 31. [registerPostRoutes](../backend/services/gateway/cmd/server/main.go#L238) chuyển POST share đến Chat, dùng ID từ path để thay post_id trong query và giữ source. Đã kiểm với body chỉ có recipient_id. Quy tắc ưu tiên post_id trong JSON của Chat ở bảng đầu tài liệu vẫn áp dụng.

### 08/12/2026 · M2-02 · Kiểm chứng cửa sổ giới hạn local

Khi Redis tắt, mỗi bộ đếm bắt đầu từ request đầu tiên của IP trong nhóm tương ứng. Lượt auth cũng được tính vào hạn mức chung. Sau khi đạt cả hai ngưỡng, GET conversations hoạt động lại ở giây 61 của nhóm chung, trong khi login vẫn trả 429/20002 đến khi cửa sổ auth riêng kết thúc. POST reaction bị giới hạn chưa ghi DB. Gửi lại sau reset đã tạo một reaction trên fixture. [Điều kiện reset](../backend/core/middleware/ratelimit.go#L58).

### 08/12/2026 · M2-03 · Flutter và Gateway v1 trên local

[GoApiClient](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L730) gọi đường dẫn dưới /api/v1. [Test M2](../frontend/mobile_app/test/integration/m2_gateway_contract_test.dart) dùng [GatewayTrace](../frontend/mobile_app/test/integration/gateway_trace.dart) để đối chiếu request và JSON nhận được trước khi caller giải mã. Request thành công có Bearer của đúng actor và Content-Type application/json. Response có HTTP 200, code 20000 và message kiểu chuỗi.

| Phương thức và đường dẫn | Dữ liệu Flutter gửi | data và cách caller xử lý |
|---|---|---|
| POST /posts/{post}/share | JSON {"recipient_id":"{reader}"} | Gateway chuyển /chats/share-post?post_id={post}. Kết quả caller bằng data, có conversation_id, message.id, message.shared_post_id khớp bài và message.from_id khớp người gửi. |
| POST /chats/messages/{id}/read | Body rỗng khi chưa có ID hội thoại | {"read":true}, Future<void> hoàn tất |
| POST /chats/conversations/{chat}/read | JSON {"message_id":"{id}"} | {"read":true}, Future<void> hoàn tất |
| POST /chats/messages/{id}/reactions | JSON {"conversation_id":"{chat}","emoji":"👍"} | {"reacted":true} |
| DELETE /chats/messages/{id}/reactions?conversation_id={chat} | Body rỗng | {"removed":true} |

Bốn ca lỗi đều lược bỏ data và được Flutter chuyển thành ApiException với code và message từ response. ID tin sai khi thêm reaction trả 400/20001, khách share thiếu Authorization trả 401/30003, người ngoài thêm reaction trả 403/30006. Login với thông tin trống ban đầu trả 400/20001, đến giới hạn auth trả 429/20002. Ca 429 dùng Gateway thử riêng, bật M2_ISOLATED_RATE_TEST=true và chạy cuối. Số lần đến ngưỡng được đo riêng ở M2-02.

Source PowerSync cũ tại packages/database_client/lib/src/database_client.dart:1024 tra bài và dùng hội thoại chung đầu tiên. M2 kiểm HTTP v1 với cặp người dùng mới. Quy tắc chọn hội thoại và khác biệt khi bài vắng thuộc M12/NV36. Đối chiếu mốc đọc cũ và giới hạn bằng chứng UI reaction theo [baseline M1](reviews/M1_REVIEW.md#L68). Không có Gateway v1 tương ứng trong bản PowerSync để so từng trường HTTP.

### 13/12/2026 · M4-01 · Xác minh Identity local

POST /auth/refresh chỉ cho phép một lần rotation thành công trên cùng token. Lần lặp trả 401/30002. Lỗi SQL khi tìm phiên đi theo 500/90001. POST /auth/logout dùng JWT, chỉ cập nhật hàng cùng user_id và hash refresh_token. Logout lặp thành công. Khi tắt Redis, access token có thể còn hiệu lực đến exp. Khi bật Redis, TTL mục tiêu là số giây còn lại làm tròn lên. Quyết định sau kiểm thử được ghi dưới đây.

### 13/12/2026 · M4-01 · Hợp đồng logout đã duyệt

NV06–08 DEFERRED. Giữ POST /api/v1/auth/logout với Bearer JWT và JSON refresh_token. Thành công trả 200/20000 và data.logged_out=true. Lỗi cập nhật SQL hoặc lỗi ghi blacklist khi bật Redis trả HTTP 500 với code 90001, message chung và bỏ trường data. Nếu SQL thất bại, dừng trước khi chặn access token để cho phép thử lại. Nếu Redis thất bại sau SQL, refresh token đã thu hồi vẫn bị thu hồi. Có thể gửi lại cùng yêu cầu khi access token còn hợp lệ. Khi Redis tắt, chỉ thu hồi refresh token bằng SQL và access token có thể còn dùng được tới exp. Middleware có thể trả 401 nếu access token đã bị chặn hoặc hết hạn.

### 13/12/2026 · M4-02 · Xác nhận qua Gateway local

Đã xác minh POST /auth/logout qua Identity với cả lỗi SQL và lỗi ghi Miniredis. Cả hai trả 500/90001 và bỏ data. Lỗi SQL giữ refresh token active trong ca khóa hàng. Lỗi ghi Miniredis xảy ra sau khi refresh token đã bị thu hồi. Retry sau phục hồi trả logged_out=true, access đã chặn trả 401/30001 khi dùng lại. Redis tắt cho phép logout lặp 200/20000. Xem bảng kiểm tra M4-02 trong MIGRATION_TASKS.md.

### 13/12/2026 · M4-03 · Đối chiếu Flutter và Dashboard

Dùng Gateway và Identity build từ source, PostgreSQL 16.6 riêng nạp phần Up của 00001, Miniredis. Flutter chạy GoApiClient qua flutter test. Dashboard chạy apiClient.ts được TypeScript biên dịch trong Node với fetch thật và localStorage trong bộ nhớ, tài khoản thử có role admin. Chỉ kiểm tra tầng client. Bản Supabase cũ quản phiên qua SDK và dọn PowerSync lúc logout, đối chiếu theo hành vi đăng nhập và kết thúc phiên. Phiên bản HTTP hiện tại theo hợp đồng M4-01 đã duyệt.

| Endpoint POST dưới /api/v1 | Request và response | Kết quả |
|---|---|---|
| /auth/register | Flutter gửi email, password, username và full_name. HTTP 200, data.user.id trùng currentUserId và role là user. | Đạt trên Flutter. Dashboard dùng tài khoản đã tạo sẵn. |
| /auth/login | Cả hai gửi email và password, nhận access_token, refresh_token và user. | Flutter đăng nhập lại đúng ID, Dashboard đọc đúng role admin. |
| /auth/refresh | JSON refresh_token. Backend trả cặp token mới. | Cả hai cập nhật token khi tự refresh sau 401. |
| /auth/logout | Bearer và refresh_token của cùng phiên hiện hành. Thành công 200/20000 với logged_out=true. | Đăng xuất trực tiếp đạt. Khi phải refresh trước, cả hai gửi lại body cũ. Sau logout 200, thử dùng refresh token mới vẫn nhận 200 từ /auth/refresh. |
| /auth/logout khi Miniredis báo lỗi | HTTP 500/90001. | GoApiClient.logout trả về bình thường và xóa token. Dashboard authApi.logout ném Error mang message server. Đọc Layout.tsx thấy catch bỏ qua lỗi và chuyển về login. |

Điều kiện cho M4-04 là khi 401 dẫn đến refresh thành công, lần logout thứ hai phải dùng cả hai token mới, sau đó refresh bằng token vừa thu hồi phải trả 401/30002. Khi 500, báo lỗi để người dùng thử lại theo hợp đồng. Không lưu token thô vào log. Hai ca Flutter và hai kịch bản Dashboard dùng để tái hiện trạng thái hiện tại. Kết quả chạy của probe xác nhận lỗi, chưa phải nghiệm thu FE.
