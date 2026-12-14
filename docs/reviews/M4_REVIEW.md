# M4-08 · Review phiên và tài khoản · 14/12/2026

## Checkpoint 1 · Phạm vi, Git và Backend

Người dùng duyệt M4-07 local cho NV05 và NV09. Không đưa NV06–08 đã hoãn vào điều kiện đạt. Đây là lượt kiểm tra lại bằng source và test riêng trong cùng phiên trợ lý. Chưa có xác nhận bởi người khác tác giả theo yêu cầu M4-08.

Đối chiếu các mục M4 trong ARCHITECTURE, BUSINESS_LOGIC, MODULE_INVENTORY, FE_BE_RESPONSIBILITY, MIGRATION_PLAN, MIGRATION_TASKS, API_CONTRACT, MIGRATION_PROGRESS và CLEANUP_REPORT. Git có một commit 6fa7f28 đã chứa Identity. So với HEAD, GoApiClient chuyển callback từ _saveTokensFromResponse sang refresh, session_token_storage_test.dart là file mới. Gateway và Web còn thay đổi M2-F03 và M21-F01. Không thể quy mọi hành vi hiện tại cho cleanup.

- Gốc legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart:42–61,121–146,191–207 giao đăng nhập và đăng ký cho SDK, logout dọn PowerSync và provider, lưu ID trong bộ nhớ. Đích dùng Identity cấp phiên và Flutter lưu token. Không mặc định tương thích dữ liệu phiên Supabase. Ảnh M4-07 so với Web thử trước cleanup, không phải APK cũ.
- backend/services/identity/cmd/server/main.go:55–59, internal/handler/auth_handler.go:30–44,55–163 đăng ký route, validation và JWT logout. internal/service/auth_service.go:57–178 kiểm email, username, mật khẩu, tài khoản bị khóa và cấp token. internal/repository/identity_repo.go:46–95,175–188,197–275 dùng transaction cho user/profile và cho rotation riêng, khóa hàng và lưu hash. SaveRefreshToken sau commit user/profile là bước riêng. Chưa thử lỗi giữa hai bước tạo tài khoản và cấp phiên. Không kết luận lỗi hoặc chi phí truy vấn nếu chưa đo.
- Chạy lại go test -count=1 -v ./services/identity/internal/handler -run 'TestSessionPostgres|TestRemainingSeconds' với PostgreSQL riêng và Miniredis. 2/2 đạt, có log xác nhận retry Redis. session_test.go:90–207 kiểm sai mật khẩu, trùng tài khoản, quyền thu hồi, hai refresh đồng thời chỉ một thành công, lỗi SQL và Redis, retry, hash blacklist và phiên độc lập. Mô tả cũ tại BUSINESS_LOGIC NV09 và FE_BE_RESPONSIBILITY NV09 về logout báo thành công khi thu hồi lỗi đã lỗi thời. Handler trả 90001 đúng phụ lục API_CONTRACT ngày 13/12.
- Flutter VM, Gateway local và fixture M4-05. Chạy lại session_token_storage_test.dart, gateway_refresh_timeout_test.dart, logout_retry_test.dart và integration/m4_session_test.dart với M4_GATEWAY_URL. 12/12 đạt, gồm ghi một lần, thử lại logout theo UI, khôi phục, WebSocket và thu hồi. Đã dừng fixture. Không chạy APK hay build mới trong lượt review.

## Checkpoint 2 · Client và các ca tái hiện

**FAIL** trong phạm vi local đã duyệt. Năm ca Flutter bổ sung thất bại và một ca Dashboard sai hành vi. Đây là bốn vấn đề nghiệp vụ. Các ca dùng HTTP và storage giả lập có kiểm soát. Không suy ra mất dữ liệu thực trên thiết bị. Xem [mã và cách chạy](M4_REPRO.md). Đường dẫn dưới đây dùng hai ký hiệu để tra dòng trên working tree ngày review.

- A = frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart
- B = frontend/mobile_app/packages/authentication_client/go_authentication_client/lib/src/go_authentication_client.dart

