import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../core/theme/quick_tech_app_theme.dart';
import '../../core/utils/quick_tech_actions.dart';
import '../../core/utils/quick_tech_qr_type_meta.dart';
import '../../data/models/quick_tech_qr_record.dart';
import '../../providers/quick_tech_core_providers.dart';
import '../../providers/quick_tech_history_provider.dart';
import '../../providers/quick_tech_settings_provider.dart';
import '../../widgets/quick_tech_common.dart';
import '../create/quick_tech_create_flow.dart';
import '../premium/quick_tech_premium_sheet.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final settings = ref.watch(settingsProvider);
    final recent = ref.watch(historyProvider.select((h) => h.recent()));

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 130),
        children: [
          // ---------- Header ----------
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: AppColors.scanGradient,
                  boxShadow: [BoxShadow(color: AppColors.emerald.withValues(alpha:0.4), blurRadius: 14)],
                ),
                child: const Icon(Icons.qr_code_2_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.t('app_name'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    Text(s.t('app_tagline'), style: TextStyle(fontSize: 11, color: context.muted), overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              _IconBtn(
                icon: settings.darkMode ? Icons.light_mode : Icons.dark_mode,
                onTap: () => ref.read(settingsProvider.notifier).toggleTheme(),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => showPremiumSheet(context, ref),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(30),
                    gradient: settings.isPro ? null : const LinearGradient(colors: [Color(0xFFFBBF24), Color(0xFFF97316)]),
                    color: settings.isPro ? AppColors.emerald.withValues(alpha:0.15) : null,
                    border: settings.isPro ? Border.all(color: AppColors.emerald.withValues(alpha:0.4)) : null,
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.workspace_premium, size: 14, color: settings.isPro ? AppColors.emerald : const Color(0xFF0F172A)),
                    const SizedBox(width: 4),
                    Text(settings.isPro ? 'PRO ✓' : s.t('pro_badge'),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: settings.isPro ? AppColors.emerald : const Color(0xFF0F172A))),
                  ]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ---------- Hero cards ----------
          Row(
            children: [
              Expanded(
                child: _HeroCard(
                  title: s.t('hero_scan_title'),
                  sub: s.t('hero_scan_sub'),
                  icon: Icons.qr_code_scanner_rounded,
                  colors: const [AppColors.emerald, Color(0xFF0D9488)],
                  onTap: () {
                    final settings = ref.read(settingsProvider);
                    final history = ref.read(historyProvider);
                    final totalCount = history.scanned.length + history.generated.length;
                    if (!settings.isPro && totalCount >= settings.freeMaxScans) {
                      showToast(
                        context,
                        'Free limit of ${settings.freeMaxScans} scans reached. Upgrade to Pro for unlimited scans!',
                        type: ToastType.error,
                      );
                      showPremiumSheet(context, ref);
                    } else {
                      ref.read(navProvider.notifier).state = AppTab.scan;
                    }
                  },
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _HeroCard(
                  title: s.t('hero_create_title'),
                  sub: s.t('hero_create_sub'),
                  icon: Icons.add_box_rounded,
                  colors: const [AppColors.indigo, Color(0xFF7C3AED)],
                  onTap: () => ref.read(navProvider.notifier).state = AppTab.create,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),

          // ---------- Quick create chips ----------
          SectionLabel(s.t('quick_create')),
          const SizedBox(height: 10),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 6,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final m = createTypes[i];
                return GestureDetector(
                  onTap: () => openCreateForm(context, m.type),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: context.cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: context.borderColor),
                    ),
                    child: Row(children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(gradient: m.gradient, borderRadius: BorderRadius.circular(8)),
                        child: Icon(m.icon, size: 15, color: Colors.white),
                      ),
                      const SizedBox(width: 8),
                      Text(s.isBn ? m.bn : m.label.split(' ').first,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 22),

          // ---------- Recent activity ----------
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SectionLabel(s.t('recent_activity')),
              GestureDetector(
                onTap: () => ref.read(navProvider.notifier).state = AppTab.history,
                child: Text(s.t('see_all'),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.emerald)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (recent.isEmpty)
            EmptyState(title: s.t('empty_history'), subtitle: s.t('empty_history_sub'))
          else
            for (final r in recent) _RecentTile(record: r),

          // ---------- Native ad / upsell (hidden for Pro) ----------
          if (!settings.isPro) ...[
            const SizedBox(height: 14),
            AppCard(
              radius: 22,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.amber.withValues(alpha:0.2),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(color: AppColors.amber.withValues(alpha:0.35)),
                            ),
                            child: Text(s.t('ad_label').toUpperCase(),
                                style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: AppColors.amber)),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(s.t('ad_title'),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          ),
                        ]),
                        const SizedBox(height: 4),
                        Text(s.t('ad_desc'), style: TextStyle(fontSize: 11, color: context.muted, height: 1.3)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.violet,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: () => showPremiumSheet(context, ref),
                    child: Text(s.t('pro_badge'), style:  const TextStyle(fontSize: 11, fontWeight: FontWeight.w800,color: AppColors.amber)),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  const _IconBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.borderColor),
          ),
          child: Icon(icon, size: 17, color: context.muted),
        ),
      );
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.title, required this.sub, required this.icon, required this.colors, required this.onTap});
  final String title;
  final String sub;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
            boxShadow: [BoxShadow(color: colors.first.withValues(alpha:0.28), blurRadius: 16, offset: const Offset(0, 8))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha:0.2), borderRadius: BorderRadius.circular(16)),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(height: 14),
              Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5, height: 1.2)),
              const SizedBox(height: 2),
              Text(sub, style: TextStyle(color: Colors.white.withValues(alpha:0.85), fontSize: 11)),
            ],
          ),
        ),
      );
}

class _RecentTile extends ConsumerWidget {
  const _RecentTile({required this.record});
  final QrRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        radius: 20,
        child: Row(
          children: [
            TypeIcon(record.type),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(record.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  Text(record.content.replaceAll('\n', ' '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: context.muted)),
                  Text(s.timeAgo(record.createdAt), style: TextStyle(fontSize: 10, color: context.muted.withValues(alpha:0.7))),
                ],
              ),
            ),
            IconButton(
              tooltip: s.t('copy'),
              onPressed: () => copyToClipboard(context, ref, record.content),
              icon: Icon(Icons.copy_rounded, size: 17, color: context.muted),
            ),
          ],
        ),
      ),
    );
  }
}
