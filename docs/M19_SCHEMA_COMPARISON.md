# M19-01 · Đối chiếu PostgreSQL · 04/12/2026

M1-08 đã đạt. Hai database mới từ template0 trên cùng PostgreSQL 16.6 dùng cùng owner fixture. DB thứ nhất nạp database_schema_complete.sql; DB thứ hai chạy Goose v3.24.1 theo backend/Makefile và đạt version 4. CLI thử được kiểm SHA-256 theo checksums.txt của release; repo không ghim phiên bản. Bảng quản lý goose_db_version được loại khỏi thống kê nghiệp vụ.

| Catalog public | Init SQL | Goose |
|---|---:|---:|
| Bảng nghiệp vụ / cột | 23 / 200 | 23 / 200 |
| PK / FK / UNIQUE / CHECK | 23 / 42 / 13 / 12 | 23 / 42 / 13 / 12 |
| Index / enum / trigger | 74 / 10 / 5 | 74 / 10 / 5 |
| Routine ngoài extension / extension đã cài | 2 / 3 | 2 / 3 |
| Policy RLS | 0 | 0 |

**NV58.** Đã so từng dòng catalog gồm kiểu cột, nullability, default, định nghĩa constraint/index, thứ tự enum và trigger. Các index và constraint được so bằng định nghĩa, tên index và tên constraint không nằm trong phép so. Init gắn năm trigger vào update_updated_at_column(); Goose gắn vào set_updated_at(). Cả hai hàm gán NEW.updated_at = NOW(). Trên cả hai DB, UPDATE users với một timestamp cũ cho kết quả đúng thời gian transaction. Hàm is_conversation_participant của init dùng public.participants; bản Goose dùng participants phụ thuộc search_path. Với search_path mặc định, ca thành viên=true và người ngoài=false đạt cả hai. Chưa chốt search_path của role triển khai.

**NV59.** Chủ sở hữu ở fixture là fixture, cả 23 bảng tắt RLS, ACL bảng dùng mặc định. Kiểm quyền hiệu lực bằng một role NOLOGIN mới, không grant: has_table_privilege trả false cho SELECT và INSERT trên messages ở cả hai DB. TestMessageRoutesPostgres chạy trực tiếp qua router Chat và DB, đạt cả hai (bao gồm mốc đọc hợp lệ và sai hội thoại); không đại diện toàn bộ ma trận role API. Legacy database_schema_master.sql có 30 câu CREATE POLICY; cần catalog đã ẩn thông tin của deployment để xác định policy thực sự hiệu lực. Chủ DB, role kết nối và người dùng JWT là các danh tính khác nhau.

**NV62.** Giữ toàn bộ sáu bảng. FK catalog xác nhận attachments → messages; calls → profiles và conversations; images/videos → profiles và posts; story_interactions → stories và profiles; media_moderation_results → posts và stories. Go Chat ghi attachment URL trên messages. Chưa xác định đầy đủ reader, writer, chủ dữ liệu, BI/job ngoài repo hay thời hạn lưu cho sáu bảng. Không suy ra bảng dư từ fixture rỗng hoặc tìm kiếm source.

**Trạng thái.** Hoàn tất đối chiếu fixture. M19-01 còn mở cho catalog triển khai, role/search_path và chính sách hiệu lực, số hàng/quan hệ trước–sau migration cùng xác nhận consumer/retention NV62. Chưa đủ cơ sở chọn DDL hoặc thay quyền; task không cần API mới. Hai DB fixture riêng đã được giữ để kiểm tiếp, server đã dừng. Không dùng volume triển khai. Để tiếp tục, cần bản xuất metadata đã ẩn danh (không cần mật khẩu hay bản ghi người dùng), số đếm theo bảng/FK và xác nhận của chủ dữ liệu. Việc dùng fixture thay dữ liệu lịch sử đã chấp nhận ở M1 chỉ áp dụng phạm vi M1.

<details><summary>Catalog init chuẩn hóa đã dùng để so sánh</summary>

