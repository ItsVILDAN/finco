import 'package:finco/core/network/app_exception.dart';
import 'package:finco/core/network/network_providers.dart';
import 'package:finco/data/repositories/assistant_repository.dart';
import 'package:finco/data/repositories/auth_repository.dart';
import 'package:finco/data/repositories/sync_repository.dart';
import 'package:finco/features/auth/auth_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepo extends Mock implements AuthRepository {}

class _MockSyncRepo extends Mock implements SyncRepository {}

class _MockAssistantRepo extends Mock implements AssistantRepository {}

void main() {
  late _MockAuthRepo auth;
  late _MockSyncRepo sync;
  late _MockAssistantRepo assistant;
  const user = AuthUser(id: '1', email: 'me@finco.app');

  ProviderContainer makeContainer() {
    final c = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      syncRepositoryProvider.overrideWithValue(sync),
      assistantRepositoryProvider.overrideWithValue(assistant),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  /// Reads the provider and waits for the async session restore.
  Future<AuthState> settle(ProviderContainer c) async {
    c.read(authStateProvider);
    await pumpEventQueue();
    return c.read(authStateProvider);
  }

  setUp(() {
    auth = _MockAuthRepo();
    sync = _MockSyncRepo();
    assistant = _MockAssistantRepo();
    when(() => sync.syncNow()).thenAnswer((_) async => const SyncReport(pushed: 0, pulled: 0));
    when(() => sync.resetCursor()).thenAnswer((_) async {});
    when(() => assistant.clearCache()).thenAnswer((_) async {});
  });

  test('restores a stored session as signed in', () async {
    when(() => auth.restoreSession()).thenAnswer((_) async => user);
    final state = await settle(makeContainer());
    expect(state.isSignedIn, isTrue);
    expect(state.user!.email, 'me@finco.app');
  });

  test('login success -> signed in and triggers a sync', () async {
    when(() => auth.restoreSession()).thenAnswer((_) async => null);
    when(() => auth.login('me@finco.app', 'secret123')).thenAnswer((_) async => user);
    final c = makeContainer();
    expect((await settle(c)).status, AuthStatus.signedOut);

    final ok = await c.read(authStateProvider.notifier).login(' me@finco.app ', 'secret123');
    await pumpEventQueue();

    expect(ok, isTrue);
    expect(c.read(authStateProvider).user, user);
    verify(() => sync.syncNow()).called(1);
  });

  test('login failure -> stays signed out with the error message', () async {
    when(() => auth.restoreSession()).thenAnswer((_) async => null);
    when(() => auth.login(any(), any())).thenThrow(
        const AppException('Incorrect email or password', kind: AppErrorKind.unauthorized));
    final c = makeContainer();
    await settle(c);

    final ok = await c.read(authStateProvider.notifier).login('me@finco.app', 'wrong');

    final state = c.read(authStateProvider);
    expect(ok, isFalse);
    expect(state.isSignedIn, isFalse);
    expect(state.busy, isFalse);
    expect(state.error, 'Incorrect email or password');
    verifyNever(() => sync.syncNow());
  });

  test('logout and session expiry sign the user out', () async {
    when(() => auth.restoreSession()).thenAnswer((_) async => user);
    when(() => auth.logout()).thenAnswer((_) async {});
    final c = makeContainer();
    expect((await settle(c)).isSignedIn, isTrue);

    await c.read(authStateProvider.notifier).logout();
    expect(c.read(authStateProvider).status, AuthStatus.signedOut);
    verify(() => auth.logout()).called(1);
    verify(() => sync.resetCursor()).called(1);

    // Expiry broadcast by the interceptor (refresh rejected).
    when(() => auth.login(any(), any())).thenAnswer((_) async => user);
    await c.read(authStateProvider.notifier).login('me@finco.app', 'secret123');
    c.read(sessionEventsProvider).notifyExpired();
    await pumpEventQueue();
    expect(c.read(authStateProvider).isSignedIn, isFalse);
    expect(c.read(authStateProvider).error, contains('expired'));
  });
}
