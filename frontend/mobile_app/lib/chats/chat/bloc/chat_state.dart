part of 'chat_bloc.dart';

enum ChatStatus { initial, loading, success, failure }

class ChatState extends Equatable {
  const ChatState({
    required this.status,
    required this.messages,
    required this.hasMore,
    this.participants = const [],
    this.typingUserIds = const [],
  });

  const ChatState.initial()
    : this(
        status: ChatStatus.initial,
        messages: const [],
        hasMore: true,
        participants: const [],
        typingUserIds: const [],
      );

  final ChatStatus status;
  final bool hasMore;
  final List<Message> messages;

  final List<User> participants;

  final List<String> typingUserIds;

  @override
  List<Object> get props => [status, messages, hasMore, participants, typingUserIds];

  ChatState copyWith({
    ChatStatus? status,
    List<Message>? messages,
    bool? hasMore,
    List<User>? participants,
    List<String>? typingUserIds,
  }) {
    return ChatState(
      status: status ?? this.status,
      messages: messages ?? this.messages,
      hasMore: hasMore ?? this.hasMore,
      participants: participants ?? this.participants,
      typingUserIds: typingUserIds ?? this.typingUserIds,
    );
  }
}
