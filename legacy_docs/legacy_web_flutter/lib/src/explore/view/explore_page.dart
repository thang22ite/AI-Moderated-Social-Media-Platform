import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:posts_repository/posts_repository.dart';
import 'package:shared/shared.dart';

class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  List<Post> _posts = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchExploreFeed();
  }

  Future<void> _fetchExploreFeed() async {
    try {
      final postsRepository = context.read<PostsRepository>();
      final posts = await postsRepository.getRecommendedPosts(
        offset: 0,
        limit: 48,
      );
      setState(() {
        _posts = posts;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Khám phá',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Text(
                    'Đã xảy ra lỗi: $_error',
                    style: const TextStyle(color: Colors.red),
                  ),
                )
              : _posts.isEmpty
                  ? const Center(
                      child: Text('Không có nội dung nào để khám phá.'),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 24),
                      child: GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          childAspectRatio: 1.0,
                        ),
                        itemCount: _posts.length,
                        itemBuilder: (context, index) {
                          final post = _posts[index];
                          return _ExploreGridItem(post: post);
                        },
                      ),
                    ),
    );
  }
}

class _ExploreGridItem extends StatefulWidget {
  final Post post;

  const _ExploreGridItem({required this.post});

  @override
  State<_ExploreGridItem> createState() => _ExploreGridItemState();
}

class _ExploreGridItemState extends State<_ExploreGridItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final mediaUrl = widget.post.media.isNotEmpty ? widget.post.media.first.url : '';
    final hasVideo = widget.post.media.hasVideo;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => context.go('/posts/${widget.post.id}'),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(8),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Media Image preview
                if (mediaUrl.isNotEmpty)
                  Image.network(
                    mediaUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        const Icon(Icons.broken_image, color: Colors.white),
                  ),

                // Reel/Video Indicator badge
                if (hasVideo)
                  const Positioned(
                    top: 12,
                    right: 12,
                    child: Icon(
                      Icons.play_circle_fill,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),

                // Hover Overlay: Likes & Comments count
                if (_isHovered)
                  Container(
                    color: Colors.black.withOpacity(0.5),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Likes Stream
                        StreamBuilder<int>(
                          stream: context.read<PostsRepository>().likesOf(id: widget.post.id),
                          builder: (context, snapshot) {
                            final likes = snapshot.data ?? 0;
                            return Row(
                              children: [
                                const Icon(Icons.favorite, color: Colors.white, size: 20),
                                const SizedBox(width: 6),
                                Text(
                                  '$likes',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(width: 32),

                        // Comments Stream
                        StreamBuilder<int>(
                          stream: context.read<PostsRepository>().commentsAmountOf(postId: widget.post.id),
                          builder: (context, snapshot) {
                            final comments = snapshot.data ?? 0;
                            return Row(
                              children: [
                                const Icon(Icons.mode_comment, color: Colors.white, size: 20),
                                const SizedBox(width: 6),
                                Text(
                                  '$comments',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
