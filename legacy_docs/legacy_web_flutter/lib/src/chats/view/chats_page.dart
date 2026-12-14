import 'dart:async';
import 'dart:js_interop';
import 'dart:math';
import 'package:collection/collection.dart';
import 'package:database_client/database_client.dart' show RealtimeChannel;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:chats_repository/chats_repository.dart';
import 'package:user_repository/user_repository.dart';
import 'package:shared/shared.dart';
import 'package:image_picker/image_picker.dart' as img_picker;
import 'package:url_launcher/url_launcher.dart';
import 'package:web/web.dart' as web;
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';

String getAvatarInitials(String? name) {
  if (name == null || name.trim().isEmpty) return 'U';
  return name.trim().substring(0, 1).toUpperCase();
}

class ChatsPage extends StatefulWidget {
  final String? chatId;

  const ChatsPage({super.key, this.chatId});

  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  final _messageController = TextEditingController();
  final _searchController = TextEditingController();
  List<User> _searchResults = [];
  bool _isSearching = false;
  bool _isUploadingImage = false;
  List<User> _followings = [];
  bool _isLoadingFollowings = false;
  String? _expandedMessageId;
  final List<String> _typingUserIds = [];
  RealtimeChannel? _typingChannel;
  Timer? _typingTimer;
  bool _isTyping = false;

  bool _isRecording = false;
  final _audioRecorder = AudioRecorder();
  Timer? _recordTimer;
  int _recordSeconds = 0;

  RealtimeChannel? _webCallingChannel;
  bool _isCallActive = false;
  bool _isIncomingCall = false;
  bool _isOutgoingCall = false;
  String? _callType;
  String? _otherPartyName;
  String? _otherPartyId;
  int _callSeconds = 0;
  Timer? _callTimer;
  bool _isMuted = false;
  bool _isSpeakerOn = false;

  bool hasRead(User participant, Message message, List<Message> allMessages) {
    if (participant.id == message.sender?.id) return true;
    if (participant.lastReadMessageId == null) return false;
    if (participant.lastReadMessageId == message.id) return true;
    final readMsg = allMessages.firstWhereOrNull((m) => m.id == participant.lastReadMessageId);
    if (readMsg == null) return false;
    return readMsg.createdAt.isAfter(message.createdAt) ||
        readMsg.createdAt.isAtSameMomentAs(message.createdAt);
  }

  void _setupTypingChannel() {
    _typingChannel?.unsubscribe();
    _typingChannel = null;
    setState(() {
      _typingUserIds.clear();
      _isTyping = false;
    });
    _typingTimer?.cancel();

    final chatId = widget.chatId;
    if (chatId == null) return;

    final chatsRepository = context.read<ChatsRepository>();
    _typingChannel = chatsRepository.typingChannel(conversationId: chatId);
    _typingChannel?.onBroadcast(
      event: 'typing',
      callback: (payload) {
        if (!mounted) return;
        final userId = payload['userId'] as String?;
        final isTyping = payload['isTyping'] as bool?;
        if (userId != null && isTyping != null) {
          final currentUserId = chatsRepository.currentUserId;
          if (userId == currentUserId) return;

          setState(() {
            if (isTyping) {
              if (!_typingUserIds.contains(userId)) {
                _typingUserIds.add(userId);
              }
            } else {
              _typingUserIds.remove(userId);
            }
          });
        }
      },
    );
    _typingChannel?.subscribe();
  }

