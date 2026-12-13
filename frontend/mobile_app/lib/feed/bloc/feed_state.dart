part of 'feed_bloc.dart';

enum FeedStatus {
  initial,
  loading,
  populated,
  failure;

  bool get isLoading => this == loading;
  bool get isPopulated => this == populated;
  bool get isFailure => this == failure;
}

@immutable
class FeedState extends Equatable {
  const FeedState._({
    required this.status,
    required this.feed,
    this.hasMoreRecommended = true,
  });

  const FeedState.initial()
    : this._(
        status: FeedStatus.initial,
        feed: const Feed.empty(),
        hasMoreRecommended: true,
      );

  final Feed feed;
  final FeedStatus status;
  final bool hasMoreRecommended;

  FeedState loading() => copyWith(status: FeedStatus.loading);
  FeedState populated({Feed? feed, bool? hasMoreRecommended}) => copyWith(
    status: FeedStatus.populated,
    feed: feed,
    hasMoreRecommended: hasMoreRecommended,
  );
  FeedState failure() => copyWith(status: FeedStatus.failure);

  FeedState copyWith({
    Feed? feed,
    FeedStatus? status,
    bool? hasMoreRecommended,
  }) {
    return FeedState._(
      feed: feed ?? this.feed,
      status: status ?? this.status,
      hasMoreRecommended: hasMoreRecommended ?? this.hasMoreRecommended,
    );
  }

  @override
  List<Object> get props => [feed, status, hasMoreRecommended];
}