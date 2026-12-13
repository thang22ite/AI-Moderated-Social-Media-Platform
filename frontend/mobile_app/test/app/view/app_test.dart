import 'package:chats_repository/chats_repository.dart';
import 'package:database_client/database_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_instagram_clone/app/view/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:mocktail/mocktail.dart';
import 'package:posts_repository/posts_repository.dart';
import 'package:search_repository/search_repository.dart';
import 'package:stories_repository/stories_repository.dart';
import 'package:user_repository/user_repository.dart';

class MockUserRepository extends Mock implements UserRepository {}

class MockUser extends Mock implements User {}

class MockPostsRepository extends Mock implements PostsRepository {}

class MockChatsRepository extends Mock implements ChatsRepository {}

class MockStoriesRepository extends Mock implements StoriesRepository {}

class MockSearchRepository extends Mock implements SearchRepository {}

class MockDatabaseClient extends Mock implements DatabaseClient {}

class MockStorage extends Mock implements Storage {}

void main() {
  group('App', () {
    late UserRepository userRepository;
    late User user;
    late PostsRepository postsRepository;
    late ChatsRepository chatsRepository;
    late StoriesRepository storiesRepository;
    late SearchRepository searchRepository;

    setUp(() {
      userRepository = MockUserRepository();
      user = MockUser();
      postsRepository = MockPostsRepository();
      chatsRepository = MockChatsRepository();
      storiesRepository = MockStoriesRepository();
      searchRepository = MockSearchRepository();
      final storage = MockStorage();
      when(() => storage.write(any(), any<dynamic>())).thenAnswer((_) async {});
      HydratedBloc.storage = storage;
      final databaseClient = MockDatabaseClient();
      when(() => userRepository.databaseClient).thenReturn(databaseClient);

      when(() => user.isAnonymous).thenReturn(true);
      when(() => userRepository.user).thenAnswer((_) => const Stream.empty());
      when(
        () => postsRepository.getPage(
          offset: any(named: 'offset'),
          limit: any(named: 'limit'),
        ),
      ).thenAnswer((_) async => []);
    });

    testWidgets('renders Scaffold', (tester) async {
      await tester.pumpWidget(
        App(
          user: user,
          userRepository: userRepository,
          postsRepository: postsRepository,
          chatsRepository: chatsRepository,
          storiesRepository: storiesRepository,
          searchRepository: searchRepository,
        ),
      );
      expect(find.byType(Scaffold), findsOneWidget);
    });
  });
}
