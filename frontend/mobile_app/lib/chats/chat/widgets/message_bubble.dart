import 'dart:ui' show PointerDeviceKind;

import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_instagram_clone/app/app.dart';
import 'package:flutter_instagram_clone/chats/chat/chat.dart';
import 'package:flutter_instagram_clone/l10n/l10n.dart';
import 'package:instagram_blocks_ui/instagram_blocks_ui.dart';
import 'package:shared/shared.dart';
import 'package:collection/collection.dart';
import 'package:intl/intl.dart';
import 'package:user_repository/user_repository.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    required this.message,
    required this.isGroup,
    required this.showSenderName,
    required this.participants,
    required this.allMessages,
    required this.isExpanded,
    required this.onToggleExpand,
    this.onMessageTap,
    this.onEditTap,
    this.onReplyTap,
    this.onDeleteTap,
    this.onRepliedMessageTap,
    this.borderRadius,
    super.key,
  });

  final Message message;
  final bool isGroup;
  final bool showSenderName;
  final List<User> participants;
  final List<Message> allMessages;
  final bool isExpanded;
  final VoidCallback onToggleExpand;
  final ValueSetter<Message>? onReplyTap;
  final ValueSetter<Message>? onEditTap;
  final ValueSetter<Message>? onDeleteTap;
  final ValueSetter<String>? onRepliedMessageTap;
  final BorderRadiusGeometry Function({required bool isMine})? borderRadius;
  final OnMessageTap<MessageAction>? onMessageTap;

  bool hasRead(User participant, Message message, List<Message> allMessages) {
    if (participant.id == message.sender?.id) return true;
    if (participant.lastReadMessageId == null) return false;
    if (participant.lastReadMessageId == message.id) return true;
    final readMsg = allMessages.firstWhereOrNull((m) => m.id == participant.lastReadMessageId);
    if (readMsg == null) return false;
    return readMsg.createdAt.isAfter(message.createdAt) ||
        readMsg.createdAt.isAtSameMomentAs(message.createdAt);
  }

  @override
  Widget build(BuildContext context) {
    final user = context.read<AppBloc>().state.user;
    final isMine = message.sender?.id == user.id;
    final messageAlignment = !isMine ? Alignment.topLeft : Alignment.topRight;

    final messageWidget = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Column(
        crossAxisAlignment: isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showSenderName)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 2, right: 4),
              child: Text(
                message.sender?.username ?? '',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[600],
                ),
              ),
            ),
          Align(
            alignment: messageAlignment,
            child: FractionallySizedBox(
              widthFactor: 0.85,
              child: Align(
                alignment: messageAlignment,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: onToggleExpand,
                      onLongPressStart: (details) async {
                        late final onDeleteTap = context.confirmAction(
                          title: context.l10n.deleteMessageText,
                          content: context.l10n.messageDeleteConfirmationText,
                          yesText: context.l10n.deleteText,
                          noText: context.l10n.cancelText,
                          fn: () => this.onDeleteTap?.call(message),
                        );
                        final option = await onMessageTap?.call(
                          TapUpDetails(
                            globalPosition: details.globalPosition,
                            localPosition: details.localPosition,
                            kind: PointerDeviceKind.touch,
                          ),
                          message.id,
                          isMine: isMine,
                          hasSharedPost:
                              message.sharedPost != null ||
                              message.sharedPostId == null && message.sharedPost != null,
                        );
                        if (option == null) return;
                        return switch (option) {
                          MessageAction.delete => onDeleteTap,
                          MessageAction.edit => onEditTap?.call(message),
                          MessageAction.reply => onReplyTap?.call(message),
                        };
                      },
                      child: ClipPath(
                        clipper: ShapeBorderClipper(
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                borderRadius?.call(isMine: isMine) ??
                                const BorderRadius.all(Radius.circular(22)),
                          ),
                        ),
                        child: RepaintBoundary(
                          child: MessageBubbleContent(
                            message: message,
                            onRepliedMessageTap: onRepliedMessageTap,
                          ),
                        ),
                      ),
                    ),
                    MessageReactionsRow(message: message, isMine: isMine),
                  ],
                ),
              ),
            ),
          ),
          // Time & Read Status
          if (isExpanded)
            Align(
              alignment: messageAlignment,
              child: Padding(
                padding: const EdgeInsets.only(top: 2, left: 4, right: 4),
                child: Builder(
                  builder: (context) {
                    final timeStr = message.createdAt.format(context, dateFormat: DateFormat.Hm);
                    String statusText = '';
                    if (isGroup) {
                      final otherParticipants = participants.where((p) => p.id != message.sender?.id).toList();
                      final readers = otherParticipants.where((p) => hasRead(p, message, allMessages)).toList();
                      if (readers.length == otherParticipants.length && otherParticipants.isNotEmpty) {
                        statusText = ' • Tất cả đã xem';
                      } else if (readers.isNotEmpty) {
                        statusText = ' • Đã xem bởi ${readers.length} người';
                      }
                    } else {
                      final otherParticipant = participants.firstWhereOrNull((p) => p.id != user.id);
                      if (otherParticipant != null && hasRead(otherParticipant, message, allMessages)) {
                        statusText = ' • Đã xem bởi ${otherParticipant.displayFullName}';
                      }
                    }
                    return Text(
                      '$timeStr$statusText',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[500],
                      ),
                    );
                  },
                ),
              ),
            )
          else ...[
            // Tiny avatars
            Align(
              alignment: Alignment.centerRight,
              child: Builder(
                builder: (context) {
                  final whoLastReadThis = participants
                      .where((p) =>
                          p.id != user.id &&
                          p.id != message.sender?.id &&
                          p.lastReadMessageId == message.id)
                      .toList();
                  if (whoLastReadThis.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 2, left: 4, right: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: whoLastReadThis.map((p) {
                        return Padding(
                          padding: const EdgeInsets.only(left: 2),
                          child: CircleAvatar(
                            radius: 8,
                            backgroundImage: p.avatarUrl != null && p.avatarUrl!.isNotEmpty
                                ? NetworkImage(p.avatarUrl!)
                                : null,
                            child: p.avatarUrl == null || p.avatarUrl!.isEmpty
                                ? Text(p.username?.substring(0, 1).toUpperCase() ?? 'U', style: const TextStyle(fontSize: 5))
                                : null,
                          ),
                        );
                      }).toList(),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );

    if (isMine || isMine && message.isRead || !isMine && message.isRead) {
      return messageWidget;
    }

    return Viewable(
      itemKey: ValueKey(message.id),
      onSeen: () => context.read<ChatBloc>().add(ChatMessageSeen(message.id)),
      child: messageWidget,
    );
  }
}

class MessageReactionsRow extends StatelessWidget {
  const MessageReactionsRow({required this.message, required this.isMine, super.key});

  final Message message;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    if (message.reactions.isEmpty) return const SizedBox.shrink();

    // Group reactions by emoji
    final grouped = <String, List<String>>{};
    for (final r in message.reactions) {
      grouped.putIfAbsent(r.emoji, () => []).add(r.userId);
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: grouped.entries.map((entry) {
          final emoji = entry.key;
          final count = entry.value.length;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: context.theme.brightness == Brightness.dark ? Colors.grey[850] : Colors.grey[200],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.theme.brightness == Brightness.dark ? Colors.black : Colors.white, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(emoji, style: const TextStyle(fontSize: 12)),
                if (count > 1) ...[
                  const SizedBox(width: 4),
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: context.theme.brightness == Brightness.dark ? Colors.white : Colors.black,
                    ),
                  ),
                ],
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
