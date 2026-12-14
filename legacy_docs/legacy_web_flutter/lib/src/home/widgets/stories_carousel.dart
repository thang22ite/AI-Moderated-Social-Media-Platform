import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:user_repository/user_repository.dart';
import 'package:stories_repository/stories_repository.dart';
import 'package:shared/shared.dart';
import 'stories_viewer_dialog.dart';
import 'create_story_dialog.dart';

class StoriesCarousel extends StatefulWidget {
  const StoriesCarousel({super.key});

  @override
  State<StoriesCarousel> createState() => _StoriesCarouselState();
}

class _StoriesCarouselState extends State<StoriesCarousel> {
  bool _isLoading = true;
  List<UserStoriesGroup> _groups = [];
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _loadStoriesData();
  }

  Future<void> _loadStoriesData() async {
    try {
      final userRepository = context.read<UserRepository>();
      final storiesRepository = context.read<StoriesRepository>();
      final currentUserId = userRepository.currentUserId!;
      _currentUserId = currentUserId;

      // 1. Fetch current user profile
      final currentUser =
          await userRepository.profile(id: currentUserId).first;

      // 2. Fetch stories already grouped and ordered by the backend
      final groups = await storiesRepository.getGroupedStories();
      final meGroup = groups.where((g) => g.isMe).firstOrNull;

      final List<UserStoriesGroup> loadedGroups = [
        UserStoriesGroup(
          user: currentUser,
          stories: meGroup?.stories ?? const [],
          isMe: true,
          hasUnseen: meGroup?.hasUnseen ?? false,
        ),
        for (final grp in groups)
          if (!grp.isMe && grp.stories.isNotEmpty)
            UserStoriesGroup(
              user: grp.user,
              stories: grp.stories,
              isMe: false,
              hasUnseen: grp.hasUnseen,
            ),
      ];

      if (mounted) {
        setState(() {
          _groups = loadedGroups;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _viewStories(UserStoriesGroup group) {
    if (group.stories.isEmpty) return;
    final viewerId = _currentUserId;
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.9),
      builder: (context) {
        return StoriesViewerDialog(
          user: group.user,
          stories: group.stories,
          isMe: group.isMe,
          onSeen: (story) {
            if (viewerId != null) {
              // Mark seen by the current viewer (not the story author)
              context.read<StoriesRepository>().setUserStorySeen(
                    story: story,
                    userId: viewerId,
                  );
            }
          },
        );
      },
    ).then((_) {
      // Reload on close to update seen statuses
      _loadStoriesData();
    });
  }

  void _createNewStory() {
    showDialog(
      context: context,
      builder: (context) {
        return const CreateStoryDialog();
      },
    ).then((success) {
      if (success == true) {
        _loadStoriesData();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isLoading) {
      return const SizedBox(
        height: 110,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Container(
      height: 110,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _groups.length,
        itemBuilder: (context, index) {
          final group = _groups[index];
          final hasActiveStories = group.stories.isNotEmpty;
          final allSeen = hasActiveStories && !group.hasUnseen;

          return Padding(
            padding: const EdgeInsets.only(right: 16),
            child: GestureDetector(
              onTap: () {
                if (hasActiveStories) {
                  _viewStories(group);
                } else if (group.isMe) {
                  _createNewStory();
                }
              },
              onLongPress: group.isMe ? _createNewStory : null,
              child: Column(
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      // Avatar outer ring indicator for stories
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: hasActiveStories
                              ? allSeen
                                  ? const LinearGradient(
                                      colors: [Colors.grey, Colors.grey],
                                    )
                                  : const LinearGradient(
                                      colors: [
                                        Color(0xFF8a3ab9),
                                        Color(0xFFe95950),
                                        Color(0xFFfccc63),
                                      ],
                                      begin: Alignment.topRight,
                                      end: Alignment.bottomLeft,
                                    )
                              : null,
                          border: !hasActiveStories
                              ? Border.all(color: theme.dividerColor, width: 1.5)
                              : null,
                        ),
                        padding: const EdgeInsets.all(3),
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: theme.cardColor,
                          ),
                          padding: const EdgeInsets.all(2),
                          child: CircleAvatar(
                            backgroundImage: group.user.avatarUrl != null && group.user.avatarUrl!.isNotEmpty
                                ? NetworkImage(group.user.avatarUrl!)
                                : null,
                            child: group.user.avatarUrl == null || group.user.avatarUrl!.isEmpty
                                ? Text(
                                    group.user.username?.substring(0, 1).toUpperCase() ?? 'U',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  )
                                : null,
                          ),
                        ),
                      ),

                      // Plus (+) button for current user — always shown
                      // so they can add another story even if they already have one
                      if (group.isMe)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: GestureDetector(
                            onTap: _createNewStory,
                            child: Container(
                              decoration: const BoxDecoration(
                                color: Color(0xFFbc1888),
                                shape: BoxShape.circle,
                              ),
                              padding: const EdgeInsets.all(3),
                              child: const Icon(
                                Icons.add,
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    group.isMe ? 'Tin của bạn' : (group.user.username ?? 'user'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: hasActiveStories && !allSeen ? FontWeight.bold : FontWeight.normal,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class UserStoriesGroup {
  final User user;
  final List<Story> stories;
  final bool isMe;
  final bool hasUnseen;

  UserStoriesGroup({
    required this.user,
    required this.stories,
    required this.isMe,
    this.hasUnseen = false,
  });
}
