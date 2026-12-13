import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:database_client/database_client.dart';
import 'package:shared/shared.dart';
import 'package:stories_repository/stories_repository.dart';
import 'package:user_repository/user_repository.dart' show User;

/// {@template stories_repository}
/// A repository that manages stories data flow via Go Backend.
/// {@endtemplate}
class StoriesRepository extends StoriesBaseRepository {
  /// {@macro stories_repository}
  const StoriesRepository({
    required DatabaseClient databaseClient,
  }) : _databaseClient = databaseClient;

  final DatabaseClient _databaseClient;

  @override
  Future<void> createStory({
    required User author,
    required StoryContentType contentType,
    required String contentUrl,
    String? id,
    int? duration,
  }) => _databaseClient.createStory(
    id: id,
    author: author,
    contentType: contentType,
    contentUrl: contentUrl,
    duration: duration,
  );

  @override
  Future<String> uploadStoryMedia({
    required String storyId,
    required File imageFile,
    required Uint8List imageBytes,
  }) => _databaseClient.uploadStoryMedia(
    storyId: storyId,
    imageFile: imageFile,
    imageBytes: imageBytes,
  );

  Future<String> uploadMediaBytes({
    required List<int> bytes,
    required String filename,
  }) => _databaseClient.uploadMediaBytes(bytes: bytes, filename: filename);

  @override
  Future<void> deleteStory({required String id}) =>
      _databaseClient.deleteStory(id: id);

  @override
  Stream<List<Story>> getStories({
    required String userId,
    bool includeAuthor = true,
  }) =>
      _databaseClient.getStories(userId: userId, includeAuthor: includeAuthor);

  Future<List<({User user, List<Story> stories, bool isMe, bool hasUnseen})>>
      getGroupedStories() => _databaseClient.getGroupedStories();

  @override
  Stream<List<Story>> getArchivedStories({
    required String userId,
  }) =>
      _databaseClient.getArchivedStories(userId: userId);

  /// Streams stories for [authorId] with server-computed `seen` status.
  Stream<List<Story>> mergedStories({
    required String authorId,
    String? userId,
  }) => getStories(userId: authorId, includeAuthor: false).asBroadcastStream();

  /// Syncs story view state with backend `story_views`.
  Future<void> setUserStorySeen({
    required Story story,
    required String userId,
  }) => _databaseClient.recordStoryView(storyId: story.id);

  Future<void> recordStoryView({required String storyId}) =>
      _databaseClient.recordStoryView(storyId: storyId);
}
