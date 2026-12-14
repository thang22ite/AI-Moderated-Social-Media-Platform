import 'dart:async';
import 'dart:convert';
import 'dart:io' show File, Platform;

import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

/// Exception thrown when a request is blocked by AI Content Moderation.
class AIModerationException implements Exception {
  const AIModerationException(this.message);
  final String message;

  @override
  String toString() => 'AIModerationException: $message';
}

/// Generic API Exception for backend errors.
class ApiException implements Exception {
  const ApiException(this.message, {this.code = 0});
  final String message;
  final int code;

  @override
  String toString() => 'ApiException (code $code): $message';
}

/// Go Backend API Client for Instagram Clone.
/// Connects to Go API Gateway at :8000.
class GoApiClient {
  GoApiClient({
    String? baseUrl,
    http.Client? client,
  })  : baseUrl = baseUrl ?? _defaultBaseUrl(),
        _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;
  static const _requestTimeout = Duration(seconds: 15);

  String? accessToken;
  String? refreshToken;
  String? currentUserId;
  int _sessionVersion = 0;
  bool _savingSession = false;
  Future<bool>? _refreshing;
  int? _refreshVersion;
  int? _logoutVersion;

  /// The adapter persists each pair once before it becomes visible to callers.
  FutureOr<void> Function(String access, String refresh)? onTokensUpdated;

  WebSocketChannel? _wsChannel;
  StreamSubscription<dynamic>? _wsSubscription;
  final StreamController<Map<String, dynamic>> _wsEventController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get webSocketStream =>
      _wsEventController.stream;

  static String _defaultBaseUrl() {
    const envBaseUrl = String.fromEnvironment('API_BASE_URL');
    if (envBaseUrl.isNotEmpty) {
      return envBaseUrl;
    }
    // 10.0.2.2 is loopback for Android Emulator, localhost for iOS/Web/Desktop
    if (const bool.fromEnvironment('dart.library.io') && Platform.isAndroid) {
      return 'http://10.0.2.2:8000/api/v1';
    }
    return 'http://localhost:8000/api/v1';
  }

  /// Origin of the Gateway server (without `/api/v1`).
  String get mediaOrigin => baseUrl.replaceAll('/api/v1', '');

  /// Resolves a stored media path (`/media/...`) or legacy local URL to the
  /// active client's Gateway origin so Android Emulator & Web both load media.
  String resolveMediaUrl(String? url) {
    if (url == null || url.isEmpty) return '';
    if (url.startsWith('/')) {
      return '$mediaOrigin$url';
    }
    for (final legacyOrigin in [
      'http://localhost:8000',
      'http://127.0.0.1:8000',
      'http://10.0.2.2:8000',
    ]) {
      if (url.startsWith('$legacyOrigin/media/')) {
        return url.replaceFirst(legacyOrigin, mediaOrigin);
      }
    }
    return url;
  }

  /// Strips local Gateway origin before sending to backend so DB stores
  /// platform-independent `/media/<filename>` paths.
  String normalizeMediaPath(String url) {
    if (url.isEmpty) return url;
    for (final origin in {
      mediaOrigin,
      'http://localhost:8000',
      'http://127.0.0.1:8000',
      'http://10.0.2.2:8000',
    }) {
      if (url.startsWith('$origin/media/')) {
        return url.substring(origin.length);
      }
    }
    return url;
  }

  void setTokens({
    required String access,
    required String refresh,
    String? userId,
    bool connect = true,
  }) {
    _sessionVersion++;
    accessToken = access;
    refreshToken = refresh;
    if (userId != null && userId.isNotEmpty) {
      currentUserId = userId;
    } else if (access.isNotEmpty) {
      _extractUserIdFromToken(access);
    }
    if (connect) connectWebSocket();
  }

  void clearTokens() {
    _sessionVersion++;
    disconnectWebSocket();
    accessToken = null;
    refreshToken = null;
    currentUserId = null;
  }

