# Review M1 · Hạ tầng, cấu hình và kiểm thử tích hợp

## Checkpoint 1 · Phạm vi và nguồn bằng chứng (02/12/2026)

NV57 bao gồm khởi động Gateway/Chat, chuyển tiếp share, read và reaction. NV58 trong M1 chỉ kiểm DB thử sẵn dùng. So sánh catalog Goose/init SQL do M19 chủ trì theo MIGRATION_PLAN. Đã đối chiếu phạm vi với ARCHITECTURE, BUSINESS_LOGIC, MODULE_INVENTORY, FE_BE_RESPONSIBILITY, MIGRATION_PLAN, MIGRATION_TASKS, API_CONTRACT, MIGRATION_PROGRESS và CLEANUP_REPORT. M1-06 ghi N/A và không có danh sách xóa. M1-07 còn thiếu baseline trước migration. Không thể quy thay đổi cho một commit từ bản workspace hiện tại (git rev-parse thất bại tại root).

## Checkpoint 2 · Đường đi của dữ liệu và findings

### M1-R01 · High · M1-01/02/03/05 · Chat, mốc đã đọc

[Handler](../../backend/services/chat/internal/handler/chat_handler.go#L357) truyền cả ID hội thoại và ID tin nhắn vào [UpdateLastRead](../../backend/services/chat/internal/service/chat_service.go#L141). Chỉ alias theo message mới tra hội thoại từ message. Với alias theo conversation, service kiểm thành viên của hội thoại rồi [repository ghi trực tiếp](../../backend/services/chat/internal/repository/chat_repo.go#L403). [FK hiện hành](../../database_schema_complete.sql#L278) chỉ kiểm tin nhắn tồn tại. Một ID tin hợp lệ thuộc hội thoại khác vì vậy có thể trở thành mốc đọc; service phát read_receipt sau khi ghi. [Bộ đếm chưa đọc](../../backend/services/chat/internal/repository/chat_repo.go#L191) lấy thời điểm của chính mốc đó. Đây là lỗi toàn vẹn dữ liệu, chưa có bằng chứng lộ nội dung tin nhắn. SQL gốc cũng mô hình hóa mốc đọc trên participant và kiểm tư cách thành viên ([nguồn](../../legacy_docs/database_schema_master.sql#L44)).

Mong muốn và cách sửa: chỉ cập nhật khi participant và message cùng thuộc hội thoại; kiểm số hàng cập nhật, ánh xạ lỗi theo contract hiện hành và chỉ phát sự kiện sau thành công. Test cần bổ sung: hai hội thoại độc lập trong DB fixture, xác nhận cả hai alias xử lý mốc đúng, trường hợp lệch hội thoại bị từ chối, mốc cũ và số sự kiện không đổi. [Test DB hiện tại](../../backend/services/chat/cmd/server/message_routes_integration_test.go#L75) kiểm alias theo message với một hội thoại. Finding xác lập từ source/DDL.

### M1-R02 · Medium · M1-04/05 · Flutter, cache sau chia sẻ

[SharePost](../../frontend/mobile_app/lib/feed/post/widgets/share_post.dart#L314) tạo Message phía client. [Constructor](../../frontend/mobile_app/packages/shared/lib/src/models/message.dart#L68) tự sinh UUID. [PostBloc](../../frontend/mobile_app/lib/feed/post/bloc/post_bloc.dart#L205) bổ sung ID bài. [GoDatabaseClient.sharePost](../../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L849) lấy conversation_id nhưng ghi đối tượng cục bộ vào cache. [Chat trả message chính thức](../../backend/services/chat/internal/handler/chat_handler.go#L640). Cache vì vậy chứa ID khác ID bản ghi DB. Khi nhận new_message, adapter [loại trùng theo ID](../../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L40), nên cùng lần chia sẻ có thể hiển thị hai bản trước khi tải lại; thao tác trên ID tạm không nhắm đến bản ghi đã lưu.

Mong muốn và cách sửa: dùng message trong response và mapper hiện có, hợp nhất theo ID server khi WS và HTTP đến theo hai thứ tự. Không cần đổi API. Test cần bổ sung: quan sát stream của cùng adapter trước khi gửi, kiểm đúng một bản và ID trùng DB trước khi reload; chạy với WS tới trước/sau HTTP. Lượt E2E cũ chứng minh ghi đúng bài nhưng không chứng minh cache ở client gửi dùng đúng ID.

### M1-R03 · Medium · M1-04/05 · Flutter, lịch sử chat và realtime

[Listener realtime](../../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L40) chèn tin vào cache khi nhận sự kiện. [messagesOf](../../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L1098) đợi HTTP và hydrate xong rồi thay toàn bộ cache bằng snapshot. Tin đến sau thời điểm chụp snapshot nhưng trước phép gán bị mất khỏi cache. Subscriber đầu tiên chỉ bắt đầu nghe broadcast sau khi yield trang đầu. Trình tự này giải thích việc một tin đã tới realtime có thể vắng trên màn hình cho đến khi nạp lại. Bằng chứng là thứ tự các thao tác trong source, chưa đo tần suất thực tế.

Mong muốn và cách sửa: bảo toàn thay đổi đến trong lúc tải trang, hợp nhất theo ID, chuyển từ snapshot sang nghe cập nhật mà không tạo khoảng trống. Test điều khiển thứ tự bằng Completer: giữ response đang chờ, phát tin mới rồi trả snapshot cũ; kiểm subscriber hiện tại và subscriber mở lại đều thấy tin đúng một lần. Lặp với cùng ID xuất hiện ở cả hai nguồn.

### M1-R04 · Medium · M1-03/07/08 · Bằng chứng tương thích

[Tiêu chí M1-03](../MIGRATION_TASKS.md#L24) yêu cầu so kết quả với client cũ. [Test contract](../../frontend/mobile_app/test/integration/m1_gateway_contract_test.dart#L255) và [biên bản](../API_CONTRACT.md#L378) dùng caller hiện tại. Legacy còn implementation PowerSync/Supabase ([source](../../legacy_docs/legacy_packages/powersync_repository/lib/src/powersync_repository.dart#L7)) và SQL gốc, song không có cặp baseline client/dữ liệu đã xác minh để phát lại cùng ca. Kết luận hoàn thành toàn bộ M1-03 vượt bằng chứng. Đây là thiếu bằng chứng nghiệm thu. Khôi phục baseline có phiên bản hoặc chốt tiêu chí thay thế với chủ dự án; ghi đầu vào, actor, response, trạng thái dữ liệu và khác biệt được duyệt cho share/read/reaction. Giữ M1-07 mở.

## Checkpoint 3 · Kiểm thử độc lập và kết luận

| Kiểm tra ngày 02/12/2026 | Kết quả |
|---|---|
| Gateway, go test ./... -count=1 -v, go vet ./..., go build ./... | Đạt. TestPostRoutesProxy có 7 ca, gồm share qua HTTP kiểm body/query/JWT, chặn khi thiếu JWT, phân biệt method và route Post lân cận. Upstream là HTTP test server. |
| Chat, cùng ba lệnh Go | Đạt 7 ca middleware/validation của TestMessageRoutes. TestMessageRoutesPostgres báo SKIP vì thiếu DSN của DB thử. Vet và build thành công. |
| Flutter test --no-pub trên test/integration/m1_gateway_contract_test.dart và test/app/view/app_test.dart | 2 đạt (menu hẹp, App renders Scaffold), 3 skip theo biến fixture. Lệnh trả 0. Docker Desktop đã nhận lệnh start nhưng Linux engine pipe vẫn chưa sẵn sàng khi kiểm lại. Không có lượt E2E mới với DB. |
| Log lưu từ 01/12 | Đọc lại select-m1-screen-test.log trong thư mục tạm, kết thúc +5 All tests passed. Đây là bằng chứng trước review. Các ca đó không kiểm R01–R03. |

**Rà theo tầng.** Gateway giữ phần lựa chọn upstream và JWT; Chat quyết định quyền và ghi DB; Flutter sử dụng repository/BLoC cho tác vụ màn hình. R01 liên quan kiểm tra ngữ cảnh của bản ghi, R02/R03 thuộc mapping và thứ tự cập nhật ở client. Có bằng chứng 401 và validation UUID trong lượt chạy mới. Ca 403 với tài khoản ngoài hội thoại có trong suite fixture. Dữ liệu kiểm thử hiện có không đo tải. Hydrate trang tin thực hiện tuần tự theo post ID chưa có trong cache (go_database_client.dart dòng 1163); chưa có ngưỡng latency để kết luận regression hiệu năng. Caption phụ có lỗi gửi bị bỏ qua (chat_service.go dòng 355), thuộc NV36/M12 đã theo dõi; cần test lỗi một phần tại M12. Mốc đã đọc phía người gửi thuộc M13; R01 ở đây liên quan việc ghi DB. Không tìm thấy yêu cầu đổi schema hay kiến trúc cho ba lỗi triển khai.

**Git, cleanup và rollback.** Workspace không cung cấp checkout Git của code đang review để so diff, xác định tác giả hoặc gán lỗi cho commit. Review đối chiếu trạng thái source hiện tại; không xác nhận lỗi xuất hiện lần đầu ở migration. M1-06 N/A được giữ theo danh sách rỗng và các caller đang hoạt động. Không có patch cleanup để rollback. Kế hoạch rollback stack cần image/cấu hình tương ứng và bản sao volume; chưa thực hành restore hoặc đối chiếu UI với client cũ. Chỉ kiểm tra lại menu hẹp trong lượt này.

**Kết luận: FAIL.** R01 là lỗi toàn vẹn dữ liệu đủ chặn nghiệm thu. M1-01 đến M1-05 cần xử lý theo từng finding, M1-07 thiếu baseline, M1-08 cần tái duyệt sau các task M1-F01–F04. Đây là review sớm theo yêu cầu, chưa có xác nhận phát hành bởi người khác tác giả. Không mở dependency M19/M2 dựa trên báo cáo này.

## Checkpoint 4 · M1-F04 · Đối chiếu bằng chứng trước migration, 03/12/2026

**Nguồn tìm được.** Thư mục F:/DoAnTotNghiep - Copy/flutter_instagram_clone có source Flutter, bootstrap.dart dòng 62 khởi tạo PowerSyncRepository và build/app/outputs/flutter-apk/app-development-debug.apk. Android aapt đọc được application ID com.gambley1.flutter_instagram_clone.dev, versionName 1.0.0, versionCode 1. SHA-256 APK là 2A142FAF9BC370B196B251C67D34296A658CBD4B90568F201FA34290421065F4. SHA-256 của packages/database_client/lib/src/database_client.dart là 8F41E7674C3715CF3BA7BDC7A151F236AA43D2D04E20F73C6060DF0AF48F388F. Thư mục thiếu Git metadata. Chưa có build manifest gắn APK với source hay xác nhận đây là bản dùng để nghiệm thu. F:/DoAn/flutter_social_media cũng chứa APK dev/prod debug, nên cần nhận diện đúng phiên bản.

| Luồng | Client ứng viên và phép kiểm tra | Go/Flutter hiện tại, ý nghĩa nghiệm thu |
|---|---|---|
| Share | database_client.dart dòng 1024: nếu bài không có trong local DB thì return; nếu tìm thấy hội thoại chung thì lấy dòng đầu. Trích trực tiếp SELECT này và chạy sqlite3 :memory: với Alice/Bob chỉ cùng một nhóm ba người; kết quả group-only. | ChatService.SharePost kiểm tra post và gọi CreateConversation kiểu one-on-one; chat_repo.go dòng 111 lọc type. Có khác biệt thực tế ở quy tắc chọn nơi gửi và xử lý bài không có. Theo dõi NV36/M12; giữ quy tắc giới hạn người nhận hiện tại trong lúc chờ quyết định. |
| Read | ChatMessageSeen ở lib/chats/chat/bloc/chat_bloc.dart dòng 184 gọi readMessage; database_client.dart dòng 1382 cập nhật messages.is_read theo message ID. Chạy câu UPDATE trích từ source với hai tin ban đầu 0, kết quả m1=1 và m2=0. | Backend mới ghi participants.last_read_message_id theo từng người. Ý nghĩa lưu trữ khác nhau; muốn kết luận tương thích UI cần phát lại và so dấu đã xem với nhiều người tham gia (NV38/M13). |
| Reaction | Chưa xác định được đường gọi thêm/xóa reaction trong source chat và database_client của bản sao. SQL legacy trong workspace có bảng message_reactions. | Có bằng chứng runtime thêm/xóa ở client mới. Sự tồn tại của bảng chưa chứng minh bản APK ứng viên hỗ trợ thao tác đó. Cần kiểm hành vi của đúng bản gốc hoặc thống nhất kỳ vọng. |

Các kết quả SQLite chỉ dùng dữ liệu tự tạo trong bộ nhớ. Rà workspace và hai thư mục dự án tìm được chưa thấy snapshot nghiệp vụ trước migration có nguồn gốc kiểm chứng được. Chưa chạy APK cũ với backend/dữ liệu gốc. Không dùng credential cũ hoặc truy cập dịch vụ Supabase từ bản sao. Kết quả Go/Flutter 11/11 ngày 02/12 thuộc client hiện tại. M1-F04 và M1-07 còn mở; M1-08 chưa đủ điều kiện tái duyệt.

### Bổ sung ngày 03/12 · Đối chiếu trực tiếp APK do người dùng build

Đã mở assets/flutter_assets/kernel_blob.bin trong APK dev của thư mục bản sao ở checkpoint 4. Sau khi chuẩn hóa CRLF thành LF, cả truy vấn SELECT tìm hội thoại chung (171 ký tự) và UPDATE gắn cờ is_read theo message ID (48 ký tự) trích từ source đều có mặt nguyên văn trong kernel. Đây là bằng chứng liên hệ trực tiếp cho hai đoạn SQL; phiên bản phát hành và dữ liệu người dùng cũ vẫn chưa được xác nhận.

Đã phát lại SELECT bằng sqlite3 :memory: với Alice/Bob/Carol cùng nhóm, rồi thêm một hội thoại riêng Alice/Bob. Lần đầu trả một dòng group; lần hai trả group rồi direct trong fixture này. Source sharePost lấy conversation.first; câu SQL không có ORDER BY nên thứ tự trả về không được bảo đảm trong dữ liệu khác. Theo dõi khác biệt ở NV36/M12. Dữ liệu tự tạo chỉ phục vụ kiểm tra hành vi. Chưa có quyết định dùng nó thay tiêu chí đối soát lịch sử của M1-F04.

## Checkpoint 5 · M1-F04 · Kết quả nghiệm thu hành vi trên fixture (03/12/2026)

Theo phản hồi tiếp tục cho phương án dùng fixture, phạm vi là tái tạo actor, thao tác và trạng thái để so hành vi M1. Các kết quả sau không xác nhận tính toàn vẹn của dữ liệu từng tồn tại ở môi trường cũ.

| Thao tác | PowerSync trên fixture SQLite | Chat trên fixture PostgreSQL 16.6 | Xử lý tiếp |
|---|---|---|---|
| Alice chọn chia sẻ cho Bob khi cả hai cùng nhóm với Carol | SELECT trích từ sharePost, đã đối chiếu kernel APK, trả về group. Source dùng dòng đầu. | POST share thành công; test kiểm hội thoại đích one-on-one có đúng Alice/Bob, đúng shared_post_id và nhóm có 0 tin. | Khác biệt phạm vi người nhận đã xác nhận. M12/NV36 giữ ca regression này khi xử lý nghiệp vụ chia sẻ. |
| Đọc tin rồi kiểm trạng thái | UPDATE từ readMessage cho kết quả m1=1, m2=0. | Hai alias đọc thành công với đúng hội thoại; yêu cầu sai bị từ chối, mốc participant giữ nguyên và không phát receipt. | Đối chiếu giao diện dấu đã xem giữa các thành viên ở M13/NV38. |
| Thêm/xóa reaction | Khả năng thao tác của APK cũ vẫn UNKNOWN; chưa có lượt chạy giao diện cũ. | TestMessageRoutesPostgres xác nhận giá trị emoji và số hàng sau xóa. | Đạt kiểm định tuyến NV57 của M1; chưa kết luận parity UI legacy. |

Kiểm thử bổ sung vào backend/services/chat/cmd/server/message_routes_integration_test.go. Lệnh go test ./... -count=1 -v, go vet ./... và go build ./... đều đạt trong Chat. Đã dừng PostgreSQL thử. Bằng chứng Flutter 11/11 và E2E qua Gateway nằm ở checkpoint M1-F03 ngày 02/12. Lượt F04 thực thi câu SQL cũ và API Go qua test router, chưa chạy lại ứng dụng cũ trên thiết bị.

F04 đóng theo tiêu chí thay thế. M1-07 đã đối chiếu trên fixture. M1-08 chờ reviewer độc lập tái duyệt R01–R04 trước khi mở dependency.

## Checkpoint 6 · 03/12/2026 · M1-08 tái kiểm kỹ thuật · FAIL

R01: TestMessageRoutesPostgres đạt với DB thật, gồm kiểm quyền, mốc đọc, receipt, reaction và share. TestPostRoutesProxy đạt ở Gateway. DB thử đã dừng. R02: hai test thứ tự HTTP/WS đạt. R03: ba test nạp lịch sử/cache hiện có đạt. R04: kết luận fixture ở checkpoint 5 vẫn có hiệu lực trong phạm vi được chấp nhận. Chưa chạy lại toàn bộ E2E hoặc thực hành rollback trong lượt này. Đây là tái kiểm của cùng phiên làm việc có tham gia sửa mã; chưa có chữ ký độc lập của người khác tác giả.

### M1-R05 · Medium · M1-04/05/07/08 · Flutter Chat, tin chia sẻ đã xóa xuất hiện lại

**Vị trí.** [GoDatabaseClient._initWebSocketListener](../../frontend/mobile_app/packages/database_client/lib/src/go_database_client.dart#L35) đợi tải preview trước khi gọi _cacheReceivedMessage (dòng 39). Nhánh message_deleted (dòng 53) chạy trong lúc Future này còn chờ. Kết quả cũ vẫn có thể thêm tin vào cache sau khi nhánh xóa hoàn tất.

**Bằng chứng thực thi.** Ca Flutter tạm dùng adapter production, một hội thoại có cache rỗng và stream sự kiện đồng bộ. Phát new_message cho một post_share ID m; kiểm getPost đã được gọi, giữ Future chưa trả; phát message_deleted cùng ID, sau đó cho Future trả lỗi preview. Đọc phần tử đầu của messagesOf trên cùng adapter trước reload. Matcher mong danh sách rỗng; thực tế nhận [m]. Lệnh chạy 5 ca cũ và ca mới kết thúc với 5 đạt, 1 lỗi. Ca thử chỉ chứng minh cache phía client; chưa quan sát thay đổi trái phép trong DB.

**Mong muốn và ảnh hưởng.** Khi đã nhận xóa, kết quả tải preview cũ phải bị bỏ qua. Mở hội thoại lại có thể thấy tin vừa xóa trong cache. **Phương án sửa:** vô hiệu hóa công việc tải preview đang chờ theo conversation/message ID khi nhận xóa; kiểm lại trước khi ghi cache hoặc phát callback. Áp cùng quy tắc cho các đường ghi chia sẻ bất đồng bộ liên quan. **Nghiệm thu M1-F05:** thêm regression thường trực cho thứ tự sự kiện trên với preview thành công và thất bại, kiểm stream/cache khi mở lại và callback; chạy lại F02/F03 và E2E. Không thay đổi schema hoặc API.

### Theo dõi M1-R05 sau sửa · 03/12/2026

M1-F05 đã có bản sửa và ba test thường trực. Regression và E2E đạt ở [checkpoint M1-F05](../MIGRATION_PROGRESS.md). Đây là bằng chứng phía triển khai để reviewer tái duyệt; kết luận review độc lập sau sửa còn chờ.

## Checkpoint 7 · 03/12/2026 · Tái duyệt độc lập sau F05 · PASS_WITH_NOTES

Reviewer là một agent riêng, nhận ngữ cảnh mới, không tham gia triển khai F01–F05. Reviewer đã đối chiếu source, tiêu chí M1-08 và tự chạy hai file share_post_cache_test.dart, message_history_cache_test.dart. Kết quả 8/8 đạt, 0 skip. Đây là phán quyết kỹ thuật độc lập cho phạm vi M1 trên fixture đã thống nhất.

| Finding | Kết luận |
|---|---|
| R01 · Ràng buộc mốc đọc | SQL kiểm participant, message và conversation trong cùng phép ghi. Service chỉ phát receipt sau khi ghi thành công. Regression PostgreSQL xác nhận giá trị DB và sự kiện. |
| R02 · ID share | Hai thứ tự HTTP/WS đạt test độc lập. |
| R03 · Snapshot và realtime | Ba ca độc lập đạt, gồm GET lỗi và page có/không trùng ID realtime. |
| R04 · Baseline | Đã đối chiếu fixture theo tiêu chí thay thế được chấp nhận. Không xác nhận dữ liệu lịch sử hoặc UI reaction của APK cũ. |
| R05 · Preview sau khi xóa | Reviewer xác nhận kiểm cặp ID trước ghi cache/callback/inbox và giải phóng trạng thái pending. Ba regression độc lập đạt cho xóa trước phản hồi HTTP và khi preview thành công hoặc lỗi. |

Đối chứng trong cùng lượt: build lại bốn tiến trình Go từ source; Gateway health trả healthy. Chat và Gateway đạt go test -count=1 ./... và go vet ./...; Chat dùng PostgreSQL 16.6. Suite Flutter M1 qua fixture chạy 14/14, không skip. Các tiến trình fixture đã dừng. Hai số 8/8 và 14/14 có ca trùng nhau.

Ghi chú vận hành: kế hoạch rollback dùng artifact ứng dụng, image/config và bản sao volume tương ứng. Chưa diễn tập restore hoặc xác nhận đầy đủ artifact lịch sử. Khác biệt về người nhận share và dấu đã xem tiếp tục theo NV36/M12 và NV38/M13. M1-06 vẫn N/A. M1-08 đạt; không có finding cản trở phạm vi M1. Phán quyết này thay kết luận FAIL của các checkpoint trước.