  void _onTextChangedForTyping() {
    final text = _messageController.text;
    final chatId = widget.chatId;
    if (chatId == null) return;

    final chatsRepository = context.read<ChatsRepository>();
    final currentUserId = chatsRepository.currentUserId;
    if (currentUserId == null) return;

    if (text.isEmpty) {
      if (_isTyping) {
        setState(() {
          _isTyping = false;
        });
        _typingTimer?.cancel();
        _typingChannel?.sendBroadcastMessage(
          event: 'typing',
          payload: {'userId': currentUserId, 'isTyping': false},
        );
      }
      return;
    }

    if (!_isTyping) {
      setState(() {
        _isTyping = true;
      });
      _typingChannel?.sendBroadcastMessage(
        event: 'typing',
        payload: {'userId': currentUserId, 'isTyping': true},
      );
    }

    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 3), () {
      if (_isTyping && mounted) {
        setState(() {
          _isTyping = false;
        });
        _typingChannel?.sendBroadcastMessage(
          event: 'typing',
          payload: {'userId': currentUserId, 'isTyping': false},
        );
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _loadFollowings();
    _setupTypingChannel();
    _messageController.addListener(_onTextChangedForTyping);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _setupWebCallingChannel();
    });
  }

  @override
  void didUpdateWidget(covariant ChatsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.chatId != oldWidget.chatId) {
      _setupTypingChannel();
      _setupWebCallingChannel();
    }
  }

  Future<void> _loadFollowings() async {
    if (!mounted) return;
    setState(() {
      _isLoadingFollowings = true;
    });
    try {
      final userRepository = context.read<UserRepository>();
      final currentUserId = userRepository.currentUserId!;
      final followings = await userRepository.getFollowings(userId: currentUserId);
      if (mounted) {
        setState(() {
          _followings = followings;
          _isLoadingFollowings = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingFollowings = false;
        });
      }
    }
  }

  Future<void> _startChatWithUser(User targetUser) async {
    try {
      final currentUserId = context.read<UserRepository>().currentUserId!;
      final chatsRepository = context.read<ChatsRepository>();
      final chatId = await chatsRepository.createChat(
        userId: currentUserId,
        participantId: targetUser.id,
      );

      if (mounted) {
        context.go('/chats/$chatId');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi tạo chat: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _messageController.removeListener(_onTextChangedForTyping);
    _messageController.dispose();
    _searchController.dispose();
    _typingChannel?.unsubscribe();
    _typingTimer?.cancel();
    _audioRecorder.dispose();
    _recordTimer?.cancel();
    _webCallingChannel?.unsubscribe();
    _callTimer?.cancel();
    super.dispose();
  }

  void _setupWebCallingChannel() {
    _webCallingChannel?.unsubscribe();
    if (widget.chatId == null) return;

    final chatsRepository = context.read<ChatsRepository>();
    _webCallingChannel = chatsRepository.callingChannel(conversationId: widget.chatId!);
    _webCallingChannel?.onBroadcast(
      event: 'call-invite',
      callback: (payload) {
        if (!mounted) return;
        final callerId = payload['callerId'] as String?;
        final callerName = payload['callerName'] as String?;
        final type = payload['type'] as String?;

        if (callerId != null && callerId != chatsRepository.currentUserId) {
          setState(() {
            _isIncomingCall = true;
            _callType = type ?? 'voice';
            _otherPartyName = callerName ?? 'Ai đó';
            _otherPartyId = callerId;
          });
        }
      },
    );
    _webCallingChannel?.onBroadcast(
      event: 'call-accept',
      callback: (payload) {
        if (!mounted) return;
        final calleeId = payload['calleeId'] as String?;
        if (calleeId != null && calleeId != chatsRepository.currentUserId) {
          _onCallAccepted();
        }
      },
    );
    _webCallingChannel?.onBroadcast(
      event: 'call-hangup',
      callback: (payload) {
        if (!mounted) return;
        _onCallHungUp();
      },
    );
    _webCallingChannel?.subscribe();
  }

  void _startOutgoingCall(ChatInbox activeChat, User currentUser) {
    final chatsRepository = context.read<ChatsRepository>();
    final currentUserId = chatsRepository.currentUserId;
    if (currentUserId == null) return;

    final callerName = currentUser.username ?? 'Ai đó';

    setState(() {
      _isOutgoingCall = true;
      _callType = 'voice';
      _otherPartyName = activeChat.participant.fullName ?? activeChat.participant.username;
      _otherPartyId = activeChat.participant.id;
    });

    _webCallingChannel?.sendBroadcastMessage(
      event: 'call-invite',
      payload: {
        'callerId': currentUserId,
        'callerName': callerName,
        'type': 'voice',
      },
    );
  }

  void _startOutgoingVideoCall(ChatInbox activeChat, User currentUser) {
    final chatsRepository = context.read<ChatsRepository>();
    final currentUserId = chatsRepository.currentUserId;
    if (currentUserId == null) return;

    final callerName = currentUser.username ?? 'Ai đó';

    setState(() {
      _isOutgoingCall = true;
      _callType = 'video';
      _otherPartyName = activeChat.participant.fullName ?? activeChat.participant.username;
      _otherPartyId = activeChat.participant.id;
    });

    _webCallingChannel?.sendBroadcastMessage(
      event: 'call-invite',
      payload: {
        'callerId': currentUserId,
        'callerName': callerName,
        'type': 'video',
      },
    );
  }

  void _acceptIncomingCall() {
    final chatsRepository = context.read<ChatsRepository>();
    final currentUserId = chatsRepository.currentUserId;
    if (currentUserId == null) return;

    setState(() {
      _isIncomingCall = false;
      _isCallActive = true;
      _callSeconds = 0;
    });

    _webCallingChannel?.sendBroadcastMessage(
      event: 'call-accept',
      payload: {
        'calleeId': currentUserId,
      },
    );

    _startCallTimer();
  }

  void _hangupCall() {
    setState(() {
      _isIncomingCall = false;
      _isOutgoingCall = false;
      _isCallActive = false;
      _callTimer?.cancel();
      _callSeconds = 0;
    });

    _webCallingChannel?.sendBroadcastMessage(
      event: 'call-hangup',
      payload: {},
    );
  }

  void _onCallAccepted() {
    setState(() {
      _isOutgoingCall = false;
      _isCallActive = true;
      _callSeconds = 0;
    });
    _startCallTimer();
  }

  void _onCallHungUp() {
    setState(() {
      _isIncomingCall = false;
      _isOutgoingCall = false;
      _isCallActive = false;
      _callTimer?.cancel();
      _callSeconds = 0;
    });
  }

  void _startCallTimer() {
    _callTimer?.cancel();
    _callTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _callSeconds++;
        });
      }
    });
  }

  Widget _buildWebCallingOverlay() {
    final statusText = _isIncomingCall
        ? 'Cuộc gọi ${_callType == 'video' ? 'video' : 'thoại'} đến...'
        : _isOutgoingCall
            ? 'Đang gọi...'
            : _formatDuration(_callSeconds);

    return Scaffold(
      backgroundColor: Colors.black87,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            if (_isCallActive && _callType == 'video') ...[
              Expanded(
                child: Stack(
                  children: [
                    Container(
                      color: Colors.grey[900],
                      width: double.infinity,
                      height: double.infinity,
                      child: const Icon(Icons.person, size: 80, color: Colors.white24),
                    ),
                    Positioned(
                      top: 16,
                      right: 16,
                      child: Container(
                        width: 150,
                        height: 100,
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white24, width: 2),
                        ),
                        child: const Icon(Icons.videocam, color: Colors.white54),
                      ),
                    ),
                    Positioned(
                      bottom: 16,
                      left: 16,
                      child: Text(
                        _otherPartyName ?? 'User',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              CircleAvatar(
                radius: 60,
                child: Text(getAvatarInitials(_otherPartyName), style: const TextStyle(fontSize: 32)),
              ),
              const SizedBox(height: 24),
              Text(
                _otherPartyName ?? 'User',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              statusText,
              style: TextStyle(fontSize: 16, color: Colors.grey[400], fontStyle: FontStyle.italic),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  if (_isIncomingCall) ...[
                    FloatingActionButton(
                      heroTag: 'accept_web_call',
                      backgroundColor: Colors.green,
                      onPressed: _acceptIncomingCall,
                      child: const Icon(Icons.call, color: Colors.white),
                    ),
                    FloatingActionButton(
                      heroTag: 'decline_web_call',
                      backgroundColor: Colors.red,
                      onPressed: _hangupCall,
                      child: const Icon(Icons.call_end, color: Colors.white),
                    ),
                  ] else ...[
                    FloatingActionButton(
                      heroTag: 'mute_web_call',
                      backgroundColor: _isMuted ? Colors.white30 : Colors.white10,
                      onPressed: () {
                        setState(() {
                          _isMuted = !_isMuted;
                        });
                      },
                      child: Icon(_isMuted ? Icons.mic_off : Icons.mic, color: Colors.white),
                    ),
                    FloatingActionButton(
                      heroTag: 'hangup_web_call',
                      backgroundColor: Colors.red,
                      onPressed: _hangupCall,
                      child: const Icon(Icons.call_end, color: Colors.white),
                    ),
                    FloatingActionButton(
                      heroTag: 'speaker_web_call',
                      backgroundColor: _isSpeakerOn ? Colors.white30 : Colors.white10,
                      onPressed: () {
                        setState(() {
                          _isSpeakerOn = !_isSpeakerOn;
                        });
                      },
                      child: Icon(_isSpeakerOn ? Icons.volume_up : Icons.volume_down, color: Colors.white),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _startRecording() async {
    try {
      if (await _audioRecorder.hasPermission()) {
        await _audioRecorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc),
          path: '',
        );

        setState(() {
          _isRecording = true;
          _recordSeconds = 0;
        });

        _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
          setState(() {
            _recordSeconds++;
          });
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi ghi âm: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _cancelRecording() async {
    _recordTimer?.cancel();
    await _audioRecorder.stop();
    setState(() {
      _isRecording = false;
      _recordSeconds = 0;
    });
  }

  Future<void> _stopAndSendRecording(ChatInbox activeChat, User currentUser) async {
    try {
      _recordTimer?.cancel();
      final path = await _audioRecorder.stop();
      setState(() {
        _isRecording = false;
      });

      if (path == null) return;

      setState(() {
        _isUploadingImage = true;
      });

      final response = await web.window.fetch(path.toJS).toDart;
      final arrayBuffer = await response.arrayBuffer().toDart;
      final bytes = arrayBuffer.toDart.asUint8List();

      final messageId = uuid.v4();

      final chatsRepo = context.read<ChatsRepository>();
      final voiceUrl = await chatsRepo.uploadMediaBytes(
        bytes: bytes,
        filename: 'chat_voice_${DateTime.now().millisecondsSinceEpoch}.m4a',
      );

      final message = Message(
        id: messageId,
        type: MessageType.voice,
        message: 'Tin nhắn thoại',
        replyMessageAttachmentUrl: voiceUrl,
        sender: PostAuthor(
          id: currentUser.id,
          avatarUrl: currentUser.avatarUrl ?? '',
          username: currentUser.username ?? '',
        ),
      );

      if (!mounted) return;
      final chatsRepository = context.read<ChatsRepository>();
      await chatsRepository.sendMessage(
        chatId: activeChat.id,
        sender: currentUser,
        receiver: activeChat.participant,
        message: message,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi gửi tin nhắn thoại: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingImage = false;
          _recordSeconds = 0;
        });
      }
    }
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '$minutes:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  Future<void> _searchUsers(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }
    setState(() {
      _isSearching = true;
    });
    try {
      final userRepository = context.read<UserRepository>();
      final users = await userRepository.searchUsers(
        limit: 10,
        offset: 0,
        query: query,
      );
      setState(() {
        _searchResults = users;
        _isSearching = false;
      });
    } catch (e) {
      setState(() {
        _isSearching = false;
      });
    }
  }

  void _showNewChatDialog() {
    _loadFollowings();
    final List<User> selectedUsers = [];

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final isQueryEmpty = _searchController.text.isEmpty;

            Widget listContent;
            if (isQueryEmpty) {
              if (_isLoadingFollowings) {
                listContent = const Center(child: CircularProgressIndicator());
              } else if (_followings.isEmpty) {
                listContent = const Center(
                  child: Text(
                    'Tìm kiếm người dùng để nhắn tin',
                    style: TextStyle(color: Colors.grey),
                  ),
                );
              } else {
                listContent = ListView.builder(
                  itemCount: _followings.length,
                  itemBuilder: (context, index) {
                    final targetUser = _followings[index];
                    return _buildUserListTile(dialogContext, targetUser, selectedUsers, setDialogState);
                  },
                );
              }
            } else {
              if (_isSearching) {
                listContent = const Center(child: CircularProgressIndicator());
              } else if (_searchResults.isEmpty) {
                listContent = const Center(
                  child: Text(
                    'Không tìm thấy kết quả',
                    style: TextStyle(color: Colors.grey),
                  ),
                );
              } else {
                listContent = ListView.builder(
                  itemCount: _searchResults.length,
                  itemBuilder: (context, index) {
                    final targetUser = _searchResults[index];
                    return _buildUserListTile(dialogContext, targetUser, selectedUsers, setDialogState);
                  },
                );
              }
            }

            return AlertDialog(
              title: const Text('Tin nhắn mới', style: TextStyle(fontWeight: FontWeight.bold)),
              content: SizedBox(
                width: 450,
                height: 450,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Tìm kiếm người dùng...',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onChanged: (val) async {
                        await _searchUsers(val);
                        setDialogState(() {});
                      },
                    ),
                    const SizedBox(height: 12),
                    if (selectedUsers.isNotEmpty) ...[
                      SizedBox(
                        height: 40,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: selectedUsers.length,
                          itemBuilder: (context, idx) {
                            final u = selectedUsers[idx];
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Chip(
                                label: Text(u.username ?? 'user', style: const TextStyle(fontSize: 12)),
                                onDeleted: () {
                                  setDialogState(() {
                                    selectedUsers.removeAt(idx);
                                  });
                                },
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Expanded(child: listContent),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    _searchController.clear();
                    _searchResults = [];
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Đóng'),
                ),
                TextButton(
                  onPressed: selectedUsers.isEmpty
                      ? null
                      : () async {
                          if (selectedUsers.length == 1) {
                            Navigator.pop(dialogContext);
                            _searchController.clear();
                            _searchResults = [];
                            await _startChatWithUser(selectedUsers.first);
                          } else {
                            // Group Chat
                            final groupNameController = TextEditingController();
                            final groupName = await showDialog<String>(
                              context: context,
                              builder: (nameContext) => AlertDialog(
                                title: const Text('Đặt tên nhóm', style: TextStyle(fontWeight: FontWeight.bold)),
                                content: TextField(
                                  controller: groupNameController,
                                  decoration: const InputDecoration(
                                    hintText: 'Nhập tên nhóm trò chuyện...',
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(nameContext),
                                    child: const Text('Hủy'),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.pop(nameContext, groupNameController.text.trim()),
                                    child: const Text('Tạo', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                ],
                              ),
                            );

                            if (groupName != null) {
                              final nameToUse = groupName.isEmpty ? 'Trò chuyện nhóm' : groupName;
                              final chatsRepository = context.read<ChatsRepository>();
                              final userRepo = context.read<UserRepository>();
                              final currentUserId = userRepo.currentUserId;
                              if (currentUserId != null) {
                                final participantIds = selectedUsers.map((u) => u.id).toList();
                                try {
                                  final newChatId = await chatsRepository.createGroupChat(
                                    userId: currentUserId,
                                    participantIds: participantIds,
                                    name: nameToUse,
                                  );
                                  Navigator.pop(dialogContext);
                                  _searchController.clear();
                                  _searchResults = [];
                                  context.go('/chats/$newChatId');
                                } catch (e) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Lỗi tạo nhóm: $e'), backgroundColor: Colors.red),
                                  );
                                }
                              }
                            }
                          }
                        },
                  child: const Text('Tiếp tục', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildUserListTile(
    BuildContext dialogContext,
    User targetUser,
    List<User> selectedUsers,
    void Function(void Function()) setDialogState,
  ) {
    final isSelected = selectedUsers.any((u) => u.id == targetUser.id);
    return ListTile(
      leading: CircleAvatar(
        backgroundImage: targetUser.avatarUrl != null && targetUser.avatarUrl!.isNotEmpty
            ? NetworkImage(targetUser.avatarUrl!)
            : null,
        child: targetUser.avatarUrl == null || targetUser.avatarUrl!.isEmpty
            ? Text(getAvatarInitials(targetUser.username))
            : null,
      ),
      title: Text(targetUser.fullName ?? 'User'),
      subtitle: Text('@${targetUser.username}'),
      trailing: Checkbox(
        value: isSelected,
        activeColor: const Color(0xFFbc1888),
        onChanged: (val) {
          setDialogState(() {
            if (val == true) {
              selectedUsers.add(targetUser);
            } else {
              selectedUsers.removeWhere((u) => u.id == targetUser.id);
            }
          });
        },
      ),
      onTap: () {
        setDialogState(() {
          if (isSelected) {
            selectedUsers.removeWhere((u) => u.id == targetUser.id);
          } else {
            selectedUsers.add(targetUser);
          }
        });
      },
    );
  }

  Future<void> _pickImageAndSend(ChatInbox activeChat, User currentUser) async {
    try {
      if (kIsWeb) {
        // Web platform: use package:web HTMLInputElement to avoid page reload
        final uploadInput = web.HTMLInputElement()
          ..type = 'file'
          ..accept = 'image/*'
          ..click();

        await uploadInput.onChange.first;
        final files = uploadInput.files;
        if (files == null || files.length == 0) return;
        final file = files.item(0)!;

        setState(() {
          _isUploadingImage = true;
        });

        final reader = web.FileReader();
        reader.readAsArrayBuffer(file);
        await reader.onLoadEnd.first;

        final jsBuffer = reader.result;
        final bytes = (jsBuffer as JSArrayBuffer).toDart.asUint8List();
        final messageId = uuid.v4();
        final fileExtension = file.name.contains('.') ? file.name.split('.').last.toLowerCase() : 'jpg';

        final chatsRepo = context.read<ChatsRepository>();
        final imageUrl = await chatsRepo.uploadMediaBytes(
          bytes: bytes,
          filename: 'chat_image_${DateTime.now().millisecondsSinceEpoch}.$fileExtension',
        );

        final message = Message(
          id: messageId,
          type: MessageType.image,
          message: imageUrl,
          replyMessageAttachmentUrl: imageUrl,
          sender: PostAuthor(
            id: currentUser.id,
            avatarUrl: currentUser.avatarUrl ?? '',
            username: currentUser.username ?? '',
          ),
        );

        if (!mounted) return;
        final chatsRepository = context.read<ChatsRepository>();
        await chatsRepository.sendMessage(
          chatId: activeChat.id,
          sender: currentUser,
          receiver: activeChat.participant,
          message: message,
        );
      } else {
        // Mobile/Desktop
        final picker = img_picker.ImagePicker();
        final file = await picker.pickImage(source: img_picker.ImageSource.gallery);
        if (file == null) return;

        setState(() {
          _isUploadingImage = true;
        });

        final bytes = await file.readAsBytes();
        final messageId = uuid.v4();
        final fileExtension = file.name.contains('.') ? file.name.split('.').last.toLowerCase() : 'jpg';

        final chatsRepo = context.read<ChatsRepository>();
        final imageUrl = await chatsRepo.uploadMediaBytes(
          bytes: bytes,
          filename: 'chat_image_${DateTime.now().millisecondsSinceEpoch}.$fileExtension',
        );

        final message = Message(
          id: messageId,
          type: MessageType.image,
          message: imageUrl,
          replyMessageAttachmentUrl: imageUrl,
          sender: PostAuthor(
            id: currentUser.id,
            avatarUrl: currentUser.avatarUrl ?? '',
            username: currentUser.username ?? '',
          ),
        );

        if (!mounted) return;
        final chatsRepository = context.read<ChatsRepository>();
        await chatsRepository.sendMessage(
          chatId: activeChat.id,
          sender: currentUser,
          receiver: activeChat.participant,
          message: message,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi gửi ảnh: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingImage = false;
        });
      }
    }
  }

  Future<void> _pickFileAndSend(ChatInbox activeChat, User currentUser) async {
    try {
      if (kIsWeb) {
        final uploadInput = web.HTMLInputElement()
          ..type = 'file'
          ..accept = '*/*'
          ..click();

        await uploadInput.onChange.first;
        final files = uploadInput.files;
        if (files == null || files.length == 0) return;
        final file = files.item(0)!;

        setState(() {
          _isUploadingImage = true;
        });

        final reader = web.FileReader();
        reader.readAsArrayBuffer(file);
        await reader.onLoadEnd.first;

        final jsBuffer = reader.result;
        final bytes = (jsBuffer as JSArrayBuffer).toDart.asUint8List();
        final messageId = uuid.v4();
        final filename = file.name;

        final chatsRepo = context.read<ChatsRepository>();
        final fileUrl = await chatsRepo.uploadMediaBytes(
          bytes: bytes,
          filename: filename,
        );

        final message = Message(
          id: messageId,
          type: MessageType.text,
          message: filename,
          replyMessageAttachmentUrl: fileUrl,
          sender: PostAuthor(
            id: currentUser.id,
            avatarUrl: currentUser.avatarUrl ?? '',
            username: currentUser.username ?? '',
          ),
        );

        if (!mounted) return;
        final chatsRepository = context.read<ChatsRepository>();
        await chatsRepository.sendMessage(
          chatId: activeChat.id,
          sender: currentUser,
          receiver: activeChat.participant,
          message: message,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi gửi file: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingImage = false;
        });
      }
    }
  }

  Future<void> _sendMessage(ChatInbox activeChat, User currentUser) async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    final chatsRepository = context.read<ChatsRepository>();
    final messageId = uuid.v4();

    final message = Message(
      id: messageId,
      type: MessageType.text,
      message: text,
      sender: PostAuthor(
        id: currentUser.id,
        avatarUrl: currentUser.avatarUrl ?? '',
        username: currentUser.username ?? '',
      ),
    );

    _messageController.clear();

    try {
      await chatsRepository.sendMessage(
        chatId: activeChat.id,
        sender: currentUser,
        receiver: activeChat.participant,
        message: message,
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi gửi tin nhắn: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _deleteMessage(String messageId) async {
    try {
      final chatsRepository = context.read<ChatsRepository>();
      await chatsRepository.deleteMessage(messageId: messageId);
    } catch (e) {
      // Ignore
    }
  }

  void _showChatDetailsDialog(ChatInbox activeChat, User currentUser) {
    final chatsRepository = context.read<ChatsRepository>();
    final userRepository = context.read<UserRepository>();
    
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return ChatDetailsWebDialog(
          activeChat: activeChat,
          currentUser: currentUser,
          chatsRepository: chatsRepository,
          userRepository: userRepository,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final userRepository = context.read<UserRepository>();
    final chatsRepository = context.read<ChatsRepository>();
    final currentUserId = userRepository.currentUserId!;


    final scaffold = Scaffold(
      body: Row(
        children: [
          // 1. INBOX LIST COLUMN (Left)
          Container(
            width: 350,
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: theme.dividerColor)),
            ),
            child: Column(
              children: [
                // Header of Inbox
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Tin nhắn trực tiếp',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_note, size: 28),
                        onPressed: _showNewChatDialog,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),

                // Conversations Stream
                Expanded(
                  child: StreamBuilder<List<ChatInbox>>(
                    stream: chatsRepository.chatsOf(userId: currentUserId),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      final chats = snapshot.data ?? [];
                      if (chats.isEmpty) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                              child: Text(
                                'Người đang theo dõi',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Expanded(
                              child: _isLoadingFollowings
                                  ? const Center(child: CircularProgressIndicator())
                                  : _followings.isEmpty
                                      ? Center(
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              const Icon(Icons.chat_bubble_outline, size: 48, color: Colors.grey),
                                              const SizedBox(height: 12),
                                              const Text('Chưa có cuộc trò chuyện nào', style: TextStyle(color: Colors.grey)),
                                              const SizedBox(height: 16),
                                              ElevatedButton(
                                                onPressed: _showNewChatDialog,
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: const Color(0xFFbc1888),
                                                  foregroundColor: Colors.white,
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                ),
                                                child: const Text('Bắt đầu chat'),
                                              ),
                                            ],
                                          ),
                                        )
                                      : ListView.builder(
                                          itemCount: _followings.length,
                                          itemBuilder: (context, index) {
                                            final u = _followings[index];
                                            return ListTile(
                                              leading: CircleAvatar(
                                                backgroundImage: u.avatarUrl != null && u.avatarUrl!.isNotEmpty
                                                    ? NetworkImage(u.avatarUrl!)
                                                    : null,
                                                child: u.avatarUrl == null || u.avatarUrl!.isEmpty
                                                    ? Text(getAvatarInitials(u.username))
                                                    : null,
                                              ),
                                              title: Text(
                                                u.fullName ?? 'User',
                                                style: const TextStyle(fontWeight: FontWeight.bold),
                                              ),
                                              subtitle: Text('@${u.username}'),
                                              onTap: () => _startChatWithUser(u),
                                            );
                                          },
                                        ),
                            ),
                          ],
                        );
                      }

                      return ListView.builder(
                        itemCount: chats.length,
                        itemBuilder: (context, index) {
                          final chat = chats[index];
                          final isSelected = widget.chatId == chat.id;

                          return Container(
                            color: isSelected ? theme.primaryColor.withOpacity(0.05) : null,
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundImage: chat.participant.avatarUrl != null && chat.participant.avatarUrl!.isNotEmpty
                                    ? NetworkImage(chat.participant.avatarUrl!)
                                    : null,
                                child: chat.participant.avatarUrl == null || chat.participant.avatarUrl!.isEmpty
                                    ? (chat.participant.id == chat.id
                                        ? const Icon(Icons.group, color: Colors.white)
                                        : Text(getAvatarInitials(chat.participant.username)))
                                    : null,
                                backgroundColor: chat.participant.id == chat.id ? const Color(0xFFbc1888) : null,
                              ),
                              title: Text(
                                chat.participant.fullName ?? 'User',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                chat.lastMessage ?? 'Bắt đầu cuộc trò chuyện mới',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () {
                                context.go('/chats/${chat.id}');
                              },
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          // 2. ACTIVE CHAT PANEL (Right)
          Expanded(
            child: StreamBuilder<User>(
              stream: userRepository.profile(id: currentUserId),
              builder: (context, userSnapshot) {
                final currentUser = userSnapshot.data ?? User.anonymous;

                if (widget.chatId == null) {
                  // No chat selected placeholder
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: theme.dividerColor, width: 2),
                          ),
                          child: const Icon(Icons.send_outlined, size: 64),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Tin nhắn của bạn',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Gửi ảnh và tin nhắn riêng tư cho bạn bè hoặc nhóm.',
                          style: TextStyle(color: Colors.grey),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton(
                          onPressed: _showNewChatDialog,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFbc1888),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Gửi tin nhắn'),
                        ),
                      ],
                    ),
                  );
                }

                // If chat selected, fetch chat detail
                return StreamBuilder<List<ChatInbox>>(
                  stream: chatsRepository.chatsOf(userId: currentUserId),
                  builder: (context, chatsSnapshot) {
                    final chats = chatsSnapshot.data ?? [];
                    final activeChat = chats.firstWhereOrNull((c) => c.id == widget.chatId);

                    if (activeChat == null) {
                      if (chatsSnapshot.connectionState == ConnectionState.waiting && !chatsSnapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      return const SizedBox.shrink();
                    }

                    return Column(
                      children: [
                        // Chat Header
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                          leading: CircleAvatar(
                            backgroundImage: activeChat.participant.avatarUrl != null && activeChat.participant.avatarUrl!.isNotEmpty
                                ? NetworkImage(activeChat.participant.avatarUrl!)
                                : null,
                            child: activeChat.participant.avatarUrl == null || activeChat.participant.avatarUrl!.isEmpty
                                ? (activeChat.participant.id == activeChat.id
                                    ? const Icon(Icons.group, color: Colors.white)
                                    : Text(getAvatarInitials(activeChat.participant.username)))
                                : null,
                            backgroundColor: activeChat.participant.id == activeChat.id ? const Color(0xFFbc1888) : null,
                          ),
                          title: Text(
                            activeChat.participant.fullName ?? 'User',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(activeChat.participant.id == activeChat.id
                              ? 'Trò chuyện nhóm'
                              : '@${activeChat.participant.username}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.call),
                                onPressed: () => _startOutgoingCall(activeChat, currentUser),
                                tooltip: 'Gọi thoại',
                              ),
                              IconButton(
                                icon: const Icon(Icons.videocam),
                                onPressed: () => _startOutgoingVideoCall(activeChat, currentUser),
                                tooltip: 'Gọi video',
                              ),
                              IconButton(
                                icon: const Icon(Icons.info_outline),
                                onPressed: () => _showChatDetailsDialog(activeChat, currentUser),
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                        Expanded(
                          child: StreamBuilder<List<User>>(
                            stream: chatsRepository.getGroupParticipants(chatId: activeChat.id),
                            builder: (context, participantsSnapshot) {
                              final participants = participantsSnapshot.data ?? [];

                              return StreamBuilder<List<Message>>(
                                stream: chatsRepository.messagesOf(chatId: activeChat.id),
                                builder: (context, messagesSnapshot) {
                                  if (messagesSnapshot.connectionState == ConnectionState.waiting && !messagesSnapshot.hasData) {
                                    return const Center(child: CircularProgressIndicator());
                                  }

                                  final messages = messagesSnapshot.data ?? [];
                                  if (messages.isEmpty) {
                                    return const Center(
                                      child: Text('Gửi lời chào đầu tiên!', style: TextStyle(color: Colors.grey)),
                                    );
                                  }

                                  // Mark latest message from the other user as read!
                                  final latestMessage = messages.lastOrNull;
                                  if (latestMessage != null && latestMessage.sender?.id != currentUser.id && !latestMessage.isRead) {
                                    chatsRepository.readMessage(messageId: latestMessage.id);
                                  }

                                  final hasTyping = _typingUserIds.isNotEmpty;
                                  final itemCount = messages.length + (hasTyping ? 1 : 0);

                                  return ListView.builder(
                                    padding: const EdgeInsets.all(24),
                                    reverse: true, // Show newest at the bottom
                                    itemCount: itemCount,
                                    itemBuilder: (context, index) {
                                      if (hasTyping && index == 0) {
                                        final usernames = _typingUserIds.map((id) {
                                          final p = participants.firstWhereOrNull((p) => p.id == id);
                                          return p?.username ?? 'Ai đó';
                                        }).toList();
                                        return _buildWebTypingIndicator(usernames);
                                      }

                                      final messageIndex = hasTyping ? index - 1 : index;
                                      final message = messages[messages.length - 1 - messageIndex];
                                      final isMine = message.sender?.id == currentUser.id;
                                      final nextMessage = (messages.length - 1 - messageIndex - 1 >= 0)
                                          ? messages[messages.length - 1 - messageIndex - 1]
                                          : null;
                                      final isNextUserSame = nextMessage != null &&
                                          message.sender?.id == nextMessage.sender?.id;

                                      bool checkTimeDifference(DateTime date1, DateTime date2) {
                                        return date1.difference(date2).inMinutes.abs() > 1;
                                      }

                                      var hasTimeDifferenceWithNext = false;
                                      if (nextMessage != null) {
                                        hasTimeDifferenceWithNext = checkTimeDifference(
                                          message.createdAt,
                                          nextMessage.createdAt,
                                        );
                                      }

                                      final isGroupChat = activeChat.participant.id == activeChat.id;
                                      final showSenderName = isGroupChat && !isMine && (!isNextUserSame || hasTimeDifferenceWithNext);
                                      final isExpanded = _expandedMessageId == message.id;
                                      final whoLastReadThis = participants
                                          .where((p) =>
                                              p.id != currentUser.id &&
                                              p.id != message.sender?.id &&
                                              p.lastReadMessageId == message.id)
                                          .toList();

                                      return Container(
                                        width: double.infinity,
                                        margin: const EdgeInsets.only(bottom: 12),
                                        child: Column(
                                          crossAxisAlignment: isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                                          children: [
                                            if (showSenderName)
                                              Padding(
                                                padding: const EdgeInsets.only(left: 32, bottom: 2, right: 4),
                                                child: Text(
                                                  message.sender?.username ?? '',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.grey[600],
                                                  ),
                                                ),
                                              ),
                                            Row(
                                              mainAxisAlignment: isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
                                              crossAxisAlignment: CrossAxisAlignment.end,
                                              children: [
                                                if (!isMine) ...[
                                                  CircleAvatar(
                                                    radius: 12,
                                                    backgroundImage: message.sender?.avatarUrl != null && message.sender!.avatarUrl.isNotEmpty
                                                        ? NetworkImage(message.sender!.avatarUrl)
                                                        : null,
                                                    child: message.sender?.avatarUrl == null || message.sender!.avatarUrl.isEmpty
                                                        ? Text(getAvatarInitials(message.sender?.username), style: const TextStyle(fontSize: 8))
                                                        : null,
                                                  ),
                                                  const SizedBox(width: 8),
                                                ],

                                                // Message bubble
                                                GestureDetector(
                                                  onTap: () {
                                                    setState(() {
                                                      _expandedMessageId = isExpanded ? null : message.id;
                                                    });
                                                  },
                                                  child: _MessageBubble(
                                                    message: message,
                                                    isMine: isMine,
                                                    onDelete: () => _deleteMessage(message.id),
                                                  ),
                                                ),
                                              ],
                                            ),

                                            // Time & Read Status
                                            if (isExpanded)
                                              Padding(
                                                padding: const EdgeInsets.only(top: 2, left: 32, right: 4),
                                                child: Builder(
                                                  builder: (context) {
                                                    final timeStr = message.createdAt.toLocal().toString().substring(11, 16);
                                                    String statusText = '';
                                                    if (isGroupChat) {
                                                      final otherParticipants = participants.where((p) => p.id != message.sender?.id).toList();
                                                      final readers = otherParticipants.where((p) => hasRead(p, message, messages)).toList();
                                                      if (readers.length == otherParticipants.length && otherParticipants.isNotEmpty) {
                                                        statusText = ' • Tất cả đã xem';
                                                      } else if (readers.isNotEmpty) {
                                                        statusText = ' • Đã xem bởi ${readers.length} người';
                                                      }
                                                    } else {
                                                      final otherParticipant = participants.firstWhereOrNull((p) => p.id != currentUser.id);
                                                      if (otherParticipant != null && hasRead(otherParticipant, message, messages)) {
                                                        statusText = ' • Đã xem bởi ${otherParticipant.fullName}';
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
                                              )
                                            else ...[
                                              // Tiny avatars
                                              if (whoLastReadThis.isNotEmpty)
                                                Align(
                                                  alignment: Alignment.centerRight,
                                                  child: Padding(
                                                    padding: const EdgeInsets.only(top: 2, left: 4, right: 4),
                                                    child: Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: whoLastReadThis.map((p) {
                                                        return Padding(
                                                          padding: const EdgeInsets.only(left: 2),
                                                          child: Tooltip(
                                                            message: p.fullName ?? 'User',
                                                            child: CircleAvatar(
                                                              radius: 8,
                                                              backgroundImage: p.avatarUrl != null && p.avatarUrl!.isNotEmpty
                                                                  ? NetworkImage(p.avatarUrl!)
                                                                  : null,
                                                              child: p.avatarUrl == null || p.avatarUrl!.isEmpty
                                                                  ? Text(getAvatarInitials(p.username), style: const TextStyle(fontSize: 5))
                                                                  : null,
                                                            ),
                                                          ),
                                                        );
                                                      }).toList(),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ],
                                        ),
                                      );
                                    },
                                  );
                                },
                              );
                            },
                          ),
                        ),
                        const Divider(height: 1),

                        // Message Text Field Input
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: _isRecording
                              ? Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: theme.dividerColor),
                                    borderRadius: BorderRadius.circular(20),
                                    color: theme.brightness == Brightness.dark ? Colors.grey[850] : Colors.grey[100],
                                  ),
                                  child: Row(
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                                        onPressed: _cancelRecording,
                                      ),
                                      const SizedBox(width: 8),
                                      const RecordingBlinkingDot(),
                                      const SizedBox(width: 8),
                                      Text(
                                        _formatDuration(_recordSeconds),
                                        style: const TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                      const Spacer(),
                                      const Text(
                                        'Đang ghi âm...',
                                        style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey),
                                      ),
                                      const Spacer(),
                                      IconButton(
                                        icon: const Icon(Icons.send, color: Color(0xFFbc1888)),
                                        onPressed: () => _stopAndSendRecording(activeChat, currentUser),
                                      ),
                                    ],
                                  ),
                                )
                              : Row(
                                  children: [
                                    _isUploadingImage
                                        ? const SizedBox(
                                            width: 28,
                                            height: 28,
                                            child: CircularProgressIndicator(strokeWidth: 2),
                                          )
                                        : Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                icon: const Icon(Icons.image_outlined, size: 28),
                                                onPressed: () => _pickImageAndSend(activeChat, currentUser),
                                              ),
                                              IconButton(
                                                icon: const Icon(Icons.attach_file, size: 28),
                                                onPressed: () => _pickFileAndSend(activeChat, currentUser),
                                              ),
                                              IconButton(
                                                icon: const Icon(Icons.mic_none, size: 28),
                                                onPressed: _startRecording,
                                              ),
                                            ],
                                          ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Container(
                                        decoration: BoxDecoration(
                                          border: Border.all(color: theme.dividerColor),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        padding: const EdgeInsets.symmetric(horizontal: 16),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: TextField(
                                                controller: _messageController,
                                                decoration: const InputDecoration(
                                                  hintText: 'Nhắn tin...',
                                                  border: InputBorder.none,
                                                ),
                                                onSubmitted: (_) => _sendMessage(activeChat, currentUser),
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: () => _sendMessage(activeChat, currentUser),
                                              child: const Text(
                                                'Gửi',
                                                style: TextStyle(
                                                  color: Color(0xFFbc1888),
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );

    return Stack(
      children: [
        scaffold,
        if (_isIncomingCall || _isOutgoingCall || _isCallActive)
          _buildWebCallingOverlay(),
      ],
    );
  }

  Widget _buildWebTypingIndicator(List<String> usernames) {
    final namesText = usernames.join(', ');
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(width: 32),
          const SizedBox(
            width: 24,
            child: ThreeJumpingDots(),
          ),
          const SizedBox(width: 8),
          Text(
            '$namesText đang soạn tin...',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[500],
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatefulWidget {
  final Message message;
  final bool isMine;
  final VoidCallback onDelete;

  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.onDelete,
  });

  @override
  State<_MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<_MessageBubble> {
  bool _isHovered = false;
  AudioPlayer? _audioPlayer;
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  StreamSubscription? _durationSub;
  StreamSubscription? _positionSub;
  StreamSubscription? _stateSub;

  @override
  void initState() {
    super.initState();
    if (widget.message.type == MessageType.voice) {
      _audioPlayer = AudioPlayer();
      _durationSub = _audioPlayer!.onDurationChanged.listen((d) {
        if (mounted) setState(() => _duration = d);
      });
      _positionSub = _audioPlayer!.onPositionChanged.listen((p) {
        if (mounted) setState(() => _position = p);
      });
      _stateSub = _audioPlayer!.onPlayerStateChanged.listen((state) {
        if (mounted) {
          setState(() {
            _isPlaying = state == PlayerState.playing;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _durationSub?.cancel();
    _positionSub?.cancel();
    _stateSub?.cancel();
    _audioPlayer?.dispose();
    super.dispose();
  }

  Future<void> _togglePlayback() async {
    if (_audioPlayer == null) return;
    final audioUrl = widget.message.replyMessageAttachmentUrl ?? widget.message.message;
    if (audioUrl.isEmpty) return;

    if (_isPlaying) {
      await _audioPlayer!.pause();
    } else {
      await _audioPlayer!.play(UrlSource(audioUrl));
    }
  }

  String _formatDuration(Duration d) {
    final seconds = d.inSeconds % 60;
    final minutes = d.inMinutes;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  void _showReactionMenu() {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final position = box.localToGlobal(Offset.zero);

    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy - 60,
        position.dx + 250,
        position.dy,
      ),
      items: [
        PopupMenuItem<String>(
          enabled: false,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: ['❤️', '👍', '😂', '😮', '😢', '😡'].map((emoji) {
              return TextButton(
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                ),
                onPressed: () async {
                  Navigator.of(context).pop();
                  final chatsRepository = context.read<ChatsRepository>();
                  final currentUserId = chatsRepository.currentUserId;
                  if (currentUserId == null) return;

                  final existingReaction = widget.message.reactions.firstWhereOrNull((r) => r.userId == currentUserId);
                  if (existingReaction != null && existingReaction.emoji == emoji) {
                    await chatsRepository.removeMessageReaction(
                      messageId: widget.message.id,
                      userId: currentUserId,
                    );
                  } else {
                    await chatsRepository.addMessageReaction(
                      messageId: widget.message.id,
                      userId: currentUserId,
                      emoji: emoji,
                    );
                  }
                },
                child: Text(
                  emoji,
                  style: const TextStyle(fontSize: 20),
                ),
              );
            }).toList(),
          ),
        ),
      ],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );
  }

  Widget _buildWebReactionsRow(Message message) {
    if (message.reactions.isEmpty) return const SizedBox.shrink();

    // Group reactions by emoji
    final grouped = <String, List<String>>{};
    for (final r in message.reactions) {
      grouped.putIfAbsent(r.emoji, () => []).add(r.userId);
    }

    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: grouped.entries.map((entry) {
          final emoji = entry.key;
          final count = entry.value.length;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: theme.brightness == Brightness.dark ? Colors.grey[850] : Colors.grey[200],
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.brightness == Brightness.dark ? Colors.black : Colors.white, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(emoji, style: const TextStyle(fontSize: 11)),
                if (count > 1) ...[
                  const SizedBox(width: 2),
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: theme.brightness == Brightness.dark ? Colors.white : Colors.black,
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isImage = widget.message.type == MessageType.image && widget.message.replyMessageAttachmentUrl != null;
    final isFile = widget.message.type == MessageType.file && widget.message.replyMessageAttachmentUrl != null;
    final isVoice = widget.message.type == MessageType.voice && widget.message.replyMessageAttachmentUrl != null;

    final reactButton = IconButton(
      icon: const Icon(Icons.add_reaction_outlined, size: 18, color: Colors.grey),
      onPressed: _showReactionMenu,
      tooltip: 'Bày tỏ cảm xúc',
    );

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: widget.isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.isMine && _isHovered) ...[
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18, color: Colors.grey),
                  onPressed: widget.onDelete,
                  tooltip: 'Thu hồi tin nhắn',
                ),
                const SizedBox(width: 4),
                reactButton,
                const SizedBox(width: 4),
              ],

              Container(
                padding: isImage
                    ? EdgeInsets.zero
                    : (isFile || isVoice)
                        ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10)
                        : const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: isImage
                      ? Colors.transparent
                      : widget.isMine
                          ? const Color(0xFFbc1888)
                          : theme.brightness == Brightness.dark
                              ? Colors.grey[850]
                              : Colors.grey[200],
                  borderRadius: BorderRadius.circular(16),
                ),
                constraints: const BoxConstraints(maxWidth: 300),
                child: isImage
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          widget.message.replyMessageAttachmentUrl!,
                          fit: BoxFit.cover,
                          width: 200,
                          height: 200,
                        ),
                      )
                    : isFile
                        ? InkWell(
                            onTap: () async {
                              final uri = Uri.parse(widget.message.replyMessageAttachmentUrl!);
                              if (await canLaunchUrl(uri)) {
                                await launchUrl(uri);
                              }
                            },
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.insert_drive_file,
                                  color: widget.isMine ? Colors.white : theme.iconTheme.color,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    widget.message.message,
                                    style: TextStyle(
                                      color: widget.isMine
                                          ? Colors.white
                                          : theme.textTheme.bodyLarge?.color,
                                      fontSize: 14,
                                      decoration: TextDecoration.underline,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.download_rounded,
                                  size: 18,
                                  color: widget.isMine ? Colors.white70 : Colors.grey,
                                ),
                              ],
                            ),
                          )
                        : isVoice
                            ? SizedBox(
                                width: 220,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: Icon(
                                        _isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled,
                                        size: 28,
                                        color: widget.isMine ? Colors.white : theme.iconTheme.color,
                                      ),
                                      onPressed: _togglePlayback,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SliderTheme(
                                            data: SliderTheme.of(context).copyWith(
                                              trackHeight: 1.5,
                                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4.0),
                                              overlayShape: const RoundSliderOverlayShape(overlayRadius: 8.0),
                                              activeTrackColor: widget.isMine ? Colors.white : theme.primaryColor,
                                              thumbColor: widget.isMine ? Colors.white : theme.primaryColor,
                                            ),
                                            child: Slider(
                                              value: _duration.inMilliseconds > 0
                                                  ? (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0)
                                                  : 0.0,
                                              onChanged: (value) async {
                                                if (_audioPlayer != null && _duration.inMilliseconds > 0) {
                                                  final positionMs = value * _duration.inMilliseconds;
                                                  await _audioPlayer!.seek(Duration(milliseconds: positionMs.toInt()));
                                                }
                                              },
                                            ),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 4),
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Text(
                                                  _formatDuration(_position),
                                                  style: TextStyle(
                                                    fontSize: 9,
                                                    color: widget.isMine ? Colors.white70 : Colors.grey,
                                                  ),
                                                ),
                                                Text(
                                                  _formatDuration(_duration),
                                                  style: TextStyle(
                                                    fontSize: 9,
                                                    color: widget.isMine ? Colors.white70 : Colors.grey,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : Text(
                                widget.message.message,
                                style: TextStyle(
                                  color: widget.isMine
                                      ? Colors.white
                                      : theme.textTheme.bodyLarge?.color,
                                  fontSize: 14,
                                ),
                              ),
              ),

              if (!widget.isMine && _isHovered) ...[
                const SizedBox(width: 4),
                reactButton,
                const SizedBox(width: 4),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18, color: Colors.grey),
                  onPressed: widget.onDelete,
                  tooltip: 'Xóa tin nhắn (phía bạn)',
                ),
              ],
            ],
          ),
          _buildWebReactionsRow(widget.message),
        ],
      ),
    );
  }
}

class ChatDetailsWebDialog extends StatefulWidget {
  const ChatDetailsWebDialog({
    required this.activeChat,
    required this.currentUser,
    required this.chatsRepository,
    required this.userRepository,
    super.key,
  });

  final ChatInbox activeChat;
  final User currentUser;
  final ChatsRepository chatsRepository;
  final UserRepository userRepository;

  @override
  State<ChatDetailsWebDialog> createState() => _ChatDetailsWebDialogState();
}

class _ChatDetailsWebDialogState extends State<ChatDetailsWebDialog> {
  // Members search (for adding to group)
  final _searchController = TextEditingController();
  List<User> _searchResults = [];
  bool _isSearching = false;
  bool _showAddSection = false;

  // Message search
  final _msgSearchController = TextEditingController();
  List<Message> _msgSearchResults = [];
  bool _isSearchingMsg = false;
  bool _hasSearchedMsg = false;

  // Media gallery (server-side filtered)
  List<Message> _chatMedia = [];
  List<Message> _chatDocs = [];
  bool _isLoadingMedia = false;

  // Group Settings
  late TextEditingController _groupNameController;
  bool _isEditingGroupName = false;
  bool _isSavingGroupName = false;
  bool _isUploadingGroupAvatar = false;

  // Nicknames Map (userId -> nicknameController)
  final Map<String, TextEditingController> _nicknameControllers = {};

  // Leader and participants state subscriptions
  String? _leaderId;
  List<User> _members = [];
  StreamSubscription<String?>? _leaderSubscription;
  StreamSubscription<List<User>>? _membersSubscription;

  @override
  void initState() {
    super.initState();
    _groupNameController = TextEditingController(text: widget.activeChat.participant.fullName ?? 'Trò chuyện nhóm');
    _loadMedia();
    _leaderId = widget.activeChat.leaderId;
    _leaderSubscription = widget.chatsRepository
        .watchGroupLeaderId(chatId: widget.activeChat.id)
        .listen((leaderId) {
      if (mounted) {
        setState(() {
          _leaderId = leaderId;
        });
      }
    });
    _membersSubscription = widget.chatsRepository
        .getGroupParticipants(chatId: widget.activeChat.id)
        .listen((members) {
      if (mounted) {
        setState(() {
          _members = members;
        });
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _msgSearchController.dispose();
    _groupNameController.dispose();
    for (final controller in _nicknameControllers.values) {
      controller.dispose();
    }
    _leaderSubscription?.cancel();
    _membersSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadMedia() async {
    if (!mounted) return;
    setState(() {
      _isLoadingMedia = true;
    });
    try {
      final results = await Future.wait([
        widget.chatsRepository.getChatMedia(chatId: widget.activeChat.id, type: 'media'),
        widget.chatsRepository.getChatMedia(chatId: widget.activeChat.id, type: 'file'),
      ]);
      if (mounted) {
        setState(() {
          _chatMedia = results[0];
          _chatDocs = results[1];
          _isLoadingMedia = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingMedia = false;
        });
      }
    }
  }

  Future<void> _searchMessages(String query) async {
    if (query.trim().isEmpty) return;
    if (!mounted) return;
    setState(() {
      _isSearchingMsg = true;
      _hasSearchedMsg = true;
    });
    try {
      final results = await widget.chatsRepository.searchMessages(
        chatId: widget.activeChat.id,
        query: query,
      );
      if (mounted) {
        setState(() {
          _msgSearchResults = results;
          _isSearchingMsg = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSearchingMsg = false;
        });
      }
    }
  }

  Future<void> _searchUsers(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = [];
      });
      return;
    }
    setState(() {
      _isSearching = true;
    });
    try {
      final users = await widget.userRepository.searchUsers(
        limit: 10,
        offset: 0,
        query: query,
      );
      setState(() {
        _searchResults = users;
        _isSearching = false;
      });
    } catch (_) {
      setState(() {
        _isSearching = false;
      });
    }
  }

  Future<void> _addMember(User user) async {
    try {
      await widget.chatsRepository.addGroupParticipants(
        chatId: widget.activeChat.id,
        userIds: [user.id],
      );
      if (!mounted) return;
      setState(() {
        _searchController.clear();
        _searchResults = [];
        _showAddSection = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã thêm @${user.username} vào nhóm'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lỗi khi thêm thành viên: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _removeMember(User user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa thành viên', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text('Bạn có chắc muốn xóa @${user.username} khỏi nhóm?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xóa', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await widget.chatsRepository.removeGroupParticipant(
          chatId: widget.activeChat.id,
          userId: user.id,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã xóa @${user.username} khỏi nhóm'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi khi xóa thành viên: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _transferLeadership(User user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Nhường trưởng nhóm', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text('Bạn có chắc muốn nhường quyền trưởng nhóm cho @${user.username}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Nhường', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await widget.chatsRepository.updateGroupLeader(
          chatId: widget.activeChat.id,
          newLeaderId: user.id,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã nhường quyền trưởng nhóm cho @${user.username}'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi khi nhường quyền: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _changeGroupAvatar() async {
    try {
      final uploadInput = web.HTMLInputElement()
        ..type = 'file'
        ..accept = 'image/*'
        ..click();

      await uploadInput.onChange.first;
      final files = uploadInput.files;
      if (files == null || files.length == 0) return;
      final file = files.item(0)!;

      setState(() {
        _isUploadingGroupAvatar = true;
      });

      final reader = web.FileReader();
      reader.readAsArrayBuffer(file);
      await reader.onLoadEnd.first;

      final jsBuffer = reader.result;
      final bytes = (jsBuffer as JSArrayBuffer).toDart.asUint8List();
      final fileExtension = file.name.contains('.') ? file.name.split('.').last.toLowerCase() : 'jpg';

      final chatsRepo = context.read<ChatsRepository>();
      final imageUrl = await chatsRepo.uploadMediaBytes(
        bytes: bytes,
        filename: 'group_avatar_${DateTime.now().millisecondsSinceEpoch}.$fileExtension',
      );

      await widget.chatsRepository.updateGroupAvatar(
        chatId: widget.activeChat.id,
        avatarUrl: imageUrl,
      );

      if (mounted) {
        setState(() {
          _isUploadingGroupAvatar = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã cập nhật ảnh nhóm thành công'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploadingGroupAvatar = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi cập nhật ảnh nhóm: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _saveGroupName() async {
    final newName = _groupNameController.text.trim();
    if (newName.isEmpty) return;

    setState(() {
      _isSavingGroupName = true;
    });

    try {
      await widget.chatsRepository.updateGroupName(
        chatId: widget.activeChat.id,
        name: newName,
      );
      if (mounted) {
        setState(() {
          _isEditingGroupName = false;
          _isSavingGroupName = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã đổi tên nhóm thành công'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSavingGroupName = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi đổi tên nhóm: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _saveNickname(String userId, String nickname) async {
    try {
      final cleanNickname = nickname.trim().isEmpty ? null : nickname.trim();
      await widget.chatsRepository.updateNickname(
        chatId: widget.activeChat.id,
        userId: userId,
        nickname: cleanNickname,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã cập nhật biệt danh'), backgroundColor: Colors.green),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi đặt biệt danh: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _showEditNicknameDialog(User member) {
    final currentNickname = member.nickname ?? '';
    final controller = TextEditingController(text: currentNickname);

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Biệt danh của @${member.username}'),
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
            onPressed: () async {
              Navigator.pop(dialogContext);
              await _saveNickname(member.id, controller.text);
            },
            child: const Text('Lưu', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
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
    final theme = Theme.of(context);
    final isGroup = widget.activeChat.participant.id == widget.activeChat.id;

    final tabs = <Tab>[
      const Tab(icon: Icon(Icons.settings), text: 'Cài đặt'),
      if (isGroup) const Tab(icon: Icon(Icons.people), text: 'Thành viên'),
      const Tab(icon: Icon(Icons.search), text: 'Tìm kiếm'),
      const Tab(icon: Icon(Icons.photo_library), text: 'Thư viện'),
      const Tab(icon: Icon(Icons.insert_drive_file), text: 'Tài liệu'),
    ];

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: DefaultTabController(
        length: tabs.length,
        child: Container(
          width: 550,
          height: 650,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isGroup ? 'Chi tiết nhóm' : 'Chi tiết trò chuyện',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TabBar(
                tabs: tabs,
                labelColor: theme.colorScheme.primary,
                unselectedLabelColor: Colors.grey,
                indicatorColor: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Expanded(
                child: TabBarView(
                  children: [
                    // Tab 1: Settings
                    _buildSettingsTab(isGroup),
                    // Tab 2: Members (Group only)
                    if (isGroup) _buildMembersTab(),
                    // Tab 3: Search messages
                    _buildSearchTab(),
                    // Tab 4: Media Gallery
                    _buildMediaTab(),
                    // Tab 5: Documents Gallery
                    _buildDocsTab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsTab(bool isGroup) {
    final theme = Theme.of(context);

    if (isGroup) {
      return SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 12),
            Stack(
              alignment: Alignment.center,
              children: [
                CircleAvatar(
                  radius: 54,
                  backgroundImage: widget.activeChat.participant.avatarUrl != null &&
                          widget.activeChat.participant.avatarUrl!.isNotEmpty
                      ? NetworkImage(widget.activeChat.participant.avatarUrl!)
                      : null,
                  backgroundColor: const Color(0xFFbc1888),
                  child: widget.activeChat.participant.avatarUrl == null ||
                          widget.activeChat.participant.avatarUrl!.isEmpty
                      ? const Icon(Icons.group, size: 54, color: Colors.white)
                      : null,
                ),
                if (_isUploadingGroupAvatar)
                  const CircularProgressIndicator()
                else
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: CircleAvatar(
                      backgroundColor: theme.colorScheme.primary,
                      radius: 18,
                      child: IconButton(
                        icon: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                        onPressed: _changeGroupAvatar,
                        tooltip: 'Đổi ảnh nhóm',
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            _isEditingGroupName
                ? Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _groupNameController,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            labelText: 'Tên nhóm',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _isSavingGroupName
                          ? const CircularProgressIndicator()
                          : IconButton(
                              icon: const Icon(Icons.check, color: Colors.green),
                              onPressed: _saveGroupName,
                            ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.red),
                        onPressed: () {
                          setState(() {
                            _isEditingGroupName = false;
                            _groupNameController.text = widget.activeChat.participant.fullName ?? 'Trò chuyện nhóm';
                          });
                        },
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        widget.activeChat.participant.fullName ?? 'Trò chuyện nhóm',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.edit, size: 18, color: Colors.grey),
                        onPressed: () {
                          setState(() {
                            _isEditingGroupName = true;
                          });
                        },
                        tooltip: 'Đổi tên nhóm',
                      ),
                    ],
                  ),
            const SizedBox(height: 32),
            const Divider(),
            const SizedBox(height: 12),
            const Text(
              'Biệt danh của bạn',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            _buildNicknameRow(widget.currentUser),
          ],
        ),
      );
    } else {
      // 1-1 Chat Settings (Nicknames for both)
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Đặt biệt danh cho cuộc trò chuyện này:',
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            const Text('Đối phương:', style: TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 8),
            _buildNicknameRow(widget.activeChat.participant),
            const SizedBox(height: 24),
            const Text('Bạn:', style: TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 8),
            _buildNicknameRow(widget.currentUser),
          ],
        ),
      );
    }
  }

  Widget _buildNicknameRow(User user) {
    if (!_nicknameControllers.containsKey(user.id)) {
      _nicknameControllers[user.id] = TextEditingController(text: user.nickname ?? '');
    }
    final controller = _nicknameControllers[user.id]!;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            CircleAvatar(
              backgroundImage: user.avatarUrl != null && user.avatarUrl!.isNotEmpty
                  ? NetworkImage(user.avatarUrl!)
                  : null,
              child: user.avatarUrl == null || user.avatarUrl!.isEmpty
                  ? Text(getAvatarInitials(user.username))
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.fullName ?? user.username ?? 'User',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 36,
                          child: TextField(
                            controller: controller,
                            decoration: const InputDecoration(
                              hintText: 'Đặt biệt danh...',
                              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () => _saveNickname(user.id, controller.text),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFbc1888),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: const Text('Lưu'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMembersTab() {
    final currentUserId = widget.userRepository.currentUserId;
    final isLeader = _leaderId == currentUserId;
    final members = _members;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${members.length} thành viên',
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
            if (isLeader)
              ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    _showAddSection = !_showAddSection;
                  });
                },
                icon: Icon(_showAddSection ? Icons.close : Icons.add, size: 16),
                label: Text(_showAddSection ? 'Đóng' : 'Thêm'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _showAddSection ? Colors.grey : const Color(0xFFbc1888),
                  foregroundColor: Colors.white,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        if (_showAddSection) ...[
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Tìm bạn bè...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            onChanged: _searchUsers,
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _isSearching
                ? const Center(child: CircularProgressIndicator())
                : _searchResults.isEmpty
                    ? const Center(child: Text('Tìm kiếm người dùng để thêm', style: TextStyle(color: Colors.grey)))
                    : ListView.builder(
                        itemCount: _searchResults.length,
                        itemBuilder: (context, idx) {
                          final user = _searchResults[idx];
                          final isAlreadyIn = members.any((m) => m.id == user.id);

                          return ListTile(
                            leading: CircleAvatar(
                              backgroundImage: user.avatarUrl != null && user.avatarUrl!.isNotEmpty
                                  ? NetworkImage(user.avatarUrl!)
                                  : null,
                              child: user.avatarUrl == null || user.avatarUrl!.isEmpty
                                  ? Text(getAvatarInitials(user.username))
                                  : null,
                            ),
                            title: Text(user.fullName ?? 'User'),
                            subtitle: Text('@${user.username}'),
                            trailing: isAlreadyIn
                                ? const Text('Đã tham gia', style: TextStyle(color: Colors.grey))
                                : ElevatedButton(
                                    onPressed: () => _addMember(user),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFbc1888),
                                      foregroundColor: Colors.white,
                                    ),
                                    child: const Text('Thêm'),
                                  ),
                          );
                        },
                      ),
          ),
        ] else ...[
          Expanded(
            child: ListView.builder(
              itemCount: members.length,
              itemBuilder: (context, idx) {
                final member = members[idx];
                final isMemberLeader = member.id == _leaderId;
                final isMe = member.id == currentUserId;

                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundImage: member.avatarUrl != null && member.avatarUrl!.isNotEmpty
                        ? NetworkImage(member.avatarUrl!)
                        : null,
                    child: member.avatarUrl == null || member.avatarUrl!.isEmpty
                        ? Text(getAvatarInitials(member.username))
                        : null,
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          member.displayFullName,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isMemberLeader) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFfccc63).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFfccc63), width: 0.5),
                          ),
                          child: const Text(
                            'Trưởng nhóm',
                            style: TextStyle(fontSize: 9, color: Colors.orange, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ],
                  ),
                  subtitle: Text('@${member.username}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_note, size: 20, color: Colors.grey),
                        onPressed: () => _showEditNicknameDialog(member),
                        tooltip: 'Đặt biệt danh',
                      ),
                      if (isLeader && !isMe) ...[
                        Tooltip(
                          message: 'Nhường trưởng nhóm',
                          child: IconButton(
                            icon: const Icon(Icons.swap_horiz, size: 20, color: Colors.blue),
                            onPressed: () => _transferLeadership(member),
                          ),
                        ),
                        Tooltip(
                          message: 'Xóa khỏi nhóm',
                          child: IconButton(
                            icon: const Icon(Icons.person_remove, size: 20, color: Colors.red),
                            onPressed: () => _removeMember(member),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSearchTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _msgSearchController,
                decoration: const InputDecoration(
                  hintText: 'Nhập nội dung tin nhắn cần tìm...',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
                onSubmitted: _searchMessages,
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: () => _searchMessages(_msgSearchController.text),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFbc1888),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              ),
              child: const Icon(Icons.search),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: _isSearchingMsg
              ? const Center(child: CircularProgressIndicator())
              : !_hasSearchedMsg
                  ? const Center(child: Text('Tìm tin nhắn cũ bằng từ khóa', style: TextStyle(color: Colors.grey)))
                  : _msgSearchResults.isEmpty
                      ? const Center(child: Text('Không tìm thấy tin nhắn nào khớp', style: TextStyle(color: Colors.grey)))
                      : ListView.builder(
                          itemCount: _msgSearchResults.length,
                          itemBuilder: (context, idx) {
                            final msg = _msgSearchResults[idx];
                            final sender = msg.sender;
                            final senderName = sender?.username ?? 'User';
                            final senderAvatarUrl = sender?.avatarUrl;

                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundImage: senderAvatarUrl != null && senderAvatarUrl.isNotEmpty
                                      ? NetworkImage(senderAvatarUrl)
                                      : null,
                                  child: senderAvatarUrl == null || senderAvatarUrl.isEmpty
                                      ? Text(senderName.substring(0, 1).toUpperCase())
                                      : null,
                                ),
                                title: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(senderName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    Text(
                                      '${msg.createdAt.day}/${msg.createdAt.month} ${msg.createdAt.hour}:${msg.createdAt.minute.toString().padLeft(2, '0')}',
                                      style: const TextStyle(color: Colors.grey, fontSize: 11),
                                    ),
                                  ],
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(msg.message, style: const TextStyle(fontSize: 13)),
                                ),
                              ),
                            );
                          },
                        ),
        ),
      ],
    );
  }

  Widget _buildMediaTab() {
    if (_isLoadingMedia) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_chatMedia.isEmpty) {
      return const Center(
        child: Text('Chưa có ảnh hoặc video nào được gửi', style: TextStyle(color: Colors.grey)),
      );
    }

    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: _chatMedia.length,
      itemBuilder: (context, idx) {
        final msg = _chatMedia[idx];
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
    );
  }

  Widget _buildDocsTab() {
    final theme = Theme.of(context);
    if (_isLoadingMedia) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_chatDocs.isEmpty) {
      return const Center(
        child: Text('Chưa có tài liệu nào được gửi', style: TextStyle(color: Colors.grey)),
      );
    }

    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: _chatDocs.length,
      itemBuilder: (context, idx) {
        final msg = _chatDocs[idx];

        return InkWell(
          onTap: () async {
            final uri = Uri.parse(msg.replyMessageAttachmentUrl!);
            if (await canLaunchUrl(uri)) {
              await launchUrl(uri);
            }
          },
          child: Container(
            decoration: BoxDecoration(
              color: theme.brightness == Brightness.dark ? Colors.grey[850] : Colors.grey[200],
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
    );
  }
}

class ThreeJumpingDots extends StatefulWidget {
  const ThreeJumpingDots({super.key});

  @override
  State<ThreeJumpingDots> createState() => _ThreeJumpingDotsState();
}

class _ThreeJumpingDotsState extends State<ThreeJumpingDots>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildDot(int index) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final double delay = index * 0.2;
        final double value = (sin((_controller.value * 2 * pi) - delay) + 1) / 2;
        return Opacity(
          opacity: 0.3 + 0.7 * value,
          child: Transform.translate(
            offset: Offset(0, -4 * value),
            child: Container(
              width: 5,
              height: 5,
              decoration: const BoxDecoration(
                color: Colors.grey,
                shape: BoxShape.circle,
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildDot(0),
        const SizedBox(width: 3),
        _buildDot(1),
        const SizedBox(width: 3),
        _buildDot(2),
      ],
    );
  }
}

class RecordingBlinkingDot extends StatefulWidget {
  const RecordingBlinkingDot({super.key});

  @override
  State<RecordingBlinkingDot> createState() => _RecordingBlinkingDotState();
}

class _RecordingBlinkingDotState extends State<RecordingBlinkingDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Container(
        width: 12,
        height: 12,
        decoration: const BoxDecoration(
          color: Colors.red,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
