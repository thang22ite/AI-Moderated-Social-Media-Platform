import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:shared/shared.dart';
import 'package:stories_repository/stories_repository.dart';
import 'package:user_repository/user_repository.dart';

part 'stories_event.dart';
part 'stories_state.dart';

class StoriesBloc extends Bloc<StoriesEvent, StoriesState> {
  StoriesBloc({
    required StoriesRepository storiesRepository,
  }) : _storiesRepository = storiesRepository,
       super(const StoriesState.initial()) {
    on<StoriesFetchUserFollowingsStories>(_onStoriesFetchUserFollowingsStories);
    on<StoriesStorySeen>(_onStoriesStorySeen);
    on<StoriesStoryDeleteRequested>(_onStoriesStoryDeleteRequested);
  }

  final StoriesRepository _storiesRepository;

  Future<void> _onStoriesFetchUserFollowingsStories(
    StoriesFetchUserFollowingsStories event,
    Emitter<StoriesState> emit,
  ) async {
    try {
      final groups = await _storiesRepository.getGroupedStories();
      final users = groups
          .where((g) => !g.isMe && g.user.id.isNotEmpty)
          .map((g) => g.user)
          .toList();
      emit(state.copyWith(users: users, status: StoriesStatus.success));
    } catch (error, stackTrace) {
      addError(error, stackTrace);
      emit(state.copyWith(status: StoriesStatus.failure));
    }
  }

  Future<void> _onStoriesStorySeen(
    StoriesStorySeen event,
    Emitter<StoriesState> emit,
  ) async {
    try {
      await _storiesRepository.setUserStorySeen(
        story: event.story,
        userId: event.userId,
      );
      emit(state.copyWith(status: StoriesStatus.success));
    } catch (error, stackTrace) {
      addError(error, stackTrace);
      emit(state.copyWith(status: StoriesStatus.failure));
    }
  }

  Future<void> _onStoriesStoryDeleteRequested(
    StoriesStoryDeleteRequested event,
    Emitter<StoriesState> emit,
  ) async {
    try {
      await _storiesRepository.deleteStory(id: event.id);
      event.onStoryDeleted?.call();
    } catch (error, stackTrace) {
      addError(error, stackTrace);
      emit(state.copyWith(status: StoriesStatus.failure));
    }
  }
}
