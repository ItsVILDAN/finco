import 'package:finco/data/repositories/auth_repository.dart';
import 'package:finco/features/auth/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepo extends Mock implements AuthRepository {}

void main() {
  test('validators', () {
    expect(validateEmail(''), isNotNull);
    expect(validateEmail('nope'), isNotNull);
    expect(validateEmail('a@b.co'), isNull);
    expect(validatePassword('short', registering: true), isNotNull);
    expect(validatePassword('longenough', registering: true), isNull);
    expect(validatePassword('short'), isNull);
  });

  testWidgets('shows validation errors and does not call the repository', (tester) async {
    final repo = _MockAuthRepo();
    when(() => repo.restoreSession()).thenAnswer((_) async => null);
    await tester.pumpWidget(ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: LoginScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('login_email')), 'not-an-email');
    await tester.tap(find.byKey(const Key('login_submit')));
    await tester.pump();

    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    verifyNever(() => repo.login(any(), any()));
  });

  testWidgets('signed in shows email and sign out', (tester) async {
    final repo = _MockAuthRepo();
    when(() => repo.restoreSession())
        .thenAnswer((_) async => const AuthUser(id: '1', email: 'me@finco.app'));
    await tester.pumpWidget(ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: LoginScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('me@finco.app'), findsOneWidget);
    expect(find.byKey(const Key('sign_out')), findsOneWidget);
  });
}