### M4-F01 · High · M4-04, M4-05 · NV09 · Lỗi refresh tạm thời làm mất phiên

**Vị trí.** Flutter A:823–849,891–912, B:30–68. Dashboard frontend/admin_dashboard/src/services/apiClient.ts:135–166,169–176,193–215.

**Bằng chứng và ảnh hưởng.** Khi mở lại, GET me trả 401/30001 và refresh trả 500/90001. Flutter trả false khi refresh lỗi, xử lý lại 401 ban đầu rồi xóa storage. Kết quả retained after refresh 500 = false. Dashboard khi tải /admin/dashboard/stats bắt lỗi refresh rồi xóa cả ba mục và chuyển /login. Cùng lỗi với /auth/logout giữ ba mục và ở lại /dashboard. Người dùng bị yêu cầu đăng nhập lại dù máy chủ chưa kết luận refresh token hết hiệu lực.

**Sửa và kiểm lại.** Phân biệt từ chối phiên với lỗi tạm thời, giữ dữ liệu và báo thử lại khi 500, timeout hoặc mất kết nối. Không phát trạng thái đã xác thực trước khi có hồ sơ hợp lệ. Kiểm lại me, thống kê, upload và logout, gồm lần thử lại thành công và refresh 401 thực sự phải kết thúc phiên. Giữ nguyên hợp đồng HTTP.

### M4-F02 · High · M4-04, M4-C01 · NV05 · Ghi thất bại để lại phiên trong bộ nhớ

**Vị trí.** A:282,294,924–940, B:88–111,128–153. frontend/mobile_app/test/session_token_storage_test.dart:58–84.

**Bằng chứng và ảnh hưởng.** Hai ca login và register trả 200 rồi save ném lỗi. Adapter báo thất bại, stream vẫn anonymous nhưng currentUserId, accessToken và refreshToken đều có giá trị. A:869–871 vẫn có thể gắn Bearer cho request kế tiếp. Test cũ kiểm stream khi lỗi nhưng chỉ kiểm client khi thành công. Chưa có bằng chứng truy cập nhầm tài khoản thực tế.

**Sửa và kiểm lại.** Khi lưu thất bại, hoàn tác đúng lần đăng nhập đó hoặc chỉ công bố phiên khi lưu xong. Không ghi đè phiên mới hơn. Kiểm trạng thái storage, stream, ID, token và request kế tiếp sau cả hai thao tác, gồm trường hợp có phiên trước. Duy trì một lần ghi khi thành công.

### M4-F03 · Medium · M4-04, M4-C01 · NV09 · Lần ghi chậm có thể hoàn tất sau logout

**Vị trí.** A:44–46,837–839, B:16–21,158–166, frontend/mobile_app/packages/authentication_client/token_storage/lib/src/token_storage.dart:48–54.

**Bằng chứng và ảnh hưởng.** Callback kiểu void không chờ save, adapter còn bỏ qua exception. Test giữ Future ghi refresh, chờ logout hoàn tất và xác nhận storage rỗng. Sau khi cho phép ghi hoàn tất, storage có dữ liệu trở lại. Đã chứng minh thứ tự sai với storage giả. Không chứng minh token đã thu hồi có hiệu lực lại hoặc SharedPreferences trên thiết bị luôn có thứ tự này.

**Sửa và kiểm lại.** Tuần tự hóa ghi và xóa theo phiên, chờ hoặc xử lý lỗi ghi trước khi báo lưu thành công. Test logout trong lúc ghi, ghi ném lỗi và đăng nhập tài khoản khác khi ghi cũ đang chờ. Lần ghi cũ không được phục hồi phiên đã xóa hoặc thay thế phiên mới.

### M4-F04 · Medium · M4-04, M4-05 · NV09 · Hai request cùng refresh

**Vị trí.** A:222,821–849,891–900. Đối chiếu backend/services/identity/internal/repository/identity_repo.go:197–233 và frontend/admin_dashboard/src/services/apiClient.ts:133–166.