```text
column | attachments.asset_url | text nullable=t default=
column | attachments.author_link | text nullable=t default=
column | attachments.author_name | text nullable=t default=
column | attachments.created_at | timestamp with time zone nullable=f default=now()
column | attachments.id | uuid nullable=f default=gen_random_uuid()
column | attachments.image_url | text nullable=t default=
column | attachments.message_id | uuid nullable=f default=
column | attachments.og_scrape_url | text nullable=t default=
column | attachments.text | text nullable=t default=
column | attachments.thumb_url | text nullable=t default=
column | attachments.title | text nullable=t default=
column | attachments.title_link | text nullable=t default=
column | attachments.type | attachment_type nullable=f default='image'::attachment_type
column | calls.call_type | call_type_enum nullable=f default=
column | calls.caller_id | uuid nullable=f default=
column | calls.channel_name | text nullable=f default=
column | calls.conversation_id | uuid nullable=t default=
column | calls.ended_at | timestamp with time zone nullable=t default=
column | calls.id | uuid nullable=f default=gen_random_uuid()
column | calls.receiver_id | uuid nullable=t default=
column | calls.started_at | timestamp with time zone nullable=t default=now()
column | calls.status | call_status_enum nullable=f default='ringing'::call_status_enum
column | comments.content | text nullable=f default=
column | comments.created_at | timestamp with time zone nullable=f default=now()
column | comments.id | uuid nullable=f default=gen_random_uuid()
column | comments.is_blocked | boolean nullable=t default=false
column | comments.moderated_at | timestamp with time zone nullable=t default=
column | comments.moderation_labels | text[] nullable=t default='{}'::text[]
column | comments.moderation_reason | text nullable=t default=
column | comments.moderation_status | text nullable=t default='pending'::text
column | comments.post_id | uuid nullable=f default=
column | comments.replied_to_comment_id | uuid nullable=t default=
column | comments.toxicity_score | integer nullable=t default=0
column | comments.user_id | uuid nullable=f default=
column | conversations.avatar_url | text nullable=t default=
column | conversations.created_at | timestamp with time zone nullable=f default=now()
column | conversations.id | uuid nullable=f default=gen_random_uuid()
column | conversations.is_vanish_mode | boolean nullable=t default=false
column | conversations.leader_id | uuid nullable=t default=
column | conversations.name | text nullable=f default=
column | conversations.type | conversation_type nullable=f default='one-on-one'::conversation_type
column | conversations.updated_at | timestamp with time zone nullable=f default=now()
column | images.blur_hash | text nullable=t default=
column | images.created_at | timestamp with time zone nullable=f default=now()
column | images.id | uuid nullable=f default=gen_random_uuid()
column | images.owner_id | uuid nullable=f default=
column | images.post_id | uuid nullable=t default=
column | images.url | text nullable=f default=
column | likes.comment_id | uuid nullable=t default=
column | likes.created_at | timestamp with time zone nullable=f default=now()
column | likes.id | uuid nullable=f default=gen_random_uuid()
column | likes.post_id | uuid nullable=t default=
column | likes.user_id | uuid nullable=f default=
column | media_moderation_results.created_at | timestamp with time zone nullable=f default=now()
column | media_moderation_results.id | uuid nullable=f default=gen_random_uuid()
column | media_moderation_results.media_type | text nullable=f default=
column | media_moderation_results.media_url | text nullable=f default=
column | media_moderation_results.moderated_at | timestamp with time zone nullable=t default=
column | media_moderation_results.moderation_labels | text[] nullable=t default='{}'::text[]
column | media_moderation_results.moderation_reason | text nullable=t default=
column | media_moderation_results.moderation_score | integer nullable=f default=0
column | media_moderation_results.moderation_status | text nullable=f default='pending'::text
column | media_moderation_results.post_id | uuid nullable=t default=
column | media_moderation_results.raw_result | jsonb nullable=t default='{}'::jsonb
column | media_moderation_results.story_id | uuid nullable=t default=
column | media_moderation_results.target_id | uuid nullable=f default=
column | media_moderation_results.target_type | text nullable=f default=
column | message_reactions.created_at | timestamp with time zone nullable=f default=now()
column | message_reactions.emoji | text nullable=f default=
column | message_reactions.id | uuid nullable=f default=gen_random_uuid()
column | message_reactions.message_id | uuid nullable=f default=
column | message_reactions.user_id | uuid nullable=f default=
column | messages.conversation_id | uuid nullable=f default=
column | messages.created_at | timestamp with time zone nullable=f default=now()
column | messages.expires_at | timestamp with time zone nullable=t default=
column | messages.from_id | uuid nullable=f default=
column | messages.from_username | text nullable=t default=
column | messages.id | uuid nullable=f default=gen_random_uuid()
column | messages.is_deleted | integer nullable=f default=0
column | messages.is_edited | integer nullable=f default=0
column | messages.is_read | integer nullable=f default=0
column | messages.is_vanish | boolean nullable=t default=false
column | messages.media_duration | integer nullable=t default=0
column | messages.message | text nullable=f default=
column | messages.message_type | text nullable=t default='text'::text
column | messages.reply_message_attachment_url | text nullable=t default=
column | messages.reply_message_id | uuid nullable=t default=
column | messages.reply_message_message | text nullable=t default=
column | messages.reply_message_username | text nullable=t default=
column | messages.shared_post_id | uuid nullable=t default=
column | messages.type | message_type nullable=f default='text'::message_type
column | messages.updated_at | timestamp with time zone nullable=f default=now()
column | moderation_logs.action | text nullable=f default=
column | moderation_logs.created_at | timestamp with time zone nullable=f default=now()
column | moderation_logs.id | uuid nullable=f default=gen_random_uuid()
column | moderation_logs.moderator_id | uuid nullable=t default=
column | moderation_logs.reason | text nullable=t default=''::text
column | moderation_logs.score | integer nullable=t default=0
column | moderation_logs.target_id | uuid nullable=f default=
column | moderation_logs.target_type | text nullable=f default=
column | notifications.body | text nullable=f default=
column | notifications.created_at | timestamp with time zone nullable=f default=now()
column | notifications.id | uuid nullable=f default=gen_random_uuid()
column | notifications.is_read | boolean nullable=f default=false
column | notifications.recipient_id | uuid nullable=f default=
column | notifications.sender_id | uuid nullable=t default=
column | notifications.target_id | uuid nullable=t default=
column | notifications.target_type | text nullable=t default=
column | notifications.title | text nullable=t default=
column | notifications.type | notification_type_enum nullable=f default=
column | participants.conversation_id | uuid nullable=f default=
column | participants.created_at | timestamp with time zone nullable=f default=now()
column | participants.id | uuid nullable=f default=gen_random_uuid()
column | participants.last_read_message_id | uuid nullable=t default=
column | participants.nickname | text nullable=t default=
column | participants.user_id | uuid nullable=f default=
column | posts.caption | text nullable=t default=
column | posts.created_at | timestamp with time zone nullable=f default=now()
column | posts.id | uuid nullable=f default=gen_random_uuid()
column | posts.is_blocked | boolean nullable=t default=false
column | posts.media | text nullable=t default=
column | posts.moderated_at | timestamp with time zone nullable=t default=
column | posts.moderation_labels | text[] nullable=t default='{}'::text[]
column | posts.moderation_reason | text nullable=t default='Pending AI media moderation'::text
column | posts.moderation_score | integer nullable=t default=0
column | posts.moderation_status | text nullable=t default='pending'::text
column | posts.updated_at | timestamp with time zone nullable=t default=now()
column | posts.user_id | uuid nullable=f default=
column | profiles.avatar_url | text nullable=t default=
column | profiles.bio | text nullable=t default=''::text
column | profiles.created_at | timestamp with time zone nullable=f default=now()
column | profiles.email | text nullable=f default=
column | profiles.full_name | text nullable=t default=
column | profiles.id | uuid nullable=f default=
column | profiles.is_blocked | boolean nullable=f default=false
column | profiles.push_token | text nullable=t default=
column | profiles.role | text nullable=f default='user'::text
column | profiles.updated_at | timestamp with time zone nullable=f default=now()
column | profiles.username | text nullable=t default=
column | refresh_tokens.created_at | timestamp with time zone nullable=f default=now()
column | refresh_tokens.expires_at | timestamp with time zone nullable=f default=
column | refresh_tokens.id | uuid nullable=f default=gen_random_uuid()
column | refresh_tokens.revoked | boolean nullable=f default=false
column | refresh_tokens.token | text nullable=f default=
column | refresh_tokens.user_id | uuid nullable=f default=
column | reports.created_at | timestamp with time zone nullable=f default=now()
column | reports.description | text nullable=t default=''::text
column | reports.id | uuid nullable=f default=gen_random_uuid()
column | reports.reason | text nullable=f default=
column | reports.reporter_id | uuid nullable=t default=
column | reports.resolved_at | timestamp with time zone nullable=t default=
column | reports.status | report_status_enum nullable=f default='pending'::report_status_enum
column | reports.target_id | uuid nullable=f default=
column | reports.target_type | report_target_enum nullable=f default=
column | saved_posts.created_at | timestamp with time zone nullable=f default=now()
column | saved_posts.id | uuid nullable=f default=gen_random_uuid()
column | saved_posts.post_id | uuid nullable=f default=
column | saved_posts.user_id | uuid nullable=f default=
column | stories.content_type | story_content_type nullable=f default=
column | stories.content_url | text nullable=f default=
column | stories.created_at | timestamp with time zone nullable=f default=now()
column | stories.duration | integer nullable=t default=5
column | stories.expires_at | timestamp with time zone nullable=f default=(now() + '1 day'::interval)
column | stories.id | uuid nullable=f default=gen_random_uuid()
column | stories.is_blocked | boolean nullable=t default=false
column | stories.moderated_at | timestamp with time zone nullable=t default=
column | stories.moderation_labels | text[] nullable=t default='{}'::text[]
column | stories.moderation_reason | text nullable=t default='Pending AI media moderation'::text
column | stories.moderation_score | integer nullable=t default=0
column | stories.moderation_status | text nullable=t default='pending'::text
column | stories.user_id | uuid nullable=f default=
column | story_interactions.created_at | timestamp with time zone nullable=f default=now()
column | story_interactions.id | uuid nullable=f default=gen_random_uuid()
column | story_interactions.response_data | jsonb nullable=f default='{}'::jsonb
column | story_interactions.story_id | uuid nullable=f default=
column | story_interactions.user_id | uuid nullable=f default=
column | story_interactions.widget_type | text nullable=f default=
column | story_views.id | uuid nullable=f default=gen_random_uuid()
column | story_views.story_id | uuid nullable=f default=
column | story_views.viewed_at | timestamp with time zone nullable=f default=now()
column | story_views.viewer_id | uuid nullable=f default=
column | subscriptions.created_at | timestamp with time zone nullable=f default=now()
column | subscriptions.id | uuid nullable=f default=gen_random_uuid()
column | subscriptions.subscribed_to_id | uuid nullable=f default=
column | subscriptions.subscriber_id | uuid nullable=f default=
column | users.created_at | timestamp with time zone nullable=f default=now()
column | users.email | text nullable=f default=
column | users.id | uuid nullable=f default=gen_random_uuid()
column | users.is_blocked | boolean nullable=f default=false
column | users.password_hash | text nullable=f default=
column | users.role | text nullable=f default='user'::text
column | users.updated_at | timestamp with time zone nullable=f default=now()
column | videos.blur_hash | text nullable=f default=
column | videos.created_at | timestamp with time zone nullable=f default=now()
column | videos.duration | integer nullable=t default=0
column | videos.first_frame_url | text nullable=f default=
column | videos.id | uuid nullable=f default=gen_random_uuid()
column | videos.owner_id | uuid nullable=f default=
column | videos.post_id | uuid nullable=t default=
column | videos.url | text nullable=f default=
constraint | attachments | FOREIGN KEY (message_id) REFERENCES messages(id) ON DELETE CASCADE
constraint | attachments | PRIMARY KEY (id)
constraint | calls | FOREIGN KEY (caller_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | calls | FOREIGN KEY (conversation_id) REFERENCES conversations(id) ON DELETE CASCADE
constraint | calls | FOREIGN KEY (receiver_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | calls | PRIMARY KEY (id)
constraint | comments | CHECK ((moderation_status = ANY (ARRAY['pending'::text, 'approved'::text, 'manual_review'::text, 'blocked'::text])))
constraint | comments | FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE
constraint | comments | FOREIGN KEY (replied_to_comment_id) REFERENCES comments(id) ON DELETE CASCADE
constraint | comments | FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | comments | PRIMARY KEY (id)
constraint | conversations | FOREIGN KEY (leader_id) REFERENCES profiles(id) ON DELETE SET NULL
constraint | conversations | PRIMARY KEY (id)
constraint | images | FOREIGN KEY (owner_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | images | FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE
constraint | images | PRIMARY KEY (id)
constraint | likes | FOREIGN KEY (comment_id) REFERENCES comments(id) ON DELETE CASCADE
constraint | likes | FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE
constraint | likes | FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | likes | PRIMARY KEY (id)
constraint | likes | UNIQUE (user_id, comment_id)
constraint | likes | UNIQUE (user_id, post_id)
constraint | media_moderation_results | CHECK ((media_type = ANY (ARRAY['image'::text, 'video'::text])))
constraint | media_moderation_results | CHECK ((moderation_status = ANY (ARRAY['pending'::text, 'approved'::text, 'manual_review'::text, 'blocked'::text])))
constraint | media_moderation_results | CHECK ((target_type = ANY (ARRAY['post'::text, 'story'::text])))
constraint | media_moderation_results | FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE
constraint | media_moderation_results | FOREIGN KEY (story_id) REFERENCES stories(id) ON DELETE CASCADE
constraint | media_moderation_results | PRIMARY KEY (id)
constraint | media_moderation_results | UNIQUE (target_type, target_id, media_url)
constraint | message_reactions | FOREIGN KEY (message_id) REFERENCES messages(id) ON DELETE CASCADE
constraint | message_reactions | FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | message_reactions | PRIMARY KEY (id)
constraint | message_reactions | UNIQUE (message_id, user_id)
constraint | messages | FOREIGN KEY (conversation_id) REFERENCES conversations(id) ON DELETE CASCADE
constraint | messages | FOREIGN KEY (from_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | messages | FOREIGN KEY (reply_message_id) REFERENCES messages(id) ON DELETE SET NULL
constraint | messages | FOREIGN KEY (shared_post_id) REFERENCES posts(id) ON DELETE SET NULL
constraint | messages | PRIMARY KEY (id)
constraint | moderation_logs | CHECK ((target_type = ANY (ARRAY['post'::text, 'comment'::text, 'story'::text, 'user'::text, 'report'::text])))
constraint | moderation_logs | FOREIGN KEY (moderator_id) REFERENCES users(id) ON DELETE SET NULL
constraint | moderation_logs | PRIMARY KEY (id)
constraint | notifications | CHECK ((target_type = ANY (ARRAY['post'::text, 'comment'::text, 'story'::text, 'user'::text, 'message'::text])))
constraint | notifications | FOREIGN KEY (recipient_id) REFERENCES users(id) ON DELETE CASCADE
constraint | notifications | FOREIGN KEY (sender_id) REFERENCES users(id) ON DELETE SET NULL
constraint | notifications | PRIMARY KEY (id)
constraint | participants | FOREIGN KEY (conversation_id) REFERENCES conversations(id) ON DELETE CASCADE
constraint | participants | FOREIGN KEY (last_read_message_id) REFERENCES messages(id) ON DELETE SET NULL
constraint | participants | FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | participants | PRIMARY KEY (id)
constraint | participants | UNIQUE (conversation_id, user_id)
constraint | posts | CHECK ((moderation_status = ANY (ARRAY['pending'::text, 'approved'::text, 'manual_review'::text, 'blocked'::text])))
constraint | posts | FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | posts | PRIMARY KEY (id)
constraint | profiles | CHECK (((char_length(username) >= 3) AND (char_length(username) <= 30)))
constraint | profiles | CHECK ((role = ANY (ARRAY['user'::text, 'admin'::text, 'moderator'::text])))
constraint | profiles | FOREIGN KEY (id) REFERENCES users(id) ON DELETE CASCADE
constraint | profiles | PRIMARY KEY (id)
constraint | profiles | UNIQUE (email)
constraint | profiles | UNIQUE (username)
constraint | refresh_tokens | FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
constraint | refresh_tokens | PRIMARY KEY (id)
constraint | refresh_tokens | UNIQUE (token)
constraint | reports | FOREIGN KEY (reporter_id) REFERENCES profiles(id) ON DELETE SET NULL
constraint | reports | PRIMARY KEY (id)
constraint | saved_posts | FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE
constraint | saved_posts | FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | saved_posts | PRIMARY KEY (id)
constraint | saved_posts | UNIQUE (user_id, post_id)
constraint | stories | CHECK ((moderation_status = ANY (ARRAY['pending'::text, 'approved'::text, 'manual_review'::text, 'blocked'::text])))
constraint | stories | FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | stories | PRIMARY KEY (id)
constraint | story_interactions | CHECK ((widget_type = ANY (ARRAY['poll'::text, 'qa'::text, 'countdown'::text])))
constraint | story_interactions | FOREIGN KEY (story_id) REFERENCES stories(id) ON DELETE CASCADE
constraint | story_interactions | FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | story_interactions | PRIMARY KEY (id)
constraint | story_interactions | UNIQUE (story_id, user_id, widget_type)
constraint | story_views | FOREIGN KEY (story_id) REFERENCES stories(id) ON DELETE CASCADE
constraint | story_views | FOREIGN KEY (viewer_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | story_views | PRIMARY KEY (id)
constraint | story_views | UNIQUE (story_id, viewer_id)
constraint | subscriptions | FOREIGN KEY (subscribed_to_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | subscriptions | FOREIGN KEY (subscriber_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | subscriptions | PRIMARY KEY (id)
constraint | subscriptions | UNIQUE (subscriber_id, subscribed_to_id)
constraint | users | CHECK ((role = ANY (ARRAY['user'::text, 'admin'::text, 'moderator'::text])))
constraint | users | PRIMARY KEY (id)
constraint | users | UNIQUE (email)
constraint | videos | FOREIGN KEY (owner_id) REFERENCES profiles(id) ON DELETE CASCADE
constraint | videos | FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE
constraint | videos | PRIMARY KEY (id)
enum | attachment_type | image,file,video,giphy,audio,url_preview
enum | call_status_enum | ringing,accepted,rejected,ended,missed
enum | call_type_enum | audio,video
enum | conversation_type | one-on-one,group
enum | media_type_enum | photo,video
enum | message_type | text,image,video,voice,post_share
enum | notification_type_enum | like,comment,follow,mention,moderation_alert,message
enum | report_status_enum | pending,approved,rejected
enum | report_target_enum | post,comment,user,story
enum | story_content_type | image,video
extension | pgcrypto | 1.3
extension | plpgsql | 1.0
extension | uuid-ossp | 1.1
index | attachments | ON public.attachments USING btree (id) unique=true
index | calls | ON public.calls USING btree (caller_id) unique=false
index | calls | ON public.calls USING btree (conversation_id) unique=false
index | calls | ON public.calls USING btree (id) unique=true
index | calls | ON public.calls USING btree (receiver_id) unique=false
index | comments | ON public.comments USING btree (id) unique=true
index | comments | ON public.comments USING btree (moderation_status) unique=false
index | comments | ON public.comments USING btree (post_id) unique=false
index | comments | ON public.comments USING btree (toxicity_score) unique=false
index | comments | ON public.comments USING btree (user_id) unique=false
index | conversations | ON public.conversations USING btree (id) unique=true
index | images | ON public.images USING btree (id) unique=true
index | likes | ON public.likes USING btree (comment_id) unique=false
index | likes | ON public.likes USING btree (id) unique=true
index | likes | ON public.likes USING btree (post_id) unique=false
index | likes | ON public.likes USING btree (user_id, comment_id) unique=true
index | likes | ON public.likes USING btree (user_id, post_id) unique=true
index | media_moderation_results | ON public.media_moderation_results USING btree (id) unique=true
index | media_moderation_results | ON public.media_moderation_results USING btree (target_type, target_id) unique=false
index | media_moderation_results | ON public.media_moderation_results USING btree (target_type, target_id, media_url) unique=true
index | message_reactions | ON public.message_reactions USING btree (id) unique=true
index | message_reactions | ON public.message_reactions USING btree (message_id) unique=false
index | message_reactions | ON public.message_reactions USING btree (message_id, user_id) unique=true
index | messages | ON public.messages USING btree (conversation_id) unique=false
index | messages | ON public.messages USING btree (created_at) unique=false
index | messages | ON public.messages USING btree (id) unique=true
index | moderation_logs | ON public.moderation_logs USING btree (id) unique=true
index | moderation_logs | ON public.moderation_logs USING btree (target_type, target_id) unique=false
index | notifications | ON public.notifications USING btree (id) unique=true
index | notifications | ON public.notifications USING btree (is_read) unique=false
index | notifications | ON public.notifications USING btree (recipient_id) unique=false
index | participants | ON public.participants USING btree (conversation_id) unique=false
index | participants | ON public.participants USING btree (conversation_id, user_id) unique=true
index | participants | ON public.participants USING btree (id) unique=true
index | participants | ON public.participants USING btree (user_id) unique=false
index | posts | ON public.posts USING btree (created_at DESC) unique=false
index | posts | ON public.posts USING btree (id) unique=true
index | posts | ON public.posts USING btree (is_blocked) unique=false
index | posts | ON public.posts USING btree (moderation_status) unique=false
index | posts | ON public.posts USING btree (user_id) unique=false
index | profiles | ON public.profiles USING btree (email) unique=true
index | profiles | ON public.profiles USING btree (id) unique=true
index | profiles | ON public.profiles USING btree (username) unique=false
index | profiles | ON public.profiles USING btree (username) unique=true
index | refresh_tokens | ON public.refresh_tokens USING btree (id) unique=true
index | refresh_tokens | ON public.refresh_tokens USING btree (token) unique=false
index | refresh_tokens | ON public.refresh_tokens USING btree (token) unique=true
index | refresh_tokens | ON public.refresh_tokens USING btree (user_id) unique=false
index | reports | ON public.reports USING btree (id) unique=true
index | reports | ON public.reports USING btree (reporter_id) unique=false
index | reports | ON public.reports USING btree (status) unique=false
index | reports | ON public.reports USING btree (target_type, target_id) unique=false
index | saved_posts | ON public.saved_posts USING btree (id) unique=true
index | saved_posts | ON public.saved_posts USING btree (user_id) unique=false
index | saved_posts | ON public.saved_posts USING btree (user_id, post_id) unique=true
index | stories | ON public.stories USING btree (expires_at) unique=false
index | stories | ON public.stories USING btree (id) unique=true
index | stories | ON public.stories USING btree (moderation_status) unique=false
index | stories | ON public.stories USING btree (user_id) unique=false
index | story_interactions | ON public.story_interactions USING btree (id) unique=true
index | story_interactions | ON public.story_interactions USING btree (story_id, user_id, widget_type) unique=true
index | story_views | ON public.story_views USING btree (id) unique=true
index | story_views | ON public.story_views USING btree (story_id) unique=false
index | story_views | ON public.story_views USING btree (story_id, viewer_id) unique=true
index | story_views | ON public.story_views USING btree (viewer_id) unique=false
index | subscriptions | ON public.subscriptions USING btree (id) unique=true
index | subscriptions | ON public.subscriptions USING btree (subscribed_to_id) unique=false
index | subscriptions | ON public.subscriptions USING btree (subscriber_id) unique=false
index | subscriptions | ON public.subscriptions USING btree (subscriber_id, subscribed_to_id) unique=true
index | users | ON public.users USING btree (email) unique=false
index | users | ON public.users USING btree (email) unique=true
index | users | ON public.users USING btree (id) unique=true
index | users | ON public.users USING btree (role) unique=false
index | videos | ON public.videos USING btree (id) unique=true
routine | is_conversation_participant | CREATE OR REPLACE FUNCTION public.is_conversation_participant(convo_id uuid, p_user_id uuid) RETURNS boolean LANGUAGE sql STABLE AS $function$ SELECT EXISTS ( SELECT 1 FROM public.participants WHERE conversation_id = convo_id AND user_id = p_user_id ); $function$
routine | update_updated_at_column | CREATE OR REPLACE FUNCTION public.update_updated_at_column() RETURNS trigger LANGUAGE plpgsql AS $function$ BEGIN NEW.updated_at = NOW(); RETURN NEW; END; $function$
table | attachments | owner=fixture rls=f force=f acl=default
table | calls | owner=fixture rls=f force=f acl=default
table | comments | owner=fixture rls=f force=f acl=default
table | conversations | owner=fixture rls=f force=f acl=default
table | images | owner=fixture rls=f force=f acl=default
table | likes | owner=fixture rls=f force=f acl=default
table | media_moderation_results | owner=fixture rls=f force=f acl=default
table | message_reactions | owner=fixture rls=f force=f acl=default
table | messages | owner=fixture rls=f force=f acl=default
table | moderation_logs | owner=fixture rls=f force=f acl=default
table | notifications | owner=fixture rls=f force=f acl=default
table | participants | owner=fixture rls=f force=f acl=default
table | posts | owner=fixture rls=f force=f acl=default
table | profiles | owner=fixture rls=f force=f acl=default
table | refresh_tokens | owner=fixture rls=f force=f acl=default
table | reports | owner=fixture rls=f force=f acl=default
table | saved_posts | owner=fixture rls=f force=f acl=default
table | stories | owner=fixture rls=f force=f acl=default
table | story_interactions | owner=fixture rls=f force=f acl=default
table | story_views | owner=fixture rls=f force=f acl=default
table | subscriptions | owner=fixture rls=f force=f acl=default
table | users | owner=fixture rls=f force=f acl=default
table | videos | owner=fixture rls=f force=f acl=default
trigger | conversations | CREATE TRIGGER update_conversations_updated_at BEFORE UPDATE ON public.conversations FOR EACH ROW EXECUTE FUNCTION update_updated_at_column()
trigger | messages | CREATE TRIGGER update_messages_updated_at BEFORE UPDATE ON public.messages FOR EACH ROW EXECUTE FUNCTION update_updated_at_column()
trigger | posts | CREATE TRIGGER update_posts_updated_at BEFORE UPDATE ON public.posts FOR EACH ROW EXECUTE FUNCTION update_updated_at_column()
trigger | profiles | CREATE TRIGGER update_profiles_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION update_updated_at_column()
trigger | users | CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON public.users FOR EACH ROW EXECUTE FUNCTION update_updated_at_column()
```
</details>

