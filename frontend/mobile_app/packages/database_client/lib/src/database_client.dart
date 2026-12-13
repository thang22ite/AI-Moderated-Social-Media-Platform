import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:insta_blocks/insta_blocks.dart';
import 'package:shared/shared.dart';
import 'package:user_repository/user_repository.dart';

import 'realtime_channel.dart';

/// User base repository.
abstract class UserBaseRepository {
  /// The id of the currently authenticated user.
  String? get currentUserId;

  /// Broadcasts the user profile identified by [id].
  Stream<User> profile({required String id});

  /// Updates currently authenticated database user's metadata.
  Future<void> updateUser({
    String? fullName,
    String? email,
    String? username,
    String? bio,
    String? avatarUrl,
    String? pushToken,
  });

  /// Follows to the user by provided [followToId]. [followerId] is the id
  /// of currently authenticated user.
  Future<void> follow({
    required String followToId,
    String? followerId,
  });

  /// Unfollow from user profile, identified by [unfollowId].
  Future<void> unfollow({required String unfollowId, String? unfollowerId});

  /// Removes follower from followers of current users.
  Future<void> removeFollower({required String id});

  /// Check if the user identified by [followerId] is followed to
  /// the user identified by [userId].
  Future<bool> isFollowed({
    required String userId,
    String? followerId,
  });

  /// Returns realtime stream of followings status of the user identified by
  /// [followerId] to the user identified by [userId].
  Stream<bool> followingStatus({
    required String userId,
    String? followerId,
  });

  /// Returns followings count of the user identified by [userId].
  Stream<int> followersCountOf({required String userId});

  /// Returns count of followings of the user identified by [userId].
  Stream<int> followingsCountOf({required String userId});

  /// Returns a list of followers of the user identified by [userId].
  Future<List<User>> getFollowers({String? userId});

  /// Returns a list of followings of the user identified by [userId].
  Future<List<User>> getFollowings({String? userId});

  /// Broadcasts a list of followers of the user identified by [userId].
  Stream<List<User>> followers({required String userId});

  /// Looks up into a database a returns users associated with the provided
  /// [query].
  Future<List<User>> searchUsers({
    required int limit,
    required int offset,
    required String? query,
    String? userId,
    String? excludeUserIds,
  });
}

/// Abstract base class for a posts repository.
abstract class PostsBaseRepository {
  /// Reads the associated post from the database by the [id].
  Future<Post?> getPostBy({required String id});

  /// Fetches the profiles of users who liked post, found by [postId].
  Future<List<User>> getPostLikers({
    required String postId,
    int limit = 30,
    int offset = 0,
  });

  /// Fetches the profiles of users who liked the post, identified by [postId]
  /// and who are in followings of the user identified by current user `id`.
  Future<List<User>> getPostLikersInFollowings({
    required String postId,
    int limit = 3,
    int offset = 0,
  });

  /// Likes the post by provided either post or comment [id].
  Future<void> like({
    required String id,
    bool post = true,
  });

  /// Returns a real-time stream of likes count of post by provided [id].
  Stream<int> likesOf({
    required String id,
    bool post = true,
  });

  /// Returns a real-time stream of whether the post by [id] is liked by user
  /// identified by [userId].
  Stream<bool> isLiked({
    required String id,
    String? userId,
    bool post = true,
  });

  /// Returns the page of posts with provided [offset] and [limit].
  Future<List<Post>> getPage({
    required int offset,
    required int limit,
    bool onlyReels = false,
  });

  /// Returns a paginated feed page along with server-computed `hasMore`.
  Future<({List<Post> items, bool hasMore})> getFeedPage({
    required int offset,
    required int limit,
    bool onlyReels = false,
  });

  /// Returns a reactive stream of all posts (for home feed).
  Stream<List<Post>> watchFeedPosts({
    int limit = 30,
    int offset = 0,
  });

  /// Toggles saving/bookmarking a post by [id].
  Future<bool> toggleSavePost({required String id});