**Bằng chứng và ảnh hưởng.** Hai GET me song song cùng nhận 401. Mock trả một refresh thành công và một 401, theo hành vi rotation đã kiểm ở Identity. Flutter gửi hai refresh, kết quả đọc [true, false]. Một request lỗi dù phiên đã phục hồi. Dashboard có refreshPromise dùng chung. Không cần nới quy tắc dùng một lần của Backend.

**Sửa và kiểm lại.** Chia sẻ Future refresh theo phiên, kiểm tra token đã đổi khi 401 đến trễ, giới hạn retry một lần, không dùng token của tài khoản mới cho request cũ. Kiểm hai GET đồng thời, 401 đến muộn, logout xen giữa và lỗi tạm thời. Kỳ vọng một refresh và cả hai GET thành công khi phiên hợp lệ.

## Checkpoint 3 · Kết luận và giới hạn

- M4-04 và M4-05 cần kiểm lại sau sửa. Giữ bằng chứng M4-06 về loại bỏ ghi lặp 1/1/1 và quyết định M4-07 local. Các ca mới không chứng minh lỗi phát sinh từ cleanup. Không xóa thêm callback hoặc logic giữ phiên. M4-ANA01 vẫn là việc riêng.
- Không thay đổi schema, API, kiến trúc hoặc source. Chưa đo tải, chạy APK hay xác nhận qua người review thứ hai. Không kết luận có rò rỉ dữ liệu từ các test trạng thái trong bộ nhớ. Không dùng kết quả giả lập thay cho E2E sau sửa.
- Thứ tự đề xuất F01, F02, F03, F04. Sau mỗi bước chạy ca tương ứng và bộ M4. Trước tái duyệt, chạy lại E2E local Web, Mobile và Dashboard, gồm lỗi kho lưu, đồng thời, reload và thu hồi. Nếu hồi quy, hoàn tác riêng thay đổi client tương ứng. Chưa mở M5.

## Checkpoint 4 · Tái kiểm sau sửa ngày 14/12/2026

**Bốn finding đã sửa và đạt kiểm chứng local. M4-08 BLOCKED chờ reviewer khác tác giả.** Kết luận FAIL tại checkpoint 2 áp dụng cho phiên bản trước sửa. Lượt này do cùng trợ lý triển khai và kiểm tra, chưa phải xác nhận độc lập.

| Finding | Thay đổi và bằng chứng mới |
|---|---|
| M4-F01 | A._refreshTokens trả false khi thiếu hoặc bị từ chối refresh, truyền lỗi 500/timeout thay vì xử lý 401 cũ. apiClient.ts:135–166,201 không xóa phiên khi fetch lỗi, đặt hạn 15 giây. Test restore 401 và 500, upload, timeout, stats và logout. Web Chrome kiểm thêm lỗi giả lập rồi phục hồi. |
| M4-F02 | A._acceptSession kiểm phản hồi và chờ lưu một lần trước khi đặt ID và token. B đăng ký callback và phát user sau khi hoàn tất. SharedPreferencesTokenStorage.checked trong token_storage/lib/src/token_storage.dart xử lý false, thử hoàn tác cache. main_development.dart, main_staging.dart, main_production.dart và Web main.dart dùng constructor này. Test lỗi save giữ phiên cũ và Bearer trước đó, không phát phiên thất bại. |
| M4-F03 | B._writeStorage tuần tự hóa storage. A chờ ghi khi refresh. Lỗi ghi được trả cho caller, cặp đã xoay trong bộ nhớ vẫn cho phép logout. Test ghi chậm với logout và đổi tài khoản, lỗi ghi rồi logout. Ca bổ sung trước sửa trả true cho refresh cũ về trong lúc lưu tài khoản mới. Bản cuối vô hiệu hóa request trước khi chờ lưu, ngăn thay đổi phiên chồng nhau. Ca này đã đạt. |
| M4-F04 | A.refreshTokens dùng chung Future trong một phiên. _retryAfterUnauthorized kiểm phiên và token đã đổi, áp dụng cho HTTP và upload. Hai 401 đồng thời hoặc về trễ chỉ refresh một lần. Ca lỗi 500 được phép thử lại, 401 đến sau logout hoặc đổi tài khoản không phát lại request. |

