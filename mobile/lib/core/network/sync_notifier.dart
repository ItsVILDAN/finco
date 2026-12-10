import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/sync_repository.dart';
import '../../features/auth/auth_notifier.dart';
import 'app_exception.dart';

enum SyncStatus { idle, syncing, success, error }

class SyncState {
  const SyncState({this.status = SyncStatus.idle, this.lastSyncedAt, this.error});

  final SyncStatus status;
  final DateTime? lastSyncedAt;
  final String? error;
}

/// `ref.read(syncNotifierProvider.notifier).syncNow()` — safe to call any
/// time: it is a no-op when signed out, coalesces concurrent calls, and never
/// throws (offline just leaves rows unsynced).
class SyncNotifier extends Notifier<SyncState> {
  Future<bool>? _inFlight;

  @override
  SyncState build() => const SyncState();

  Future<bool> syncNow() {
    if (!ref.read(authStateProvider).isSignedIn) return Future.value(false);
    return _inFlight ??= _run().whenComplete(() => _inFlight = null);
  }

  Future<bool> _run() async {
    state = SyncState(status: SyncStatus.syncing, lastSyncedAt: state.lastSyncedAt);
    try {
      await ref.read(syncRepositoryProvider).syncNow();
      if (ref.mounted) {
        state = SyncState(status: SyncStatus.success, lastSyncedAt: DateTime.now());
      }
      return true;
    } catch (e) {
      if (ref.mounted) {
        state = SyncState(
          status: SyncStatus.error,
          lastSyncedAt: state.lastSyncedAt,
          error: AppException.from(e).message,
        );
      }
      return false;
    }
  }
}

final syncNotifierProvider = NotifierProvider<SyncNotifier, SyncState>(SyncNotifier.new);
