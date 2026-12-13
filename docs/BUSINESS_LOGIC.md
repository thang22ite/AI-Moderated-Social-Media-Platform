# Nghiệp vụ và mức chuyển sang Go

[Ma trận 70 nghiệp vụ và phát hiện](#doi-chieu-migration) · [Kế hoạch kiểm chứng theo module](MODULE_INVENTORY.md#ke-hoach-kiem-chung)

Mỗi kết luận áp dụng cho luật cụ thể. **Đã chuyển** nghĩa là tìm được bằng chứng cũ và đường từ route đến nơi thực thi luật tương ứng. **Chuyển một phần** dùng khi còn nhánh thiếu, sai khác hoặc mất tác động phụ. **Chưa tìm thấy trong phạm vi đã kiểm tra** dùng khi có bằng chứng về hành vi cũ nhưng không nối được tới triển khai hiện tại. **Chưa đủ bằng chứng đối chiếu** dùng khi thấy tính năng hiện tại hoặc mô tả thiết kế nhưng thiếu baseline thích hợp. Toàn bộ đánh giá dựa trên mã, SQL và cấu hình. Rủi ro khởi động router, hợp đồng API và giới hạn runtime được ghi trong [kiến trúc](ARCHITECTURE.md).

## Nền tảng cũ và công việc chạy ngoài request

| Nghiệp vụ cũ | Đường thực hiện và xử lý lỗi | Đối chiếu hiện tại | Trạng thái |
|---|---|---|---|
| Đồng bộ offline | `legacy_docs/legacy_packages/powersync_repository/lib/src/powersync_repository.dart:41` lấy access token và làm mới credential. :144 lấy transaction CRUD, PUT→upsert, PATCH→update theo id, DELETE→delete. Chỉ complete sau khi gửi hoặc khi lỗi PostgREST thuộc nhóm fatal. Lỗi còn lại được ném lại. :283 nối khi đăng nhập và ngắt khi đăng xuất. | `frontend/mobile_app/lib/bootstrap.dart:41` lưu state HydratedBloc, `frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart:129` cache profile 5 giây. Adapter HTTP không có hàng đợi ghi offline, replay hoặc sync rule tương đương. | Chưa tìm thấy trong phạm vi đã kiểm tra |
| Remote Config | `legacy_docs/legacy_packages/firebase_remote_config_repository/lib/src/firebase_remote_config_repository.dart:82` khởi tạo, áp đặt cấu hình fetch, fetchAndActivate. :108 và :120 đọc bool/string, :138 phát config update, lỗi có kiểu riêng. | Các entry Flutter dựng repository cục bộ. Không thấy dịch vụ flag, SDK hay listener tương ứng trong frontend hiện tại. | Chưa tìm thấy trong phạm vi đã kiểm tra |
| Lưu bí mật trên thiết bị | `legacy_docs/legacy_packages/secure_storage/lib/src/secure_storage.dart:27` bọc read/write/delete/deleteAll của FlutterSecureStorage, chuyển lỗi storage. Chưa xác định entry cũ đã chọn implementation này. | Hai entry Flutter chọn SharedPreferencesTokenStorage để giữ phiên. Kiểu lưu và dữ liệu phiên đã thay đổi. | Chuyển một phần |
| Tải cấu hình theo môi trường | Gói env cũ có flavor dev/stg/prod. Connector cũ gọi env(Env.powerSyncUrl) và env(Env.supabaseUrl). Enum lưu lại ở `legacy_docs/legacy_packages/env/lib/src/env.dart:3` chỉ định nghĩa apiBaseUrl. | `frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart:53` dùng API_BASE_URL lúc biên dịch và fallback nền tảng. Chưa có tập khóa/phân phối cấu hình cũ đầy đủ để so tương đương. | Chưa đủ bằng chứng đối chiếu |


## Tài khoản, hồ sơ và quan hệ xã hội

Các tham chiếu ngắn trong phần còn lại dùng **tên tệp và số dòng**. Đường dẫn tương đối đầy đủ của từng tệp Go và adapter nằm trong bảng tra cuối tài liệu. Tiền tố `M/` = `frontend/mobile_app/lib/`, `W/` = `frontend/web_app/lib/src/`, `A/` = `frontend/admin_dashboard/src/`. “Master” là `legacy_docs/database_schema_master.sql`, “snapshot” là `legacy_docs/database.spl`. Danh mục API trong ARCHITECTURE nối từng handler với dòng đăng ký.

| Luật đối chiếu | Trước migration | Luồng hiện tại, khác biệt và nơi gọi | Trạng thái |
|---|---|---|---|
| Đăng ký và đăng nhập bằng email/mật khẩu | SupabaseAuthenticationClient.logInWithPassword :42 và signUpWithPassword :121 gửi email/phone, mật khẩu, metadata username/full_name/avatar/push_token. | Mobile `M/auth/sign_up/cubit/sign_up_cubit.dart:174`, Web `W/auth/view/signup_page.dart:42` → GoAuthenticationClient → AuthHandler.Register → auth_service.go:57. Kiểm email, độ dài, chuẩn hóa email, tra trùng username không phân biệt hoa thường, bcrypt, transaction users+profiles; lưu refresh ở thao tác kế tiếp. Login :103 từ chối user bị khóa và sai mật khẩu, trả profile và cặp token. Admin Login.tsx:38 cũng dùng login. | Đã chuyển (nhánh email/mật khẩu) |
| Điện thoại, Google và GitHub | Adapter cũ :42 nhận phone, :70 xử lý người dùng hủy Google hoặc thiếu token, :105 OAuth GitHub có redirect riêng cho mobile. | Identity chỉ đăng ký email/password. `go_authentication_client.dart:81` lấy email hoặc chuỗi rỗng, phone còn trên object Dart nhưng không tạo thông tin đăng nhập điện thoại tại Go. Không có callback/provider ở route hiện tại. | Chưa tìm thấy trong phạm vi đã kiểm tra |
| Khôi phục mật khẩu | Adapter Supabase :152 gửi reset email, :170 kiểm OTP recovery rồi update password. | Identity main.go:54–59 chỉ register/login/refresh/logout. Formz Otp còn trong `frontend/mobile_app/packages/form_fields/lib/src/otp.dart:16`; chưa có luồng gửi mã, xác nhận mã hay đổi mật khẩu. | Chưa tìm thấy trong phạm vi đã kiểm tra |
| Duy trì và kết thúc phiên | Auth stream Supabase + PowerSync refreshSession, logout ngắt và xóa DB offline, signOut cả Supabase và Google (:191). | Go phát JWT và xoay token có khóa hàng. Client lưu cặp token, đọc định dạng chuỗi cũ, gọi /users/me, thử refresh khi HTTP 401, xóa phiên local cả khi logout qua mạng lỗi. Admin dùng localStorage, refreshPromise. Go logout bỏ qua lỗi SQL và lỗi ghi Redis trước khi trả logged_out. Không có cache PowerSync hoặc phiên OAuth để kết thúc. | Chuyển một phần |
| Sửa hồ sơ của chính mình | profiles.id → auth.users và policy chủ sở hữu, snapshot:270–273. Username schema cũ 3–16 ở `legacy_docs/schema_extracted.txt:6`. | PUT /users/me lấy ID từ claims, update COALESCE theo tham số, kiểm username trùng ngoài chính mình và chuẩn hóa avatar (auth_service.go:224, identity_repo.go:158). Mobile `M/user_profile/bloc/user_profile_bloc.dart:119`, Web `W/profile/view/edit_profile_page.dart:92` upload avatar rồi cập nhật. Tách hai request, upload có thể xong trước lỗi cập nhật. | Đã chuyển (sửa hồ sơ chủ sở hữu) |
| Đọc hồ sơ, xóa tài khoản | Snapshot:270 cho đọc profile, :273 cho owner xóa. | GetProfile xử lý UUID hoặc me, chủ xem email/push_token, người khác nhận hai trường rỗng; profile khóa bị ẩn với người khác. Count followers/following/posts được tính từ DB (auth_service.go:181, identity_repo.go:311). Không tìm thấy DELETE profile/account cho chủ tài khoản. Admin block là đổi trạng thái. | Chuyển một phần |
| Theo dõi, hủy theo dõi và gỡ follower | Snapshot:336–342, một trong hai đầu quan hệ được xóa subscription. | auth_service.go:245 không cho tự follow và từ chối target khóa/không tồn tại. Toggle theo trạng thái đã lưu. Khi follow, INSERT ON CONFLICT rồi cố ghi notification riêng. Unfollow xóa cạnh của caller; RemoveFollower xóa cạnh có caller là đích (identity_repo.go:272, :292, :458). Flutter follow và unfollow dùng cùng toggle (go_database_client.dart:233, :240), retry có thể đảo kết quả. Mobile UserProfileBloc:172, Web profile_page.dart:175. | Đã chuyển (quyền hai đầu quan hệ) |
| Tìm người, đề xuất, xem danh sách | Snapshot có profiles và subscriptions, thiếu mã xếp hạng/tìm kiếm cũ. | SearchUsers đọc q, hai tên tham số exclude, bỏ UUID lỗi, SQL ILIKE username/full_name, lọc khóa. Suggested loại caller và người đã theo dõi khi biết viewer. Followers/following loại profile khóa, xếp ngày theo dõi. Mobile `M/search/view/search_page.dart:223`, Web `W/search/view/search_page.dart:68`, :82 và `W/feed/view/feed_page.dart:31`. Admin dùng API tìm kiếm quản trị riêng. | Chưa đủ bằng chứng đối chiếu |

## Tệp, bài viết, feed, bình luận và stories

| Luật đối chiếu | Bằng chứng cũ | Quyết định ở Go và luồng client | Trạng thái |
|---|---|---|---|
| Tải và lưu media | Snapshot:284–300 mô tả người xác thực ghi ảnh/video và owner sửa/xóa từng bản ghi; thiếu code Storage/bucket cũ. | GoApiClient.uploadMediaBytes :196 → gateway main.go:69 kiểm JWT, trường file/media, extension, 50 MiB, nhận diện nhóm MIME từ 512 byte nếu đọc được. Lưu file tên mới ở UPLOAD_DIR, trả URL/filename/size. Ảnh, video, âm thanh và PDF dùng cùng đường. /media phục vụ file tĩnh. Không thấy API chỉnh sửa/xóa bản ghi images/videos độc lập theo owner. | Chuyển một phần |
| Đăng bài có nhiều media | Snapshot:14 lưu posts.media; master:126 thêm điểm/trạng thái. | Mobile FeedBloc.createPost (`M/feed/bloc/feed_bloc.dart:201`), Web chọn ảnh → upload → create (`W/feed/view/create_post_page.dart:33`, :65, :72). Handler yêu cầu media là chuỗi. PostService.CreatePost :35 chuẩn hóa URL/JSON, chấm caption và từng media, ghi posts trước khi trả lỗi 50003 nếu chặn. Post đọc trả media_urls và media_type. Python không ghi trực tiếp DB hiện tại. Thiếu luồng UI đa ảnh nguyên bản để so số lượng/định dạng. | Chuyển một phần |
| Sửa/xóa bài thuộc sở hữu | Snapshot:281–282 có policy chủ bài. | Web feed_page.dart:435, :537 hoặc post_detail_page.dart:362, :467; Mobile post_bloc.dart:141, :188 → JWT. UpdatePost (post_service.go:242) kiểm owner, kiểm duyệt lại caption và media hiện có, giữ chặn cũ; ghi rồi có thể trả lỗi AI. DeletePost (post_repo.go:596) DELETE WHERE user_id, trả lại media để dọn tệp, FK cascade xóa con. | Đã chuyển (quyền của chủ bài) |
| Đọc bài, feed và reels | Bản liệt kê cho đọc bài (snapshot:279), thiếu mã lọc feed gốc. | GetPost ẩn cả bài/tác giả bị khóa (post_service.go:58). Feed lọc chính mình và người đã theo dõi, khi chưa theo dõi ai cho xem rộng hơn. Mới trước, lấy dư một dòng để tính has_more. Reels lọc chuỗi media có mp4/mov/webm. Posts người dùng lọc tác giả, saved/liked theo viewer. Mobile TimelineBloc:36, Web feed_page.dart:77, reels_page.dart:30 → post_repo.go:146, :553. | Chưa đủ bằng chứng đối chiếu (thuật toán) |
| Khám phá và tìm bài | Thiếu thuật toán cũ. | post_repo.go:495 chọn ngoài danh sách theo dõi, xếp likes_count rồi mới nhất; :725 tìm caption ILIKE, bỏ bài/tác giả bị khóa. Mobile FeedBloc:169, SearchPage:224; Web explore_page.dart:28, search_page.dart:82. Admin tra cứu nội dung theo bộ lọc riêng, có cả nội dung bị khóa. | Chưa đủ bằng chứng đối chiếu |
| Thích bài, người đã thích | Snapshot:327–334 có likes và quyền owner. | ToggleLike trong post_repo.go:198 dùng transaction, kiểm post chưa khóa, thử xóa/tạo một lượt theo user_id, đếm lại và ghi notification khi thích bài người khác. Danh sách :662, :693 trả profile, có giao với subscriptions; khách chưa xác thực ở endpoint giao nhận danh sách rỗng. Flutter cập nhật trước, sửa theo server hoặc phục hồi khi lỗi (go_database_client.dart:427); Mobile PostBloc:124, :161, Web reels_page.dart:314. | Đã chuyển (lượt thích bài theo người dùng) |
| Thích bình luận | Snapshot:75 và :84 có comment_id; thiếu màn hình cũ nhưng có đích thích riêng trong schema. | `M/comments/comment/bloc/comment_bloc.dart:49` truyền post=false. GoDatabaseClient.like/likesOf/isLiked :427, :459, :475 vẫn gọi toggleLike/getPost theo ID. Post handler chỉ đăng ký /posts/:id/like. Không thấy route hay SQL INSERT likes.comment_id. | Chưa tìm thấy trong phạm vi đã kiểm tra |
| Lưu bài cá nhân | Chưa thấy saved_posts trong snapshot cũ. | post_repo.go:769 kiểm bài tồn tại/chưa khóa, transaction toggle cặp unique. :821 chỉ đọc của caller và ẩn bài/tác giả bị chặn. PostsRepository.toggleSavePost/getSavedPosts (:65/:69) bọc đủ hai API, có test_e2e.py:142; tìm trong lib của hai ứng dụng chưa thấy màn hình gọi các method ấy. | Chưa đủ bằng chứng đối chiếu |
| Bình luận và trả lời cùng bài | Snapshot:56–67, master:251–269 có policy ghi theo user. Worker cũ chấm sau khi ghi. | `M/comments/bloc/comments_bloc.dart:45`, `W/feed/view/post_detail_page.dart:63` → post_service.go:88 chấm văn bản → post_repo.go:262 kiểm post chưa khóa, parent thuộc cùng post, lưu nội dung/nhãn/điểm trong transaction. Nếu an toàn và khác tác giả thì ghi notification. Nếu bị chặn vẫn lưu rồi trả HTTP 400/50002. List :330 lấy cả reply, :361 lọc parent riêng. Adapter :635, :660 tạo Comment nhưng không truyền replied_to_comment_id vào các model này. | Chuyển một phần |
| Xóa/sửa bình luận | Master:262 chủ được update, :269 chủ được delete. | Mobile CommentBloc:60 → post_repo.go:632 cho cả tác giả bình luận hoặc chủ bài xóa; cascade xóa reply. Admin có đường riêng. Không thấy PUT nội dung bình luận của chủ. Các PUT action chỉ thay đổi trạng thái kiểm duyệt. | Chuyển một phần |
| Tạo/xóa story của mình, hạn xem | Master:275–295 và snapshot:164–182. | Mobile create_stories_bloc.dart:50 upload rồi :56 tạo, Web create_story_dialog.dart:64, :70. Chấm URL, insert rồi trả 50003 nếu chặn. Go ghi expires_at = now + 24h (post_repo.go:395), DeleteStory :647 chỉ xóa của caller rồi dọn file. Mã cũ có policy sửa thuộc chủ, không có route user sửa story hiện tại. | Chuyển một phần |
| Danh sách story và kho lưu trữ | SQL cũ cho cả anon đọc; master:277. Thiếu thuật toán nhóm và archive cũ. | Hiện route stories bắt buộc JWT. :422 lọc hạn, tác giả, khóa; chọn user_id cụ thể hoặc feed theo quan hệ. post_service.go:160 xếp nhóm của mình, nhóm chưa xem rồi nhóm đã xem. :213 lấy archive, SQL :461 chỉ lấy bài hết hạn của chính mình. `W/profile/view/profile_page.dart:273` có thể dựng tab theo profile đang xem nhưng go_database_client.dart:815 không gửi userId lên API. | Chuyển một phần |
| Ghi lượt xem, xem danh sách người đã xem | Master:301, :306, :312, :317 ghi/update của chính viewer, owner story được xem các lượt. | post_repo.go:542 INSERT SELECT story còn hạn/chưa khóa, ON CONFLICT DO NOTHING. Không đổi viewed_at khi xem lại, không kiểm RowsAffected nên handler có thể trả viewed=true dù không ghi. Feed trả is_seen/views_count; không có endpoint danh sách viewer cho tác giả. Mobile user_stories_bloc.dart:53, Web stories_viewer_dialog.dart:76. | Chuyển một phần |
| Widget poll, Q&A, countdown | Master:436–467 định nghĩa JSONB, unique (story,user,widget_type), quyền đọc và ghi/sửa của mình. Đây là mục proposal có DDL, chưa có bằng chứng UI cũ vận hành. | Có cùng bảng trong 00002_post_schema.sql:114. Routes stories ở post main.go:84–88 chỉ feed/archive/create/view/delete. Không thấy repo đọc hoặc ghi câu trả lời widget. | Chưa tìm thấy trong phạm vi đã kiểm tra (ngoài DDL) |


## Hội thoại, tin nhắn và realtime

Dashboard chưa có trang chat. Mobile đi qua ChatsBloc/ChatBloc và ChatsRepository → GoDatabaseClient. Web gọi cùng repository từ `W/chats/view/chats_page.dart`. Các route HTTP yêu cầu JWT. Xem riêng điều kiện khởi động Chat, Gateway và điều kiện client mở socket trong ARCHITECTURE.md.

| Nghiệp vụ | Luật cũ có căn cứ | Go, Flutter và phần chênh lệch | Trạng thái |
|---|---|---|---|
| Tạo cuộc trò chuyện riêng | Snapshot:96, :110 và master:193–218 có conversation/participant cùng quyền insert. Chưa có bằng chứng cũ về chống tạo trùng. | Mobile chats_page.dart:341 và Web chats_page.dart:206 → go_database_client.dart:1075 gửi direct. chat_handler.go:153 truyền nguyên type. chat_service.go:38 chỉ cho one-on-one/group; nhánh đổi direct ở chat_repo.go:97 không được gọi từ request này. Với one-on-one hợp lệ, server thêm caller, khử trùng, bắt buộc đủ 2 người, kiểm mỗi profile hoạt động và tra cặp trước khi tạo trong transaction. Không thấy unique cho cặp trên hai hàng participants khác hội thoại. | Chuyển một phần |
| Tạo nhóm, xem danh sách hội thoại và lịch sử | Master:193 và :237 ràng buộc participant; snapshot còn ghi policy SELECT rộng hơn. | Nhóm dùng type=group, người tạo là leader, insert conversation + participants cùng transaction. ListConversations :159 chỉ lấy nơi caller tham gia, bỏ đối phương bị khóa trong 1–1, gắn tin cuối chưa xóa, đếm tin mới của người khác sau mốc last_read. ListMessages :363 trả theo thời gian tăng dần; GetConversationByID/GetMessageByID kiểm membership (chat_service.go:359, :443). Mobile chats_bloc.dart:24, chat_bloc.dart:140; Web chats_page.dart:84, :806. | Đã chuyển (đọc trong phạm vi thành viên và tạo nhóm) |
| Thành viên, trưởng nhóm, biệt danh | Master:202 thành viên có thể update conversation, :221 chủ hàng/leader được xóa membership, :37–52 thêm avatar, nickname, mốc đọc và reply. | chat_service.go:196 dành đổi tên/avatar nhóm cho leader. :231 thêm thành viên chỉ trong group bởi leader, tx bỏ trùng và từ chối profile khóa. :255 tự rời hoặc leader mời ra. RemoveParticipant trong chat_repo.go:519 bầu người vào sớm nhất nếu leader rời, trống thì NULL. Riêng DeleteConversation :427 chỉ xóa cạnh của caller, không bầu lại. :278 chuyển sang thành viên hợp lệ, cho phép khi chưa có leader. :432 cho thành viên đổi nickname của một thành viên trong cùng hội thoại. Mobile group_details_page.dart:111, :161, :279; Web chats_page.dart:2272, :2320, :2364, :2479. | Chuyển một phần (quyền hiện tại khác DDL cũ và hai đường rời nhóm khác nhau) |
| Gửi tin, reply, sửa và xóa của mình | Master:241 giới hạn sender là auth.uid và thành viên; snapshot:349–353 ghi sửa/xóa của chính sender. | SendMessage kiểm participant, chuẩn hóa text/image/video/voice/audio/post_share, yêu cầu content; parent phải cùng hội thoại và chưa xóa. Tx insert messages và cập nhật conversations.updated_at rồi phát new_message. Sửa/xóa mềm dựa trên from_id và is_deleted=0, phát message_updated/deleted. Đường có :conversation_id dùng message_id làm khóa khi sửa/xóa. Mobile ChatBloc:165, :183, :209; Web chats_page.dart:1075, :1091. chat_handler.go:76, chat_service.go:64, chat_repo.go:273, :411, :574. | Đã chuyển (sender, participant và quyền sở hữu tin) |
| Tệp/ảnh/voice và tìm kiếm lịch sử | Snapshot:115 trong schema_extracted.txt và database.spl:145, :355 mô tả attachments, nhiều loại metadata và quyền CRUD. | Media hiện qua upload rồi lưu URL trong messages.reply_message_attachment_url; voice/image/video có loại tin. Web chats_page.dart:520 ghi âm, :574 upload, :1018 gửi file bằng MessageType.text kèm URL. ChatHandler.normalizeMessageType không chấp nhận file. GetChatMedia lọc type/message_type=file; cách gửi text của Web không đặt giá trị này. SearchMessages dùng ILIKE, GetChatMedia dùng bộ lọc cố định và kiểm membership. Mobile chat_search_messages_view.dart:36 và group details; Web chats_page.dart:2196, :2224. Không thấy Go CRUD bảng attachments hoặc ghi metadata link preview/giphy theo mô hình cũ. | Chuyển một phần |
| Reaction | Master:68 UNIQUE(message,user), :339–375 kiểm người tham gia khi đọc/ghi và chủ khi sửa/xóa. | chat_service.go:112, :383 tra conversation qua message ID, kiểm thành viên, chat_repo.go:393 upsert một emoji, :593 delete của caller, :325 tải gộp khi đọc lịch sử. Mobile ChatBloc tiếp nhận thao tác, Web chats_page.dart:1826–1831. Có phát event thêm/bỏ, listener Flutter ở go_database_client.dart:24 chưa cập nhật cache từ hai event này. | Đã chuyển (luật lưu và quyền); đồng bộ trực tiếp ở client chuyển một phần |
| Mốc đã đọc và typing | Master:45 có last_read_message_id; thiếu giao thức typing cũ. | UpdateLastRead :141 suy ra conversation khi chỉ đưa message, kiểm participant, update mốc theo conversation/user rồi phát read_receipt. Với route có cả convo và message, câu UPDATE :403 không đối chiếu message thuộc chính convo hoặc mới hơn mốc cũ. Màn hình suy ra ai đã xem từ mốc và ngày, nhưng GetParticipants :462 và go_database_client.dart:1266 không trả/ánh xạ last_read_message_id. Typing đi qua WS hoặc REST, server kiểm member, Flutter chuyển user_typing thành callback typing. | Chuyển một phần (đã đọc); Chưa đủ bằng chứng đối chiếu (typing cũ) |
| Chia sẻ bài | Có messages.shared_post_id trong mô tả schema; thiếu mã cũ về nhiều người nhận và lời nhắn. | Mobile post_bloc.dart:201 → go_database_client.dart:723 → gateway viết lại route → chat_handler.go:587 khử UUID trùng/thiếu. chat_service.go:325 kiểm post/tác giả/recipient hoạt động, lấy/tạo 1–1, gửi post_share và tùy chọn gửi thêm text. Lỗi tin text phụ bị bỏ qua. Nếu có nhiều người, lỗi trước thành công đầu trả lỗi, các lỗi sau bị bỏ qua và trả danh sách thành công; không phải một transaction cho toàn bộ người nhận. Adapter thêm bản sao local thay vì gắn ID trong response (:737). Chưa tìm thấy thao tác share tương ứng trên Web. | Chưa đủ bằng chứng đối chiếu |
| Báo hiệu cuộc gọi và vòng đời cuộc gọi | Master:393–433 đề xuất calls, trạng thái ringing/accepted/rejected/ended/missed và quyền caller/receiver/participant. | Mobile chat_page.dart:105, :146, :170, :191 và Web chats_page.dart:244, :332, :389 tự quản invite/accept/hangup, timer và hiển thị. GoDatabaseClient.callingChannel :161 → GoApiClient.sendCallSignal :704 → ChatService.BroadcastCallSignal :458 kiểm membership rồi chuyển payload. Chưa thấy máy chủ ghi calls, chuyển trạng thái bền vững, xử lý missed hoặc kênh media/WebRTC vận chuyển âm thanh và video trực tiếp. Voice message là luồng upload riêng. | Chuyển một phần |
| Vanish và tự hủy | Master:383–390 có cờ hội thoại, cờ tin và expires_at dưới mục proposal. | Mobile chat_page.dart:378, :399 chỉ đổi state và nền màn hình. Migration 00003 giữ cột, CreateMessage :308 không truyền cờ/TTL, ListMessages :363 chỉ lọc is_deleted. Không thấy API bật chế độ, job xóa tin đến hạn hay UI Web tương đương. | Chưa tìm thấy trong phạm vi đã kiểm tra (thi hành vòng đời tin) |

## Thông báo, reports và quản trị

| Nghiệp vụ | Căn cứ cũ | Hiện tại, điều kiện và tác động | Trạng thái |
|---|---|---|---|
| Cấp quyền và nhận token push | FirebaseNotificationsClient.requestPermission/fetchToken/onTokenRefresh bọc FirebaseMessaging. NotificationsRepository chuyển lỗi; LocalNotificationsClient trả null hoặc stream rỗng (`legacy_docs/legacy_packages/notifications_client/notifications_client/lib/src/local_notifications_client.dart:13`). | Identity vẫn nhận trường push_token; chưa thấy Flutter hiện tại xin token FCM, server gửi qua FCM hay worker giao push. Đây là cơ chế khác với GET notifications. | Chưa tìm thấy trong phạm vi đã kiểm tra |
| Hộp thông báo trong ứng dụng | Thiếu bảng thông báo in-app trong các snapshot cũ được kiểm tra. | Follow → identity_repo.go:272; like và comment từ người khác → post_repo.go:198, :262. List :881 lọc recipient, ít nhất có follow/like/comment. MarkRead/:916, MarkAll/:923, count/:930 lọc theo JWT. MarkRead không kiểm số dòng cập nhật. Mobile FeedAppBar:23 → NotificationsPage → notifications_cubit.dart:17/:36/:51 đọc/đánh dấu và tính lại badge local. Không tìm thấy trang notification trên Web/Admin hay event WS báo có notification. Enum mention/message/moderation_alert chưa cho thấy producer tương ứng. | Chưa đủ bằng chứng đối chiếu |
| Tạo report của user | Master:109–123 có target post/comment/user/story, reason, trạng thái pending và resolved_at. Worker cũ còn ghi report không có reporter. | Mobile post_popup.dart:360; Web feed_page.dart:474/post_detail_page.dart:404 → POST reports. AdminHandler.CreateReport :298 bind reason, validate loại/UUID, lấy reporter từ claims rồi admin_repo.go:576 insert pending. Không tra tồn tại của target đa hình hoặc khử trùng report thủ công. | Đã chuyển (kiểu target và trạng thái khởi tạo) |
| Tạo report tự động khi AI gắn cờ | moderator.py:132 dò theo target, :208 tạo pending cho blocked/manual_review. | PostService.CreateComment ghi cờ và trả lỗi hoặc kết quả. AdminService.BatchModerateComments chỉ cập nhật moderation. Chủ thể tạo report hiện tại tìm được là POST reports; không thấy nhánh tự tạo report sau AI. | Chưa tìm thấy trong phạm vi đã kiểm tra |
| Xử lý report | Master:116 quy định pending/approved/rejected. Không có mã UI cũ xử lý tác động lên target. | Dashboard Reports.tsx → admin_handler.go:234 nhận approved/rejected và delete_target. Tx admin_repo.go:467 chỉ thực hiện tác động nếu approved và delete_target: xóa post/story/comment hoặc khóa user cùng thu hồi refresh. Không cho tự khóa/khóa admin. Ghi trạng thái + resolved_at, commit rồi xóa tệp, ghi audit và đánh blacklist user. Request xử lý lại không có WHERE status=pending. target_deleted trong response dựa trên yêu cầu/status, không xác nhận số hàng bị xóa. | Chuyển một phần (vòng đời có đối chứng, tác động cũ thiếu mã) |
| Danh sách và khóa tài khoản | Thiếu chính sách admin/moderator của ứng dụng gốc có thể chạy. | `A/pages/Users.tsx:44`, :82–91 cập nhật trước và hoàn tác khi lỗi. admin_repo.go:193 tìm trong profile; :242 chặn thao tác với chính mình hoặc target admin, đồng bộ cờ users/profiles, revoke refresh khi khóa, audit sau commit. admin_service.go:54 đặt/xóa khóa Redis trong 15 phút. Mở khóa không phục hồi refresh đã revoke. | Chưa đủ bằng chứng đối chiếu |
| Duyệt tay, xóa, truy vấn nội dung | Snapshot:310–311 liệt kê quyền dashboard trên comments; master:100, :126, :135 có cột moderation cho ba loại nội dung. | `A/pages/Comments.tsx`, `Posts.tsx`, `Stories.tsx` gửi status/search/limit/offset, gọi action hoặc delete. Handler chỉ nhận approve/block. admin_repo.go:390 ghi status/reason/is_blocked/moderated_at, giữ điểm gốc của comment. :731/:880 đổi điểm post/story thành 0/100. Thiếu target trả lỗi. Xóa post/story dọn file, cả ba loại có audit. Rào role nằm ở gateway lẫn Admin, khác quyền cũ trong snapshot. | Chuyển một phần |
| Batch và audit | Worker cũ tự poll và chấm theo record. media_moderator.py:12 ghi cả thông tin mỗi media, cố lược bớt cột khi schema không phù hợp. | Dashboard chủ động POST từng loại. admin_service.go:124, :160, :198 duyệt lô tối đa 100, bỏ qua lỗi từng dòng. admin_repo.go:567 cập nhật comment nhưng không gọi LogModeration; UpdatePostModeration :744, UpdateStoryModeration :893 có audit. Log :235 là thao tác độc lập bỏ qua lỗi. Không thấy API đọc moderation_logs trong nhóm route hiện tại. | Chuyển một phần |
| Dashboard/charts/summary và playground | Bản đề cương ở backup_docs mô tả dashboard và playground; không có source trang cũ để so phép tính. | Dashboard.tsx:57 gọi stats/users/charts. admin_repo.go:92 tính tổng và blocked (gồm stories), :141 tính 7 ngày theo múi giờ tiến trình; biểu đồ vi phạm/ngành trạng thái trong hàm này chỉ gồm post+comment. :321 summary chia theo ba loại. AIEvaluation.tsx gọi `A/services/aiModeration.ts:16` và :28 để lấy metrics/thử text. Dữ liệu nhập thử không ghi bản ghi kiểm duyệt. | Chưa đủ bằng chứng đối chiếu |

## Kiểm duyệt và huấn luyện

| Quy tắc | Đối chiếu cũ → hiện tại | Trạng thái |
|---|---|---|
| Văn bản và ngưỡng | `legacy_docs/legacy_ai/moderator.py:94` tiền xử lý, 6 nhãn, điểm cao nhất, ≥80 hoặc có nhãn → blocked, ≥45 → manual_review, còn lại approved. `ai_service/AIModel/api.py:59`, :69, :94, :101 duy trì luật nhãn/ngưỡng, hỗ trợ thêm dạng output xác suất; vì cách đọc xác suất khác nên không khẳng định từng mẫu có điểm giống hệt. Go CheckText :64 và CreateComment :88 nhận kết quả, ghi DB. | Đã chuyển (quy tắc phân loại) |
| Thời điểm chấm và khả năng thấy nội dung | Worker cũ poll pending/NULL rồi cập nhật, có đường fallback khi thiếu cột. Hiện PostService chấm ngay lúc tạo/sửa; khi AI không trả kết quả hợp lệ Go dùng manual_review/50 thay vì làm mất yêu cầu. Ở post_repo.go:161/:336/:430 danh sách công khai lọc is_blocked. Vì vậy bản ghi chờ duyệt tay có thể xuất hiện nếu đáp ứng các điều kiện còn lại. Admin batch chỉ xử lý lại theo yêu cầu. | Chuyển một phần |
| Tổng hợp nhiều media, lưu vết từng ảnh/video | media_moderator.py:44 khi không có media chặn/80; ngược lại lấy max điểm, hợp nhãn, lý do, lưu từng media rồi cập nhật đích. Hiện moderation.go:134 coi media rỗng là approved khi gọi helper, :272 tách URL từ mảng, :323 chọn kết quả nổi bật và dừng khi blocked, :187 gộp với caption. Payload tạo post bắt buộc có trường media nhưng chuỗi JSON mảng rỗng không bị loại ở bước bind. Go ghi trạng thái/điểm/lý do lên post/story. Không tìm thấy upsert raw_result hay lưu tất cả moderation_labels từng media. | Chuyển một phần |
| Xử lý ảnh/video | Worker cũ gọi moderate_media có thể gửi first_frame_url nhưng thiếu helper gốc để so thuật toán. Python hiện kiểm MIME/từ khóa, thử detector; lỗi dùng fallback vùng da hoặc đưa về duyệt tay, OpenCV lấy tối đa 8 frame, xóa tệp tạm. Go CheckMedia chỉ gửi URL/type. `ai_service/AIModel/media_moderation.py:212`, :247, :298, :334, :385. | Chưa đủ bằng chứng đối chiếu (độ tương đương mô hình ảnh/video) |
| Huấn luyện và báo cáo | Script `ai_service/AIModel/trainModel.py:46` lọc nhãn thiếu, chia bộ dữ liệu, fit pipeline, tính subset accuracy/hamming loss/Jaccard và classification report. `api.py:162` đọc metrics nếu có rồi fallback mặc định. Không thấy script huấn luyện phiên bản cũ hoặc bản kết quả đi kèm joblib hiện tại. | Chưa đủ bằng chứng đối chiếu |


## M20 · Flutter Mobile

Ba entry khởi tạo cùng chuỗi repository. App cung cấp DatabaseClient, UserRepository, PostsRepository, ChatsRepository, StoriesRepository và SearchRepository qua MultiRepositoryProvider (`M/app/view/app.dart:41`). Router mở auth nếu chưa có user, mở feed khi đã đăng nhập (`M/app/routes/app_router.dart:487`). Shell nối feed, timeline/search, reels và profile. Tab tạo media tác động vào PageView (:225 và `M/navigation/view/bottom_nav_bar.dart:55`). Notifications đi bằng Navigator.push ở FeedAppBar:23. ThemeModeBloc và LocaleBloc giữ tùy chọn cục bộ qua HydratedBloc (`M/selector/theme/bloc/theme_mode_bloc.dart:8`, `M/selector/locale/bloc/locale_bloc.dart:7`).

| Quyết định của client | Nơi đối chiếu | Ý nghĩa đối với nghiệp vụ |
|---|---|---|
| SignUpCubit dùng Formz và dừng trước khi gửi nếu form sai. Username cho chữ Latin, số, dấu chấm/gạch dưới, 3–16 ký tự; password 6–120; full name bắt buộc ở form. | `M/auth/sign_up/cubit/sign_up_cubit.dart:153`, :170 và `frontend/mobile_app/packages/form_fields/lib/src/username.dart:17`, password.dart:20, full_name.dart:20. AuthHandler.RegisterRequest ở auth_handler.go:27 chỉ bind username 3–30, mật khẩu tối thiểu 6 và full_name tùy chọn. | Trùng kiểm tra độ dài tối thiểu, khác trần và điều kiện ký tự. UI loại một số yêu cầu Go có thể nhận. Phía Go và ràng buộc unique của DB quyết định ghi. |
| Feed hết hasMore chuyển sang đề xuất, nối block và tự dự đoán còn trang đề xuất từ số phần tử. | `M/feed/bloc/feed_bloc.dart:50`, :169–184; post_service.go:69 lấy dư một record cho feed, :217 không trả has_more cho recommended; go_api_client.dart:380 dùng độ dài khi thiếu has_more. | Quy tắc chuyển sang đề xuất nằm ở Mobile. Hai cách xác định cuối trang có thể khác khi trang cuối đủ limit. |
| Local cache lượt thích đảo trạng thái và cộng/trừ trước, rồi thay bằng is_liked/likes_count từ response hoặc rollback. Số comment tăng local sau khi tạo. | go_database_client.dart:427, :685; post_repo.go:198, :253 và :119. | Cùng quyết định hiển thị có thích hay chưa và đếm. Chỉ transaction Go ghi like; thao tác trên comment chưa có đích tương ứng. |
| Menu viewer có “không hiện lại” và “chặn tác giả” với callback rỗng. | `frontend/mobile_app/packages/instagram_blocks_ui/lib/src/post_large/post_header.dart:201`, :227. AdminRepository.SetUserBlocked :242 khóa tài khoản toàn hệ thống. | Không có bằng chứng hai nút này ghi sở thích ẩn bài hoặc quan hệ chặn cá nhân. Chưa đủ bằng chứng đối chiếu UI cũ. |
| Gộp/cache số liệu và fallback khi đọc lỗi. | go_database_client.dart:129 cache profile 5 giây, :210 trả user thay thế, :327/:355 trả danh sách rỗng khi lỗi. NotificationsCubit:49 giảm unreadCount theo index sau PUT; post_repo.go:930 đếm theo recipient. | User thay thế, danh sách rỗng và số badge trên thiết bị không chứng minh DB không có dữ liệu. |

**Đối chiếu nền tảng.** Đã chuyển nhánh dùng Go của các nghiệp vụ được chỉ đích danh ở các bảng phía trên. M20 tổng hợp là **Chuyển một phần** vì đồng bộ offline, phone/OAuth và một số nhánh realtime chưa có đường tương đương.

## M21 · Flutter Web

`frontend/web_app/lib/main.dart:106` đăng ký auth/signup và các route feed, search, explore, reels, chats (kể cả deep link), create-post, edit-profile/profile và post detail. `frontend/web_app/pubspec.yaml:48` trỏ sang các gói Dart của Mobile. Trang chat dùng thêm API trình duyệt lấy bytes từ nguồn ghi âm tại `W/chats/view/chats_page.dart:567`. Đích upload vẫn là gateway. Không tìm thấy lời gọi Supabase/PowerSync trực tiếp trong mã app đang dùng.

| Luật hoặc chênh lệch | Bằng chứng ở hai đầu | Bên quyết định |
|---|---|---|
| Kiểm tra username và password lặp lại giữa hai form Flutter. | `W/auth/view/signup_page.dart:175`, :236 dùng cùng regex 3–16 và khoảng 6–120 như form_fields/username.dart:17, password.dart:23. Web kiểm tra form trước submit (:33). Go kiểm hợp lệ và trùng tại auth_handler.go:27, auth_service.go:57. | Client quyết định có gửi form; Go quyết định chấp nhận. Web thông báo đăng nhập lại (:48) trong khi GoAuthenticationClient.signUpWithPassword lưu token và phát user (:128). |
| Quyền hiện menu chủ bài và quyền trưởng nhóm được tính lại ở UI. | `W/feed/view/feed_page.dart:387` và `W/feed/view/post_detail_page.dart:314` cùng so post.author.id với currentUserId. Quyền sửa/xóa thực thi tại post_service.go:247, post_repo.go:599. Hai màn hình nhóm kiểm leader tại `W/chats/view/chats_page.dart:2820` và `M/chats/chat/view/group_details_page.dart:321`; chat_service.go:231, :255 và :278 kiểm lại quyền trước khi ghi. | Ẩn nút là phản hồi giao diện. Quyết định chấp nhận yêu cầu đến từ service/repository. |
| Hai giao diện tự xác định người đọc đến tin nào. | `W/chats/view/chats_page.dart:62` và `M/chats/chat/widgets/message_bubble.dart:44` cùng so sender, lastReadMessageId và thời gian của message trong danh sách cục bộ. chat_repo.go:184 đếm unread theo mốc DB; :462 không SELECT mốc trong danh sách participant. | Hai phép hiển thị trùng nhau ở client. Người dùng có thể thấy badge inbox và dấu đã đọc khác nhau. |
| Feed, search và stream | `W/search/view/search_page.dart:82` đợi song song user và post; `W/explore/view/explore_page.dart:28` lấy đề xuất từ Go; `W/feed/view/feed_page.dart:77` đăng ký watchFeedPosts nhưng go_database_client.dart:519 chỉ yield một lần đọc HTTP. | Lọc/xếp hạng nằm ở SQL. StreamBuilder không chứng minh feed realtime. |
| Phạm vi màn hình | Web tạo post/story ảnh tại create_post_page.dart:33 và create_story_dialog.dart:26, tải archive khi xem profile, có report user gửi cho bài và chức năng nhóm/voice. Chưa tìm thấy route Web cho hộp thông báo, bookmark hoặc quản trị. | Có wrapper dùng chung chưa đủ để kết luận Web có thao tác. Baseline UI Web chỉ có mô tả trong backup_docs, nên M21 là **Chưa đủ bằng chứng đối chiếu**. |


## M22 · Admin Dashboard

| Trang hoặc thao tác | Điểm gọi thật trong `frontend/admin_dashboard/src/` | Điều kiện và kết quả |
|---|---|---|
| Phiên và role | pages/Login.tsx:38/:43, App.tsx:26, services/apiClient.ts:138/:180, components/Layout.tsx:201 | Login gọi Identity như user thường, chỉ lưu phiên dashboard cho admin/moderator. Cùng điều kiện role ở backend/core/middleware/auth.go:79. Guard gọi stats để xác minh lại; lỗi cũng có thể đưa người dùng về login. Đây là kiểm tra lặp có hai mục đích, UI điều hướng và server cưỡng chế quyền. |
| Tổng quan và người dùng | pages/Dashboard.tsx:57, pages/Users.tsx:44/:82 | Lấy tổng, biểu đồ và người dùng mới. Trang Users tìm qua API, đổi cờ trước trong state và hoàn tác nếu Go từ chối. Go kiểm tự khóa, role của target và ghi DB. |
| Bài, story, comment | pages/Posts.tsx:92/:105/:164/:179/:197; pages/Stories.tsx:91/:104/:159/:174/:192; pages/Comments.tsx:86/:99/:167/:177/:217 | Mỗi trang gọi summary, danh sách theo bộ lọc, duyệt/chặn, batch và xóa riêng theo target. ModerationScoreChip.tsx:24 dùng status đã trả về để chọn màu; ngưỡng phân loại thực thi ở Python/Go. |
| Report | pages/Reports.tsx:73/:121/:133 | Có hai đường xử lý thật: đổi trạng thái với delete_target=false, hoặc approved + true. Backend resolve quyết định tác động theo loại target; một report target user dẫn đến khóa tài khoản. |
| Thử mô hình | pages/AIEvaluation.tsx:46/:66 → services/aiModeration.ts:16/:28 | Đọc metrics và gửi text thử qua gateway. Các route SQL admin và API đánh giá AI có middleware riêng như bảng API. Trang này không xác lập nguồn gốc số đo mô hình. |

M22 là **Chưa đủ bằng chứng đối chiếu** với ứng dụng quản trị cũ. Các quyền, phép ghi và tác động phụ có thể đối chiếu từ SQL/worker cũ đã được đánh giá riêng theo nghiệp vụ.

## M26 · Chọn và biên tập media trên thiết bị

1. GalleryMediaPickerController giới hạn số asset được chọn theo max trước khi tạo payload (`frontend/mobile_app/packages/gallery_media_picker/lib/src/presentation/pages/gallery_media_picker_controller.dart:102`, :131). ImagePickerPlus mở picker ảnh/video/cả hai (`frontend/mobile_app/packages/image_picker_plus/lib/src/image_picker_plus.dart:6`, :21, :36). Đây là giới hạn của trình chọn. Gateway xét từng tệp theo kích thước/MIME, không xác minh cùng quy tắc số mục của picker.
2. FeedPageController.processPostMedia coi đúng một video là reel để chuyển tab, tạo thumbnail/blur hash, nén video và upload riêng video/first frame. Với nhiều mục, lặp từng tệp và phát sự kiện tạo bài sau khi có danh sách URL (`M/feed/widgets/feed_page_controller.dart:56`, :104, :110, :129, :169). FeedBloc mã hóa danh sách JSON (:201). Không có transaction gộp upload đĩa với INSERT bài; một lần đăng chưa hoàn tất có thể đã để lại file đã tải.
3. StoriesEditor vẽ/chèn thành phần lên canvas và trả đường dẫn qua callback (`M/app/routes/app_router.dart:333`, `frontend/mobile_app/packages/stories_editor/lib/src/presentation/main_view/main_view.dart:180`, :365). takePicture dùng RepaintBoundary, nén và ghi file, có thể xuất vào thư viện ảnh. Modal Save Draft xử lý thành công, lỗi hoặc canvas rỗng (`frontend/mobile_app/packages/stories_editor/lib/src/domain/sevices/save_as_image.dart:65`, `frontend/mobile_app/packages/stories_editor/lib/src/presentation/utils/modal_sheets.dart:110`). CreateStoriesBloc nén, upload rồi mới tạo story (`M/stories/bloc/create_stories_bloc.dart:44`). Bản nháp này không có route đồng bộ server.
4. Quy tắc chuẩn hóa đường dẫn media có ở hai phía: go_api_client.dart:89 và moderation.go:251 đều bỏ origin gateway cục bộ để lưu /media. Các tập origin không hoàn toàn giống nhau. go_database_client.dart:1280 và moderation.go:228 cùng suy loại video từ đuôi mp4/mov/avi/webm; client ưu tiên media_type của server. post_service.go:329 trả một media_type chung cho bài có video, trong khi go_database_client.dart:1332 áp dụng loại chung lên từng URL. Với album hỗn hợp, kết quả hiển thị từng mục có thể khác loại thực tế. Việc publish và chấp nhận nội dung vẫn do Go quyết định.

M26 là **Chưa đủ bằng chứng đối chiếu**. Có thể xác định các bước xử lý trên thiết bị và dữ liệu đến backend; chưa có phiên bản editor trước migration để kết luận bước nào đã chuyển.

## Tra cứu tên tệp dùng trong các bảng

| Tên tệp ngắn | Đường dẫn tính từ workspace |
|---|---|
| moderation.go | `backend/core/moderation/moderation.go` |
| admin_handler.go | `backend/services/admin/internal/handler/admin_handler.go` |
| admin_repo.go | `backend/services/admin/internal/repository/admin_repo.go` |
| admin_service.go | `backend/services/admin/internal/service/admin_service.go` |
| chat_handler.go | `backend/services/chat/internal/handler/chat_handler.go` |
| chat_repo.go | `backend/services/chat/internal/repository/chat_repo.go` |
| chat_service.go | `backend/services/chat/internal/service/chat_service.go` |
| auth_handler.go | `backend/services/identity/internal/handler/auth_handler.go` |
| identity_repo.go | `backend/services/identity/internal/repository/identity_repo.go` |
| auth_service.go | `backend/services/identity/internal/service/auth_service.go` |
| post_handler.go | `backend/services/post/internal/handler/post_handler.go` |
| post_repo.go | `backend/services/post/internal/repository/post_repo.go` |
| post_service.go | `backend/services/post/internal/service/post_service.go` |
| go_api_client.dart | `frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart` |
| go_authentication_client.dart | `frontend/mobile_app/packages/authentication_client/go_authentication_client/lib/src/go_authentication_client.dart` |
| go_database_client.dart | `frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart` |
| supabase_authentication_client.dart | `legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart` |

Các tên màn hình Mobile/Web/Admin trong các dòng nghiệp vụ được phân giải theo thư mục ứng dụng và bản đồ màn hình ở MODULE_INVENTORY.md. Tên `main.go` kèm dịch vụ luôn chỉ `backend/services/<dịch vụ>/cmd/server/main.go`.

<a id="doi-chieu-migration"></a>

## Đối chiếu migration theo nghiệp vụ · 29/11/2026

**70 mục, phủ M1–M26.** Mỗi mã NV dưới đây là một quy tắc, nhóm thao tác dùng chung một điều kiện nghiệm thu hoặc phát hiện kiến trúc. Các bảng phía trên mô tả luồng cũ và mới theo module. Ma trận này ghi kết luận ở phạm vi hẹp hơn và là mốc dùng để lập kế hoạch. [Tiến độ và thứ tự kiểm chứng](MODULE_INVENTORY.md#ke-hoach-kiem-chung)

| Nhãn chính | Số mục | Cách đọc |
|---|---:|---|
| COMPLETE | 10 | Tìm được luật gốc và đường thực thi hiện tại tương ứng cho đúng phạm vi nêu trong mục. |
| PARTIAL | 19 | Có triển khai nhưng còn thiếu bước, tác động phụ hoặc một đầu của luồng. |
| MISSING | 10 | Tìm được khả năng trong SDK, worker hoặc quyền ở schema cũ, chưa tìm được đường thực thi tương ứng trong bản mới. |
| WRONG_LAYER | 2 | Client đang quyết định hoặc thể hiện một trạng thái bền vững mà server cần xác nhận cho mọi thiết bị. |
| DUPLICATED | 3 | Cả FE và BE cùng triển khai một quy tắc. NV11 có thêm nhãn phụ này vì giới hạn username còn khác nhau. |
| DEAD_CODE_CANDIDATE | 3 | Thiếu caller, job đăng ký hoặc reader/writer trong phạm vi đã rà. Cần kiểm consumer ngoài workspace. |
| BEHAVIOR_MISMATCH | 7 | Có khác biệt chỉ ra được giữa hai đoạn code, hai schema hoặc hai chính sách cụ thể. |
| UNKNOWN | 16 | Thiếu phiên bản gốc, cấu hình đã áp dụng hoặc kết quả chạy để kết luận tương đương. |

**Cách xác định mức độ.** Cao khi có thể chặn luồng chính, làm sai trạng thái liên thiết bị, quyền hoặc hàng đợi kiểm duyệt. Vừa khi ảnh hưởng một nhánh nghiệp vụ hoặc dữ liệu hiển thị. Thấp khi chủ yếu ảnh hưởng bảo trì hoặc là kiểm tra giao diện có chủ đích. Với COMPLETE, mức độ không áp dụng. Với UNKNOWN, chỉ định mức khi có tác động hiện tại nhận diện được. Số lượng ở bảng trên đếm nhãn chính, mỗi mã đúng một lần.

**Phạm vi bằng chứng.** SDK/worker cho biết nhánh xử lý đã được viết. DDL và policy cho biết quyền, cột hoặc ràng buộc được khai báo. Với proposal hoặc chính sách khác nhau giữa hai bản SQL, chưa thể suy ra hành vi của bản đã phát hành. Ở các mục đánh giá đứt luồng FE–BE hoặc sai tầng, tiêu chí mong muốn mô tả contract cần đáp ứng trong bản hiện tại. Các bước kiểm chứng bên dưới là ca nghiệm thu đề xuất. Chưa chạy ứng dụng hoặc ghi dữ liệu thử trong đợt này. [Schema, route và luồng phụ thuộc](ARCHITECTURE.md)

### Dữ liệu trên thiết bị và cấu hình cũ

<a id="nv01"></a>

#### NV01 · Offline và replay

**M23 · MISSING · Cao**

- **Hiện tại.** PowerSync gửi CRUD theo thứ tự và complete transaction sau xử lý. Flutter hiện có cache đọc và gọi HTTP trực tiếp.
- **Mong muốn.** Nếu giữ chế độ offline của bản gốc, thao tác đang chờ phải sống qua việc đóng app và đồng bộ lại theo thứ tự.
- **Phụ thuộc.** SQLite/PowerSync, PostgREST cũ, repository Flutter.
- **Kiểm chứng.** So một lần ghi offline, mở lại rồi online trên hai phiên bản có dữ liệu thử. Kiểm số lần ghi và xử lý lỗi fatal so với lỗi có thể retry.
- **Vị trí.** [powersync_repository.dart:144](../legacy_docs/legacy_packages/powersync_repository/lib/src/powersync_repository.dart#L144) `uploadData` · [go_database_client.dart:129](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L129) `_fetchProfileCached`

<a id="nv02"></a>

#### NV02 · Remote Config

**M23 · MISSING · Vừa**

- **Hiện tại.** Gói Firebase cũ fetch/activate, đọc bool/string và phát cập nhật. Entry hiện tại không đăng ký nguồn flag từ xa.
- **Mong muốn.** Nếu tiếp tục dùng flag, giá trị và thay đổi phải tới được consumer đang chạy.
- **Phụ thuộc.** Firebase Remote Config, cấu hình Flutter.
- **Kiểm chứng.** Truy enum/key và subscriber cũ. Đổi một flag thử, so hành vi trước/sau activate.
- **Vị trí.** [firebase_remote_config_repository.dart:82](../legacy_docs/legacy_packages/firebase_remote_config_repository/lib/src/firebase_remote_config_repository.dart#L82) `_initializeRemoteConfig` · [main_development.dart:13](../frontend/mobile_app/lib/main_development.dart#L13) `main`

<a id="nv03"></a>

#### NV03 · Kho lưu phiên trên thiết bị

**M23 · UNKNOWN · Chưa định mức**

- **Hiện tại.** Có implementation secure storage cũ. Entry mới lưu cặp token trong SharedPreferences. Thiếu entry gốc chứng minh adapter nào đã được chọn.
- **Mong muốn.** Xác định loại dữ liệu và kho lưu thực sự của bản phát hành gốc trước khi đánh giá tương đương.
- **Phụ thuộc.** Storage, token_storage, vòng đời phiên.
- **Kiểm chứng.** Lấy composition root và manifest của đúng flavor cũ, đối chiếu đường đọc/ghi khi login và logout.
- **Vị trí.** [secure_storage.dart:27](../legacy_docs/legacy_packages/secure_storage/lib/src/secure_storage.dart#L27) `read` · [main_development.dart:18](../frontend/mobile_app/lib/main_development.dart#L18) `main`

<a id="nv04"></a>

#### NV04 · Cấu hình các flavor

**M23 · UNKNOWN · Chưa định mức**

- **Hiện tại.** Connector lưu lại gọi các khóa Supabase/PowerSync. Enum env đi kèm không còn đủ các khóa này. Client hiện dùng API_BASE_URL.
- **Mong muốn.** Chốt danh mục cấu hình cần cho từng flavor từ một bản gốc nhất quán.
- **Phụ thuộc.** env, auth, DB, build Flutter.
- **Kiểm chứng.** Đối chiếu tên khóa trong manifest build và entry của cùng commit, không xuất giá trị.
- **Vị trí.** [powersync_repository.dart:253](../legacy_docs/legacy_packages/powersync_repository/lib/src/powersync_repository.dart#L253) `_loadSupabase` · [go_api_client.dart:53](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L53) `_defaultBaseUrl` · [env.dart:3](../legacy_docs/legacy_packages/env/lib/src/env.dart#L3)

### Tài khoản, hồ sơ và theo dõi

<a id="nv05"></a>

#### NV05 · Đăng ký và đăng nhập bằng email/mật khẩu

**M4 · COMPLETE · Không áp dụng**

- **Hiện tại.** Adapter cũ hỗ trợ email/password. Identity hiện tạo user+profile, kiểm mật khẩu, cấp phiên. Flutter có caller cho cả hai thao tác.
- **Mong muốn.** Giữ khả năng tạo tài khoản bằng email, nhận danh tính và đăng nhập lại bằng mật khẩu. Độ tương đương toàn bộ provider được xét riêng.
- **Phụ thuộc.** Identity, bcrypt, PostgreSQL, GoAuthenticationClient.
- **Kiểm chứng.** Đăng ký email mới, thoát và đăng nhập lại. Kiểm cùng user ID, từ chối mật khẩu sai và email đã dùng.
- **Vị trí.** [supabase_authentication_client.dart:42](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L42) `logInWithPassword` · [auth_service.go:57](../backend/services/identity/internal/service/auth_service.go#L57) `Register` · [identity_repo.go:46](../backend/services/identity/internal/repository/identity_repo.go#L46) `CreateUserWithProfile` · [supabase_authentication_client.dart:121](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L121) `signUpWithPassword` · [auth_service.go:103](../backend/services/identity/internal/service/auth_service.go#L103) `Login`

<a id="nv06"></a>

#### NV06 · Đăng nhập/đăng ký bằng số điện thoại

**M4 · MISSING · Cao**

- **Hiện tại.** SDK cũ nhận phone. Adapter mới gửi email hoặc chuỗi rỗng, handler bắt email.
- **Mong muốn.** Hỗ trợ danh tính bằng phone nếu đây vẫn là phương thức sản phẩm cam kết.
- **Phụ thuộc.** Identity, provider xác minh, models Dart.
- **Kiểm chứng.** Truy từ form tới handler bằng phone không có email. So kết quả và ID với provider cũ.
- **Vị trí.** [supabase_authentication_client.dart:42](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L42) `logInWithPassword` · [go_authentication_client.dart:75](../frontend/mobile_app/packages/authentication_client/go_authentication_client/lib/src/go_authentication_client.dart#L75) `logInWithPassword` · [auth_handler.go:27](../backend/services/identity/internal/handler/auth_handler.go#L27) `RegisterRequest`

<a id="nv07"></a>

#### NV07 · Google và GitHub OAuth

**M4 · MISSING · Cao**

- **Hiện tại.** Cũ đổi Google ID token và mở GitHub OAuth có callback. Router hiện chỉ có bốn thao tác mật khẩu/phiên.
- **Mong muốn.** Mỗi provider còn trong phạm vi phải cấp phiên đúng user, xử lý hủy và callback đúng nền tảng.
- **Phụ thuộc.** Identity, provider Google/GitHub, redirect Flutter.
- **Kiểm chứng.** Đối chiếu từng provider ở callback thành công, hủy và thiếu token. Kiểm có ánh xạ vào account hiện hữu.
- **Vị trí.** [supabase_authentication_client.dart:70](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L70) `logInWithGoogle` · [supabase_authentication_client.dart:105](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L105) `logInWithGithub` · [identity/cmd/server/main.go:54](../backend/services/identity/cmd/server/main.go#L54) `main`

<a id="nv08"></a>

#### NV08 · Reset bằng email và recovery OTP

**M4 · MISSING · Cao**

- **Hiện tại.** Cũ gửi thư, xác minh OTP rồi đổi password. Không có route tương ứng trong Identity.
- **Mong muốn.** Khôi phục mật khẩu sau khi chứng minh quyền sử dụng địa chỉ email.
- **Phụ thuộc.** Identity, provider email, màn hình recovery.
- **Kiểm chứng.** Truy đủ ba bước. Kiểm OTP hợp lệ/hết hạn và mật khẩu cũ sau khi đổi.
- **Vị trí.** [supabase_authentication_client.dart:152](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L152) `sendPasswordResetEmail` · [supabase_authentication_client.dart:170](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L170) `resetPassword` · [identity/cmd/server/main.go:54](../backend/services/identity/cmd/server/main.go#L54) `main`

<a id="nv09"></a>

#### NV09 · Làm mới và kết thúc phiên

**M4 · PARTIAL · Cao**

- **Hiện tại.** Cũ refresh session, logout đồng thời dọn DB offline và phiên provider. Go có rotation trong transaction. Logout trả thành công cả khi revoke SQL/Redis lỗi.
- **Mong muốn.** Giữ phiên hợp lệ qua refresh và kết thúc các phiên liên quan theo contract đã chọn. Làm rõ cam kết logout khi kho thu hồi lỗi.
- **Phụ thuộc.** PostgreSQL, Redis, token storage, OAuth.
- **Kiểm chứng.** Theo dấu refresh cũ sau rotation và sau logout. Đối chiếu trạng thái client, SQL và thời hạn blacklist khi kho lỗi.
- **Vị trí.** [powersync_repository.dart:41](../legacy_docs/legacy_packages/powersync_repository/lib/src/powersync_repository.dart#L41) `fetchCredentials` · [supabase_authentication_client.dart:191](../legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart#L191) `logOut` · [identity_repo.go:197](../backend/services/identity/internal/repository/identity_repo.go#L197) `RotateRefreshToken` · [auth_handler.go:133](../backend/services/identity/internal/handler/auth_handler.go#L133) `Logout`

<a id="nv10"></a>

#### NV10 · Chỉ chủ sửa hồ sơ

**M5 · COMPLETE · Không áp dụng**

- **Hiện tại.** Policy cũ gắn update với owner. Route /me hiện lấy ID từ claims và ghi đúng profile.
- **Mong muốn.** Giữ quyền sửa trường hồ sơ đã hỗ trợ của chính người đăng nhập.
- **Phụ thuộc.** Identity, profiles, upload avatar.
- **Kiểm chứng.** Sửa hồ sơ A và đọc lại cả A/B. Đối chiếu ID đích từ claims với hàng thay đổi.
- **Vị trí.** [database.spl:272](../legacy_docs/database.spl#L272) · [auth_service.go:224](../backend/services/identity/internal/service/auth_service.go#L224) `UpdateProfile` · [identity_repo.go:158](../backend/services/identity/internal/repository/identity_repo.go#L158) `UpdateProfile`

<a id="nv11"></a>

#### NV11 · Hợp đồng username

**M5 · BEHAVIOR_MISMATCH + DUPLICATED · Vừa**

- **Hiện tại.** Schema cũ giới hạn 3–16. Hai form vẫn áp regex 3–16. Go và DDL mới cho 3–30. Cùng một username có thể được API nhận nhưng form từ chối.
- **Mong muốn.** Chốt contract thống nhất, gồm dữ liệu cũ và giới hạn mới nếu chủ đích mở rộng. Server thi hành, FE phản hồi sớm.
- **Phụ thuộc.** Mobile Formz, Web validator, Identity, profiles.
- **Kiểm chứng.** Đối chiếu tên dài 2, 3, 16, 17, 30, 31 ký tự tại form, register, update và DB.
- **Vị trí.** [schema_extracted.txt:6](../legacy_docs/schema_extracted.txt#L6) · [username.dart:17](../frontend/mobile_app/packages/form_fields/lib/src/username.dart#L17) `Username` · [signup_page.dart:175](../frontend/web_app/lib/src/auth/view/signup_page.dart#L175) `build` · [auth_handler.go:27](../backend/services/identity/internal/handler/auth_handler.go#L27) `RegisterRequest` · [database_schema_complete.sql:75](../database_schema_complete.sql#L75) `public.profiles`

<a id="nv12"></a>

#### NV12 · Đọc hồ sơ và phạm vi hiển thị

**M5 · BEHAVIOR_MISMATCH · Vừa**

- **Hiện tại.** Snapshot ghi SELECT public true. Hiện ẩn profile bị khóa với người khác và bỏ email/push token khỏi profile công khai.
- **Mong muốn.** Xác nhận thay đổi quyền riêng tư được chấp nhận. Giữ dữ liệu nhạy cảm giới hạn theo người xem.
- **Phụ thuộc.** Identity, profiles, middleware tùy chọn.
- **Kiểm chứng.** So contract khi xem chính mình, người khác, khách và profile khóa. Cần policy hiệu lực để kết luận quyền production cũ.
- **Vị trí.** [database.spl:270](../legacy_docs/database.spl#L270) · [auth_service.go:181](../backend/services/identity/internal/service/auth_service.go#L181) `GetProfile`

<a id="nv13"></a>

#### NV13 · Chủ tự xóa hồ sơ

**M5 · MISSING · Cao**

- **Hiện tại.** Snapshot ghi DELETE profile theo owner. Identity không đăng ký đường xóa profile của chính mình. Chưa biết UI gốc có xóa cả auth.users hay không.
- **Mong muốn.** Xác nhận phạm vi xóa profile hay cả tài khoản trước khi định nghĩa thao tác tương ứng.
- **Phụ thuộc.** Identity, khóa ngoại, phiên.
- **Kiểm chứng.** Đọc luồng xóa gốc và quy tắc cascade. Kiểm danh mục API hiện tại cùng hành vi đối với phiên và nội dung.
- **Vị trí.** [database.spl:273](../legacy_docs/database.spl#L273) · [identity/cmd/server/main.go:62](../backend/services/identity/cmd/server/main.go#L62) `main`

<a id="nv14"></a>

#### NV14 · Theo dõi, hủy, gỡ follower

**M5 · COMPLETE · Không áp dụng**

- **Hiện tại.** Theo snapshot, hai đầu có thể hủy quan hệ. Go tạo/xóa cạnh đúng chiều, có route riêng để người được theo dõi gỡ follower.
- **Mong muốn.** Giữ quyền quản lý cạnh của hai đầu. Đánh giá này chỉ tính hành động đơn lẻ, chưa khẳng định toggle idempotent.
- **Phụ thuộc.** subscriptions, profiles, notifications.
- **Kiểm chứng.** Tạo cạnh A→B, lần lượt hủy từ A và gỡ từ B. Đối chiếu hai danh sách và count.
- **Vị trí.** [database.spl:342](../legacy_docs/database.spl#L342) · [auth_service.go:245](../backend/services/identity/internal/service/auth_service.go#L245) `FollowToggle` · [identity_repo.go:458](../backend/services/identity/internal/repository/identity_repo.go#L458) `RemoveFollower`

<a id="nv15"></a>

#### NV15 · Tìm người, danh sách và đề xuất

**M5 · UNKNOWN · Chưa định mức**

- **Hiện tại.** Go lọc khóa, tìm ILIKE, nhận exclude IDs. Đề xuất loại mình/người đã theo dõi. Bản cũ còn bảng nhưng thiếu truy vấn tương ứng.
- **Mong muốn.** Xác định thứ tự, phạm vi và phân trang cũ trước khi cam kết parity.
- **Phụ thuộc.** profiles, subscriptions, SearchRepository.
- **Kiểm chứng.** Lấy query gốc hoặc fixture xếp hạng, so tập ID/ordering với cùng viewer.
- **Vị trí.** [identity_repo.go:341](../backend/services/identity/internal/repository/identity_repo.go#L341) `SearchUsers` · [identity_repo.go:392](../backend/services/identity/internal/repository/identity_repo.go#L392) `GetFollowers` · [identity_repo.go:466](../backend/services/identity/internal/repository/identity_repo.go#L466) `GetSuggestedUsers`

### Tệp, bài viết, tương tác và stories

<a id="nv16"></a>

#### NV16 · Upload và vòng đời ảnh/video

**M6 · PARTIAL · Vừa**

- **Hiện tại.** Cũ mô tả CRUD metadata ảnh/video với quyền chủ. Hiện gateway lưu file, Post giữ URL, dọn khi xóa bài/story. Thiếu đường quản lý record media độc lập.
- **Mong muốn.** Chốt liệu cần giữ sửa/xóa metadata theo chủ ngoài vòng đời bài.
- **Phụ thuộc.** uploads, posts.media, images, videos.
- **Kiểm chứng.** Lần từ upload đến đối tượng tham chiếu, thử xóa nội dung và kiểm file/thumbnail còn tồn tại.
- **Vị trí.** [database.spl:284](../legacy_docs/database.spl#L284) · [gateway/cmd/server/main.go:69](../backend/services/gateway/cmd/server/main.go#L69) `main` · [media_cleanup.go:11](../backend/core/moderation/media_cleanup.go#L11) `RemoveUploadedMediaFiles` · [go_api_client.dart:196](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L196) `uploadMediaBytes`

<a id="nv17"></a>

#### NV17 · Tạo post nhiều media

**M7 · PARTIAL · Vừa**

- **Hiện tại.** Có đăng bài và chấm danh sách URL. Bản worker cũ lưu kết quả từng mục. Client hiện nhận một media_type chung cho cả bài.
- **Mong muốn.** Bảo toàn media và loại của từng mục, đối chiếu vết kiểm duyệt từng tệp theo nhu cầu cũ.
- **Phụ thuộc.** Post, AI, Flutter, upload.
- **Kiểm chứng.** Tạo album ảnh + video cùng thumbnail, đối chiếu JSON lưu, từng phần tử render và số kết quả AI.
- **Vị trí.** [database.spl:14](../legacy_docs/database.spl#L14) · [media_moderator.py:110](../legacy_docs/legacy_ai/media_moderator.py#L110) `_process_record` · [feed_page_controller.dart:56](../frontend/mobile_app/lib/feed/widgets/feed_page_controller.dart#L56) `processPostMedia` · [post_service.go:35](../backend/services/post/internal/service/post_service.go#L35) `CreatePost`

<a id="nv18"></a>

#### NV18 · Chỉ chủ sửa/xóa bài

**M7 · COMPLETE · Không áp dụng**

- **Hiện tại.** Cũ kiểm owner. Go kiểm tác giả khi sửa và DELETE theo post_id/user_id. AI có thể chặn caption mới.
- **Mong muốn.** Giữ quyền chủ, không đổi owner trong cập nhật.
- **Phụ thuộc.** JWT, posts, AI, uploads.
- **Kiểm chứng.** So hành động của tác giả và người khác. Kiểm trạng thái bài, media sau xóa.
- **Vị trí.** [database.spl:281](../legacy_docs/database.spl#L281) · [post_service.go:242](../backend/services/post/internal/service/post_service.go#L242) `UpdatePost` · [post_repo.go:596](../backend/services/post/internal/repository/post_repo.go#L596) `DeletePost`

<a id="nv19"></a>

#### NV19 · Feed, reels, tìm bài và khám phá

**M7 · UNKNOWN · Chưa định mức**

- **Hiện tại.** Có lọc khóa, follow, loại video, ILIKE caption và xếp đề xuất theo like. Thiếu truy vấn xếp hạng gốc.
- **Mong muốn.** Giữ kết quả theo contract xếp hạng/phân trang khi tìm được bộ đối chứng.
- **Phụ thuộc.** posts, profiles, subscriptions, likes.
- **Kiểm chứng.** So ID và thứ tự khi có/không follow, trang cuối, media hỗn hợp trên cùng fixture.
- **Vị trí.** [database.spl:279](../legacy_docs/database.spl#L279) · [post_repo.go:146](../backend/services/post/internal/repository/post_repo.go#L146) `ListFeedPosts` · [post_repo.go:495](../backend/services/post/internal/repository/post_repo.go#L495) `ListRecommendedPosts` · [post_repo.go:725](../backend/services/post/internal/repository/post_repo.go#L725) `SearchPosts`

<a id="nv20"></a>

#### NV20 · Thích bài của người dùng

**M9 · COMPLETE · Không áp dụng**

- **Hiện tại.** Cũ có likes theo post/owner. Transaction Go thêm/xóa và đếm lại. Flutter dự đoán số để hiển thị rồi hòa với response.
- **Mong muốn.** Mỗi cặp user/post có tối đa một like. Tổng trên server quyết định.
- **Phụ thuộc.** likes, posts, notifications.
- **Kiểm chứng.** Like rồi bỏ like. Kiểm unique, count và rollback màn hình khi server trả lỗi.
- **Vị trí.** [database.spl:327](../legacy_docs/database.spl#L327) · [post_repo.go:198](../backend/services/post/internal/repository/post_repo.go#L198) `ToggleLike` · [go_database_client.dart:427](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L427) `like`

<a id="nv21"></a>

#### NV21 · Thích bình luận

**M9 · MISSING · Vừa**

- **Hiện tại.** Schema cũ có comment_id. Mobile gửi post=false nhưng adapter vẫn toggle post cùng ID. Chỉ thấy SQL ghi post_id.
- **Mong muốn.** Nếu giữ like comment, đích ghi và số lượt phải thuộc chính bình luận.
- **Phụ thuộc.** CommentBloc, PostsRepository, likes.
- **Kiểm chứng.** Theo một thao tác từ comment tới HTTP và khóa ngoại hàng likes. Kiểm không đổi likes của bài.
- **Vị trí.** [database.spl:84](../legacy_docs/database.spl#L84) · [comment_bloc.dart:49](../frontend/mobile_app/lib/comments/comment/bloc/comment_bloc.dart#L49) `_onCommentLikeRequested` · [go_database_client.dart:427](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L427) `like` · [post_repo.go:198](../backend/services/post/internal/repository/post_repo.go#L198) `ToggleLike`

<a id="nv22"></a>

#### NV22 · Bookmark và danh sách cá nhân

**M9 · UNKNOWN · Chưa định mức**

- **Hiện tại.** Có API, repository và kịch bản test, chưa thấy nút dùng trong hai app hoặc baseline cũ.
- **Mong muốn.** Xác nhận bookmark có thuộc release gốc và cần màn hình nào.
- **Phụ thuộc.** saved_posts, Post, Flutter.
- **Kiểm chứng.** Tra source/tag UI cũ và call site hiện tại. Kiểm list theo đúng caller.
- **Vị trí.** [post_repo.go:769](../backend/services/post/internal/repository/post_repo.go#L769) `ToggleSavePost` · [posts_repository.dart:65](../frontend/mobile_app/packages/posts_repository/lib/src/posts_repository.dart#L65) `toggleSavePost` · [test_e2e.py:142](../test_e2e.py#L142) `main`

<a id="nv23"></a>

#### NV23 · Tạo bình luận và reply cùng bài

**M8 · PARTIAL · Vừa**

- **Hiện tại.** DB có parent. Go xác nhận parent cùng post, ghi moderation. Adapter list không ánh xạ parent vào model được tạo ở nhánh này. Danh sách gốc cũng có thể chứa reply.
- **Mong muốn.** Bảo toàn quan hệ cha/con suốt từ DB đến hiển thị, tránh hiện cùng reply hai lần.
- **Phụ thuộc.** comments, Post, Flutter.
- **Kiểm chứng.** Tạo hai cấp reply và một bình luận độc lập. So parent, danh sách gốc và danh sách reply.
- **Vị trí.** [database.spl:67](../legacy_docs/database.spl#L67) · [post_repo.go:262](../backend/services/post/internal/repository/post_repo.go#L262) `CreateComment` · [go_database_client.dart:635](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L635) `commentsOf`

<a id="nv24"></a>

#### NV24 · Quyền sửa/xóa bình luận

**M8 · BEHAVIOR_MISMATCH · Vừa**

- **Hiện tại.** DDL cũ cho chủ sửa/xóa. Go cho cả chủ bài xóa bình luận và không có PUT sửa nội dung của tác giả.
- **Mong muốn.** Duyệt rõ quyền mở rộng của chủ bài và nhu cầu giữ quyền sửa của tác giả.
- **Phụ thuộc.** JWT, comments, posts, cascade.
- **Kiểm chứng.** Lập ma trận chủ comment/chủ bài/người khác cho sửa và xóa. Kiểm cả reply.
- **Vị trí.** [database_schema_master.sql:262](../legacy_docs/database_schema_master.sql#L262) `Allow insert for authenticated users` · [database_schema_master.sql:269](../legacy_docs/database_schema_master.sql#L269) `Allow delete for owners` · [post_repo.go:632](../backend/services/post/internal/repository/post_repo.go#L632) `DeleteComment` · [post/cmd/server/main.go:75](../backend/services/post/cmd/server/main.go#L75) `main`

<a id="nv25"></a>

#### NV25 · Tạo, sửa, xóa story và hết hạn

**M10 · PARTIAL · Vừa**

- **Hiện tại.** Có tạo, 24h và xóa theo chủ. Cũ có policy owner update. Router hiện không có sửa story cho chủ.
- **Mong muốn.** Xác nhận trường được phép sửa, bảo toàn ownership và hạn đọc.
- **Phụ thuộc.** stories, AI, uploads.
- **Kiểm chứng.** So tạo/xóa hai tác giả, kiểm giới hạn hết hạn và tìm thao tác sửa gốc.
- **Vị trí.** [database_schema_master.sql:286](../legacy_docs/database_schema_master.sql#L286) `Allow insert for authenticated users` · [post_repo.go:395](../backend/services/post/internal/repository/post_repo.go#L395) `CreateStory` · [post_repo.go:647](../backend/services/post/internal/repository/post_repo.go#L647) `DeleteStory` · [post/cmd/server/main.go:84](../backend/services/post/cmd/server/main.go#L84) `main`

<a id="nv26"></a>

#### NV26 · Đọc feed story và archive

**M10 · BEHAVIOR_MISMATCH · Vừa**

- **Hiện tại.** DDL cũ cho anon đọc. Route hiện yêu cầu JWT. Archive server chỉ lấy của caller, adapter bỏ tham số userId của màn hình.
- **Mong muốn.** Ghi nhận thay đổi quyền. UI archive phải thể hiện đúng chủ thể mà API trả về.
- **Phụ thuộc.** stories, JWT, profile Web.
- **Kiểm chứng.** So khách, A, B. Mở profile B khi đăng nhập A, đối chiếu chủ story archive.
- **Vị trí.** [database_schema_master.sql:277](../legacy_docs/database_schema_master.sql#L277) `Allow select for everyone` · [post/cmd/server/main.go:82](../backend/services/post/cmd/server/main.go#L82) `main` · [post_repo.go:461](../backend/services/post/internal/repository/post_repo.go#L461) `ListArchivedStories` · [go_database_client.dart:815](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L815) `getArchivedStories` · [profile_page.dart:273](../frontend/web_app/lib/src/profile/view/profile_page.dart#L273) `build`

<a id="nv27"></a>

#### NV27 · Ghi view và đọc danh sách viewer

**M10 · PARTIAL · Vừa**

- **Hiện tại.** Cũ cho viewer update view, tác giả đọc các viewer. Go insert một lần, trả seen/count nhưng thiếu danh sách người xem. Thành công có thể ghi 0 hàng.
- **Mong muốn.** Phân biệt lượt mới/lặp/không hợp lệ. Giữ quyền xem chi tiết nếu tính năng cũ còn yêu cầu.
- **Phụ thuộc.** story_views, stories, Post.
- **Kiểm chứng.** Xem hai lần rồi xem khi hết hạn. So viewed_at, count và quyền đọc danh sách theo tác giả.
- **Vị trí.** [database_schema_master.sql:301](../legacy_docs/database_schema_master.sql#L301) `Users can record their own views` · [database_schema_master.sql:317](../legacy_docs/database_schema_master.sql#L317) `Story authors can read views on their stories` · [post_repo.go:542](../backend/services/post/internal/repository/post_repo.go#L542) `RecordStoryView`

<a id="nv28"></a>

#### NV28 · Poll, Q&A, countdown

**M10, M24 · UNKNOWN · Chưa định mức**

- **Hiện tại.** Cả hai đời có DDL. Mới chưa có adapter ghi/đọc response_data. DDL cũ nằm trong proposal, chưa xác nhận UI đã phát hành. Phần đối chiếu với sản phẩm phát hành vì thế còn mở.
- **Mong muốn.** Nếu nhận proposal, giới hạn một phản hồi theo story/user/widget và sửa đúng owner.
- **Phụ thuộc.** story_interactions, Post, editor.
- **Kiểm chứng.** Tra màn hình release gốc. Kiểm luồng submit/read/update từng loại widget.
- **Vị trí.** [database_schema_master.sql:436](../legacy_docs/database_schema_master.sql#L436) `public.story_interactions` · [00002_post_schema.sql:114](../backend/migrations/00002_post_schema.sql#L114) `story_interactions` · [post/cmd/server/main.go:84](../backend/services/post/cmd/server/main.go#L84) `main`

### Hội thoại, tin nhắn và realtime

<a id="nv29"></a>

#### NV29 · Mở chat riêng từ Mobile và Web

**M11 · PARTIAL · Cao**

- **Hiện tại.** Hai app gửi direct. Service chỉ nhận one-on-one hoặc group. Nhánh đổi direct trong repository nằm sau bước từ chối. Đường chia sẻ bài gọi thẳng repository với one-on-one.
- **Mong muốn.** Người dùng mở được hội thoại riêng từ cả hai app. Khả năng tái sử dụng đúng một hội thoại cho mỗi cặp cần fixture gốc.
- **Phụ thuộc.** ChatsRepository, ChatService, conversations, participants.
- **Kiểm chứng.** Lần giá trị type từ hai nút tạo chat. Trên DB thử, mở cùng cặp hai lần và đối chiếu ID hội thoại, số thành viên.
- **Vị trí.** [database_schema_master.sql:193](../legacy_docs/database_schema_master.sql#L193) `Allow select for authenticated participants` · [go_database_client.dart:1075](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1075) `createChat` · [chat_service.go:38](../backend/services/chat/internal/service/chat_service.go#L38) `CreateConversation` · [chat_repo.go:97](../backend/services/chat/internal/repository/chat_repo.go#L97) `CreateConversation`

<a id="nv30"></a>

#### NV30 · Tạo nhóm và đọc trong phạm vi thành viên

**M11 · COMPLETE · Không áp dụng**

- **Hiện tại.** Nhóm ghi conversation và memberships cùng transaction. Danh sách, lịch sử và xem chi tiết có kiểm tra thành viên. DDL master có luật tương ứng.
- **Mong muốn.** Giữ quan hệ thành viên khi tạo nhóm và giới hạn lịch sử ở nhóm đang tham gia. Phạm vi kết luận theo bản master.
- **Phụ thuộc.** Chat, profiles, conversations, participants, messages.
- **Kiểm chứng.** Tạo nhóm A/B, đọc danh sách và lịch sử từ A rồi từ C ngoài nhóm. So ID người tạo và tập members.
- **Vị trí.** [database_schema_master.sql:193](../legacy_docs/database_schema_master.sql#L193) `Allow select for authenticated participants` · [database_schema_master.sql:237](../legacy_docs/database_schema_master.sql#L237) `Allow select for authenticated participants` · [chat_service.go:359](../backend/services/chat/internal/service/chat_service.go#L359) `GetConversationByID` · [chat_repo.go:159](../backend/services/chat/internal/repository/chat_repo.go#L159) `ListConversations` · [chat_repo.go:77](../backend/services/chat/internal/repository/chat_repo.go#L77) `CreateConversation`

<a id="nv31"></a>

#### NV31 · Đổi tên, avatar, thêm và gỡ thành viên

**M11 · BEHAVIOR_MISMATCH · Vừa**

- **Hiện tại.** DDL master cho participant cập nhật conversation. Go dành sửa thông tin nhóm và thêm thành viên cho leader. Người dùng có thể tự rời.
- **Mong muốn.** Chốt quyền từng vai theo policy hiệu lực của bản gốc và ghi nhận quyền trưởng nhóm nếu là thay đổi chủ ý.
- **Phụ thuộc.** Chat, group details Mobile/Web, conversation_participants.
- **Kiểm chứng.** So bốn thao tác cho leader, thành viên thường và người ngoài trên cùng nhóm. Kiểm quyền sửa biệt danh riêng.
- **Vị trí.** [database_schema_master.sql:202](../legacy_docs/database_schema_master.sql#L202) `Allow insert for authenticated users` · [database_schema_master.sql:221](../legacy_docs/database_schema_master.sql#L221) `Allow delete for participant or leader` · [chat_service.go:196](../backend/services/chat/internal/service/chat_service.go#L196) `UpdateConversation` · [chat_service.go:231](../backend/services/chat/internal/service/chat_service.go#L231) `AddParticipants` · [chat_service.go:255](../backend/services/chat/internal/service/chat_service.go#L255) `RemoveParticipant`

<a id="nv32"></a>

#### NV32 · Rời nhóm, kế nhiệm và đổi biệt danh

**M11 · PARTIAL · Cao**

- **Hiện tại.** RemoveParticipant bầu lại leader nếu cần. DeleteConversation bỏ membership của caller mà chưa bầu lại. Có chuyển leader và cập nhật nickname trong nhóm.
- **Mong muốn.** Hai thao tác UI cùng có nghĩa rời nhóm phải giữ cùng quy tắc kế nhiệm. Thiếu quy tắc gốc về cách chọn người kế nhiệm và ai được đổi nickname của ai.
- **Phụ thuộc.** Chat, leader_id, participants, hub.
- **Kiểm chứng.** Cho leader rời qua mỗi đường trên hai nhóm giống nhau. Kiểm membership, leader_id, quyền của người kế tiếp và thông tin nickname sau tải lại.
- **Vị trí.** [database_schema_master.sql:37](../legacy_docs/database_schema_master.sql#L37) `public.conversations` · [chat_service.go:278](../backend/services/chat/internal/service/chat_service.go#L278) `UpdateLeader` · [chat_service.go:432](../backend/services/chat/internal/service/chat_service.go#L432) `UpdateNickname` · [chat_repo.go:427](../backend/services/chat/internal/repository/chat_repo.go#L427) `DeleteConversation` · [chat_repo.go:519](../backend/services/chat/internal/repository/chat_repo.go#L519) `RemoveParticipant`

<a id="nv33"></a>

#### NV33 · Gửi, trả lời, sửa và xóa tin của mình

**M12 · COMPLETE · Không áp dụng**

- **Hiện tại.** Server kiểm người gửi thuộc nhóm khi gửi, parent hợp lệ cùng hội thoại, ghi tin và cập nhật hội thoại trong transaction. Sửa/xóa tin kiểm chủ tin.
- **Mong muốn.** Giữ ràng buộc sender và quyền chủ tin. Đánh giá giới hạn ở quyền ghi tin đã mô tả trong snapshot.
- **Phụ thuộc.** Chat, messages, conversations, Hub.
- **Kiểm chứng.** Đối chiếu send/reply/edit/delete với hai sender và hai hội thoại. Tải lại lịch sử sau xóa mềm.
- **Vị trí.** [database_schema_master.sql:241](../legacy_docs/database_schema_master.sql#L241) `Allow select for authenticated participants` · [database.spl:349](../legacy_docs/database.spl#L349) · [chat_service.go:64](../backend/services/chat/internal/service/chat_service.go#L64) `SendMessage` · [chat_repo.go:273](../backend/services/chat/internal/repository/chat_repo.go#L273) `CreateMessage` · [chat_repo.go:411](../backend/services/chat/internal/repository/chat_repo.go#L411) `DeleteMessage` · [chat_repo.go:574](../backend/services/chat/internal/repository/chat_repo.go#L574) `EditMessage`

<a id="nv34"></a>

#### NV34 · Tệp đính kèm và tìm trong thư viện chat

**M12 · PARTIAL · Vừa**

- **Hiện tại.** Web gửi tệp như tin text có URL. Bộ lọc file ở Go truy vấn loại file. Lịch sử có thể hiện tin trong khi thư viện tệp bỏ qua. Chưa thấy CRUD metadata attachments như schema cũ.
- **Mong muốn.** Tệp đã gửi phải tìm lại được qua bộ lọc phù hợp. Chốt các trường attachment, link preview cần bảo toàn.
- **Phụ thuộc.** Gateway upload, Web recorder/picker, messages, attachments.
- **Kiểm chứng.** Gửi một tài liệu, ảnh, video và voice. So URL/metadata giữa lịch sử, tìm kiếm và thư viện theo loại.
- **Vị trí.** [database.spl:145](../legacy_docs/database.spl#L145) · [chat_handler.go:76](../backend/services/chat/internal/handler/chat_handler.go#L76) `normalizeMessageType` · [chat_repo.go:630](../backend/services/chat/internal/repository/chat_repo.go#L630) `GetChatMedia` · [chats_page.dart:1018](../frontend/web_app/lib/src/chats/view/chats_page.dart#L1018) `_pickFileAndSend`

<a id="nv35"></a>

#### NV35 · Lưu reaction và quyền người thả

**M12 · COMPLETE · Không áp dụng**

- **Hiện tại.** Go kiểm membership rồi upsert theo message/user, xóa reaction theo caller. Luật unique và quyền chủ reaction có trong DDL.
- **Mong muốn.** Giữ tối đa một emoji cho mỗi người/tin và chỉ chủ thay/xóa. Phát tới client được tính ở M13.
- **Phụ thuộc.** Chat, message_reactions, participants.
- **Kiểm chứng.** Hai người thả trên cùng tin. Một người đổi rồi bỏ emoji. So hai hàng và kết quả sau tải lại.
- **Vị trí.** [database_schema_master.sql:68](../legacy_docs/database_schema_master.sql#L68) `public.message_reactions` · [database_schema_master.sql:351](../legacy_docs/database_schema_master.sql#L351) `Allow insert reactions for conversation participants` · [chat_service.go:112](../backend/services/chat/internal/service/chat_service.go#L112) `AddReaction` · [chat_repo.go:393](../backend/services/chat/internal/repository/chat_repo.go#L393) `AddReaction` · [chat_repo.go:593](../backend/services/chat/internal/repository/chat_repo.go#L593) `RemoveReaction`

<a id="nv36"></a>

#### NV36 · Chia sẻ bài và xác nhận lời nhắn phụ

**M12, M20 · WRONG_LAYER · Vừa**

- **Hiện tại.** Go trả tin share đã lưu nhưng bỏ qua lỗi gửi lời nhắn phụ. Adapter dùng tin và ID do client cung cấp để dựng lịch sử trong cache. Màn hình có thể báo gửi lời nhắn dù DB thiếu tin đó.
- **Mong muốn.** Server xác nhận từng tin và từng người nhận. Client chỉ đánh dấu đã gửi theo ID/kết quả thực tế. Thiếu triển khai gốc để chốt tính nguyên tử của share nhiều người.
- **Phụ thuộc.** Chat, PostsRepository, messages, cache Flutter, WS.
- **Kiểm chứng.** Chia sẻ với hai người nhận và một lời nhắn trong môi trường thử có lỗi ghi giả lập. So ID, kết quả từng người, cache ngay sau gửi và lịch sử sau mở lại.
- **Vị trí.** [chat_handler.go:587](../backend/services/chat/internal/handler/chat_handler.go#L587) `SharePost` · [chat_service.go:325](../backend/services/chat/internal/service/chat_service.go#L325) `SharePost` · [chat_service.go:352](../backend/services/chat/internal/service/chat_service.go#L352) `SharePost` · [go_database_client.dart:723](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L723) `sharePost`

<a id="nv37"></a>

#### NV37 · Mở socket sau đăng nhập, nhận sự kiện và nhiều thiết bị

**M13 · PARTIAL · Cao**

- **Hiện tại.** Khôi phục qua setTokens có mở WS. Nhánh login/register gán token trực tiếp. Hub giữ một kết nối mỗi user. Adapter chưa xử lý đủ reaction, đọc và đổi leader.
- **Mong muốn.** Hai entry vào phiên phải có trạng thái kết nối nhất quán. Chốt số thiết bị phải nhận event và cơ chế tải bù theo yêu cầu sản phẩm.
- **Phụ thuộc.** GoApiClient, GoDatabaseClient, Redis/JWT, Chat Hub.
- **Kiểm chứng.** Theo chuỗi đăng nhập mới, mở lại và kết nối từ hai thiết bị. Quan sát event phát, event nhận và state sau reconnect cho từng loại.
- **Vị trí.** [go_api_client.dart:104](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L104) `setTokens` · [go_api_client.dart:269](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L269) `register` · [go_api_client.dart:905](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L905) `_saveTokensFromResponse` · [go_database_client.dart:24](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L24) `_initWebSocketListener` · [hub.go:37](../backend/services/chat/internal/websocket/hub.go#L37) `Run`

<a id="nv38"></a>

#### NV38 · Mốc đã đọc và dấu đã xem

**M13 · PARTIAL · Cao**

- **Hiện tại.** Server ghi last_read_message_id, participant API và adapter thiếu trường đó. Flutter suy ra dấu xem từ danh sách tin cục bộ. Đường nhận cả conversation và message chưa bảo đảm cùng nhóm hoặc mốc chỉ tiến.
- **Mong muốn.** Một mốc đọc hợp lệ trong đúng hội thoại phải chi phối unread ở inbox và dấu xem trên hai app.
- **Phụ thuộc.** participants, messages, WS read_receipt, UI Mobile/Web.
- **Kiểm chứng.** Đọc đến tin thứ hai rồi mở lại trên thiết bị khác. So mốc DB, payload participant, badge và dấu xem. Kiểm hành vi với mốc cũ hoặc tin thuộc nhóm khác bằng fixture.
- **Vị trí.** [database_schema_master.sql:45](../legacy_docs/database_schema_master.sql#L45) `public.participants` · [chat_repo.go:403](../backend/services/chat/internal/repository/chat_repo.go#L403) `UpdateLastRead` · [chat_repo.go:462](../backend/services/chat/internal/repository/chat_repo.go#L462) `GetParticipants` · [go_database_client.dart:1266](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1266) `_mapUser` · [message_bubble.dart:44](../frontend/mobile_app/lib/chats/chat/widgets/message_bubble.dart#L44) `hasRead`

<a id="nv39"></a>

#### NV39 · Đang nhập tin

**M13 · UNKNOWN · Chưa định mức**

- **Hiện tại.** Có tín hiệu typing trên REST/WS sau kiểm membership, Flutter nhận user_typing. Thiếu giao thức và quy tắc hết hiệu lực cũ.
- **Mong muốn.** Xác định thời điểm bắt đầu/dừng, thời hạn và nhóm người nhận của bản gốc.
- **Phụ thuộc.** Chat Hub, participants, callback Flutter.
- **Kiểm chứng.** Thu đặc tả hoặc trace đã ẩn danh của bản gốc. So lúc nhập, dừng, đóng màn hình và mất kết nối.
- **Vị trí.** [chat_service.go:477](../backend/services/chat/internal/service/chat_service.go#L477) `BroadcastTyping` · [hub.go:18](../backend/services/chat/internal/websocket/hub.go#L18) `Client` · [go_database_client.dart:24](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L24) `_initWebSocketListener`

### Cuộc gọi, chế độ tự biến mất và thông báo

<a id="nv40"></a>

#### NV40 · Cuộc gọi và nhật ký cuộc gọi

**M25 · PARTIAL · Cao**

- **Hiện tại.** Flutter gửi tín hiệu mời/nhận/ngắt và hiển thị trạng thái. Mã Go chuyển tiếp tới thành viên. Chưa nối được luồng âm thanh/hình ảnh trực tiếp, ghi calls hay lưu missed. DDL calls thuộc proposal.
- **Mong muốn.** Nếu nhận phạm vi thiết kế này, kiểm cả media giữa hai máy và lịch sử trạng thái theo caller/receiver.
- **Phụ thuộc.** Chat Hub, hai Flutter, calls, media transport.
- **Kiểm chứng.** Dùng hai thiết bị thử để tách việc nhận tín hiệu khỏi việc nhận media. Kiểm history sau accept, reject và hết thời gian.
- **Vị trí.** [database_schema_master.sql:393](../legacy_docs/database_schema_master.sql#L393) `public.calls` · [chat_service.go:458](../backend/services/chat/internal/service/chat_service.go#L458) `BroadcastCallSignal` · [chat_page.dart:105](../frontend/mobile_app/lib/chats/chat/view/chat_page.dart#L105) `_setupCallingChannel` · [chats_page.dart:244](../frontend/web_app/lib/src/chats/view/chats_page.dart#L244) `_setupWebCallingChannel`

<a id="nv41"></a>

#### NV41 · Chế độ tin tự biến mất

**M25 · WRONG_LAYER · Cao**

- **Hiện tại.** Mobile bật trạng thái và đổi giao diện. CreateMessage không gán TTL, ListMessages chưa xử lý expires_at. Bản thiết kế cũ có cờ và thời hạn, chưa có bằng chứng release.
- **Mong muốn.** Nếu UI cam kết tự biến mất, mọi client phải đọc cùng thời hạn và server phải thi hành khi hết hạn.
- **Phụ thuộc.** Mobile ChatPage, messages, clock/expiry, Web.
- **Kiểm chứng.** Bật chế độ, gửi một tin, mở từ thiết bị khác và tải lại lịch sử sau hạn trên fixture có đồng hồ kiểm soát.
- **Vị trí.** [database_schema_master.sql:383](../legacy_docs/database_schema_master.sql#L383) `public.conversations` · [chat_page.dart:378](../frontend/mobile_app/lib/chats/chat/view/chat_page.dart#L378) `_isVanishMode` · [chat_repo.go:308](../backend/services/chat/internal/repository/chat_repo.go#L308) `CreateMessage` · [chat_repo.go:363](../backend/services/chat/internal/repository/chat_repo.go#L363) `ListMessages`

<a id="nv42"></a>

#### NV42 · Quyền nhận push và token thiết bị

**M14 · MISSING · Cao**

- **Hiện tại.** SDK Firebase cũ xin quyền, lấy và theo dõi refresh token. Hiện còn trường push_token và hộp tin in-app. Chưa tìm được luồng đăng ký/làm mới token hay gửi FCM trong app mới.
- **Mong muốn.** Bảo toàn vòng đời token thiết bị nếu giữ push. Chưa đủ mã gốc để khẳng định hành vi sender phía server.
- **Phụ thuộc.** FirebaseMessaging, Identity, thiết bị thật, quyền hệ điều hành.
- **Kiểm chứng.** Đối chiếu cho phép/từ chối, đổi token và đăng xuất. Thu thêm sender cũ trước khi đặt tiêu chí push đầu cuối.
- **Vị trí.** [firebase_notifications_client.dart:18](../legacy_docs/legacy_packages/firebase_notifications_client/lib/src/firebase_notifications_client.dart#L18) `onTokenRefresh` · [auth_handler.go:27](../backend/services/identity/internal/handler/auth_handler.go#L27) `RegisterRequest` · [notifications_cubit.dart:17](../frontend/mobile_app/lib/notifications/cubit/notifications_cubit.dart#L17) `fetchNotifications` · [firebase_notifications_client.dart:23](../legacy_docs/legacy_packages/firebase_notifications_client/lib/src/firebase_notifications_client.dart#L23) `requestPermission`

<a id="nv43"></a>

#### NV43 · Thông báo trong app và badge

**M14 · UNKNOWN · Chưa định mức**

- **Hiện tại.** Follow, like và comment có producer. Mobile có list, mark, count. Không thấy producer cho toàn bộ enum hay màn hình tương ứng trên Web. Thiếu bảng/luật in-app cũ.
- **Mong muốn.** Xác lập sự kiện nào tạo thông báo, cách tính chưa đọc và nền tảng hỗ trợ từ bản gốc.
- **Phụ thuộc.** Identity, Post, notifications, Mobile Cubit.
- **Kiểm chứng.** Tạo từng sự kiện với hai user, so danh sách, mark một/tất cả và count sau đăng nhập lại. Truy producer cho từng enum.
- **Vị trí.** [identity_repo.go:272](../backend/services/identity/internal/repository/identity_repo.go#L272) `FollowUser` · [post_repo.go:198](../backend/services/post/internal/repository/post_repo.go#L198) `ToggleLike` · [post_repo.go:262](../backend/services/post/internal/repository/post_repo.go#L262) `CreateComment` · [post_repo.go:881](../backend/services/post/internal/repository/post_repo.go#L881) `ListNotifications` · [notifications_cubit.dart:49](../frontend/mobile_app/lib/notifications/cubit/notifications_cubit.dart#L49) `markAsRead`

### Báo cáo, quản trị và kiểm duyệt AI

<a id="nv44"></a>

#### NV44 · Người dùng tạo report

**M15 · COMPLETE · Không áp dụng**

- **Hiện tại.** Handler lấy reporter từ JWT, kiểm loại target/UUID và lưu pending. DDL cũ ghi bốn loại đích và pending. Kiểm tồn tại đích và chống trùng thủ công chưa có chuẩn cũ.
- **Mong muốn.** Bảo toàn loại target, reason và trạng thái ban đầu.
- **Phụ thuộc.** Flutter report UI, Admin, reports.
- **Kiểm chứng.** Tạo report thử cho bốn loại, đối chiếu reporter, reason và trạng thái pending trong danh sách quản trị.
- **Vị trí.** [database_schema_master.sql:109](../legacy_docs/database_schema_master.sql#L109) `public.reports` · [admin_handler.go:298](../backend/services/admin/internal/handler/admin_handler.go#L298) `CreateReport` · [admin_repo.go:576](../backend/services/admin/internal/repository/admin_repo.go#L576) `CreateReport`

<a id="nv45"></a>

#### NV45 · AI tạo report khi bình luận bị gắn cờ

**M15, M17 · MISSING · Cao**

- **Hiện tại.** Worker cũ có hàm kiểm report theo đích rồi tạo pending cho blocked/manual_review. Go ghi trạng thái kiểm duyệt nhưng chưa tìm thấy lời gọi tạo report tương ứng. Worker cần cấu hình Supabase để chạy nhánh này.
- **Mong muốn.** Nếu giữ queue cũ, bình luận cần duyệt phải đến được hàng đợi và chấm lại không nhân đôi report.
- **Phụ thuộc.** AI, Post, Admin, comments, reports.
- **Kiểm chứng.** Dùng ba kết quả AI cố định approved/manual_review/blocked. So số report trước/sau tạo và chấm lại cùng comment.
- **Vị trí.** [moderator.py:132](../legacy_docs/legacy_ai/moderator.py#L132) `create_auto_report` · [moderator.py:208](../legacy_docs/legacy_ai/moderator.py#L208) `run_moderator` · [post_service.go:88](../backend/services/post/internal/service/post_service.go#L88) `CreateComment` · [admin_service.go:124](../backend/services/admin/internal/service/admin_service.go#L124) `BatchModerateComments` · [admin_repo.go:576](../backend/services/admin/internal/repository/admin_repo.go#L576) `CreateReport`

<a id="nv46"></a>

#### NV46 · Xử lý report và tác động lên đối tượng

**M15 · PARTIAL · Cao**

- **Hiện tại.** Có approved/rejected và resolved_at. Chỉ approved kèm delete_target mới xóa nội dung hoặc khóa user. Update chưa ràng buộc pending. Chưa có handler cũ cho phép kết luận xử lý lại.
- **Mong muốn.** Chốt chuyển trạng thái hợp lệ, kết quả khi target đã mất và hành vi khi thao tác lặp. Audit phải phản ánh tác động thật.
- **Phụ thuộc.** Admin, reports, bảng đích, Redis, uploads, audit.
- **Kiểm chứng.** Đối chiếu reject, approve giữ đích, approve xóa đích và resolve lặp trên dữ liệu thử. Kiểm hàng, session, file và audit liên quan.
- **Vị trí.** [database_schema_master.sql:116](../legacy_docs/database_schema_master.sql#L116) `public.reports` · [admin_handler.go:234](../backend/services/admin/internal/handler/admin_handler.go#L234) `ResolveReport` · [admin_repo.go:467](../backend/services/admin/internal/repository/admin_repo.go#L467) `ResolveReportWithAction`

<a id="nv47"></a>

#### NV47 · Quản lý người dùng và khóa tài khoản

**M15, M22 · UNKNOWN · Chưa định mức**

- **Hiện tại.** Dashboard đổi state trước. Go chặn tự khóa/khóa admin, ghi hai bảng, thu hồi refresh, cập nhật Redis. Chưa có policy admin gốc để so.
- **Mong muốn.** Xác nhận quyền admin/moderator và phạm vi thu hồi phiên khi khóa/mở khóa.
- **Phụ thuộc.** Dashboard, Admin, users/profiles, Redis, Identity.
- **Kiểm chứng.** Lập ma trận actor/target và kiểm phiên đã có trước/sau khóa, mở khóa trên DB thử. Thu thêm policy hoặc test gốc.
- **Vị trí.** [Users.tsx:82](../frontend/admin_dashboard/src/pages/Users.tsx#L82) · [admin_repo.go:242](../backend/services/admin/internal/repository/admin_repo.go#L242) `SetUserBlocked` · [admin_service.go:54](../backend/services/admin/internal/service/admin_service.go#L54) `SetUserBlocked`

<a id="nv48"></a>

#### NV48 · Duyệt tay, tìm và xóa nội dung

**M15, M22 · PARTIAL · Vừa**

- **Hiện tại.** Có bộ lọc, approve/block và xóa ba loại. Duyệt tay giữ điểm cũ cho comment nhưng ghi 0/100 cho post/story. Snapshot cũ chỉ mô tả một phần quyền và cột.
- **Mong muốn.** Bảo toàn kết quả phân loại và phân biệt quyết định tay với điểm mô hình theo quy ước đã duyệt.
- **Phụ thuộc.** Admin UI, Admin, audit, uploads.
- **Kiểm chứng.** Chấm rồi duyệt tay một mẫu mỗi loại, so score/reason, người thao tác, file và kết quả hiển thị sau xóa.
- **Vị trí.** [database.spl:310](../legacy_docs/database.spl#L310) · [database_schema_master.sql:100](../legacy_docs/database_schema_master.sql#L100) `public.comments` · [admin_repo.go:390](../backend/services/admin/internal/repository/admin_repo.go#L390) `UpdateCommentAction` · [admin_repo.go:731](../backend/services/admin/internal/repository/admin_repo.go#L731) `UpdatePostAction` · [admin_repo.go:880](../backend/services/admin/internal/repository/admin_repo.go#L880) `UpdateStoryAction`

<a id="nv49"></a>

#### NV49 · Chấm lô và nhật ký kiểm duyệt

**M16, M17 · PARTIAL · Vừa**

- **Hiện tại.** Batch tối đa 100, có nhánh bỏ qua lỗi từng dòng. Count trả về có thể gồm mục chưa cập nhật. Post/story ghi audit, nhánh batch comment không gọi LogModeration.
- **Mong muốn.** Xác nhận kết quả từng mục, số thành công và chính sách lưu vết nhất quán giữa các target.
- **Phụ thuộc.** Dashboard, Admin, AI, moderation_logs.
- **Kiểm chứng.** Chạy bộ mẫu với một lỗi dự đoán/ghi có kiểm soát. So tổng được chọn, số hàng thực đổi và số log theo loại.
- **Vị trí.** [media_moderator.py:12](../legacy_docs/legacy_ai/media_moderator.py#L12) `_save_media_result` · [admin_service.go:124](../backend/services/admin/internal/service/admin_service.go#L124) `BatchModerateComments` · [admin_service.go:160](../backend/services/admin/internal/service/admin_service.go#L160) `BatchModeratePosts` · [admin_repo.go:567](../backend/services/admin/internal/repository/admin_repo.go#L567) `UpdateCommentModeration` · [admin_repo.go:744](../backend/services/admin/internal/repository/admin_repo.go#L744) `UpdatePostModeration` · [admin_repo.go:893](../backend/services/admin/internal/repository/admin_repo.go#L893) `UpdateStoryModeration`

<a id="nv50"></a>

#### NV50 · Dashboard, biểu đồ, summary và playground

**M16, M22 · UNKNOWN · Chưa định mức**

- **Hiện tại.** Tổng blocked có story, một số chuỗi biểu đồ chỉ lấy post/comment. Playground gọi predict và metrics. Đề cương không đủ công thức gốc.
- **Mong muốn.** Định nghĩa các loại nội dung, khoảng ngày, múi giờ và nguồn metrics trước khi so số liệu.
- **Phụ thuộc.** Dashboard, Admin SQL, AI API, thời gian hệ thống.
- **Kiểm chứng.** Tạo fixture có một vi phạm cho từng loại trong cùng ngày. So tổng, biểu đồ, summary và kết quả playground với định nghĩa chỉ số.
- **Vị trí.** [Dashboard.tsx:57](../frontend/admin_dashboard/src/pages/Dashboard.tsx#L57) · [admin_repo.go:92](../backend/services/admin/internal/repository/admin_repo.go#L92) `GetDashboardStats` · [admin_repo.go:141](../backend/services/admin/internal/repository/admin_repo.go#L141) `GetDashboardCharts` · [admin_repo.go:321](../backend/services/admin/internal/repository/admin_repo.go#L321) `GetModerationSummary` · [AIEvaluation.tsx:46](../frontend/admin_dashboard/src/pages/AIEvaluation.tsx#L46)

<a id="nv51"></a>

#### NV51 · Nhãn và ngưỡng kiểm duyệt văn bản

**M17 · COMPLETE · Không áp dụng**

- **Hiện tại.** Hai bản áp sáu nhãn, blocked nếu có nhãn hoặc điểm ≥80, manual_review nếu điểm từ 45 dưới 80 và không có nhãn. Cách đọc đầu ra model có khác biệt.
- **Mong muốn.** Giữ quy tắc ra quyết định trên cùng tập nhãn và điểm đầu vào. Điểm số cho cùng văn bản cần kiểm riêng.
- **Phụ thuộc.** Flask, model joblib, Go moderation, Post.
- **Kiểm chứng.** Cho đầu ra model cố định tại 44/45/79/80, có/không nhãn. So status, reason và cờ is_blocked trước/sau.
- **Vị trí.** [moderator.py:94](../legacy_docs/legacy_ai/moderator.py#L94) `moderate_comment` · [api.py:94](../ai_service/AIModel/api.py#L94) `moderation_status_for` · [moderation.go:64](../backend/core/moderation/moderation.go#L64) `CheckText` · [post_service.go:88](../backend/services/post/internal/service/post_service.go#L88) `CreateComment`

<a id="nv52"></a>

#### NV52 · Thời điểm chấm và fallback AI

**M17 · BEHAVIOR_MISMATCH · Cao**

- **Hiện tại.** Worker cũ có vòng poll pending/NULL. Go chấm khi ghi, Admin có batch theo yêu cầu. Lỗi AI có thể thành manual_review với điểm 50. Feed lọc is_blocked nên một mục manual_review có thể hiện.
- **Mong muốn.** Chốt thời điểm hiển thị, xử lý tồn đọng và cơ chế chấm lại khi AI phục hồi. Chưa xác minh luật hiển thị pending ở bản cũ.
- **Phụ thuộc.** Post, Admin, AI, DB, feed.
- **Kiểm chứng.** Dùng model giả lập lỗi rồi phục hồi. So response tạo/sửa, trạng thái DB, feed người khác và việc chấm lại theo thời gian.
- **Vị trí.** [moderator.py:170](../legacy_docs/legacy_ai/moderator.py#L170) `run_moderator` · [media_moderator.py:142](../legacy_docs/legacy_ai/media_moderator.py#L142) `_fetch_pending` · [post_service.go:35](../backend/services/post/internal/service/post_service.go#L35) `CreatePost` · [post_service.go:88](../backend/services/post/internal/service/post_service.go#L88) `CreateComment` · [moderation.go:64](../backend/core/moderation/moderation.go#L64) `CheckText` · [post_repo.go:161](../backend/services/post/internal/repository/post_repo.go#L161) `ListFeedPosts` · [post_service.go:126](../backend/services/post/internal/service/post_service.go#L126) `CreateStory`

<a id="nv53"></a>

#### NV53 · Danh sách media rỗng và tổng hợp nhiều mục

**M17 · BEHAVIOR_MISMATCH · Cao**

- **Hiện tại.** Worker có kết quả rỗng → blocked/80. Go có nhánh media rỗng → approved và có thể dừng ở mục blocked đầu tiên. Chuỗi JSON mảng rỗng khác chuỗi thiếu khi bind.
- **Mong muốn.** Xác nhận luật cho mảng rỗng, lỗi từng tệp, max score và union nhãn trên toàn album.
- **Phụ thuộc.** Go moderation, Flask, Post/Admin.
- **Kiểm chứng.** Dùng mảng rỗng với caption an toàn và album có hai mục vi phạm khác nhãn. So điểm, nhãn, trạng thái cuối và số lần AI chấm.
- **Vị trí.** [media_moderator.py:44](../legacy_docs/legacy_ai/media_moderator.py#L44) `_aggregate_results` · [moderation.go:134](../backend/core/moderation/moderation.go#L134) `CheckMedia` · [moderation.go:187](../backend/core/moderation/moderation.go#L187) `Aggregate` · [moderation.go:323](../backend/core/moderation/moderation.go#L323) `CheckMediaList` · [post_service.go:35](../backend/services/post/internal/service/post_service.go#L35) `CreatePost`

<a id="nv54"></a>

#### NV54 · Lưu bằng chứng kiểm duyệt theo tệp

**M17, M24 · MISSING · Vừa**

- **Hiện tại.** Worker chứa nhánh upsert media_url/raw_result/labels khi có DB. Go giữ kết quả tổng trên target. Chưa nối được writer riêng cho kết quả từng tệp. Bản worker lưu lại đặt supabase_client=None.
- **Mong muốn.** Nếu cần truy vết quyết định, nhận diện được từng mục và kết quả lần chấm. Cần kiểm schema hiệu lực và dữ liệu cũ.
- **Phụ thuộc.** media_moderation_results, AI, Post, Admin.
- **Kiểm chứng.** Đối chiếu số record theo target/URL trước và sau chấm lại album. Xem các trường raw_result, labels trong dữ liệu thử đã ẩn danh.
- **Vị trí.** [media_moderator.py:12](../legacy_docs/legacy_ai/media_moderator.py#L12) `_save_media_result` · [moderation.go:323](../backend/core/moderation/moderation.go#L323) `CheckMediaList` · [00002_post_schema.sql:125](../backend/migrations/00002_post_schema.sql#L125) `media_moderation_results` · [post_service.go:35](../backend/services/post/internal/service/post_service.go#L35) `CreatePost`

<a id="nv55"></a>

#### NV55 · Phân loại ảnh, video và fallback bộ dò

**M17 · UNKNOWN · Chưa định mức**

- **Hiện tại.** Có lấy frame video, detector và fallback. Worker cũ gọi helper nhưng thiếu đúng phiên bản helper để so đầu ra.
- **Mong muốn.** Dùng cùng phiên bản model, đầu vào và cấu hình để xác định độ tương đương theo định dạng.
- **Phụ thuộc.** Flask, OpenCV, detector, upload/first frame.
- **Kiểm chứng.** Lấy helper/model cũ và tập media được phép dùng. So số frame, MIME, score và trạng thái khi bộ dò lỗi.
- **Vị trí.** [media_moderator.py:110](../legacy_docs/legacy_ai/media_moderator.py#L110) `_process_record` · [media_moderation.py:212](../ai_service/AIModel/media_moderation.py#L212) `_score_nudenet_detection` · [media_moderation.py:334](../ai_service/AIModel/media_moderation.py#L334) `_moderate_video_url` · [media_moderation.py:385](../ai_service/AIModel/media_moderation.py#L385) `moderate_media`

<a id="nv56"></a>

#### NV56 · Huấn luyện và nguồn gốc chỉ số

**M18, M16 · UNKNOWN · Chưa định mức**

- **Hiện tại.** Có chia tập, train và tính nhiều chỉ số. API đọc tệp metrics hoặc trả fallback. Thiếu pipeline cũ và run manifest gắn kết quả với model hiện có.
- **Mong muốn.** Liên kết mỗi chỉ số với đúng tập đánh giá, phiên bản model và lần train.
- **Phụ thuộc.** CSV, scikit-learn, joblib, metrics, dashboard.
- **Kiểm chứng.** Thu manifest/checksum mẫu, model và metrics của cùng lần train. So API khi có/thiếu tệp với báo cáo của lần chạy.
- **Vị trí.** [trainModel.py:46](../ai_service/AIModel/trainModel.py#L46) `main` · [api.py:162](../ai_service/AIModel/api.py#L162) `get_metrics_payload` · [AIEvaluation.tsx:46](../frontend/admin_dashboard/src/pages/AIEvaluation.tsx#L46)

### Hạ tầng, phân quyền, lịch chạy và đối tượng SQL

<a id="nv57"></a>

#### NV57 · Khởi động Gateway và Chat, định tuyến share/read/reaction

**M1, M2, M11 · UNKNOWN · Cao**

- **Hiện tại.** Có hai cặp route POST dùng wildcard chồng lấn ở Gateway và Chat. Nếu Gin từ chối khi dựng cây route, các handler phía sau chưa thể phục vụ. Chưa có log khởi động tái xác nhận.
- **Mong muốn.** Hai tiến trình phải dựng hết router và phân phối đúng request. Đây là điều kiện chạy của hệ mới, chưa có Gateway cũ tương ứng. Mức cao phản ánh tác động tiềm tàng nếu khởi động lỗi.
- **Phụ thuộc.** Gin, Gateway, Chat, Compose, test_e2e.py.
- **Kiểm chứng.** Khởi động trên cấu hình thử tách biệt, lưu log trước/sau khi listen. Kiểm health rồi đối chiếu route đích của share, read và reaction.
- **Vị trí.** [gateway/cmd/server/main.go:149](../backend/services/gateway/cmd/server/main.go#L149) `main` · [gateway/cmd/server/main.go:159](../backend/services/gateway/cmd/server/main.go#L159) `main` · [chat/cmd/server/main.go:74](../backend/services/chat/cmd/server/main.go#L74) `main` · [chat/cmd/server/main.go:75](../backend/services/chat/cmd/server/main.go#L75) `main` · [test_e2e.py:55](../test_e2e.py#L55) `main`

<a id="nv58"></a>

#### NV58 · Khởi tạo schema, migration và trigger

**M1, M19 · PARTIAL · Vừa**

- **Hiện tại.** Có init SQL, bốn migration Goose và trigger cập nhật thời gian. Compose khởi tạo volume mới theo init SQL. Thiếu bằng chứng nạp dữ liệu nghiệp vụ từ Supabase và đối soát volume đang dùng.
- **Mong muốn.** Hai cách dựng DB cần cho schema tương thích và bảo toàn dữ liệu cũ trong phạm vi cam kết.
- **Phụ thuộc.** PostgreSQL, Goose, volume, các service Go.
- **Kiểm chứng.** So catalog từ hai DB thử rỗng độc lập, gồm bảng, FK, unique và trigger. Lấy đối soát số hàng/quan hệ từ đợt migration thực tế.
- **Vị trí.** [docker-compose.yml:31](../docker-compose.yml#L31) · [Makefile:7](../backend/Makefile#L7) · [database_schema_complete.sql:457](../database_schema_complete.sql#L457) `public.update_updated_at_column` · [00001_identity_schema.sql:71](../backend/migrations/00001_identity_schema.sql#L71) `update_users_updated_at`

<a id="nv59"></a>

#### NV59 · Quyền theo vai trò, owner và membership

**M2, M3, M19 · UNKNOWN · Chưa định mức**

- **Hiện tại.** RLS theo auth.uid trong DDL cũ, một số policy snapshot cho quyền rộng hơn. Go dùng JWT, middleware và SQL theo caller. Chưa biết tổ hợp policy chạy thực tế.
- **Mong muốn.** Xác định bộ quyền hiệu lực của đúng release, duyệt riêng thay đổi quyền đọc/ghi theo tài nguyên.
- **Phụ thuộc.** PostgreSQL, core middleware, Identity, Post, Chat, Admin.
- **Kiểm chứng.** Lấy danh sách policy hiệu lực đã bỏ thông tin nhạy cảm. So ma trận khách/chủ/thành viên/người ngoài/admin với handler và kết quả fixture được phép.
- **Vị trí.** [database_schema_master.sql:15](../legacy_docs/database_schema_master.sql#L15) `public.is_conversation_participant` · [database.spl:264](../legacy_docs/database.spl#L264) · [auth.go:22](../backend/core/middleware/auth.go#L22) `AuthMiddleware` · [auth.go:79](../backend/core/middleware/auth.go#L79) `RequireAdmin` · [chat_repo.go:451](../backend/services/chat/internal/repository/chat_repo.go#L451) `IsParticipant`

<a id="nv60"></a>

#### NV60 · Khởi tạo pool PostgreSQL riêng trong Identity

**M3 · DEAD_CODE_CANDIDATE · Thấp**

- **Hiện tại.** Entry Identity dùng core.OpenPostgresPool. Chưa tìm thấy lời gọi NewDBPool trong module đang biên dịch.
- **Mong muốn.** Giữ một đường khởi tạo rõ ràng. Chỉ kết luận bỏ được sau khi xác minh consumer, build tag và test ngoài repo.
- **Phụ thuộc.** Identity, core/config, pgx, go.work.
- **Kiểm chứng.** Tra toàn bộ reference NewDBPool, import package database, các entry, CI và công cụ triển khai ngoài workspace.
- **Vị trí.** [db.go:12](../backend/services/identity/internal/database/db.go#L12) `NewDBPool` · [config.go:54](../backend/core/config/config.go#L54) `OpenPostgresPool` · [identity/cmd/server/main.go:33](../backend/services/identity/cmd/server/main.go#L33) `main`

<a id="nv61"></a>

#### NV61 · Job dọn story hết hạn

**M10, M24 · DEAD_CODE_CANDIDATE · Vừa**

- **Hiện tại.** CleanupExpiredStories còn câu lệnh xóa story hết hạn. Chưa tìm thấy caller trong Post Service. Pha 25 từng nêu lịch dọn mỗi giờ. Pha 60 ghi đã gỡ lịch xóa cứng sau 48 giờ để chủ vẫn xem được archive. Thành phần cần xác minh là hàm còn lại. [Pha 25](../BACKEND_MIGRATION_PLAN.md#L645) · [Pha 60](../BACKEND_MIGRATION_PLAN.md#L996)
- **Mong muốn.** Xác định thời hạn giữ archive và file trước khi kết luận số phận của helper.
- **Phụ thuộc.** Post, stories, uploads, scheduler ngoài repo.
- **Kiểm chứng.** Tra references, cron/manifest triển khai và quy định archive. Đối chiếu fixture story đã hết hạn ở feed và archive.
- **Vị trí.** [post_repo.go:938](../backend/services/post/internal/repository/post_repo.go#L938) `CleanupExpiredStories` · [post_repo.go:461](../backend/services/post/internal/repository/post_repo.go#L461) `ListArchivedStories` · [post/cmd/server/main.go:84](../backend/services/post/cmd/server/main.go#L84) `main`

<a id="nv62"></a>

#### NV62 · Bảng SQL có DDL nhưng thiếu đường ghi/đọc

**M19, M24 · DEAD_CODE_CANDIDATE · Vừa**

- **Hiện tại.** Có DDL cho story_interactions, images/videos, attachments, calls và media_moderation_results. Mã ứng dụng hiện lưu một phần dữ liệu vào posts/media hoặc messages. Job ngoài repo có thể vẫn dùng bảng.
- **Mong muốn.** Từng bảng cần xác định writer, reader, chủ sở hữu dữ liệu và chính sách lưu. Chưa đủ căn cứ xóa bảng hoặc dữ liệu.
- **Phụ thuộc.** PostgreSQL, Goose, backup, BI/worker nếu có.
- **Kiểm chứng.** Đối chiếu đủ từng tên bảng với SQL động/tĩnh, FK, danh mục job, thống kê truy cập và dữ liệu cũ được phép xem.
- **Vị trí.** [00002_post_schema.sql:114](../backend/migrations/00002_post_schema.sql#L114) `story_interactions` · [00003_chat_schema.sql:88](../backend/migrations/00003_chat_schema.sql#L88) `attachments` · [media_moderator.py:12](../legacy_docs/legacy_ai/media_moderator.py#L12) `_save_media_result` · [chat_repo.go:273](../backend/services/chat/internal/repository/chat_repo.go#L273) `CreateMessage` · [00003_chat_schema.sql:105](../backend/migrations/00003_chat_schema.sql#L105) `calls` · [00002_post_schema.sql:125](../backend/migrations/00002_post_schema.sql#L125) `media_moderation_results` · [00002_post_schema.sql:30](../backend/migrations/00002_post_schema.sql#L30) `videos` · [00002_post_schema.sql:42](../backend/migrations/00002_post_schema.sql#L42) `images`

### Hợp đồng giữa frontend và backend

<a id="nv63"></a>

#### NV63 · Chuyển từ feed sang đề xuất và kết thúc phân trang

**M20, M21 · PARTIAL · Vừa**

- **Hiện tại.** Feed có has_more từ server. Đề xuất có nhánh suy tiếp từ số phần tử. Web đăng ký stream nhưng adapter đọc feed HTTP một lần. Chưa có client gốc để so hành vi realtime.
- **Mong muốn.** Chốt contract hết trang và cập nhật feed theo từng nền tảng. Trang cuối đủ limit cần có kết quả xác định.
- **Phụ thuộc.** Flutter BLoC/StreamBuilder, GoApiClient, Post.
- **Kiểm chứng.** Tạo tập 0, limit và limit+1 bài rồi chuyển feed → đề xuất. Theo dõi số request, trùng ID, kết quả sau tạo bài ở máy khác.
- **Vị trí.** [feed_bloc.dart:169](../frontend/mobile_app/lib/feed/bloc/feed_bloc.dart#L169) `_onFeedRecommendedPostsPageRequested` · [post_service.go:69](../backend/services/post/internal/service/post_service.go#L69) `ListFeed` · [post_service.go:217](../backend/services/post/internal/service/post_service.go#L217) `ListRecommendedPosts` · [go_api_client.dart:380](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L380) `getFeedPage` · [feed_page.dart:77](../frontend/web_app/lib/src/feed/view/feed_page.dart#L77) `build` · [go_database_client.dart:519](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L519) `watchFeedPosts`

<a id="nv64"></a>

#### NV64 · Ẩn bài và chặn tác giả từ menu

**M20 · PARTIAL · Vừa**

- **Hiện tại.** Có mục menu nhưng callback rỗng. Admin khóa user ở phạm vi toàn hệ thống. Thiếu màn hình cũ để khẳng định tính năng cá nhân đã phát hành.
- **Mong muốn.** Một lựa chọn đang hiển thị phải có tác động rõ ràng. Xác nhận sản phẩm có hỗ trợ ẩn bài hoặc chặn riêng giữa hai user hay không.
- **Phụ thuộc.** Mobile PostHeader, feed, quan hệ theo viewer.
- **Kiểm chứng.** Kích hoạt từng lựa chọn trên fixture A/B. Mở lại feed và xem từ người thứ ba, so preference/quan hệ với hành vi UI.
- **Vị trí.** [post_header.dart:201](../frontend/mobile_app/packages/instagram_blocks_ui/lib/src/post_large/post_header.dart#L201) `build` · [post_header.dart:227](../frontend/mobile_app/packages/instagram_blocks_ui/lib/src/post_large/post_header.dart#L227) `build` · [admin_repo.go:242](../backend/services/admin/internal/repository/admin_repo.go#L242) `SetUserBlocked`

<a id="nv65"></a>

#### NV65 · Đăng ký Web, điều hướng và phiên vừa cấp

**M21 · PARTIAL · Vừa**

- **Hiện tại.** Web thông báo đăng nhập lại sau đăng ký. Adapter lưu token và phát user. Baseline màn hình Web cũ chưa có.
- **Mong muốn.** Điều hướng và hướng dẫn sau đăng ký phải phù hợp với trạng thái phiên thực do Identity cấp.
- **Phụ thuộc.** Web router, Identity, token storage, auth stream.
- **Kiểm chứng.** Đăng ký mới trên Web, kiểm route, token hiện hữu và quyền vào feed trước/sau reload.
- **Vị trí.** [signup_page.dart:33](../frontend/web_app/lib/src/auth/view/signup_page.dart#L33) `_submit` · [signup_page.dart:48](../frontend/web_app/lib/src/auth/view/signup_page.dart#L48) `_submit` · [go_authentication_client.dart:128](../frontend/mobile_app/packages/authentication_client/go_authentication_client/lib/src/go_authentication_client.dart#L128) `signUpWithPassword`

<a id="nv66"></a>

#### NV66 · Quyền hiển thị nút và quyền thực thi thao tác

**M20, M21, M22 · DUPLICATED · Thấp**

- **Hiện tại.** FE kiểm owner/leader/role để hiện nút hoặc điều hướng. BE kiểm lại khi xử lý request. Đây là trùng điều kiện có chủ đích, quyền ghi vẫn ở BE.
- **Mong muốn.** Giữ hai trách nhiệm và thống nhất tập vai trò/điều kiện giữa UI và API.
- **Phụ thuộc.** Flutter, React, middleware RequireAdmin, Chat/Post.
- **Kiểm chứng.** Dùng các fixture vai trò để so menu được hiển thị với quyết định của server, kể cả khi role/membership vừa thay đổi.
- **Vị trí.** [feed_page.dart:387](../frontend/web_app/lib/src/feed/view/feed_page.dart#L387) `_showPostOptions` · [group_details_page.dart:321](../frontend/mobile_app/lib/chats/chat/view/group_details_page.dart#L321) `build` · [post_service.go:247](../backend/services/post/internal/service/post_service.go#L247) `UpdatePost` · [chat_service.go:231](../backend/services/chat/internal/service/chat_service.go#L231) `AddParticipants` · [Login.tsx:43](../frontend/admin_dashboard/src/pages/Login.tsx#L43) · [auth.go:79](../backend/core/middleware/auth.go#L79) `RequireAdmin`

<a id="nv67"></a>

#### NV67 · Chuẩn hóa URL media khi ghi

**M20, M21, M26 · DUPLICATED · Vừa**

- **Hiện tại.** Flutter và Go đều đổi URL của một số origin thành đường dẫn /media. Tập origin không hoàn toàn giống nhau.
- **Mong muốn.** Server quyết định dạng lưu chuẩn. Hai phía phải tương thích với URL đã lưu và URL từ cấu hình origin khác nhau.
- **Phụ thuộc.** Flutter upload, Gateway, Post/AI, mediaOrigin.
- **Kiểm chứng.** Lập bảng URL tương đối, localhost, emulator, origin cấu hình và URL ngoại vi. So kết quả qua từng bộ chuẩn hóa và giá trị ghi DB.
- **Vị trí.** [go_api_client.dart:89](../frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart#L89) `normalizeMediaPath` · [moderation.go:251](../backend/core/moderation/moderation.go#L251) `NormalizeMediaPath`

<a id="nv68"></a>

#### NV68 · Suy kiểu ảnh/video cho từng mục album

**M7, M20, M21, M26 · DUPLICATED · Vừa**

- **Hiện tại.** Cả FE và BE suy media type theo đuôi tệp. Server còn trả một kiểu cho cả post có video, adapter có thể áp kiểu đó cho mọi URL.
- **Mong muốn.** Mỗi mục của album có loại nhất quán xuyên luồng tối ưu ảnh/video, kiểm duyệt và hiển thị.
- **Phụ thuộc.** Post, AI, adapter Flutter, renderer Mobile/Web.
- **Kiểm chứng.** Dùng album ảnh + video đổi thứ tự, có URL thiếu đuôi, so type từng item từ API tới widget hiển thị.
- **Vị trí.** [go_database_client.dart:1280](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1280) `_resolveMediaType` · [go_database_client.dart:1332](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1332) `_extractPostMediaList` · [moderation.go:228](../backend/core/moderation/moderation.go#L228) `DetectMediaType` · [post_service.go:329](../backend/services/post/internal/service/post_service.go#L329) `withPostMediaType`

<a id="nv69"></a>

#### NV69 · Chọn media, tạo thumbnail, biên tập story và lưu draft

**M26 · UNKNOWN · Chưa định mức**

- **Hiện tại.** Picker giới hạn số mục, Mobile nén và tạo thumbnail trước upload. Editor xuất ảnh/draft cục bộ. Chưa có editor bản trước migration để so. Upload và publish là hai thao tác độc lập.
- **Mong muốn.** Giữ các thao tác thiết bị theo yêu cầu đã xác nhận. Chốt xử lý bản nháp và file đã upload nếu publish bị gián đoạn.
- **Phụ thuộc.** Picker, StoriesEditor, file thiết bị, Gateway, Post.
- **Kiểm chứng.** Mở lại draft, thử bài nhiều mục và gián đoạn giữa upload/publish trên dữ liệu thử. So bản cũ nếu lấy được cùng editor.
- **Vị trí.** [gallery_media_picker_controller.dart:102](../frontend/mobile_app/packages/gallery_media_picker/lib/src/presentation/pages/gallery_media_picker_controller.dart#L102) `pickEntity` · [feed_page_controller.dart:56](../frontend/mobile_app/lib/feed/widgets/feed_page_controller.dart#L56) `processPostMedia` · [main_view.dart:180](../frontend/mobile_app/packages/stories_editor/lib/src/presentation/main_view/main_view.dart#L180) `build` · [create_stories_bloc.dart:44](../frontend/mobile_app/lib/stories/bloc/create_stories_bloc.dart#L44) `_onStoryCreateRequested`

<a id="nv70"></a>

#### NV70 · Cache, dữ liệu tạm và trạng thái khi đọc lỗi

**M20, M21 · UNKNOWN · Chưa định mức**

- **Hiện tại.** Khi đọc lỗi, một số nhánh trả user tạm hoặc danh sách rỗng. Số badge và số comment có cập nhật cục bộ. Thiếu contract offline/UI lỗi của bản gốc.
- **Mong muốn.** Xác định khi nào phải phân biệt lỗi tải, danh sách thực sự rỗng và dữ liệu cache. Server quyết định số liệu đã lưu.
- **Phụ thuộc.** Flutter cache, Go API, BLoC/Cubit.
- **Kiểm chứng.** So UI khi API trả danh sách rỗng, gặp lỗi tạm thời và phục hồi. Đối chiếu cache với DB sau reload.
- **Vị trí.** [go_database_client.dart:129](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L129) `_fetchProfileCached` · [go_database_client.dart:210](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L210) `profile` · [go_database_client.dart:327](../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L327) `getSuggestedUsers` · [notifications_cubit.dart:49](../frontend/mobile_app/lib/notifications/cubit/notifications_cubit.dart#L49) `markAsRead`