<details><summary>Chênh lệch catalog Goose so với init (dòng chỉ có ở Goose)</summary>

```text
routine | is_conversation_participant | CREATE OR REPLACE FUNCTION public.is_conversation_participant(convo_id uuid, p_user_id uuid) RETURNS boolean LANGUAGE sql STABLE AS $function$ SELECT EXISTS ( SELECT 1 FROM participants WHERE conversation_id = convo_id AND user_id = p_user_id ); $function$
routine | set_updated_at | CREATE OR REPLACE FUNCTION public.set_updated_at() RETURNS trigger LANGUAGE plpgsql AS $function$ BEGIN NEW.updated_at = NOW(); RETURN NEW; END; $function$
trigger | conversations | CREATE TRIGGER update_conversations_updated_at BEFORE UPDATE ON public.conversations FOR EACH ROW EXECUTE FUNCTION set_updated_at()
trigger | messages | CREATE TRIGGER update_messages_updated_at BEFORE UPDATE ON public.messages FOR EACH ROW EXECUTE FUNCTION set_updated_at()
trigger | posts | CREATE TRIGGER update_posts_updated_at BEFORE UPDATE ON public.posts FOR EACH ROW EXECUTE FUNCTION set_updated_at()
trigger | profiles | CREATE TRIGGER update_profiles_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION set_updated_at()
trigger | users | CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON public.users FOR EACH ROW EXECUTE FUNCTION set_updated_at()
```
</details>

