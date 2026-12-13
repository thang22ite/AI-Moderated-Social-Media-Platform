import 'dart:io';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:chats_repository/chats_repository.dart';
import 'package:shared/shared.dart';
import 'package:user_repository/user_repository.dart';
import 'package:flutter_instagram_clone/chats/chat/widgets/chat_search_messages_view.dart';
import 'package:flutter_instagram_clone/chats/chat/widgets/chat_media_gallery_view.dart';
import 'package:flutter_instagram_clone/chats/chat/widgets/chat_files_gallery_view.dart';

class ChatDetailsPage extends StatefulWidget {
  const ChatDetailsPage({
    required this.chatId,
    required this.participant,
    super.key,
  });

  final String chatId;
  final User participant;

  @override
  State<ChatDetailsPage> createState() => _ChatDetailsPageState();
}

class _ChatDetailsPageState extends State<ChatDetailsPage> {
  Future<void> _showEditNicknameDialog(
    BuildContext context,
    ChatsRepository chatsRepository,
    User targetUser,
  ) async {
    final controller = TextEditingController(text: targetUser.nickname ?? '');
    final newNickname = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Biệt danh của @${targetUser.username}', style: const TextStyle(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'Nhập biệt danh mới...',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Lưu', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (newNickname != null) {
      final cleanNickname = newNickname.isEmpty ? null : newNickname;
      try {
        await chatsRepository.updateNickname(
          chatId: widget.chatId,
          userId: targetUser.id,
          nickname: cleanNickname,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Đã cập nhật biệt danh'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Lỗi đặt biệt danh: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final chatsRepository = context.read<ChatsRepository>();
    final userRepository = context.read<UserRepository>();
    final currentUserId = userRepository.currentUserId!;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Chi tiết trò chuyện',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: StreamBuilder<List<ChatInbox>>(
        stream: chatsRepository.chatsOf(userId: currentUserId).asBroadcastStream(),
        builder: (context, chatsSnapshot) {
          final chats = chatsSnapshot.data ?? [];
          final activeChat = chats.firstWhereOrNull((c) => c.id == widget.chatId);
          final participant = activeChat?.participant ?? widget.participant;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Participant Info Card
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFFbc1888).withOpacity(0.15),
                        const Color(0xFFfccc63).withOpacity(0.05),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFFbc1888).withOpacity(0.2),
                    ),
                  ),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 36,
                        backgroundImage: participant.avatarUrl != null && participant.avatarUrl!.isNotEmpty
                            ? NetworkImage(participant.avatarUrl!)
                            : null,
                        child: participant.avatarUrl == null || participant.avatarUrl!.isEmpty
                            ? Text(participant.username?.substring(0, 1).toUpperCase() ?? 'U', style: const TextStyle(fontSize: 24))
                            : null,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        participant.displayFullName,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '@${participant.username}',
                        style: TextStyle(
                          fontSize: 14,
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // 2. Chat features list
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.edit_note),
                        title: const Text('Đặt biệt danh cho đối phương'),
                        subtitle: participant.nickname != null
                            ? Text('Biệt danh hiện tại: ${participant.nickname}')
                            : null,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showEditNicknameDialog(context, chatsRepository, participant),
                      ),
                      const Divider(height: 1),
                      StreamBuilder<User>(
                        stream: userRepository.profile(id: currentUserId),
                        builder: (context, userSnapshot) {
                          if (!userSnapshot.hasData) return const SizedBox.shrink();
                          final currentUser = userSnapshot.data!;
                          // Find current user's nickname inside this chat.
                          // Wait, to get current user's nickname, we need to query participant representing current user.
                          // But we can also get it if we join pt (current user) in the query or simply use a direct query.
                          // Actually, we can fetch it, but let's let them edit their own nickname.
                          // How do we fetch the current user's nickname in this conversation?
                          // We can select the participant row for current user. Let's just do a quick stream of the participant's nickname if we want.
                          // For simplicity, we can let them edit it and it updates. Let's provide editing for yourself.
                          return ListTile(
                            leading: const Icon(Icons.edit_note),
                            title: const Text('Đặt biệt danh cho bạn'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _showEditNicknameDialog(context, chatsRepository, currentUser),
                          );
                        },
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.search),
                        title: const Text('Tìm kiếm tin nhắn'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (pageContext) => RepositoryProvider.value(
                                value: chatsRepository,
                                child: ChatSearchMessagesView(
                                  chatId: widget.chatId,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.photo_library),
                        title: const Text('Xem ảnh & video đã gửi'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (pageContext) => RepositoryProvider.value(
                                value: chatsRepository,
                                child: ChatMediaGalleryView(
                                  chatId: widget.chatId,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.insert_drive_file),
                        title: const Text('Xem tài liệu đã gửi'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (pageContext) => RepositoryProvider.value(
                                value: chatsRepository,
                                child: ChatFilesGalleryView(
                                  chatId: widget.chatId,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
