import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import 'core/theme/quick_tech_app_theme.dart';
import 'features/splash/quick_tech_splash_screen.dart';
import 'providers/quick_tech_premium_provider.dart';
import 'providers/quick_tech_settings_provider.dart';
import 'providers/quick_tech_sync_provider.dart';

class QuickQrApp extends ConsumerWidget {
  const QuickQrApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = ref.watch(settingsProvider.select((s) => s.darkMode));
    final lang = ref.watch(settingsProvider.select((s) => s.lang));
    ref.watch(premiumProvider); // start listening for store purchases from app launch
    ref.watch(syncProvider); // background cloud sync (only active while signed in)

    return MaterialApp(
      title: 'Quick QR Scanner',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      locale: Locale(lang),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('en'), Locale('bn')],
      home: const SplashScreen(),
    );
  }
}
