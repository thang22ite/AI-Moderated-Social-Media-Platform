import 'package:api_repository/api_repository.dart';
import 'package:chats_repository/chats_repository.dart';
import 'package:database_client/database_client.dart';
import 'package:flutter_instagram_clone/app/app.dart';
import 'package:flutter_instagram_clone/bootstrap.dart';
import 'package:go_authentication_client/go_authentication_client.dart';
import 'package:posts_repository/posts_repository.dart';
import 'package:search_repository/search_repository.dart';
import 'package:stories_repository/stories_repository.dart';
import 'package:token_storage/token_storage.dart';
import 'package:user_repository/user_repository.dart';

void main() {
  bootstrap((
    goApiClient,
    sharedPreferences,
  ) async {
    final tokenStorage = SharedPreferencesTokenStorage(
      read: () async => sharedPreferences.getString('user_access_token'),
      save: (token) async => sharedPreferences.setString('user_access_token', token),
      clear: () async => sharedPreferences.remove('user_access_token'),
    );

    final authenticationClient = GoAuthenticationClient(
      goApiClient: goApiClient,
      tokenStorage: tokenStorage,
    );

    final databaseClient = GoDatabaseClient(
      goApiClient: goApiClient,
    );

    final userRepository = UserRepository(
      databaseClient: databaseClient,
      authenticationClient: authenticationClient,
    );

    final searchRepository = SearchRepository(databaseClient: databaseClient);

    final postsRepository = PostsRepository(databaseClient: databaseClient);

    final chatsRepository = ChatsRepository(databaseClient: databaseClient);

    final storiesRepository = StoriesRepository(
      databaseClient: databaseClient,
    );

    return App(
      userRepository: userRepository,
      postsRepository: postsRepository,
      chatsRepository: chatsRepository,
      storiesRepository: storiesRepository,
      searchRepository: searchRepository,
      user: await userRepository.user.first,
    );
  });
}
