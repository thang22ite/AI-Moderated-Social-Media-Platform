import 'dart:async';
import 'dart:io';
import 'package:app_ui/app_ui.dart';
import 'package:chats_repository/chats_repository.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_instagram_clone/app/bloc/app_bloc.dart';
import 'package:search_repository/search_repository.dart';
import 'package:shared/shared.dart';
import 'package:user_repository/user_repository.dart';
import 'package:flutter_instagram_clone/chats/chat/widgets/chat_search_messages_view.dart';
import 'package:flutter_instagram_clone/chats/chat/widgets/chat_media_gallery_view.dart';
import 'package:flutter_instagram_clone/chats/chat/widgets/chat_files_gallery_view.dart';

class GroupDetailsPage extends StatefulWidget {
  const GroupDetailsPage({
    required this.chatId,
    required this.groupName,
    super.key,
  });

  final String chatId;
  final String groupName;

  @override
  State<GroupDetailsPage> createState() => _GroupDetailsPageState();
}

class _GroupDetailsPageState extends State<GroupDetailsPage> {
  String? _leaderId;
  List<User> _members = [];
  StreamSubscription<String?>? _leaderSubscription;
  StreamSubscription<List<User>>? _membersSubscription;

  @override
  void initState() {
    super.initState();
    final chatsRepository = context.read<ChatsRepository>();
    _leaderSubscription = chatsRepository
        .watchGroupLeaderId(chatId: widget.chatId)
        .listen((leaderId) {
      if (mounted) {
        setState(() {
          _leaderId = leaderId;
        });
      }
    });
    _membersSubscription = chatsRepository
        .getGroupParticipants(chatId: widget.chatId)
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
    _leaderSubscription?.cancel();
    _membersSubscription?.cancel();
    super.dispose();
  }

