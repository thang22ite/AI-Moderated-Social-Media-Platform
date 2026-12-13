import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:chats_repository/chats_repository.dart';
import 'package:shared/shared.dart';
import 'package:url_launcher/url_launcher.dart';

class ChatMediaGalleryView extends StatefulWidget {
  const ChatMediaGalleryView({required this.chatId, super.key});

  final String chatId;

  @override
  State<ChatMediaGalleryView> createState() => _ChatMediaGalleryViewState();
}

class _ChatMediaGalleryViewState extends State<ChatMediaGalleryView> {
  List<Message> _chatMedia = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMedia();
  }

  Future<void> _loadMedia() async {
    try {
      final chatsRepository = context.read<ChatsRepository>();
      final media = await chatsRepository.getChatMedia(
        chatId: widget.chatId,
        type: 'media',
      );
      setState(() {
        _chatMedia = media;
        _isLoading = false;
      });
    } catch (_) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _viewImageFull(String url) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              child: Image.network(url, fit: BoxFit.contain),
            ),
            Positioned(
              top: 16,
              right: 16,
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(dialogContext),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ảnh & Video đã gửi', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _chatMedia.isEmpty
              ? const Center(
                  child: Text(
                    'Chưa có hình ảnh hoặc video nào được gửi',
                    style: TextStyle(color: Colors.grey),
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: _chatMedia.length,
                  itemBuilder: (context, index) {
                    final msg = _chatMedia[index];
                    final isImage = msg.type == MessageType.image;

                    return InkWell(
                      onTap: () => _viewImageFull(msg.message),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.network(msg.message, fit: BoxFit.cover),
                            if (!isImage)
                              const Center(
                                child: CircleAvatar(
                                  backgroundColor: Colors.black54,
                                  child: Icon(Icons.play_arrow, color: Colors.white),
                                ),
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
