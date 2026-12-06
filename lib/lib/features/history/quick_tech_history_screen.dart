import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import '../../core/theme/quick_tech_app_theme.dart';
import '../../core/utils/quick_tech_actions.dart';
import '../../data/local/quick_tech_local_store.dart';
import '../../data/models/quick_tech_qr_record.dart';
import '../../providers/quick_tech_core_providers.dart';
import '../../providers/quick_tech_history_provider.dart';
import '../../widgets/quick_tech_common.dart';
import '../create/quick_tech_create_flow.dart';
import '../scan/quick_tech_scan_result_sheet.dart';

enum _HistoryTab { scanned, generated, favorites }

const _filters = <QrType?>[null, QrType.url, QrType.wifi, QrType.contact, QrType.text, QrType.barcode];

class HistoryScreen extends HookConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final history = ref.watch(historyProvider);

    // Local UI state lives in hooks (no global provider needed).
    final tab = useState(_HistoryTab.scanned);
    final filter = useState<QrType?>(null);
    final query = useState('');

    final items = <(Bucket, QrRecord)>[
      if (tab.value != _HistoryTab.generated)
        for (final r in history.scanned)
          if (tab.value == _HistoryTab.scanned || r.isFavorite) (Bucket.scanned, r),
      if (tab.value != _HistoryTab.scanned)
        for (final r in history.generated)
          if (tab.value == _HistoryTab.generated || r.isFavorite) (Bucket.generated, r),
    ].where((e) {
      final r = e.$2;
      if (filter.value != null && r.type != filter.value) return false;
      final q = query.value.trim().toLowerCase();
      return q.isEmpty || r.title.toLowerCase().contains(q) || r.content.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) => b.$2.createdAt.compareTo(a.$2.createdAt));

    String tabLabel(_HistoryTab t) => s.t('tab_${t.name}');

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 130),
        children: [
          Row(children: [
            Expanded(child: Text(s.t('history_title'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
            TextButton.icon(
              onPressed: () => _confirmClear(context, ref, tab.value),
              icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.rose),
              label: Text(s.t('clear_all'), style: const TextStyle(fontSize: 12, color: AppColors.rose, fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 8),

          // Segmented control
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: context.chipColor, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              for (final t in _HistoryTab.values)
                Expanded(
                  child: GestureDetector(
                    onTap: () => tab.value = t,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: tab.value == t ? (context.isDark ? const Color(0xFF334155) : Colors.white) : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(tabLabel(t),
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: tab.value == t ? null : context.muted)),
                    ),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 12),

          // Search
          TextField(
            onChanged: (v) => query.value = v,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: s.t('search_placeholder'),
              hintStyle: TextStyle(fontSize: 12, color: context.muted),
              prefixIcon: Icon(Icons.search, size: 18, color: context.muted),
              isDense: true,
              filled: true,
              fillColor: context.cardColor,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: context.borderColor)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: context.borderColor)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.emerald)),
            ),
          ),
          const SizedBox(height: 10),

          // Filter chips
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final f = _filters[i];
                final active = filter.value == f;
                return GestureDetector(
                  onTap: () => filter.value = f,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: active ? AppColors.emerald : context.cardColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: active ? AppColors.emerald : context.borderColor),
                    ),
                    child: Text(f?.name ?? 'all',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: active ? Colors.white : context.muted)),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),

          if (items.isEmpty)
            EmptyState(title: s.t('empty_history'), subtitle: s.t('empty_history_sub'))
          else
            for (final (bucket, r) in items)
              _HistoryTile(key: ValueKey('${bucket.name}_${r.id}'), bucket: bucket, record: r),
        ],
      ),
    );
  }

  void _confirmClear(BuildContext context, WidgetRef ref, _HistoryTab tab) {
    final s = ref.read(stringsProvider);
    showAppSheet(
      context,
      (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.delete_outline, color: AppColors.rose, size: 34),
        const SizedBox(height: 8),
        Text('${s.t('clear_all')}?', textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('This will permanently remove all local ${tab.name} records on this device.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: ctx.muted)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: SoftButton(label: s.t('cancel'), onPressed: () => Navigator.pop(ctx))),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.rose,
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () async {
                final n = ref.read(historyProvider.notifier);
                switch (tab) {
                  case _HistoryTab.scanned:
                    await n.clear(Bucket.scanned);
                  case _HistoryTab.generated:
                    await n.clear(Bucket.generated);
                  case _HistoryTab.favorites:
                    await n.clearFavorites();
                }
                ref.read(analyticsProvider).historyCleared(tab: tab.name);
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) showToast(context, s.t('cleared'));
              },
              child: Text(s.t('clear_all'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _HistoryTile extends ConsumerWidget {
  const _HistoryTile({super.key, required this.bucket, required this.record});
  final Bucket bucket;
  final QrRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final isGenerated = bucket == Bucket.generated;

    Widget action(String label, VoidCallback onTap, {Color? color}) => GestureDetector(
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.only(left: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: (color ?? context.muted).withValues(alpha:0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color ?? (context.isDark ? Colors.white70 : Colors.black87))),
          ),
        );

    return Dismissible(
      key: ValueKey('dismiss_${bucket.name}_${record.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: AppColors.rose.withValues(alpha:0.2), borderRadius: BorderRadius.circular(22)),
        child: const Icon(Icons.delete, color: AppColors.rose),
      ),
      onDismissed: (_) {
        ref.read(historyProvider.notifier).delete(bucket, record.id);
        showToast(context, s.t('deleted'));
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          radius: 22,
          padding: const EdgeInsets.all(14),
          onTap: () => isGenerated ? openQrPreview(context, ref, record) : showScanResultSheet(context, record),
          child: Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              TypeIcon(record.type),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(record.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  Text(record.content.replaceAll('\n', ' '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: context.muted)),
                  Text(s.timeAgo(record.createdAt), style: TextStyle(fontSize: 10, color: context.muted.withValues(alpha:0.7))),
                ]),
              ),
              GestureDetector(
                onTap: () => ref.read(historyProvider.notifier).toggleFavorite(bucket, record.id),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(record.isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                      size: 22, color: record.isFavorite ? AppColors.amber : context.muted),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            Divider(height: 1, color: context.borderColor),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              if (isGenerated) ...[
                action(s.t('preview'), () => openQrPreview(context, ref, record), color: AppColors.emerald),
                action(s.t('rename'), () => _rename(context, ref, record)),
              ],
              action(s.t('copy'), () => copyToClipboard(context, ref, record.content)),
              action(s.t('delete'), () {
                ref.read(historyProvider.notifier).delete(bucket, record.id);
                showToast(context, s.t('deleted'));
              }, color: AppColors.rose),
            ]),
          ]),
        ),
      ),
    );
  }

  void _rename(BuildContext context, WidgetRef ref, QrRecord r) {
    showAppSheet(context, (_) => _RenameBody(record: r));
  }
}

class _RenameBody extends HookConsumerWidget {
  const _RenameBody({required this.record});
  final QrRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final ctl = useTextEditingController(text: record.title);

    Future<void> save() async {
      final v = ctl.text.trim();
      if (v.isEmpty) return;
      await ref.read(historyProvider.notifier).rename(record.id, v);
      if (!context.mounted) return;
      Navigator.pop(context);
      showToast(context, s.t('renamed'));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text('${s.t('rename')} QR', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      TextField(
        controller: ctl,
        autofocus: true,
        onSubmitted: (_) => save(),
        decoration: InputDecoration(
          filled: true,
          fillColor: context.chipColor,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.borderColor)),
        ),
      ),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: SoftButton(label: s.t('cancel'), onPressed: () => Navigator.pop(context))),
        const SizedBox(width: 10),
        Expanded(child: GradientButton(label: s.t('save'), onPressed: save)),
      ]),
    ]);
  }
}