  void _showAddMemberBottomSheet(
    BuildContext context,
    ChatsRepository chatsRepository,
    SearchRepository searchRepository,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) {
        return AddMemberBottomSheet(
          chatId: widget.chatId,
          chatsRepository: chatsRepository,
          searchRepository: searchRepository,
        );
      },
    );
  }

  Future<void> _removeMember(
    BuildContext context,
    ChatsRepository chatsRepository,
    User member,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa thành viên', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text('Bạn có chắc chắn muốn xóa @${member.username} khỏi nhóm?'),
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

    if (confirmed == true && mounted) {
      try {
        await chatsRepository.removeGroupParticipant(
          chatId: widget.chatId,
          userId: member.id,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Đã xóa @${member.username} khỏi nhóm'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Lỗi khi xóa thành viên: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _transferLeadership(
    BuildContext context,
    ChatsRepository chatsRepository,
    User member,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Nhường trưởng nhóm', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text('Bạn có chắc chắn muốn nhường quyền trưởng nhóm cho @${member.username}? Sau khi nhường, bạn sẽ không còn quyền quản lý nhóm này.'),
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

    if (confirmed == true && mounted) {
      try {
        await chatsRepository.updateGroupLeader(
          chatId: widget.chatId,
          newLeaderId: member.id,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Đã nhường quyền trưởng nhóm cho @${member.username}'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Lỗi khi chuyển quyền trưởng nhóm: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  void _showMemberActionBottomSheet(
    BuildContext context,
    ChatsRepository chatsRepository,
    User member,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Quản lý @${member.username}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(sheetContext);
                _transferLeadership(context, chatsRepository, member);
              },
              icon: const Icon(Icons.swap_horiz),
              label: const Text('Nhường trưởng nhóm'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(sheetContext);
                _removeMember(context, chatsRepository, member);
              },
              icon: const Icon(Icons.person_remove),
              label: const Text('Xóa khỏi nhóm'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.pop(sheetContext),
              child: const Text('Hủy'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditNicknameDialog(
    BuildContext context,
    ChatsRepository chatsRepository,
    User member,
  ) async {
    final controller = TextEditingController(text: member.nickname ?? '');
    final newNickname = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Biệt danh của @${member.username}', style: const TextStyle(fontWeight: FontWeight.bold)),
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
          userId: member.id,
          nickname: cleanNickname,
        );
      } catch (e) {
        if (context.mounted) {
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
    final searchRepository = context.read<SearchRepository>();
    final currentUserId = context.read<AppBloc>().state.user.id;

    return StreamBuilder<List<ChatInbox>>(
      stream: chatsRepository.chatsOf(userId: currentUserId).asBroadcastStream(),
      builder: (context, chatsSnapshot) {
        final chats = chatsSnapshot.data ?? [];
        final activeChat = chats.firstWhereOrNull((c) => c.id == widget.chatId);
        final groupName = activeChat?.participant.fullName ?? widget.groupName;
        final groupAvatarUrl = activeChat?.participant.avatarUrl;

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Chi tiết nhóm',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            centerTitle: true,
          ),
          body: Builder(
            builder: (context) {
              final isLeader = _leaderId == currentUserId;
              final members = _members;

              if (members.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }

              return CustomScrollView(
                    slivers: [
                      // 1. Group Banner & Info Card
                      SliverToBoxAdapter(
                        child: Container(
                          margin: const EdgeInsets.all(16),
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
                              GestureDetector(
                                onTap: () async {
                                  try {
                                    final pick = await PickImage().pickImage(context, pickAvatar: true);
                                    if (pick != null && pick.selectedFiles.isNotEmpty) {
                                      final file = pick.selectedFiles.first.selectedFile;
                                      final bytes = await file.readAsBytes();
                                      final avatarId = uuid.v4();
                                      final path = 'group_avatars/${widget.chatId}/avatar_$avatarId.jpg';
                                      final url = await chatsRepository.uploadMediaBytes(
                                          bytes: bytes,
                                          filename: 'group_avatar_${DateTime.now().millisecondsSinceEpoch}.jpg',
                                        );
                                      await chatsRepository.updateGroupAvatar(
                                        chatId: widget.chatId,
                                        avatarUrl: url,
                                      );
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('Đã cập nhật ảnh nhóm thành công'),
                                            backgroundColor: Colors.green,
                                          ),
                                        );
                                      }
                                    }
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('Lỗi cập nhật ảnh nhóm: $e'),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                    }
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      colors: [
                                        Color(0xFFf15f79),
                                        Color(0xFFb24e96),
                                      ],
                                    ),
                                  ),
                                  child: CircleAvatar(
                                    radius: 36,
                                    backgroundColor: Colors.white,
                                    backgroundImage: groupAvatarUrl != null && groupAvatarUrl.isNotEmpty
                                        ? NetworkImage(groupAvatarUrl)
                                        : null,
                                    child: groupAvatarUrl == null || groupAvatarUrl.isEmpty
                                        ? const Icon(
                                            Icons.group,
                                            size: 36,
                                            color: Color(0xFFbc1888),
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      groupName,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.edit, size: 16),
                                    onPressed: () async {
                                      final controller = TextEditingController(text: groupName);
                                      final newName = await showDialog<String>(
                                        context: context,
                                        builder: (dialogContext) => AlertDialog(
                                          title: const Text('Đổi tên nhóm', style: TextStyle(fontWeight: FontWeight.bold)),
                                          content: TextField(
                                            controller: controller,
                                            decoration: const InputDecoration(
                                              hintText: 'Nhập tên nhóm mới...',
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

                                      if (newName != null && newName.isNotEmpty) {
                                        try {
                                          await chatsRepository.updateGroupName(
                                            chatId: widget.chatId,
                                            name: newName,
                                          );
                                        } catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('Lỗi đổi tên nhóm: $e'),
                                                backgroundColor: Colors.red,
                                              ),
                                            );
                                          }
                                        }
                                      }
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${members.length} thành viên',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Theme.of(context).hintColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // 1.5. Group Media and Message Search Section
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          child: Column(
                            children: [
                              Card(
                                child: Column(
                                  children: [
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
                        ),
                      ),

                      // 2. Member Actions Header
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Thành viên nhóm',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (isLeader)
                                TextButton.icon(
                                  onPressed: () => _showAddMemberBottomSheet(
                                    context,
                                    chatsRepository,
                                    searchRepository,
                                  ),
                                  icon: const Icon(Icons.add, size: 18),
                                  label: const Text(
                                    'Thêm',
                                    style: TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),

                      // 3. Member List
                      SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final member = members[index];
                            final isMemberLeader = member.id == _leaderId;
                            final isMe = member.id == currentUserId;

                            return Container(
                              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Theme.of(context).dividerColor.withOpacity(0.05),
                                ),
                              ),
                              child: ListTile(
                                onTap: isLeader && !isMe
                                    ? () => _showMemberActionBottomSheet(
                                          context,
                                          chatsRepository,
                                          member,
                                        )
                                    : null,
                                leading: CircleAvatar(
                                  backgroundImage: member.avatarUrl != null && member.avatarUrl!.isNotEmpty
                                      ? NetworkImage(member.avatarUrl!)
                                      : null,
                                  child: member.avatarUrl == null || member.avatarUrl!.isEmpty
                                      ? Text(member.username?.substring(0, 1).toUpperCase() ?? 'U')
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
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFfccc63).withOpacity(0.2),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: const Color(0xFFfccc63)),
                                        ),
                                        child: const Text(
                                          'Trưởng nhóm',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.orange,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                subtitle: Text('@${member.username}'),
                                trailing: PopupMenuButton<String>(
                                  icon: const Icon(Icons.more_vert),
                                  onSelected: (value) {
                                    if (value == 'nickname') {
                                      _showEditNicknameDialog(context, chatsRepository, member);
                                    } else if (value == 'transfer') {
                                      _transferLeadership(context, chatsRepository, member);
                                    } else if (value == 'remove') {
                                      _removeMember(context, chatsRepository, member);
                                    }
                                  },
                                  itemBuilder: (BuildContext context) => [
                                    const PopupMenuItem(
                                      value: 'nickname',
                                      child: Row(
                                        children: [
                                          Icon(Icons.edit_note, size: 20),
                                          SizedBox(width: 8),
                                          Text('Đặt biệt danh'),
                                        ],
                                      ),
                                    ),
                                    if (isLeader && !isMe) ...[
                                      const PopupMenuItem(
                                        value: 'transfer',
                                        child: Row(
                                          children: [
                                            Icon(Icons.swap_horiz, size: 20),
                                            SizedBox(width: 8),
                                            Text('Nhường trưởng nhóm'),
                                          ],
                                        ),
                                      ),
                                      const PopupMenuItem(
                                        value: 'remove',
                                        child: Row(
                                          children: [
                                            Icon(Icons.person_remove, size: 20, color: Colors.red),
                                            SizedBox(width: 8),
                                            Text('Xóa khỏi nhóm', style: TextStyle(color: Colors.red)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                          childCount: members.length,
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 32)),
                    ],
                  );
                },
              ),
            );
          },
        );
  }
}

class AddMemberBottomSheet extends StatefulWidget {
  const AddMemberBottomSheet({
    required this.chatId,
    required this.chatsRepository,
    required this.searchRepository,
    super.key,
  });

  final String chatId;
  final ChatsRepository chatsRepository;
  final SearchRepository searchRepository;

  @override
  State<AddMemberBottomSheet> createState() => _AddMemberBottomSheetState();
}

class _AddMemberBottomSheetState extends State<AddMemberBottomSheet> {
  final _searchController = TextEditingController();
  final List<User> _selectedUsers = [];
  List<User> _searchResults = [];
  bool _isLoading = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performSearch(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = [];
      });
      return;
    }
    setState(() {
      _isLoading = true;
    });
    try {
      final results = await widget.searchRepository.searchUsers(query: query);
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
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.7,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Thêm thành viên',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Tìm kiếm người dùng...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onChanged: _performSearch,
            ),
            const SizedBox(height: 12),
            if (_selectedUsers.isNotEmpty) ...[
              SizedBox(
                height: 40,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _selectedUsers.length,
                  itemBuilder: (context, idx) {
                    final u = _selectedUsers[idx];
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Chip(
                        label: Text(u.username ?? 'user'),
                        onDeleted: () {
                          setState(() {
                            _selectedUsers.removeAt(idx);
                          });
                        },
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _searchResults.isEmpty
                      ? const Center(
                          child: Text(
                            'Tìm kiếm bạn bè để thêm vào nhóm',
                            style: TextStyle(color: Colors.grey),
                          ),
                        )
                      : ListView.builder(
                          itemCount: _searchResults.length,
                          itemBuilder: (context, index) {
                            final user = _searchResults[index];
                            final isSelected = _selectedUsers.any((u) => u.id == user.id);
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundImage: user.avatarUrl != null && user.avatarUrl!.isNotEmpty
                                    ? NetworkImage(user.avatarUrl!)
                                    : null,
                                child: user.avatarUrl == null || user.avatarUrl!.isEmpty
                                    ? Text(user.username?.substring(0, 1).toUpperCase() ?? 'U')
                                    : null,
                              ),
                              title: Text(user.fullName ?? 'User'),
                              subtitle: Text('@${user.username}'),
                              trailing: Checkbox(
                                value: isSelected,
                                activeColor: const Color(0xFFbc1888),
                                onChanged: (val) {
                                  setState(() {
                                    if (val == true) {
                                      _selectedUsers.add(user);
                                    } else {
                                      _selectedUsers.removeWhere((u) => u.id == user.id);
                                    }
                                  });
                                },
                              ),
                              onTap: () {
                                setState(() {
                                  if (isSelected) {
                                    _selectedUsers.removeWhere((u) => u.id == user.id);
                                  } else {
                                    _selectedUsers.add(user);
                                  }
                                });
                              },
                            );
                          },
                        ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _selectedUsers.isEmpty
                  ? null
                  : () async {
                      try {
                        final uIds = _selectedUsers.map((u) => u.id).toList();
                        await widget.chatsRepository.addGroupParticipants(
                          chatId: widget.chatId,
                          userIds: uIds,
                        );
                        if (mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Đã thêm thành viên mới vào nhóm'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Lỗi khi thêm thành viên: $e'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFbc1888),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Thêm vào nhóm',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
