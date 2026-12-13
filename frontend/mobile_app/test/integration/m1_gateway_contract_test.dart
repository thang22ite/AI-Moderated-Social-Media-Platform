import 'dart:async';
import 'dart:io';

import 'package:api_repository/api_repository.dart';
import 'package:chats_repository/chats_repository.dart';
import 'package:database_client/database_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_instagram_clone/app/bloc/app_bloc.dart';
import 'package:flutter_instagram_clone/chats/chat/view/chat_page.dart';
import 'package:flutter_instagram_clone/chats/chat/widgets/message_bubble.dart';
import 'package:flutter_instagram_clone/chats/chat/widgets/message_settings.dart';
import 'package:flutter_instagram_clone/chats/chat/widgets/message_text.dart';
import 'package:flutter_instagram_clone/feed/post/bloc/post_bloc.dart';
import 'package:flutter_instagram_clone/feed/post/widgets/share_post.dart';
import 'package:flutter_instagram_clone/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posts_repository/posts_repository.dart';
import 'package:search_repository/search_repository.dart';
import 'package:shared/shared.dart';
import 'package:stories_repository/stories_repository.dart';
import 'package:user_repository/user_repository.dart';

class _LiveHttpOverrides extends HttpOverrides {}

class _UserRepository extends Mock implements UserRepository {}

class _StoriesRepository extends Mock implements StoriesRepository {}

class _Storage extends Mock implements Storage {}

class _ReadTrackingClient extends GoApiClient {
  _ReadTrackingClient({required super.baseUrl});

  final readIds = <String>{};

  @override
  Future<void> markConversationAsRead(
    String conversationId,
    String messageId,
  ) async {
    await super.markConversationAsRead(conversationId, messageId);
    readIds.add(messageId);
  }
}

