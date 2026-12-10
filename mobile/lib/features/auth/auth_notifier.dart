import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/app_exception.dart';
import '../../core/network/network_providers.dart';
import '../../core/network/sync_notifier.dart';
import '../../data/repositories/assistant_repository.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/sync_repository.dart';

export '../../data/repositories/auth_repository.dart' show AuthUser;

enum AuthStatus {
  /// Still reading the stored session at startup.
  unknown,
  signedOut,
  signedIn,
}

class AuthState {
  const AuthState({required this.status, this.user, this.busy = false, this.error});

  const AuthState.unknown() : this(status: AuthStatus.unknown);
  const AuthState.signedOut({String? error}) : this(status: AuthStatus.signedOut, error: error);
  const AuthState.signedIn(AuthUser user) : this(status: AuthStatus.signedIn, user: user);

  final AuthStatus status;
  final AuthUser? user;

  /// A login/register/logout request is in flight.
  final bool busy;

  /// Last error message to show on the login form.
  final String? error;

  bool get isSignedIn => status == AuthStatus.signedIn && user != null;

  AuthState copyWith({bool? busy, String? Function()? error}) => AuthState(
        status: status,
        user: user,
        busy: busy ?? this.busy,
        error: error != null ? error() : this.error,
      );
}

/// Global auth state. Read `ref.watch(authStateProvider).isSignedIn` /
/// `.user?.email` anywhere in the app.
class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    final sub = ref.read(sessionEventsProvider).onExpired.listen((_) {
      if (ref.mounted && state.isSignedIn) {
        state = const AuthState.signedOut(error: 'Your session has expired. Please sign in again.');
      }
    });
    ref.onDispose(sub.cancel);
    unawaited(_restore());
    return const AuthState.unknown();
  }

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  Future<void> _restore() async {
    AuthUser? user;
    try {
      user = await _repo.restoreSession();
    } catch (_) {
      user = null;
    }
    if (!ref.mounted || state.status != AuthStatus.unknown) return;
    state = user == null ? const AuthState.signedOut() : AuthState.signedIn(user);
  }

  Future<bool> login(String email, String password) =>
      _authenticate(() => _repo.login(email.trim(), password));

  Future<bool> register(String email, String password) =>
      _authenticate(() => _repo.register(email.trim(), password));

  Future<bool> _authenticate(Future<AuthUser> Function() action) async {
    if (state.busy) return false;
    state = state.copyWith(busy: true, error: () => null);
    try {
      final user = await action();
      if (!ref.mounted) return true;
      state = AuthState.signedIn(user);
      // Fire and forget; sync failures never affect sign-in.
      unawaited(ref.read(syncNotifierProvider.notifier).syncNow());
      return true;
    } catch (e) {
      if (ref.mounted) {
        state = state.copyWith(busy: false, error: () => AppException.from(e).message);
      }
      return false;
    }
  }

  Future<void> logout() async {
    state = state.copyWith(busy: true, error: () => null);
    try {
      await _repo.logout();
      await ref.read(syncRepositoryProvider).resetCursor();
      await ref.read(assistantRepositoryProvider).clearCache();
    } catch (_) {
      // Local session is cleared by the repository regardless.
    }
    if (ref.mounted) state = const AuthState.signedOut();
  }

  void clearError() {
    if (state.error != null) state = state.copyWith(error: () => null);
  }
}

final authStateProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);
