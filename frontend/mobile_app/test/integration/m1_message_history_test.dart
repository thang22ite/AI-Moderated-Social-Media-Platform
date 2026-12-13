import 'dart:async';

import 'package:api_repository/api_repository.dart';
import 'package:database_client/database_client.dart';
import 'package:flutter_test/flutter_test.dart';

class _DelayedHistoryClient extends GoApiClient {
  _DelayedHistoryClient({required super.baseUrl});

  final snapshot = Completer<List<dynamic>>();
  final release = Completer<void>();

  @override
  Future<List<dynamic>> getMessages(
    String id, {
    int limit = 50,
    int offset = 0,
  }) async {
    final page = await super.getMessages(id, limit: limit, offset: offset);
    snapshot.complete(page);
    await release.future;
    return page;
  }
}

void main() {
  const url = String.fromEnvironment('M1_GATEWAY_URL');
  test('A live Go message survives an older HTTP history page', () async {
    final receiver = _DelayedHistoryClient(baseUrl: url);
    final sender = GoApiClient(baseUrl: url);
    final suffix = DateTime.now().microsecondsSinceEpoch;
    await receiver.register(
      email: 'rx_$suffix@example.test',
      password: 'fixture-password-2026',
      username: 'rx_$suffix',
    );
    final connected = receiver.webSocketStream.firstWhere(
      (event) => event['status'] == 'connected',
    );
    receiver.connectWebSocket();
    addTearDown(receiver.disconnectWebSocket);
    await connected.timeout(const Duration(seconds: 5));
    await sender.register(
      email: 'tx_$suffix@example.test',
      password: 'fixture-password-2026',
      username: 'tx_$suffix',
    );
    final chat = await sender.createConversation(
      type: 'one-on-one',
      name: '',
      participantIds: [receiver.currentUserId!],
    );
    final id = chat['id'] as String;
    final db = GoDatabaseClient(goApiClient: receiver);
    final received = Completer<String>();
    db.onMessagesUpdates(
      conversationId: id,
      callback: (change) {
        received.complete(change.newRecord['id'] as String);
      },
    );
    final page = db.messagesOf(chatId: id).first;
    try {
      expect(
        await receiver.snapshot.future.timeout(const Duration(seconds: 5)),
        isEmpty,
      );
      final sent = await sender.sendMessage(
        conversationId: id,
        content: 'during history',
      );
      expect(
        await received.future.timeout(const Duration(seconds: 5)),
        sent['id'],
      );
      receiver.release.complete();
      expect((await page).single.id, sent['id']);
      expect((await db.messagesOf(chatId: id).first).single.id, sent['id']);
      final stored = (await sender.getMessages(
        id,
      )).cast<Map<String, dynamic>>();
      expect(stored.single['id'], sent['id']);
    } finally {
      if (!receiver.release.isCompleted) receiver.release.complete();
    }
  }, skip: url.isEmpty);
}