void main() {
  const baseUrl = String.fromEnvironment('M1_GATEWAY_URL');
  const postId = String.fromEnvironment('M1_POST_ID');
  const recipientId = String.fromEnvironment('M1_RECIPIENT_ID');

  testWidgets(
    'Share screen selects a recipient, handles rejection and persists a share',
    (tester) async {
      final fixture = (await tester.runAsync(
        () => HttpOverrides.runWithHttpOverrides(() async {
          final api = GoApiClient(baseUrl: baseUrl);
          final suffix = DateTime.now().microsecondsSinceEpoch;
          final registration = await api.register(
            email: 'share_$suffix@example.test',
            password: 'fixture-password-2026',
            username: 'share_$suffix',
          );
          expect(await api.followToggle(recipientId), isTrue);
          return (
            api,
            User.fromJson(
              registration['user'] as Map<String, dynamic>,
            ),
          );
        }, _LiveHttpOverrides()),
      ))!;
      final (api, user) = fixture;
      final storage = _Storage();
      when(() => storage.write(any(), any<dynamic>())).thenAnswer((_) async {});
      HydratedBloc.storage = storage;
      final users = _UserRepository();
      when(() => users.user).thenAnswer((_) => const Stream<User>.empty());
      final app = AppBloc(user: user, userRepository: users);
      addTearDown(app.close);
      final database = GoDatabaseClient(goApiClient: api);
      when(() => users.currentUserId).thenReturn(user.id);
      when(() => users.getFollowers(userId: user.id)).thenAnswer(
        (_) => database.getFollowers(userId: user.id),
      );
      when(() => users.getFollowings(userId: user.id)).thenAnswer(
        (_) => database.getFollowings(userId: user.id),
      );
      final repo = PostsRepository(databaseClient: database);
      final controller = DraggableScrollableController();
      final scroll = ScrollController();
      addTearDown(controller.dispose);
      addTearDown(scroll.dispose);
      const missing = '5391c54d-68b2-496b-a56b-2d032de2d100';
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('Posts')),
          ),
          GoRoute(
            path: '/share/:id',
            builder: (_, state) {
              final id = state.pathParameters['id']!;
              return SharePost(
                block: PostLargeBlock(
                  id: id,
                  author: const PostAuthor(
                    id: recipientId,
                    avatarUrl: '',
                    username: 'recipient',
                  ),
                  createdAt: DateTime(2026),
                  media: const [],
                  caption: 'Fixture post',
                ),
                scrollController: scroll,
                draggableScrollController: controller,
              );
            },
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<UserRepository>.value(value: users),
            RepositoryProvider<PostsRepository>.value(value: repo),
            RepositoryProvider<SearchRepository>.value(
              value: SearchRepository(databaseClient: database),
            ),
          ],
          child: BlocProvider.value(
            value: app,
            child: MaterialApp.router(
              routerConfig: router,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
            ),
          ),
        ),
      );
      final send = find.text('Send');
      Future<void> selectRecipient(String id) async {
        unawaited(router.push<void>('/share/$id'));
        final recipient = find.text('Fixture recipient');
        for (
          var attempt = 0;
          attempt < 40 && recipient.evaluate().isEmpty;
          attempt++
        ) {
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
        }
        expect(send, findsNothing);
        expect(recipient, findsOneWidget);
        await tester.tap(recipient);
        await tester.pump(const Duration(milliseconds: 200));
        expect(send, findsOneWidget);
      }

      await selectRecipient(missing);
      final bloc = tester.element(send).read<PostBloc>();
      await tester.tap(send);
      for (
        var attempt = 0;
        attempt < 40 && bloc.state.status != PostStatus.failure;
        attempt++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
      }
      expect(bloc.state.status, PostStatus.failure);
      expect(send, findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      await selectRecipient(postId);
      await tester.tap(send);
      for (
        var attempt = 0;
        attempt < 40 && send.evaluate().isNotEmpty;
        attempt++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
      }
      expect(send, findsNothing);
      final shared = await tester.runAsync(
        () => HttpOverrides.runWithHttpOverrides(() async {
          final reader = GoApiClient(baseUrl: baseUrl)
            ..accessToken = api.accessToken;
          final conversations = await reader.getConversations();
          final id =
              (conversations.single as Map<String, dynamic>)['id'] as String;
          final cached = await database.messagesOf(chatId: id).first;
          final stored = (await reader.getMessages(
            id,
          )).cast<Map<String, dynamic>>().single;
          expect(cached.single.id, stored['id']);
          expect(cached.single.sharedPostId, stored['shared_post_id']);
          return stored;
        }, _LiveHttpOverrides()),
      );
      expect(shared!['shared_post_id'], postId);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 16));
    },
    skip: baseUrl.isEmpty || postId.isEmpty || recipientId.isEmpty,
  );

  testWidgets('Reaction menu fits a narrow viewport', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final settings = MessageSettings.create();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: GestureDetector(
                onTapUp: (details) => settings.onMessageTap(
                  details,
                  'fixture',
                  context: context,
                  isMine: false,
                  hasSharedPost: false,
                ),
                child: const Text('Open reaction menu'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open reaction menu'));
    await tester.pumpAndSettle();
    for (final emoji in ['❤️', '👍', '😂', '😮', '😢', '😡']) {
      expect(
        find.widgetWithText(TextButton, emoji).hitTestable(),
        findsOneWidget,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'M1-03: existing caller shares, reads and reacts through Gateway',
    (tester) async {
      final messages = await tester.runAsync(
        () => HttpOverrides.runWithHttpOverrides(() async {
          final api = GoApiClient(baseUrl: baseUrl);
          final suffix = DateTime.now().microsecondsSinceEpoch;
          final registration = await api.register(
            email: 'm1_$suffix@example.test',
            password: 'fixture-password-2026',
            username: 'm1_$suffix',
          );
          expect(api.accessToken, isNotEmpty);

          final result = await api.sharePost(
            postId: postId,
            recipientId: recipientId,
          );
          final conversationId = result['conversation_id'] as String;
          final message = result['message'] as Map<String, dynamic>;
          final messageId = message['id'] as String;
          expect(conversationId, isNotEmpty);
          expect(messageId, isNotEmpty);
          expect(message['shared_post_id'], postId);

          await api.markConversationAsRead('', messageId);
          await api.markConversationAsRead(conversationId, messageId);
          await api.addReaction(
            messageId: messageId,
            conversationId: conversationId,
            emoji: '👍',
          );
          Future<Map<String, dynamic>> reload() async {
            final messages = await api.getMessages(conversationId);
            return messages.cast<Map<String, dynamic>>().singleWhere(
              (item) => item['id'] == messageId,
            );
          }

          final reacted = await reload();
          expect(reacted['reactions'], [
            containsPair('emoji', '👍'),
          ]);
          await api.removeReaction(
            messageId: messageId,
            conversationId: conversationId,
          );
          // The current Chat DTO permits null for an empty reactions slice.
          final reloadedReactions =
              (await reload())['reactions'] as List<dynamic>?;
          expect(reloadedReactions ?? [], isEmpty);

          final database = GoDatabaseClient(goApiClient: api);
          final userId =
              (registration['user'] as Map<String, dynamic>)['id'] as String;
          await database.addMessageReaction(
            messageId: messageId,
            userId: userId,
            emoji: '🎉',
          );
          final firstPage = await database
              .messagesOf(chatId: conversationId)
              .first
              .timeout(const Duration(seconds: 5));
          final mapped = firstPage.singleWhere((item) => item.id == messageId);
          expect(mapped.reactions.single.emoji, '🎉');
          await database.removeMessageReaction(
            messageId: messageId,
            userId: userId,
          );
          final removed = (await reload())['reactions'] as List<dynamic>?;
          expect(removed ?? [], isEmpty);

          Matcher apiCode(int code) =>
              isA<ApiException>().having((error) => error.code, 'code', code);
          await expectLater(
            api.addReaction(messageId: 'bad-id', emoji: '👍'),
            throwsA(apiCode(20001)),
          );
          final anonymous = GoApiClient(baseUrl: baseUrl);
          await expectLater(
            anonymous.sharePost(postId: postId, recipientId: recipientId),
            throwsA(apiCode(30003)),
          );
          await anonymous.register(
            email: 'm1_other_$suffix@example.test',
            password: 'fixture-password-2026',
            username: 'm1_other_$suffix',
          );
          await expectLater(
            anonymous.addReaction(messageId: messageId, emoji: '👍'),
            throwsA(apiCode(30006)),
          );
          final freshDatabase = GoDatabaseClient(goApiClient: api);
          final reloaded = await freshDatabase
              .messagesOf(chatId: conversationId)
              .first
              .timeout(const Duration(seconds: 5));
          return (mapped, reloaded.singleWhere((item) => item.id == messageId));
        }, _LiveHttpOverrides()),
      );
      expect(messages, isNotNull);
      final (withReaction, withoutReaction) = messages!;

      Future<void> show(Message message) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MessageReactionsRow(message: message, isMine: true),
          ),
        ),
      );
      await show(withReaction);
      expect(find.text('🎉'), findsOneWidget);
      await show(withoutReaction);
      expect(find.text('🎉'), findsNothing);
    },
    skip: baseUrl.isEmpty || postId.isEmpty || recipientId.isEmpty,
  );

  testWidgets(
    'M1: Chat screen marks an incoming message read and toggles its reaction',
    (tester) async {
      const content = 'M1 screen fixture message';
      final storage = _Storage();
      when(() => storage.write(any(), any<dynamic>())).thenAnswer((_) async {});
      HydratedBloc.storage = storage;
      const recorder = MethodChannel('com.llfbandit.record/messages');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            ..setMockMethodCallHandler(recorder, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(recorder, null));
      final fixture = await tester.runAsync(
        () => HttpOverrides.runWithHttpOverrides(() async {
          final api = _ReadTrackingClient(baseUrl: baseUrl);
          final suffix = DateTime.now().microsecondsSinceEpoch;
          final registration = await api.register(
            email: 'screen_$suffix@example.test',
            password: 'fixture-password-2026',
            username: 'screen_$suffix',
          );
          final userId =
              (registration['user'] as Map<String, dynamic>)['id'] as String;
          final sender = GoApiClient(baseUrl: baseUrl);
          final senderRegistration = await sender.register(
            email: 'sender_$suffix@example.test',
            password: 'fixture-password-2026',
            username: 'sender_$suffix',
          );
          final senderId =
              (senderRegistration['user'] as Map<String, dynamic>)['id']
                  as String;
          final conversation = await api.createConversation(
            type: 'one-on-one',
            name: '',
            participantIds: [senderId],
          );
          final chatId = conversation['id'] as String;
          final sent = await sender.sendMessage(
            conversationId: chatId,
            content: content,
          );
          return (api, userId, chatId, senderId, sent['id'] as String);
        }, _LiveHttpOverrides()),
      );
      final (api, userId, chatId, senderId, messageId) = fixture!;
      final users = _UserRepository();
      when(() => users.user).thenAnswer((_) => const Stream<User>.empty());
      final stories = _StoriesRepository();
      when(
        () => stories.mergedStories(
          authorId: any(named: 'authorId'),
          userId: any(named: 'userId'),
        ),
      ).thenAnswer((_) => Stream.value(const <Story>[]));
      final appBloc = AppBloc(
        user: User(id: userId, username: 'screen_fixture'),
        userRepository: users,
      );
      addTearDown(appBloc.close);
      final screenMessage = find.byWidgetPredicate(
        (widget) => widget is TextMessageWidget && widget.text == content,
      );

      Future<void> waitFor(Future<bool> Function() ready) async {
        for (var attempt = 0; attempt < 30; attempt++) {
          await tester.pump(const Duration(milliseconds: 100));
          if (await ready()) return;
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 75)),
          );
        }
        fail('Chat did not reach the expected state');
      }

      Future<void> openChat() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          MultiRepositoryProvider(
            providers: [
              RepositoryProvider<StoriesRepository>.value(value: stories),
              RepositoryProvider.value(
                value: ChatsRepository(
                  databaseClient: GoDatabaseClient(goApiClient: api),
                ),
              ),
            ],
            child: BlocProvider.value(
              value: appBloc,
              child: MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: ChatPage(
                  chatId: chatId,
                  chat: ChatInbox(
                    id: chatId,
                    participant: User(
                      id: senderId,
                      username: 'sender_fixture',
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await waitFor(() async => screenMessage.evaluate().isNotEmpty);
      }

      Future<void> selectReaction() async {
        final messageGesture = find.ancestor(
          of: screenMessage,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is GestureDetector && widget.onLongPressStart != null,
          ),
        );
        await tester.longPress(messageGesture.first);
        final reactionButton = find.widgetWithText(TextButton, '👍');
        await waitFor(
          () async => reactionButton.hitTestable().evaluate().isNotEmpty,
        );
        await tester.tap(reactionButton);
        await tester.pump(const Duration(milliseconds: 350));
      }

      final reader = (await tester.runAsync(
        () => HttpOverrides.runWithHttpOverrides(() async {
          return GoApiClient(baseUrl: baseUrl)..accessToken = api.accessToken;
        }, _LiveHttpOverrides()),
      ))!;
      Future<bool> hasStoredReaction({required bool expected}) async {
        final messages = await tester.runAsync(
          () => reader.getMessages(chatId).timeout(const Duration(seconds: 5)),
        );
        final row = messages!.cast<Map<String, dynamic>>().single;
        final reactions = row['reactions'] as List<dynamic>? ?? [];
        return reactions.whereType<Map<String, dynamic>>().any(
              (reaction) => reaction['emoji'] == '👍',
            ) ==
            expected;
      }

      await openChat();
      await waitFor(() async => api.readIds.contains(messageId));
      await selectReaction();
      await waitFor(() => hasStoredReaction(expected: true));
      await openChat();
      expect(find.text('👍'), findsOneWidget);
      await selectReaction();
      await waitFor(() => hasStoredReaction(expected: false));
      await openChat();
      expect(find.text('👍'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      // Elapse idle HTTP keep-alive timers in the widget test clock.
      await tester.pump(const Duration(seconds: 16));
    },
    skip: baseUrl.isEmpty || recipientId.isEmpty,
  );
}
