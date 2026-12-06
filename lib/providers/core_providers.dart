import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/legacy.dart';

import '../core/analytics/analytics_service.dart';
import '../core/l10n/app_strings.dart';
import '../data/local/local_store.dart';
import 'settings_provider.dart';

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