## 04/12/2026 · NV62 · Consumer và khả năng giữ dữ liệu cũ

Nguồn Flutter gốc dưới đây là F:/DoAnTotNghiep - Copy/flutter_instagram_clone/packages. Đã đối chiếu cả SQL nhiều dòng, lớp truy cập DB, mô hình PowerSync, handler/service Go và entrypoint container AI. Các chủ thể trong bảng là thành phần phần mềm; chưa có xác nhận chủ dữ liệu vận hành hoặc thời hạn lưu.

| Bảng | Bằng chứng từ mã và cấu hình | Kết luận trong M19 |
|---|---|---|
| attachments | Flutter gốc đọc qua JOIN ở database_client/lib/src/database_client.dart:1232 và :1820; ghi các trường title, asset_url, ảnh và loại tệp ở :1436, sửa/xóa ở :1554–1565. Go Chat ghi một URL ngay trên messages tại backend/services/chat/internal/repository/chat_repo.go:308; truy vấn lịch sử :365 đọc URL này. | Có reader và writer gốc. Giữ bảng và metadata; bổ sung đối soát ở M12/NV34. |
| media_moderation_results | Worker legacy gọi _save_media_result từ _process_record và upsert theo từng media (legacy_docs/legacy_ai/media_moderator.py:34, :123). PowerSync gốc khai báo bảng trong shared/lib/src/models/schema.dart:211. Compose hiện build ai_service/AIModel và chạy gunicorn api:app, trong khi Post Go ghi moderation lên posts/stories (post_repo.go:106, :415). | Có writer lịch sử. Việc ghi kết quả tổng hợp trên đối tượng không chứng minh đã bảo toàn kết quả từng media. Cần xác nhận worker và consumer báo cáo bên ngoài. |
| images | Khai báo PowerSync gốc, shared/lib/src/models/schema.dart:47; FK tới profiles và posts. Go Post ghi posts.media trong CreatePost. | Chưa có bằng chứng đối soát từng hàng với posts.media. Giữ bảng. |
| videos | Khai báo PowerSync gốc, shared/lib/src/models/schema.dart:35; cùng kiểu liên kết owner/post. | Giữ bảng; cần đối soát tham chiếu và consumer video riêng. |
| calls | Service Go chuyển tiếp call_signal qua Hub (chat_service.go:456; websocket/hub.go:141). Catalog có FK conversation/caller/receiver. | Việc phát sự kiện không chứng minh đã ghi lịch sử cuộc gọi. Chưa xác định consumer lịch sử; giữ bảng. |
| story_interactions | Bảng có unique (story_id,user_id,widget_type); Go Post đọc/ghi lượt xem qua story_views (post_repo.go:426, :544). | Lượt xem và tương tác widget có ý nghĩa khác nhau. Giữ bảng; chưa xác nhận consumer tương tác. |

