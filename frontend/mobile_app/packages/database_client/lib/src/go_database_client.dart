import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:api_repository/api_repository.dart';
import 'package:database_client/database_client.dart';
import 'package:database_client/src/realtime_channel.dart';
import 'package:flutter/foundation.dart';
import 'package:insta_blocks/insta_blocks.dart';
import 'package:shared/shared.dart';
import 'package:user_repository/user_repository.dart';

/// DatabaseClient implementation powered by Go Microservices Gateway (:8000).
class GoDatabaseClient extends DatabaseClient {
  GoDatabaseClient({
    required GoApiClient goApiClient,
  }) : _apiClient = goApiClient {
    _initWebSocketListener();
  }

  final GoApiClient _apiClient;

  void _initWebSocketListener() {
    _apiClient.webSocketStream.listen((event) async {
      try {
        final eventType = event['event'] as String?;
        if (eventType == 'new_message' && event['message'] is Map<String, dynamic>) {
          final msgMap = event['message'] as Map<String, dynamic>;
          final convoId = msgMap['conversation_id'] as String? ?? '';
          final msgId = msgMap['id'] as String? ?? '';
          if (convoId.isNotEmpty && msgId.isNotEmpty) {
            final mapped = _mapMessage(convoId, msgMap);
            var msg = mapped;
            if (mapped.sharedPostId?.isNotEmpty ?? false) {
              final deleted = _trackShareDeletes();
              try {
                msg = (await _hydrateSharedPosts([mapped])).single;
                if (deleted.contains((convoId, msgId))) return;
              } finally {
                _pendingShareDeletes.remove(deleted);
              }
            }
            _cacheReceivedMessage(convoId, msg);
            final callbacks = _messageUpdateCallbacks[convoId];
            if (callbacks != null) {
              for (final cb in List.of(callbacks)) {
                cb((newRecord: msgMap, oldRecord: {}));
              }
            }
            _updateChatsCacheLastMessage(
              convoId,
              (msg.sharedPostId != null && msg.sharedPostId!.isNotEmpty)
                  ? 'Đã chia sẻ một bài viết'
                  : msg.message,
            );
          }
        } else if (eventType == 'message_deleted') {
          final convoId = event['conversation_id'] as String? ?? '';
          final msgId = event['message_id'] as String? ?? '';
          if (convoId.isNotEmpty && msgId.isNotEmpty) {
            for (final deleted in _pendingShareDeletes) {
              deleted.add((convoId, msgId));
            }
            _historyChanges[convoId]?[msgId] = null;
            final cached = _chatMessagesCache[convoId];
            if (cached != null) {
              final updated = cached.where((m) => m.id != msgId).toList();
              _chatMessagesCache[convoId] = updated;
              _chatMessagesControllers[convoId]?.add(updated);
            }
          }
        } else if (eventType == 'message_updated' && event['message'] is Map<String, dynamic>) {
          final msgMap = event['message'] as Map<String, dynamic>;
          final convoId = msgMap['conversation_id'] as String? ?? '';
          final msgId = msgMap['id'] as String? ?? '';
          if (convoId.isNotEmpty && msgId.isNotEmpty) {
            final updatedMsg = _mapMessage(convoId, msgMap);
            _historyChanges[convoId]?[msgId] = updatedMsg;
            final cached = _chatMessagesCache[convoId];
            if (cached != null) {
              final updated = cached.map((m) => m.id == msgId ? updatedMsg : m).toList();
              _chatMessagesCache[convoId] = updated;
              _chatMessagesControllers[convoId]?.add(updated);
            }
          }
        } else if (eventType == 'user_typing') {
          final convoId = event['conversation_id'] as String? ?? '';
          final userId = event['user_id'] as String? ?? '';
          final isTyping = event['is_typing'] as bool? ?? false;
          final channels = _activeChannels[convoId];
          if (channels != null) {
            for (final ch in List.of(channels)) {
              ch.dispatchIncoming('typing', {
                'user_id': userId,
                'userId': userId,
                'is_typing': isTyping,
                'isTyping': isTyping,
                'typing': isTyping,
              });
            }
          }
        } else if (eventType == 'call_signal') {
          final convoId = event['conversation_id'] as String? ?? '';
          final signalEvent = event['signal_event'] as String? ?? 'call';
          final payload =
              (event['payload'] as Map<String, dynamic>?) ?? <String, dynamic>{};
          final senderId = event['sender_id'] as String? ?? '';
          final channels = _activeChannels[convoId];
          if (channels != null) {
            for (final ch in List.of(channels)) {
              if (ch.topic == 'calling:$convoId') {
                ch.dispatchIncoming(signalEvent, {
                  ...payload,
                  if (senderId.isNotEmpty) 'sender_id': senderId,
                });
              }
            }
          }
        }
      } catch (_) {}
    });
  }

  final Map<String, StreamController<int>> _likesCountControllers = {};
  final Map<String, StreamController<bool>> _isLikedControllers = {};
  final Map<String, int> _likesCountCache = {};
  final Map<String, bool> _isLikedCache = {};

  final Map<String, StreamController<int>> _commentsCountControllers = {};
  final Map<String, int> _commentsCountCache = {};

  final Map<String, StreamController<List<Comment>>> _commentsControllers = {};
  final Map<String, List<Comment>> _commentsCache = {};

  final Map<String, StreamController<bool>> _followingStatusControllers = {};
  final Map<String, StreamController<int>> _followersCountControllers = {};
  final Map<String, StreamController<int>> _followingsCountControllers = {};
  final Map<String, StreamController<User>> _profileControllers = {};

  final Map<String, StreamController<List<Story>>> _storiesControllers = {};
  final Map<String, List<Story>> _storiesCache = {};
  final Map<String, PostBlock> _sharedPostsCache = {};

  final Map<String, StreamController<List<Message>>> _chatMessagesControllers = {};
  final Map<String, List<Message>> _chatMessagesCache = {};
  // Each pending HTTP share or WS preview only needs deletes since it began.
  final _pendingShareDeletes = <Set<(String, String)>>{};

