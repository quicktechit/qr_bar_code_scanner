import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../core/network/quick_tech_api_client.dart';
import '../data/local/quick_tech_local_store.dart';
import '../data/models/quick_tech_qr_record.dart';
import '../data/remote/quick_tech_auth_repository.dart';
import 'quick_tech_auth_provider.dart';
import 'quick_tech_history_provider.dart';
import 'quick_tech_settings_provider.dart';

@immutable
class SyncState {
  const SyncState({this.busy = false, this.error, this.lastSyncedAt});
  final bool busy;
  final String? error;
  final DateTime? lastSyncedAt;

  SyncState copyWith({bool? busy, String? error, bool clearError = false, DateTime? lastSyncedAt}) => SyncState(
        busy: busy ?? this.busy,
        error: clearError ? null : (error ?? this.error),
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      );
}

final syncProvider = NotifierProvider<SyncNotifier, SyncState>(SyncNotifier.new);

/// Cloud sync for history + preferences. Local-first: the app never waits for it.
///
///  * Manual:     [syncNow] (Settings > Sync History Now) - union merge, local wins on conflicts.
///  * Automatic:  while signed in and Settings.autoSync is on, local changes are pushed in the
///                background (debounced), deletes are sent immediately, preferences are pushed on change.
///  * Sign-in:    one silent sync, and cloud preferences (if any) are applied.
///
/// Known limitation: a delete made while offline is not retried, so the record can come back on the next sync.
class SyncNotifier extends Notifier<SyncState> {
  static const _debounce = Duration(seconds: 2);

  Timer? _timer;
  bool _settingsDirty = false;
  final Map<Bucket, Map<String, QrRecord>> _dirty = {for (final b in Bucket.values) b: {}};
  // What the cloud is known to hold (id -> fingerprint). Prevents echoing pulled records back up.
  final Map<Bucket, Map<String, String>> _known = {for (final b in Bucket.values) b: {}};

  AuthRepository get _repo => ref.read(authProvider.notifier).repo;
  bool get _enabled => ref.read(authProvider).signedIn && ref.read(settingsProvider).autoSync;

  @override
  SyncState build() {
    ref.listen<HistoryState>(historyProvider, _onHistory);
    ref.listen<AppSettings>(settingsProvider, _onSettings);
    ref.listen<AuthState>(authProvider, (prev, next) {
      if (next.signedIn && prev?.signedIn != true) {
        syncNow(applyCloudSettings: true, silent: true);
      } else if (!next.signedIn) {
        _reset();
      }
    });
    ref.onDispose(() => _timer?.cancel());
    return const SyncState();
  }

  void _reset() {
    _timer?.cancel();
    _settingsDirty = false;
    for (final b in Bucket.values) {
      _dirty[b]!.clear();
      _known[b]!.clear();
    }
    state = const SyncState();
  }

  static String _fp(QrRecord r) =>
      '${r.title}|${r.isFavorite}|${r.content}|${r.style == null ? '' : jsonEncode(r.style!.toJson())}';

  // ---------------- automatic ----------------
  void _onHistory(HistoryState? prev, HistoryState next) {
    if (prev == null || !_enabled) return;
    for (final b in Bucket.values) {
      final before = {for (final r in prev.of(b)) r.id: r};
      final after = {for (final r in next.of(b)) r.id: r};

      final removed = before.keys.where((id) => !after.containsKey(id)).toList();
      if (removed.length > 5 && after.isEmpty) {
        _quiet(() => _repo.clearRemote(b));
        _known[b]!.clear();
        _dirty[b]!.clear();
      } else {
        for (final id in removed) {
          _known[b]!.remove(id);
          _dirty[b]!.remove(id);
          _quiet(() => _repo.deleteRemote(b, id));
        }
      }

      for (final r in after.values) {
        final old = before[r.id];
        final changedLocally = old == null || _fp(old) != _fp(r);
        if (changedLocally && _known[b]![r.id] != _fp(r)) _dirty[b]![r.id] = r;
      }
    }
    _schedule();
  }

  void _onSettings(AppSettings? prev, AppSettings next) {
    if (prev == null || !_enabled) return;
    if (prev.darkMode != next.darkMode ||
        prev.lang != next.lang ||
        prev.vibrate != next.vibrate ||
        prev.beep != next.beep ||
        prev.analyticsEnabled != next.analyticsEnabled) {
      _settingsDirty = true;
      _schedule();
    }
  }

  void _schedule() {
    final pending = _settingsDirty || _dirty.values.any((m) => m.isNotEmpty);
    if (!pending) return;
    _timer?.cancel();
    _timer = Timer(_debounce, _flush);
  }

  Future<void> _flush() async {
    if (!_enabled) return;
    try {
      for (final b in Bucket.values) {
        if (_dirty[b]!.isEmpty) continue;
        final batch = _dirty[b]!.values.toList();
        await _repo.push(b, batch);
        for (final r in batch) {
          _known[b]![r.id] = _fp(r);
          // Only drop it from the queue if it wasn't edited again while uploading.
          if (_dirty[b]![r.id] == r) _dirty[b]!.remove(r.id);
        }
      }
      if (_settingsDirty) {
        _settingsDirty = false;
        await _repo.pushSettings(ref.read(settingsProvider));
      }
      state = state.copyWith(lastSyncedAt: DateTime.now(), clearError: true);
    } on ApiException catch (e) {
      // Stays queued; retried on the next change or manual sync.
      state = state.copyWith(error: e.message);
    }
  }

  Future<void> _quiet(Future<void> Function() job) async {
    try {
      await job();
    } catch (_) {}
  }

  // ---------------- manual / on sign-in ----------------
  /// [applyCloudSettings]: true right after sign-in so a new phone picks up the saved preferences.
  Future<bool> syncNow({bool applyCloudSettings = false, bool silent = false}) async {
    if (!ref.read(authProvider).signedIn || state.busy) return false;
    _timer?.cancel();
    state = state.copyWith(busy: true, clearError: true);
    try {
      final hist = ref.read(historyProvider.notifier);
      for (final b in Bucket.values) {
        final local = ref.read(historyProvider).of(b);
        await _repo.push(b, local);
        _dirty[b]!.clear();
        for (final r in local) {
          _known[b]![r.id] = _fp(r);
        }
        final localIds = local.map((r) => r.id).toSet();
        for (final r in await _repo.pull(b)) {
          if (localIds.contains(r.id)) continue;
          _known[b]![r.id] = _fp(r); // mark as already in the cloud *before* it triggers _onHistory
          await hist.add(b, r);
        }
      }

      final cloud = await _repo.pullSettings();
      if (applyCloudSettings && cloud.isNotEmpty) {
        ref.read(settingsProvider.notifier).applyRemote(cloud);
      } else {
        await _repo.pushSettings(ref.read(settingsProvider));
      }
      _settingsDirty = false;

      state = state.copyWith(busy: false, lastSyncedAt: DateTime.now());
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(busy: false, error: silent ? null : e.message);
      return false;
    }
  }
}