**Ca fixture đã chạy trên cả init và Goose.** Tạo một tin có hai hàng attachments với hai asset_url và tiêu đề khác nhau; không điền messages.reply_message_attachment_url. JOIN gốc trả 2 hàng, biểu thức URL của Go trả chuỗi rỗng. Xóa tin trong transaction thử làm số attachment còn lại bằng 0 do FK cascade. Rollback sau mỗi ca, cả hai DB đạt. Phép thử chứng minh có dạng dữ liệu cũ mà cột URL đơn không biểu diễn; chưa khẳng định dữ liệu triển khai có bao nhiêu tin như vậy. Đối soát trước chuyển đổi cần đếm riêng tin có nhiều attachment, tin có attachment nhưng URL inline trống và số attachment không có tin cha.

**NV59 · Cấu hình trong repo.** Compose khai báo cùng biến POSTGRES_USER cho container DB và bốn service Go (docker-compose.yml:27, :94, :124, :155, :185), mặc định postgres. Init SQL được mount vào docker-entrypoint-initdb.d (:31). Các mặc định không xác định role, search_path, ACL hoặc policy của volume đang dùng. Chưa có thông tin kết nối tới deployment được chỉ định cho tác vụ này.

## Phạm vi local đã xác nhận · 04/12/2026

Chủ dự án xác nhận đồ án chỉ chạy local. Nghiệm thu phần Backend M19-01 dùng cấu hình repo và hai fixture PostgreSQL local như phương án của checkpoint trước. Không có yêu cầu đối soát một deployment riêng. NV58 dùng bằng chứng catalog init/Goose và test ghi/đọc ở trên; NV59 giới hạn vào role fixture và các kiểm tra membership đã chạy; NV62 giữ cả sáu bảng. Quyết định này không cho phép xóa dữ liệu hay thay DDL. NV34 tiếp tục kiểm khả năng đọc attachment cũ tại M12.

