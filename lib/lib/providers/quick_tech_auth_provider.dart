import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../core/network/quick_tech_api_client.dart';
import '../data/local/quick_tech_local_store.dart';
import '../data/models/quick_tech_user.dart';
import '../data/remote/quick_tech_auth_repository.dart';
import '../data/remote/quick_tech_token_store.dart';
import 'quick_tech_history_provider.dart';

@immutable
class AuthState {
  const AuthState({this.user, this.busy = false, this.error, this.syncedAt});
  final AppUser? user;
  final bool busy;
  final String? error;
  final DateTime? syncedAt;

  bool get signedIn => user != null;

  AuthState copyWith({AppUser? user, bool clearUser = false, bool? busy, String? error, bool clearError = false, DateTime? syncedAt}) =>
      AuthState(
        user: clearUser ? null : (user ?? this.user),
        busy: busy ?? this.busy,
        error: clearError ? null : (error ?? this.error),
        syncedAt: syncedAt ?? this.syncedAt,
      );
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);

class AuthNotifier extends Notifier<AuthState> {
  late final AuthRepository _repo;
  AuthRepository get repo => _repo;

  @override
  AuthState build() {
    _repo = AuthRepository(TokenStore(), onSessionExpired: () async {
      state = const AuthState(error: 'Session expired. Please sign in again.');
    });
    _restore();
    return const AuthState();
  }

  /// Login is optional: with no stored session the app simply stays local-only.
  Future<void> _restore() async {
    final u = await _repo.restore();
    if (u != null) state = state.copyWith(user: u);
  }

  Future<bool> _run(Future<AppUser> Function() job) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      final u = await job();
      state = AuthState(user: u);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(busy: false, error: e.message);
    } catch (_) {
      state = state.copyWith(busy: false, error: 'Unexpected error');
    }
    return false;
  }

  Future<bool> login(String email, String password) => _run(() => _repo.login(email.trim(), password));

  Future<bool> register(String email, String password, String name) =>
      _run(() => _repo.register(email.trim(), password, name.trim()));

  Future<void> logout() async {
    state = state.copyWith(busy: true);
    await _repo.logout();
    state = const AuthState();
  }

  Future<bool> deleteAccount(String password) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      await _repo.deleteAccount(password);
      state = const AuthState();
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(busy: false, error: e.message);
      return false;
    }
  }

  void clearError() => state = state.copyWith(clearError: true);

  /// Union-merge: uploads everything local, then adds anything the cloud has that the device doesn't.
  /// (Deletions are not propagated between devices in this first version.)
  Future<bool> syncNow() async {
    if (!state.signedIn) return false;
    state = state.copyWith(busy: true, clearError: true);
    try {
      final hist = ref.read(historyProvider.notifier);
      for (final b in Bucket.values) {
        final local = ref.read(historyProvider).of(b);
        await _repo.push(b, local);
        final localIds = local.map((r) => r.id).toSet();
        for (final r in await _repo.pull(b)) {
          if (!localIds.contains(r.id)) await hist.add(b, r);
        }
      }
      state = state.copyWith(busy: false, syncedAt: DateTime.now());
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(busy: false, error: e.message);
      return false;
    }
  }
}
