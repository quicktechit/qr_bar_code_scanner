import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'quick_tech_app.dart';
import 'core/analytics/quick_tech_analytics_service.dart';
import 'data/local/quick_tech_local_store.dart';
import 'providers/quick_tech_core_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // Keep the top status bar visible and hide the bottom system navigation bar
  Future<void> hideBottomBar() async {
    await SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: [SystemUiOverlay.top],
    );
  }

  await hideBottomBar();

  // Re-hide the bottom bar automatically 2 seconds after the user swipes it up
  SystemChrome.setSystemUIChangeCallback((systemOverlaysAreVisible) async {
    if (systemOverlaysAreVisible) {
      await Future.delayed(const Duration(seconds: 2));
      await hideBottomBar();
    }
  });

  // 1) Local storage (SQLite) - everything the user scans stays on-device.
  await LocalStore.init();

  // 2) Firebase Analytics. The app keeps working if Firebase isn't configured yet
  //    (run `flutterfire configure` or add google-services.json / GoogleService-Info.plist).
  var firebaseReady = false;
  try {
    await Firebase.initializeApp();
    firebaseReady = true;
  } catch (e) {
    debugPrint('Firebase not configured, analytics disabled: $e');
  }

  final analytics = AnalyticsService(available: firebaseReady);
  await analytics.setEnabled(LocalStore().readSettings().analyticsEnabled);
  analytics.appOpen();

  runApp(
    ProviderScope(
      overrides: [analyticsProvider.overrideWithValue(analytics)],
      child: const QuickQrApp(),
    ),
  );
}
