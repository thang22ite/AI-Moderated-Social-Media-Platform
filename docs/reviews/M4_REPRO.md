# M4-08 · Ca tái hiện bổ sung

Các đoạn dưới lưu hiện trạng trước sửa. Sau sửa dùng frontend/mobile_app/test/session_recovery_test.dart, session_token_storage_test.dart, gateway_refresh_timeout_test.dart và frontend/admin_dashboard/test/session.test.mjs. Đặc biệt không chạy nguyên ca delayed refresh cũ vì nó đợi logout trước khi cho phép ghi hoàn tất. Logout hiện chờ ghi, nên test mới khởi động logout, mở chốt ghi rồi mới đợi cả hai tác vụ.

Chỉ dùng fixture giả. Các test dưới đây độc lập với 12 test hiện có. Chạy từ thư mục được ghi dưới đây. Không ghi file vào source ứng dụng.

## Flutter Mobile và Web dùng chung adapter

Từ frontend/mobile_app, lưu khối Dart dưới đường dẫn tạm kết thúc bằng _test.dart, chạy flutter test --no-pub --reporter expanded kèm đường dẫn đó. Năm ca kỳ vọng hành vi sau sửa, cả năm thất bại trên bản đã review. Không in giá trị token thật. Ca ghi chậm kiểm interface storage bất đồng bộ, chưa đo trên plugin thiết bị.

```dart
import 'dart:async';
import 'package:api_repository/api_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_authentication_client/go_authentication_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:token_storage/token_storage.dart';

const saved='{"access":"old","refresh":"r"}';
const pair='{"data":{"access_token":"new","refresh_token":"rotated","user":{"id":"one"}}}';
http.Response expired()=>http.Response('{"code":30001,"message":"expired"}',401);
GoApiClient apiFor(Future<http.Response> Function(http.Request) handler)=>GoApiClient(baseUrl:'http://127.0.0.1/api/v1',client:MockClient(handler));
void main(){
 test('restore after transient refresh failure',()async{
  var reads=0;
  final store=InMemoryTokenStorage();await store.saveToken(saved);
  final api=apiFor((req)async{reads++;return req.url.path.endsWith('/refresh')?http.Response('{"code":90001}',500):expired();});
  GoAuthenticationClient(goApiClient:api,tokenStorage:store);
  await pumpEventQueue();
  expect(reads,2);
  print('retained after refresh 500: ${await store.readToken()!=null}');
  expect(await store.readToken(),saved,reason:'transient error should preserve storage');
 });
 for(final op in ['login','register']){
 test('storage throws at $op',()async{
  final api=apiFor((req)async=>http.Response(pair,200));
  final auth=GoAuthenticationClient(goApiClient:api,tokenStorage:SharedPreferencesTokenStorage(read:()async=>null,save:(_)async=>throw StateError('write failed'),clear:()async{}));
  await expectLater(op=='login'?auth.logInWithPassword(email:'one@example.test',password:'fixture'):auth.signUpWithPassword(email:'one@example.test',password:'fixture',username:'one',fullName:'One'),throwsA(isA<Exception>()));
  print('anonymous=${(await auth.user.first).isAnonymous}, client id set=${api.currentUserId!=null}, access set=${api.accessToken!=null}, refresh set=${api.refreshToken!=null}');
  expect(api.currentUserId==null && api.accessToken==null && api.refreshToken==null,isTrue);
 });}
 test('delayed refresh save and logout',()async{
  final gate=Completer<void>();
  String? state;
  final api=apiFor((req)async=>http.Response(req.url.path.endsWith('/refresh')?pair:'{"data":{"logged_out":true}}',200));
  final auth=GoAuthenticationClient(goApiClient:api,tokenStorage:SharedPreferencesTokenStorage(read:()async=>null,save:(v)async{await gate.future;state=v;},clear:()async{state=null;}));
  api.setTokens(access:'old',refresh:'r',connect:false);
  final rotation=api.refreshTokens();await pumpEventQueue();
  await auth.logOut();expect(state,isNull);gate.complete();await rotation;await pumpEventQueue();
  print('storage empty after pending write: ${state==null}');
  expect(state==null,isTrue);
 });
 test('two concurrent 401s',()async{
  int hits=0;
  final gate=Completer<void>();
  final api=apiFor((req)async{
   if(req.url.path.endsWith('/refresh')){
    final n=++hits;await gate.future;
    return n==1?http.Response(pair,200):http.Response('{"code":30002}',401);
   }
   return req.headers['Authorization']=='Bearer new'?http.Response('{"data":{"id":"one"}}',200):expired();
  })..setTokens(access:'old',refresh:'r',connect:false);
  Future<bool> read()async{try{await api.getProfile('me');return true;}on ApiException{return false;}}
  final both=Future.wait([read(),read()]);await pumpEventQueue();gate.complete();
  final result=await both;print('refresh requests=$hits reads=$result');
  expect(result,[true,true]);expect(hits,1);
 });
}

```

## Dashboard

Từ frontend/admin_dashboard, chạy khối JavaScript bằng Node qua stdin. Dùng TypeScript cài trong dự án. Chỉ thay biến môi trường của Vite trong bộ nhớ. Hai ca đều giả lập 401 rồi refresh 500. Kỳ vọng giữ đủ ba mục và không chuyển trang trong cả hai ca.

```js
const ts=require("typescript"), fs=require("fs");
const source=fs.readFileSync("src/services/apiClient.ts","utf8").replace("import.meta.env.VITE_API_URL","undefined");
const js=ts.transpileModule(source,{compilerOptions:{target:ts.ScriptTarget.ES2022,module:ts.ModuleKind.CommonJS}}).outputText;
const mod={};new Function("exports",js)(mod);
const store=new Map();
global.localStorage={getItem:k=>store.get(k)||null,removeItem:k=>store.delete(k),setItem:(k,v)=>store.set(k,v)};
global.window={location:{pathname:"/dashboard",href:"/dashboard"}};
global.fetch=async url=>url.endsWith("/auth/refresh")?Response.json({code:90001},{status:500}):Response.json({code:30001},{status:401});
(async()=>{for (const ep of ["/admin/dashboard/stats","/auth/logout"]){
store.set("admin_token","a");store.set("admin_refresh_token","b");store.set("admin_user","c");
window.location.href="/dashboard";
try{await mod.apiRequest(ep,{method:ep.endsWith("logout")?"POST":"GET"});}catch(e){console.log(ep,"storage size",store.size,"redirect",window.location.href);}
}})();
```
