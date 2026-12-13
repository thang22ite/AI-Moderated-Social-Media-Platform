import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_instagram_clone/app/app.dart';
import 'package:user_repository/user_repository.dart';

part 'app_event.dart';
part 'app_state.dart';

class AppBloc extends Bloc<AppEvent, AppState> {
  AppBloc({
    required User user,
    required UserRepository userRepository,
  }) : _userRepository = userRepository,
       super(
         user.isAnonymous
             ? const AppState.unauthenticated()
             : AppState.authenticated(user),
       ) {
    on<AppLogoutRequested>(_onAppLogoutRequested);
    on<AppUserChanged>(_onUserChanged);

    _userSubscription = userRepository.user.listen(
      _userChanged,
      onError: addError,
    );
  }

  final UserRepository _userRepository;

  StreamSubscription<User>? _userSubscription;
  bool _loggingOut = false;

  void _userChanged(User user) => add(AppUserChanged(user));

  void _onUserChanged(AppUserChanged event, Emitter<AppState> emit) {
    final user = event.user;

    switch (state.status) {
      case AppStatus.onboardingRequired:
      case AppStatus.authenticated:
      case AppStatus.unauthenticated:
        return !user.isAnonymous && user.isNewUser
            ? emit(AppState.onboardingRequired(user))
            : user.isAnonymous
            ? emit(const AppState.unauthenticated())
            : emit(AppState.authenticated(user));
    }
  }

  Future<void> _onAppLogoutRequested(
    AppLogoutRequested event,
    Emitter<AppState> emit,
  ) async {
    if (_loggingOut || state.user.isAnonymous) return;
    _loggingOut = true;
    final userId = state.user.id;
    try {
      await _userRepository.logOut();
      openSnackbar(
        const SnackbarMessage.success(title: 'Logged out successfully'),
      );
    } on Exception {
      openSnackbar(
        SnackbarMessage(
          isError: true,
          title: 'Log out failed',
          description: 'Tap to try again.',
          onTap: () {
            if (!isClosed && state.user.id == userId) {
              add(const AppLogoutRequested());
            }
          },
        ),
      );
    } finally {
      _loggingOut = false;
    }
  }

  @override
  Future<void> close() {
    unawaited(_userSubscription?.cancel());
    return super.close();
  }
}