Đã truy vấn lại cả hai DB: current_user=fixture, search_path="$user", public. Sau rollback của ca hai attachment, mỗi DB có 0 hàng attachments, 0 tin có nhiều attachment, 0 tin có attachment nhưng URL inline trống, 0 attachment mồ côi. PostgreSQL fixture đã dừng. Lệnh kiểm tra Compose/volume chỉ đọc không kết nối được Docker Desktop Linux engine. Vì vậy dữ liệu trên volume local từng dùng (nếu có) và lịch sử trước migration vẫn chưa được kiểm kê. Nếu cần chuyển volume đó sau này, đối soát trực tiếp trước chuyển. Đây là giới hạn của bằng chứng, không chặn phần Backend M19-01 trên fixture.

## M19-02 · Kiểm thử Backend · 04/12/2026

Cả hai DB PostgreSQL 16.6 cho cùng kết quả. NV58 tái sử dụng bằng chứng catalog và trigger ở M19-01. NV59 chạy router Chat với JWT và DB thật. GET lịch sử và PUT chỉnh sửa tin nhắn lần lượt cho các kết quả dưới đây. Test kiểm nội dung trả về khi được đọc và đọc lại hàng messages sau mỗi lần thử sửa.

| Tác nhân | GET | PUT | Nội dung lưu sau PUT |
|---|---:|---:|---|
| Khách | 401 | 401 | fixture |
| Thành viên khác tác giả | 200 | 403 | fixture |
| Người ngoài | 403 | 403 | fixture |
| Admin ngoài hội thoại | 403 | 403 | fixture |
| Tác giả là thành viên | 200 | 200 | changed |