  /// Fetches saved posts for current user.
  Future<List<Post>> getSavedPosts({int limit = 20, int offset = 0});

  /// Create a new post with provided details.
  Future<Post?> createPost({
    required String id,
    required String caption,
    required String media,
  });

  /// Deletes the post with provided [id].
  /// Returns the optional `id` of the deleted post.
  Future<String?> deletePost({required String id});

  /// Updates the post with provided [id] and optional parameters to update.
  Future<Post?> updatePost({required String id, String? caption});

  /// Searches for posts by keyword or hashtag.
  Future<List<Post>> searchPosts({
    required String query,
    int limit = 30,
    int offset = 0,
  });

  /// Returns the stream of real-time posts of the current user.
  Stream<List<Post>> postsOf({String? userId});

  /// Returns a stream of amount of posts of the user identified by [userId].
  Stream<int> postsAmountOf({required String userId});

  /// Returns a stream of amount of comments of the post identified by [postId].
  Stream<int> commentsAmountOf({required String postId});

  /// Returns a stream of comments of the post identified by [postId].
  Stream<List<Comment>> commentsOf({required String postId});

  /// Returns a stream of replied comments of the comment identified by
  /// [commentId].
  Stream<List<Comment>> repliedCommentsOf({required String commentId});

  /// Created a comment with provided details.
  Future<void> createComment({
    required String content,
    required String postId,
    required String userId,
    String? repliedToCommentId,
  });

  /// Delete the comment by associated [id].
  Future<void> deleteComment({required String id});

  /// Reports a post, comment, or user for moderator review.
  Future<void> createReport({
    required String reporterId,
    required String targetType,
    required String targetId,
    required String reason,
    String? description,
  });

  /// Shares the post with the user identified by [receiver].
  Future<void> sharePost({
    required String id,
    required User sender,
    required User receiver,
    required Message sharedPostMessage,
    Message? message,
    PostAuthor? postAuthor,
  });
}

/// Abstract base class for a chats repository.
abstract class ChatsBaseRepository {
  /// The id of the currently authenticated user.
  String? get currentUserId;

  /// Returns a stream of real-time chats of the user identified by [userId].
  Stream<List<ChatInbox>> chatsOf({required String userId});

  /// Returns a stream of real-time messages of the chat identified by [chatId].
  Stream<List<Message>> messagesOf({required String chatId});

  /// Fetches a list of messages of the chat identified by [chatId].
  Future<List<Message>> getMessages({
    required String chatId,
    required int limit,
    required int offset,
  });

  /// Fetches a message with provided [messageId].
  Future<Message> getRepliedMessage({required String messageId});

  /// Creates and send message with provided data.
  Future<void> sendMessage({
    required String chatId,
    required User sender,
    required User receiver,
    required Message message,
    PostAuthor? postAuthor,
  });

  /// Deletes the message with provided [messageId].
  Future<void> deleteMessage({required String messageId});

  /// Deletes the chat with provided [chatId] and participant from the chat,
  /// identified by [userId].
  Future<void> deleteChat({required String chatId, required String userId});

  /// Creates a new chat with provided [userId] and [participantId].
  Future<String> createChat({
    required String userId,
    required String participantId,
  });

  /// Creates a new group chat with provided [userId], [participantIds], and [name].
  Future<String> createGroupChat({
    required String userId,
    required List<String> participantIds,
    required String name,
  });

  /// Marks the message as read by [messageId].
  Future<void> readMessage({
    required String messageId,
  });

  /// Edits the message with provided [oldMessage] and [newMessage].
  Future<void> editMessage({
    required Message oldMessage,
    required Message newMessage,
  });

  /// Adds or updates a message reaction.
  Future<void> addMessageReaction({
    required String messageId,
    required String userId,
    required String emoji,
  });

  /// Removes a message reaction.
  Future<void> removeMessageReaction({
    required String messageId,
    required String userId,
  });

