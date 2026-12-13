# M19-08 · Review độc lập PostgreSQL local

**PASS_WITH_NOTES · 05/12/2026.** Reviewer là agent độc lập với tác giả, được giao review trong ngữ cảnh mới. Phạm vi gồm NV58, NV59 và NV62 trên hai DB local dựng từ init SQL và Goose version 4. Không phát hiện lỗi chặn M19 trong phạm vi đó.

| Nhóm kiểm | Cách kiểm và kết quả |
|---|---|
| Toàn vẹn và bảo toàn bảng | Reviewer chạy [SQL regression](../../backend/tests/m19_schema_test.sql) lần lượt trên hai DB. Cả hai từ chối FK mồ côi, poll trùng và loại media sai; giữ trạng thái sau yêu cầu lỗi và cascade đúng cho sáu bảng. Transaction thử đã rollback. |
| Quyền ở API | Reviewer chạy go test -count=1 -v -run TestMessageRoutesPostgres ./... từ module Chat trên hai DSN. Năm actor đạt trên mỗi schema. GET lịch sử / PUT sửa tin: khách 401/401, thành viên khác tác giả 200/403, người ngoài 403/403, admin ngoài chat 403/403, tác giả 200/200. PostgreSQL fixture đã dừng. |
| Chênh lệch schema | Đã đọc init SQL và migration Goose. Hai cách đặt tên hàm trigger updated_at khác nhau. Hàm membership trong Goose tra participants theo search_path, bản init chỉ rõ public.participants. Phạm vi nghiệm thu dùng search_path mặc định đã kiểm ở M19-01. |
| Caller và dữ liệu cũ | Source PowerSync JOIN attachments; Go hiện đọc URL inline. Giữ sáu bảng. Ca tin nhiều tệp tiếp tục thuộc M12/NV34. Flutter đạt 7/7 trên từng schema ở M19-07; reviewer dùng bằng chứng đó và chạy độc lập các ca DB/API ở trên. |

**Giới hạn.** Người dùng đã chấp nhận fixture và SQL PowerSync làm baseline hành vi. UI của APK cũ và dữ liệu trước migration chưa được xác minh. Transaction rollback đã kiểm; chưa diễn tập phục hồi backup sang DB riêng. Một số Goose Down có DROP TABLE CASCADE; kế hoạch vận hành yêu cầu phục hồi bản sao, đối soát rồi mới đổi kết nối. Không phát sinh task sửa lỗi mới.

[Đối chiếu schema và bằng chứng từng bước](../M19_SCHEMA_COMPARISON.md) · [Sổ task](../MIGRATION_TASKS.md#m19)
