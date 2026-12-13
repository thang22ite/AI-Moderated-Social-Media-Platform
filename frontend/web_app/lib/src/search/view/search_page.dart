import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:user_repository/user_repository.dart';
import 'package:posts_repository/posts_repository.dart';
import 'package:shared/shared.dart';

class SearchPage extends StatefulWidget {
  final String? initialQuery;

  const SearchPage({super.key, this.initialQuery});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _searchController = TextEditingController();
  List<User> _results = [];
  List<Post> _postResults = [];
  bool _isLoading = false;
  String? _errorMessage;
  int _activeTab = 0; // 0: Mọi người, 1: Bài viết

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _searchController.text = widget.initialQuery!;
      _performSearch(widget.initialQuery!);
    }
  }

  @override
  void didUpdateWidget(covariant SearchPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery != oldWidget.initialQuery &&
        widget.initialQuery != null &&
        widget.initialQuery!.isNotEmpty) {
      _searchController.text = widget.initialQuery!;
      _performSearch(widget.initialQuery!);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performSearch(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _results = [];
        _postResults = [];
        _isLoading = false;
        _errorMessage = null;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final userRepository = context.read<UserRepository>();
      final postsRepository = context.read<PostsRepository>();

      final usersFuture = userRepository.searchUsers(
        limit: 30,
        offset: 0,
        query: query.trim(),
      );
      final postsFuture = postsRepository.searchPosts(
        query: query.trim(),
        limit: 30,
        offset: 0,
      );

      final results = await Future.wait([usersFuture, postsFuture]);

      setState(() {
        _results = results[0] as List<User>;
        _postResults = results[1] as List<Post>;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Đã xảy ra lỗi: $e';
        _isLoading = false;
      });
    }
  }

  Widget _buildTabButton(int index, String label, IconData inactiveIcon, IconData activeIcon) {
    final theme = Theme.of(context);
    final isActive = _activeTab == index;
    final activeColor = const Color(0xFFbc1888);

    return InkWell(
      onTap: () {
        setState(() {
          _activeTab = index;
        });
      },
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? activeColor.withOpacity(0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive ? activeColor.withOpacity(0.3) : theme.dividerColor,
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isActive ? activeIcon : inactiveIcon,
              color: isActive ? activeColor : theme.iconTheme.color,
              size: 18,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                color: isActive ? activeColor : theme.textTheme.bodyLarge?.color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tìm kiếm', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Search Input Field
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Tìm kiếm người dùng hoặc nội dung bài viết (#hashtag)...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _performSearch('');
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (val) {
                _performSearch(val);
              },
            ),
            const SizedBox(height: 20),

            // Tab Bar
            Row(
              children: [
                _buildTabButton(0, 'Mọi người', Icons.people_outline, Icons.people),
                const SizedBox(width: 12),
                _buildTabButton(1, 'Bài viết', Icons.grid_view_outlined, Icons.grid_view),
              ],
            ),
            const SizedBox(height: 24),

            if (_errorMessage != null) ...[
              Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
            ],

            // Results Listing
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _activeTab == 0
                      ? _buildAccountsList()
                      : _buildPostsGrid(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountsList() {
    final theme = Theme.of(context);

    if (_results.isEmpty) {
      return Center(
        child: Text(
          _searchController.text.trim().isEmpty
              ? 'Nhập từ khóa để bắt đầu tìm kiếm.'
              : 'Không tìm thấy người dùng nào phù hợp.',
          style: const TextStyle(color: Colors.grey, fontSize: 16),
        ),
      );
    }

    return ListView.builder(
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final user = _results[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: theme.dividerColor),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundImage: user.avatarUrl != null && user.avatarUrl!.isNotEmpty
                  ? NetworkImage(user.avatarUrl!)
                  : null,
              child: user.avatarUrl == null || user.avatarUrl!.isEmpty
                  ? Text(user.username?.substring(0, 1).toUpperCase() ?? 'U')
                  : null,
            ),
            title: Text(
              user.fullName ?? 'Người dùng',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text('@${user.username}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/profile/${user.id}'),
          ),
        );
      },
    );
  }

  Widget _buildPostsGrid() {
    if (_postResults.isEmpty) {
      return Center(
        child: Text(
          _searchController.text.trim().isEmpty
              ? 'Nhập từ khóa để bắt đầu tìm kiếm.'
              : 'Không tìm thấy bài viết nào phù hợp.',
          style: const TextStyle(color: Colors.grey, fontSize: 16),
        ),
      );
    }

    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.0,
      ),
      itemCount: _postResults.length,
      itemBuilder: (context, index) {
        final post = _postResults[index];
        final mediaUrl = post.media.isNotEmpty ? post.media.first.url : '';

        return InkWell(
          onTap: () => context.go('/posts/${post.id}'),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Theme.of(context).dividerColor),
              image: mediaUrl.isNotEmpty
                  ? DecorationImage(
                      image: NetworkImage(mediaUrl),
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            child: mediaUrl.isEmpty
                ? const Center(
                    child: Icon(Icons.image_outlined, color: Colors.grey, size: 32),
                  )
                : null,
          ),
        );
      },
    );
  }
}
