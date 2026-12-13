import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_instagram_clone/app/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:user_repository/user_repository.dart';

class _Users extends Mock implements UserRepository {}

void main() {
  testWidgets('logout failure offers a manual retry', (tester) async {
    final users = _Users();
    when(() => users.user).thenAnswer((_) => const Stream<User>.empty());
    var attempts = 0;
    when(users.logOut).thenAnswer((_) async {
      if (++attempts == 1) throw Exception('fixture error');
    });
    final bloc = AppBloc(
      user: const User(id: 'fixture'),
      userRepository: users,
    );
    addTearDown(bloc.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              AppSnackbar(key: snackbarKey),
            ],
          ),
        ),
      ),
    );
    bloc.add(const AppLogoutRequested());
    await tester.pumpAndSettle();
    expect(bloc.state.status, AppStatus.authenticated);
    expect(attempts, 1);
    await tester.tap(find.text('Tap to try again.'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}
