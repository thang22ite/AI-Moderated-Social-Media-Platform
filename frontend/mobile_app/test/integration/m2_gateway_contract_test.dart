import 'dart:convert';

import 'package:api_repository/api_repository.dart';
import 'package:chats_repository/chats_repository.dart';
import 'package:database_client/database_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'gateway_trace.dart';

void main() {
  const url = String.fromEnvironment('M2_GATEWAY_URL');
  const post = String.fromEnvironment('M1_POST_ID');
  test(
    'M2 Gateway v1 forwards Flutter requests and preserves error codes',
    () async {
      final trace = GatewayTrace();
      addTearDown(trace.close);
      final guest = GoApiClient(baseUrl: url, client: trace);
      final sender = GoApiClient(baseUrl: url, client: trace);
      final reader = GoApiClient(baseUrl: url, client: trace);
      final outsider = GoApiClient(baseUrl: url, client: trace);
      final suffix = DateTime.now().microsecondsSinceEpoch;
      for (final entry in [sender, reader, outsider].asMap().entries) {
        final name = 'm2_${entry.key}_$suffix';
        await entry.value.register(
          email: '$name@example.test',
          username: name,
          password: 'fixture-password-2026',
        );
      }

      void checkRequest(
        GoApiClient actor,
        String method,
        String path, [
        Map<String, dynamic>? body,
      ]) {
        final req = trace.request as http.Request;
        expect(req.method, method);
        expect(req.url, Uri.parse('$url$path'));
        expect(
          req.headers['Authorization'] == 'Bearer ${actor.accessToken}',
          isTrue,
        );
        expect(req.headers['Content-Type'], startsWith('application/json'));
        expect(
          req.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(req.bodyBytes)),
          body,
        );
        expect(trace.status, 200);
        expect(trace.envelope['code'], 20000);
        expect(trace.envelope['message'], isA<String>());
      }

      Future<void> rejected(Future<dynamic> call, int status, int code) async {
        try {
          await call;
          fail('Expected HTTP $status');
        } on ApiException catch (error) {
          expect(trace.status, status);
          expect(trace.envelope['code'], code);
          expect(trace.envelope.containsKey('data'), isFalse);
          expect(error.code, code);
          expect(error.message, trace.envelope['message']);
        }
      }

      final recipient = reader.currentUserId!;
      await rejected(
        guest.sharePost(postId: post, recipientId: recipient),
        401,
        30003,
      );
      expect(trace.request.headers.containsKey('Authorization'), isFalse);
      final result = await sender.sharePost(
        postId: post,
        recipientId: recipient,
      );
      checkRequest(sender, 'POST', '/posts/$post/share', {
        'recipient_id': recipient,
      });
      expect(result, trace.envelope['data']);
      final chat = result['conversation_id'] as String;
      final message = result['message'] as Map<String, dynamic>;
      final id = message['id'] as String;
      expect(message['shared_post_id'], post);
      expect(message['from_id'], sender.currentUserId);
      final path = '/chats/messages/$id';

      await reader.markConversationAsRead('', id);
      checkRequest(reader, 'POST', '$path/read');
      expect(trace.envelope['data'], {'read': true});
      await reader.markConversationAsRead(chat, id);
      checkRequest(reader, 'POST', '/chats/conversations/$chat/read', {
        'message_id': id,
      });
      expect(trace.envelope['data'], {'read': true});

      await rejected(
        reader.addReaction(messageId: 'bad-id', emoji: '👍'),
        400,
        20001,
      );
      await rejected(
        outsider.addReaction(messageId: id, emoji: '👍'),
        403,
        30006,
      );
      await reader.addReaction(
        messageId: id,
        conversationId: chat,
        emoji: '👍',
      );
      checkRequest(reader, 'POST', '$path/reactions', {
        'conversation_id': chat,
        'emoji': '👍',
      });
      expect(trace.envelope['data'], {'reacted': true});
      await reader.removeReaction(messageId: id, conversationId: chat);
      checkRequest(reader, 'DELETE', '$path/reactions?conversation_id=$chat');
      expect(trace.envelope['data'], {'removed': true});
    },
    skip: url.isEmpty || post.isEmpty,
  );

  const configured = String.fromEnvironment('API_BASE_URL');
  test(
    'M2 app configuration loads shared posts and persists repository reactions',
    () async {
      final sender = GoApiClient();
      final reader = GoApiClient();
      expect(reader.baseUrl, url);
      final suffix = DateTime.now().microsecondsSinceEpoch;
      for (final entry in [sender, reader].asMap().entries) {
        final name = 'm204_${entry.key}_$suffix';
        await entry.value.register(
          email: '$name@example.test',
          username: name,
          password: 'fixture-password-2026',
        );
      }
      final user = reader.currentUserId!;
      final result = await sender.sharePost(postId: post, recipientId: user);
      final chat = result['conversation_id'] as String;
      final id = (result['message'] as Map<String, dynamic>)['id'] as String;
      ChatsRepository fresh() => ChatsRepository(
        databaseClient: GoDatabaseClient(goApiClient: reader),
      );
      final repo = fresh();
      final messages = await repo
          .messagesOf(chatId: chat)
          .first
          .timeout(
            const Duration(seconds: 10),
          );
      expect(messages.single.id, id);
      expect(messages.single.sharedPostId, post);
      expect(messages.single.reactions, isEmpty);
      reader.accessToken = 'invalid-fixture-access-token';
      await repo.addMessageReaction(messageId: id, userId: user, emoji: '👍');
      expect(reader.accessToken, isNot('invalid-fixture-access-token'));
      final added = await fresh().getMessages(
        chatId: chat,
        limit: 10,
        offset: 0,
      );
      expect(added.single.id, id);
      expect(added.single.reactions.single.emoji, '👍');
      await repo.removeMessageReaction(messageId: id, userId: user);
      final removed = await fresh().getMessages(
        chatId: chat,
        limit: 10,
        offset: 0,
      );
      expect(removed.single.id, id);
      expect(removed.single.reactions, isEmpty);
    },
    skip: configured.isEmpty || url.isEmpty || post.isEmpty,
  );

  // Run only against a fresh, isolated Gateway with an empty auth window.
  const isolated = bool.fromEnvironment('M2_ISOLATED_RATE_TEST');
  test(
    'M2 Flutter preserves HTTP 429 and the Gateway error message',
    () async {
      final trace = GatewayTrace();
      addTearDown(trace.close);
      final api = GoApiClient(baseUrl: url, client: trace);
      for (var attempt = 1; attempt <= 31; attempt++) {
        try {
          await api.login(email: '', password: '');
          fail('Empty credentials accepted');
        } on ApiException catch (error) {
          if (trace.status == 429) {
            expect(trace.envelope['code'], 20002);
            expect(trace.envelope.containsKey('data'), isFalse);
            expect(error.code, 20002);
            expect(error.message, trace.envelope['message']);
            return;
          }
          expect(trace.status, 400);
          expect(error.code, 20001);
        }
      }
      fail('Gateway did not return 429');
    },
    skip: url.isEmpty || !isolated,
  );
}