  /// Get the list of profiles for all participants in a group chat.
  Stream<List<User>> getGroupParticipants({required String chatId});

  /// Add new participants to a group chat.
  Future<void> addGroupParticipants({
    required String chatId,
    required List<String> userIds,
  });

  /// Remove a participant from a group chat.
  Future<void> removeGroupParticipant({
    required String chatId,
    required String userId,
  });

  /// Transfer leadership to another member.
  Future<void> updateGroupLeader({
    required String chatId,
    required String newLeaderId,
  });

  /// Watch group leader's user ID reactively.
  Stream<String?> watchGroupLeaderId({required String chatId});

  /// Update user nickname in a specific chat.
  Future<void> updateNickname({
    required String chatId,
    required String userId,
    required String? nickname,
  });

  /// Update group name.
  Future<void> updateGroupName({
    required String chatId,
    required String name,
  });

  /// Update group avatar (photo).
  Future<void> updateGroupAvatar({
    required String chatId,
    required String? avatarUrl,
  });

  /// Search for text messages in a specific chat.
  Future<List<Message>> searchMessages({
    required String chatId,
    required String query,
  });

  /// Get sent photos and videos in a specific chat.
  Future<List<Message>> getChatMedia({
    required String chatId,
    String? type,
  });

  /// Get typing realtime channel for the conversation.
  RealtimeChannel typingChannel({required String conversationId});

  /// Get calling realtime channel for the conversation.
  RealtimeChannel callingChannel({required String conversationId});
}

/// The abstract base class for a stories repository.
abstract class StoriesBaseRepository {
  const StoriesBaseRepository();

  /// Broadcasts the stream of the stories from the database.
  Stream<List<Story>> getStories({
    required String userId,
    bool includeAuthor = true,
  });

  /// Fetches stories grouped and ordered by the backend (current user, unseen, seen).
  Future<List<({User user, List<Story> stories, bool isMe, bool hasUnseen})>>
      getGroupedStories();

  /// Broadcasts expired (archived) stories for [userId].
  Stream<List<Story>> getArchivedStories({
    required String userId,
  });

  /// Creates the [Story] with the provided data.
  Future<void> createStory({
    required User author,
    required StoryContentType contentType,
    required String contentUrl,
    String? id,
    int? duration,
  });

  /// Deletes the [Story] identified by [id].
  Future<void> deleteStory({required String id});

  /// Uploads the story media into storage.
  Future<String> uploadStoryMedia({
    required String storyId,
    required File imageFile,
    required Uint8List imageBytes,
  });

  /// Records story view on the backend.
  Future<void> recordStoryView({required String storyId});
}

/// Represents a client that interacts with various repositories via Go Backend.
abstract class DatabaseClient
    implements
        UserBaseRepository,
        PostsBaseRepository,
        ChatsBaseRepository,
        StoriesBaseRepository {
  const DatabaseClient();

  RealtimeChannel onMessagesUpdates({
    required String conversationId,
    required ValueSetter<
      ({Map<String, dynamic> newRecord, Map<String, dynamic> oldRecord})
    >
    callback,
  });

  Future<String> uploadMedia(File file);
  Future<String> uploadMediaBytes({required List<int> bytes, required String filename});

  /// Suggested users computed by the backend.
  Future<List<User>> getSuggestedUsers({int limit = 15, int offset = 0});

  /// Recommended posts computed by the backend.
  Future<List<Post>> getRecommendedPosts({int limit = 20, int offset = 0});

  /// In-app Notifications
  Future<Map<String, dynamic>> getNotifications({int limit = 20, int offset = 0});
  Future<int> getUnreadNotificationsCount();
  Future<void> markNotificationAsRead(String id);
  Future<void> markAllNotificationsAsRead();

  @override
  RealtimeChannel typingChannel({required String conversationId});

  @override
  RealtimeChannel callingChannel({required String conversationId});
}
