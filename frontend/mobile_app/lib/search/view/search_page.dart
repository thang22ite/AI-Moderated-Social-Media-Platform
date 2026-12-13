import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_instagram_clone/app/app.dart';
import 'package:flutter_instagram_clone/l10n/l10n.dart';
import 'package:flutter_instagram_clone/stories/stories.dart';
import 'package:go_router/go_router.dart';
import 'package:search_repository/search_repository.dart';
import 'package:shared/shared.dart';
import 'package:user_repository/user_repository.dart';

class SearchPage extends StatelessWidget {
  const SearchPage({this.withResult, this.initialQuery, super.key});

  final bool? withResult;
  final String? initialQuery;

  @override
  Widget build(BuildContext context) {
    return SearchView(withResult: withResult ?? false, initialQuery: initialQuery);
  }
}

class SearchView extends StatefulWidget {
  const SearchView({required this.withResult, this.initialQuery, super.key});

  final bool withResult;
  final String? initialQuery;

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  int _activeTab = 0; // 0: Mọi người, 1: Bài viết
  List<User> _users = [];
  List<Post> _posts = [];

  @override
  void initState() {
    super.initState();
    // Default tab is 1 (Posts) if initialQuery is a hashtag
    if (widget.initialQuery != null && widget.initialQuery!.startsWith('#')) {
      _activeTab = 1;
    }
  }

  Widget _buildTabButton(int index, String label) {
    final isActive = _activeTab == index;
    final activeColor = const Color(0xFFbc1888);

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _activeTab = index;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isActive ? activeColor : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              color: isActive ? activeColor : Colors.grey,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUsersList() {
    if (_users.isEmpty) {
      return const Center(child: Text('Không tìm thấy tài khoản nào.'));
    }
    return ListView.builder(
      itemCount: _users.length,
      itemBuilder: (context, index) {
        final user = _users[index];
        return UserListTile(
          key: ValueKey(user.id),
          user: user,
          withResult: widget.withResult,
        );
      },
    );
  }

  Widget _buildPostsGrid() {
    if (_posts.isEmpty) {
      return const Center(child: Text('Không tìm thấy bài viết nào.'));
    }
    return GridView.builder(
      padding: const EdgeInsets.all(4),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
        childAspectRatio: 1.0,
      ),
      itemCount: _posts.length,
      itemBuilder: (context, index) {
        final post = _posts[index];
        final firstMedia = post.media.isNotEmpty ? post.media.first : null;
        final isVideo = firstMedia is VideoMedia;
        final thumbUrl = firstMedia is VideoMedia
            ? firstMedia.firstFrameUrl
            : (firstMedia?.url ?? '');
        return GestureDetector(
          onTap: () => context.pushNamed(
            AppRoutes.post.name,
            pathParameters: {'id': post.id},
          ),
          child: Container(
            color: Colors.grey[900],
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (thumbUrl.isNotEmpty)
                  Image.network(thumbUrl, fit: BoxFit.cover)
                else
                  Icon(
                    isVideo ? Icons.videocam_outlined : Icons.image_outlined,
                    color: Colors.grey,
                  ),
                if (isVideo)
                  const Positioned(
                    top: 6,
                    right: 6,
                    child: Icon(
                      Icons.play_circle_fill,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      appBar: SearcAppBar(
        initialQuery: widget.initialQuery,
        onSearch: (foundUsers, foundPosts) {
          setState(() {
            _users = foundUsers;
            _posts = foundPosts;
          });
        },
      ),
      body: Column(
        children: [
          Row(
            children: [
              _buildTabButton(0, 'Mọi người'),
              _buildTabButton(1, 'Bài viết'),
            ],
          ),
          Expanded(
            child: _activeTab == 0 ? _buildUsersList() : _buildPostsGrid(),
          ),
        ],
      ),
    );
  }
}

class UserListTile extends StatelessWidget {
  const UserListTile({required this.user, required this.withResult, super.key});

  final User user;
  final bool withResult;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: UserStoriesAvatar(
        resizeHeight: 156,
        author: user,
        withAdaptiveBorder: false,
        enableInactiveBorder: false,
        radius: 26,
      ),
      title: Text(user.displayUsername),
      subtitle: Text(
        user.displayFullName,
        style: context.labelLarge?.copyWith(
          fontWeight: AppFontWeight.medium,
          color: AppColors.grey,
        ),
      ),
      trailing: const Icon(Icons.keyboard_arrow_right),
      onTap: () => withResult
          ? context.pop(user.id)
          : context.pushNamed(
              AppRoutes.userProfile.name,
              pathParameters: {'user_id': user.id},
            ),
    );
  }
}

class SearcAppBar extends StatefulWidget implements PreferredSizeWidget {
  const SearcAppBar({required this.onSearch, this.initialQuery, super.key});

  final Function(List<User> users, List<Post> posts) onSearch;
  final String? initialQuery;

  @override
  State<SearcAppBar> createState() => _SearcAppBarState();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

class _SearcAppBarState extends State<SearcAppBar> {
  late FocusNode _focusNode;
  late TextEditingController _searchController;

  late Debouncer _debouncer;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _searchController = TextEditingController(text: widget.initialQuery);
    _debouncer = Debouncer();

    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final query = widget.initialQuery!;
        final usersFuture = context.read<SearchRepository>().searchUsers(query: query);
        final postsFuture = context.read<SearchRepository>().searchPosts(query: query);
        final results = await Future.wait([usersFuture, postsFuture]);
        widget.onSearch(results[0] as List<User>, results[1] as List<Post>);
      });
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: SearchInputField(
        active: false,
        readOnly: false,
        focusNode: _focusNode,
        textController: _searchController,
        onChanged: (query) {
          _debouncer.run(
            () async {
              final usersFuture = context.read<SearchRepository>().searchUsers(query: query);
              final postsFuture = context.read<SearchRepository>().searchPosts(query: query);
              final results = await Future.wait([usersFuture, postsFuture]);
              widget.onSearch(results[0] as List<User>, results[1] as List<Post>);
            },
          );
        },
      ),
    );
  }
}

class SearchInputField extends StatelessWidget {
  const SearchInputField({
    required this.active,
    required this.readOnly,
    this.textController,
    this.focusNode,
    this.onChanged,
    super.key,
  });

  final TextEditingController? textController;
  final FocusNode? focusNode;
  final ValueSetter<String>? onChanged;
  final bool active;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final activeColor = context.adaptiveColor;
    const inactiveColor = AppColors.grey;

    final search = AppTextField(
      filled: true,
      focusNode: focusNode,
      readOnly: readOnly,
      autofocus: !readOnly,
      textController: textController,
      onChanged: textController == null
          ? null
          : (query) {
              onChanged?.call(query);
            },
      constraints: const BoxConstraints.tightFor(height: 40),
      onTap: !readOnly ? null : () => context.pushNamed(AppRoutes.search.name),
      hintText: context.l10n.searchText,
      prefixIcon: Icon(
        Icons.search,
        color: active ? activeColor : inactiveColor,
      ),
      suffixIcon: textController?.text.trim().isEmpty ?? true
          ? null
          : Icon(Icons.clear, color: active ? activeColor : inactiveColor),
      border: outlinedBorder(borderRadius: 14),
    );
    if (textController != null) {
      return ListenableBuilder(
        listenable: textController!,
        builder: (context, child) => search,
      );
    }

    return search;
  }
}