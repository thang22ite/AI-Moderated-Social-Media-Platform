import 'dart:io';

import 'package:authentication_client/authentication_client.dart';
import 'package:database_client/database_client.dart';
import 'package:user_repository/user_repository.dart';

/// {@template user_repository}
/// A package that manages user flow.
/// {@endtemplate}
class UserRepository implements UserBaseRepository {
  /// {@macro user_repository}
  const UserRepository({
    required DatabaseClient databaseClient,
    required AuthenticationClient authenticationClient,
  })  : _databaseClient = databaseClient,
        _authenticationClient = authenticationClient;

  final DatabaseClient _databaseClient;
  final AuthenticationClient _authenticationClient;

  /// Underlying [DatabaseClient] instance.
  DatabaseClient get databaseClient => _databaseClient;

  /// Stream of [User] which will emit the current user when
  /// the authentication state changes.
  Stream<User> get user => _authenticationClient.user
      .map((user) => User.fromAuthenticationUser(authenticationUser: user))
      .asBroadcastStream();

  /// Signs out the current user which will emit
  /// [User.anonymous] from the [user] Stream.
  ///
  /// Throws a [LogOutFailure] if an exception occurs.
  Future<void> logOut() async {
    try {
      await _authenticationClient.logOut();
    } on LogOutFailure {
      rethrow;
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(LogOutFailure(error), stackTrace);
    }
  }

  /// Logins in with the provided [password].
  Future<void> logInWithPassword({
    required String password,
    String? email,
    String? phone,
  }) async {
    try {
      await _authenticationClient.logInWithPassword(
        email: email,
        phone: phone,
        password: password,
      );
    } on LogInWithPasswordFailure {
      rethrow;
    } on LogInWithPasswordCanceled {
      rethrow;
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(LogInWithPasswordFailure(error), stackTrace);
    }
  }

  /// Sign up with the provided [password].
  Future<void> signUpWithPassword({
    required String password,
    required String fullName,
    required String username,
    String? avatarUrl,
    String? email,
    String? phone,
    String? pushToken,
  }) async {
    try {
      await _authenticationClient.signUpWithPassword(
        email: email,
        phone: phone,
        password: password,
        fullName: fullName,
        username: username,
        avatarUrl: avatarUrl,
        pushToken: pushToken,
      );
    } on SignUpWithPasswordFailure {
      rethrow;
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(SignUpWithPasswordFailure(error), stackTrace);
    }
  }

  @override
  String? get currentUserId => _databaseClient.currentUserId;

  @override
  Stream<User> profile({required String id}) => _databaseClient.profile(id: id);

  @override
  Stream<int> followersCountOf({required String userId}) =>
      _databaseClient.followersCountOf(userId: userId);

  @override
  Stream<int> followingsCountOf({required String userId}) =>
      _databaseClient.followingsCountOf(userId: userId);

  @override
  Future<List<User>> getFollowers({String? userId}) =>
      _databaseClient.getFollowers(userId: userId);

  @override
  Future<List<User>> getFollowings({String? userId}) =>
      _databaseClient.getFollowings(userId: userId);

  @override
  Future<void> follow({
    required String followToId,
    String? followerId,
  }) =>
      _databaseClient.follow(
        followToId: followToId,
        followerId: followerId,
      );

  @override
  Future<void> removeFollower({required String id}) =>
      _databaseClient.removeFollower(id: id);

  @override
  Future<void> unfollow({required String unfollowId, String? unfollowerId}) =>
      _databaseClient.unfollow(
        unfollowId: unfollowId,
        unfollowerId: unfollowerId,
      );

  @override
  Future<bool> isFollowed({
    required String userId,
    String? followerId,
  }) =>
      _databaseClient.isFollowed(followerId: followerId, userId: userId);

  @override
  Stream<bool> followingStatus({
    required String userId,
    String? followerId,
  }) =>
      _databaseClient.followingStatus(followerId: followerId, userId: userId);

  @override
  Future<void> updateUser({
    String? fullName,
    String? email,
    String? username,
    String? bio,
    String? avatarUrl,
    String? pushToken,
  }) =>
      _databaseClient.updateUser(
        fullName: fullName,
        email: email,
        username: username,
        bio: bio,
        avatarUrl: avatarUrl,
        pushToken: pushToken,
      );

  @override
  Future<List<User>> searchUsers({
    required int limit,
    required int offset,
    required String? query,
    String? userId,
    String? excludeUserIds,
  }) =>
      _databaseClient.searchUsers(
        userId: userId,
        limit: limit,
        offset: offset,
        query: query,
        excludeUserIds: excludeUserIds,
      );

  @override
  Stream<List<User>> followers({required String userId}) =>
      _databaseClient.followers(userId: userId);

  Future<String> uploadAvatar(File avatarFile) =>
      _databaseClient.uploadMedia(avatarFile);

  Future<String> uploadAvatarBytes({
    required List<int> bytes,
    required String filename,
  }) =>
      _databaseClient.uploadMediaBytes(bytes: bytes, filename: filename);

  /// Suggested users fetched from the backend.
  Future<List<User>> getSuggestedUsers({int limit = 15, int offset = 0}) =>
      _databaseClient.getSuggestedUsers(limit: limit, offset: offset);
}