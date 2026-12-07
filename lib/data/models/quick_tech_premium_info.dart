import 'package:flutter/foundation.dart';

/// Server-verified Premium state (mirrors backend PremiumStatus).
@immutable
class PremiumInfo {
  const PremiumInfo({this.isPremium = false, this.plan, this.expiresAt});

  final bool isPremium;
  final String? plan; // 'monthly' | 'lifetime'
  final DateTime? expiresAt; // null for lifetime

  factory PremiumInfo.fromJson(Map<String, dynamic> j) => PremiumInfo(
        isPremium: (j['is_premium'] as bool?) ?? false,
        plan: j['plan'] as String?,
        expiresAt: j['expires_at'] == null ? null : DateTime.tryParse(j['expires_at'] as String)?.toLocal(),
      );
}