### Bằng chứng chạy lại

- Flutter Mobile chạy flutter test --no-pub --reporter expanded --concurrency=1 với M4_GATEWAY_URL=http://127.0.0.1:35851/api/v1. 35 đạt, 10 bỏ qua vì không có cấu hình M1/M2/M19. Trong đó session_recovery_test.dart có 13 ca. dart analyze ba file test M4 đã sửa không báo vấn đề.
- Identity TestSessionPostgres và TestRemainingSeconds đạt 2/2, có kiểm Miniredis retry. Đối chiếu GoApiClient 6fa7f28 với bản cuối 2/2, ID giữ nguyên, SQL tăng 5 hàng và 5 revoked. Đã dừng fixture.
- Dashboard node --test test/session.test.mjs 6/6, tsc --noEmit, ESLint và Vite build đạt. Có cảnh báo kích thước bundle. Chrome khác cổng đăng nhập, reload, logout lỗi 500 giữ ba mục, thử lại 200 xóa phiên và reload về /login.
- Flutter Web debug build đạt. Chrome ghi user_access_token một lần. Chặn riêng me và refresh bằng Playwright để trả 401 rồi 500, storage không đổi. Bỏ chặn và reload nhận me 200 thật. Miniredis lỗi cho logout 500, phục hồi và retry 200, reload về /auth. PNG /auth khớp M4-07. [Ảnh khi lỗi](../evidence/M4-08/error.png) khác 2.511 pixel trong vùng x=1079–1263, y=156–420 của mục gợi ý tài khoản thử, ngoài vùng thông báo và nút thử lại.
- Flutter analyze các file liên quan chưa sạch. M4-ANA01 còn lỗi dependency Flutter, kIsWeb, kiểu trả về getProfile và createComment. Nhánh login/register đã dùng kiểu trả về xác định. Không chạy APK, không kiểm mất điện hoặc hỏng ổ đĩa thực. Không thay Backend, schema hoặc contract HTTP trong lần sửa này.
- Tái duyệt độc lập cần xác nhận ít nhất một ca đồng thời hoặc lưu lỗi bằng test mới, kiểm lại thay đổi Git và quyết định M4-08 trước khi mở M5.

### Cập nhật sau checkpoint 4 · 14/12/2026

M4-ANA01 đã xử lý lỗi import và kiểu dữ liệu, gồm test cũ gọi class không tồn tại. Xem MIGRATION_TASKS.md. Analyzer package còn 152 info, không còn error hay warning. Không thay kết luận chờ reviewer độc lập của M4-08.

## Checkpoint 5 · 14/12/2026 · Tái kiểm logout và Dashboard

### M4-F05 · High · M4-04/05 · NV09 · Đồng bộ logout với refresh

- Flutter packages/api_repository/lib/src/go_api_client.dart:333–365,887–925,997–1008 và frontend/admin_dashboard/src/services/apiClient.ts:134,202–208,251–264. Trước sửa HTTP giả lập thấy logout đã gửi nhưng Flutter vẫn có thể xoay token. Dashboard thử hai thứ tự đều không đạt. Đây là lỗi đồng bộ client, chưa có bằng chứng rò rỉ dữ liệu thực.
- Logout đợi refresh hiện có, ngăn lượt mới khi đang đăng xuất, dùng token hiện hành và vẫn cho phép retry của chính logout. Giải phóng trạng thái chờ khi gặp lỗi. Phạm vi đồng bộ trong một client, chưa kiểm nhiều tab hoặc nhiều thiết bị cùng lúc.
- Mobile test/session_recovery_test.dart và test/integration/m4_session_test.dart. Flutter 37 đạt, 10 bỏ qua theo cấu hình. Gateway local thật xác nhận logout 401, refresh 200, logout 200, dùng lại cả hai refresh token đều 401. Mobile bundle debug và Web debug build đạt. Chrome Web đăng nhập ghi một lần, giữ phiên khi me 401 rồi refresh 500 giả lập. Reload me thật 200. Logout 500 giữ phiên và retry 200 xóa phiên. Không build APK.
- Dashboard test/session.test.mjs và Chrome. Dùng yêu cầu biểu đồ để giữ phản hồi 401 nền, không giữ stats của ProtectedLayout vì UI chưa được phép hiển thị ở bước đó. Khi logout trước, không phát refresh. Khi refresh trước, chờ phản hồi rồi gửi đúng token mới. Mỗi ca có một logout 200 qua Gateway thật và ba mục lưu phiên được xóa.

