import 'dart:async';

import 'package:api_repository/api_repository.dart';
import 'package:database_client/database_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared/shared.dart';

class _Api extends Mock implements GoApiClient {}

Map<String, dynamic> _record(String id, int second) => {
  'id': id,
  'conversation_id': 'chat',
  'message': id,
  'created_at': DateTime.utc(2026, 1, 1, 0, 0, second).toIso8601String(),
};

void main() {
  for (final overlap in [false, true]) {
    test('History merges realtime with snapshot overlap=$overlap', () async {
      final api = _Api();
      final events = StreamController<Map<String, dynamic>>.broadcast(
        sync: true,
      );
      addTearDown(events.close);
      final requestStarted = Completer<void>();
      final response = Completer<List<dynamic>>();
      when(() => api.webSocketStream).thenAnswer((_) => events.stream);
      when(() => api.getMessages('chat')).thenAnswer((_) {
        requestStarted.complete();
        return response.future;
      });
      final database = GoDatabaseClient(goApiClient: api);
      final seen = <String>[];
      database.onMessagesUpdates(
        conversationId: 'chat',
        callback: (change) => seen.add(change.newRecord['id'] as String),
      );
      final first = StreamIterator(database.messagesOf(chatId: 'chat'));
      final second = StreamIterator(database.messagesOf(chatId: 'chat'));
      addTearDown(first.cancel);
      addTearDown(second.cancel);
      final pages = Future.wait([first.moveNext(), second.moveNext()]);
      await requestStarted.future;
      final live = _record('live', 2);
      events
        ..add({'event': 'new_message', 'message': live})
        ..add({
          'event': 'message_deleted',
          'conversation_id': 'chat',
          'message_id': 'deleted',
        })
        ..add({
          'event': 'message_updated',
          'message': {..._record('old', 1), 'message': 'edited'},
        });
      response.complete([
        _record('old', 1),
        _record('deleted', 0),
        if (overlap) live,
      ]);
      expect(await pages, [true, true]);
      for (final page in [first.current, second.current]) {
        expect(page.map((m) => m.id), ['live', 'old']);
        expect(page.last.message, 'edited');
      }
      events.add({'event': 'new_message', 'message': _record('after', 3)});
      expect(await first.moveNext(), isTrue);
      expect(first.current.first.id, 'after');
      final reopened = await database.messagesOf(chatId: 'chat').first;
      expect(reopened.map((m) => m.id), ['after', 'live', 'old']);
      expect(seen, ['live', 'after']);
      verify(() => api.getMessages('chat')).called(1);
    });
  }

  test('Failed history load still delivers subsequent live messages', () async {
    final api = _Api();
    final events = StreamController<Map<String, dynamic>>();
    addTearDown(events.close);
    when(() => api.webSocketStream).thenAnswer((_) => events.stream);
    when(() => api.getMessages('chat')).thenThrow(StateError('offline'));
    final db = GoDatabaseClient(goApiClient: api);
    final pages = StreamIterator<List<Message>>(db.messagesOf(chatId: 'chat'));
    addTearDown(pages.cancel);
    expect(await pages.moveNext(), isTrue);
    expect(pages.current, isEmpty);
    events.add({'event': 'new_message', 'message': _record('after', 3)});
    expect(await pages.moveNext(), isTrue);
    expect(pages.current.single.id, 'after');
  });
}
