import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:posts_repository/posts_repository.dart';
import 'package:stories_repository/stories_repository.dart';
import 'package:user_repository/user_repository.dart';
import 'package:shared/shared.dart';
import '../../home/widgets/stories_viewer_dialog.dart';

class ProfilePage extends StatefulWidget {
  final String userId;

  const ProfilePage({super.key, required this.userId});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  void _showFollowList(BuildContext context, {required bool isFollowers}) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        final userRepository = context.read<UserRepository>();
        return FutureBuilder<List<User>>(
          future: isFollowers
              ? userRepository.getFollowers(userId: widget.userId)
              : userRepository.getFollowings(userId: widget.userId),
          builder: (context, snapshot) {
            return AlertDialog(
              title: Text(
                isFollowers ? 'Người theo dõi' : 'Đang theo dõi',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              content: SizedBox(
                width: 400,
                height: 400,
                child: snapshot.connectionState == ConnectionState.waiting
                    ? const Center(child: CircularProgressIndicator())
                    : snapshot.hasError
                        ? Center(child: Text('Lỗi: ${snapshot.error}'))
                        : (snapshot.data == null || snapshot.data!.isEmpty)
                            ? Center(
                                child: Text(
                                  isFollowers
                                      ? 'Chưa có người theo dõi nào.'
                                      : 'Chưa theo dõi ai.',
                                  style: const TextStyle(color: Colors.grey),
                                ),
                              )
                            : ListView.builder(
                                itemCount: snapshot.data!.length,
                                itemBuilder: (context, index) {
                                  final u = snapshot.data![index];
                                  return ListTile(
                                    leading: CircleAvatar(
                                      backgroundImage: u.avatarUrl != null && u.avatarUrl!.isNotEmpty
                                          ? NetworkImage(u.avatarUrl!)
                                          : null,
                                      child: u.avatarUrl == null || u.avatarUrl!.isEmpty
                                          ? Text(u.username?.substring(0, 1).toUpperCase() ?? 'U')
                                          : null,
                                    ),
                                    title: Text(
                                      u.fullName ?? 'User',
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                    subtitle: Text('@${u.username}'),
                                    trailing: TextButton(
                                      onPressed: () {
                                        Navigator.pop(dialogContext);
                                        context.go('/profile/${u.id}');
                                      },
                                      child: const Text(
                                        'Xem',
                                        style: TextStyle(
                                          color: Color(0xFFbc1888),
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Đóng'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final userRepository = context.read<UserRepository>();
    final currentUserId = userRepository.currentUserId;
    final isMe = widget.userId == currentUserId;

    return StreamBuilder<User>(
      stream: userRepository.profile(id: widget.userId),
      builder: (context, userSnapshot) {
        if (userSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final user = userSnapshot.data;
        if (user == null || user.isAnonymous) {
          return const Scaffold(body: Center(child: Text('Không tìm thấy người dùng này.')));
        }

        return Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Profile Header Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Avatar
                    CircleAvatar(
                      radius: 60,
                      backgroundImage: user.avatarUrl != null && user.avatarUrl!.isNotEmpty
                          ? NetworkImage(user.avatarUrl!)
                          : null,
                      child: user.avatarUrl == null || user.avatarUrl!.isEmpty
                          ? Text(
                              user.username?.substring(0, 1).toUpperCase() ?? 'U',
                              style: const TextStyle(fontSize: 40),
                            )
                          : null,
                    ),
                    const SizedBox(width: 48),

                    // User Info & Metadata
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Username and Edit/Follow button
                          Row(
                            children: [
                              Text(
                                '@${user.username}',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w300,
                                ),
                              ),
                              const SizedBox(width: 24),
                              if (isMe)
                                OutlinedButton(
                                  onPressed: () {
                                    context.go('/profile/edit');
                                  },
                                  child: const Text('Chỉnh sửa trang cá nhân'),
                                )
                              else
                                StreamBuilder<bool>(
                                  stream: userRepository.followingStatus(
                                    userId: user.id,
                                    followerId: currentUserId,
                                  ),
                                  builder: (context, followSnapshot) {
                                    final isFollowing = followSnapshot.data ?? false;
                                    return ElevatedButton(
                                      onPressed: () async {
                                        await userRepository.follow(
                                          followToId: user.id,
                                          followerId: currentUserId,
                                        );
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: isFollowing
                                            ? Colors.grey[200]
                                            : const Color(0xFFbc1888),
                                        foregroundColor:
                                            isFollowing ? Colors.black : Colors.white,
                                        elevation: 0,
                                      ),
                                      child: Text(
                                        isFollowing ? 'Đang theo dõi' : 'Theo dõi',
                                        style: const TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          // Count Statistics
                          Row(
                            children: [
                              // Posts count
                              StreamBuilder<int>(
                                stream: context.read<PostsRepository>().postsAmountOf(userId: user.id),
                                builder: (context, snapshot) {
                                  return _StatItem(
                                    count: snapshot.data ?? 0,
                                    label: 'bài viết',
                                  );
                                },
                              ),
                              const SizedBox(width: 40),

                              // Followers count
                              StreamBuilder<int>(
                                stream: userRepository.followersCountOf(userId: user.id),
                                builder: (context, snapshot) {
                                  return InkWell(
                                    onTap: () => _showFollowList(context, isFollowers: true),
                                    borderRadius: BorderRadius.circular(4),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                      child: _StatItem(
                                        count: snapshot.data ?? 0,
                                        label: 'người theo dõi',
                                      ),
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(width: 40),

                              // Followings count
                              StreamBuilder<int>(
                                stream: userRepository.followingsCountOf(userId: user.id),
                                builder: (context, snapshot) {
                                  return InkWell(
                                    onTap: () => _showFollowList(context, isFollowers: false),
                                    borderRadius: BorderRadius.circular(4),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                      child: _StatItem(
                                        count: snapshot.data ?? 0,
                                        label: 'đang theo dõi',
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          // Full name and description
                          Text(
                            user.fullName ?? 'Người dùng Instagram',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 48),
                const Divider(height: 1),
                const SizedBox(height: 24),

                // 2. Archived Stories Row
                StreamBuilder<List<Story>>(
                  stream: context.read<StoriesRepository>().getArchivedStories(
                    userId: user.id,
                  ),
                  builder: (context, archiveSnapshot) {
                    final archivedStories = archiveSnapshot.data ?? [];
                    if (archivedStories.isEmpty) return const SizedBox.shrink();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.history,
                              size: 18,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Tin đã lưu trữ',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 96,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: archivedStories.length,
                            itemBuilder: (context, idx) {
                              final story = archivedStories[idx];
                              return Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: GestureDetector(
                                  onTap: () {
                                    showDialog(
                                      context: context,
                                      barrierColor: Colors.black.withOpacity(0.9),
                                      builder: (_) => StoriesViewerDialog(
                                        user: user,
                                        stories: archivedStories
                                            .skip(idx)
                                            .toList(),
                                        isMe: isMe,
                                        isArchived: true,
                                        onSeen: (_) {},
                                      ),
                                    );
                                  },
                                  child: Stack(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          width: 72,
                                          height: 96,
                                          color: Colors.grey[800],
                                          child: story.contentUrl.isNotEmpty
                                              ? Image.network(
                                                  story.contentUrl,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) =>
                                                      const Icon(
                                                    Icons.broken_image,
                                                    color: Colors.white54,
                                                  ),
                                                )
                                              : const Icon(
                                                  Icons.image_not_supported_outlined,
                                                  color: Colors.white54,
                                                ),
                                        ),
                                      ),
                                      // Overlay: hiển thị icon lưu trữ
                                      Positioned(
                                        bottom: 4,
                                        right: 4,
                                        child: Container(
                                          padding: const EdgeInsets.all(3),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withOpacity(0.6),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.archive_outlined,
                                            color: Colors.white70,
                                            size: 12,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Divider(height: 1),
                        const SizedBox(height: 24),
                      ],
                    );
                  },
                ),

                // 2. Posts Grid List (Realtime using StreamBuilder)
                StreamBuilder<List<Post>>(
                  stream: context.read<PostsRepository>().postsOf(userId: user.id),
                  builder: (context, postsSnapshot) {
                    if (postsSnapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final posts = postsSnapshot.data ?? [];
                    if (posts.isEmpty) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 64),
                          child: Column(
                            children: [
                              Icon(Icons.camera_alt_outlined, size: 64, color: Colors.grey),
                              SizedBox(height: 16),
                              Text(
                                'Chưa có bài viết nào',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 28,
                        mainAxisSpacing: 28,
                        childAspectRatio: 1.0,
                      ),
                      itemCount: posts.length,
                      itemBuilder: (context, index) {
                        final post = posts[index];
                        final mediaUrl = post.media.isNotEmpty ? post.media.first.url : '';

                        return InkWell(
                          onTap: () => context.go('/posts/${post.id}'),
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
                                  if (mediaUrl.isNotEmpty)
                                    Image.network(
                                      mediaUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) =>
                                          const Icon(Icons.broken_image, color: Colors.white),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatItem extends StatelessWidget {
  final int count;
  final String label;

  const _StatItem({required this.count, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          '$count ',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 16),
        ),
      ],
    );
  }
}
