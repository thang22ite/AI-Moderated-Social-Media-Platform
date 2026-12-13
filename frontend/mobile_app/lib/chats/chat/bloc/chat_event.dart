part of 'chat_bloc.dart';

sealed class ChatEvent extends Equatable {
  const ChatEvent();

  @override
  List<Object> get props => [];
}

final class ChatMessageChanged extends ChatEvent {
  const ChatMessageChanged(this.payload);

  final ({Map<String, dynamic> newRecord, Map<String, dynamic> oldRecord})
  payload;
}

final class ChatMessagesFetchRequested extends ChatEvent {
  const ChatMessagesFetchRequested();
}

final class ChatSendMessageRequested extends ChatEvent {
  const ChatSendMessageRequested({
    required this.sender,
    required this.receiver,
    required this.message,
  });

  final User sender;
  final User receiver;
  final Message message;
}

final class ChatMessageDeleteRequested extends ChatEvent {
  const ChatMessageDeleteRequested(this.messageId);

  final String messageId;
}

final class ChatMessageSeen extends ChatEvent {
  const ChatMessageSeen(this.messageId);

  final String messageId;
}

final class ChatMessageEditRequested extends ChatEvent {
  const ChatMessageEditRequested({
    required this.newMessage,
    required this.oldMessage,
  });

  final Message oldMessage;
  final Message newMessage;

  @override
  List<Object> get props => [oldMessage, newMessage];
}

final class ChatParticipantsChanged extends ChatEvent {
  const ChatParticipantsChanged(this.participants);

  final List<User> participants;

  @override
  List<Object> get props => [participants];
}

final class ChatTypingUserChanged extends ChatEvent {
  const ChatTypingUserChanged({required this.userId, required this.isTyping});

  final String userId;
  final bool isTyping;

  @override
  List<Object> get props => [userId, isTyping];
}

final class ChatSendTypingStatusRequested extends ChatEvent {
  const ChatSendTypingStatusRequested({required this.isTyping});

  final bool isTyping;

  @override
  List<Object> get props => [isTyping];
}

final class ChatMessageReactionAdded extends ChatEvent {
  const ChatMessageReactionAdded({required this.messageId, required this.emoji});

  final String messageId;
  final String emoji;

  @override
  List<Object> get props => [messageId, emoji];
}

final class ChatMessageReactionRemoved extends ChatEvent {
  const ChatMessageReactionRemoved({required this.messageId});

  final String messageId;

  @override
  List<Object> get props => [messageId];
}
