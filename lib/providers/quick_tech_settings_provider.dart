import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../data/models/quick_tech_qr_record.dart';
import 'quick_tech_core_providers.dart';

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(localStoreProvider).readSettings();

  void _update(AppSettings next) {
    state = next;
    ref.read(localStoreProvider).writeSettings(next);
  }

  void toggleTheme() {
    final dark = !state.darkMode;
    _update(state.copyWith(darkMode: dark));
    ref.read(analyticsProvider).themeChanged(dark: dark);
  }

  void toggleLanguage() {
    final lang = state.lang == 'en' ? 'bn' : 'en';
    _update(state.copyWith(lang: lang));
    ref.read(analyticsProvider).languageChanged(lang: lang);
    ref.read(analyticsProvider).setUserProperty('app_language', lang);
  }

  void setAutoSync(bool v) => _update(state.copyWith(autoSync: v));

  /// Preferences restored from the cloud (never touches isPro / autoSync).
  void applyRemote(Map<String, dynamic> m) {
    _update(state.copyWith(
      darkMode: m['darkMode'] as bool?,
      lang: (m['lang'] as String?) == 'bn' || m['lang'] == 'en' ? m['lang'] as String : null,
      vibrate: m['vibrate'] as bool?,
      beep: m['beep'] as bool?,
      analyticsEnabled: m['analyticsEnabled'] as bool?,
    ));
  }

  void setVibrate(bool v) => _update(state.copyWith(vibrate: v));
  void setBeep(bool v) => _update(state.copyWith(beep: v));

  void setAnalytics(bool v) {
    _update(state.copyWith(analyticsEnabled: v));
    ref.read(analyticsProvider).setEnabled(v);
  }

  /// Called after a successful purchase / restore.
  /// In production, drive this from in_app_purchase entitlements (see README).
  void setPro(bool v) => _update(state.copyWith(isPro: v));

  void setFreeMaxScans(int v) => _update(state.copyWith(freeMaxScans: v));
}