  Set<(String, String)> _trackShareDeletes() {
    final deleted = <(String, String)>{};
    _pendingShareDeletes.add(deleted);
    return deleted;
  }
  final Map<String, Future<void>> _historyLoads = {};
  // Changes received while the HTTP page is in flight; null means deleted.
  final Map<String, Map<String, Message?>> _historyChanges = {};
  final StreamController<List<ChatInbox>> _chatsController =
      StreamController<List<ChatInbox>>.broadcast();
  List<ChatInbox>? _chatsCache;
  final Map<String, List<ValueSetter<({Map<String, dynamic> newRecord, Map<String, dynamic> oldRecord})>>>
      _messageUpdateCallbacks = {};
  final Map<String, List<RealtimeChannel>> _activeChannels = {};

  final Map<String, ({DateTime time, Map<String, dynamic> data})> _profileCache = {};

  Future<Map<String, dynamic>> _fetchProfileCached(String userId) async {
    final cached = _profileCache[userId];
    if (cached != null && DateTime.now().difference(cached.time).inSeconds < 5) {
      return cached.data;
    }
    final res = await _apiClient.getProfile(userId);
    _profileCache[userId] = (time: DateTime.now(), data: res);
    return res;
  }

  // ─── REALTIME CHANNELS ────────────────────────────────────────────────────

  @override
  RealtimeChannel typingChannel({required String conversationId}) {
    final channel = RealtimeChannel(
      topic: 'typing:$conversationId',
      onBroadcastSent: (event, payload) {
        final isTyping =
            payload['is_typing'] == true ||
            payload['typing'] == true ||
            payload['isTyping'] == true;
        _apiClient.sendTypingStatus(conversationId, isTyping);
      },
      onUnsubscribe: () {
        _activeChannels[conversationId]?.removeWhere((c) => c.topic == 'typing:$conversationId');
      },
    );
    _activeChannels.putIfAbsent(conversationId, () => []).add(channel);
    return channel;
  }

  @override
  RealtimeChannel callingChannel({required String conversationId}) {
    final channel = RealtimeChannel(
      topic: 'calling:$conversationId',
      onBroadcastSent: (event, payload) {
        _apiClient.sendCallSignal(conversationId, event, payload);
      },
      onUnsubscribe: () {
        _activeChannels[conversationId]?.removeWhere((c) => c.topic == 'calling:$conversationId');
      },
    );
    _activeChannels.putIfAbsent(conversationId, () => []).add(channel);
    return channel;
  }

  @override
  RealtimeChannel onMessagesUpdates({
    required String conversationId,
    required ValueSetter<
      ({Map<String, dynamic> newRecord, Map<String, dynamic> oldRecord})
    >
    callback,
  }) {
    _messageUpdateCallbacks.putIfAbsent(conversationId, () => []).add(callback);
    return RealtimeChannel(
      topic: 'messages:$conversationId',
      onUnsubscribe: () {
        _messageUpdateCallbacks[conversationId]?.remove(callback);
      },
    );
  }

  // ─── USER BASE REPOSITORY ──────────────────────────────────────────────────

  @override
  String? get currentUserId => _apiClient.currentUserId;

  User _profileMapToUser(Map<String, dynamic> res, String fallbackId) {
    final p = res['profile'] as Map<String, dynamic>? ?? res;
    return User(
      id: p['id'] as String? ?? fallbackId,
      email: p['email'] as String?,
      username: p['username'] as String? ?? 'user',
      fullName: p['full_name'] as String?,
      bio: p['bio'] as String?,
      avatarUrl: _resolveNullableUrl(p['avatar_url'] as String?),
    );
  }

  @override
  Stream<User> profile({required String id}) async* {
    try {
      final res = await _fetchProfileCached(id);
      yield _profileMapToUser(res, id);
    } catch (_) {
      yield User(id: id, username: 'user_$id');
    }
    final controller = _profileControllers.putIfAbsent(
      id,
      () => StreamController<User>.broadcast(),
    );
    yield* controller.stream;
  }

  @override
  Future<void> updateUser({
    String? fullName,
    String? email,
    String? username,
    String? bio,
    String? avatarUrl,
    String? pushToken,
  }) async {
    String? resolvedAvatarUrl = avatarUrl;
    if (avatarUrl != null &&
        avatarUrl.isNotEmpty &&
        !avatarUrl.startsWith('http://') &&
        !avatarUrl.startsWith('https://') &&
        !avatarUrl.startsWith('/media/')) {
      final file = File(avatarUrl);
      if (await file.exists()) {
        resolvedAvatarUrl = await _apiClient.uploadMedia(file);
      }
    }
    _profileCache.clear();
    final res = await _apiClient.updateProfile(
      username: username,
      fullName: fullName,
      bio: bio,
      avatarUrl: resolvedAvatarUrl,
      pushToken: pushToken,
    );
    final updatedUser = _profileMapToUser(res, currentUserId ?? '');
    if (updatedUser.id.isNotEmpty) {
      _profileControllers[updatedUser.id]?.add(updatedUser);
    }
    _profileControllers['me']?.add(updatedUser);
  }

  @override
  Future<void> follow({required String followToId, String? followerId}) async {
    _profileCache.remove(followToId);
    final effectiveFollowerId = followerId ?? currentUserId;
    if (effectiveFollowerId != null) _profileCache.remove(effectiveFollowerId);
    final isFollowing = await _apiClient.followToggle(followToId);
    _followingStatusControllers[followToId]?.add(isFollowing);
    try {
      final targetProfile = await _fetchProfileCached(followToId);
      final followersCount = (targetProfile['followers_count'] as num?)?.toInt();
      if (followersCount != null) {
        _followersCountControllers[followToId]?.add(followersCount);
      }
      if (effectiveFollowerId != null) {
        final myProfile = await _fetchProfileCached(effectiveFollowerId);
        final followingCount = (myProfile['following_count'] as num?)?.toInt();
        if (followingCount != null) {
          _followingsCountControllers[effectiveFollowerId]?.add(followingCount);
        }
      }
    } catch (_) {}
  }

  @override
  Future<void> unfollow({
    required String unfollowId,
    String? unfollowerId,
  }) async {
    await follow(followToId: unfollowId, followerId: unfollowerId);
  }

