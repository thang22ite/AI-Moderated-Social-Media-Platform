import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:posts_repository/posts_repository.dart';
import 'package:user_repository/user_repository.dart';
import 'package:shared/shared.dart';
import 'package:video_player/video_player.dart';

class ReelsPage extends StatefulWidget {
  const ReelsPage({super.key});

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> {
  List<Post> _reels = [];
  bool _isLoading = true;
  int _currentIndex = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchReels();
  }

  Future<void> _fetchReels() async {
    try {
      final postsRepository = context.read<PostsRepository>();
      final reels = await postsRepository.getPage(
        offset: 0,
        limit: 50,
        onlyReels: true,
      );

      setState(() {
        _reels = reels;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  void _nextReel() {
    if (_currentIndex < _reels.length - 1) {
      setState(() {
        _currentIndex++;
      });
    }
  }

  void _prevReel() {
    if (_currentIndex > 0) {
      setState(() {
        _currentIndex--;
      });
    }
  }

  @override
  Widget build(BuildContext context) {

    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Text('Đã xảy ra lỗi: $_error', style: const TextStyle(color: Colors.red)),
        ),
      );
    }

    if (_reels.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Reels')),
        body: const Center(child: Text('Không tìm thấy Reels nào.')),
      );
    }

    final currentReel = _reels[_currentIndex];

    return Scaffold(
      body: Row(
        children: [
          // 1. Video Reel Player Area (Left)
          Expanded(
            flex: 6,
            child: Container(
              color: Colors.black,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Video Player
                  _ReelVideoPlayer(
                    key: ValueKey(currentReel.id),
                    videoUrl: currentReel.media.first.url,
                  ),

                  // Navigation Arrows Overlay
                  Positioned(
                    left: 16,
                    child: _currentIndex > 0
                        ? CircleAvatar(
                            backgroundColor: Colors.black54,
                            child: IconButton(
                              icon: const Icon(Icons.arrow_upward, color: Colors.white),
                              onPressed: _prevReel,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  Positioned(
                    right: 16,
                    child: _currentIndex < _reels.length - 1
                        ? CircleAvatar(
                            backgroundColor: Colors.black54,
                            child: IconButton(
                              icon: const Icon(Icons.arrow_downward, color: Colors.white),
                              onPressed: _nextReel,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),

                  // Index Indicator
                  Positioned(
                    top: 24,
                    left: 24,
                    child: Text(
                      'Reels ${_currentIndex + 1}/${_reels.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 2. Creator Info & Realtime Comments Panel (Right)
          Expanded(
            flex: 4,
            child: _ReelDetailsPanel(
              key: ValueKey(currentReel.id),
              reel: currentReel,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReelVideoPlayer extends StatefulWidget {
  final String videoUrl;

  const _ReelVideoPlayer({required this.videoUrl, super.key});

  @override
  State<_ReelVideoPlayer> createState() => _ReelVideoPlayerState();
}

class _ReelVideoPlayerState extends State<_ReelVideoPlayer> {
  late VideoPlayerController _controller;
  bool _initialized = false;
  bool _muted = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl))
      ..initialize().then((_) {
        setState(() {
          _initialized = true;
          _controller.play();
          _controller.setLooping(true);
        });
      }).catchError((e) {
        setState(() {
          _error = 'Lỗi phát video: $e';
        });
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _togglePlay() {
    if (_controller.value.isPlaying) {
      _controller.pause();
    } else {
      _controller.play();
    }
    setState(() {});
  }

  void _toggleMute() {
    _muted = !_muted;
    _controller.setVolume(_muted ? 0 : 1);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Text(
          _error!,
          style: const TextStyle(color: Colors.red, fontSize: 16),
        ),
      );
    }

    if (!_initialized) {
      return const Center(child: CircularProgressIndicator());
    }

    return GestureDetector(
      onTap: _togglePlay,
      child: Center(
        child: AspectRatio(
          aspectRatio: _controller.value.aspectRatio,
          child: Stack(
            alignment: Alignment.center,
            fit: StackFit.expand,
            children: [
              VideoPlayer(_controller),

              // Control overlays
              Positioned(
                bottom: 24,
                right: 24,
                child: Row(
                  children: [
                    // Mute Button
                    IconButton(
                      icon: Icon(
                        _muted ? Icons.volume_off : Icons.volume_up,
                        color: Colors.white,
                        size: 28,
                      ),
                      onPressed: _toggleMute,
                    ),
                    const SizedBox(width: 8),
                    // Pause/Play Button
                    Icon(
                      _controller.value.isPlaying ? Icons.pause_circle_outline : Icons.play_circle_outline,
                      color: Colors.white.withValues(alpha: 0.8),
                      size: 40,
                    ),
                  ],
                ),
              ),

              // Progress Indicator
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: VideoProgressIndicator(
                  _controller,
                  allowScrubbing: true,
                  colors: const VideoProgressColors(
                    playedColor: Color(0xFFbc1888),
                    bufferedColor: Colors.white30,
                    backgroundColor: Colors.white10,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReelDetailsPanel extends StatefulWidget {
  final Post reel;

  const _ReelDetailsPanel({required this.reel, super.key});

  @override
  State<_ReelDetailsPanel> createState() => _ReelDetailsPanelState();
}

class _ReelDetailsPanelState extends State<_ReelDetailsPanel> {
  final _commentController = TextEditingController();
  bool _isSending = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _like() async {
    try {
      final postsRepository = context.read<PostsRepository>();
      await postsRepository.like(id: widget.reel.id);
    } catch (e) {
      // Ignore
    }
  }

  Future<void> _sendComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _isSending = true;
    });

    try {
      final postsRepository = context.read<PostsRepository>();
      final userRepository = context.read<UserRepository>();

      await postsRepository.createComment(
        content: text,
        postId: widget.reel.id,
        userId: userRepository.currentUserId!,
      );

      _commentController.clear();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể bình luận: $e'), backgroundColor: Colors.red),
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
    final creator = widget.reel.author;

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(left: BorderSide(color: theme.dividerColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Creator profile tile
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            leading: CircleAvatar(
              backgroundImage: creator.avatarUrl != null && creator.avatarUrl!.isNotEmpty
                  ? NetworkImage(creator.avatarUrl!)
                  : null,
              child: creator.avatarUrl == null || creator.avatarUrl!.isEmpty
                  ? Text(creator.username?.substring(0, 1).toUpperCase() ?? 'U')
                  : null,
            ),
            title: Text(
              creator.fullName ?? 'Người tạo',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text('@${creator.username ?? 'user'}'),
            trailing: StreamBuilder<bool>(
              stream: context.read<UserRepository>().followingStatus(
                userId: creator.id,
                followerId: context.read<UserRepository>().currentUserId,
              ),
              builder: (context, snapshot) {
                final isFollowing = snapshot.data ?? false;
                final isMe = creator.id == context.read<UserRepository>().currentUserId;
                if (isMe) return const SizedBox.shrink();

                return TextButton(
                  onPressed: () async {
                    await context.read<UserRepository>().follow(
                      followToId: creator.id,
                      followerId: context.read<UserRepository>().currentUserId,
                    );
                  },
                  child: Text(
                    isFollowing ? 'Đang theo dõi' : 'Theo dõi',
                    style: TextStyle(
                      color: isFollowing ? Colors.grey : const Color(0xFFbc1888),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),

          // Caption
          if (widget.reel.caption.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                widget.reel.caption,
                style: const TextStyle(fontSize: 15, height: 1.4),
              ),
            ),

          // Likes / Action Counts
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                // Likes Stream
                StreamBuilder<bool>(
                  stream: context.read<PostsRepository>().isLiked(id: widget.reel.id),
                  builder: (context, likedSnapshot) {
                    final isLiked = likedSnapshot.data ?? false;
                    return IconButton(
                      icon: Icon(
                        isLiked ? Icons.favorite : Icons.favorite_border,
                        color: isLiked ? Colors.red : null,
                        size: 28,
                      ),
                      onPressed: _like,
                    );
                  },
                ),
                StreamBuilder<int>(
                  stream: context.read<PostsRepository>().likesOf(id: widget.reel.id),
                  builder: (context, snapshot) {
                    final count = snapshot.data ?? 0;
                    return Text(
                      '$count lượt thích',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    );
                  },
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Comments List
          Expanded(
            child: StreamBuilder<List<Comment>>(
              stream: context.read<PostsRepository>().commentsOf(postId: widget.reel.id),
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
                  padding: const EdgeInsets.all(20),
                  itemCount: comments.length,
                  itemBuilder: (context, index) {
                    final comment = comments[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 16,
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
                                      TextSpan(text: comment.content),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${comment.createdAt.hour}:${comment.createdAt.minute.toString().padLeft(2, '0')}',
                                  style: const TextStyle(color: Colors.grey, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
          const Divider(height: 1),

          // Add comment field
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentController,
                    decoration: const InputDecoration(
                      hintText: 'Thêm bình luận...',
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
    );
  }
}
