# Kế hoạch hoàn thiện migration

Ngày 29/11/2026. Phạm vi gồm 26 module và 70 mục NV. Bước này lập kế hoạch. Các task triển khai, chạy thử và duyệt độc lập đều đang chờ. Checkpoint phân loại trên đĩa đã đến M26. Workspace không có ANALYSIS_PROGRESS.md.

**Cách triển khai.** Triển khai theo các module bên dưới. P0 xử lý điều kiện chạy hoặc tính đúng của phiên và quyền, P1 xử lý nghiệp vụ chính, P2 xử lý tương thích, dữ liệu phụ hoặc phạm vi còn mở. Phụ thuộc đứng trước độ ưu tiên. Với dependency có tính tùy chọn, một quyết định giữ hành vi hiện tại kèm bằng chứng đủ để đóng nhánh. M1 kiểm khả năng dựng router trên DB thử trước. M2 sở hữu cấu hình proxy, M11 sở hữu nhóm route Chat.

**Điều kiện phê duyệt.** Lưu bộ mẫu hành vi hiện tại trên cùng dữ liệu thử, gồm quyền, thứ tự, lỗi, kết quả ghi, ảnh màn hình và luồng điều hướng. Mọi thay đổi quan sát được về UI/UX hoặc nghiệp vụ phải có quyết định sản phẩm. Mọi thay đổi schema, API hoặc kiến trúc cần ghi chủ thể duyệt, phiên bản, tác động tương thích, kế hoạch chuyển đổi và phục hồi trước khi triển khai. Nếu thiếu phê duyệt, chỉ làm phần kiểm chứng và duy trì hợp đồng hiện hữu. Các khả năng gốc đã bị bỏ như Remote Config và FCM chỉ trở thành phạm vi triển khai khi có quyết định.

| Nhãn bước phân loại | Hành động |
|---|---|
| KEEP_FE / KEEP_BE | Giữ đúng tầng. Chạy ca bảo toàn tại entry thật và ghi bằng chứng. |
| KEEP_BOTH | Giữ phản hồi nhanh ở FE và điều kiện thực thi ở BE. So hai phía trên cùng fixture. |
| MOVE_TO_BE | Đặc tả trạng thái bền vững, triển khai và thử BE trước khi chuyển client. |
| COMPLETE_BE | Hoàn chỉnh nhánh thiếu sau khi đã chốt ngữ nghĩa. |
| REPLACE_WITH_API | Chuyển caller sau khi endpoint, DTO, quyền và lỗi đã được kiểm chứng. |
| REMOVE_DUPLICATE | Xác minh hai đường cho cùng kết quả và mọi caller đã chuyển rồi mới bỏ nhánh dư. |
| REMOVE_DEAD_CODE | Hiện có 0 mục được chứng minh đủ. Chỉ lập thay đổi xóa sau khi kiểm cả consumer ngoài repo và có phương án phục hồi. |
| NEED_REVIEW | Thu bằng chứng hoặc quyết định phạm vi. Có thể đóng bằng quyết định giữ nguyên có lý do. |

[Danh mục task](MIGRATION_TASKS.md) · [Hợp đồng API](API_CONTRACT.md) · [Checkpoint](MIGRATION_PROGRESS.md)

## Thứ tự triển khai và tác động dữ liệu

### Lịch theo phụ thuộc và mức rủi ro

Mức rủi ro xét hậu quả nếu triển khai sai, gồm mất dữ liệu, thay đổi quyền, gián đoạn nhiều dịch vụ hoặc sai kết quả liên thiết bị. Mức ưu tiên xét thứ tự cần giao trong phạm vi đã duyệt. Module có rủi ro cao và ưu tiên P2 cần xác minh phạm vi trước khi đầu tư triển khai.

