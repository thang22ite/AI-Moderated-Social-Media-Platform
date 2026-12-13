import 'dart:io' show File;
import 'package:database_client/database_client.dart';
import 'package:flutter/foundation.dart';
import 'package:insta_blocks/insta_blocks.dart';
import 'package:shared/shared.dart';
import 'package:user_repository/user_repository.dart';

/// {@template chats_repository}
/// A repository that manages the chats data data flow.
/// {@endtemplate}
class ChatsRepository implements ChatsBaseRepository {
  /// {@macro chats_repository}
  const ChatsRepository({required DatabaseClient databaseClient})
    : _databaseClient = databaseClient;

  final DatabaseClient _databaseClient;

  @override
  String? get currentUserId => _databaseClient.currentUserId;

  /// Subscribed to the real-time messages changed via Go WebSocket Hub.
  ///
  /// Each time a specific message is changed, the callback is called with
  /// the payload.
  ///
  /// It allows to update the UI in real time, without rebuilding the whole
  /// list of messages.
  RealtimeChannel messagesUpdates({
    required String conversationId,
    required ValueSetter<
      ({Map<String, dynamic> newRecord, Map<String, dynamic> oldRecord})
    >
    callback,
  }) {
    return _databaseClient.onMessagesUpdates(
      conversationId: conversationId,
      callback: callback,
    );
  }

  @override
  Future<Message> getRepliedMessage({required String messageId}) =>
      _databaseClient.getRepliedMessage(messageId: messageId);

  @override
  Future<List<Message>> getMessages({
    required String chatId,
    required int limit,
    required int offset,
  }) =>
      _databaseClient.getMessages(chatId: chatId, limit: limit, offset: offset);

  @override
  Stream<List<ChatInbox>> chatsOf({required String userId}) =>
      _databaseClient.chatsOf(userId: userId);

  @override
  Stream<List<Message>> messagesOf({required String chatId}) =>
      _databaseClient.messagesOf(chatId: chatId);

  @override
  Future<String> createChat({
    required String userId,
    required String participantId,
  }) =>
      _databaseClient.createChat(userId: userId, participantId: participantId);

  @override
  Future<String> createGroupChat({
    required String userId,
    required List<String> participantIds,
    required String name,
  }) =>
      _databaseClient.createGroupChat(
        userId: userId,
        participantIds: participantIds,
        name: name,
      );

  @override
  Future<void> deleteChat({required String chatId, required String userId}) =>
      _databaseClient.deleteChat(chatId: chatId, userId: userId);

  @override
  Future<void> deleteMessage({required String messageId}) =>
      _databaseClient.deleteMessage(messageId: messageId);

  @override
  Future<void> readMessage({
    required String messageId,
  }) => _databaseClient.readMessage(messageId: messageId);

  @override
  Future<void> sendMessage({
    required String chatId,
    required User sender,
    required User receiver,
    required Message message,
    PostAuthor? postAuthor,
  }) => _databaseClient.sendMessage(
    chatId: chatId,
    sender: sender,
    receiver: receiver,
    message: message,
    postAuthor: postAuthor,
  );

  @override
  Future<void> editMessage({
    required Message oldMessage,
    required Message newMessage,
  }) => _databaseClient.editMessage(
    oldMessage: oldMessage,
    newMessage: newMessage,
  );

  @override
  Stream<List<User>> getGroupParticipants({required String chatId}) =>
      _databaseClient.getGroupParticipants(chatId: chatId);

  @override
  Future<void> addGroupParticipants({
    required String chatId,
    required List<String> userIds,
  }) =>
      _databaseClient.addGroupParticipants(chatId: chatId, userIds: userIds);

  @override
  Future<void> removeGroupParticipant({
    required String chatId,
    required String userId,
  }) =>
      _databaseClient.removeGroupParticipant(chatId: chatId, userId: userId);

  @override
  Future<void> updateGroupLeader({
    required String chatId,
    required String newLeaderId,
  }) =>
      _databaseClient.updateGroupLeader(chatId: chatId, newLeaderId: newLeaderId);

  @override
  Stream<String?> watchGroupLeaderId({required String chatId}) =>
      _databaseClient.watchGroupLeaderId(chatId: chatId);

  @override
  Future<void> updateNickname({
    required String chatId,
    required String userId,
    required String? nickname,
  }) =>
      _databaseClient.updateNickname(chatId: chatId, userId: userId, nickname: nickname);

  @override
  Future<void> updateGroupName({
    required String chatId,
    required String name,
  }) =>
      _databaseClient.updateGroupName(chatId: chatId, name: name);

  @override
  Future<void> updateGroupAvatar({
    required String chatId,
    required String? avatarUrl,
  }) =>
      _databaseClient.updateGroupAvatar(chatId: chatId, avatarUrl: avatarUrl);

  @override
  Future<List<Message>> searchMessages({
    required String chatId,
    required String query,
  }) =>
      _databaseClient.searchMessages(chatId: chatId, query: query);

  @override
  Future<List<Message>> getChatMedia({
    required String chatId,
    String? type,
  }) =>
      _databaseClient.getChatMedia(chatId: chatId, type: type);

  @override
  Future<void> addMessageReaction({
    required String messageId,
    required String userId,
    required String emoji,
  }) =>
      _databaseClient.addMessageReaction(
        messageId: messageId,
        userId: userId,
        emoji: emoji,
      );

  @override
  Future<void> removeMessageReaction({
    required String messageId,
    required String userId,
  }) =>
      _databaseClient.removeMessageReaction(
        messageId: messageId,
        userId: userId,
      );

  @override
  RealtimeChannel typingChannel({required String conversationId}) =>
      _databaseClient.typingChannel(conversationId: conversationId);

  @override
  RealtimeChannel callingChannel({required String conversationId}) =>
      _databaseClient.callingChannel(conversationId: conversationId);

  Future<String> uploadMedia(File file) => _databaseClient.uploadMedia(file);

  Future<String> uploadMediaBytes({
    required List<int> bytes,
    required String filename,
  }) => _databaseClient.uploadMediaBytes(bytes: bytes, filename: filename);
}