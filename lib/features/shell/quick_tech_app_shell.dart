import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../core/theme/quick_tech_app_theme.dart';
import '../../providers/quick_tech_core_providers.dart';
import '../../providers/quick_tech_history_provider.dart';
import '../../providers/quick_tech_settings_provider.dart';
import '../../widgets/quick_tech_common.dart';
import '../create/quick_tech_create_screen.dart';
import '../history/quick_tech_history_screen.dart';
import '../home/quick_tech_home_screen.dart';
import '../premium/quick_tech_premium_sheet.dart';
import '../scan/quick_tech_scan_screen.dart';
import '../settings/quick_tech_settings_screen.dart';

/// Hosts the 5 tabs + the floating frosted-glass dock with the centre Scan button.
class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(navProvider);

    // Firebase screen_view on every tab switch.
    ref.listen<AppTab>(navProvider, (_, next) => ref.read(analyticsProvider).screen('tab_${next.name}'));

    final Widget body = switch (tab) {
      AppTab.home => const HomeScreen(),
      AppTab.history => const HistoryScreen(),
      AppTab.scan => const ScanScreen(), // camera only exists while this tab is visible
      AppTab.create => const CreateScreen(),
      AppTab.settings => const SettingsScreen(),
    };

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          // ambient orbs
          const Positioned(top: -90, right: -90, child: _Orb(AppColors.emerald, 260)),
          const Positioned(top: 260, left: -100, child: _Orb(AppColors.indigo, 260)),
          Positioned.fill(
            child: AnimatedSwitcher(duration: const Duration(milliseconds: 200), child: KeyedSubtree(key: ValueKey(tab), child: body)),
          ),
          const Positioned(left: 12, right: 12, bottom: 0, child: _Dock()),
        ],
      ),
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb(this.color, this.size);
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [color.withValues(alpha:context.isDark ? 0.16 : 0.10), Colors.transparent]),
          ),
        ),
      );
}

class _Dock extends ConsumerWidget {
  const _Dock();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(navProvider);
    final s = ref.watch(stringsProvider);

    Widget item(AppTab t, IconData icon, String label) {
      final active = tab == t;
      final color = active ? AppColors.emerald : context.muted;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => ref.read(navProvider.notifier).state = t,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 58,
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: active ? AppColors.emerald.withValues(alpha:0.12) : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 21, color: color),
              const SizedBox(height: 2),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(
              color: context.isDark ? const Color(0xFF0F172A).withValues(alpha:0.92) : Colors.white.withValues(alpha:0.94),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: context.borderColor),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha:0.18), blurRadius: 20, offset: const Offset(0, 8))],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                item(AppTab.home, Icons.home_rounded, s.t('nav_home')),
                item(AppTab.history, Icons.history_rounded, s.t('nav_history')),
                const SizedBox(width: 64), // space for the centre button
                item(AppTab.create, Icons.qr_code_2_rounded, s.t('nav_create')),
                item(AppTab.settings, Icons.settings_rounded, s.t('nav_settings')),
              ],
            ),
          ),
          Positioned(
            top: -26,
            child: GestureDetector(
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
              child: AnimatedScale(
                scale: tab == AppTab.scan ? 1.06 : 1,
                duration: const Duration(milliseconds: 200),
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.scanGradient,
                    border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 4),
                    boxShadow: [BoxShadow(color: AppColors.emerald.withValues(alpha:0.45), blurRadius: 22)],
                  ),
                  child: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 28),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
