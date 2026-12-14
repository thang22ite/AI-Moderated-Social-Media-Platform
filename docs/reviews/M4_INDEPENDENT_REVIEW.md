# M4-08 · Review độc lập ngày 14/12/2026

**FAIL** trong phạm vi local NV05 email/mật khẩu và NV09 phiên. Mở lại M4-04, M4-05 cho Dashboard do M4-F06. Giữ M4-08 chưa đạt. NV06–08 DEFERRED.

## Checkpoint 1 · Phạm vi và mã nguồn

Reviewer độc lập với tác giả bản sửa. Kiểm working tree trên HEAD `6fa7f28` bằng git status, diff, diff --stat, diff --check và đọc thêm file mới chưa track. Diff check chỉ cảnh báo CRLF ở tài liệu. SHA-256 của `frontend/admin_dashboard/src/services/apiClient.ts` là `894EE3CC9EB3A930CF0CE1236083CE57238DD8C29E64F14C055617CAD59204D6`. Identity đã có ở HEAD. Thay đổi Gateway CORS và Web ngoài luồng phiên không được dùng để kết luận M4.

Đối chiếu MIGRATION_PLAN M4, MIGRATION_TASKS M4-01–08, MIGRATION_PROGRESS, MODULE_INVENTORY, ARCHITECTURE, BUSINESS_LOGIC và FE_BE_RESPONSIBILITY NV05/NV09, API_CONTRACT phần M4 ngày 13/12, CLEANUP_REPORT M4-C01, M4_REVIEW checkpoint 1–5 và M4_REPRO. Dùng phụ lục hợp đồng và handler hiện tại khi mô tả NV09 cũ nói logout bỏ qua lỗi SQL/Redis.

- Gốc `legacy_docs/legacy_packages/supabase_authentication_client/lib/src/supabase_authentication_client.dart:42–61,121–147,191–207` giao xác thực cho SDK và dọn phiên provider. `legacy_docs/legacy_packages/powersync_repository/lib/src/powersync_repository.dart:41–52` đọc phiên SDK.
- Đích `backend/services/identity/internal/service/auth_service.go:57–178` tạo tài khoản, kiểm mật khẩu và cấp phiên. `internal/repository/identity_repo.go:46–95,175–188,197–275` tách lưu refresh khỏi transaction tạo tài khoản, khóa hàng khi xoay và lưu hash. `internal/handler/auth_handler.go:135–164` trả lỗi khi SQL hoặc ghi blacklist lỗi. Không thấy thay đổi schema cần hoàn tác.
- Flutter `frontend/mobile_app/packages/api_repository/lib/src/go_api_client.dart:305–365,887–945` chờ lưu trước khi nhận phiên, chia sẻ refresh, chặn refresh cạnh tranh với logout. Adapter GoAuthenticationClient tuần tự hóa ghi/xóa. Constructor checked kiểm kết quả ghi SharedPreferences. Dashboard `frontend/admin_dashboard/src/App.tsx:21–70` chặn nội dung và cho thử lại sau lỗi tạm thời.

## Checkpoint 2 · Thử nghiệm tự chạy

- Từ `frontend/mobile_app`, chạy `flutter --no-version-check test --no-pub --reporter expanded test/session_recovery_test.dart test/session_token_storage_test.dart test/gateway_refresh_timeout_test.dart`. **25/25 đạt** sau khi chạy ngoài sandbox do Git chặn SDK khác chủ sở hữu. Kiểm F01 lỗi tạm thời, F02 lỗi ghi login/register, F03 ghi chậm xen logout hoặc đổi tài khoản, F04 hai 401 đồng thời và về trễ, F05 logout xen refresh. Log có xác nhận ca lỗi ghi sau xoay vẫn cho phép logout.
- Từ `frontend/admin_dashboard`, chạy `node --test test/session.test.mjs`. **10/10 đạt** gồm cả hai thứ tự F05, refresh 500, timeout, 401 và 403 cho stats và logout. F01b có bằng chứng tầng client và đọc ProtectedLayout. Bộ Node không render React. Đã kiểm sự hiện diện và hash ba PNG trong docs/evidence/M4-07 và M4-08, không dùng ảnh để kết luận thu hồi phiên.

