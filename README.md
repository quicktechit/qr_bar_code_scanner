# Quick QR Scanner — Flutter (QuickTech IT)

Flutter port of the HTML MVP prototype. Same 5 screens (Home, Scan, Create, History, Settings),
EN/বাংলা, dark/light, Pro paywall, local-first privacy.

## Stack
| Concern | Package |
|---|---|
| State management | `hooks_riverpod` + `flutter_hooks` (Notifier providers; hooks for local UI state) |
| Local storage | `sqflite` + `path` (SQLite: `records` and `settings` tables, loaded into memory at startup) |
| Analytics | `firebase_core` + `firebase_analytics` (opt-out toggle, never sends scan content) |
| Scanning | `mobile_scanner` (camera + gallery via `analyzeImage`), `image_picker` |
| QR rendering/export | `qr_flutter` + RepaintBoundary -> PNG, `gal` (save), `share_plus` |
| Misc | `url_launcher`, `flutter_contacts`, `google_fonts`, `uuid`, `path_provider` |

## Structure
```
lib/
  main.dart                  SQLite + Firebase init, ProviderScope
  app.dart                   MaterialApp (theme, locale)
  core/  theme · l10n · analytics · utils (parser, contrast, actions, type meta)
  data/  models (QrRecord, QrStyle, AppSettings) · local/local_store.dart (SQLite)
  providers/  settings · history · qr_style · core (nav, strings, analytics)
  features/   shell · home · scan · create · history · settings · premium
  widgets/    common widgets, styled_qr.dart
test/qr_parser_test.dart
```

## Setup
```bash
flutter create . --org com.quicktechit --project-name quick_qr_scanner   # generates android/ ios/ (keeps lib/)
flutter pub get
dart pub global activate flutterfire_cli
flutterfire configure            # creates google-services.json / GoogleService-Info.plist
flutter run
```
The app runs without Firebase configured (analytics silently disabled).

### Android (`android/app/build.gradle`, `AndroidManifest.xml`)
- `minSdkVersion 23`
- `<uses-permission android:name="android.permission.CAMERA"/>`
- `<uses-permission android:name="android.permission.VIBRATE"/>`
- For `url_launcher` on Android 11+, inside `<manifest>`:
  ```xml
  <queries>
    <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>
    <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="tel"/></intent>
    <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="mailto"/></intent>
    <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="sms"/></intent>
    <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="geo"/></intent>
  </queries>
  ```

### iOS (`ios/Runner/Info.plist`, iOS 13+)
```xml
<key>NSCameraUsageDescription</key><string>Camera is used to scan QR codes and barcodes.</string>
<key>NSPhotoLibraryUsageDescription</key><string>Pick an image to scan a QR code from it.</string>
<key>NSPhotoLibraryAddUsageDescription</key><string>Save generated QR codes to your photos.</string>
<key>LSApplicationQueriesSchemes</key><array><string>https</string><string>tel</string><string>mailto</string><string>sms</string></array>
```

## Analytics events
`qr_app_open`, `scan_success{qr_type,source}`, `scan_failed{source}`, `qr_generated{qr_type}`,
`qr_exported{resolution,action}`, `link_opened`, `history_cleared{tab}`, `favorite_toggled`,
`theme_changed`, `language_changed`, `paywall_viewed`, `pro_purchased{plan}` + `screen_view` per tab.
Content, URLs, SSIDs and passwords are never logged. Users can opt out in Settings.

## Differences from the prototype / TODO before release
- **Pro purchase is a local flag.** Wire `in_app_purchase` (Google Play Billing / StoreKit), verify entitlements, then call `settingsProvider.notifier.setPro(true)`. Only the 2048px export is gated right now.
- **Ads:** the "ad" card is the prototype's house promo. Add `google_mobile_ads` if you want real ads (hidden when Pro).
- **Dot styles:** `qr_flutter` only has square/circle modules and eyes, so *rounded* = square modules + round eyes and *dots* = round modules. For true rounded/smooth modules swap `StyledQr` for `pretty_qr_code`.
- **Colours:** preset swatches instead of the HTML colour input; add `flutter_colorpicker` for free-form.
- **WiFi "Connect Info"** became *Copy SSID* (silent auto-connect is intentionally not offered).
- **Contact save** opens the system "new contact" screen (no contacts permission needed).
- History starts empty (the prototype's demo seed data was removed).
- Bug fixed vs prototype: WiFi payload had a stray `;` when "hidden" was unchecked.
- Bangla strings not in the prototype dictionary (some sheet labels) remain English, as in the HTML.
