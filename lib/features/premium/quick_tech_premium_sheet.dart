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
    final prem = ref.watch(premiumProvider);
    final signedIn = ref.watch(authProvider.select((a) => a.signedIn));

    useEffect(() {
      Future.microtask(() {
        ref.read(premiumProvider.notifier).fetchPlans();
      });
      return null;
    }, const []);

    final plans = prem.plans;
    final defaultProductId = plans.any((p) => p.productId == kLifetimeProductId)
        ? kLifetimeProductId
        : (plans.isNotEmpty ? plans.last.productId : kLifetimeProductId);
    final selectedProductId = useState<String>(defaultProductId);

    useEffect(() {
      if (plans.isNotEmpty && !plans.any((p) => p.productId == selectedProductId.value)) {
        selectedProductId.value = defaultProductId;
      }
      return null;
    }, [plans]);

    Widget perk(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            const Icon(Icons.check_circle, color: AppColors.emerald, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 12))),
          ]),
        );

    Widget planCard(String id, String name, String price, String sub, {bool best = false}) {
      final selected = selectedProductId.value == id ||
          (id == 'weekly' && selectedProductId.value == kWeeklyProductId) ||
          (id == 'monthly' && selectedProductId.value == kMonthlyProductId) ||
          (id == 'lifetime' && selectedProductId.value == kLifetimeProductId);
      return Expanded(
        child: GestureDetector(
          onTap: () {
            if (id == 'weekly') {
              selectedProductId.value = kWeeklyProductId;
            } else if (id == 'monthly') {
              selectedProductId.value = kMonthlyProductId;
            } else if (id == 'lifetime') {
              selectedProductId.value = kLifetimeProductId;
            } else {
              selectedProductId.value = id;
            }
          },
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                decoration: BoxDecoration(
                  color: selected ? AppColors.emerald.withValues(alpha: 0.10) : null,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: selected ? AppColors.emerald : context.borderColor, width: 2),
                ),
                child: Column(children: [
                  Text(name,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: selected ? AppColors.emerald : context.muted)),
                  const SizedBox(height: 2),
                  Text(price, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(sub, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9.5, color: context.muted)),
                ]),
              ),
              if (best)
                Positioned(
                  top: -10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: AppColors.emerald, borderRadius: BorderRadius.circular(20)),
                    child: const Text('BEST VALUE', style: TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w800)),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    Widget buildPlansRow() {
      if (prem.loadingPlans && plans.isEmpty) {
        return Container(
          height: 80,
          alignment: Alignment.center,
          child: const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.emerald),
          ),
        );
      }

      final purchasablePlans = plans.where((p) => p.kind != 'free').toList();

      if (purchasablePlans.isNotEmpty) {
        final List<Widget> cards = [];
        for (var i = 0; i < purchasablePlans.length; i++) {
          final p = purchasablePlans[i];
          final isLifetime = p.billingPeriod == 'lifetime' || p.kind == 'lifetime';
          final price = p.formattedPrice.isNotEmpty ? p.formattedPrice : (prem.prices[p.productId] ?? '');
          final String sub;
          if (isLifetime) {
            sub = 'Pay once, own forever';
          } else if (p.billingPeriod == 'weekly') {
            sub = 'Auto-renews weekly';
          } else {
            sub = 'Cancel anytime';
          }
          if (i > 0) cards.add(const SizedBox(width: 6));
          cards.add(planCard(
            p.productId,
            p.title,
            price,
            sub,
            best: isLifetime,
          ));
        }
        return Row(children: cards);
      }

      return Row(children: [
        planCard(kWeeklyProductId, 'Weekly', prem.prices[kWeeklyProductId] ?? '\$0.49', 'Auto-renews weekly'),
        const SizedBox(width: 6),
        planCard(kMonthlyProductId, 'Monthly', prem.prices[kMonthlyProductId] ?? '\$1.99', 'Cancel anytime'),
        const SizedBox(width: 6),
        planCard(kLifetimeProductId, 'Lifetime', prem.prices[kLifetimeProductId] ?? '\$9.99', 'Pay once, own forever', best: true),
      ]);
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
        buildPlansRow(),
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
                  await ref.read(premiumProvider.notifier).buy(selectedProductId.value);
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

