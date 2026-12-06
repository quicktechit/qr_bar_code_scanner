import 'dart:io' show Platform;

import '../../core/network/quick_tech_api_client.dart';
import '../local/quick_tech_local_store.dart';
import '../models/quick_tech_qr_record.dart';
import '../models/quick_tech_user.dart';
import 'quick_tech_token_store.dart';

/// Talks to the Python backend (backend/app/features/*).
class AuthRepository {
  AuthRepository(this.tokens, {required Future<void> Function() onSessionExpired}) {
    api = ApiClient(
      readAccess: tokens.access,
      readRefresh: tokens.refresh,
      saveTokens: tokens.saveTokens,
      onSessionExpired: () async {
        await tokens.clear();
        await onSessionExpired();
      },
    );
  }

  final TokenStore tokens;
  late final ApiClient api;

  String get _device => '${Platform.operatingSystem} app';

  Future<AppUser?> restore() => tokens.user();

  Future<AppUser> _finish(dynamic j) async {
    final m = j as Map<String, dynamic>;
    await tokens.saveTokens(m['access_token'] as String, m['refresh_token'] as String);
    final u = AppUser.fromJson(m['user'] as Map<String, dynamic>);
    await tokens.saveUser(u);
    return u;
  }

  Future<AppUser> login(String email, String password) async =>
      _finish(await api.post('/auth/login', auth: false, body: {'email': email, 'password': password, 'device': _device}));

  Future<AppUser> register(String email, String password, String name) async => _finish(await api.post('/auth/register',
      auth: false, body: {'email': email, 'password': password, 'name': name, 'device': _device}));

  Future<void> logout() async {
    final refresh = await tokens.refresh();
    try {
      await api.post('/auth/logout', body: {'refresh_token': refresh});
    } catch (_) {
      // Offline logout is still fine: we drop tokens locally below.
    }
    await tokens.clear();
  }

  Future<void> deleteAccount(String password) async {
    await api.delete('/users/me', body: {'password': password});
    await tokens.clear();
  }

  // ---------------- premium (server-verified store purchases) ----------------
  /// Returns whether the account currently has an active entitlement.
  Future<bool> premiumStatus() async =>
      ((await api.get('/premium/status')) as Map<String, dynamic>)['is_premium'] as bool;

  /// [token]: Google = purchaseToken, Apple = transaction id.
  Future<bool> verifyPurchase({required String platform, required String productId, required String token}) async {
    final j = await api.post('/premium/verify', body: {'platform': platform, 'product_id': productId, 'token': token});
    return (j as Map<String, dynamic>)['is_premium'] as bool;
  }

  Future<bool> restorePremium() async =>
      ((await api.post('/premium/restore')) as Map<String, dynamic>)['is_premium'] as bool;

  // ---------------- optional cloud sync ----------------
  Map<String, dynamic> _wire(QrRecord r) => {...r.toJson(), 'createdAt': r.createdAt.toUtc().toIso8601String()};

  Future<void> push(Bucket b, List<QrRecord> records) async {
    for (var i = 0; i < records.length; i += 200) {
      final chunk = records.skip(i).take(200).map(_wire).toList();
      await api.post('/sync/records', body: {'bucket': b.name, 'records': chunk});
    }
  }

  Future<List<QrRecord>> pull(Bucket b) async {
    final j = await api.get('/sync/records', query: {'bucket': b.name}) as Map<String, dynamic>;
    return [for (final r in (j['records'] as List)) QrRecord.fromJson(Map<String, dynamic>.from(r as Map))];
  }
}