Phạm vi là quyền trên tin nhắn của Chat; API quản trị riêng thuộc module tương ứng. Test chạy bằng go test -count=1 ./... trong backend/services/chat với CHAT_TEST_POSTGRES_DSN trỏ lần lượt tới mỗi fixture. Cả hai lượt đạt, bao gồm TestMessageRoutesPostgres/M19_local_message_permissions. Go vet và go build trong module Chat đều đạt.

NV62 dùng [fixture SQL](../backend/tests/m19_schema_test.sql) trong transaction: ghi hợp lệ cả sáu bảng, từ chối attachment mồ côi (23503), poll trùng (23505) và loại media sai (23514); kiểm lại dữ liệu rồi xóa các bản ghi cha của fixture và xác nhận cascade không để sót bản ghi con. SQL chạy thành công và rollback trên cả hai DB. Có thể chạy lại bằng psql trên DB thử đã init, với -v ON_ERROR_STOP=1 -f backend/tests/m19_schema_test.sql. Integration test Go dùng fixture UUID riêng và dọn khi kết thúc. Không kiểm kê volume Docker cũ hoặc chạy lại Flutter ở bước Backend này.

## M19-04 · Xác minh caller Flutter hiện hữu · 05/12/2026

Mobile bootstrap khởi tạo GoApiClient; main_development, main_staging và main_production truyền GoDatabaseClient vào ChatsRepository. Web main dùng cùng hai thành phần. ChatBloc chuyển yêu cầu sửa tin tới repository; GoDatabaseClient lấy conversation_id từ cache khi có rồi ánh xạ response bằng mapper hiện tại. Đã đối chiếu wiring từ source và kiểm tra luồng qua các class production trong Flutter test VM, với Gateway/Identity/Chat và PostgreSQL thật.

