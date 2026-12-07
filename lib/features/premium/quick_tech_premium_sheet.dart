import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../core/theme/quick_tech_app_theme.dart';
import '../../providers/quick_tech_auth_provider.dart';
import '../../providers/quick_tech_core_providers.dart';
import '../../providers/quick_tech_premium_provider.dart';
import '../../providers/quick_tech_settings_provider.dart';
import '../../widgets/quick_tech_common.dart';
import '../auth/quick_tech_auth_screen.dart';

/// Pro paywall bottom sheet.
///
/// Purchases go through Google Play Billing / StoreKit (`in_app_purchase`) and are verified by the
/// Python backend (POST /premium/verify). `isPro` is only set after the server confirms the entitlement.
Future<void> showPremiumSheet(BuildContext context, WidgetRef ref) {
  ref.read(analyticsProvider).paywallViewed();
  return showAppSheet(context, (_) => const _PremiumBody());
}

class _PremiumBody extends HookConsumerWidget {
  const _PremiumBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final isPro = ref.watch(settingsProvider.select((x) => x.isPro));
    final plan = useState('lifetime');
    final prem = ref.watch(premiumProvider);
    final signedIn = ref.watch(authProvider.select((a) => a.signedIn));

    Widget perk(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            const Icon(Icons.check_circle, color: AppColors.emerald, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 12))),
          ]),
        );

    Widget planCard(String id, String name, String price, String sub, {bool best = false}) {
      final selected = plan.value == id;
      return Expanded(
        child: GestureDetector(
          onTap: () => plan.value = id,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: selected ? AppColors.emerald.withValues(alpha:0.10) : null,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: selected ? AppColors.emerald : context.borderColor, width: 2),
                ),
                child: Column(children: [
                  Text(name, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: selected ? AppColors.emerald : context.muted)),
                  const SizedBox(height: 2),
                  Text(price, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  Text(sub, style: TextStyle(fontSize: 10, color: context.muted)),
                ]),
              ),
              if (best)
                Positioned(
                  top: -10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: AppColors.emerald, borderRadius: BorderRadius.circular(20)),
                    child: const Text('BEST VALUE', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: const LinearGradient(colors: [Color(0xFFFBBF24), Color(0xFFF97316)]),
            ),
            child: const Icon(Icons.workspace_premium, color: Color(0xFF0F172A)),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Quick QR Pro', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              Text('One-time or monthly unlock', style: TextStyle(fontSize: 11, color: Colors.grey)),
            ]),
          ),
          IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, size: 20)),
        ]),
        const SizedBox(height: 14),
        perk('100% Ad-free scanning & history'),
        perk('High-resolution 2048px PNG export'),
        perk('Custom QR styles, colors & center logos'),
        const SizedBox(height: 10),
        Row(children: [
          planCard('monthly', 'Monthly', prem.prices[kMonthlyProductId] ?? '\$1.99', 'Cancel anytime'),
          const SizedBox(width: 10),
          planCard('lifetime', 'Lifetime', prem.prices[kLifetimeProductId] ?? '\$9.99', 'Pay once, own forever', best: true),
        ]),
        const SizedBox(height: 16),
        GradientButton(
          label: isPro ? 'Pro Already Active' : (prem.busy ? '...' : s.t('upgrade_now')),
          onPressed: isPro || prem.busy
              ? null
              : () async {
                  // The entitlement is bound to an account, so sign in first (basic features stay login-free).
                  if (!signedIn) {
                    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
                    if (ok != true) return;
                  }
                  await ref.read(premiumProvider.notifier).buy(
                        plan.value == 'monthly' ? kMonthlyProductId : kLifetimeProductId,
                      );
                },
        ),
        if (prem.message != null && prem.message != 'premium_active')
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(prem.message!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: AppColors.rose)),
          ),
        TextButton(
          onPressed: prem.busy
              ? null
              : () async {
                  if (!signedIn) {
                    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
                    if (ok != true) return;
                  }
                  await ref.read(premiumProvider.notifier).restore();
                },
          child: Text(s.t('restore_purchase')),
        ),
        Text(
          'Processed via Google Play Billing / Apple StoreKit. Subscriptions auto-renew unless canceled 24h before period end.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10, color: context.muted),
        ),
      ],
    );
  }
}