  @override
  Future<void> removeFollower({required String id}) async {
    _profileCache.remove(id);
    await _apiClient.removeFollower(id);
  }

  @override
  Future<bool> isFollowed({
    required String userId,
    String? followerId,
  }) async {
    try {
      final res = await _fetchProfileCached(userId);
      return res['is_following'] as bool? ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Stream<bool> followingStatus({
    required String userId,
    String? followerId,
  }) async* {
    yield await isFollowed(userId: userId);
    final controller = _followingStatusControllers.putIfAbsent(
      userId,
      () => StreamController<bool>.broadcast(),
    );
    yield* controller.stream;
  }

  @override
  Stream<int> followersCountOf({required String userId}) async* {
    try {
      final res = await _fetchProfileCached(userId);
      yield (res['followers_count'] as num?)?.toInt() ?? 0;
    } catch (_) {
      yield 0;
    }
    final controller = _followersCountControllers.putIfAbsent(
      userId,
      () => StreamController<int>.broadcast(),
    );
    yield* controller.stream;
  }

  @override
  Stream<int> followingsCountOf({required String userId}) async* {
    try {
      final res = await _fetchProfileCached(userId);
      yield (res['following_count'] as num?)?.toInt() ?? 0;
    } catch (_) {
      yield 0;
    }
    final controller = _followingsCountControllers.putIfAbsent(
      userId,
      () => StreamController<int>.broadcast(),
    );
    yield* controller.stream;
  }

  @override
  Future<List<User>> getFollowers({String? userId}) async {
    if (userId == null) return [];
    try {
      final items = await _apiClient.getFollowers(userId);
      return items.map((item) {
        final map = item as Map<String, dynamic>;
        return _mapUser(map);
      }).toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<List<User>> getFollowings({String? userId}) async {
    final effectiveUserId =
        (userId == null || userId.isEmpty) ? _apiClient.currentUserId : userId;
    if (effectiveUserId == null || effectiveUserId.isEmpty) return [];
    try {
      final items = await _apiClient.getFollowing(effectiveUserId);
      return items.map((item) {
        final map = item as Map<String, dynamic>;
        return _mapUser(map);
      }).toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<List<User>> getSuggestedUsers({int limit = 15, int offset = 0}) async {
    try {
      final items = await _apiClient.getSuggestedUsers(limit: limit, offset: offset);
      return items.map((item) {
        final map = item as Map<String, dynamic>;
        return _mapUser(map);
      }).toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<List<Post>> getRecommendedPosts({int limit = 20, int offset = 0}) async {
    try {
      final items = await _apiClient.getRecommendedPosts(limit: limit, offset: offset);
      return _mapPosts(items);
    } catch (_) {
      return [];
    }
  }

  @override
  Stream<List<User>> followers({required String userId}) async* {
    yield await getFollowers(userId: userId);
  }

  @override
  Future<List<User>> searchUsers({
    required int limit,
    required int offset,
    required String? query,
    String? userId,
    String? excludeUserIds,
  }) async {
    try {
      final q = (query ?? '').trim();
      final items = await _apiClient.searchUsers(
        q,
        limit: limit,
        offset: offset,
        excludeUserIds: excludeUserIds,
      );
      return items.map((item) => _mapUser(item as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  // ─── POSTS BASE REPOSITORY ────────────────────────────────────────────────

  @override
  Future<Post?> getPostBy({required String id}) async {
    try {
      final res = await _apiClient.getPost(id);
      final posts = _mapPosts([res]);
      return posts.isNotEmpty ? posts.first : null;
    } catch (_) {
      return null;
    }
  }

  List<User> _mapUsers(List<dynamic> items) {
    return items.map((item) {
      if (item is Map<String, dynamic>) {
        return _mapUser(item);
      }
      return User(id: item.toString());
    }).toList();
  }

  @override
  Future<List<User>> getPostLikers({
    required String postId,
    int limit = 30,
    int offset = 0,
  }) async {
    try {
      final items = await _apiClient.getPostLikers(postId, limit: limit, offset: offset);
      return _mapUsers(items);
    } catch (_) {
      return [];
    }
  }

  @override
  Future<List<User>> getPostLikersInFollowings({
    required String postId,
    int limit = 3,
    int offset = 0,
  }) async {
    try {
      final items = await _apiClient.getPostLikersInFollowings(postId, limit: limit, offset: offset);
      return _mapUsers(items);
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> like({required String id, bool post = true}) async {
    final currentlyLiked = _isLikedCache[id] ?? false;
    final currentCount = _likesCountCache[id] ?? 0;

    // Optimistic UI update
    final newLiked = !currentlyLiked;
    final newCount = newLiked ? (currentCount + 1) : (currentCount > 0 ? currentCount - 1 : 0);
    _isLikedCache[id] = newLiked;
    _likesCountCache[id] = newCount;
    _isLikedControllers[id]?.add(newLiked);
    _likesCountControllers[id]?.add(newCount);

    try {
      final result = await _apiClient.toggleLike(id);
      if (result.isLiked != newLiked) {
        _isLikedCache[id] = result.isLiked;
        _isLikedControllers[id]?.add(result.isLiked);
      }
      if (result.likesCount != null && result.likesCount != newCount) {
        _likesCountCache[id] = result.likesCount!;
        _likesCountControllers[id]?.add(result.likesCount!);
      }
    } catch (_) {
      // Rollback on error
      _isLikedCache[id] = currentlyLiked;
      _likesCountCache[id] = currentCount;
      _isLikedControllers[id]?.add(currentlyLiked);
      _likesCountControllers[id]?.add(currentCount);
    }
  }

  @override
  Stream<int> likesOf({required String id, bool post = true}) async* {
    if (!_likesCountCache.containsKey(id)) {
      try {
        final res = await _apiClient.getPost(id);
        _mapPosts([res]);
      } catch (_) {}
    }
    yield _likesCountCache[id] ?? 0;
    final controller = _likesCountControllers.putIfAbsent(
      id,
      () => StreamController<int>.broadcast(),
    );
    yield* controller.stream;
  }

  @override
  Stream<bool> isLiked({
    required String id,
    String? userId,
    bool post = true,
  }) async* {
    if (!_isLikedCache.containsKey(id)) {
      try {
        final res = await _apiClient.getPost(id);
        _mapPosts([res]);
      } catch (_) {}
    }
    yield _isLikedCache[id] ?? false;
    final controller = _isLikedControllers.putIfAbsent(
      id,
      () => StreamController<bool>.broadcast(),
    );
    yield* controller.stream;
  }

  @override
  Future<List<Post>> getPage({
    required int offset,
    required int limit,
    bool onlyReels = false,
  }) async {
    final page = await getFeedPage(offset: offset, limit: limit, onlyReels: onlyReels);
    return page.items;
  }

  @override
  Future<({List<Post> items, bool hasMore})> getFeedPage({
    required int offset,
    required int limit,
    bool onlyReels = false,
  }) async {
    final page = await _apiClient.getFeedPage(
      limit: limit,
      offset: offset,
      onlyReels: onlyReels,
    );
    return (items: _mapPosts(page.items), hasMore: page.hasMore);
  }

  @override
  Stream<List<Post>> watchFeedPosts({int limit = 30, int offset = 0}) async* {
    yield await getPage(offset: offset, limit: limit);
  }

  @override
  Stream<List<Post>> postsOf({String? userId}) async* {
    if (userId == null) {
      yield [];
      return;
    }
    try {
      final items = await _apiClient.getUserPosts(userId);
      yield _mapPosts(items);
    } catch (_) {
      yield [];
    }
  }

  @override
  Stream<int> postsAmountOf({required String userId}) async* {
    try {
      final res = await _fetchProfileCached(userId);
      yield (res['posts_count'] as num?)?.toInt() ?? 0;
    } catch (_) {
      yield 0;
    }
  }

  @override
  Stream<int> commentsAmountOf({required String postId}) async* {
    if (!_commentsCountCache.containsKey(postId)) {
      try {
        final res = await _apiClient.getPost(postId);
        _mapPosts([res]);
      } catch (_) {}
    }
    yield _commentsCountCache[postId] ?? 0;
    final controller = _commentsCountControllers.putIfAbsent(
      postId,
      () => StreamController<int>.broadcast(),
    );
    yield* controller.stream;
  }

  @override
  Future<bool> toggleSavePost({required String id}) async {
    try {
      return await _apiClient.toggleSavePost(id);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<Post>> getSavedPosts({int limit = 20, int offset = 0}) async {
    try {
      final items = await _apiClient.getSavedPosts(limit: limit, offset: offset);
      return _mapPosts(items);
    } catch (_) {
      return [];
    }
  }

  @override
  Future<Post?> createPost({
    required String id,
    required String caption,
    required String media,
  }) async {
    _profileCache.clear();
    final res = await _apiClient.createPost(caption: caption, mediaUrl: media);
    final postId = res['id'] as String? ?? id;
    return Post(
      id: postId,
      createdAt:
          DateTime.tryParse(res['created_at'] as String? ?? '') ??
          DateTime.now(),
      author: User(
        id: res['user_id'] as String? ?? currentUserId ?? '',
        username: res['username'] as String? ?? 'user',
        avatarUrl: _resolveNullableUrl(res['avatar_url'] as String?),
      ),
      caption: res['caption'] as String? ?? caption,
      media: _extractPostMediaList(postId, res, fallbackMedia: media),
    );
  }

  @override
  Future<Post?> updatePost({required String id, String? caption}) async {
    if (caption == null) return null;
    final res = await _apiClient.updatePost(id, caption: caption);
    return _mapPosts([res]).first;
  }

  @override
  Future<String?> deletePost({required String id}) async {
    _profileCache.clear();
    await _apiClient.deletePost(id);
    return id;
  }

  @override
  Future<List<Post>> searchPosts({
    required String query,
    int limit = 30,
    int offset = 0,
  }) async {
    try {
      final items = await _apiClient.searchPosts(query, limit: limit, offset: offset);
      return _mapPosts(items);
    } catch (_) {
      return [];
    }
  }

  Future<List<Comment>> _fetchAndCacheComments(String postId) async {
    final items = await _apiClient.getComments(postId);
    final comments = items.map((item) {
      final map = item as Map<String, dynamic>;
      return Comment(
        id: map['id'] as String? ?? '',
        author: PostAuthor.confirmed(
          id: map['user_id'] as String? ?? '',
          username: map['username'] as String? ?? 'user',
          avatarUrl: _resolveNullableUrl(map['avatar_url'] as String?),
        ),
        content: map['content'] as String? ?? '',
        createdAt:
            DateTime.tryParse(map['created_at'] as String? ?? '') ??
            DateTime.now(),
        postId: postId,
      );
    }).toList();
    _commentsCache[postId] = comments;
    _commentsControllers[postId]?.add(comments);
    return comments;
  }

  @override
  Stream<List<Comment>> commentsOf({required String postId}) async* {
    if (_commentsCache.containsKey(postId)) {
      yield _commentsCache[postId]!;
    }
    try {
      final comments = await _fetchAndCacheComments(postId);
      yield comments;
    } catch (_) {
      if (!_commentsCache.containsKey(postId)) {
        yield [];
      }
    }
    final controller = _commentsControllers.putIfAbsent(
      postId,
      () => StreamController<List<Comment>>.broadcast(),
    );
    yield* controller.stream;
  }

  @override
  Stream<List<Comment>> repliedCommentsOf({required String commentId}) async* {
    try {
      final items = await _apiClient.getCommentReplies(commentId);
      yield items.map((item) {
        final map = item as Map<String, dynamic>;
        return Comment(
          id: map['id'] as String? ?? '',
          author: PostAuthor.confirmed(
            id: map['user_id'] as String? ?? '',
            username: map['username'] as String? ?? 'user',
            avatarUrl: _resolveNullableUrl(map['avatar_url'] as String?),
          ),
          content: map['content'] as String? ?? '',
          createdAt:
              DateTime.tryParse(map['created_at'] as String? ?? '') ??
              DateTime.now(),
          postId: map['post_id'] as String? ?? '',
        );
      }).toList();
    } catch (_) {
      yield [];
    }
  }

  @override
  Future<void> createComment({
    required String content,
    required String postId,
    required String userId,
    String? repliedToCommentId,
  }) async {
    await _apiClient.createComment(
      postId: postId,
      content: content,
      repliedToCommentId: repliedToCommentId,
    );
    final current = _commentsCountCache[postId] ?? 0;
    _commentsCountCache[postId] = current + 1;
    _commentsCountControllers[postId]?.add(current + 1);
    try {
      await _fetchAndCacheComments(postId);
    } catch (_) {}
  }

  @override
  Future<void> deleteComment({required String id}) async {
    await _apiClient.deleteComment('', id);
    for (final entry in _commentsCache.entries.toList()) {
      final postId = entry.key;
      final list = entry.value;
      if (list.any((c) => c.id == id)) {
        final updated = list.where((c) => c.id != id).toList();
        _commentsCache[postId] = updated;
        _commentsControllers[postId]?.add(updated);
        final currentCount = _commentsCountCache[postId] ?? 0;
        if (currentCount > 0) {
          _commentsCountCache[postId] = currentCount - 1;
          _commentsCountControllers[postId]?.add(currentCount - 1);
        }
      }
    }
  }

  @override
  Future<void> createReport({
    required String reporterId,
    required String targetType,
    required String targetId,
    required String reason,
    String? description,
  }) async {
    await _apiClient.createReport(
      targetType: targetType,
      targetId: targetId,
      reason: reason,
      description: description,
    );
  }

  @override
  Future<void> sharePost({
    required String id,
    required User sender,
    required User receiver,
    required Message sharedPostMessage,
    Message? message,
    PostAuthor? postAuthor,
  }) async {
    final deleted = _trackShareDeletes();
    try {
      final res = await _apiClient.sharePost(
        postId: id,
        recipientId: receiver.id,
        message: message?.message,
      );
      final chatId = res['conversation_id'] as String? ?? '';
      final record = res['message'];
      if (chatId.isEmpty || record is! Map<String, dynamic>) return;
      final confirmed = _mapMessage(chatId, record);
      final key = (chatId, confirmed.id);
      if (confirmed.id.isEmpty || deleted.contains(key)) return;
      final hydrated = await _hydrateSharedPosts([confirmed]);
      if (!deleted.contains(key)) {
        _cacheReceivedMessage(chatId, hydrated.single);
      }
    } finally {
      _pendingShareDeletes.remove(deleted);
    }
  }

  void _cacheReceivedMessage(String chatId, Message message) {
    final current = _chatMessagesCache[chatId] ?? const <Message>[];
    if (current.any((item) => item.id == message.id)) return;
    _historyChanges[chatId]?[message.id] = message;
    final index = current.indexWhere(
      (item) => !item.createdAt.isAfter(message.createdAt),
    );
    final updated = List<Message>.of(current)
      ..insert(index < 0 ? current.length : index, message);
    _chatMessagesCache[chatId] = updated;
    _chatMessagesControllers[chatId]?.add(updated);
  }

  // ─── STORIES BASE REPOSITORY ──────────────────────────────────────────────

  List<Story> _mapStories(List<dynamic> items) {
    return items.map((item) {
      final map = item as Map<String, dynamic>;
      final isSeen = map['is_seen'] as bool? ?? false;
      return Story(
        id: map['id'] as String? ?? '',
        author: User(
          id: map['user_id'] as String? ?? '',
          username: map['username'] as String? ?? 'user',
          avatarUrl: _resolveNullableUrl(map['avatar_url'] as String?),
        ),
        seen: isSeen,
        contentType:
            (map['content_type'] == 'video')
                ? StoryContentType.video
                : StoryContentType.image,
        contentUrl: _apiClient.resolveMediaUrl(map['content_url'] as String? ?? ''),
        createdAt:
            DateTime.tryParse(map['created_at'] as String? ?? '') ??
            DateTime.now(),
        expiresAt:
            DateTime.tryParse(map['expires_at'] as String? ?? '') ??
            DateTime.now().add(const Duration(hours: 24)),
      );
    }).toList();
  }

  Future<List<Story>> _fetchAndCacheStories(String userId) async {
    final items = await _apiClient.getStories(userId: userId);
    final stories = _mapStories(items);
    _storiesCache[userId] = stories;
    _storiesControllers[userId]?.add(stories);
    return stories;
  }

  @override
  Stream<List<Story>> getStories({
    required String userId,
    bool includeAuthor = true,
  }) async* {
    if (_storiesCache.containsKey(userId)) {
      yield _storiesCache[userId]!;
    }
    try {
      final stories = await _fetchAndCacheStories(userId);
      yield stories;
    } catch (_) {
      if (!_storiesCache.containsKey(userId)) {
        yield [];
      }
    }
    final controller = _storiesControllers.putIfAbsent(
      userId,
      () => StreamController<List<Story>>.broadcast(),
    );
    yield* controller.stream;
  }

  @override
  Future<List<({User user, List<Story> stories, bool isMe, bool hasUnseen})>>
      getGroupedStories() async {
    final groups = await _apiClient.getGroupedStories();
    return groups.map((raw) {
      final map = raw as Map<String, dynamic>;
      final user = User(
        id: map['user_id'] as String? ?? '',
        username: map['username'] as String? ?? 'user',
        avatarUrl: _resolveNullableUrl(map['avatar_url'] as String?),
      );
      final stories = _mapStories((map['stories'] as List<dynamic>?) ?? []);
      return (
        user: user,
        stories: stories,
        isMe: map['is_me'] as bool? ?? false,
        hasUnseen: map['has_unseen'] as bool? ?? false,
      );
    }).toList();
  }

  @override
  Stream<List<Story>> getArchivedStories({required String userId}) async* {
    try {
      final items = await _apiClient.getArchivedStories();
      yield _mapStories(items);
    } catch (_) {
      yield [];
    }
  }

  @override
  Future<void> createStory({
    required User author,
    required StoryContentType contentType,
    required String contentUrl,
    String? id,
    int? duration,
  }) async {
    await _apiClient.createStory(
      contentType: contentType.name,
      contentUrl: contentUrl,
      duration: duration ?? 5,
    );
    try {
      await _fetchAndCacheStories(author.id);
    } catch (_) {}
  }

  @override
  Future<void> deleteStory({required String id}) async {
    await _apiClient.deleteStory(id);
    for (final entry in _storiesCache.entries.toList()) {
      final userId = entry.key;
      final list = entry.value;
      if (list.any((s) => s.id == id)) {
        final updated = list.where((s) => s.id != id).toList();
        _storiesCache[userId] = updated;
        _storiesControllers[userId]?.add(updated);
      }
    }
  }

  @override
  Future<String> uploadMedia(File file) => _apiClient.uploadMedia(file);

  @override
  Future<String> uploadMediaBytes({required List<int> bytes, required String filename}) =>
      _apiClient.uploadMediaBytes(bytes: bytes, filename: filename);

  @override
  Future<String> uploadStoryMedia({
    required String storyId,
    required File imageFile,
    required Uint8List imageBytes,
  }) {
    if (imageBytes.isNotEmpty) {
      return _apiClient.uploadMediaBytes(bytes: imageBytes, filename: '$storyId.jpg');
    }
    return _apiClient.uploadMedia(imageFile);
  }

  @override
  Future<void> recordStoryView({required String storyId}) async {
    for (final entry in _storiesCache.entries.toList()) {
      final userId = entry.key;
      final list = entry.value;
      if (list.any((s) => s.id == storyId && !s.seen)) {
        final updated = list
            .map((s) => s.id == storyId ? s.copyWith(seen: true) : s)
            .toList();
        _storiesCache[userId] = updated;
        _storiesControllers[userId]?.add(updated);
      }
    }
    try {
      await _apiClient.recordStoryView(storyId);
    } catch (_) {}
  }

  // ─── CHATS BASE REPOSITORY ────────────────────────────────────────────────

  void _updateChatsCacheLastMessage(String convoId, String? lastMessage) {
    final cached = _chatsCache;
    if (cached == null || lastMessage == null) return;
    final idx = cached.indexWhere((c) => c.id == convoId);
    if (idx == -1) return;
    final existing = cached[idx];
    final updated = List<ChatInbox>.from(cached);
    updated[idx] = ChatInbox(
      id: existing.id,
      participant: existing.participant,
      lastMessage: lastMessage,
      unreadMessagesCount: existing.unreadMessagesCount,
      leaderId: existing.leaderId,
    );
    _chatsCache = updated;
    _chatsController.add(updated);
  }

  @override
  Stream<List<ChatInbox>> chatsOf({required String userId}) async* {
    if (_chatsCache != null) {
      yield _chatsCache!;
    }
    try {
      final items = await _apiClient.getConversations();
      final chats = items.map((item) {
        final map = item as Map<String, dynamic>;
        final convoId = map['id'] as String? ?? '';
        final participantMap = map['participant'] as Map<String, dynamic>?;
        final participant = participantMap != null
            ? _mapUser(participantMap)
            : User(
                id: convoId,
                username: map['name'] as String? ?? 'User',
                fullName: map['name'] as String?,
                avatarUrl: _resolveNullableUrl(map['avatar_url'] as String?),
              );
        final lastMsg = map['last_message'] as String?;
        final isUuid = lastMsg != null &&
            RegExp(
              r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
            ).hasMatch(lastMsg.trim());
        final displayLastMsg = (lastMsg == null || lastMsg.isEmpty)
            ? null
            : (isUuid ? 'Đã chia sẻ một bài viết' : lastMsg);
        return ChatInbox(
          id: convoId,
          participant: participant,
          lastMessage: displayLastMsg,
          unreadMessagesCount:
              (map['unread_messages_count'] as num?)?.toInt() ?? 0,
          leaderId: map['leader_id'] as String?,
        );
      }).toList();
      _chatsCache = chats;
      _chatsController.add(chats);
      yield chats;
      yield* _chatsController.stream;
    } catch (_) {
      yield _chatsCache ?? [];
    }
  }

  @override
  Stream<List<Message>> messagesOf({required String chatId}) async* {
    final cached = _chatMessagesCache[chatId];
    if (cached != null) yield cached;
    final controller = _chatMessagesControllers.putIfAbsent(
      chatId,
      () => StreamController<List<Message>>.broadcast(),
    );
    await (_historyLoads[chatId] ??= _loadMessageHistory(chatId, controller));
    yield* Stream<List<Message>>.multi((listener) {
      final subscription = controller.stream.listen(listener.addSync);
      listener.onCancel = subscription.cancel;
      listener.add(_chatMessagesCache[chatId] ?? const []);
    });
  }

  Future<void> _loadMessageHistory(
    String chatId,
    StreamController<List<Message>> controller,
  ) async {
    final changes = _historyChanges[chatId] = <String, Message?>{};
    try {
      final items = await Future.sync(() => _apiClient.getMessages(chatId));
      final page = await _hydrateSharedPosts(_mapMessages(chatId, items));
      final byId = {for (final message in page) message.id: message};
      for (final entry in changes.entries) {
        final message = entry.value;
        if (message == null) {
          byId.remove(entry.key);
        } else {
          byId[entry.key] = message;
        }
      }
      final merged = byId.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _chatMessagesCache[chatId] = merged;
      controller.add(merged);
    } catch (_) {
      // The subscriber can still read the cache and receive live updates.
    } finally {
      _historyChanges.remove(chatId);
      _historyLoads.remove(chatId);
    }
  }

  Message _mapMessage(String fallbackChatId, Map<String, dynamic> map) {
    final rawType = map['type'] as String? ?? map['message_type'] as String? ?? 'text';
    final msgType = rawType.toMessageType ?? MessageType.text;
    final replyId = map['reply_message_id'] as String?;
    final rawAttach = map['attachment_url'] as String? ?? map['reply_message_attachment_url'] as String?;
    final attachmentUrl = (rawAttach != null && rawAttach.isNotEmpty)
        ? _apiClient.resolveMediaUrl(rawAttach)
        : null;
    final senderId = map['from_id'] as String? ?? map['sender_id'] as String? ?? '';
    final senderUsername = map['from_username'] as String? ?? '';
    final rawReactions = map['reactions'] as List<dynamic>? ?? const [];
    final msgId = map['id'] as String? ?? '';
    final reactions = rawReactions
        .whereType<Map<String, dynamic>>()
        .map((r) => MessageReaction(
              id: r['id'] as String? ?? '',
              messageId: msgId,
              userId: r['user_id'] as String? ?? '',
              emoji: r['emoji'] as String? ?? '',
              createdAt: DateTime.tryParse(r['created_at'] as String? ?? '') ??
                  DateTime.now(),
            ))
        .where((r) => r.emoji.isNotEmpty)
        .toList();
    return Message(
      id: msgId,
      sender: senderId.isNotEmpty
          ? PostAuthor.confirmed(
              id: senderId,
              username: senderUsername.isNotEmpty ? senderUsername : 'user',
            )
          : null,
      message: map['message'] as String? ?? map['content'] as String? ?? '',
      type: msgType,
      replyMessageId: (replyId != null && replyId.isNotEmpty) ? replyId : null,
      replyMessageAttachmentUrl: attachmentUrl,
      sharedPostId: map['shared_post_id'] as String?,
      reactions: reactions,
      createdAt:
          DateTime.tryParse(map['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  Future<List<Message>> _hydrateSharedPosts(List<Message> messages) async {
    final result = <Message>[];
    for (final m in messages) {
      final postId = m.sharedPostId;
      if (m.sharedPost == null && postId != null && postId.isNotEmpty) {
        var block = _sharedPostsCache[postId];
        if (block == null) {
          try {
            final post = await getPostBy(id: postId);
            if (post != null) {
              block = post.media.isReel
                  ? post.toPostReelBlock
                  : post.toPostLargeBlock;
              _sharedPostsCache[postId] = block;
            }
          } catch (_) {}
        }
        if (block != null) {
          result.add(m.copyWith(sharedPost: block, message: ''));
          continue;
        }
      }
      result.add(m);
    }
    return result;
  }

  List<Message> _mapMessages(String chatId, List<dynamic> items) {
    final list = items
        .map((item) => _mapMessage(chatId, item as Map<String, dynamic>))
        .toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<List<Message>> getMessages({
    required String chatId,
    required int limit,
    required int offset,
  }) async {
    try {
      final items = await _apiClient.getMessages(
        chatId,
        limit: limit,
        offset: offset,
      );
      return await _hydrateSharedPosts(_mapMessages(chatId, items));
    } catch (_) {
      return [];
    }
  }

  @override
  Future<Message> getRepliedMessage({required String messageId}) async {
    try {
      final map = await _apiClient.getMessageById(messageId);
      if (map.isNotEmpty) {
        return _mapMessage('', map);
      }
    } catch (_) {}
    return Message(id: messageId);
  }

  @override
  Future<void> sendMessage({
    required String chatId,
    required User sender,
    required User receiver,
    required Message message,
    PostAuthor? postAuthor,
  }) async {
    final res = await _apiClient.sendMessage(
      conversationId: chatId,
      content: message.message ?? '',
      type: message.type.value,
      attachmentUrl: message.replyMessageAttachmentUrl,
      replyMessageId: message.replyMessageId,
    );

    final sentMsg = _mapMessage(chatId, res);

    _cacheReceivedMessage(chatId, sentMsg);

    final callbacks = _messageUpdateCallbacks[chatId];
    if (callbacks != null) {
      for (final cb in List.of(callbacks)) {
        cb((newRecord: res, oldRecord: {}));
      }
    }
  }

  @override
  Future<void> deleteMessage({required String messageId}) async {
    await _apiClient.deleteMessage('', messageId);
  }

  @override
  Future<void> deleteChat({
    required String chatId,
    required String userId,
  }) async {
    await _apiClient.deleteConversation(chatId);
  }

  @override
  Future<String> createChat({
    required String userId,
    required String participantId,
  }) async {
    final res = await _apiClient.createConversation(
      type: 'one-on-one',
      name: '',
      participantIds: [userId, participantId],
    );
    return res['id'] as String? ?? '';
  }

  @override
  Future<String> createGroupChat({
    required String userId,
    required List<String> participantIds,
    required String name,
  }) async {
    final res = await _apiClient.createConversation(
      type: 'group',
      name: name,
      participantIds: [userId, ...participantIds],
    );
    return res['id'] as String? ?? '';
  }

  @override
  Future<void> readMessage({required String messageId}) async {
    try {
      await _apiClient.markConversationAsRead('', messageId);
    } catch (_) {}
  }

  @override
  Future<void> editMessage({
    required Message oldMessage,
    required Message newMessage,
  }) async {
    String chatId = '';
    for (final entry in _chatMessagesCache.entries) {
      if (entry.value.any((m) => m.id == oldMessage.id)) {
        chatId = entry.key;
        break;
      }
    }
    final res = await _apiClient.editMessage(
      conversationId: chatId,
      messageId: oldMessage.id,
      content: newMessage.message,
    );
    final mapped = _mapMessage(chatId, res);
    _historyChanges[chatId]?[oldMessage.id] = mapped;
    final cached = _chatMessagesCache[chatId];
    if (cached != null) {
      final updated = cached
          .map((m) => m.id == oldMessage.id ? mapped : m)
          .toList();
      _chatMessagesCache[chatId] = updated;
      _chatMessagesControllers[chatId]?.add(updated);
    }
  }

  @override
  Future<void> addMessageReaction({
    required String messageId,
    required String userId,
    required String emoji,
  }) async {
    await _apiClient.addReaction(
      messageId: messageId,
      conversationId: '',
      emoji: emoji,
    );
  }

  @override
  Future<void> removeMessageReaction({
    required String messageId,
    required String userId,
  }) async {
    await _apiClient.removeReaction(messageId: messageId);
  }

  @override
  Stream<List<User>> getGroupParticipants({required String chatId}) async* {
    try {
      final items = await _apiClient.getConversationParticipants(chatId);
      yield _mapUsers(items);
    } catch (_) {
      yield [];
    }
  }

  @override
  Future<void> addGroupParticipants({
    required String chatId,
    required List<String> userIds,
  }) async {
    await _apiClient.addConversationParticipants(chatId, userIds);
  }

  @override
  Future<void> removeGroupParticipant({
    required String chatId,
    required String userId,
  }) async {
    await _apiClient.removeConversationParticipant(chatId, userId);
  }

  @override
  Future<void> updateGroupLeader({
    required String chatId,
    required String newLeaderId,
  }) async {
    await _apiClient.updateGroupLeader(chatId, newLeaderId);
  }

  @override
  Stream<String?> watchGroupLeaderId({required String chatId}) async* {
    try {
      final convo = await _apiClient.getConversation(chatId);
      final leaderId = convo['leader_id'] as String?;
      yield (leaderId != null && leaderId.isNotEmpty) ? leaderId : null;
    } catch (_) {
      yield null;
    }
  }

  @override
  Future<void> updateNickname({
    required String chatId,
    required String userId,
    required String? nickname,
  }) async {
    await _apiClient.updateNickname(chatId, userId, nickname);
  }

  @override
  Future<void> updateGroupName({
    required String chatId,
    required String name,
  }) async {
    await _apiClient.updateConversation(chatId, name: name);
  }

  @override
  Future<void> updateGroupAvatar({
    required String chatId,
    required String? avatarUrl,
  }) async {
    await _apiClient.updateConversation(chatId, avatarUrl: avatarUrl);
  }

  @override
  Future<List<Message>> searchMessages({
    required String chatId,
    required String query,
  }) async {
    try {
      final items = await _apiClient.searchMessages(chatId, query);
      return _mapMessages(chatId, items);
    } catch (_) {
      return [];
    }
  }

  @override
  Future<List<Message>> getChatMedia({
    required String chatId,
    String? type,
  }) async {
    try {
      final items = await _apiClient.getChatMedia(chatId, type: type);
      return _mapMessages(chatId, items);
    } catch (_) {
      return [];
    }
  }

  // ─── NOTIFICATIONS ─────────────────────────────────────────────────────────

  @override
  Future<Map<String, dynamic>> getNotifications({int limit = 20, int offset = 0}) =>
      _apiClient.getNotifications(limit: limit, offset: offset);

  @override
  Future<int> getUnreadNotificationsCount() =>
      _apiClient.getUnreadNotificationsCount();

  @override
  Future<void> markNotificationAsRead(String id) =>
      _apiClient.markNotificationRead(id);

  @override
  Future<void> markAllNotificationsAsRead() =>
      _apiClient.markAllNotificationsRead();

  // ─── PRIVATE HELPERS ──────────────────────────────────────────────────────

  User _mapUser(Map<String, dynamic> map) {
    return User(
      id: map['user_id'] as String? ?? map['id'] as String? ?? '',
      username: map['username'] as String? ?? '',
      fullName: map['full_name'] as String?,
      avatarUrl: _resolveNullableUrl(map['avatar_url'] as String?),
    );
  }

  String? _resolveNullableUrl(String? url) {
    final resolved = _apiClient.resolveMediaUrl(url);
    return resolved.isEmpty ? null : resolved;
  }

  bool _isVideoMedia(String? serverMediaType, String url) {
    if (serverMediaType == 'video') return true;
    if (serverMediaType == 'image') return false;
    return _isVideoMediaUrl(url);
  }

  bool _isVideoMediaUrl(String url) {
    final lower = url.toLowerCase();
    return lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.avi') ||
        lower.endsWith('.webm');
  }

  List<Media> _extractPostMediaList(
    String postId,
    Map<String, dynamic> map, {
    String? fallbackMedia,
  }) {
    final serverMediaType = map['media_type'] as String?;
    final urls = <String>[];

    final rawUrls = map['media_urls'];
    if (rawUrls is List) {
      for (final item in rawUrls) {
        final s = item?.toString() ?? '';
        if (s.isNotEmpty) urls.add(s);
      }
    }

    if (urls.isEmpty) {
      final raw = (map['media'] as String? ?? fallbackMedia ?? '').trim();
      if (raw.startsWith('[')) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is List) {
            for (final item in decoded) {
              if (item is String && item.isNotEmpty) {
                urls.add(item);
              } else if (item is Map && item['url'] is String) {
                final u = item['url'] as String;
                if (u.isNotEmpty) urls.add(u);
              }
            }
          }
        } catch (_) {}
      }
      if (urls.isEmpty && raw.isNotEmpty) {
        urls.add(raw);
      }
    }

    return urls.asMap().entries.map<Media>((entry) {
      final resolved = _apiClient.resolveMediaUrl(entry.value);
      final mediaId = entry.key == 0 ? postId : '${postId}_${entry.key}';
      if (_isVideoMedia(serverMediaType, resolved)) {
        return VideoMedia(
          id: mediaId,
          url: resolved,
          firstFrameUrl: '',
        );
      }
      return ImageMedia(
        id: mediaId,
        url: resolved,
      );
    }).toList();
  }

  List<Post> _mapPosts(List<dynamic> items) {
    return items.map((item) {
      final map = item as Map<String, dynamic>;
      final id = map['id'] as String? ?? '';
      final likesCount = (map['likes_count'] as num?)?.toInt() ?? 0;
      final isLiked = map['is_liked'] as bool? ?? false;

      final commentsCount = (map['comments_count'] as num?)?.toInt() ?? 0;

      if (id.isNotEmpty) {
        _likesCountCache[id] = likesCount;
        _isLikedCache[id] = isLiked;
        _commentsCountCache[id] = commentsCount;
        _likesCountControllers[id]?.add(likesCount);
        _isLikedControllers[id]?.add(isLiked);
        _commentsCountControllers[id]?.add(commentsCount);
      }

      return Post(
        id: id,
        createdAt:
            DateTime.tryParse(map['created_at'] as String? ?? '') ??
            DateTime.now(),
        author: User(
          id: map['user_id'] as String? ?? '',
          username: map['username'] as String? ?? 'user',
          avatarUrl: _resolveNullableUrl(map['avatar_url'] as String?),
        ),
        caption: map['caption'] as String? ?? '',
        media: _extractPostMediaList(id, map),
      );
    }).toList();
  }
}
