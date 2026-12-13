part of 'notifications_cubit.dart';

enum NotificationsStatus { initial, loading, success, failure }

class NotificationsState extends Equatable {
  const NotificationsState({
    required this.status,
    required this.notifications,
    required this.unreadCount,
  });

  const NotificationsState.initial()
      : this(
          status: NotificationsStatus.initial,
          notifications: const [],
          unreadCount: 0,
        );

  final NotificationsStatus status;
  final List<Map<String, dynamic>> notifications;
  final int unreadCount;

  NotificationsState copyWith({
    NotificationsStatus? status,
    List<Map<String, dynamic>>? notifications,
    int? unreadCount,
  }) {
    return NotificationsState(
      status: status ?? this.status,
      notifications: notifications ?? this.notifications,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }

  @override
  List<Object> get props => [status, notifications, unreadCount];
}
