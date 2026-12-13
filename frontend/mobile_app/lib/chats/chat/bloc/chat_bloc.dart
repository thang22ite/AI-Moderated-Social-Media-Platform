import 'dart:async';

import 'package:chats_repository/chats_repository.dart';
import 'package:database_client/database_client.dart' show RealtimeChannel;
import 'package:equatable/equatable.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:shared/shared.dart';
import 'package:user_repository/user_repository.dart';

part 'chat_event.dart';
part 'chat_state.dart';

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  ChatBloc({required String chatId, required ChatsRepository chatsRepository})
    : _chatId = chatId,
      _chatsRepository = chatsRepository,
      super(const ChatState.initial()) {
    on<ChatMessageChanged>(_onMessageChanged);
    on<ChatMessagesFetchRequested>(_onMessagesFetchRequested);
    on<ChatSendMessageRequested>(_onSendMessageRequested);
    on<ChatMessageDeleteRequested>(_onMessageDeleteRequested);
    on<ChatMessageSeen>(_onMessageSeen);
    on<ChatMessageEditRequested>(_onChatMessageEditRequested);
    on<ChatParticipantsChanged>(_onParticipantsChanged);
    on<ChatTypingUserChanged>(_onTypingUserChanged);
    on<ChatSendTypingStatusRequested>(_onSendTypingStatusRequested);
    on<ChatMessageReactionAdded>(_onMessageReactionAdded);
    on<ChatMessageReactionRemoved>(_onMessageReactionRemoved);

    _messagesRealtimeChannel = _chatsRepository.messagesUpdates(
      conversationId: _chatId,
      callback: _onMessageUpdated,
    );

    _participantsSubscription = _chatsRepository
        .getGroupParticipants(chatId: _chatId)
        .listen((users) => add(ChatParticipantsChanged(users)));

    _typingRealtimeChannel = _chatsRepository.typingChannel(conversationId: _chatId);
    _typingRealtimeChannel?.onBroadcast(
      event: 'typing',
      callback: (payload) {
        if (isClosed) return;
        final userId = payload['userId'] as String?;
        final isTyping = payload['isTyping'] as bool?;
        if (userId != null && isTyping != null) {
          add(ChatTypingUserChanged(userId: userId, isTyping: isTyping));
        }
      },
    );
    _typingRealtimeChannel?.subscribe();
  }

  RealtimeChannel? _messagesRealtimeChannel;
  RealtimeChannel? _typingRealtimeChannel;
  StreamSubscription<List<User>>? _participantsSubscription;

  void _onMessageUpdated(
    ({Map<String, dynamic> newRecord, Map<String, dynamic> oldRecord}) payload,
  ) => isClosed ? null : add(ChatMessageChanged(payload));

  final String _chatId;
  final ChatsRepository _chatsRepository;

  final _pageSize = 10;
  int _currentPage = 0;
  int _shiftOffset = 0;

  Future<List<Message>> _onData({
    required ({Map<String, dynamic> newRecord, Map<String, dynamic> oldRecord})
    payload,
  }) async {
    final messages = [...state.messages];
    final data = payload.newRecord;
    final oldRecord = payload.oldRecord;
    assert(
      data.isNotEmpty || oldRecord.isNotEmpty,
      'Both data and oldRecord cannot be empty',
    );
    if (data.isEmpty && oldRecord.isNotEmpty) {
      final index = messages.indexWhere((msg) => msg.id == oldRecord['id']);
      if (index == -1) return messages;

      // Store the message before removing it to check for reply relationships
      final removedMessage = messages[index];
      messages.removeAt(index);
      _shiftOffset--;

      try {
        final hasReplyMessage = removedMessage.replyMessageId != null;
        if (hasReplyMessage) {
          final messageReplyId = removedMessage.replyMessageId;
          final replyMessages = messages
              .where((msg) => msg.id == messageReplyId)
              .toList();
          for (final message in replyMessages) {
            final messageIndex = messages.indexWhere(
              (msg) => msg.id == message.id,
            );
            if (messageIndex != -1) {
              messages[messageIndex] = messages[messageIndex].copyWith(
                repliedMessage: Message.empty,
                replyMessageId: '',
              );
            }
          }
        }
      } catch (_) {
        /// Safe to ignore error here. It can be thrown only if the message by
        /// [messageReplyId] is not found.
      }
      return messages;
    }
    final message = Message.fromRow(data);
    final index = messages.indexWhere((msg) => msg.id == message.id);
    if (index != -1) {
      messages[index] = message;
    } else {
      messages.insert(0, message);
      _shiftOffset++;
    }
    return messages;
  }

  Future<void> _onMessageChanged(
    ChatMessageChanged event,
    Emitter<ChatState> emit,
  ) async {
    final messages = await _onData(payload: event.payload);
    emit(state.copyWith(messages: messages));
  }

  Future<void> _onMessagesFetchRequested(
    ChatMessagesFetchRequested event,
    Emitter<ChatState> emit,
  ) async {
    try {
      if (!state.hasMore) return;
      // final from = _pageSize * _currentPage;
      // final to = ((_currentPage * _pageSize) + _pageSize) - from + 1;
      final data = await _chatsRepository.getMessages(
        chatId: _chatId,
        limit: _pageSize,
        offset: (_pageSize * _currentPage) + _shiftOffset,
      );

      _currentPage++;

      emit(
        state.copyWith(
          hasMore: data.length >= _pageSize,
          messages: [...state.messages, ...data],
          status: ChatStatus.success,
        ),
      );
    } catch (error, stackTrace) {
      addError(error, stackTrace);
    }
  }

  Future<void> _onSendMessageRequested(
    ChatSendMessageRequested event,
    Emitter<ChatState> emit,
  ) async {
    try {
      await _chatsRepository.sendMessage(
        chatId: _chatId,
        sender: event.sender,
        receiver: event.receiver,
        message: event.message,
      );
      emit(state.copyWith(status: ChatStatus.success));
    } catch (error, stackTrace) {
      addError(error, stackTrace);
      emit(state.copyWith(status: ChatStatus.failure));
    }
  }

  Future<void> _onMessageDeleteRequested(
    ChatMessageDeleteRequested event,
    Emitter<ChatState> emit,
  ) async {
    try {
      await _chatsRepository.deleteMessage(messageId: event.messageId);
      emit(state.copyWith(status: ChatStatus.success));
    } catch (error, stackTrace) {
      addError(error, stackTrace);
      emit(state.copyWith(status: ChatStatus.failure));
    }
  }

  Future<void> _onMessageSeen(
    ChatMessageSeen event,
    Emitter<ChatState> emit,
  ) async {
    try {
      await _chatsRepository.readMessage(messageId: event.messageId);
      emit(state.copyWith(status: ChatStatus.success));
    } catch (error, stackTrace) {
      addError(error, stackTrace);
      emit(state.copyWith(status: ChatStatus.failure));
    }
  }

  Future<void> _onChatMessageEditRequested(
    ChatMessageEditRequested event,
    Emitter<ChatState> emit,
  ) async {
    try {
      await _chatsRepository.editMessage(
        oldMessage: event.oldMessage,
        newMessage: event.newMessage,
      );
      emit(state.copyWith(status: ChatStatus.success));
    } catch (error, stackTrace) {
      addError(error, stackTrace);
      emit(state.copyWith(status: ChatStatus.failure));
    }
  }

  void _onParticipantsChanged(
    ChatParticipantsChanged event,
    Emitter<ChatState> emit,
  ) {
    emit(state.copyWith(participants: event.participants));
  }

  void _onTypingUserChanged(
    ChatTypingUserChanged event,
    Emitter<ChatState> emit,
  ) {
    if (event.userId == _chatsRepository.currentUserId) return;
    final typingUserIds = [...state.typingUserIds];
    if (event.isTyping) {
      if (!typingUserIds.contains(event.userId)) {
        typingUserIds.add(event.userId);
      }
    } else {
      typingUserIds.remove(event.userId);
    }
    emit(state.copyWith(typingUserIds: typingUserIds));
  }

  Future<void> _onSendTypingStatusRequested(
    ChatSendTypingStatusRequested event,
    Emitter<ChatState> emit,
  ) async {
    try {
      final currentUserId = _chatsRepository.currentUserId;
      if (currentUserId == null) return;
      _typingRealtimeChannel?.sendBroadcast(
        event: 'typing',
        payload: {
          'userId': currentUserId,
          'isTyping': event.isTyping,
        },
      );
    } catch (_) {}
  }

  Future<void> _onMessageReactionAdded(
    ChatMessageReactionAdded event,
    Emitter<ChatState> emit,
  ) async {
    try {
      final currentUserId = _chatsRepository.currentUserId;
      if (currentUserId == null) return;
      await _chatsRepository.addMessageReaction(
        messageId: event.messageId,
        userId: currentUserId,
        emoji: event.emoji,
      );
    } catch (_) {}
  }

  Future<void> _onMessageReactionRemoved(
    ChatMessageReactionRemoved event,
    Emitter<ChatState> emit,
  ) async {
    try {
      final currentUserId = _chatsRepository.currentUserId;
      if (currentUserId == null) return;
      await _chatsRepository.removeMessageReaction(
        messageId: event.messageId,
        userId: currentUserId,
      );
    } catch (_) {}
  }

  @override
  Future<void> close() {
    _messagesRealtimeChannel?.unsubscribe();
    _typingRealtimeChannel?.unsubscribe();
    _participantsSubscription?.cancel();
    return super.close();
  }
}