## Checkpoint 3 · M4-F06 · High · NV09 · M4-04, M4-05, M4-08

**Dashboard có thể xác nhận logout bằng cặp token lệch sau lỗi ghi.** `frontend/admin_dashboard/src/services/apiClient.ts:158–160` ghi access trước refresh. Khi lần ghi thứ hai ném lỗi, lần logout kế tiếp tại dòng 251–264 đọc refresh cũ và apiRequest lấy access mới. `frontend/admin_dashboard/src/components/Layout.tsx:205–218` cho thử lại rồi xóa local sau thành công. Đây là rủi ro trong mã hiện tại, chưa quy nguyên nhân cho cleanup.

**Đã tái hiện độc lập** bằng Node qua stdin, TypeScript biên dịch trong bộ nhớ, fetch và localStorage giả. Để lặp lại, dùng phần nạp module của `frontend/admin_dashboard/test/session.test.mjs:1–10` từ thư mục Dashboard với đường dẫn đọc file `src/services/apiClient.ts` tương đối theo cwd. Thêm đoạn sau và chạy Node ở chế độ module. Chỉ dùng giá trị giả.

```js
const store = new Map([['admin_token','a'], ['admin_refresh_token','r'], ['admin_user','user']]);
globalThis.localStorage = {
  getItem: k => store.get(k), removeItem: k => store.delete(k),
  setItem(k,v) {
    if (k === 'admin_refresh_token') throw new DOMException('full','QuotaExceededError');
    store.set(k,v);
  }
};
globalThis.fetch = async (url, opts) => {
  if (url.endsWith('/refresh')) return Response.json({data:{access_token:'b',refresh_token:'next'}});
  if (opts.headers.Authorization === 'Bearer a') return Response.json({code:30001},{status:401});
  if (!url.endsWith('/logout')) throw Error();
  console.log('new bearer?', opts.headers.Authorization === 'Bearer b',
    'body has rotated refresh?', JSON.parse(opts.body).refresh_token === 'next');
  return Response.json({data:{logged_out:true}});
};
for (let i=1; i<=2; i++) {
  try {
    await authApi.logout(store.get('admin_refresh_token'));
    console.log('logout resolved',i);
  } catch (e) { console.log('failed',i,e.name); }
}
```

Kết quả quan sát trên mock

```text
failed 1 QuotaExceededError
new bearer? true body has rotated refresh? false
logout resolved 2
```

**Hệ quả suy từ source Go.** `backend/services/identity/internal/repository/identity_repo.go:183–188` chỉ cập nhật dòng khớp hash và user chưa thu hồi, bỏ số dòng bị ảnh hưởng. Token cũ đã bị thu hồi lúc xoay nên UPDATE có thể tác động 0 dòng mà không báo lỗi. Handler có thể trả thành công sau khi chặn access, trong khi refresh vừa cấp vẫn còn hiệu lực. Không đo SQL ở ca này. Không kết luận có lộ token hay có sự cố trên thiết bị thật.

**Cách sửa và nghiệm thu.** Giữ cặp mới cùng nhau trong bộ nhớ theo phiên ngay sau xoay, dùng cả hai khi thử lại logout. Lưu cặp bền vững bằng một lần ghi có xử lý tương thích khóa cũ, báo lỗi ghi và tránh đọc cặp lệch. Thêm test lỗi ở từng lần ghi, kiểm body và Bearer cùng phiên, thử lại sau lỗi, reload và logout xen refresh. Xác nhận qua Gateway rằng refresh vừa cấp bị từ chối sau logout và SQL đã thu hồi đúng dòng. Chạy lại các bộ trên trước tái duyệt.

## Checkpoint 4 · Rollback và giới hạn

Giữ phát hành tại checkpoint trước. Chưa triển khai nên chưa cần rollback thực tế. Nếu đã đưa lên môi trường thử, khôi phục riêng bundle Dashboard đã kiểm chứng, giữ Identity, dữ liệu và phiên hợp lệ. Không dùng HEAD làm bằng chứng bản an toàn vì nhánh ghi tách rời đã có sẵn. Quay lui bundle không tự thu hồi token đã cấp. Cần đối soát và thu hồi đúng phiên thử bị ảnh hưởng, kiểm lại đăng nhập, xoay và logout.

