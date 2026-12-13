import 'dart:io' show File;

import 'package:database_client/database_client.dart';
import 'package:shared/shared.dart';
import 'package:user_repository/user_repository.dart';

/// {@template posts_repository}
/// A package that manages posts flow.
/// {@endtemplate}
class PostsRepository implements PostsBaseRepository {
  /// {@macro posts_repository}
  const PostsRepository({required DatabaseClient databaseClient})
    : _databaseClient = databaseClient;

  final DatabaseClient _databaseClient;

  Future<String> uploadMedia(File file) => _databaseClient.uploadMedia(file);

  Future<String> uploadMediaBytes({
    required List<int> bytes,
    required String filename,
  }) => _databaseClient.uploadMediaBytes(bytes: bytes, filename: filename);

  @override
  Future<List<Post>> getPage({
    required int offset,
    required int limit,
    bool onlyReels = false,
  }) => _databaseClient.getPage(
    offset: offset,
    limit: limit,
    onlyReels: onlyReels,
  );

  Future<({List<Post> items, bool hasMore})> getFeedPage({
    required int offset,
    required int limit,
    bool onlyReels = false,
  }) => _databaseClient.getFeedPage(
    offset: offset,
    limit: limit,
    onlyReels: onlyReels,
  );

  /// Recommended posts fetched from the backend.
  Future<List<Post>> getRecommendedPosts({
    int offset = 0,
    int limit = 20,
  }) => _databaseClient.getRecommendedPosts(
    offset: offset,
    limit: limit,
  );

  @override
  Stream<List<Post>> watchFeedPosts({int limit = 30, int offset = 0}) =>
      _databaseClient.watchFeedPosts(limit: limit, offset: offset);

  @override
  Future<void> like({
    required String id,
    bool post = true,
  }) => _databaseClient.like(id: id, post: post);

  @override
  Future<bool> toggleSavePost({required String id}) =>
      _databaseClient.toggleSavePost(id: id);

  @override
  Future<List<Post>> getSavedPosts({int limit = 20, int offset = 0}) =>
      _databaseClient.getSavedPosts(limit: limit, offset: offset);

  @override
  Future<Post?> createPost({
    required String id,
    required String caption,
    required String media,
  }) => _databaseClient.createPost(
    id: id,
    caption: caption,
    media: media,
  );

  @override
  Future<String?> deletePost({required String id}) =>
      _databaseClient.deletePost(id: id);

  @override
  Stream<bool> isLiked({
    required String id,
    String? userId,
    bool post = true,
  }) => _databaseClient.isLiked(id: id, userId: userId, post: post);

  @override
  Stream<int> likesOf({required String id, bool post = true}) =>
      _databaseClient.likesOf(id: id, post: post);

  @override
  Stream<int> postsAmountOf({required String userId}) =>
      _databaseClient.postsAmountOf(userId: userId);

  @override
  Stream<List<Post>> postsOf({String? userId}) =>
      _databaseClient.postsOf(userId: userId);

  @override
  Future<Post?> updatePost({
    required String id,
    String? caption,
  }) => _databaseClient.updatePost(id: id, caption: caption);

  @override
  Future<List<Post>> searchPosts({
    required String query,
    int limit = 30,
    int offset = 0,
  }) => _databaseClient.searchPosts(
        query: query,
        limit: limit,
        offset: offset,
      );

  @override
  Stream<int> commentsAmountOf({required String postId}) =>
      _databaseClient.commentsAmountOf(postId: postId);

  @override
  Stream<List<Comment>> commentsOf({required String postId}) =>
      _databaseClient.commentsOf(postId: postId);

  @override
  Future<void> createComment({
    required String content,
    required String postId,
    required String userId,
    String? repliedToCommentId,
  }) => _databaseClient.createComment(
    content: content,
    postId: postId,
    userId: userId,
    repliedToCommentId: repliedToCommentId,
  );

  @override
  Future<void> deleteComment({required String id}) =>
      _databaseClient.deleteComment(id: id);

  @override
  Future<void> createReport({
    required String reporterId,
    required String targetType,
    required String targetId,
    required String reason,
    String? description,
  }) => _databaseClient.createReport(
    reporterId: reporterId,
    targetType: targetType,
    targetId: targetId,
    reason: reason,
    description: description,
  );

  @override
  Stream<List<Comment>> repliedCommentsOf({required String commentId}) =>
      _databaseClient.repliedCommentsOf(commentId: commentId);

  @override
  Future<void> sharePost({
    required String id,
    required User sender,
    required User receiver,
    required Message sharedPostMessage,
    Message? message,
    PostAuthor? postAuthor,
  }) => _databaseClient.sharePost(
    id: id,
    sender: sender,
    sharedPostMessage: sharedPostMessage,
    message: message,
    receiver: receiver,
    postAuthor: postAuthor,
  );

  @override
  Future<Post?> getPostBy({required String id}) =>
      _databaseClient.getPostBy(id: id);

  @override
  Future<List<User>> getPostLikers({
    required String postId,
    int limit = 30,
    int offset = 0,
  }) => _databaseClient.getPostLikers(
    postId: postId,
    limit: limit,
    offset: offset,
  );

  @override
  Future<List<User>> getPostLikersInFollowings({
    required String postId,
    int limit = 3,
    int offset = 0,
  }) => _databaseClient.getPostLikersInFollowings(
    postId: postId,
    limit: limit,
    offset: offset,
  );
}
