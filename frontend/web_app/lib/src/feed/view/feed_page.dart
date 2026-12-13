import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:posts_repository/posts_repository.dart';
import 'package:user_repository/user_repository.dart';
import 'package:shared/shared.dart';
import 'package:instagram_blocks_ui/instagram_blocks_ui.dart';
import '../../home/widgets/stories_carousel.dart';

class FeedPage extends StatefulWidget {
  const FeedPage({super.key});

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  List<User> _suggestedUsers = [];
  bool _isLoadingSuggestions = true;

  @override
  void initState() {
    super.initState();
    _fetchSuggestions();
  }

  Future<void> _fetchSuggestions() async {
    try {
      final userRepository = context.read<UserRepository>();
      final users = await userRepository.getSuggestedUsers(limit: 5);
      if (mounted) {
        setState(() {
          _suggestedUsers = users;
          _isLoadingSuggestions = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingSuggestions = false);
      }
    }
  }

  Future<void> _likePost(Post post) async {
    try {
      await context.read<PostsRepository>().like(id: post.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể thực hiện thao tác: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Trang chủ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Feed Posts Area — reactive stream connected to Go API Gateway
          Expanded(
            flex: 2,
            child: StreamBuilder<List<Post>>(
              stream: context.read<PostsRepository>().watchFeedPosts(limit: 30),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Đã xảy ra lỗi: ${snapshot.error}',
                      style: const TextStyle(color: Colors.red),
                    ),
                  );
                }
                final posts = snapshot.data ?? [];
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  itemCount: posts.isEmpty ? 1 : posts.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return const StoriesCarousel();
                    }
                    final post = posts[index - 1];
                    return _PostCard(
                      post: post,
                      onLike: () => _likePost(post),
                      onTapComments: () => context.go('/posts/${post.id}'),
                      onTapAuthor: () => context.go('/profile/${post.author.id}'),
                    );
                  },
                );
              },
            ),
          ),

          // Suggested Users Sidebar (Right side, hidden on small screens)
          MediaQuery.of(context).size.width > 900
              ? Container(
                  width: 320,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(color: theme.dividerColor, width: 1),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Gợi ý cho bạn',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_isLoadingSuggestions)
                        const Center(child: CircularProgressIndicator())
                      else if (_suggestedUsers.isEmpty)
                        const Text(
                          'Không có gợi ý nào mới',
                          style: TextStyle(color: Colors.grey, fontSize: 12),
                        )
                      else
                        ..._suggestedUsers.map((user) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundImage: user.avatarUrl != null && user.avatarUrl!.isNotEmpty
                                    ? NetworkImage(user.avatarUrl!)
                                    : null,
                                child: user.avatarUrl == null || user.avatarUrl!.isEmpty
                                    ? Text(user.username?.substring(0, 1).toUpperCase() ?? 'U')
                                    : null,
                              ),
                              title: Text(
                                user.fullName ?? 'User',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              subtitle: Text(
                                '@${user.username}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.grey, fontSize: 11),
                              ),
                              trailing: TextButton(
                                onPressed: () => context.go('/profile/${user.id}'),
                                child: const Text(
                                  'Xem',
                                  style: TextStyle(color: Color(0xFFbc1888), fontWeight: FontWeight.bold),
                                ),
                              ),
                            )),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ],
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  final Post post;
  final VoidCallback onLike;
  final VoidCallback onTapComments;
  final VoidCallback onTapAuthor;

  const _PostCard({
    required this.post,
    required this.onLike,
    required this.onTapComments,
    required this.onTapAuthor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mediaUrl = post.media.isNotEmpty ? post.media.first.url : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 32),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Author Header
          ListTile(
            leading: InkWell(
              onTap: onTapAuthor,
              child: CircleAvatar(
                backgroundImage: post.author.avatarUrl != null && post.author.avatarUrl!.isNotEmpty
                    ? NetworkImage(post.author.avatarUrl!)
                    : null,
                child: post.author.avatarUrl == null || post.author.avatarUrl!.isEmpty
                    ? Text(post.author.username?.substring(0, 1).toUpperCase() ?? 'U')
                    : null,
              ),
            ),
            title: InkWell(
              onTap: onTapAuthor,
              child: Text(
                post.author.fullName ?? 'Người dùng',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            subtitle: Text(
              '${post.createdAt.day}/${post.createdAt.month}/${post.createdAt.year}',
            ),
            trailing: IconButton(
              icon: const Icon(Icons.more_vert),
              onPressed: () => _showPostOptions(context, post),
            ),
          ),

          // Post Media
          if (mediaUrl.isNotEmpty)
            GestureDetector(
              onTap: onTapComments,
              child: Container(
                constraints: const BoxConstraints(maxHeight: 500),
                color: Colors.black,
                child: Center(
                  child: post.media.hasVideo
                      ? InlineVideo(
                          videoSettings: VideoSettings.build(
                            id: post.id,
                            shouldPlay: true,
                            videoUrl: mediaUrl,
                            withSound: false,
                            withSoundButton: true,
                            aspectRatio: 4 / 5,
                          ),
                        )
                      : Image.network(
                          mediaUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) => Container(
                            height: 200,
                            color: Colors.grey[200],
                            child: const Center(
                              child: Icon(Icons.broken_image_outlined, size: 40, color: Colors.grey),
                            ),
                          ),
                        ),
                ),
              ),
            ),

          // Actions Area
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                StreamBuilder<bool>(
                  stream: context.read<PostsRepository>().isLiked(id: post.id),
                  builder: (context, snapshot) {
                    final isLiked = snapshot.data ?? false;
                    return IconButton(
                      icon: Icon(
                        isLiked ? Icons.favorite : Icons.favorite_border,
                        color: isLiked ? Colors.red : null,
                      ),
                      onPressed: onLike,
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.mode_comment_outlined),
                  onPressed: onTapComments,
                ),
              ],
            ),
          ),

          // Caption and Comments Count
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (post.caption.isNotEmpty) ...[
                  _buildCaptionRichText(context, theme),
                  const SizedBox(height: 8),
                ],
                StreamBuilder<int>(
                  stream: context.read<PostsRepository>().commentsAmountOf(postId: post.id),
                  builder: (context, snapshot) {
                    final commentCount = snapshot.data ?? 0;
                    return InkWell(
                      onTap: onTapComments,
                      child: Text(
                        commentCount > 0
                            ? 'Xem tất cả $commentCount bình luận'
                            : 'Chưa có bình luận nào. Hãy bình luận!',
                        style: TextStyle(
                          color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.5),
                          fontSize: 13,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCaptionRichText(BuildContext context, ThemeData theme) {
    final defaultStyle = theme.textTheme.bodyMedium;
    final linkStyle = const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold);

    final List<InlineSpan> spans = [
      TextSpan(
        text: '${post.author.username ?? 'user'} ',
        style: defaultStyle?.copyWith(fontWeight: FontWeight.bold),
      ),
    ];

    final text = post.caption;
    final regex = RegExp(r'(#\w+)');
    final matches = regex.allMatches(text);

    int start = 0;
    for (final match in matches) {
      if (match.start > start) {
        spans.add(TextSpan(
          text: text.substring(start, match.start),
          style: defaultStyle,
        ));
      }

      final tag = match.group(0)!;
      spans.add(TextSpan(
        text: tag,
        style: linkStyle,
        recognizer: TapGestureRecognizer()
          ..onTap = () {
            context.go('/search?query=${Uri.encodeComponent(tag)}');
          },
      ));

      start = match.end;
    }

    if (start < text.length) {
      spans.add(TextSpan(
        text: text.substring(start),
        style: defaultStyle,
      ));
    }

    return RichText(
      text: TextSpan(children: spans),
    );
  }

  void _showPostOptions(BuildContext context, Post post) {
    final userRepository = context.read<UserRepository>();
    final postsRepository = context.read<PostsRepository>();
    final currentUserId = userRepository.currentUserId;
    final isOwner = post.author.id == currentUserId;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          backgroundColor: Theme.of(context).cardColor,
          child: Container(
            width: 300,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isOwner) ...[
                  ListTile(
                    leading: const Icon(Icons.edit, color: Colors.blue),
                    title: const Text('Chỉnh sửa bài viết'),
                    onTap: () {
                      Navigator.pop(dialogContext);
                      _showEditCaptionDialog(context, post);
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.delete, color: Colors.red),
                    title: const Text('Xóa bài viết', style: TextStyle(color: Colors.red)),
                    onTap: () async {
                      Navigator.pop(dialogContext);
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (confirmContext) => AlertDialog(
                          title: const Text('Xóa bài viết?'),
                          content: const Text('Bạn có chắc chắn muốn xóa bài viết này không?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(confirmContext, false),
                              child: const Text('Hủy'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(confirmContext, true),
                              child: const Text('Xóa', style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        try {
                          await postsRepository.deletePost(id: post.id);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Đã xóa bài viết')),
                          );
                        } catch (e) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Lỗi khi xóa bài viết: $e'), backgroundColor: Colors.red),
                          );
                        }
                      }
                    },
                  ),
                ] else ...[
                  ListTile(
                    leading: const Icon(Icons.flag, color: Colors.amber),
                    title: const Text('Báo cáo bài viết'),
                    onTap: () async {
                      Navigator.pop(dialogContext);
                      final reasons = [
                        'Spam hoặc lừa đảo',
                        'Ngôn từ xúc phạm',
                        'Nội dung nhạy cảm',
                        'Giả mạo hoặc quấy rối',
                      ];
                      final reason = await showDialog<String>(
                        context: context,
                        builder: (reasonContext) => SimpleDialog(
                          title: const Text('Báo cáo bài viết'),
                          children: reasons.map((r) => SimpleDialogOption(
                            onPressed: () => Navigator.pop(reasonContext, r),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text(r),
                            ),
                          )).toList(),
                        ),
                      );
                      if (reason != null && currentUserId != null) {
                        try {
                          await postsRepository.createReport(
                            reporterId: currentUserId,
                            targetType: 'post',
                            targetId: post.id,
                            reason: reason,
                            description: 'Người dùng báo cáo bài viết từ giao diện Web.',
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Đã gửi báo cáo bài viết')),
                          );
                        } catch (e) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Lỗi khi báo cáo: $e'), backgroundColor: Colors.red),
                          );
                        }
                      }
                    },
                  ),
                ],
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.close),
                  title: const Text('Hủy'),
                  onTap: () => Navigator.pop(dialogContext),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showEditCaptionDialog(BuildContext context, Post post) {
    final _captionController = TextEditingController(text: post.caption);
    final postsRepository = context.read<PostsRepository>();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Chỉnh sửa bài viết', style: TextStyle(fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 500,
            child: TextField(
              controller: _captionController,
              decoration: const InputDecoration(
                hintText: 'Nhập nội dung caption mới...',
                border: OutlineInputBorder(),
              ),
              maxLines: null,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            TextButton(
              onPressed: () async {
                final newCaption = _captionController.text.trim();
                Navigator.pop(dialogContext);
                try {
                  await postsRepository.updatePost(id: post.id, caption: newCaption);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Đã cập nhật bài viết')),
                  );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Lỗi khi cập nhật bài viết: $e'), backgroundColor: Colors.red),
                  );
                }
              },
              child: const Text('Lưu', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFbc1888))),
            ),
          ],
        );
      },
    );
  }
}
