import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/legacy.dart';

import '../core/analytics/quick_tech_analytics_service.dart';
import '../core/translate/quick_tech_app_strings.dart';
import '../data/local/quick_tech_local_store.dart';
import 'quick_tech_settings_provider.dart';

enum AppTab { home, history, scan, create, settings }

/// Bottom-nav selection.
final navProvider = StateProvider<AppTab>((ref) => AppTab.home);

/// SQLite-backed storage (database is opened in main()).
final localStoreProvider = Provider<LocalStore>((ref) => LocalStore());

/// Overridden in main() once Firebase init result is known.
final analyticsProvider = Provider<AnalyticsService>((ref) => AnalyticsService(available: false));

/// Localized strings; rebuilds only when the language changes.
final stringsProvider = Provider<AppStrings>((ref) {
  final lang = ref.watch(settingsProvider.select((s) => s.lang));
  return AppStrings(lang);
});
