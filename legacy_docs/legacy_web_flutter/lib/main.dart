import 'dart:async';
import 'package:api_repository/api_repository.dart' show GoApiClient;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shared/shared.dart' hide FeedPage, ReelsPage;
import 'package:database_client/database_client.dart';
import 'package:go_authentication_client/go_authentication_client.dart';
import 'package:token_storage/token_storage.dart';
import 'package:user_repository/user_repository.dart';
import 'package:posts_repository/posts_repository.dart';
import 'package:chats_repository/chats_repository.dart';
import 'package:stories_repository/stories_repository.dart';

// Screens
import 'src/app/bloc/app_bloc.dart';
import 'src/auth/view/login_page.dart';
import 'src/auth/view/signup_page.dart';
import 'src/home/view/home_layout.dart';
import 'src/feed/view/feed_page.dart';
import 'src/feed/view/post_detail_page.dart';
import 'src/feed/view/create_post_page.dart';
import 'src/profile/view/profile_page.dart';
import 'src/search/view/search_page.dart';
import 'src/explore/view/explore_page.dart';
import 'src/reels/view/reels_page.dart';
import 'src/chats/view/chats_page.dart';
import 'src/profile/view/edit_profile_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final goApiClient = GoApiClient();
  final databaseClient = GoDatabaseClient(goApiClient: goApiClient);

  final sharedPreferences = await SharedPreferences.getInstance();
  final tokenStorage = SharedPreferencesTokenStorage.checked(
    read: () => sharedPreferences.getString('user_access_token'),
    save: (token) => sharedPreferences.setString('user_access_token', token),
    clear: () => sharedPreferences.remove('user_access_token'),
  );

  final authenticationClient = GoAuthenticationClient(
    goApiClient: goApiClient,
    tokenStorage: tokenStorage,
  );

  final userRepository = UserRepository(
    databaseClient: databaseClient,
    authenticationClient: authenticationClient,
  );

  final postsRepository = PostsRepository(databaseClient: databaseClient);
  final chatsRepository = ChatsRepository(databaseClient: databaseClient);

  final storiesRepository = StoriesRepository(
    databaseClient: databaseClient,
  );

  final initialUser = await userRepository.user.first;

  runApp(
    MyApp(
      userRepository: userRepository,
      postsRepository: postsRepository,
      chatsRepository: chatsRepository,
      storiesRepository: storiesRepository,
      initialUser: initialUser,
    ),
  );
}

class MyApp extends StatefulWidget {
  final UserRepository userRepository;
  final PostsRepository postsRepository;
  final ChatsRepository chatsRepository;
  final StoriesRepository storiesRepository;
  final User initialUser;

  const MyApp({
    super.key,
    required this.userRepository,
    required this.postsRepository,
    required this.chatsRepository,
    required this.storiesRepository,
    required this.initialUser,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AppBloc _appBloc;
  late final GoRouter _router;
  late final _GoRouterRefreshStream _refreshListenable;

  @override
  void initState() {
    super.initState();
    _appBloc = AppBloc(
      user: widget.initialUser,
      userRepository: widget.userRepository,
    );
    _refreshListenable = _GoRouterRefreshStream(_appBloc.stream);

    _router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/auth',
          builder: (context, state) => const LoginPage(),
        ),
        GoRoute(
          path: '/signup',
          builder: (context, state) => const SignUpPage(),
        ),
        ShellRoute(
          builder: (context, state, child) {
            return HomeLayout(child: child);
          },
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const FeedPage(),
            ),
            GoRoute(
              path: '/search',
              builder: (context, state) {
                final query = state.uri.queryParameters['query'];
                return SearchPage(initialQuery: query);
              },
            ),
            GoRoute(
              path: '/explore',
              builder: (context, state) => const ExplorePage(),
            ),
            GoRoute(
              path: '/reels',
              builder: (context, state) => const ReelsPage(),
            ),
            GoRoute(
              path: '/chats',
              builder: (context, state) => const ChatsPage(),
            ),
            GoRoute(
              path: '/chats/:chat_id',
              builder: (context, state) {
                final chatId = state.pathParameters['chat_id']!;
                return ChatsPage(chatId: chatId);
              },
            ),
            GoRoute(
              path: '/create-post',
              builder: (context, state) => const CreatePostPage(),
            ),
            GoRoute(
              path: '/profile/edit',
              builder: (context, state) => const EditProfilePage(),
            ),
            GoRoute(
              path: '/profile/:user_id',
              builder: (context, state) {
                final userId = state.pathParameters['user_id']!;
                return ProfilePage(userId: userId);
              },
            ),
            GoRoute(
              path: '/posts/:id',
              builder: (context, state) {
                final id = state.pathParameters['id']!;
                return PostDetailPage(postId: id);
              },
            ),
          ],
        ),
      ],
      redirect: (context, state) {
        final authenticated = _appBloc.state.status == AppStatus.authenticated;
        final goingToAuth = state.matchedLocation == '/auth' || state.matchedLocation == '/signup';

        if (!authenticated && !goingToAuth) {
          return '/auth';
        }
        if (authenticated && goingToAuth) {
          return '/';
        }
        return null;
      },
      refreshListenable: _refreshListenable,
    );
  }

  @override
  void dispose() {
    _appBloc.close();
    _refreshListenable.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: widget.userRepository),
        RepositoryProvider.value(value: widget.postsRepository),
        RepositoryProvider.value(value: widget.chatsRepository),
        RepositoryProvider.value(value: widget.storiesRepository),
      ],
      child: BlocProvider.value(
        value: _appBloc,
        child: MaterialApp.router(
          title: 'Instagram Web AI Moderation',
          themeMode: ThemeMode.dark, // Defaulting to dark mode for rich premium aesthetics
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            primaryColor: const Color(0xFFbc1888),
            scaffoldBackgroundColor: const Color(0xFF121212),
            cardColor: const Color(0xFF1c1c1e),
            dividerColor: const Color(0xFF2c2c2e),
            fontFamily: 'Inter',
            appBarTheme: const AppBarTheme(
              backgroundColor: Color(0xFF121212),
              elevation: 0,
            ),
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFFbc1888),
              secondary: Color(0xFFf09433),
              surface: Color(0xFF1c1c1e),
            ),
          ),
          theme: ThemeData(
            brightness: Brightness.light,
            primaryColor: const Color(0xFFbc1888),
            scaffoldBackgroundColor: const Color(0xFFf8f9fa),
            cardColor: Colors.white,
            dividerColor: const Color(0xFFeceff1),
            fontFamily: 'Inter',
            appBarTheme: const AppBarTheme(
              backgroundColor: Color(0xFFf8f9fa),
              elevation: 0,
            ),
            colorScheme: const ColorScheme.light(
              primary: Color(0xFFbc1888),
              secondary: Color(0xFFf09433),
              surface: Colors.white,
            ),
          ),
          routerConfig: _router,
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
  }
}

class _GoRouterRefreshStream extends ChangeNotifier {
  _GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _subscription = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
