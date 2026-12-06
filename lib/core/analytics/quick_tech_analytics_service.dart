import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

/// Firebase Analytics wrapper.
///
/// Privacy rules (matches the app's "local-first" promise):
///  * NEVER send scanned/generated content, URLs, WiFi SSIDs or passwords.
///  * Only send coarse, non-identifying parameters (type, source, resolution).
///  * Every call is a safe no-op when Firebase isn't configured or the user
///    turned analytics off in Settings.
class AnalyticsService {
  AnalyticsService({required this.available});

  /// False when Firebase.initializeApp() failed (e.g. no google-services.json yet).
  final bool available;
  bool _enabled = true;

  FirebaseAnalytics? get _fa => available ? FirebaseAnalytics.instance : null;

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    try {
      await _fa?.setAnalyticsCollectionEnabled(value);
    } catch (e) {
      debugPrint('Analytics setEnabled failed: $e');
    }
  }

  Future<void> _log(String name, [Map<String, Object>? params]) async {
    if (kDebugMode) debugPrint('[analytics] $name ${params ?? ''}');
    if (!_enabled) return;
    try {
      await _fa?.logEvent(name: name, parameters: params);
    } catch (e) {
      debugPrint('Analytics error: $e');
    }
  }

  Future<void> screen(String name) async {
    if (!_enabled) return;
    try {
      await _fa?.logScreenView(screenName: name);
    } catch (_) {}
  }

  Future<void> setUserProperty(String name, String value) async {
    if (!_enabled) return;
    try {
      await _fa?.setUserProperty(name: name, value: value);
    } catch (_) {}
  }

  // ---- Domain events -------------------------------------------------------
  Future<void> appOpen() => _log('qr_app_open');

  Future<void> scanSuccess({required String type, required String source}) =>
      _log('scan_success', {'qr_type': type, 'source': source});

  Future<void> scanFailed({required String source}) => _log('scan_failed', {'source': source});

  Future<void> qrGenerated({required String type}) => _log('qr_generated', {'qr_type': type});

  Future<void> qrExported({required int resolution, required String action}) =>
      _log('qr_exported', {'resolution': resolution, 'action': action});

  Future<void> linkOpened() => _log('link_opened');

  Future<void> historyCleared({required String tab}) => _log('history_cleared', {'tab': tab});

  Future<void> favoriteToggled({required bool added}) =>
      _log('favorite_toggled', {'added': added ? 1 : 0});

  Future<void> themeChanged({required bool dark}) =>
      _log('theme_changed', {'mode': dark ? 'dark' : 'light'});

  Future<void> languageChanged({required String lang}) => _log('language_changed', {'lang': lang});

  Future<void> paywallViewed() => _log('paywall_viewed');

  Future<void> proPurchased({required String plan}) => _log('pro_purchased', {'plan': plan});
}
