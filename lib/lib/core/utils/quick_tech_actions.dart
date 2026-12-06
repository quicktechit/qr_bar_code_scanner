import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models/quick_tech_qr_record.dart';
import '../../providers/quick_tech_core_providers.dart';
import '../../providers/quick_tech_settings_provider.dart';
import '../../widgets/quick_tech_common.dart';

Future<void> copyToClipboard(BuildContext context, WidgetRef ref, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) showToast(context, ref.read(stringsProvider).t('copied'));
}

/// Opens a link in the external browser. Never called automatically - only on user tap.
Future<void> openExternalUrl(BuildContext context, WidgetRef ref, String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  ref.read(analyticsProvider).linkOpened();
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) showToast(context, 'Could not open link', type: ToastType.error);
  } catch (_) {
    if (context.mounted) showToast(context, 'Could not open link', type: ToastType.error);
  }
}

/// Haptic + system click on a successful scan, honouring Settings.
void scanFeedback(AppSettings s) {
  if (s.vibrate) HapticFeedback.mediumImpact();
  if (s.beep) SystemSound.play(SystemSoundType.click);
}

/// Convenience: read settings once.
AppSettings readSettings(WidgetRef ref) => ref.read(settingsProvider);

/// Which action label/URL a record's primary action should use.
Uri? primaryUri(QrRecord r) {
  switch (r.type) {
    case QrType.url:
    case QrType.whatsapp:
      return Uri.tryParse(r.content);
    case QrType.phone:
    case QrType.email:
    case QrType.sms:
    case QrType.location:
      return Uri.tryParse(r.content.startsWith('SMSTO:') ? r.content.replaceFirst('SMSTO:', 'sms:') : r.content);
    default:
      return null;
  }
}
