import 'dart:convert';

import 'package:http/http.dart' as http;

class GatewayTrace extends http.BaseClient {
  final transport = http.Client();
  late http.BaseRequest request;
  late int status;
  late Map<String, dynamic> envelope;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest req) async {
    final res = await transport.send(req);
    final bytes = await res.stream.toBytes();
    request = req;
    status = res.statusCode;
    envelope = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    return http.StreamedResponse(
      Stream.value(bytes),
      status,
      headers: res.headers,
    );
  }

  @override
  void close() => transport.close();
}
