import 'dart:async';

import 'package:api_repository/api_repository.dart';
import 'package:database_client/database_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared/shared.dart';
import 'package:user_repository/user_repository.dart';

class _ApiClient extends Mock implements GoApiClient {}

void main() {
  test('Share deleted before HTTP response skips preview and cache', () async {
    final api = _ApiClient();
    final events = StreamController<Map<String, dynamic>>.broadcast(sync: true);
    addTearDown(events.close);
    final response = Completer<Map<String, dynamic>>();
    when(() => api.webSocketStream).thenAnswer((_) => events.stream);
    when(() => api.getMessages('chat')).thenAnswer((_) async => []);
    when(
      () => api.sharePost(postId: 'post', recipientId: 'receiver'),
    ).thenAnswer((_) => response.future);
    final db = GoDatabaseClient(goApiClient: api);
    expect(await db.messagesOf(chatId: 'chat').first, isEmpty);
    final sending = db.sharePost(
      id: 'post',
      sender: const User(id: 'sender'),
      receiver: const User(id: 'receiver'),
      sharedPostMessage: Message(),
    );
    events.add({
      'event': 'message_deleted',
      'conversation_id': 'chat',
      'message_id': 'm',
    });
    response.complete({
      'conversation_id': 'chat',
      'message': {
        'id': 'm',
        'conversation_id': 'chat',
        'shared_post_id': 'post',
      },
    });
    await sending;
    verifyNever(() => api.getPost('post'));
    expect(await db.messagesOf(chatId: 'chat').first, isEmpty);
  });
  for (final previewFails in [false, true]) {
    test(
      'Deletion wins over HTTP and WS previews (failure=$previewFails)',
      () async {
        final api = _ApiClient();
        final events = StreamController<Map<String, dynamic>>.broadcast(
          sync: true,
        );
        final preview = Completer<Map<String, dynamic>>();
        final bothStarted = Completer<void>();
        var requests = 0;
        const record = {
          'id': 'm',
          'conversation_id': 'chat',
          'type': 'post_share',
          'shared_post_id': 'post',
        };
        when(() => api.webSocketStream).thenAnswer((_) => events.stream);
        when(() => api.getMessages('chat')).thenAnswer((_) async => []);
        when(
          () => api.sharePost(postId: 'post', recipientId: 'receiver'),
        ).thenAnswer(
          (_) async => {'conversation_id': 'chat', 'message': record},
        );
        when(() => api.getPost('post')).thenAnswer((_) {
          if (++requests == 2) bothStarted.complete();
          return preview.future;
        });
        final db = GoDatabaseClient(goApiClient: api);
        final initial = Completer<void>();
        final updates = <List<Message>>[];
        final callbacks = <String>[];
        addTearDown(events.close);
        final subscription = db.messagesOf(chatId: 'chat').listen((page) {
          updates.add(page);
          if (!initial.isCompleted) initial.complete();
        });
        addTearDown(subscription.cancel);
        db.onMessagesUpdates(
          conversationId: 'chat',
          callback: (change) {
            callbacks.add(change.newRecord['id'] as String);
          },
        );
        await initial.future;
        final sending = db.sharePost(
          id: 'post',
          sender: const User(id: 'sender'),
          receiver: const User(id: 'receiver'),
          sharedPostMessage: Message(),
        );
        events.add({'event': 'new_message', 'message': record});
        await bothStarted.future;
        events
          ..add({
            'event': 'message_deleted',
            'conversation_id': 'chat',
            'message_id': 'm',
          })
          ..add({
            'event': 'new_message',
            'message': {
              'id': 'other',
              'conversation_id': 'chat',
              'type': 'text',
            },
          });
        if (previewFails) {
          preview.completeError(StateError('preview unavailable'));
        } else {
          preview.complete({
            'id': 'post',
            'user_id': 'sender',
            'caption': 'preview',
          });
        }
        await sending;
        await Future<void>.delayed(Duration.zero);
        expect(callbacks, ['other']);
        expect(
          updates.expand((page) => page).any((item) => item.id == 'm'),
          isFalse,
        );
        expect((await db.messagesOf(chatId: 'chat').first).single.id, 'other');
      },
    );
  }
  for (final wsFirst in [false, true]) {
    test(
      'Share uses server IDs when WS arrives ${wsFirst ? 'first' : 'last'}',
      () async {
        final api = _ApiClient();
        final events = StreamController<Map<String, dynamic>>();
        addTearDown(events.close);
        final response = Completer<Map<String, dynamic>>();
        when(() => api.webSocketStream).thenAnswer((_) => events.stream);
        when(() => api.getMessages('chat')).thenAnswer((_) async => []);
        when(() => api.getPost('post')).thenThrow(StateError('no preview'));
        when(
          () => api.sharePost(
            postId: 'post',
            recipientId: 'receiver',
            message: 'caption',
          ),
        ).thenAnswer((_) => response.future);
        final database = GoDatabaseClient(goApiClient: api);
        final firstPage = Completer<void>();
        final snapshots = <List<Message>>[];
        final sub = database.messagesOf(chatId: 'chat').listen((page) {
          snapshots.add(page);
          if (!firstPage.isCompleted) firstPage.complete();
        });
        addTearDown(sub.cancel);
        await firstPage.future;
        final sending = database.sharePost(
          id: 'post',
          sender: const User(id: 'sender'),
          receiver: const User(id: 'receiver'),
          sharedPostMessage: Message(id: 'local-share'),
          message: Message(id: 'local-caption', message: 'caption'),
        );
        final record = <String, dynamic>{
          'conversation_id': 'chat',
          'id': 'server-share',
          'type': 'post_share',
          'from_id': 'sender',
          'created_at': '2026-01-01T12:00:00Z',
          'shared_post_id': 'post',
        };
        Future<void> deliverHttp() async {
          response.complete({'conversation_id': 'chat', 'message': record});
          await sending;
        }

        Future<void> deliverWs() async {
          final shareReceived = Completer<void>();
          final captionReceived = Completer<void>();
          database.onMessagesUpdates(
            conversationId: 'chat',
            callback: (event) {
              if (event.newRecord['id'] == 'server-share') {
                shareReceived.complete();
              }
              if (event.newRecord['id'] == 'server-caption') {
                captionReceived.complete();
              }
            },
          );
          events
            ..add({'event': 'new_message', 'message': record})
            ..add({
              'event': 'new_message',
              'message': {
                'conversation_id': 'chat',
                'id': 'server-caption',
                'type': 'text',
                'message': 'caption',
                'created_at': '2026-01-01T12:00:01Z',
              },
            });
          await Future.wait([shareReceived.future, captionReceived.future]);
        }

        if (wsFirst) {
          await deliverWs();
          await deliverHttp();
        } else {
          await deliverHttp();
          final cache = await database.messagesOf(chatId: 'chat').first;
          expect(cache.single.id, 'server-share');
          expect(cache.single.sharedPostId, 'post');
          await deliverWs();
        }
        await Future<void>.delayed(Duration.zero);
        expect(snapshots.last.map((item) => item.id), [
          'server-caption',
          'server-share',
        ]);
        for (final page in snapshots) {
          final ids = page.map((item) => item.id).toList();
          expect(ids.toSet(), hasLength(ids.length));
          expect(ids, everyElement(isIn(['server-share', 'server-caption'])));
        }
        verify(() => api.getMessages('chat')).called(1);
      },
    );
  }
}
