import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:chats_repository/chats_repository.dart';
import 'package:shared/shared.dart';
import 'package:url_launcher/url_launcher.dart';

class ChatFilesGalleryView extends StatefulWidget {
  const ChatFilesGalleryView({required this.chatId, super.key});

  final String chatId;

  @override
  State<ChatFilesGalleryView> createState() => _ChatFilesGalleryViewState();
}

class _ChatFilesGalleryViewState extends State<ChatFilesGalleryView> {
  List<Message> _chatFiles = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFiles();
  }

  Future<void> _loadFiles() async {
    try {
      final chatsRepository = context.read<ChatsRepository>();
      final media = await chatsRepository.getChatMedia(
        chatId: widget.chatId,
        type: 'file',
      );
      setState(() {
        _chatFiles = media;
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
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tài liệu đã gửi', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _chatFiles.isEmpty
              ? const Center(
                  child: Text(
                    'Chưa có tài liệu nào được gửi',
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
                  itemCount: _chatFiles.length,
                  itemBuilder: (context, index) {
                    final msg = _chatFiles[index];

                    return InkWell(
                      onTap: () async {
                        final fileUrl = msg.replyMessageAttachmentUrl ?? msg.message;
                        final uri = Uri.parse(fileUrl);
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        }
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: theme.brightness == Brightness.dark
                              ? Colors.grey[850]
                              : Colors.grey[200],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: theme.dividerColor),
                        ),
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.insert_drive_file, size: 36, color: Color(0xFFbc1888)),
                            const SizedBox(height: 8),
                            Expanded(
                              child: Text(
                                msg.message,
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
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