### M4-F01b · High · M4-04/05 · NV09 · Lỗi khi mở lại Dashboard

- frontend/admin_dashboard/src/App.tsx:20–72 và src/services/apiClient.ts:135–166,224–226. Khi kiểm tra stats 401 và refresh 500, API client giữ dữ liệu nhưng catch của ProtectedLayout xóa ba mục và chuyển về đăng nhập. Test client đơn lẻ tại checkpoint 4 không bao phủ lớp giao diện này.
- Đã phân biệt từ chối xác thực hoặc quyền với lỗi tạm thời. Người dùng chỉ có thể thử lại trong lúc chưa xác minh được quyền. Chrome với phản hồi giả lập kiểm đủ ba giá trị không đổi, không render header quản trị, bấm Thử lại với Gateway thật thành công. Kiểm lại stats 403 chuyển về login, không hiển thị nội dung quản trị và không còn phiên.
- Node 10/10, tsc --noEmit, ESLint và Vite build đạt. Cảnh báo kích thước bundle vẫn còn. Nếu có hồi quy, hoàn tác riêng thay đổi client liên quan và mở lại finding. Không thay API, schema hoặc Backend.

**M4-08 giữ BLOCKED** vì đây là tự kiểm sau sửa. Chưa có xác nhận độc lập. Chưa triển khai M5.

## Checkpoint 6 · 14/12/2026 · Ba phiên của cùng tài khoản

Bổ sung bằng chứng cho NV05 và NV09 trên Flutter VM và Gateway local. Không thay source hoặc cấu hình dự án. Chạy qua Identity, PostgreSQL 16.6 và Miniredis của M4-05, dữ liệu thử có tên riêng cho lượt này. Bài thử tạm tại %TEMP%/m408-sessions-d4f264bf089d406281eeff2cf4d123a7 gồm session_orders_test.dart và check.go. Để tái hiện, dùng ba GoApiClient riêng với cùng email fixture. Kiểm các ID bằng nhau, giữ token trong bộ nhớ của test và không in token.

| Phiên | Thứ tự | Quan sát |
|---|---|---|
| A | register, bắt đầu refresh, gọi logout trước khi chờ refresh | refresh 200, logout 200, client đã xóa refresh token |
| B | login, đặt access fixture hết hiệu lực, bắt đầu logout rồi gọi refresh tay | Refresh tay trả false, logout 401, chỉ một refresh 200 cho retry, logout 200 |
| C | login cùng lúc với hai phiên trên, đợi A và B kết thúc rồi refresh, GET me, logout | 200 ở cả ba bước. Hai lần đăng xuất trước không hủy phiên C |

Sau logout cuối, gọi refresh với từng giá trị ban đầu và sau rotation đều nhận 401. SQL lọc theo email thử, đếm số hàng, số revoked và số hash khác nhau trong refresh_tokens lần lượt 6, 6 và 6. Flutter 1/1 đạt. Đã dừng các service và cụm thử. Kết quả do trợ lý triển khai kiểm tra, phần tái duyệt của agent độc lập được ghi riêng.

## Checkpoint 7 · 14/12/2026 · Kết luận độc lập FAIL

Đã có [báo cáo của agent độc lập](M4_INDEPENDENT_REVIEW.md). Thay trạng thái chờ reviewer bằng FAIL do M4-F06. Mở lại phần Dashboard của M4-04 và M4-05. Bằng chứng ba phiên thành công không phủ lỗi ghi một phần vào localStorage. Xem MIGRATION_TASKS.md mục M4-F06 trước khi triển khai.