| Đợt | Module | Trước đó | Ưu tiên | Rủi ro | Đầu ra chính |
|---:|---|---|---|---|---|
| 1 | [M1](#m1) | — | P0 | Cao | Khởi động stack thử, ghi phiên bản và hợp đồng đang dùng |
| 2 | [M19](#m19) | M1 | P0 | Cao | Chốt schema và quyền hiệu lực |
| 3 | [M3](#m3) | M1, M19 | P0 | Cao | Giữ cơ chế pool, JWT và mã lỗi dùng chung |
| 4 | [M2](#m2) | M1, M3 | P0 | Cao | Tách xung đột đăng ký trong router, giữ nguyên URL công khai |
| 5 | [M4](#m4) | M2, M3, M19 | P0 | Cao | Giữ phiên hiện có, chốt yêu cầu phục hồi và provider |
| 6 | [M5](#m5) | M4, M19 | P1 | Cao | Chốt quyền chủ và giới hạn username với hai form |
| 7 | [M6](#m6) | M2, M4 | P1 | Cao | Giữ upload và kiểm vòng đời tham chiếu |
| 8 | [M18](#m18) | M1 | P2 | Vừa | Xác định nguồn metric của model phục vụ |
| 9 | [M17](#m17) | M3, M6, M18 | P1 | Cao | Chốt policy AI với fixture cố định trước thay đổi visibility |
| 10 | [M7](#m7) | M5, M6, M17 | P1 | Cao | Giữ thứ tự feed và quyền chủ, bổ sung kiểu từng media nếu được duyệt |
| 11 | [M8](#m8) | M7, M17 | P1 | Vừa | Chốt parent, quyền sửa và thứ tự replies |
| 12 | [M9](#m9) | M4, M7, M8 | P1 | Vừa | Phân biệt ID bài và ID bình luận khi like |
| 13 | [M10](#m10) | M5, M6, M17 | P1 | Cao | Giữ archive của chủ, xác định semantics cho viewer |
| 14 | [M11](#m11) | M2, M4, M5 | P0 | Cao | Khớp type chat và xử lý leader trên hai đường rời nhóm |
| 15 | [M12](#m12) | M6, M7, M11 | P1 | Cao | Xác nhận ID tin, từng người nhận và lời nhắn phụ |
| 16 | [M13](#m13) | M11, M12 | P1 | Cao | Đồng bộ socket và mốc đọc ở hai client |
| 17 | [M14](#m14) | M5, M8, M9 | P2 | Vừa | Kiểm inbox và vòng đời token nếu giữ push |
| 18 | [M15](#m15) | M4, M7, M8, M10, M17 | P1 | Cao | Đối soát report từ AI, resolve và audit |
| 19 | [M16](#m16) | M15, M17, M18 | P2 | Vừa | Chốt định nghĩa chỉ số và số đếm batch |
| 20 | [M23](#m23) | M4 | P2 | Cao | Chốt phạm vi offline, config và kho lưu phiên |
| 21 | [M24](#m24) | M10, M12, M17, M19 | P2 | Cao | Tìm owner và consumer của bảng/worker chưa nối |
| 22 | [M25](#m25) | M11, M12, M13, M19 | P2 | Cao | Tách signaling khỏi media và thi hành expiry trên server nếu được duyệt |
| 23 | [M26](#m26) | M6, M7, M10 | P2 | Vừa | Giữ picker, nén, draft và editor trên thiết bị |
| 24 | [M20](#m20) | M7, M8, M9, M10, M12, M13, M14, M23, M25, M26 | P1 | Cao | Nối Flutter Mobile với các contract được duyệt, giữ navigation và tương tác |
| 25 | [M21](#m21) | M5, M7, M10, M11, M12, M13, M25, M26 | P1 | Vừa | Kiểm phiên Web, reload và album hỗn hợp |
| 26 | [M22](#m22) | M4, M15, M16 | P2 | Vừa | Đối chiếu quyền và số liệu React Admin với API |

**Cách đóng phụ thuộc.** M1 chịu trách nhiệm kiểm tra hai router có khởi động được hay không. Nếu xác nhận lỗi NV57, nhóm Gateway và Chat xử lý đúng cặp route trong phạm vi M1-01, giữ URL và kiểm tra lại trước M1-08. Các đợt M2 và M11 sau đó tái sử dụng bằng chứng khởi động. NV58 ở M1 chỉ cần DB thử sẵn dùng. M19 mới chịu trách nhiệm so catalog và dữ liệu. Các module backend kiểm end-to-end bằng bản client đang phát hành, hoặc bằng caller nội bộ thật đối với job. Việc chuyển bản Mobile, Web và Dashboard đồng loạt nằm ở M20–M22.

**Tiêu chí giữ hành vi.** Nếu cần một màn hình, thao tác, quyền truy cập hay kết quả hiển thị mới để khôi phục hành vi legacy, task dừng ở xác nhận phạm vi cho tới khi có phê duyệt riêng. Khi hai nguồn SQL cũ khác nhau, giữ quyền hiện tại và yêu cầu policy có hiệu lực của bản cần so. Với chức năng mới chỉ có trong proposal, biên bản giữ nguyên phạm vi hiện tại cũng là kết quả hợp lệ.

<a id="m1"></a>

## M1 · Hạ tầng, cấu hình và kiểm thử tích hợp

**P0 · Đợt 1/26.** Khởi động stack thử, ghi phiên bản và hợp đồng đang dùng. Phụ thuộc Bộ tài liệu đã đối chiếu và fixture tách biệt.

- **Ranh giới và rủi ro.** Compose, Makefile và test_e2e.py thuộc tầng triển khai/kiểm thử. Flutter chỉ cần base URL. Khởi tạo sai schema/volume làm kết quả test thiếu tin cậy.
- **Database.** So init SQL với Goose trên hai DB thử độc lập, lưu catalog và số hàng trước mọi đề xuất DDL.
- **Rollback.** Quay về image và cấu hình Compose trước đợt, dùng lại volume đã sao lưu.
- **Phạm vi nghiệm thu.** [NV57](FE_BE_RESPONSIBILITY.md#nv57), [NV58](FE_BE_RESPONSIBILITY.md#nv58). [Task](MIGRATION_TASKS.md#m1) · [API](API_CONTRACT.md#m1)

<a id="m19"></a>

## M19 · PostgreSQL, migration và chính sách cũ

**P0 · Đợt 2/26.** Chốt schema và quyền hiệu lực. Phụ thuộc M1-08.

- **Ranh giới và rủi ro.** PostgreSQL giữ FK, unique và transaction. Go kiểm actor trước ghi. DDL khai báo có thể khác schema đang áp dụng.
- **Database.** Đối chiếu 23 bảng, FK, trigger và quyền tại deployment. Xin bản dump cấu trúc đã ẩn thông tin nhạy cảm.
- **Rollback.** Phục hồi bản sao sang DB riêng rồi đối soát trước khi đổi kết nối.
- **Phạm vi nghiệm thu.** [NV58](FE_BE_RESPONSIBILITY.md#nv58), [NV59](FE_BE_RESPONSIBILITY.md#nv59), [NV62](FE_BE_RESPONSIBILITY.md#nv62). [Task](MIGRATION_TASKS.md#m19) · [API](API_CONTRACT.md#m19)

<a id="m3"></a>

## M3 · Thư viện Go dùng chung

**P0 · Đợt 3/26.** Giữ cơ chế pool, JWT và mã lỗi dùng chung. Phụ thuộc M1-08, M19-08.

- **Ranh giới và rủi ro.** core/config, middleware và moderation cung cấp cơ chế chung cho service Go. Thay helper chung ảnh hưởng mọi service nhập core.
- **Database.** Không cần DDL cho kiểm tra caller của NewDBPool.
- **Rollback.** Ghim lại phiên bản core cùng các service đã build tương thích.
- **Phạm vi nghiệm thu.** [NV59](FE_BE_RESPONSIBILITY.md#nv59), [NV60](FE_BE_RESPONSIBILITY.md#nv60). [Task](MIGRATION_TASKS.md#m3) · [API](API_CONTRACT.md#m3)

<a id="m2"></a>

## M2 · Gateway, định tuyến và giới hạn tần suất

**P0 · Đợt 4/26.** Tách xung đột đăng ký trong router, giữ nguyên URL công khai. Phụ thuộc M1-08, M3-08.

- **Ranh giới và rủi ro.** Gateway chịu reverse proxy, giới hạn tần suất, nhận upload và định tuyến WS. Sai định tuyến có thể chặn nhiều dịch vụ cùng lúc.
- **Database.** Không cần DDL cho định tuyến.
- **Rollback.** Khôi phục cấu hình proxy đã xác nhận khởi động và chuyển traffic về bản hoạt động.
- **Phạm vi nghiệm thu.** [NV57](FE_BE_RESPONSIBILITY.md#nv57), [NV59](FE_BE_RESPONSIBILITY.md#nv59). [Task](MIGRATION_TASKS.md#m2) · [API](API_CONTRACT.md#m2)

<a id="m4"></a>

## M4 · Phiên, tài khoản và xác thực

**P0 · Đợt 5/26.** Giữ phiên hiện có, chốt yêu cầu phục hồi và provider. Phụ thuộc M2-08, M3-08, M19-08.

- **Ranh giới và rủi ro.** Flutter quản form và token storage, Identity xác thực credential, cấp và thu hồi phiên. Có thể làm mất phiên hiện hữu hoặc liên kết sai danh tính.
- **Database.** refresh_tokens đã có. Nếu chấp nhận OTP/provider, thiết kế nơi lưu challenge có hạn và liên kết danh tính trước khi xin duyệt.
- **Rollback.** Ngừng phát challenge mới, giữ đường đăng nhập hiện có và các token đã cấp hợp lệ.
- **Phạm vi nghiệm thu.** [NV05](FE_BE_RESPONSIBILITY.md#nv05), [NV06](FE_BE_RESPONSIBILITY.md#nv06), [NV07](FE_BE_RESPONSIBILITY.md#nv07), [NV08](FE_BE_RESPONSIBILITY.md#nv08), [NV09](FE_BE_RESPONSIBILITY.md#nv09). [Task](MIGRATION_TASKS.md#m4) · [API](API_CONTRACT.md#m4)

<a id="m5"></a>

## M5 · Hồ sơ, tìm người và quan hệ theo dõi

**P1 · Đợt 6/26.** Chốt quyền chủ và giới hạn username với hai form. Phụ thuộc M4-08, M19-08.

- **Ranh giới và rủi ro.** Flutter hiển thị hồ sơ và theo dõi, Identity quyết định quyền và quan hệ. Mở rộng quyền hoặc làm đổi tập hồ sơ hiển thị.
- **Database.** Kiểm username cũ vượt giới hạn đề xuất, unique và FK trước khi cân nhắc đổi constraint hoặc xóa hồ sơ.
- **Rollback.** Quay về validator đã duyệt và API profile trước đợt. Không xóa profile/dữ liệu để rollback.
- **Phạm vi nghiệm thu.** [NV10](FE_BE_RESPONSIBILITY.md#nv10), [NV11](FE_BE_RESPONSIBILITY.md#nv11), [NV12](FE_BE_RESPONSIBILITY.md#nv12), [NV13](FE_BE_RESPONSIBILITY.md#nv13), [NV14](FE_BE_RESPONSIBILITY.md#nv14), [NV15](FE_BE_RESPONSIBILITY.md#nv15). [Task](MIGRATION_TASKS.md#m5) · [API](API_CONTRACT.md#m5)

<a id="m6"></a>

## M6 · Tệp tải lên, phân phối và dọn media

**P1 · Đợt 7/26.** Giữ upload và kiểm vòng đời tham chiếu. Phụ thuộc M2-08, M4-08.

- **Ranh giới và rủi ro.** Flutter chọn và tải tệp. Gateway kiểm file, Post/Admin quản tham chiếu và dọn tệp. URL cũ và tệp còn được nhiều đối tượng tham chiếu.
- **Database.** Dùng URL hiện có, chốt yêu cầu images/videos trước mọi thay đổi metadata.
- **Rollback.** Khôi phục reader URL cũ và giữ file còn được tham chiếu.
- **Phạm vi nghiệm thu.** [NV16](FE_BE_RESPONSIBILITY.md#nv16). [Task](MIGRATION_TASKS.md#m6) · [API](API_CONTRACT.md#m6)

<a id="m18"></a>

## M18 · Huấn luyện mô hình văn bản

**P2 · Đợt 8/26.** Xác định nguồn metric của model phục vụ. Phụ thuộc M1-08.

- **Ranh giới và rủi ro.** Pipeline Python fit và đánh giá model. Go chỉ tích hợp dịch vụ inference. Metrics có thể thuộc model khác bản đang chạy.
- **Database.** Không cần DDL, gắn artifact model và metrics theo cùng run nếu được duyệt.
- **Rollback.** Khôi phục cặp model và bộ metrics đã đối soát.
- **Phạm vi nghiệm thu.** [NV56](FE_BE_RESPONSIBILITY.md#nv56). [Task](MIGRATION_TASKS.md#m18) · [API](API_CONTRACT.md#m18)

<a id="m17"></a>

## M17 · Kiểm duyệt văn bản, ảnh và video

**P1 · Đợt 9/26.** Chốt policy AI với fixture cố định trước thay đổi visibility. Phụ thuộc M3-08, M6-08, M18-08.

- **Ranh giới và rủi ro.** Go điều phối kiểm duyệt, Python chạy model, Flutter hiển thị kết quả. Chính sách fallback có thể thay đổi visibility của nội dung.
- **Database.** Đã có media_moderation_results với khóa target/URL. Chốt retention và writer trước khi ghi.
- **Rollback.** Dừng writer/retry mới, phục hồi chính sách và model trước đợt, lưu kết quả đã chấm để đối soát.
- **Phạm vi nghiệm thu.** [NV45](FE_BE_RESPONSIBILITY.md#nv45), [NV49](FE_BE_RESPONSIBILITY.md#nv49), [NV51](FE_BE_RESPONSIBILITY.md#nv51), [NV52](FE_BE_RESPONSIBILITY.md#nv52), [NV53](FE_BE_RESPONSIBILITY.md#nv53), [NV54](FE_BE_RESPONSIBILITY.md#nv54), [NV55](FE_BE_RESPONSIBILITY.md#nv55). [Task](MIGRATION_TASKS.md#m17) · [API](API_CONTRACT.md#m17)

<a id="m7"></a>

## M7 · Bài viết, feed, reels và khám phá

**P1 · Đợt 10/26.** Giữ thứ tự feed và quyền chủ, bổ sung kiểu từng media nếu được duyệt. Phụ thuộc M5-08, M6-08, M17-08.

- **Ranh giới và rủi ro.** Post quyết định quyền đọc/ghi, feed và dữ liệu media chuẩn. Sai kiểu media hoặc phân trang làm mất bài khỏi feed.
- **Database.** Ưu tiên đọc được cả chuỗi URL và JSON media cũ. Chưa cần đổi kiểu cột.
- **Rollback.** Phục hồi serializer/reader cũ, duy trì payload và media cũ.
- **Phạm vi nghiệm thu.** [NV17](FE_BE_RESPONSIBILITY.md#nv17), [NV18](FE_BE_RESPONSIBILITY.md#nv18), [NV19](FE_BE_RESPONSIBILITY.md#nv19), [NV68](FE_BE_RESPONSIBILITY.md#nv68). [Task](MIGRATION_TASKS.md#m7) · [API](API_CONTRACT.md#m7)

<a id="m8"></a>

## M8 · Bình luận và trả lời

**P1 · Đợt 11/26.** Chốt parent, quyền sửa và thứ tự replies. Phụ thuộc M7-08, M17-08.

- **Ranh giới và rủi ro.** Post kiểm parent, quyền, trạng thái kiểm duyệt và ghi comment. Mất liên kết cha hoặc hiển thị reply hai lần.
- **Database.** Tái sử dụng FK comment cha. Đối soát reply ở danh sách gốc trước khi đổi truy vấn.
- **Rollback.** Khôi phục query và mapper trước đợt, giữ quan hệ cha con.
- **Phạm vi nghiệm thu.** [NV23](FE_BE_RESPONSIBILITY.md#nv23), [NV24](FE_BE_RESPONSIBILITY.md#nv24). [Task](MIGRATION_TASKS.md#m8) · [API](API_CONTRACT.md#m8)

<a id="m9"></a>

## M9 · Lượt thích và bài đã lưu

**P1 · Đợt 12/26.** Phân biệt ID bài và ID bình luận khi like. Phụ thuộc M4-08, M7-08, M8-08.

- **Ranh giới và rủi ro.** Post sở hữu các cạnh like/save và số lượng. Flutter giữ trạng thái hiển thị. Retry toggle có thể đảo kết quả hoặc ghi nhầm mục tiêu.
- **Database.** Kiểm constraint cặp user/comment và dữ liệu trùng trong likes trước khi đề xuất unique. Giữ saved_posts.
- **Rollback.** Ngừng gọi đường like comment mới, giữ lịch sử likes đúng đích.
- **Phạm vi nghiệm thu.** [NV20](FE_BE_RESPONSIBILITY.md#nv20), [NV21](FE_BE_RESPONSIBILITY.md#nv21), [NV22](FE_BE_RESPONSIBILITY.md#nv22). [Task](MIGRATION_TASKS.md#m9) · [API](API_CONTRACT.md#m9)

<a id="m10"></a>

## M10 · Stories, người xem và tương tác

**P1 · Đợt 13/26.** Giữ archive của chủ, xác định semantics cho viewer. Phụ thuộc M5-08, M6-08, M17-08.

- **Ranh giới và rủi ro.** Post sở hữu hạn story, archive và lượt xem. Flutter phát media và render viewer. Xóa story hết hạn có thể làm mất archive.
- **Database.** Tái sử dụng stories.expires_at và story_views. Quyết định quyền đọc viewer trước DDL.
- **Rollback.** Khôi phục bộ lọc và adapter, giữ toàn bộ archive cùng lượt xem.
- **Phạm vi nghiệm thu.** [NV25](FE_BE_RESPONSIBILITY.md#nv25), [NV26](FE_BE_RESPONSIBILITY.md#nv26), [NV27](FE_BE_RESPONSIBILITY.md#nv27), [NV28](FE_BE_RESPONSIBILITY.md#nv28), [NV61](FE_BE_RESPONSIBILITY.md#nv61). [Task](MIGRATION_TASKS.md#m10) · [API](API_CONTRACT.md#m10)

<a id="m11"></a>

## M11 · Hội thoại, nhóm và thành viên

**P0 · Đợt 14/26.** Khớp type chat và xử lý leader trên hai đường rời nhóm. Phụ thuộc M2-08, M4-08, M5-08.

- **Ranh giới và rủi ro.** Chat kiểm membership, leader và dữ liệu cuộc trò chuyện. Hai đường rời nhóm có thể để lại leader không còn là member.
- **Database.** Dùng conversations và participants. Kiểm trùng cặp chat trước đề xuất unique hoặc gộp phòng.
- **Rollback.** Trả về adapter type tương thích và transaction membership cũ, đối chiếu lại leader từ snapshot.
- **Phạm vi nghiệm thu.** [NV29](FE_BE_RESPONSIBILITY.md#nv29), [NV30](FE_BE_RESPONSIBILITY.md#nv30), [NV31](FE_BE_RESPONSIBILITY.md#nv31), [NV32](FE_BE_RESPONSIBILITY.md#nv32), [NV57](FE_BE_RESPONSIBILITY.md#nv57). [Task](MIGRATION_TASKS.md#m11) · [API](API_CONTRACT.md#m11)

<a id="m12"></a>

## M12 · Tin nhắn, tệp, chia sẻ và reaction

**P1 · Đợt 15/26.** Xác nhận ID tin, từng người nhận và lời nhắn phụ. Phụ thuộc M6-08, M7-08, M11-08.

- **Ranh giới và rủi ro.** Chat xác nhận message ID, lịch sử và reaction. Flutter quản composer. Cache tin nhắn có thể khác lịch sử sau tải lại.
- **Database.** Kiểm metadata attachments đang dùng. Tái sử dụng messages và reactions trước đề xuất schema mới.
- **Rollback.** Quay về DTO chat cũ, giữ tin gửi thành công và tải lịch sử server để hòa cache.
- **Phạm vi nghiệm thu.** [NV33](FE_BE_RESPONSIBILITY.md#nv33), [NV34](FE_BE_RESPONSIBILITY.md#nv34), [NV35](FE_BE_RESPONSIBILITY.md#nv35), [NV36](FE_BE_RESPONSIBILITY.md#nv36). [Task](MIGRATION_TASKS.md#m12) · [API](API_CONTRACT.md#m12)

<a id="m13"></a>

## M13 · WebSocket, typing và trạng thái đọc

**P1 · Đợt 16/26.** Đồng bộ socket và mốc đọc ở hai client. Phụ thuộc M11-08, M12-08.

- **Ranh giới và rủi ro.** Hub phân phối sự kiện theo user. Flutter quản vòng đời kết nối và cập nhật màn hình. Mất event khi nối lại hoặc chuyển thiết bị.
- **Database.** Tái sử dụng participants.last_read_message_id. Kiểm đúng hội thoại và tính đơn điệu trong transaction.
- **Rollback.** Khôi phục version Hub/adapter tương thích, tải bù lịch sử và mốc đã lưu.
- **Phạm vi nghiệm thu.** [NV37](FE_BE_RESPONSIBILITY.md#nv37), [NV38](FE_BE_RESPONSIBILITY.md#nv38), [NV39](FE_BE_RESPONSIBILITY.md#nv39). [Task](MIGRATION_TASKS.md#m13) · [API](API_CONTRACT.md#m13)

<a id="m14"></a>

## M14 · Thông báo trong ứng dụng và push

**P2 · Đợt 17/26.** Kiểm inbox và vòng đời token nếu giữ push. Phụ thuộc M5-08, M8-08, M9-08.

- **Ranh giới và rủi ro.** Flutter xin quyền thiết bị. Go lưu recipient và quyết định phát thông báo. Token đổi hoặc badge cũ có thể làm mất thông báo.
- **Database.** notifications đã có. Chỉ đề xuất bảng token đa thiết bị sau khi xác nhận FCM và chính sách revoke.
- **Rollback.** Tắt đăng ký/gửi push mới, giữ inbox và các trạng thái đã đọc.
- **Phạm vi nghiệm thu.** [NV42](FE_BE_RESPONSIBILITY.md#nv42), [NV43](FE_BE_RESPONSIBILITY.md#nv43). [Task](MIGRATION_TASKS.md#m14) · [API](API_CONTRACT.md#m14)

<a id="m15"></a>

## M15 · Báo cáo và thao tác quản trị

**P1 · Đợt 18/26.** Đối soát report từ AI, resolve và audit. Phụ thuộc M4-08, M7-08, M8-08, M10-08, M17-08.

- **Ranh giới và rủi ro.** Admin quyết định report, xử lý nội dung và thay đổi trạng thái tài khoản. Resolve lặp có thể tác động hai lần lên đích.
- **Database.** Dùng reports và moderation_logs. Thiết kế chống trùng report tự động phải giữ được report thủ công của nhiều người.
- **Rollback.** Tắt producer mới, giữ hàng đợi pending. Đối soát tác động lên user/nội dung trước hoàn tác thủ công.
- **Phạm vi nghiệm thu.** [NV44](FE_BE_RESPONSIBILITY.md#nv44), [NV45](FE_BE_RESPONSIBILITY.md#nv45), [NV46](FE_BE_RESPONSIBILITY.md#nv46), [NV47](FE_BE_RESPONSIBILITY.md#nv47), [NV48](FE_BE_RESPONSIBILITY.md#nv48). [Task](MIGRATION_TASKS.md#m15) · [API](API_CONTRACT.md#m15)

<a id="m16"></a>

## M16 · Thống kê quản trị, audit và đánh giá AI

**P2 · Đợt 19/26.** Chốt định nghĩa chỉ số và số đếm batch. Phụ thuộc M15-08, M17-08, M18-08.

- **Ranh giới và rủi ro.** Admin tổng hợp SQL và audit. Dashboard chỉ trình bày. Count thành công và audit có thể lệch nhau.
- **Database.** Dùng moderation_logs và bảng nội dung. So theo loại target, ngày và múi giờ.
- **Rollback.** Phục hồi phép tổng hợp cũ, giữ dữ liệu audit để tính lại.
- **Phạm vi nghiệm thu.** [NV49](FE_BE_RESPONSIBILITY.md#nv49), [NV50](FE_BE_RESPONSIBILITY.md#nv50), [NV56](FE_BE_RESPONSIBILITY.md#nv56). [Task](MIGRATION_TASKS.md#m16) · [API](API_CONTRACT.md#m16)

<a id="m23"></a>

## M23 · PowerSync, Remote Config, lưu trữ cũ

**P2 · Đợt 20/26.** Chốt phạm vi offline, config và kho lưu phiên. Phụ thuộc M4-08.

- **Ranh giới và rủi ro.** Quyết định giữ PowerSync/Firebase theo chức năng còn cam kết. Storage và config cục bộ thuộc thiết bị. Gỡ adapter có thể làm mất hàng đợi offline hoặc phiên cũ.
- **Database.** Chỉ đề xuất kho idempotency nếu quyết định giữ replay. Kiểm pending writes trên thiết bị.
- **Rollback.** Dừng replay có kiểm soát, giữ hàng đợi và phiên cũ cho lần mở lại.
- **Phạm vi nghiệm thu.** [NV01](FE_BE_RESPONSIBILITY.md#nv01), [NV02](FE_BE_RESPONSIBILITY.md#nv02), [NV03](FE_BE_RESPONSIBILITY.md#nv03), [NV04](FE_BE_RESPONSIBILITY.md#nv04). [Task](MIGRATION_TASKS.md#m23) · [API](API_CONTRACT.md#m23)

<a id="m24"></a>

## M24 · Các đối tượng SQL ngoài luồng đã nối

**P2 · Đợt 21/26.** Tìm owner và consumer của bảng/worker chưa nối. Phụ thuộc M10-08, M12-08, M17-08, M19-08.

- **Ranh giới và rủi ro.** Xác minh bảng và consumer thực tế với chủ dữ liệu trước quyết định giữ hoặc bỏ. Job bên ngoài có thể còn dùng bảng.
- **Database.** Giữ các bảng hiện tại. Mọi đề xuất drop cần kiểm dữ liệu, backup, consumer ngoài repo và phê duyệt riêng.
- **Rollback.** Giữ reader/writer cũ và snapshot kiểm được khả năng phục hồi.
- **Phạm vi nghiệm thu.** [NV28](FE_BE_RESPONSIBILITY.md#nv28), [NV54](FE_BE_RESPONSIBILITY.md#nv54), [NV61](FE_BE_RESPONSIBILITY.md#nv61), [NV62](FE_BE_RESPONSIBILITY.md#nv62). [Task](MIGRATION_TASKS.md#m24) · [API](API_CONTRACT.md#m24)

<a id="m25"></a>

## M25 · Báo hiệu cuộc gọi và chế độ tự biến mất

**P2 · Đợt 22/26.** Tách signaling khỏi media và thi hành expiry trên server nếu được duyệt. Phụ thuộc M11-08, M12-08, M13-08, M19-08.

- **Ranh giới và rủi ro.** Client điều khiển thiết bị, Chat xác nhận trạng thái dùng chung và áp thời hạn. Hai thiết bị có thể thấy khác trạng thái cuộc gọi hoặc tin hết hạn.
- **Database.** Dùng calls, is_vanish_mode, is_vanish và expires_at hiện có. Chốt retention trước mọi xử lý hết hạn.
- **Rollback.** Dừng tạo TTL mới theo quyết định đã duyệt, không tự phục hồi nội dung đã hết quyền xem.
- **Phạm vi nghiệm thu.** [NV40](FE_BE_RESPONSIBILITY.md#nv40), [NV41](FE_BE_RESPONSIBILITY.md#nv41). [Task](MIGRATION_TASKS.md#m25) · [API](API_CONTRACT.md#m25)

<a id="m26"></a>

## M26 · Chọn, biên tập media và trạng thái trên thiết bị

**P2 · Đợt 23/26.** Giữ picker, nén, draft và editor trên thiết bị. Phụ thuộc M6-08, M7-08, M10-08.

- **Ranh giới và rủi ro.** Picker, editor, nén, render và draft phụ thuộc thiết bị. Gián đoạn publish có thể để lại upload hoặc mất draft.
- **Database.** Không đổi schema draft cục bộ khi chưa có phương án đọc bản cũ.
- **Rollback.** Quay về adapter publish trước đợt, giữ draft và media đang chờ.
- **Phạm vi nghiệm thu.** [NV67](FE_BE_RESPONSIBILITY.md#nv67), [NV68](FE_BE_RESPONSIBILITY.md#nv68), [NV69](FE_BE_RESPONSIBILITY.md#nv69). [Task](MIGRATION_TASKS.md#m26) · [API](API_CONTRACT.md#m26)

<a id="m20"></a>

## M20 · Flutter Mobile, điều hướng và gói giao diện

**P1 · Đợt 24/26.** Nối Flutter Mobile với các contract được duyệt, giữ navigation và tương tác. Phụ thuộc M7-08, M8-08, M9-08, M10-08, M12-08, M13-08, M14-08, M23-08, M25-08, M26-08.

- **Ranh giới và rủi ro.** BLoC/Cubit điều phối màn hình, navigation, state tạm, theme và locale trên thiết bị. Đổi adapter chung có thể ảnh hưởng cả Web.
- **Database.** Không ghi trực tiếp DB server. Giữ phiên và draft khi nâng client.
- **Rollback.** Khôi phục adapter tương thích qua bản Mobile trước, giữ hỗ trợ client cũ trên server.
- **Phạm vi nghiệm thu.** [NV36](FE_BE_RESPONSIBILITY.md#nv36), [NV63](FE_BE_RESPONSIBILITY.md#nv63), [NV64](FE_BE_RESPONSIBILITY.md#nv64), [NV66](FE_BE_RESPONSIBILITY.md#nv66), [NV67](FE_BE_RESPONSIBILITY.md#nv67), [NV68](FE_BE_RESPONSIBILITY.md#nv68), [NV70](FE_BE_RESPONSIBILITY.md#nv70). [Task](MIGRATION_TASKS.md#m20) · [API](API_CONTRACT.md#m20)

<a id="m21"></a>

## M21 · Web người dùng (Flutter Web hiện tại, dự kiến chuyển sang Angular)

**Phạm vi xác nhận 14/12/2026.** Chỉ thay giao diện Web người dùng. M20 giữ Flutter Mobile, M22 giữ React Dashboard. Giữ thứ tự phụ thuộc và dịch vụ Go hiện có. Dùng Flutter Web làm mốc đối chiếu nghiệp vụ cho tới khi Angular qua E2E và duyệt chuyển đổi. Các đường dẫn Dart dưới đây mô tả bản hiện hành. Chưa tạo ứng dụng Angular hay thay API, schema hoặc cấu hình. Nếu đổi cổng local, kiểm tra origin được Gateway cho phép và cách tiếp tục phiên trước khi chuyển.

Các module trước M21 tiếp tục kiểm thử bằng client đang chạy. Ghi lại hợp đồng API và ca kiểm thử để chạy lại trên Angular, kể cả phiên M4. Tránh làm giao diện mới hai lần trên Flutter Web và Angular.

**P1 · Đợt 25/26.** Kiểm phiên Web, reload và album hỗn hợp. Phụ thuộc M5-08, M7-08, M10-08, M11-08, M12-08, M13-08, M25-08, M26-08.

- **Ranh giới và rủi ro.** Flutter Web giữ router, browser picker, form và vòng đời màn hình. Phiên và dữ liệu browser có thể lệch sau reload.
- **Database.** Không cần DDL riêng cho Web.
- **Rollback.** Phục hồi bundle Web và adapter trước đợt, xác nhận phiên cũ sau reload.
- **Phạm vi nghiệm thu.** [NV63](FE_BE_RESPONSIBILITY.md#nv63), [NV65](FE_BE_RESPONSIBILITY.md#nv65), [NV66](FE_BE_RESPONSIBILITY.md#nv66), [NV67](FE_BE_RESPONSIBILITY.md#nv67), [NV68](FE_BE_RESPONSIBILITY.md#nv68), [NV70](FE_BE_RESPONSIBILITY.md#nv70). [Task](MIGRATION_TASKS.md#m21) · [API](API_CONTRACT.md#m21)

<a id="m22"></a>

## M22 · Admin Dashboard và phiên quản trị

**P2 · Đợt 26/26.** Đối chiếu quyền và số liệu React Admin với API. Phụ thuộc M4-08, M15-08, M16-08.

- **Ranh giới và rủi ro.** React Admin giữ điều hướng, bộ lọc và rendering. Quyết định quản trị thuộc Go. Guard giao diện có thể lệch quyền server.
- **Database.** Không cần DDL riêng cho Dashboard.
- **Rollback.** Khôi phục bundle React tương thích, đọc lại trạng thái đã commit từ server.
- **Phạm vi nghiệm thu.** [NV47](FE_BE_RESPONSIBILITY.md#nv47), [NV48](FE_BE_RESPONSIBILITY.md#nv48), [NV50](FE_BE_RESPONSIBILITY.md#nv50), [NV66](FE_BE_RESPONSIBILITY.md#nv66). [Task](MIGRATION_TASKS.md#m22) · [API](API_CONTRACT.md#m22)

## Bảng kiểm độ phủ 70 mục đã đối chiếu

Mỗi NV có một module chủ trì. Các module liên quan cùng dùng tiêu chí và test của NV để nghiệm thu phần tích hợp. KEEP được đóng bằng bằng chứng bảo toàn. NEED_REVIEW được đóng bằng quyết định có căn cứ hoặc tiếp tục để mở.

| Nghiệp vụ | Phân loại | Module chủ trì và task đầu |
|---|---|---|
| [NV01 · Offline và replay](BUSINESS_LOGIC.md#nv01) | KEEP_FE | [M23-01/NV01](MIGRATION_TASKS.md#m23) |
| [NV02 · Remote Config](BUSINESS_LOGIC.md#nv02) | NEED_REVIEW | [M23-01/NV02](MIGRATION_TASKS.md#m23) |
| [NV03 · Kho lưu phiên trên thiết bị](BUSINESS_LOGIC.md#nv03) | KEEP_FE | [M23-01/NV03](MIGRATION_TASKS.md#m23) |
| [NV04 · Cấu hình các flavor](BUSINESS_LOGIC.md#nv04) | KEEP_FE | [M23-01/NV04](MIGRATION_TASKS.md#m23) |
| [NV05 · Đăng ký và đăng nhập bằng email/mật khẩu](BUSINESS_LOGIC.md#nv05) | KEEP_BE | [M4-01/NV05](MIGRATION_TASKS.md#m4) |
| [NV06 · Đăng nhập/đăng ký bằng số điện thoại](BUSINESS_LOGIC.md#nv06) | NEED_REVIEW | [M4-01/NV06](MIGRATION_TASKS.md#m4) |
| [NV07 · Google và GitHub OAuth](BUSINESS_LOGIC.md#nv07) | NEED_REVIEW | [M4-01/NV07](MIGRATION_TASKS.md#m4) |
| [NV08 · Reset bằng email và recovery OTP](BUSINESS_LOGIC.md#nv08) | COMPLETE_BE | [M4-01/NV08](MIGRATION_TASKS.md#m4) |
| [NV09 · Làm mới và kết thúc phiên](BUSINESS_LOGIC.md#nv09) | COMPLETE_BE | [M4-01/NV09](MIGRATION_TASKS.md#m4) |
| [NV10 · Chỉ chủ sửa hồ sơ](BUSINESS_LOGIC.md#nv10) | KEEP_BE | [M5-01/NV10](MIGRATION_TASKS.md#m5) |
| [NV11 · Hợp đồng username](BUSINESS_LOGIC.md#nv11) | KEEP_BOTH | [M5-01/NV11](MIGRATION_TASKS.md#m5) |
| [NV12 · Đọc hồ sơ và phạm vi hiển thị](BUSINESS_LOGIC.md#nv12) | KEEP_BE | [M5-01/NV12](MIGRATION_TASKS.md#m5) |
| [NV13 · Chủ tự xóa hồ sơ](BUSINESS_LOGIC.md#nv13) | NEED_REVIEW | [M5-01/NV13](MIGRATION_TASKS.md#m5) |
| [NV14 · Theo dõi, hủy, gỡ follower](BUSINESS_LOGIC.md#nv14) | KEEP_BE | [M5-01/NV14](MIGRATION_TASKS.md#m5) |
| [NV15 · Tìm người, danh sách và đề xuất](BUSINESS_LOGIC.md#nv15) | KEEP_BE | [M5-01/NV15](MIGRATION_TASKS.md#m5) |
| [NV16 · Upload và vòng đời ảnh/video](BUSINESS_LOGIC.md#nv16) | COMPLETE_BE | [M6-01/NV16](MIGRATION_TASKS.md#m6) |
| [NV17 · Tạo post nhiều media](BUSINESS_LOGIC.md#nv17) | COMPLETE_BE | [M7-01/NV17](MIGRATION_TASKS.md#m7) |
| [NV18 · Chỉ chủ sửa/xóa bài](BUSINESS_LOGIC.md#nv18) | KEEP_BE | [M7-01/NV18](MIGRATION_TASKS.md#m7) |
| [NV19 · Feed, reels, tìm bài và khám phá](BUSINESS_LOGIC.md#nv19) | KEEP_BE | [M7-01/NV19](MIGRATION_TASKS.md#m7) |
| [NV20 · Thích bài của người dùng](BUSINESS_LOGIC.md#nv20) | KEEP_BOTH | [M9-01/NV20](MIGRATION_TASKS.md#m9) |
| [NV21 · Thích bình luận](BUSINESS_LOGIC.md#nv21) | REPLACE_WITH_API | [M9-01/NV21](MIGRATION_TASKS.md#m9) |
| [NV22 · Bookmark và danh sách cá nhân](BUSINESS_LOGIC.md#nv22) | NEED_REVIEW | [M9-01/NV22](MIGRATION_TASKS.md#m9) |
| [NV23 · Tạo bình luận và reply cùng bài](BUSINESS_LOGIC.md#nv23) | COMPLETE_BE | [M8-01/NV23](MIGRATION_TASKS.md#m8) |
| [NV24 · Quyền sửa/xóa bình luận](BUSINESS_LOGIC.md#nv24) | COMPLETE_BE | [M8-01/NV24](MIGRATION_TASKS.md#m8) |
| [NV25 · Tạo, sửa, xóa story và hết hạn](BUSINESS_LOGIC.md#nv25) | COMPLETE_BE | [M10-01/NV25](MIGRATION_TASKS.md#m10) |
| [NV26 · Đọc feed story và archive](BUSINESS_LOGIC.md#nv26) | KEEP_BOTH | [M10-01/NV26](MIGRATION_TASKS.md#m10) |
| [NV27 · Ghi view và đọc danh sách viewer](BUSINESS_LOGIC.md#nv27) | COMPLETE_BE | [M10-01/NV27](MIGRATION_TASKS.md#m10) |
| [NV28 · Poll, Q&A, countdown](BUSINESS_LOGIC.md#nv28) | NEED_REVIEW | [M10-01/NV28](MIGRATION_TASKS.md#m10) |
| [NV29 · Mở chat riêng từ Mobile và Web](BUSINESS_LOGIC.md#nv29) | REPLACE_WITH_API | [M11-01/NV29](MIGRATION_TASKS.md#m11) |
| [NV30 · Tạo nhóm và đọc trong phạm vi thành viên](BUSINESS_LOGIC.md#nv30) | KEEP_BE | [M11-01/NV30](MIGRATION_TASKS.md#m11) |
| [NV31 · Đổi tên, avatar, thêm và gỡ thành viên](BUSINESS_LOGIC.md#nv31) | KEEP_BOTH | [M11-01/NV31](MIGRATION_TASKS.md#m11) |
| [NV32 · Rời nhóm, kế nhiệm và đổi biệt danh](BUSINESS_LOGIC.md#nv32) | COMPLETE_BE | [M11-01/NV32](MIGRATION_TASKS.md#m11) |
| [NV33 · Gửi, trả lời, sửa và xóa tin của mình](BUSINESS_LOGIC.md#nv33) | KEEP_BE | [M12-01/NV33](MIGRATION_TASKS.md#m12) |
| [NV34 · Tệp đính kèm và tìm trong thư viện chat](BUSINESS_LOGIC.md#nv34) | COMPLETE_BE | [M12-01/NV34](MIGRATION_TASKS.md#m12) |
| [NV35 · Lưu reaction và quyền người thả](BUSINESS_LOGIC.md#nv35) | KEEP_BE | [M12-01/NV35](MIGRATION_TASKS.md#m12) |
| [NV36 · Chia sẻ bài và xác nhận lời nhắn phụ](BUSINESS_LOGIC.md#nv36) | REPLACE_WITH_API | [M12-01/NV36](MIGRATION_TASKS.md#m12) |
| [NV37 · Mở socket sau đăng nhập, nhận sự kiện và nhiều thiết bị](BUSINESS_LOGIC.md#nv37) | KEEP_BOTH | [M13-01/NV37](MIGRATION_TASKS.md#m13) |
| [NV38 · Mốc đã đọc và dấu đã xem](BUSINESS_LOGIC.md#nv38) | COMPLETE_BE | [M13-01/NV38](MIGRATION_TASKS.md#m13) |
| [NV39 · Đang nhập tin](BUSINESS_LOGIC.md#nv39) | KEEP_BOTH | [M13-01/NV39](MIGRATION_TASKS.md#m13) |
| [NV40 · Cuộc gọi và nhật ký cuộc gọi](BUSINESS_LOGIC.md#nv40) | COMPLETE_BE | [M25-01/NV40](MIGRATION_TASKS.md#m25) |
| [NV41 · Chế độ tin tự biến mất](BUSINESS_LOGIC.md#nv41) | MOVE_TO_BE | [M25-01/NV41](MIGRATION_TASKS.md#m25) |
| [NV42 · Quyền nhận push và token thiết bị](BUSINESS_LOGIC.md#nv42) | NEED_REVIEW | [M14-01/NV42](MIGRATION_TASKS.md#m14) |
| [NV43 · Thông báo trong app và badge](BUSINESS_LOGIC.md#nv43) | KEEP_BOTH | [M14-01/NV43](MIGRATION_TASKS.md#m14) |
| [NV44 · Người dùng tạo report](BUSINESS_LOGIC.md#nv44) | KEEP_BE | [M15-01/NV44](MIGRATION_TASKS.md#m15) |
| [NV45 · AI tạo report khi bình luận bị gắn cờ](BUSINESS_LOGIC.md#nv45) | COMPLETE_BE | [M15-01/NV45](MIGRATION_TASKS.md#m15) |
| [NV46 · Xử lý report và tác động lên đối tượng](BUSINESS_LOGIC.md#nv46) | COMPLETE_BE | [M15-01/NV46](MIGRATION_TASKS.md#m15) |
| [NV47 · Quản lý người dùng và khóa tài khoản](BUSINESS_LOGIC.md#nv47) | KEEP_BE | [M15-01/NV47](MIGRATION_TASKS.md#m15) |
| [NV48 · Duyệt tay, tìm và xóa nội dung](BUSINESS_LOGIC.md#nv48) | KEEP_BE | [M15-01/NV48](MIGRATION_TASKS.md#m15) |
| [NV49 · Chấm lô và nhật ký kiểm duyệt](BUSINESS_LOGIC.md#nv49) | COMPLETE_BE | [M16-01/NV49](MIGRATION_TASKS.md#m16) |
| [NV50 · Dashboard, biểu đồ, summary và playground](BUSINESS_LOGIC.md#nv50) | COMPLETE_BE | [M16-01/NV50](MIGRATION_TASKS.md#m16) |
| [NV51 · Nhãn và ngưỡng kiểm duyệt văn bản](BUSINESS_LOGIC.md#nv51) | KEEP_BE | [M17-01/NV51](MIGRATION_TASKS.md#m17) |
| [NV52 · Thời điểm chấm và fallback AI](BUSINESS_LOGIC.md#nv52) | COMPLETE_BE | [M17-01/NV52](MIGRATION_TASKS.md#m17) |
| [NV53 · Danh sách media rỗng và tổng hợp nhiều mục](BUSINESS_LOGIC.md#nv53) | COMPLETE_BE | [M17-01/NV53](MIGRATION_TASKS.md#m17) |
| [NV54 · Lưu bằng chứng kiểm duyệt theo tệp](BUSINESS_LOGIC.md#nv54) | COMPLETE_BE | [M17-01/NV54](MIGRATION_TASKS.md#m17) |
| [NV55 · Phân loại ảnh, video và fallback bộ dò](BUSINESS_LOGIC.md#nv55) | KEEP_BE | [M17-01/NV55](MIGRATION_TASKS.md#m17) |
| [NV56 · Huấn luyện và nguồn gốc chỉ số](BUSINESS_LOGIC.md#nv56) | NEED_REVIEW | [M18-01/NV56](MIGRATION_TASKS.md#m18) |
| [NV57 · Khởi động Gateway và Chat, định tuyến share/read/reaction](BUSINESS_LOGIC.md#nv57) | COMPLETE_BE | [M1-01/NV57](MIGRATION_TASKS.md#m1) |
| [NV58 · Khởi tạo schema, migration và trigger](BUSINESS_LOGIC.md#nv58) | KEEP_BE | [M19-01/NV58](MIGRATION_TASKS.md#m19) |
| [NV59 · Quyền theo vai trò, owner và membership](BUSINESS_LOGIC.md#nv59) | KEEP_BE | [M3-01/NV59](MIGRATION_TASKS.md#m3) |
| [NV60 · Khởi tạo pool PostgreSQL riêng trong Identity](BUSINESS_LOGIC.md#nv60) | NEED_REVIEW | [M3-01/NV60](MIGRATION_TASKS.md#m3) |
| [NV61 · Job dọn story hết hạn](BUSINESS_LOGIC.md#nv61) | NEED_REVIEW | [M10-01/NV61](MIGRATION_TASKS.md#m10) |
| [NV62 · Bảng SQL có DDL nhưng thiếu đường ghi/đọc](BUSINESS_LOGIC.md#nv62) | NEED_REVIEW | [M24-01/NV62](MIGRATION_TASKS.md#m24) |
| [NV63 · Chuyển từ feed sang đề xuất và kết thúc phân trang](BUSINESS_LOGIC.md#nv63) | REPLACE_WITH_API | [M20-01/NV63](MIGRATION_TASKS.md#m20) |
| [NV64 · Ẩn bài và chặn tác giả từ menu](BUSINESS_LOGIC.md#nv64) | NEED_REVIEW | [M20-01/NV64](MIGRATION_TASKS.md#m20) |
| [NV65 · Đăng ký Web, điều hướng và phiên vừa cấp](BUSINESS_LOGIC.md#nv65) | KEEP_FE | [M21-01/NV65](MIGRATION_TASKS.md#m21) |
| [NV66 · Quyền hiển thị nút và quyền thực thi thao tác](BUSINESS_LOGIC.md#nv66) | KEEP_BOTH | [M20-01/NV66](MIGRATION_TASKS.md#m20) |
| [NV67 · Chuẩn hóa URL media khi ghi](BUSINESS_LOGIC.md#nv67) | REMOVE_DUPLICATE | [M20-01/NV67](MIGRATION_TASKS.md#m20) |
| [NV68 · Suy kiểu ảnh/video cho từng mục album](BUSINESS_LOGIC.md#nv68) | REPLACE_WITH_API | [M7-01/NV68](MIGRATION_TASKS.md#m7) |
| [NV69 · Chọn media, tạo thumbnail, biên tập story và lưu draft](BUSINESS_LOGIC.md#nv69) | KEEP_FE | [M26-01/NV69](MIGRATION_TASKS.md#m26) |
| [NV70 · Cache, dữ liệu tạm và trạng thái khi đọc lỗi](BUSINESS_LOGIC.md#nv70) | KEEP_FE | [M20-01/NV70](MIGRATION_TASKS.md#m20) |
