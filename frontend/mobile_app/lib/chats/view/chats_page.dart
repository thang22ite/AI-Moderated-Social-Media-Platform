// ignore_for_file: deprecated_member_use

import 'package:app_ui/app_ui.dart';
import 'package:chats_repository/chats_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_instagram_clone/app/bloc/app_bloc.dart';
import 'package:flutter_instagram_clone/chats/bloc/chats_bloc.dart';
import 'package:flutter_instagram_clone/chats/widgets/chat_inbox_tile.dart';
import 'package:flutter_instagram_clone/home/home.dart';
import 'package:flutter_instagram_clone/l10n/l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_instagram_clone/app/app.dart';
import 'package:flutter_instagram_clone/chats/chat/chat.dart';
import 'package:search_repository/search_repository.dart';
import 'package:shared/shared.dart';
import 'package:user_repository/user_repository.dart';

class ChatsPage extends StatelessWidget {
  const ChatsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.select((AppBloc bloc) => bloc.state.user);
    return BlocProvider(
      create: (context) =>
          ChatsBloc(chatsRepository: context.read<ChatsRepository>())
            ..add(ChatsSubscriptionRequested(userId: user.id)),
      child: const ChatsView(),
    );
  }
}

class ChatsView extends StatefulWidget {
  const ChatsView({super.key});

  @override
  State<ChatsView> createState() => _ChatsViewState();
}

class _ChatsViewState extends State<ChatsView> {
  List<User> _followings = [];
  bool _openingChat = false;

  @override
  void initState() {
    super.initState();
    _loadFollowings();
  }

  Future<void> _loadFollowings() async {
    final userId = context.read<AppBloc>().state.user.id;
    if (userId.isEmpty) return;
    try {
      final list = await context.read<UserRepository>().getFollowings(
        userId: userId,
      );
      if (mounted) {
        setState(() => _followings = list);
      }
    } catch (_) {}
  }

  Future<void> _openOrCreateDirectChat(User targetUser) async {
    if (_openingChat) return;
    _openingChat = true;
    try {
      final existingChats = context.read<ChatsBloc>().state.chats;
      final existing = existingChats.where((c) {
        return c.participant.id == targetUser.id;
      }).firstOrNull;

      if (existing != null) {
        if (!mounted) return;
        await context.pushNamed(
          AppRoutes.chat.name,
          pathParameters: {'chat_id': existing.id},
          extra: ChatProps(chat: existing),
        );
        return;
      }

      final currentUserId = context.read<AppBloc>().state.user.id;
      final chatsRepository = context.read<ChatsRepository>();
      final chatId = await chatsRepository.createChat(
        userId: currentUserId,
        participantId: targetUser.id,
      );
      if (!mounted) return;
      context.read<ChatsBloc>().add(
        ChatsSubscriptionRequested(userId: currentUserId),
      );
      await context.pushNamed(
        AppRoutes.chat.name,
        pathParameters: {'chat_id': chatId},
        extra: ChatProps(
          chat: ChatInbox(id: chatId, participant: targetUser),
        ),
      );
    } catch (e) {
      if (mounted) {
        openSnackbar(
          SnackbarMessage.error(title: 'Lỗi mở chat: $e'),
          clearIfQueue: true,
        );
      }
    } finally {
      _openingChat = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: RefreshIndicator.adaptive(
        onRefresh: () async {
          final userId = context.read<AppBloc>().state.user.id;
          context.read<ChatsBloc>().add(
            ChatsSubscriptionRequested(userId: userId),
          );
          await _loadFollowings();
        },
        child: CustomScrollView(
          slivers: [
            const ChatsAppBar(),
            if (_followings.isNotEmpty)
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Text(
                        'Đang theo dõi',
                        style: context.labelLarge?.copyWith(
                          color: AppColors.grey,
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 92,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _followings.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 16),
                        itemBuilder: (context, index) {
                          final followed = _followings[index];
                          final hasAvatar =
                              followed.avatarUrl != null &&
                              followed.avatarUrl!.trim().isNotEmpty;
                          return GestureDetector(
                            onTap: () => _openOrCreateDirectChat(followed),
                            child: SizedBox(
                              width: 64,
                              child: Column(
                                children: [
                                  CircleAvatar(
                                    radius: 28,
                                    backgroundColor: Colors.grey.shade800,
                                    backgroundImage: hasAvatar
                                        ? NetworkImage(followed.avatarUrl!)
                                        : null,
                                    child: !hasAvatar
                                        ? Text(
                                            followed.displayUsername
                                                .substring(0, 1)
                                                .toUpperCase(),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    followed.displayUsername,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const AppDivider(),
                  ],
                ),
              ),
            const ChatsListView(),
          ],
        ),
      ),
    );
  }
}

class ChatsAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ChatsAppBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final user = context.select((AppBloc bloc) => bloc.state.user);

    return SliverAppBar(
      leading: IconButton(
        onPressed: () => HomeProvider().animateToPage(1),
        icon: Icon(Icons.adaptive.arrow_back, size: AppSize.iconSizeMedium),
      ),
      centerTitle: false,
      pinned: true,
      title: Text(
        user.displayUsername,
        style: context.titleLarge?.copyWith(fontWeight: AppFontWeight.bold),
      ),
      actions: [
        Tappable.faded(
          onTap: () {
            final chatsRepo = context.read<ChatsRepository>();
            final searchRepo = context.read<SearchRepository>();
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (sheetContext) => MultiRepositoryProvider(
                providers: [
                  RepositoryProvider.value(value: chatsRepo),
                  RepositoryProvider.value(value: searchRepo),
                ],
                child: NewChatBottomSheet(currentUserId: user.id),
              ),
            );
          },
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Icon(Icons.add, size: AppSize.iconSize),
          ),
        ),
      ],
    );
  }
}

class ChatsListView extends StatelessWidget {
  const ChatsListView({super.key});

