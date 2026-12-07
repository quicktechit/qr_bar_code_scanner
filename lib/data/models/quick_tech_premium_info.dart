import 'package:flutter/foundation.dart';

@immutable
class PremiumInfo {
  const PremiumInfo({this.isPremium = false, this.plan, this.expiresAt});

  final bool isPremium;
  final String? plan; 
  final DateTime? expiresAt; 

  factory PremiumInfo.fromJson(Map<String, dynamic> j) => PremiumInfo(
        isPremium: (j['is_premium'] as bool?) ?? false,
        plan: j['plan'] as String?,
        expiresAt: j['expires_at'] == null ? null : DateTime.tryParse(j['expires_at'] as String)?.toLocal(),
      );
}

/// Single plan item returned from GET api/v1/premium/plans
@immutable
class PremiumPlan {
  const PremiumPlan({
    required this.productId,
    required this.kind,
    required this.billingPeriod,
    required this.title,
    required this.priceCents,
    required this.amount,
    required this.currency,
    required this.currencySymbol,
    required this.formattedPrice,
    this.maxScans,
    this.isUnlimitedScans = false,
  });

  final String productId;
  final String kind;
  final String billingPeriod;
  final String title;
  final int priceCents;
  final double amount;
  final String currency;
  final String currencySymbol;
  final String formattedPrice;
  final int? maxScans;
  final bool isUnlimitedScans;

  factory PremiumPlan.fromJson(Map<String, dynamic> j) => PremiumPlan(
        productId: j['product_id'] as String? ?? '',
        kind: j['kind'] as String? ?? '',
        billingPeriod: j['billing_period'] as String? ?? '',
        title: j['title'] as String? ?? '',
        priceCents: (j['price_cents'] as num?)?.toInt() ?? 0,
        amount: (j['amount'] as num?)?.toDouble() ?? 0.0,
        currency: j['currency'] as String? ?? '',
        currencySymbol: j['currency_symbol'] as String? ?? '',
        formattedPrice: j['formatted_price'] as String? ?? '',
        maxScans: j['max_scans'] == null ? null : (j['max_scans'] as num?)?.toInt(),
        isUnlimitedScans: (j['is_unlimited_scans'] as bool?) ?? false,
      );

  Map<String, dynamic> toJson() => {
        'product_id': productId,
        'kind': kind,
        'billing_period': billingPeriod,
        'title': title,
        'price_cents': priceCents,
        'amount': amount,
        'currency': currency,
        'currency_symbol': currencySymbol,
        'formatted_price': formattedPrice,
        'max_scans': maxScans,
        'is_unlimited_scans': isUnlimitedScans,
      };
}

/// Response payload for GET api/v1/premium/plans
@immutable
class PremiumPlansResponse {
  const PremiumPlansResponse({
    this.currency = '',
    this.currencySymbol = '',
    this.freeMaxScans = 10,
    this.plans = const [],
  });

  final String currency;
  final String currencySymbol;
  final int freeMaxScans;
  final List<PremiumPlan> plans;

  factory PremiumPlansResponse.fromJson(Map<String, dynamic> j) => PremiumPlansResponse(
        currency: j['currency'] as String? ?? '',
        currencySymbol: j['currency_symbol'] as String? ?? '',
        freeMaxScans: (j['free_max_scans'] as num?)?.toInt() ?? 10,
        plans: (j['plans'] as List<dynamic>?)
                ?.map((e) => PremiumPlan.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );

  Map<String, dynamic> toJson() => {
        'currency': currency,
        'currency_symbol': currencySymbol,
        'free_max_scans': freeMaxScans,
        'plans': plans.map((p) => p.toJson()).toList(),
      };
}