Không chạy lại PostgreSQL, Redis, Chrome, APK hay tài khoản ngoài trong lượt độc lập. Kết quả fixture do nhóm chính cung cấp cho ba phiên với 6/6 dòng revoked thuộc luồng khác, không bao phủ lỗi ghi Dashboard. Chưa xác nhận tương thích phiên Supabase, ảnh APK cũ hay rollback triển khai. Chỉ sửa báo cáo này.

## Checkpoint 5 · Tái duyệt độc lập sau sửa M4-F06 · 14/12/2026

**PASS_WITH_NOTES** cho M4-08 local NV05 và NV09 trên bản sửa. Kết luận này thay FAIL của checkpoint 1–4 trên snapshot cũ. M4-F06 đạt cho M4-04 và M4-05. NV06–08 tiếp tục DEFERRED.

- Kiểm diff Dashboard, git diff --check -- src đạt. SHA-256 mới của `frontend/admin_dashboard/src/services/apiClient.ts` là `ABB8A171758DF78C65E563AD7E022B0DECC5671B9E986D6493981315C72F5EBE`. Dòng 136–193 đọc khóa cũ và ghi cặp cùng user một lần vào admin_session. Dòng 198–232 giữ cặp đã xoay trong RAM và thử lưu sessionStorage khi ghi bền vững lỗi. Dòng 264–289,318–336 kiểm phiên, dùng cặp hiện hành và xóa sau xác nhận. Login, Layout, ProtectedLayout cùng qua helper. Tìm trong src chỉ thấy apiClient.ts còn đọc khóa cũ.
- Tự chạy `node --test test/session.test.mjs` tại frontend/admin_dashboard, **15/15 đạt**. Có ca phiên cũ, lỗi ghi, đổi tài khoản, reload, hai thứ tự logout/refresh và lỗi tạm thời. Không dùng nguyên probe checkpoint 3 vì khóa ghi và chữ ký logout đã đổi.
- Tự chạy thêm hai probe Node qua stdin với module TypeScript biên dịch trong RAM. Tạo phiên giả, ép hai lần logout đầu trả 401, mỗi lần refresh trả cặp kế tiếp và ghi localStorage ném QuotaExceededError. Lần logout thứ ba trả 500/90001, lần thứ tư trả logged_out=true. Kiểm body và Bearer khớp cặp mới nhất cho mỗi logout, kiểm cặp còn nguyên sau 500 và xóa sau thành công. Biến thể A làm cả sessionStorage ghi lỗi và giữ module. Biến thể B cho sessionStorage ghi được, nạp mới module sau từng lần lỗi. **2/2 đạt**, mỗi biến thể 2 refresh và 4 logout. Đây là HTTP và storage giả.
- Bằng chứng bổ sung từ người chạy fixture chính, không phải lượt chạy độc lập của reviewer. Chrome bản dashboard406atomic qua Gateway và PostgreSQL, chèn 401 và lỗi ghi admin_session, retry ngay hoặc reload cùng tab đều gửi đúng cặp mới, logout 200 và xóa phiên. Các refresh cũ/mới đều bị từ chối, SQL 4 hash riêng đã thu hồi, phiên độc lập vẫn xoay được. M4-F05 và F01b đạt khi chạy lại. Fixture đã dừng.

**Giới hạn và rollback.** Nếu cả hai kho trình duyệt đều từ chối ghi, cặp mới chỉ còn trong RAM khi tab còn mở. Chưa bảo đảm phục hồi qua đóng tab, đồng bộ nhiều tab hoặc lỗi đọc storage. Không mở rộng sang APK hay dữ liệu Supabase thật. Bundle cũ chỉ đọc bộ khóa cũ nên rollback sau chuyển sang admin_session có thể yêu cầu đăng nhập lại. Giữ bundle tương thích và kiểm phiên trước khi quay lui, không dựng lại bộ khóa rời từ dữ liệu có thể đã hết hiệu lực. Không thay đổi schema hay triển khai trong lượt duyệt.