  void connectWebSocket() {
    if (accessToken == null || accessToken!.isEmpty) return;
    try {
      disconnectWebSocket();
      final wsUrl = baseUrl
          .replaceFirst('http://', 'ws://')
          .replaceFirst('https://', 'wss://')
          .replaceFirst('/api/v1', '/ws/chat?token=$accessToken');

      final channel = WebSocketChannel.connect(Uri.parse(wsUrl));
      _wsChannel = channel;
      // Handshake failures are also reported on ready, independently of the stream.
      unawaited(channel.ready.catchError((Object _) {
        if (identical(_wsChannel, channel)) disconnectWebSocket();
      }));
      _wsSubscription = channel.stream.listen(
        (data) {
          try {
            final decoded = jsonDecode(data.toString()) as Map<String, dynamic>;
            _wsEventController.add(decoded);
          } catch (_) {}
        },
        onError: (_) {},
        onDone: () {},
      );
    } catch (_) {}
  }

  void disconnectWebSocket() {
    try {
      _wsSubscription?.cancel();
      _wsSubscription = null;
      _wsChannel?.sink.close();
      _wsChannel = null;
    } catch (_) {}
  }

  void _extractUserIdFromToken(String token) {
    try {
      final parts = token.split('.');
      if (parts.length == 3) {
        var payload = parts[1];
        while (payload.length % 4 != 0) {
          payload += '=';
        }
        final decodedBytes = base64Url.decode(payload);
        final payloadMap = jsonDecode(utf8.decode(decodedBytes)) as Map<String, dynamic>;
        final uid = payloadMap['user_id'] ?? payloadMap['sub'] ?? payloadMap['id'];
        if (uid != null) {
          currentUserId = uid.toString();
        }
      }
    } catch (_) {}
  }

  // ─── MEDIA UPLOAD ─────────────────────────────────────────────────────────