Trên từng schema init và Goose, test nhận trang rỗng với HTTP 200, tạo tin rồi đối chiếu ID, tác giả và nội dung. Khi bỏ access/refresh token của tác giả, thao tác sửa trả ApiException 30003 và dữ liệu cache vẫn là bản cũ. Sau khi trả token cho client, thử lại thành công trên route có ID hội thoại; cache cập nhật. Thành viên khác thử sửa bị từ chối với code 30006. Repository mới của thành viên tải lại từ Backend và xác nhận ID, tác giả, thời điểm tạo giữ nguyên, nội dung đúng bản tác giả đã lưu. Hai schema đều đạt 2/2 ca (contract M19-03 và repository M19-04). Không cần thay đổi wiring, DTO, API hay schema.

Phạm vi kiểm tra là kết nối và mapping của caller. Việc bỏ token trong test mô phỏng phiên không còn thông tin xác thực; chưa thử refresh token hết hạn theo thời gian. Lượt này không chạy màn hình trên thiết bị, không đo loading/timeout UI. M19-05 kiểm tiếp state sau mở lại qua entry thực của module.

## M19-05 · E2E và đối soát sau khi mở lại · 05/12/2026

Hai lượt dùng cùng test/integration/m1_gateway_contract_test.dart và test/integration/m19_contract_test.dart. Mỗi schema có tài khoản nhận và bài viết fixture mới. Chạy Flutter test VM với widget ChatPage/SharePost, Gateway, Identity, Post, Chat và PostgreSQL 16.6 thật. Các dependency phụ của widget (storage, recorder, stream người dùng và stories) dùng test double. Không chạy trên điện thoại vật lý.

| Kiểm tra | Init SQL | Goose version 4 |
|---|---|---|
| Bộ Flutter: hai màn hình, menu hẹp, API contract và repository/retry | 6/6, 0 skip | 6/6, 0 skip |
| SharePost từ chối bài không hợp lệ rồi gửi thành công; đếm messages nối participants theo đúng bài, người nhận và người gửi từ UI | 1 bản ghi | 1 bản ghi |
| Mở ChatPage, đọc tin mới: truy vấn riêng nối message/conversation/participant của lượt chạy | last_read_message_id khớp ID tin | khớp |
| Thêm reaction, mở lại thấy biểu tượng; xóa, mở lại không còn biểu tượng; đếm trực tiếp reaction của tin sau cùng | 0 hàng | 0 hàng |
| NV62: chạy lại backend/tests/m19_schema_test.sql qua kết nối DB, kiểm sáu bảng, ràng buộc và cascade | Đạt, rollback | Đạt, rollback |

Đường UI kiểm tra cả trạng thái trung gian qua API và màn hình; truy vấn SQL độc lập kiểm trạng thái cuối. Ca lỗi quyền sửa và reload nội dung được kiểm ở tầng repository. NV62 dùng SQL vì sáu bảng chưa có CRUD riêng được phê duyệt. Fixture chỉ chứa dữ liệu thử và đã dừng các service sau hai lượt. Chênh lệch đọc attachment cũ tiếp tục thuộc M12/NV34.

## M19-07 · Regression sau khởi động lại · 05/12/2026

Test mới trong frontend/mobile_app/test/integration/m19_contract_test.dart dùng tài khoản, ID hội thoại và ID tin có sẵn từ fixture ChatPage M19-05. Trước khi chạy Flutter, truy vấn riêng chọn tin theo actor đã đọc, kiểm last_read_message_id và không có reaction; chọn lại bài cũ có tin chia sẻ. Sau khi khởi động lại PostgreSQL và các service, GoApiClient đăng nhập lại và ChatsRepository đọc đúng ID, nội dung và danh sách reaction rỗng. Sau suite, truy vấn PostgreSQL trả lại đúng bộ ID, tài khoản, mốc đọc và trạng thái đã kiểm trước suite. Có thể phát lại khi truyền M19_SAVED_CHAT, M19_SAVED_MESSAGE, M19_SAVED_READER cùng biến gateway và fixture bài/người nhận của M1.

| Bằng chứng | Init SQL | Goose version 4 |
|---|---|---|
| Hai suite Flutter, gồm bật lại client với fixture có sẵn, ChatPage, SharePost, quyền và retry | 7/7, 0 skip | 7/7, 0 skip |
| go test -count=1 ./... của Chat với DSN fixture | Đạt | Đạt |
| Trigger/membership/quyền role mới, attachment một–nhiều, FK/UNIQUE/CHECK và cascade (SQL rollback) | Đạt | Đạt |
| Kiểm tra lại bộ ID fixture cũ và trạng thái tin sau suite | Khớp | Khớp |

Baseline PowerSync: trích nguyên SELECT của messagesOf trong bản sao client (database_client.dart:1201), chạy trên SQLite với hai tin và hai attachment thuộc tin thứ hai. Kết quả theo thứ tự: m1/text không attachment, m2/media với /a, m2/media với /b. Đây là kết quả hàng SQL trước bước map sang model. Khác biệt với URL inline đã ghi M12/NV34. Chưa chạy APK PowerSync hoặc có bộ ảnh ChatPage gốc gắn với cùng fixture để so giao diện. Dữ liệu tồn tại qua hai lượt chạy là fixture local M19-05; chưa có snapshot dữ liệu trước migration. Kết quả kỹ thuật local đạt, chưa xác nhận tương đương UI của bản cũ theo tiêu chí M19-07.

### 05/12/2026 · Kết luận nghiệm thu local

M19-07 đạt theo tiêu chí fixture và SQL PowerSync đã thống nhất. M19-08 đạt PASS_WITH_NOTES sau khi reviewer độc lập kiểm lại cả hai schema. Giới hạn về ảnh giao diện cũ, dữ liệu lịch sử và restore backup được ghi trong [báo cáo review](reviews/M19_REVIEW.md).
