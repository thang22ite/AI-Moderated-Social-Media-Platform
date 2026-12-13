import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../app/bloc/app_bloc.dart';

class HomeLayout extends StatelessWidget {
  final Widget child;

  const HomeLayout({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appBloc = context.watch<AppBloc>();
    final currentUser = appBloc.state.user;

    // Active path to determine active sidebar item
    final location = GoRouterState.of(context).uri.toString();

    return Scaffold(
      body: Row(
        children: [
          // 1. LEFT SIDEBAR NAVIGATION
          Container(
            width: 240,
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: theme.dividerColor, width: 1),
              ),
              color: theme.cardColor,
            ),
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Instagram Title Logo
                InkWell(
                  onTap: () => context.go('/'),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                    child: ShaderMask(
                      shaderCallback: (bounds) => const LinearGradient(
                        colors: [
                          Color(0xFFbc1888),
                          Color(0xFFf09433),
                        ],
                      ).createShader(bounds),
                      child: const Text(
                        'InstaWeb',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Navigation Items
                _SidebarItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home,
                  label: 'Trang chủ',
                  isActive: location == '/' || location == '/feed',
                  onTap: () => context.go('/'),
                ),
                const SizedBox(height: 8),
                _SidebarItem(
                  icon: Icons.search_outlined,
                  activeIcon: Icons.search,
                  label: 'Tìm kiếm',
                  isActive: location == '/search',
                  onTap: () => context.go('/search'),
                ),
                const SizedBox(height: 8),
                _SidebarItem(
                  icon: Icons.explore_outlined,
                  activeIcon: Icons.explore,
                  label: 'Khám phá',
                  isActive: location == '/explore',
                  onTap: () => context.go('/explore'),
                ),
                const SizedBox(height: 8),
                _SidebarItem(
                  icon: Icons.video_collection_outlined,
                  activeIcon: Icons.video_collection,
                  label: 'Reels',
                  isActive: location == '/reels',
                  onTap: () => context.go('/reels'),
                ),
                const SizedBox(height: 8),
                _SidebarItem(
                  icon: Icons.mail_outline,
                  activeIcon: Icons.mail,
                  label: 'Tin nhắn',
                  isActive: location.startsWith('/chats'),
                  onTap: () => context.go('/chats'),
                ),
                const SizedBox(height: 8),
                _SidebarItem(
                  icon: Icons.add_box_outlined,
                  activeIcon: Icons.add_box,
                  label: 'Tạo bài viết',
                  isActive: location == '/create-post',
                  onTap: () => context.go('/create-post'),
                ),
                const SizedBox(height: 8),
                _SidebarItem(
                  icon: Icons.person_outline,
                  activeIcon: Icons.person,
                  label: 'Trang cá nhân',
                  isActive: location.startsWith('/profile') && location != '/profile/edit',
                  onTap: () => context.go('/profile/${currentUser.id}'),
                ),

                const Spacer(),

                // Current User info card
                if (!currentUser.isAnonymous) ...[
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    leading: CircleAvatar(
                      backgroundImage: currentUser.avatarUrl != null && currentUser.avatarUrl!.isNotEmpty
                          ? NetworkImage(currentUser.avatarUrl!)
                          : null,
                      child: currentUser.avatarUrl == null || currentUser.avatarUrl!.isEmpty
                          ? Text(currentUser.username?.substring(0, 1).toUpperCase() ?? 'U')
                          : null,
                    ),
                    title: Text(
                      currentUser.fullName ?? 'Người dùng',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    subtitle: Text(
                      '@${currentUser.username ?? 'user'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Logout
                if (appBloc.state.logoutFailed)
                  Text('Đăng xuất thất bại. Vui lòng thử lại.',
                      style: TextStyle(color: theme.colorScheme.error)),
                _SidebarItem(
                  icon: Icons.logout_outlined,
                  activeIcon: Icons.logout,
                  label: appBloc.state.logoutFailed ? 'Thử lại' : 'Đăng xuất',
                  isActive: false,
                  onTap: () {
                    context.read<AppBloc>().add(const AppLogoutRequested());
                  },
                ),
              ],
            ),
          ),

          // 2. MAIN CONTENT AREA
          Expanded(
            child: Container(
              color: theme.scaffoldBackgroundColor,
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeColor = const Color(0xFFbc1888);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isActive ? theme.primaryColor.withOpacity(0.05) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              isActive ? activeIcon : icon,
              color: isActive ? activeColor : theme.iconTheme.color,
              size: 26,
            ),
            const SizedBox(width: 16),
            Text(
              label,
              style: TextStyle(
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                color: isActive ? activeColor : theme.textTheme.bodyLarge?.color,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
