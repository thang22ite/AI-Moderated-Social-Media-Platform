import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:chats_repository/chats_repository.dart';
import 'package:shared/shared.dart';

class ChatSearchMessagesView extends StatefulWidget {
  const ChatSearchMessagesView({required this.chatId, super.key});

  final String chatId;

  @override
  State<ChatSearchMessagesView> createState() => _ChatSearchMessagesViewState();
}

class _ChatSearchMessagesViewState extends State<ChatSearchMessagesView> {
  final _searchController = TextEditingController();
  List<Message> _searchResults = [];
  bool _isLoading = false;
  bool _hasSearched = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performSearch(String query) async {
    if (query.trim().isEmpty) return;
    setState(() {
      _isLoading = true;
      _hasSearched = true;
    });

    try {
      final chatsRepository = context.read<ChatsRepository>();
      final results = await chatsRepository.searchMessages(
        chatId: widget.chatId,
        query: query,
      );
      setState(() {
        _searchResults = results;
        _isLoading = false;
      });
    } catch (_) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          decoration: const InputDecoration(
            hintText: 'Tìm kiếm tin nhắn...',
            border: InputBorder.none,
          ),
          autofocus: true,
          onSubmitted: _performSearch,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => _performSearch(_searchController.text),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : !_hasSearched
              ? const Center(
                  child: Text(
                    'Nhập từ khóa để tìm kiếm tin nhắn',
                    style: TextStyle(color: Colors.grey),
                  ),
                )
              : _searchResults.isEmpty
                  ? const Center(
                      child: Text(
                        'Không tìm thấy kết quả nào',
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _searchResults.length,
                      itemBuilder: (context, index) {
                        final msg = _searchResults[index];
                        final senderName = msg.sender?.username ?? 'User';

                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundImage: msg.sender?.avatarUrl != null && msg.sender!.avatarUrl!.isNotEmpty
                                  ? NetworkImage(msg.sender!.avatarUrl!)
                                  : null,
                              child: msg.sender?.avatarUrl == null || msg.sender!.avatarUrl!.isEmpty
                                  ? Text(senderName.substring(0, 1).toUpperCase())
                                  : null,
                            ),
                            title: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(senderName, style: const TextStyle(fontWeight: FontWeight.bold)),
                                Text(
                                  '${msg.createdAt.day}/${msg.createdAt.month} ${msg.createdAt.hour}:${msg.createdAt.minute.toString().padLeft(2, '0')}',
                                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                                ),
                              ],
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(msg.message),
                            ),
                          ),
                        );
                      },
                    ),
    );
  }
}
