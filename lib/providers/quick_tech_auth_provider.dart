import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../core/network/quick_tech_api_client.dart';
import '../data/models/quick_tech_user.dart';
import '../data/remote/quick_tech_auth_repository.dart';
import '../data/remote/quick_tech_token_store.dart';

@immutable
class AuthState {
  const AuthState({this.user, this.busy = false, this.error});
  final AppUser? user;
  final bool busy;
  final String? error;

  bool get signedIn => user != null;

  AuthState copyWith({AppUser? user, bool clearUser = false, bool? busy, String? error, bool clearError = false}) =>
      AuthState(
        user: clearUser ? null : (user ?? this.user),
        busy: busy ?? this.busy,
        error: clearError ? null : (error ?? this.error),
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
    if (u == null) return;
    state = state.copyWith(user: u);
    // Refresh the profile in the background (also validates the session; a dead session signs out).
    try {
      state = state.copyWith(user: await _repo.fetchMe());
    } catch (_) {}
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

  Future<void> logoutAll() async {
    state = state.copyWith(busy: true);
    await _repo.logoutAll();
    state = const AuthState();
  }

  Future<bool> updateName(String name) async {
    try {
      state = state.copyWith(user: await _repo.updateProfile(name.trim()), clearError: true);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
      return false;
    }
  }

  Future<bool> changePassword(String current, String next) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      await _repo.changePassword(current, next);
      state = state.copyWith(busy: false);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(busy: false, error: e.message);
      return false;
    }
  }

  void clearError() => state = state.copyWith(clearError: true);
}
