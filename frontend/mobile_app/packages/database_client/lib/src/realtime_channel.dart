import 'package:flutter/foundation.dart';

typedef BroadcastDispatcher = void Function(String event, Map<String, dynamic> payload);

/// Realtime Channel for Go Gateway WebSocket and reactive event dispatching.
class RealtimeChannel {
  RealtimeChannel({this.topic = '', this.onUnsubscribe, this.onBroadcastSent});

  final String topic;
  final VoidCallback? onUnsubscribe;
  final BroadcastDispatcher? onBroadcastSent;
  final Map<String, List<void Function(Map<String, dynamic> payload)>> _broadcastCallbacks = {};

  RealtimeChannel subscribe() => this;

  void unsubscribe() {
    _broadcastCallbacks.clear();
    onUnsubscribe?.call();
  }

  void onBroadcast({
    required String event,
    required void Function(Map<String, dynamic> payload) callback,
  }) {
    _broadcastCallbacks.putIfAbsent(event, () => []).add(callback);
  }

  void dispatchIncoming(String event, Map<String, dynamic> payload) {
    final cbs = _broadcastCallbacks[event];
    if (cbs != null) {
      for (final cb in List.of(cbs)) {
        cb(payload);
      }
    }
  }

  void sendBroadcast({
    required String event,
    required Map<String, dynamic> payload,
  }) {
    dispatchIncoming(event, payload);
    onBroadcastSent?.call(event, payload);
  }

  void sendBroadcastMessage({
    required String event,
    required Map<String, dynamic> payload,
  }) =>
      sendBroadcast(event: event, payload: payload);
}