  Future<http.Response> _sendMultipartUpload({
    required Uri uri,
    required List<int> bytes,
    required String filename,
  }) async {
    final request = http.MultipartRequest('POST', uri);
    if (accessToken != null) {
      request.headers['Authorization'] = 'Bearer $accessToken';
    }
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: filename,
      ),
    );
    final streamedResponse = await request.send().timeout(const Duration(seconds: 30));
    return http.Response.fromStream(streamedResponse).timeout(const Duration(seconds: 30));
  }

  /// Uploads raw bytes to Go Gateway Media Storage (/api/v1/storage/upload).
  /// Fully cross-platform: works on Flutter Web, iOS, Android, and Desktop.
  Future<String> uploadMediaBytes({
    required List<int> bytes,
    required String filename,
    String? mimeType,
  }) async {
    final uri = Uri.parse('$baseUrl/storage/upload');
    final version = _sessionVersion;
    final sentAccess = accessToken;
    var response = await _sendMultipartUpload(
      uri: uri,
      bytes: bytes,
      filename: filename,
    );

    if (response.statusCode == 401) {
      final refreshed = await _retryAfterUnauthorized(version, sentAccess);
      _checkSession(version);
      if (refreshed && accessToken != null) {
        response = await _sendMultipartUpload(
          uri: uri,
          bytes: bytes,
          filename: filename,
        );
      }
    }

    final dynamic decoded = jsonDecode(response.body);

    if (response.statusCode >= 400) {
      final msg = (decoded is Map<String, dynamic>)
          ? (decoded['message'] as String? ?? 'Lỗi tải tệp lên')
          : 'Lỗi tải tệp lên';
      throw ApiException(msg, code: response.statusCode);
    }

    if (decoded is Map<String, dynamic> && decoded['data'] is Map<String, dynamic>) {
      final data = decoded['data'] as Map<String, dynamic>;
      final path = data['url'] as String? ?? '';
      // Prefix with Gateway origin if relative
      if (path.startsWith('/')) {
        final origin = baseUrl.replaceAll('/api/v1', '');
        return '$origin$path';
      }
      return path;
    }

    return '';
  }

  /// Uploads image/video file to Go Gateway Media Storage (/api/v1/storage/upload).
  /// Returns the relative or absolute URL of the uploaded file.
  Future<String> uploadMedia(File file) async {
    final filename = file.path.split(Platform.pathSeparator).last;
    final fileBytes = await file.readAsBytes();
    return uploadMediaBytes(bytes: fileBytes, filename: filename);
  }

  // ─── AUTH & PROFILE ───────────────────────────────────────────────────────

  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String username,
    String? fullName,
    String? avatarUrl,
    String? pushToken,
  }) async {
    final res = await _request('POST', '/auth/register', body: {
      'email': email,
      'password': password,
      'username': username,
      'full_name': fullName ?? '',
      if (avatarUrl != null && avatarUrl.isNotEmpty)
        'avatar_url': normalizeMediaPath(avatarUrl),
      if (pushToken != null && pushToken.isNotEmpty) 'push_token': pushToken,
    });
    return _acceptSession(res);
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final res = await _request('POST', '/auth/login', body: {
      'email': email,
      'password': password,
    });
    return _acceptSession(res);
  }

  Future<Map<String, dynamic>> _acceptSession(Object? response) async {
    if (response is! Map<String, dynamic>) {
      throw const ApiException('Invalid session response');
    }
    final access = response['access_token'];
    final refresh = response['refresh_token'];
    final user = response['user'];
    if (access is! String || access.isEmpty ||
        refresh is! String || refresh.isEmpty ||
        user is! Map<String, dynamic> || user['id'] is! String ||
        (user['id'] as String).isEmpty) {
      throw const ApiException('Invalid session response');
    }
    // Invalidate old requests before yielding to storage. In particular, a
    // late refresh must not enqueue the old account after this write.
    if (_savingSession) throw const ApiException('Session change in progress');
    final version = ++_sessionVersion;
    _savingSession = true;
    try {
      await onTokensUpdated?.call(access, refresh);
      _checkSession(version);
      _saveTokensFromResponse(response);
      return response;
    } finally {
      _savingSession = false;
    }
  }

  Future<void> logout() async {
    final version = _sessionVersion;
    if (_logoutVersion == version) {
      throw const ApiException('Logout in progress');
    }
    _logoutVersion = version;
    try {
      await _logout(version);
    } finally {
      if (_logoutVersion == version) _logoutVersion = null;
    }
  }

  Future<void> _logout(int version) async {
    if (_refreshVersion == version) {
      await _refreshing;
      _checkSession(version);
    }
    if (refreshToken != null && refreshToken!.isNotEmpty) {
      try {
        final result = await _request('POST', '/auth/logout', body: {
          'refresh_token': refreshToken,
        });
        if (result is! Map || result['logged_out'] != true) {
          throw const ApiException('Logout was not confirmed');
        }
      } on ApiException catch (error) {
        // A rejected refresh means the session is already invalid.
        if (error.code != 30001 && error.code != 30002) rethrow;
      }
    }
    _checkSession(version);
    clearTokens();
  }


  Future<Map<String, dynamic>> getProfile(String userId) async {
    final res = await _requestMap('GET', '/users/$userId', requireObject: true);
    if (userId == 'me' || userId.isEmpty) {
      final profile = res['profile'] ?? res;
      if (profile is! Map<String, dynamic>) {
        throw const ApiException('Invalid profile response');
      }
      final id = profile['id'];
      if (id is String && id.isNotEmpty) {
        currentUserId = id;
      }
    }
    return res;
  }

  Future<Map<String, dynamic>> updateProfile({
    String? username,
    String? fullName,
    String? bio,
    String? avatarUrl,
    String? pushToken,
  }) async {
    return _requestMap('PUT', '/users/me', body: {
      if (username != null) 'username': username,
      if (fullName != null) 'full_name': fullName,
      if (bio != null) 'bio': bio,
      if (avatarUrl != null) 'avatar_url': normalizeMediaPath(avatarUrl),
      if (pushToken != null && pushToken.isNotEmpty) 'push_token': pushToken,
    });
  }

  Future<bool> followToggle(String targetUserId) async {
    final res = await _request('POST', '/users/$targetUserId/follow');
    return res['is_following'] as bool? ?? false;
  }

  Future<List<dynamic>> searchUsers(
    String query, {
    int limit = 20,
    int offset = 0,
    String? excludeUserIds,
  }) async {
    final excludeParam = (excludeUserIds != null && excludeUserIds.trim().isNotEmpty)
        ? '&exclude_ids=${Uri.encodeComponent(excludeUserIds.trim())}'
        : '';
    final res = await _request(
      'GET',
      '/users/search?q=${Uri.encodeComponent(query)}&limit=$limit&offset=$offset$excludeParam',
    );
    return (res['items'] as List<dynamic>?) ?? [];
  }

  Future<List<dynamic>> getFollowers(String userId, {int limit = 30, int offset = 0}) async {
    final res = await _request('GET', '/users/$userId/followers?limit=$limit&offset=$offset');
    return (res['items'] as List<dynamic>?) ?? [];
  }

  Future<List<dynamic>> getFollowing(String userId, {int limit = 30, int offset = 0}) async {
    final res = await _request('GET', '/users/$userId/following?limit=$limit&offset=$offset');
    return (res['items'] as List<dynamic>?) ?? [];
  }

  Future<void> removeFollower(String followerId) async {
    await _request('DELETE', '/users/followers/$followerId');
  }

  Future<List<dynamic>> getSuggestedUsers({int limit = 15, int offset = 0}) async {
    final res = await _request('GET', '/users/suggested?limit=$limit&offset=$offset');
    return (res['items'] as List<dynamic>?) ?? [];
  }

  // ─── POSTS & FEED ─────────────────────────────────────────────────────────

  Future<List<dynamic>> getFeed({int limit = 20, int offset = 0, bool onlyReels = false}) async {
    final page = await getFeedPage(limit: limit, offset: offset, onlyReels: onlyReels);
    return page.items;
  }

  Future<({List<dynamic> items, bool hasMore})> getFeedPage({
    int limit = 20,
    int offset = 0,
    bool onlyReels = false,
  }) async {
    final reelsParam = onlyReels ? '&only_reels=true' : '';
    final res = await _request('GET', '/posts/feed?limit=$limit&offset=$offset$reelsParam');
    final items = (res['items'] as List<dynamic>?) ?? [];
    final hasMore = res['has_more'] as bool? ?? (items.length >= limit);
    return (items: items, hasMore: hasMore);
  }

  Future<List<dynamic>> getRecommendedPosts({int limit = 20, int offset = 0}) async {
    final res = await _request('GET', '/posts/recommended?limit=$limit&offset=$offset');
    return (res['items'] as List<dynamic>?) ?? [];
  }

  Future<List<dynamic>> getUserPosts(String userId, {int limit = 20, int offset = 0}) async {
    final res = await _request('GET', '/posts/user/$userId?limit=$limit&offset=$offset');
    return (res['items'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> createPost({
    required String caption,
    required String mediaUrl,
  }) async {
    return _requestMap('POST', '/posts', body: {
      'caption': caption,
      'media': normalizeMediaPath(mediaUrl),
    });
  }

  Future<Map<String, dynamic>> updatePost(String postId, {required String caption}) async {
    return _requestMap('PUT', '/posts/$postId', body: {
      'caption': caption,
    });
  }

  Future<void> deletePost(String postId) async {
    await _request('DELETE', '/posts/$postId');
  }

  Future<Map<String, dynamic>> getPost(String postId) async {
    return _requestMap('GET', '/posts/$postId');
  }

  Future<({bool isLiked, int? likesCount})> toggleLike(String postId) async {
    final res = await _request('POST', '/posts/$postId/like');
    return (
      isLiked: res['is_liked'] as bool? ?? false,
      likesCount: (res['likes_count'] as num?)?.toInt(),
    );
  }

  Future<bool> toggleSavePost(String postId) async {
    final res = await _request('POST', '/posts/$postId/save');
    return res['is_saved'] as bool? ?? false;
  }

  Future<List<dynamic>> getSavedPosts({int limit = 20, int offset = 0}) async {
    final res = await _request('GET', '/posts/saved?limit=$limit&offset=$offset');
    return (res['items'] as List<dynamic>?) ?? [];
  }

  Future<List<dynamic>> getPostLikers(String postId, {int limit = 30, int offset = 0}) async {
    final res = await _request('GET', '/posts/$postId/likes?limit=$limit&offset=$offset');
    return (res['items'] as List<dynamic>?) ?? [];
  }

  Future<List<dynamic>> getPostLikersInFollowings(String postId, {int limit = 3, int offset = 0}) async {
    final res = await _request('GET', '/posts/$postId/likers-in-followings?limit=$limit&offset=$offset');
    return (res['items'] as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> createComment({
    required String postId,
    required String content,
    String? repliedToCommentId,
  }) async {
    try {
      return await _requestMap(
        'POST',
        '/posts/$postId/comments',
        requireObject: true,
        body: {
          'content': content,
          if (repliedToCommentId != null && repliedToCommentId.isNotEmpty)
            'replied_to_comment_id': repliedToCommentId,
        },
      );
    } on ApiException catch (e) {
      if (e.code == 50002) {
        throw AIModerationException(e.message);
      }
      rethrow;
    }
  }

  Future<List<dynamic>> getComments(String postId, {int limit = 30, int offset = 0}) async {
    final res = await _request('GET', '/posts/$postId/comments?limit=$limit&offset=$offset');
    return (res['items'] as List<dynamic>?) ?? [];
  }

  Future<List<dynamic>> getCommentReplies(String commentId, {int limit = 30, int offset = 0}) async {
    final res = await _request('GET', '/posts/comments/$commentId/replies?limit=$limit&offset=$offset');
    return (res['items'] as List<dynamic>?) ?? [];
  }

  Future<void> deleteComment(String postId, String commentId) async {
    if (postId.isNotEmpty) {
      await _request('DELETE', '/posts/$postId/comments/$commentId');
    } else {
      await _request('DELETE', '/posts/comments/$commentId');
    }
  }

  Future<List<dynamic>> searchPosts(String query, {int limit = 20, int offset = 0}) async {
    final res = await _request('GET', '/posts/search?q=${Uri.encodeComponent(query)}&limit=$limit&offset=$offset');
    return (res['items'] as List<dynamic>?) ?? [];
  }

  // ─── STORIES ──────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> createStory({
    required String contentType,
    required String contentUrl,
    int duration = 5,
  }) async {
    return _requestMap('POST', '/stories', body: {
      'content_type': contentType,
      'content_url': normalizeMediaPath(contentUrl),
      'duration': duration,
    });
  }

  Future<void> deleteStory(String storyId) async {
    await _request('DELETE', '/stories/$storyId');
  }

  Future<List<dynamic>> getStories({String? userId}) async {
    final query = (userId != null && userId.isNotEmpty)
        ? '?user_id=${Uri.encodeComponent(userId)}'
        : '';
    final res = await _request('GET', '/stories/feed$query');
    return (res['items'] as List<dynamic>?) ?? [];
  }

  Future<List<dynamic>> getGroupedStories() async {
    final res = await _request('GET', '/stories/feed?grouped=true');
    return (res['items'] as List<dynamic>?) ?? [];
  }

  Future<List<dynamic>> getArchivedStories({int limit = 30, int offset = 0}) async {
    final res = await _request('GET', '/stories/archived?limit=$limit&offset=$offset');
    return (res['items'] as List<dynamic>?) ?? [];
  }

  Future<void> recordStoryView(String storyId) async {
    await _request('POST', '/stories/$storyId/view');
  }

  // ─── CHATS & WEBSOCKET ────────────────────────────────────────────────────

  Future<List<dynamic>> getConversations() async {
    final res = await _request('GET', '/chats/conversations');
    return (res as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> createConversation({
    required String type,
    required String name,
    required List<String> participantIds,
    String? avatarUrl,
  }) async {
    return _requestMap('POST', '/chats/conversations', body: {
      'type': type,
      'name': name,
      'avatar_url': avatarUrl != null ? normalizeMediaPath(avatarUrl) : '',
      'participant_ids': participantIds,
    });
  }

  Future<List<dynamic>> getMessages(String conversationId, {int limit = 50, int offset = 0}) async {
    final res = await _request('GET', '/chats/conversations/$conversationId/messages?limit=$limit&offset=$offset');
    return (res as List<dynamic>?) ?? [];
  }

  Future<Map<String, dynamic>> getMessageById(String messageId) async {
    final res = await _request('GET', '/chats/messages/$messageId');
    return (res is Map<String, dynamic>) ? res : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> sendMessage({
    required String conversationId,
    required String content,
    String type = 'text',
    String? attachmentUrl,
    String? replyMessageId,
  }) async {
    final normalizedContent =
        type == 'text' ? content : normalizeMediaPath(content);
    return _requestMap('POST', '/chats/conversations/$conversationId/messages', body: {
      'content': normalizedContent,
      'type': type,
      if (attachmentUrl != null && attachmentUrl.isNotEmpty)
        'attachment_url': normalizeMediaPath(attachmentUrl),
      if (replyMessageId != null) 'reply_message_id': replyMessageId,
    });
  }

  Future<void> deleteMessage(String conversationId, String messageId) async {
    if (conversationId.isNotEmpty) {
      await _request('DELETE', '/chats/conversations/$conversationId/messages/$messageId');
    } else {
      await _request('DELETE', '/chats/messages/$messageId');
    }
  }

  Future<void> deleteConversation(String conversationId) async {
    await _request('DELETE', '/chats/conversations/$conversationId');
  }

  Future<void> markConversationAsRead(String conversationId, String messageId) async {
    if (conversationId.isNotEmpty) {
      await _request('POST', '/chats/conversations/$conversationId/read', body: {
        'message_id': messageId,
      });
    } else {
      await _request('POST', '/chats/messages/$messageId/read');
    }
  }

  Future<void> updateConversation(String conversationId, {String? name, String? avatarUrl}) async {
    await _request('PUT', '/chats/conversations/$conversationId', body: {
      if (name != null) 'name': name,
      if (avatarUrl != null) 'avatar_url': normalizeMediaPath(avatarUrl),
    });
  }

  Future<void> addReaction({
    required String messageId,
    String? conversationId,
    required String emoji,
  }) async {
    await _request('POST', '/chats/messages/$messageId/reactions', body: {
      if (conversationId != null && conversationId.isNotEmpty) 'conversation_id': conversationId,
      'emoji': emoji,
    });
  }

  Future<List<dynamic>> getConversationParticipants(String conversationId) async {
    final res = await _request('GET', '/chats/conversations/$conversationId/participants');
    return (res as List<dynamic>?) ?? [];
  }

  Future<void> addConversationParticipants(String conversationId, List<String> userIds) async {
    await _request('POST', '/chats/conversations/$conversationId/participants', body: {
      'user_ids': userIds,
    });
  }

  Future<void> removeConversationParticipant(String conversationId, String userId) async {
    await _request('DELETE', '/chats/conversations/$conversationId/participants/$userId');
  }

  Future<void> updateGroupLeader(String conversationId, String newLeaderId) async {
    await _request('PUT', '/chats/conversations/$conversationId/leader', body: {
      'leader_id': newLeaderId,
    });
  }

  Future<Map<String, dynamic>> getConversation(String conversationId) async {
    final res = await _request('GET', '/chats/conversations/$conversationId');
    return (res is Map<String, dynamic>) ? res : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> editMessage({
    required String conversationId,
    required String messageId,
    required String content,
  }) async {
    final path = conversationId.isNotEmpty
        ? '/chats/conversations/$conversationId/messages/$messageId'
        : '/chats/messages/$messageId';
    final res = await _request('PUT', path, body: {'content': content});
    return (res is Map<String, dynamic>) ? res : <String, dynamic>{};
  }

  Future<void> removeReaction({
    required String messageId,
    String? conversationId,
  }) async {
    final query = (conversationId != null && conversationId.isNotEmpty)
        ? '?conversation_id=${Uri.encodeComponent(conversationId)}'
        : '';
    await _request('DELETE', '/chats/messages/$messageId/reactions$query');
  }

  Future<List<dynamic>> searchMessages(
    String conversationId,
    String query, {
    int limit = 30,
    int offset = 0,
  }) async {
    final res = await _request(
      'GET',
      '/chats/conversations/$conversationId/messages/search?q=${Uri.encodeComponent(query)}&limit=$limit&offset=$offset',
    );
    return (res as List<dynamic>?) ?? [];
  }

  Future<List<dynamic>> getChatMedia(
    String conversationId, {
    String? type,
    int limit = 30,
    int offset = 0,
  }) async {
    final typeQuery = (type != null && type.isNotEmpty) ? '&type=$type' : '';
    final res = await _request(
      'GET',
      '/chats/conversations/$conversationId/media?limit=$limit&offset=$offset$typeQuery',
    );
    return (res as List<dynamic>?) ?? [];
  }

  Future<void> updateNickname(
    String conversationId,
    String userId,
    String? nickname,
  ) async {
    await _request(
      'PUT',
      '/chats/conversations/$conversationId/participants/$userId/nickname',
      body: {'nickname': nickname ?? ''},
    );
  }

  Future<void> sendCallSignal(
    String conversationId,
    String signalEvent,
    Map<String, dynamic> payload,
  ) async {
    if (_wsChannel != null) {
      sendWebSocketMessage({
        'event': 'call_signal',
        'conversation_id': conversationId,
        'signal_event': signalEvent,
        'payload': payload,
      });
      return;
    }
    try {
      await _request(
        'POST',
        '/chats/conversations/$conversationId/call',
        body: {
          'signal_event': signalEvent,
          'payload': payload,
        },
      );
    } catch (_) {}
  }

  Future<Map<String, dynamic>> sharePost({
    required String postId,
    required String recipientId,
    String? message,
  }) async {
    return _requestMap('POST', '/posts/$postId/share', body: {
      'recipient_id': recipientId,
      if (message != null && message.trim().isNotEmpty) 'message': message,
    });
  }

  void sendWebSocketMessage(Map<String, dynamic> data) {
    if (_wsChannel != null) {
      try {
        _wsChannel?.sink.add(jsonEncode(data));
      } catch (_) {}
    }
  }

  Future<void> sendTypingStatus(String conversationId, bool isTyping) async {
    if (_wsChannel != null) {
      sendWebSocketMessage({
        'event': 'typing',
        'conversation_id': conversationId,
        'is_typing': isTyping,
      });
      return;
    }
    try {
      await _request('POST', '/chats/conversations/$conversationId/typing', body: {
        'is_typing': isTyping,
      });
    } catch (_) {}
  }

  // ─── REPORTS ──────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> createReport({
    required String targetType,
    required String targetId,
    required String reason,
    String? description,
  }) async {
    return _requestMap('POST', '/reports', body: {
      'target_type': targetType,
      'target_id': targetId,
      'reason': reason,
      'description': description ?? '',
    });
  }

  // ─── NOTIFICATIONS ────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getNotifications({int limit = 20, int offset = 0}) async {
    final res = await _request('GET', '/notifications?limit=$limit&offset=$offset');
    return (res is Map<String, dynamic>)
        ? res
        : {'items': <dynamic>[], 'count': 0, 'unread_count': 0};
  }

  Future<int> getUnreadNotificationsCount() async {
    final res = await _request('GET', '/notifications/unread-count');
    return (res is Map<String, dynamic>) ? (res['unread_count'] as num?)?.toInt() ?? 0 : 0;
  }

  Future<void> markNotificationRead(String id) async {
    await _request('PUT', '/notifications/$id/read');
  }

  Future<void> markAllNotificationsRead() async {
    await _request('PUT', '/notifications/read-all');
  }

  void _checkSession(int version) {
    if (version != _sessionVersion) throw const ApiException('Session changed');
  }

  Future<bool> _retryAfterUnauthorized(
    int version,
    String? sentAccess, {
    bool forLogout = false,
  }) {
    _checkSession(version);
    if (_logoutVersion == version && !forLogout) {
      throw const ApiException('Logout in progress');
    }
    // Another request may have finished rotating while this one was in flight.
    if (sentAccess != accessToken && _refreshVersion != version) {
      return Future.value(accessToken != null);
    }
    return _refreshOnce();
  }

  /// A pending logout owns the final rotation, if its own request needs one.
  Future<bool> refreshTokens() {
    if (_logoutVersion == _sessionVersion) return Future.value(false);
    return _refreshOnce();
  }

  Future<bool> _refreshOnce() {
    if (_savingSession) {
      return Future.error(const ApiException('Session change in progress'));
    }
    final version = _sessionVersion;
    final pending = _refreshing;
    if (_refreshVersion == version && pending != null) return pending;
    _refreshVersion = version;
    return _refreshing = _refreshTokens().whenComplete(() {
      if (_refreshVersion == version) {
        _refreshing = null;
        _refreshVersion = null;
      }
    });
  }

  Future<bool> _refreshTokens() async {
    if (refreshToken == null || refreshToken!.isEmpty) return false;
    final version = _sessionVersion;
    final resp = await _client.post(
      Uri.parse('$baseUrl/auth/refresh'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'refresh_token': refreshToken}),
    ).timeout(_requestTimeout);
    _checkSession(version);
    if (resp.statusCode == 401) return false;
    if (resp.statusCode != 200) {
      throw ApiException('Could not refresh session', code: resp.statusCode);
    }
    final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
    final data = decoded is Map<String, dynamic> ? decoded['data'] : null;
    if (data is! Map<String, dynamic> ||
        data['access_token'] is! String ||
        (data['access_token'] as String).isEmpty) {
      throw const ApiException('Invalid session response');
    }
    _saveTokensFromResponse(data);
    await onTokensUpdated?.call(accessToken!, refreshToken ?? '');
    return true;
  }

  // ─── INTERNAL HTTP HELPER ─────────────────────────────────────────────────

  Future<Map<String, dynamic>> _requestMap(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool requireObject = false,
  }) async {
    final res = await _request(method, path, body: body);
    if (res is Map<String, dynamic>) return res;
    if (requireObject) throw const ApiException('Expected a JSON object');
    return <String, dynamic>{};
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    if (_savingSession) throw const ApiException('Session change in progress');
    final version = _sessionVersion;
    final sentAccess = accessToken;
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (accessToken != null) 'Authorization': 'Bearer $accessToken',
    };

    var encodedBody = body != null ? jsonEncode(body) : null;
    Future<http.Response> send() {
      switch (method.toUpperCase()) {
        case 'GET':
          return _client.get(uri, headers: headers);
        case 'POST':
          return _client.post(uri, headers: headers, body: encodedBody);
        case 'PUT':
          return _client.put(uri, headers: headers, body: encodedBody);
        case 'DELETE':
          return _client.delete(uri, headers: headers, body: encodedBody);
        default:
          throw ApiException('Unsupported HTTP method: $method');
      }
    }

    var resp = await send().timeout(_requestTimeout);
    // Silent refresh token if 401 Unauthorized
    if (resp.statusCode == 401 && !path.contains('/auth/refresh') && !path.contains('/auth/login')) {
      final refreshed = await _retryAfterUnauthorized(
        version,
        sentAccess,
        forLogout: path == '/auth/logout',
      );
      _checkSession(version);
      if (refreshed && accessToken != null) {
        headers['Authorization'] = 'Bearer $accessToken';
        if (path == '/auth/logout') {
          encodedBody = jsonEncode({'refresh_token': refreshToken});
        }
        resp = await send().timeout(_requestTimeout);
      }
    }

    _checkSession(version);
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(resp.bodyBytes));
    } catch (_) {
      decoded = null;
    }
    if (resp.statusCode >= 400) {
      final code = (decoded is Map<String, dynamic>) ? (decoded['code'] as int? ?? resp.statusCode) : resp.statusCode;
      final msg = (decoded is Map<String, dynamic>) ? (decoded['message'] as String? ?? 'Lỗi kết nối') : 'Lỗi kết nối';
      if (code == 50002 || code == 50003) {
        throw AIModerationException(msg);
      }
      throw ApiException(msg, code: code);
    }

    if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
      return decoded['data'];
    }

    return decoded;
  }

  void _saveTokensFromResponse(dynamic res) {
    if (res is Map<String, dynamic>) {
      if (res['access_token'] != null) {
        accessToken = res['access_token'] as String;
        _extractUserIdFromToken(accessToken!);
      }
      if (res['refresh_token'] != null) {
        refreshToken = res['refresh_token'] as String;
      }
      if (res['user'] is Map<String, dynamic>) {
        final u = res['user'] as Map<String, dynamic>;
        if (u['id'] != null) {
          currentUserId = u['id'] as String;
        }
      }
    }
  }
}