  @override
  Widget build(BuildContext context) {
    final chats = context.select((ChatsBloc bloc) => bloc.state.chats);
    if (chats.isEmpty) return const ChatsEmpty();
    return SliverList.builder(
      itemCount: chats.length,
      itemBuilder: (context, index) {
        final chat = chats[index];
        return ChatInboxTile(chat: chat);
      },
    );
  }
}

class ChatsEmpty extends StatelessWidget {
  const ChatsEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.select((AppBloc bloc) => bloc.state.user);
    return SliverFillRemaining(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Transform.flip(
                flipX: true,
                child: Assets.icons.chatCircle.svg(
                  height: 86,
                  width: 86,
                  colorFilter: ColorFilter.mode(
                    context.adaptiveColor,
                    BlendMode.srcIn,
                  ),
                ),
              ),
              gapH8,
              Text(
                context.l10n.noChatsText,
                style: context.headlineLarge?.copyWith(
                  fontWeight: AppFontWeight.semiBold,
                ),
              ),
              gapH8,
              AppButton(
                text: context.l10n.startChatText,
                onPressed: () {
                  final chatsRepo = context.read<ChatsRepository>();
                  final searchRepo = context.read<SearchRepository>();
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (sheetContext) => MultiRepositoryProvider(
                      providers: [
                        RepositoryProvider.value(value: chatsRepo),
                        RepositoryProvider.value(value: searchRepo),
                      ],
                      child: NewChatBottomSheet(currentUserId: user.id),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class NewChatBottomSheet extends StatefulWidget {
  const NewChatBottomSheet({required this.currentUserId, super.key});
  final String currentUserId;

  @override
  State<NewChatBottomSheet> createState() => _NewChatBottomSheetState();
}

class _NewChatBottomSheetState extends State<NewChatBottomSheet> {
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
      final results = await context.read<SearchRepository>().searchUsers(query: query);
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
                Text(
                  'Tin nhắn mới',
                  style: context.titleLarge?.copyWith(fontWeight: AppFontWeight.bold),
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
                            'Tìm kiếm bạn bè để nhắn tin',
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
            AppButton(
              text: 'Tiếp tục',
              onPressed: _selectedUsers.isEmpty
                  ? null
                  : () async {
                      if (_selectedUsers.length == 1) {
                        Navigator.pop(context);
                        final targetUser = _selectedUsers.first;
                        final chatsRepository = context.read<ChatsRepository>();
                        try {
                          final chatId = await chatsRepository.createChat(
                            userId: widget.currentUserId,
                            participantId: targetUser.id,
                          );
                          context.pushNamed(
                            AppRoutes.chat.name,
                            pathParameters: {'chat_id': chatId},
                            extra: ChatProps(
                              chat: ChatInbox(
                                id: chatId,
                                participant: targetUser,
                              ),
                            ),
                          );
                        } catch (e) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Lỗi tạo chat: $e'), backgroundColor: Colors.red),
                          );
                        }
                      } else {
                        // Group chat name dialog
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
                          final participantIds = _selectedUsers.map((u) => u.id).toList();
                          try {
                            final newChatId = await chatsRepository.createGroupChat(
                              userId: widget.currentUserId,
                              participantIds: participantIds,
                              name: nameToUse,
                            );
                            Navigator.pop(context); // Pop bottom sheet
                            context.pushNamed(
                              AppRoutes.chat.name,
                              pathParameters: {'chat_id': newChatId},
                              extra: ChatProps(
                                chat: ChatInbox(
                                  id: newChatId,
                                  participant: User(
                                    id: newChatId,
                                    fullName: nameToUse,
                                    username: nameToUse,
                                  ),
                                ),
                              ),
                            );
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Lỗi tạo nhóm: $e'), backgroundColor: Colors.red),
                            );
                          }
                        }
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }
}
