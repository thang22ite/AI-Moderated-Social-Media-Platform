import 'dart:convert';

import 'package:api_repository/api_repository.dart';
import 'package:chats_repository/chats_repository.dart';
import 'package:database_client/database_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'gateway_trace.dart';

void main() {
  const url = String.fromEnvironment('M19_GATEWAY_URL');
  const savedChat = String.fromEnvironment('M19_SAVED_CHAT');
  const savedMessage = String.fromEnvironment('M19_SAVED_MESSAGE');
  const savedReader = String.fromEnvironment('M19_SAVED_READER');
  test(
    'M19 reopens saved ChatPage fixture after service restart',
    () async {
      final trace = GatewayTrace();
      addTearDown(trace.close);
      final api = GoApiClient(baseUrl: url, client: trace);
      await api.login(email: savedReader, password: 'fixture-password-2026');
      final repo = ChatsRepository(
        databaseClient: GoDatabaseClient(goApiClient: api),
      );
      final page = await repo.messagesOf(chatId: savedChat).first;
      final message = page.singleWhere((m) => m.id == savedMessage);
      expect(message.message, 'M1 screen fixture message');
      expect(message.reactions, isEmpty);
      expect(trace.status, 200);
    },
    skip:
        url.isEmpty ||
        savedChat.isEmpty ||
        savedReader.isEmpty ||
        savedMessage.isEmpty,
  );
  test('M19 v1 Chat contract for the Flutter caller', () async {
    final trace = GatewayTrace();
    addTearDown(trace.close);
    GoApiClient client() => GoApiClient(baseUrl: url, client: trace);
    final author = client();
    final member = client();
    final guest = client();
    final suffix = DateTime.now().microsecondsSinceEpoch;
    for (final entry in {'a': author, 'b': member}.entries) {
      final name = 'm19${entry.key}_$suffix';
      await entry.value.register(
        email: '$name@example.test',
        password: 'fixture-password-2026',
        username: name,
      );
    }
    final conversation = await author.createConversation(
      type: 'one-on-one',
      name: '',
      participantIds: [member.currentUserId!],
    );
    final chat = conversation['id'] as String;
    final sent = await author.sendMessage(
      conversationId: chat,
      content: 'before',
    );
    final id = sent['id'] as String;

    void checkEnvelope(int status, int code) {
      expect(trace.status, status);
      expect(trace.envelope['code'], code);
      expect(trace.envelope['message'], isA<String>());
      expect(trace.envelope.containsKey('data'), status == 200);
    }

    final rows = await member.getMessages(chat);
    checkEnvelope(200, 20000);
    expect(trace.request.method, 'GET');
    expect(
      trace.request.url.path,
      '/api/v1/chats/conversations/$chat/messages',
    );
    expect(trace.request.url.queryParameters, {'limit': '50', 'offset': '0'});
    expect(rows, trace.envelope['data']);
    expect(rows.cast<Map<String, dynamic>>().single['id'], id);
    for (final knownChat in [chat, '']) {
      final content = knownChat.isEmpty ? 'alias' : 'scoped';
      final edited = await author.editMessage(
        conversationId: knownChat,
        messageId: id,
        content: content,
      );
      checkEnvelope(200, 20000);
      expect(trace.request.method, 'PUT');
      expect(
        trace.request.url.path,
        knownChat.isEmpty
            ? '/api/v1/chats/messages/$id'
            : '/api/v1/chats/conversations/$chat/messages/$id',
      );
      expect(jsonDecode((trace.request as http.Request).body), {
        'content': content,
      });
      expect(edited, trace.envelope['data']);
      expect(edited['id'], id);
      expect(edited['conversation_id'], chat);
      expect(edited['from_id'], author.currentUserId);
      expect(edited['message'], content);
    }
    Matcher code(int value) =>
        isA<ApiException>().having((e) => e.code, 'code', value);
    await expectLater(guest.getMessages(chat), throwsA(code(30003)));
    checkEnvelope(401, 30003);
    await expectLater(
      member.editMessage(
        conversationId: chat,
        messageId: id,
        content: 'denied',
      ),
      throwsA(code(30006)),
    );
    checkEnvelope(403, 30006);
    final reloaded = (await author.getMessages(
      chat,
    )).cast<Map<String, dynamic>>().single;
    expect(reloaded['message'], 'alias');
  }, skip: url.isEmpty);

  test(
    'M19 repository maps history, retries edits and reopens the chat',
    () async {
      final trace = GatewayTrace();
      addTearDown(trace.close);
      final author = GoApiClient(baseUrl: url, client: trace);
      final member = GoApiClient(baseUrl: url, client: trace);
      final suffix = DateTime.now().microsecondsSinceEpoch;
      for (final entry in {'a': author, 'b': member}.entries) {
        final name = 'repo${entry.key}_$suffix';
        await entry.value.register(
          email: '$name@example.test',
          password: 'fixture-password-2026',
          username: name,
        );
      }
      ChatsRepository repo(GoApiClient api) =>
          ChatsRepository(databaseClient: GoDatabaseClient(goApiClient: api));
      final writer = repo(author);
      final reader = repo(member);
      final chat =
          (await author.createConversation(
                type: 'one-on-one',
                name: '',
                participantIds: [member.currentUserId!],
              ))['id']
              as String;
      expect(await reader.messagesOf(chatId: chat).first, isEmpty);
      expect(trace.status, 200);
      final sent = await author.sendMessage(
        conversationId: chat,
        content: 'original',
      );
      final original = (await writer.messagesOf(chatId: chat).first).single;
      expect(original.id, sent['id']);
      expect(original.sender?.id, author.currentUserId);
      expect(original.message, 'original');
      final token = author.accessToken;
      final refresh = author.refreshToken;
      author
        ..accessToken = null
        ..refreshToken = null;
      final changed = original.copyWith(message: 'saved on retry');
      await expectLater(
        writer.editMessage(oldMessage: original, newMessage: changed),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 30003)),
      );
      expect(
        (await writer.messagesOf(chatId: chat).first).single.message,
        'original',
      );
      author
        ..accessToken = token
        ..refreshToken = refresh;
      await writer.editMessage(oldMessage: original, newMessage: changed);
      expect(
        trace.request.url.path,
        '/api/v1/chats/conversations/$chat/messages/${original.id}',
      );
      expect(
        (await writer.messagesOf(chatId: chat).first).single.message,
        changed.message,
      );
      await expectLater(
        reader.editMessage(oldMessage: original, newMessage: original),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 30006)),
      );
      final reopened = (await repo(
        member,
      ).getMessages(chatId: chat, limit: 10, offset: 0)).single;
      expect(reopened.id, original.id);
      expect(reopened.message, changed.message);
      expect(reopened.sender?.id, original.sender?.id);
      expect(reopened.createdAt, original.createdAt);
    },
    skip: url.isEmpty,
  );
}
