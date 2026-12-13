import 'package:database_client/database_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_instagram_clone/notifications/cubit/notifications_cubit.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  static Route<void> route() => MaterialPageRoute(
        builder: (_) => const NotificationsPage(),
      );

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => NotificationsCubit(
        databaseClient: context.read<DatabaseClient>(),
      )..fetchNotifications(),
      child: const _NotificationsView(),
    );
  }
}

class _NotificationsView extends StatelessWidget {
  const _NotificationsView();

  String _formatTime(String? dateStr) {
    if (dateStr == null) return '';
    try {
      final dt = DateTime.parse(dateStr).toLocal();
      final diff = DateTime.now().difference(dt);
      if (diff.inMinutes < 1) return 'Vừa xong';
      if (diff.inMinutes < 60) return '${diff.inMinutes}p';
      if (diff.inHours < 24) return '${diff.inHours}h';
      return '${diff.inDays}d';
    } catch (_) {
      return '';
    }
  }

  Widget _buildTypeIcon(String? type) {
    switch (type) {
      case 'like':
        return const Icon(Icons.favorite, color: Colors.red, size: 16);
      case 'comment':
        return const Icon(Icons.chat_bubble, color: Colors.blue, size: 16);
      case 'follow':
        return const Icon(Icons.person_add, color: Colors.green, size: 16);
      default:
        return const Icon(Icons.notifications, color: Colors.amber, size: 16);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotificationsCubit, NotificationsState>(
      builder: (context, state) {
        final isLoading = state.status == NotificationsStatus.loading;
        final notifications = state.notifications;
        final unreadCount = state.unreadCount;

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Thông báo',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            actions: [
              if (unreadCount > 0)
                TextButton(
                  onPressed: () =>
                      context.read<NotificationsCubit>().markAllAsRead(),
                  child: const Text('Đọc tất cả'),
                ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () =>
                context.read<NotificationsCubit>().fetchNotifications(),
            child: isLoading && notifications.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : notifications.isEmpty
                    ? LayoutBuilder(
                        builder: (context, constraints) =>
                            SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight,
                            ),
                            child: Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.notifications_none_outlined,
                                    size: 64,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Chưa có thông báo nào',
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: notifications.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = notifications[index];
                          final id = item['id'] as String? ?? '';
                          final isRead = item['is_read'] as bool? ?? false;
                          final type = item['type'] as String? ?? '';
                          final title =
                              item['title'] as String? ?? 'Thông báo mới';
                          final body = item['body'] as String? ?? '';
                          final createdAt = item['created_at'] as String?;

                          return ListTile(
                            onTap: () {
                              if (!isRead && id.isNotEmpty) {
                                context
                                    .read<NotificationsCubit>()
                                    .markAsRead(id, index);
                              }
                            },
                            tileColor: isRead
                                ? null
                                : Theme.of(context)
                                    .primaryColor
                                    .withValues(alpha: 0.06),
                            leading: Stack(
                              children: [
                                CircleAvatar(
                                  backgroundColor: Colors.grey.shade200,
                                  child: _buildTypeIcon(type),
                                ),
                                if (!isRead)
                                  Positioned(
                                    right: 0,
                                    top: 0,
                                    child: Container(
                                      width: 10,
                                      height: 10,
                                      decoration: const BoxDecoration(
                                        color: Colors.blue,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            title: Text(
                              title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: isRead
                                    ? FontWeight.normal
                                    : FontWeight.w600,
                              ),
                            ),
                            subtitle: body.isNotEmpty
                                ? Text(
                                    body,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  )
                                : null,
                            trailing: Text(
                              _formatTime(createdAt),
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          );
                        },
                      ),
          ),
        );
      },
    );
  }
}
