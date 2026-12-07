import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../data/local/quick_tech_local_store.dart';
import '../data/models/quick_tech_qr_record.dart';
import 'quick_tech_core_providers.dart';

@immutable
class HistoryState {
  const HistoryState({this.scanned = const [], this.generated = const []});
  final List<QrRecord> scanned;
  final List<QrRecord> generated;

  List<QrRecord> of(Bucket b) => b == Bucket.scanned ? scanned : generated;

  HistoryState with_(Bucket b, List<QrRecord> list) => b == Bucket.scanned
      ? HistoryState(scanned: list, generated: generated)
      : HistoryState(scanned: scanned, generated: list);

  /// Most recent items from both lists, newest first (Home screen).
  List<QrRecord> recent([int n = 4]) {
    final all = [...scanned, ...generated]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return all.take(n).toList();
  }
}

final historyProvider = NotifierProvider<HistoryNotifier, HistoryState>(HistoryNotifier.new);

class HistoryNotifier extends Notifier<HistoryState> {
  LocalStore get _store => ref.read(localStoreProvider);

  @override
  HistoryState build() => HistoryState(
        scanned: _store.readAll(Bucket.scanned),
        generated: _store.readAll(Bucket.generated),
      );

  Future<void> add(Bucket b, QrRecord r) async {
    final current = state.of(b);
    final existingIndex = current.indexWhere((item) => item.content == r.content && item.type == r.type);

    if (existingIndex != -1) {
      final existing = current[existingIndex];
      final updated = existing.copyWith(
        createdAt: r.createdAt,
        source: r.source,
        format: r.format ?? existing.format,
      );
      final updatedList = [updated, ...current.where((item) => item.id != existing.id)];
      state = state.with_(b, updatedList);
      await _store.put(b, updated);
    } else {
      state = state.with_(b, [r, ...current]);
      await _store.put(b, r);
    }
  }

  Future<void> toggleFavorite(Bucket b, String id) async {
    QrRecord? updated;
    final list = [
      for (final r in state.of(b))
        if (r.id == id) (updated = r.copyWith(isFavorite: !r.isFavorite)) else r,
    ];
    if (updated == null) return;
    state = state.with_(b, list);
    await _store.put(b, updated);
    ref.read(analyticsProvider).favoriteToggled(added: updated.isFavorite);
  }

  Future<void> delete(Bucket b, String id) async {
    state = state.with_(b, state.of(b).where((r) => r.id != id).toList());
    await _store.delete(b, id);
  }

  Future<void> rename(String id, String title) async {
    QrRecord? updated;
    final list = [
      for (final r in state.generated)
        if (r.id == id) (updated = r.copyWith(title: title)) else r,
    ];
    if (updated == null) return;
    state = state.with_(Bucket.generated, list);
    await _store.put(Bucket.generated, updated);
  }

  Future<void> updateStyle(String id, QrStyle style) async {
    QrRecord? updated;
    final list = [
      for (final r in state.generated)
        if (r.id == id) (updated = r.copyWith(style: style)) else r,
    ];
    if (updated == null) return;
    state = state.with_(Bucket.generated, list);
    await _store.put(Bucket.generated, updated);
  }

  Future<void> clear(Bucket b) async {
    state = state.with_(b, const []);
    await _store.clear(b);
  }

  /// Clears only the favourite flag on every record ("Clear All" on Favorites tab).
  Future<void> clearFavorites() async {
    for (final b in Bucket.values) {
      final list = <QrRecord>[];
      for (final r in state.of(b)) {
        if (r.isFavorite) {
          final u = r.copyWith(isFavorite: false);
          list.add(u);
          await _store.put(b, u);
        } else {
          list.add(r);
        }
      }
      state = state.with_(b, list);
    }
  }
}
