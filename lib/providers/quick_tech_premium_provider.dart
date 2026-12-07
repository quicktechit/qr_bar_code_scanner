import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../core/network/quick_tech_api_client.dart';
import '../data/models/quick_tech_premium_info.dart';
import 'quick_tech_auth_provider.dart';
import 'quick_tech_core_providers.dart';
import 'quick_tech_settings_provider.dart';

const kWeeklyProductId = 'quick_qr_pro_weekly';
const kMonthlyProductId = 'quick_qr_pro_monthly';
const kLifetimeProductId = 'quick_qr_pro_lifetime';

@immutable
class PremiumState {
  const PremiumState({
    this.busy = false,
    this.loadingPlans = false,
    this.message,
    this.prices = const {},
    this.plans = const [],
    this.plansResponse,
    this.info = const PremiumInfo(),
  });
  final bool busy;
  final bool loadingPlans;
  final String? message;
  final Map<String, String> prices;
  final List<PremiumPlan> plans;
  final PremiumPlansResponse? plansResponse;
  final PremiumInfo info;

  PremiumState copyWith({
    bool? busy,
    bool? loadingPlans,
    String? message,
    bool clearMessage = false,
    Map<String, String>? prices,
    List<PremiumPlan>? plans,
    PremiumPlansResponse? plansResponse,
    PremiumInfo? info,
  }) =>
      PremiumState(
        busy: busy ?? this.busy,
        loadingPlans: loadingPlans ?? this.loadingPlans,
        message: clearMessage ? null : (message ?? this.message),
        prices: prices ?? this.prices,
        plans: plans ?? this.plans,
        plansResponse: plansResponse ?? this.plansResponse,
        info: info ?? this.info,
      );
}

final premiumProvider = NotifierProvider<PremiumNotifier, PremiumState>(PremiumNotifier.new);


class PremiumNotifier extends Notifier<PremiumState> {
  final _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  Map<String, ProductDetails> _products = {};

  @override
  PremiumState build() {
    _sub = _iap.purchaseStream.listen(_onPurchases, onError: (_) {});
    ref.onDispose(() => _sub?.cancel());

    ref.listen<AuthState>(authProvider, (prev, next) {
      if (next.signedIn && prev?.signedIn != true) {
        refresh();
      } else if (!next.signedIn && prev?.signedIn == true) {
        ref.read(settingsProvider.notifier).setPro(false);
        state = state.copyWith(info: const PremiumInfo());
      }
    });

    Future.microtask(() {
      _loadProducts();
      fetchPlans();
    });

    return const PremiumState();
  }

  String get _platform => Platform.isIOS ? 'apple' : 'google';

  Future<void> fetchPlans() async {
    state = state.copyWith(loadingPlans: true);
    try {
      final res = await ref.read(authProvider.notifier).repo.fetchPremiumPlans();
      final updatedPrices = Map<String, String>.from(state.prices);
      for (final p in res.plans) {
        if (p.formattedPrice.isNotEmpty) {
          updatedPrices[p.productId] = p.formattedPrice;
        }
      }
      ref.read(settingsProvider.notifier).setFreeMaxScans(res.freeMaxScans);
      state = state.copyWith(
        loadingPlans: false,
        plans: res.plans,
        plansResponse: res,
        prices: updatedPrices,
      );
    } catch (e) {
      debugPrint('Fetch premium plans failed: $e');
      state = state.copyWith(loadingPlans: false);
    }
  }

  Future<void> _loadProducts() async {
    try {
      if (!await _iap.isAvailable()) {
        debugPrint('IAP store unavailable on this device');
        return;
      }
      final res = await _iap.queryProductDetails({kWeeklyProductId, kMonthlyProductId, kLifetimeProductId});
      if (res.notFoundIDs.isNotEmpty) {
        debugPrint('IAP product IDs not found in store: ${res.notFoundIDs}');
      }
      if (res.error != null) {
        debugPrint('IAP query error: ${res.error?.message}');
      }
      _products = {for (final p in res.productDetails) p.id: p};
      final priceMap = Map<String, String>.from(state.prices);
      for (final p in res.productDetails) {
        priceMap[p.id] = p.price;
      }
      state = state.copyWith(prices: priceMap);
    } catch (e) {
      debugPrint('IAP products failed: $e');
    }
  }

  /// Start a purchase. Caller must make sure the user is signed in first.
  Future<void> buy(String productId) async {
    state = state.copyWith(busy: true, clearMessage: true);
    if (_products.isEmpty || !_products.containsKey(productId)) {
      await _loadProducts();
    }
    final p = _products[productId];
    if (p == null) {
      state = state.copyWith(
        busy: false,
        message: 'Store product not available yet. Try again later.',
      );
      return;
    }
    try {
      await _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: p));
    } catch (e) {
      state = state.copyWith(busy: false, message: 'Purchase could not be started.');
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final d in list) {
      switch (d.status) {
        case PurchaseStatus.pending:
          state = state.copyWith(busy: true);
        case PurchaseStatus.error:
          state = state.copyWith(busy: false, message: d.error?.message ?? 'Purchase failed');
          if (d.pendingCompletePurchase) await _iap.completePurchase(d);
        case PurchaseStatus.canceled:
          state = state.copyWith(busy: false);
          if (d.pendingCompletePurchase) await _iap.completePurchase(d);
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _verify(d);
      }
    }
  }

  Future<void> _verify(PurchaseDetails d) async {
    final auth = ref.read(authProvider);
    if (!auth.signedIn) {
      // Don't complete the purchase: the store will redeliver it after sign-in.
      state = state.copyWith(busy: false, message: 'Sign in to activate Premium.');
      return;
    }
    try {
      final token = _platform == 'apple' ? (d.purchaseID ?? '') : d.verificationData.serverVerificationData;
      final info = await ref
          .read(authProvider.notifier)
          .repo
          .verifyPurchase(platform: _platform, productId: d.productID, token: token);
      final ok = info.isPremium;
      ref.read(settingsProvider.notifier).setPro(ok);
      if (ok) ref.read(analyticsProvider).proPurchased(plan: d.productID == kLifetimeProductId ? 'lifetime' : 'monthly');
      if (d.pendingCompletePurchase) await _iap.completePurchase(d);
      state = state.copyWith(busy: false, info: info, message: ok ? 'premium_active' : null);
    } on ApiException catch (e) {
      // 402 = store says not paid / expired; 409 = belongs to another account. Do not unlock.
      state = state.copyWith(busy: false, message: e.message);
      if (e.statusCode == 402 || e.statusCode == 409) {
        if (d.pendingCompletePurchase) await _iap.completePurchase(d);
      }
    }
  }

  /// Ask the server to re-check stored purchases (renewals / refunds). Safe to call on app start.
  Future<void> refresh() async {
    if (!ref.read(authProvider).signedIn) return;
    try {
      final info = await ref.read(authProvider.notifier).repo.restorePremium();
      ref.read(settingsProvider.notifier).setPro(info.isPremium);
      state = state.copyWith(info: info);
    } catch (_) {/* offline: keep last known state */}
  }

  /// "Restore Purchase": ask the store to redeliver past purchases, then re-check with the server.
  Future<void> restore() async {
    state = state.copyWith(busy: true, clearMessage: true);
    try {
      await _iap.restorePurchases();
      await refresh();
    } finally {
      state = state.copyWith(busy: false);
    }
  }
}
