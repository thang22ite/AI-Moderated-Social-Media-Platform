import 'package:bloc/bloc.dart';
import 'package:database_client/database_client.dart';
import 'package:equatable/equatable.dart';

part 'notifications_state.dart';

class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit({required DatabaseClient databaseClient})
      : _databaseClient = databaseClient,
        super(const NotificationsState.initial());

  final DatabaseClient _databaseClient;

  Future<void> fetchNotifications() async {
    emit(state.copyWith(status: NotificationsStatus.loading));
    try {
      final res = await _databaseClient.getNotifications();
      final items = (res['items'] as List<dynamic>? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final unread = (res['unread_count'] as num?)?.toInt() ?? 0;
      emit(
        state.copyWith(
          status: NotificationsStatus.success,
          notifications: items,
          unreadCount: unread,
        ),
      );
    } catch (_) {
      emit(state.copyWith(status: NotificationsStatus.failure));
    }
  }

  Future<void> markAllAsRead() async {
    try {
      await _databaseClient.markAllNotificationsAsRead();
      final updated = state.notifications
          .map((item) => {...item, 'is_read': true})
          .toList();
      emit(
        state.copyWith(
          notifications: updated,
          unreadCount: 0,
        ),
      );
    } catch (_) {}
  }

  Future<void> markAsRead(String id, int index) async {
    try {
      await _databaseClient.markNotificationAsRead(id);
      final updated = List<Map<String, dynamic>>.from(state.notifications);
      var wasUnread = false;
      if (index >= 0 && index < updated.length) {
        wasUnread = updated[index]['is_read'] != true;
        updated[index] = {...updated[index], 'is_read': true};
      }
      final nextUnread = (wasUnread && state.unreadCount > 0)
          ? state.unreadCount - 1
          : state.unreadCount;
      emit(
        state.copyWith(
          notifications: updated,
          unreadCount: nextUnread,
        ),
      );
    } catch (_) {}
  }
}
