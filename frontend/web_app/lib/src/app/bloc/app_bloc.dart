import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:user_repository/user_repository.dart';

// --- Events ---
sealed class AppEvent extends Equatable {
  const AppEvent();

  @override
  List<Object> get props => [];
}

final class AppLogoutRequested extends AppEvent {
  const AppLogoutRequested();
}

final class AppUserChanged extends AppEvent {
  const AppUserChanged(this.user);

  final User user;

  @override
  List<Object> get props => [user];
}

// --- Status & State ---
enum AppStatus {
  authenticated,
  unauthenticated,
}

class AppState extends Equatable {
  const AppState({required this.status, this.user = User.anonymous, this.logoutFailed = false});

  const AppState.authenticated(User user)
      : this(status: AppStatus.authenticated, user: user);

  const AppState.unauthenticated()
      : this(status: AppStatus.unauthenticated, user: User.anonymous);

  final AppStatus status;
  final User user;
  final bool logoutFailed;

  AppState copyWith({User? user, AppStatus? status}) {
    return AppState(user: user ?? this.user, status: status ?? this.status);
  }

  @override
  List<Object> get props => [status, user, logoutFailed];
}

// --- Bloc ---
class AppBloc extends Bloc<AppEvent, AppState> {
  AppBloc({
    required User user,
    required UserRepository userRepository,
  })  : _userRepository = userRepository,
        super(
          user.isAnonymous
              ? const AppState.unauthenticated()
              : AppState.authenticated(user),
        ) {
    on<AppLogoutRequested>(_onAppLogoutRequested);
    on<AppUserChanged>(_onUserChanged);

    _userSubscription = _userRepository.user.listen(
      (user) => add(AppUserChanged(user)),
      onError: addError,
    );
  }

  final UserRepository _userRepository;
  StreamSubscription<User>? _userSubscription;
  bool _loggingOut = false;

  void _onUserChanged(AppUserChanged event, Emitter<AppState> emit) {
    final user = event.user;
    if (user.isAnonymous) {
      emit(const AppState.unauthenticated());
    } else {
      emit(AppState.authenticated(user));
    }
  }

  Future<void> _onAppLogoutRequested(
    AppLogoutRequested event,
    Emitter<AppState> emit,
  ) async {
    if (_loggingOut || state.user.isAnonymous) return;
    _loggingOut = true;
    final user = state.user;
    if (state.logoutFailed) emit(AppState.authenticated(user));
    try {
      await _userRepository.logOut();
    } catch (_) {
      if (state.user.id == user.id) {
        emit(AppState(status: state.status, user: user, logoutFailed: true));
      }
    } finally {
      _loggingOut = false;
    }
  }

  @override
  Future<void> close() {
    _userSubscription?.cancel();
    return super.close();
  }
}
