// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'dart:async';
import 'dart:math';

import 'package:app_ui/app_ui.dart';
import 'package:chats_repository/chats_repository.dart';
import 'package:database_client/database_client.dart' show RealtimeChannel;
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_instagram_clone/app/app.dart';
import 'package:flutter_instagram_clone/chats/chat/chat.dart';
import 'package:flutter_instagram_clone/chats/chat/view/group_details_page.dart';
import 'package:flutter_instagram_clone/chats/chat/view/chat_details_page.dart';
import 'package:search_repository/search_repository.dart';
import 'package:flutter_instagram_clone/l10n/l10n.dart';
import 'package:flutter_instagram_clone/stories/stories.dart';
import 'package:inview_notifier_list/inview_notifier_list.dart';
import 'package:scroll_to_index/scroll_to_index.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:shared/shared.dart';
import 'package:user_repository/user_repository.dart';

class ChatPage extends StatelessWidget {
  const ChatPage({required this.chatId, required this.chat, super.key});

  final ChatInbox chat;
  final String chatId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ChatBloc(
        chatId: chatId,
        chatsRepository: context.read<ChatsRepository>(),
      )..add(const ChatMessagesFetchRequested()),
      child: ChatView(chat: chat),
    );
  }
}

class ChatView extends StatefulWidget {
  const ChatView({required this.chat, super.key});

  final ChatInbox chat;

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  late MessageInputController _messageInputController;
  late FocusNode _focusNode;

  late ItemScrollController _itemScrollController;
  late ItemPositionsListener _itemPositionsListener;
  late ScrollOffsetController _scrollOffsetController;
  late ScrollOffsetListener _scrollOffsetListener;

  Future<void> _reply(Message message) async {
    _messageInputController.setReplyingMessage(message);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  Future<void> _edit(Message message) async {
    _messageInputController.setEditingMessage(message);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  void _delete(Message message) {
    context.read<ChatBloc>().add(ChatMessageDeleteRequested(message.id));
  }

  RealtimeChannel? _callingChannel;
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

  @override
  void initState() {
    super.initState();
    _messageInputController = MessageInputController();
    _focusNode = FocusNode();

    _itemScrollController = ItemScrollController();
    _itemPositionsListener = ItemPositionsListener.create();
    _scrollOffsetController = ScrollOffsetController();
    _scrollOffsetListener = ScrollOffsetListener.create();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _setupCallingChannel();
    });
  }

