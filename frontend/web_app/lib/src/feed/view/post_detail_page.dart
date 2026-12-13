import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:posts_repository/posts_repository.dart';
import 'package:user_repository/user_repository.dart';
import 'package:shared/shared.dart';

class PostDetailPage extends StatefulWidget {
  final String postId;

  const PostDetailPage({super.key, required this.postId});

  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  Post? _post;
  bool _isLoading = true;
  final _commentController = TextEditingController();
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _fetchPost();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _fetchPost() async {
    try {
      final postsRepository = context.read<PostsRepository>();
      final post = await postsRepository.getPostBy(id: widget.postId);
      setState(() {
        _post = post;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _sendComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _post == null) return;

    setState(() {
      _isSending = true;
    });

    try {
      final postsRepository = context.read<PostsRepository>();
      final userRepository = context.read<UserRepository>();

      await postsRepository.createComment(
        content: text,
        postId: _post!.id,
        userId: userRepository.currentUserId!,
      );

      _commentController.clear();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể gửi bình luận: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_post == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Không tìm thấy bài viết hoặc bài viết đã bị chặn.')),
      );
    }

    final mediaUrl = _post!.media.isNotEmpty ? _post!.media.first.url : '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết bài viết', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: Center(
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
            maxWidth: 1000,
          ),
          margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Media Image Preview on the Left
              Expanded(
                flex: 6,
                child: Container(
                  color: Colors.black,
                  child: Center(
                    child: Image.network(
                      mediaUrl,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.grey,
                        size: 50,
                      ),
                    ),
                  ),
                ),
              ),

              // 2. Comments and metadata on the Right
              Expanded(
                flex: 5,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(color: theme.dividerColor, width: 1),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header author profile card
                      ListTile(
                        leading: CircleAvatar(
                          backgroundImage: _post!.author.avatarUrl != null && _post!.author.avatarUrl!.isNotEmpty
                              ? NetworkImage(_post!.author.avatarUrl!)
                              : null,
                          child: _post!.author.avatarUrl == null || _post!.author.avatarUrl!.isEmpty
                              ? Text(_post!.author.username?.substring(0, 1).toUpperCase() ?? 'U')
                              : null,
                        ),
                        title: Text(
                          _post!.author.fullName ?? 'Người dùng',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text('@${_post!.author.username ?? 'user'}'),
                        trailing: IconButton(
                          icon: const Icon(Icons.more_vert),
                          onPressed: () => _showPostOptions(context, _post!),
                        ),
                      ),
                      const Divider(height: 1),

                      // Caption Detail
                      if (_post!.caption.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: _buildCaptionRichText(context, theme),
                        ),
                        const Divider(height: 1),
                      ],

                      // 3. Comments List (Realtime using StreamBuilder)
                      Expanded(
                        child: StreamBuilder<List<Comment>>(
                          stream: context.read<PostsRepository>().commentsOf(postId: _post!.id),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) {
                              return const Center(child: CircularProgressIndicator());
                            }

                            final comments = snapshot.data ?? [];
                            if (comments.isEmpty) {
                              return const Center(
                                child: Text(
                                  'Chưa có bình luận nào.',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              );
                            }

                            return ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: comments.length,
                              itemBuilder: (context, index) {
                                final comment = comments[index];
                                return _CommentListTile(comment: comment);
                              },
                            );
                          },
                        ),
                      ),

                      const Divider(height: 1),

                      // 4. Send comment text field area
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _commentController,
                                decoration: const InputDecoration(
                                  hintText: 'Thêm bình luận công khai...',
                                  border: InputBorder.none,
                                ),
                                maxLines: null,
                              ),
                            ),
                            if (_isSending)
                              const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            else
                              TextButton(
                                onPressed: _sendComment,
                                child: const Text(
                                  'Đăng',
                                  style: TextStyle(
                                    color: Color(0xFFbc1888),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCaptionRichText(BuildContext context, ThemeData theme) {
    final defaultStyle = theme.textTheme.bodyMedium;
    final linkStyle = const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold);

    final List<InlineSpan> spans = [
      TextSpan(
        text: '${_post!.author.username ?? 'user'} ',
        style: defaultStyle?.copyWith(fontWeight: FontWeight.bold),
      ),
    ];

    final text = _post!.caption;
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
                          if (mounted) {
                            context.go('/');
                          }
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
                  final updated = await postsRepository.updatePost(id: post.id, caption: newCaption);
                  if (updated != null && mounted) {
                    setState(() {
                      _post = updated;
                    });
                  }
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

class _CommentListTile extends StatelessWidget {
  final Comment comment;

  const _CommentListTile({required this.comment});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundImage: comment.author.avatarUrl.isNotEmpty
                ? NetworkImage(comment.author.avatarUrl)
                : null,
            child: comment.author.avatarUrl.isEmpty
                ? Text(comment.author.username.substring(0, 1).toUpperCase())
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    style: theme.textTheme.bodyMedium,
                    children: [
                      TextSpan(
                        text: '${comment.author.username} ',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      TextSpan(
                        text: comment.content,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      '${comment.createdAt.hour}:${comment.createdAt.minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(color: Colors.grey, fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
