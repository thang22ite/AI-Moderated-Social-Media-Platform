import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:stories_repository/stories_repository.dart';
import 'package:user_repository/user_repository.dart';
import 'package:shared/shared.dart';
import 'package:story_view/story_view.dart';

class StoriesViewerDialog extends StatefulWidget {
  final User user;
  final List<Story> stories;
  final ValueSetter<Story> onSeen;

  /// True when the logged-in user is viewing their own stories.
  final bool isMe;

  /// True khi đang xem story đã lưu trữ (hết hạn).
  /// Khi true: không ghi lượt xem, không cập nhật seen status.
  final bool isArchived;

  const StoriesViewerDialog({
    super.key,
    required this.user,
    required this.stories,
    required this.onSeen,
    this.isMe = false,
    this.isArchived = false,
  });

  @override
  State<StoriesViewerDialog> createState() => _StoriesViewerDialogState();
}

class _StoriesViewerDialogState extends State<StoriesViewerDialog> {
  final StoryController _controller = StoryController();
  List<StoryItem> _storyItems = [];
  int _viewerCount = 0;

  /// Index of the story currently being shown by the player.
  int _currentIndex = 0;

  /// Tracks which story IDs have already had a view recorded this session
  /// to avoid counting the same story twice if the player re-triggers the event.
  final Set<String> _viewedStoryIds = {};

  @override
  void initState() {
    super.initState();
    _initStoryItems();
    if (widget.isMe && widget.stories.isNotEmpty) {
      _loadViewerCount(widget.stories[0].id);
    }
  }

  void _initStoryItems() {
    _storyItems = widget.stories.map((story) {
      if (story.contentType == StoryContentType.video) {
        return StoryItem.pageVideo(
          story.contentUrl,
          controller: _controller,
          duration: story.duration != null ? Duration(seconds: story.duration!) : null,
        );
      } else {
        return StoryItem.inlineImage(
          url: story.contentUrl,
          controller: _controller,
          duration: const Duration(seconds: 5),
        );
      }
    }).toList();
  }

  /// Ghi lượt xem của người dùng hiện tại qua Go Backend API.
  Future<void> _recordView(String storyId) async {
    try {
      final storiesRepository = context.read<StoriesRepository>();
      await storiesRepository.recordStoryView(storyId: storyId);
    } catch (_) {}
  }

  Future<void> _loadViewerCount(String storyId) async {
    // Viewer count is handled by backend story feed
    if (mounted) {
      setState(() => _viewerCount = 1);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Ghi lượt xem cho story đang xem hiện tại rồi đóng dialog.
  void _recordCurrentViewAndClose() {
    if (widget.stories.isNotEmpty && !widget.isArchived) {
      final currentStory = widget.stories[_currentIndex];
      widget.onSeen(currentStory);
      if (!widget.isMe && !_viewedStoryIds.contains(currentStory.id)) {
        _viewedStoryIds.add(currentStory.id);
        _recordView(currentStory.id);
      }
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 450, maxHeight: 800),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Colors.black,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              children: [
                // Story View Content Player
                StoryView(
                  storyItems: _storyItems,
                  controller: _controller,
                  inline: true,
                  onStoryShow: (item, index) {
                    if (index > 0 && !widget.isArchived) {
                      final prevStory = widget.stories[_currentIndex];
                      widget.onSeen(prevStory);
                      if (!widget.isMe && !_viewedStoryIds.contains(prevStory.id)) {
                        _viewedStoryIds.add(prevStory.id);
                        _recordView(prevStory.id);
                      }
                    }
                    _currentIndex = index;
                    if (widget.isMe) {
                      _loadViewerCount(widget.stories[index].id);
                    }
                  },
                  onComplete: () {
                    if (widget.stories.isNotEmpty && !widget.isArchived) {
                      final lastStory = widget.stories[_currentIndex];
                      widget.onSeen(lastStory);
                      if (!widget.isMe && !_viewedStoryIds.contains(lastStory.id)) {
                        _viewedStoryIds.add(lastStory.id);
                        _recordView(lastStory.id);
                      }
                    }
                    Navigator.of(context).pop();
                  },
                  onVerticalSwipeComplete: (direction) {
                    if (widget.stories.isNotEmpty && !widget.isArchived) {
                      final currentStory = widget.stories[_currentIndex];
                      widget.onSeen(currentStory);
                      if (!widget.isMe && !_viewedStoryIds.contains(currentStory.id)) {
                        _viewedStoryIds.add(currentStory.id);
                        _recordView(currentStory.id);
                      }
                    }
                    Navigator.of(context).pop();
                  },
                ),

                // Author Header Overlay
                Positioned(
                  top: 40,
                  left: 16,
                  right: 16,
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundImage: widget.user.avatarUrl != null && widget.user.avatarUrl!.isNotEmpty
                            ? NetworkImage(widget.user.avatarUrl!)
                            : null,
                        child: widget.user.avatarUrl == null || widget.user.avatarUrl!.isEmpty
                            ? Text(widget.user.username?.substring(0, 1).toUpperCase() ?? 'U')
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        widget.isMe ? 'Tin của bạn' : (widget.user.username ?? 'user'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white, size: 24),
                        onPressed: _recordCurrentViewAndClose,
                      ),
                    ],
                  ),
                ),

                // Viewer count bar — only shown for the story owner
                if (widget.isMe)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Colors.black.withOpacity(0.7),
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.remove_red_eye_outlined,
                            color: Colors.white70,
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '$_viewerCount người đã xem',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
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
      ),
    );
  }
}