  void _setupCallingChannel() {
    final chatsRepository = context.read<ChatsRepository>();
    _callingChannel = chatsRepository.callingChannel(conversationId: widget.chat.id);
    _callingChannel?.onBroadcast(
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
    _callingChannel?.onBroadcast(
      event: 'call-accept',
      callback: (payload) {
        if (!mounted) return;
        final calleeId = payload['calleeId'] as String?;
        if (calleeId != null && calleeId != chatsRepository.currentUserId) {
          _onCallAccepted();
        }
      },
    );
    _callingChannel?.onBroadcast(
      event: 'call-hangup',
      callback: (payload) {
        if (!mounted) return;
        _onCallHungUp();
      },
    );
    _callingChannel?.subscribe();
  }

  void _startOutgoingCall(String type) {
    final chatsRepository = context.read<ChatsRepository>();
    final currentUserId = chatsRepository.currentUserId;
    if (currentUserId == null) return;

    final callerName = context.read<AppBloc>().state.user.username ?? 'Ai đó';

    setState(() {
      _isOutgoingCall = true;
      _callType = type;
      _otherPartyName = widget.chat.participant.displayUsername;
      _otherPartyId = widget.chat.participant.id;
    });

    _callingChannel?.sendBroadcast(
      event: 'call-invite',
      payload: {
        'callerId': currentUserId,
        'callerName': callerName,
        'type': type,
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

    _callingChannel?.sendBroadcast(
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

    _callingChannel?.sendBroadcast(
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

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '$minutes:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _messageInputController.dispose();
    _focusNode.dispose();
    _callingChannel?.unsubscribe();
    _callTimer?.cancel();
    super.dispose();
  }

  Widget _buildCallingOverlay() {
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
                      child: widget.chat.participant.avatarUrl != null && widget.chat.participant.avatarUrl!.isNotEmpty
                          ? Image.network(widget.chat.participant.avatarUrl!, fit: BoxFit.cover)
                          : const Icon(Icons.person, size: 80, color: Colors.white24),
                    ),
                    Positioned(
                      top: 16,
                      right: 16,
                      child: Container(
                        width: 100,
                        height: 150,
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
                        widget.chat.participant.displayUsername,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              CircleAvatar(
                radius: 60,
                backgroundImage: widget.chat.participant.avatarUrl != null && widget.chat.participant.avatarUrl!.isNotEmpty
                    ? NetworkImage(widget.chat.participant.avatarUrl!)
                    : null,
                child: widget.chat.participant.avatarUrl == null || widget.chat.participant.avatarUrl!.isEmpty
                    ? Text(widget.chat.participant.displayUsername.substring(0, 1).toUpperCase(), style: const TextStyle(fontSize: 32))
                    : null,
              ),
              const SizedBox(height: 24),
              Text(
                widget.chat.participant.displayUsername,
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
                      heroTag: 'accept_call',
                      backgroundColor: Colors.green,
                      onPressed: _acceptIncomingCall,
                      child: const Icon(Icons.call, color: Colors.white),
                    ),
                    FloatingActionButton(
                      heroTag: 'decline_call',
                      backgroundColor: Colors.red,
                      onPressed: _hangupCall,
                      child: const Icon(Icons.call_end, color: Colors.white),
                    ),
                  ] else ...[
                    FloatingActionButton(
                      heroTag: 'mute_call',
                      backgroundColor: _isMuted ? Colors.white30 : Colors.white10,
                      onPressed: () {
                        setState(() {
                          _isMuted = !_isMuted;
                        });
                      },
                      child: Icon(_isMuted ? Icons.mic_off : Icons.mic, color: Colors.white),
                    ),
                    FloatingActionButton(
                      heroTag: 'hangup_call',
                      backgroundColor: Colors.red,
                      onPressed: _hangupCall,
                      child: const Icon(Icons.call_end, color: Colors.white),
                    ),
                    FloatingActionButton(
                      heroTag: 'speaker_call',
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

  bool _isVanishMode = false;

  @override
  Widget build(BuildContext context) {
    final user = context.read<AppBloc>().state.user;
    bool isMine(Message message) {
      return message.sender?.id == user.id;
    }

    final scaffold = AppScaffold(
      backgroundColor: _isVanishMode ? Colors.black : null,
      appBar: ChatAppBar(
        chatId: widget.chat.id,
        participant: widget.chat.participant,
        onCallPressed: _startOutgoingCall,
      ),
      releaseFocus: true,
      body: GestureDetector(
        onVerticalDragEnd: (details) {
          if (details.primaryVelocity != null && details.primaryVelocity! < -300) {
            setState(() {
              _isVanishMode = !_isVanishMode;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  _isVanishMode
                      ? 'Đã BẬT Chế độ Tin nhắn Tự xóa (Vanish Mode)'
                      : 'Đã TẮT Chế độ Tin nhắn Tự xóa',
                ),
                duration: const Duration(seconds: 2),
              ),
            );
          }
        },
        child: Column(
          children: [
            if (_isVanishMode)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                color: Colors.purple.shade900,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.visibility_off, color: Colors.white, size: 18),
                    SizedBox(width: 8),
                    Text(
                      'Vanish Mode - Tin nhắn đã đọc sẽ tự xóa khi đóng chat',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: BlocBuilder<ChatBloc, ChatState>(
                builder: (context, state) {
                  final messages = state.messages;
                  return ChatMessagesListView(
                    chat: widget.chat,
                    messages: messages,
                    messageSettings: MessageSettings.create(
                      onReplyTap: (message) => _reply.call(
                        message.copyWith(
                          replyMessageUsername: isMine(message)
                              ? user.username
                              : widget.chat.participant.username,
                        ),
                      ),
                      onEditTap: _edit,
                      onDeleteTap: _delete,
                    ),
                    itemScrollController: _itemScrollController,
                    itemPositionsListener: _itemPositionsListener,
                    scrollOffsetController: _scrollOffsetController,
                    scrollOffsetListener: _scrollOffsetListener,
                  );
                },
              ),
            ),
            ChatMessageTextField(
              focusNode: _focusNode,
              itemScrollController: _itemScrollController,
              messageInputController: _messageInputController,
              chat: widget.chat,
            ),
          ],
        ),
      ),
    );

    return Stack(
      children: [
        scaffold,
        if (_isIncomingCall || _isOutgoingCall || _isCallActive)
          _buildCallingOverlay(),
      ],
    );
  }
}

class ChatMessagesListView extends StatefulWidget {
  const ChatMessagesListView({
    required this.chat,
    required this.messages,
    required this.itemScrollController,
    required this.itemPositionsListener,
    required this.scrollOffsetController,
    required this.scrollOffsetListener,
    required this.messageSettings,
    super.key,
  });

  final ChatInbox chat;
  final List<Message> messages;
  final MessageSettings messageSettings;
  final ItemScrollController itemScrollController;
  final ItemPositionsListener itemPositionsListener;
  final ScrollOffsetController scrollOffsetController;
  final ScrollOffsetListener scrollOffsetListener;

  @override
  State<ChatMessagesListView> createState() => _ChatMessagesListViewState();
}

class _ChatMessagesListViewState extends State<ChatMessagesListView>
    with SingleTickerProviderStateMixin {
  late ValueNotifier<bool> _showScrollToBottom;
  late ValueNotifier<bool> _isNextPageLoading;

  late final Animation<double> _animation = CurvedAnimation(
    curve: Curves.easeOutQuad,
    parent: _controller,
  );
  late final AnimationController _controller = AnimationController(vsync: this);

  MessageSettings get settings => widget.messageSettings;
  List<Message> get messages => widget.messages;

  final _autoScrollController = AutoScrollController();

  final _listMessagesMap = <String, int>{};
  String? _expandedMessageId;

  @override
  void initState() {
    super.initState();
    _showScrollToBottom = ValueNotifier(false);
    _isNextPageLoading = ValueNotifier(false);
  }

  @override
  void didUpdateWidget(covariant ChatMessagesListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!const ListEquality<Message>().equals(
      oldWidget.messages,
      widget.messages,
    )) {
      if (widget.messages.length == oldWidget.messages.length - 1) {
        _listMessagesMap.clear();
      }
      _updateMessages();
    }
  }

  void _updateMessages() {
    for (var i = 0; i < messages.length; i++) {
      _listMessagesMap[messages[i].id] = i;
    }
  }

  Future<void> _scrollToMessage(
    String repliedMessageId,
    List<Message> messages, {
    bool withHighlight = true,
  }) async {
    final index = messages.indexWhere((m) => m.id == repliedMessageId);
    if (index == -1) return;
    await _autoScrollController.scrollToIndex(
      index,
      preferPosition: AutoScrollPosition.middle,
    );
    if (withHighlight) {
      await _autoScrollController.highlight(index, highlightDuration: 1500.ms);
    }
  }

  @override
  void dispose() {
    _showScrollToBottom.dispose();
    _isNextPageLoading.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasMore = context.select((ChatBloc bloc) => bloc.state.hasMore);
    final participants = context.select((ChatBloc bloc) => bloc.state.participants);
    final user = context.read<AppBloc>().state.user;
    final isGroupChat = widget.chat.participant.id == widget.chat.id;

    return Stack(
      children: [
        const ChatBackground(),
        Column(
          children: [
            Flexible(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return InViewNotifierCustomScrollView(
                    onListEndReached: () async {
                      if (!hasMore) return;
                      if (_isNextPageLoading.value) return;

                      Future<void> loadNextPage() async => context
                          .read<ChatBloc>()
                          .add(const ChatMessagesFetchRequested());

                      _controller
                        ..duration = Duration.zero
                        // ignore: unawaited_futures
                        ..forward();

                      _isNextPageLoading.value = true;

                      await loadNextPage().whenComplete(() {
                        if (mounted) {
                          _controller
                            ..duration = const Duration(milliseconds: 300)
                            ..reverse();

                          _isNextPageLoading.value = false;
                        }
                      });
                    },
                    physics: const AlwaysScrollableScrollPhysics(),
                    controller: _autoScrollController,
                    initialInViewIds: [messages.lastOrNull?.id ?? ''],
                    isInViewPortCondition: (deltaTop, deltaBottom, vpHeight) {
                      return deltaTop < (0.5 * vpHeight) + 80.0 &&
                          deltaBottom > (0.5 * vpHeight) - 80.0;
                    },
                    reverse: true,
                    slivers: [
                      BlocBuilder<ChatBloc, ChatState>(
                        buildWhen: (previous, current) =>
                            previous.typingUserIds != current.typingUserIds ||
                            previous.participants != current.participants,
                        builder: (context, state) {
                          if (state.typingUserIds.isEmpty) {
                            return const SliverToBoxAdapter(child: SizedBox.shrink());
                          }
                          final usernames = state.typingUserIds.map((id) {
                            final p = state.participants.firstWhereOrNull((p) => p.id == id);
                            return p?.username ?? 'Ai đó';
                          }).toList();
                          return SliverToBoxAdapter(
                            child: TypingIndicator(usernames: usernames),
                          );
                        },
                      ),
                      SliverList.separated(
                        itemCount: messages.length,
                        findChildIndexCallback: (key) {
                          final valueKey = key as ValueKey<String>;
                          final val = _listMessagesMap[valueKey.value];
                          return val;
                        },
                        itemBuilder: (context, index) {
                          final isFirst = index == 0;
                          final isLast = index + 1 == messages.length;
                          final isPreviousLast = index + 1 < messages.length;
                          final message = messages[index];
                          final nextMessage = isLast
                              ? null
                              : messages[index + 1];
                          final previousMessage = index > 0
                              ? messages[index - 1]
                              : null;
                          final isNextUserSame =
                              nextMessage != null &&
                              message.sender!.id == nextMessage.sender!.id;
                          final isPreviousUserSame =
                              previousMessage != null &&
                              message.sender!.id == previousMessage.sender!.id;

                          bool checkTimeDifference(
                            DateTime date1,
                            DateTime date2,
                          ) => !Jiffy.parseFromDateTime(date1).isSame(
                            Jiffy.parseFromDateTime(date2),
                            unit: Unit.minute,
                          );

                          var hasTimeDifferenceWithNext = false;
                          if (nextMessage != null) {
                            hasTimeDifferenceWithNext = checkTimeDifference(
                              message.createdAt,
                              nextMessage.createdAt,
                            );
                          }

                          var hasTimeDifferenceWithPrevious = false;
                          if (previousMessage != null) {
                            hasTimeDifferenceWithPrevious = checkTimeDifference(
                              message.createdAt,
                              previousMessage.createdAt,
                            );
                          }

                          final isMineMessage = message.sender?.id == user.id;
                          final showSenderName = isGroupChat && !isMineMessage && (!isNextUserSame || hasTimeDifferenceWithNext);

                          final messageWidget = AutoScrollTag(
                            index: index,
                            key: ValueKey('scroll-${message.id}'),
                            controller: _autoScrollController,
                            highlightColor: AppColors.blue.withValues(
                              alpha: .2,
                            ),
                            child: MessageBubble(
                              isGroup: isGroupChat,
                              showSenderName: showSenderName,
                              participants: participants,
                              allMessages: messages,
                              isExpanded: _expandedMessageId == message.id,
                              onToggleExpand: () {
                                setState(() {
                                  _expandedMessageId =
                                      _expandedMessageId == message.id
                                          ? null
                                          : message.id;
                                });
                              },
                              onEditTap: settings.onEditTap,
                              onReplyTap: settings.onReplyTap,
                              onDeleteTap: settings.onDeleteTap,
                              onRepliedMessageTap: (repliedMessageId) =>
                                  _scrollToMessage(repliedMessageId, messages),
                              message: message,
                              onMessageTap:
                                  (
                                    details,
                                    messageId, {
                                    required isMine,
                                    required hasSharedPost,
                                  }) => settings.onMessageTap(
                                    details,
                                    messageId,
                                    context: context,
                                    isMine: isMine,
                                    hasSharedPost: hasSharedPost,
                                  ),
                              borderRadius: ({required isMine}) =>
                                  BorderRadius.only(
                                    topLeft: isMine
                                        ? const Radius.circular(22)
                                        : (isNextUserSame &&
                                              !hasTimeDifferenceWithNext)
                                        ? const Radius.circular(4)
                                        : const Radius.circular(22),
                                    topRight: !isMine
                                        ? const Radius.circular(22)
                                        : (isNextUserSame &&
                                              !hasTimeDifferenceWithNext)
                                        ? const Radius.circular(4)
                                        : const Radius.circular(22),
                                    bottomLeft: isMine
                                        ? const Radius.circular(22)
                                        : (isPreviousUserSame &&
                                              !hasTimeDifferenceWithPrevious)
                                        ? const Radius.circular(4)
                                        : Radius.zero,
                                    bottomRight: !isMine
                                        ? const Radius.circular(22)
                                        : (isPreviousUserSame &&
                                              !hasTimeDifferenceWithPrevious)
                                        ? const Radius.circular(4)
                                        : Radius.zero,
                                  ),
                            ),
                          );

                          final padding = isFirst
                              ? const EdgeInsets.only(bottom: AppSpacing.md)
                              : isLast
                              ? const EdgeInsets.only(top: AppSpacing.md)
                              : null;

                          return SwipeableMessage(
                            key: ValueKey(message.id),
                            onSwiped: (_) => settings.onReplyTap.call(message),
                            child: Padding(
                              padding: padding ?? EdgeInsets.zero,
                              child: messageWidget,
                            ),
                          );
                        },
                        separatorBuilder: (context, index) {
                          final isLast = messages.length == index + 1;
                          final message = messages[index];
                          final nextMessage = isLast
                              ? null
                              : messages[index + 1];
                          if (message.createdAt.day !=
                              nextMessage?.createdAt.day) {
                            return MessageDateTimeSeparator(
                              date: message.createdAt,
                            );
                          }
                          final isNextUserSame =
                              nextMessage != null &&
                              message.sender?.id == nextMessage.sender?.id;

                          var hasTimeDifference = false;

                          if (nextMessage != null) {
                            hasTimeDifference =
                                !Jiffy.parseFromDateTime(
                                  message.createdAt,
                                ).isSame(
                                  Jiffy.parseFromDateTime(
                                    nextMessage.createdAt,
                                  ),
                                  unit: Unit.minute,
                                );
                          }

                          if (isNextUserSame && !hasTimeDifference) {
                            return const Gap.v(AppSpacing.xxs);
                          }

                          return const Gap.v(AppSpacing.sm);
                        },
                      ),
                      SliverPadding(
                        padding: EdgeInsets.only(
                          top:
                              16 +
                              (context.isMobile
                                  ? MediaQuery.paddingOf(context).top
                                  : 0),
                        ),
                        sliver: SliverToBoxAdapter(
                          child: SizeTransition(
                            axisAlignment: 1,
                            sizeFactor: _animation,
                            child: Center(
                              child: Container(
                                alignment: Alignment.center,
                                height: 38,
                                width: 38,
                                child: const SizedBox(
                                  height: 26,
                                  width: 26,
                                  child: CircularProgressIndicator.adaptive(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
        ValueListenableBuilder<bool>(
          valueListenable: _showScrollToBottom,
          child: ScrollToBottomButton(
            scrollToBottom: () {
              widget.itemScrollController.scrollTo(
                index: 0,
                duration: 150.ms,
                curve: Curves.easeIn,
              );
              _showScrollToBottom.value = false;
            },
          ),
          builder: (context, show, child) {
            return Positioned(
              right: 0,
              bottom: 0,
              child: AnimatedScale(
                scale: show ? 1 : 0,
                curve: Curves.bounceInOut,
                duration: 150.ms,
                child: child,
              ),
            );
          },
        ),

        /// Unfortunately, chat floating date separator is not working anymore
        /// because I've swapped `ScrollablePositionList` to
        /// `SliverList.separated` in favor of `findChildIndexCallback` which
        /// is not available with `ScrollablePositionList` and it significantly
        /// boosts performance. However, it doesn't mean that we can't scroll
        /// to a specific message. We can still scroll to a specific message
        /// by using [scroll_to_index] package. It adds `AutoScrollController`
        /// and we can use it to scroll to a specific message and also
        /// has built in feature for highlighting the message.
        // Positioned(
        //   top: 0,
        //   left: 0,
        //   right: 0,
        //   child: ChatFloatingDateSeparator(
        //     reverse: false,
        //     messages: messages,
        //     itemCount: messages.length,
        //     itemPositionsListener: ValueNotifier([]),
        //   ),
        // ),
      ],
    );
  }
}

class ChatBackground extends StatelessWidget {
  const ChatBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: switch (context.isLight) {
        true => Assets.images.chatBackgroundLightOverlay.image(
          fit: BoxFit.cover,
        ),
        false => ShaderMask(
          shaderCallback: (bounds) {
            return const LinearGradient(
              begin: FractionalOffset.topCenter,
              end: FractionalOffset.bottomCenter,
              colors: AppColors.primaryBackgroundGradient,
              stops: [0, .33, .66, .99],
            ).createShader(bounds);
          },
          child: Assets.images.chatBackgroundDarkMask.image(fit: BoxFit.cover),
        ),
      },
    );
  }
}

class ChatAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ChatAppBar({
    required this.chatId,
    required this.participant,
    this.onCallPressed,
    super.key,
  });

  final String chatId;
  final User participant;
  final ValueChanged<String>? onCallPressed;

  @override
  Widget build(BuildContext context) {
    final isGroup = participant.id == chatId;
    return AppBar(
      centerTitle: false,
      leadingWidth: 36,
      title: ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(isGroup ? participant.displayFullName : participant.displayUsername),
        subtitle: Text(isGroup ? 'Trò chuyện nhóm' : context.l10n.onlineText),
        leading: isGroup
            ? CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFFbc1888),
                child: const Icon(Icons.group, color: Colors.white, size: 22),
              )
            : UserStoriesAvatar(
                resizeHeight: 156,
                author: participant,
                enableInactiveBorder: false,
                withAdaptiveBorder: false,
                radius: 22,
              ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.call),
          onPressed: () => onCallPressed?.call('voice'),
          tooltip: 'Gọi thoại',
        ),
        IconButton(
          icon: const Icon(Icons.videocam),
          onPressed: () => onCallPressed?.call('video'),
          tooltip: 'Gọi video',
        ),
        IconButton(
          icon: const Icon(Icons.info_outline),
          onPressed: () {
            if (isGroup) {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (pageContext) => MultiRepositoryProvider(
                    providers: [
                      RepositoryProvider.value(value: context.read<ChatsRepository>()),
                      RepositoryProvider.value(value: context.read<SearchRepository>()),
                    ],
                    child: GroupDetailsPage(
                      chatId: chatId,
                      groupName: participant.displayFullName,
                    ),
                  ),
                ),
              );
            } else {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (pageContext) => MultiRepositoryProvider(
                    providers: [
                      RepositoryProvider.value(value: context.read<ChatsRepository>()),
                      RepositoryProvider.value(value: context.read<UserRepository>()),
                    ],
                    child: ChatDetailsPage(
                      chatId: chatId,
                      participant: participant,
                    ),
                  ),
                ),
              );
            }
          },
        ),
      ],
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(AppSpacing.xxs),
        child: AppDivider(),
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(60);
}

class ScrollToBottomButton extends StatelessWidget {
  const ScrollToBottomButton({required this.scrollToBottom, super.key});

  final VoidCallback scrollToBottom;

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.small(
      shape: const CircleBorder(),
      onPressed: scrollToBottom,
      backgroundColor: context.customReversedAdaptiveColor(
        light: AppColors.white,
        dark: AppColors.emphasizeDarkGrey,
      ),
      child: const Icon(Icons.arrow_downward_rounded),
    );
  }
}

class TypingIndicator extends StatelessWidget {
  const TypingIndicator({required this.usernames, super.key});

  final List<String> usernames;

  @override
  Widget build(BuildContext context) {
    if (usernames.isEmpty) return const SizedBox.shrink();
    final namesText = usernames.join(', ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(
            width: 24,
            child: ThreeJumpingDots(),
          ),
          const Gap.h(AppSpacing.xs),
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
