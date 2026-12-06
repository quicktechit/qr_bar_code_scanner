import 'package:material_ui/material_ui.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/quick_tech_app_theme.dart';
import '../../core/utils/quick_tech_actions.dart';
import '../../core/utils/quick_tech_qr_parser.dart';
import '../../core/utils/quick_tech_qr_type_meta.dart';
import '../../data/local/quick_tech_local_store.dart';
import '../../data/models/quick_tech_qr_record.dart';
import '../../providers/quick_tech_core_providers.dart';
import '../../providers/quick_tech_history_provider.dart';
import '../../widgets/quick_tech_common.dart';

Future<void> showScanResultSheet(BuildContext context, QrRecord record) {
  return showAppSheet(context, (_) => _ResultBody(record: record));
}

class _ResultBody extends HookConsumerWidget {
  const _ResultBody({required this.record});

  final QrRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final badge = badgeFor(record.type);
    final isFav = ref.watch(historyProvider.select(
          (h) =>
      h.scanned
          .where((r) => r.id == record.id)
          .firstOrNull
          ?.isFavorite ?? false,
    ));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          TypeIcon(record.type, size: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${badge.label} Detected'.toUpperCase(),
                  style: TextStyle(fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                      color: context.muted)),
              Text(record.title, maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800)),
            ]),
          ),
          IconButton(
            onPressed: () =>
                ref.read(historyProvider.notifier).toggleFavorite(
                Bucket.scanned, record.id),
            icon: Icon(isFav ? Icons.star_rounded : Icons.star_border_rounded,
                color: isFav ? AppColors.amber : context.muted),
          ),
          IconButton(onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close, size: 20)),
        ]),
        const SizedBox(height: 12),
        switch (record.type) {
          QrType.url => _UrlBody(record: record),
          QrType.wifi => _WifiBody(record: record),
          QrType.contact => _ContactBody(record: record),
          _ => _GenericBody(record: record),
        },
        const SizedBox(height: 6),
      ],
    );
  }
}

Widget _infoBox(BuildContext context, {required Widget child}) =>
    Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.chipColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor),
      ),
      child: child,
    );

Widget _notice(BuildContext context, IconData icon, Color color, String text) =>
    Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 10),
        Expanded(child: Text(
            text, style: TextStyle(fontSize: 11, height: 1.35, color: color))),
      ]),
    );

// ------------------------------- URL ---------------------------------------
class _UrlBody extends ConsumerWidget {
  const _UrlBody({required this.record});

  final QrRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final host = QrParser.hostOf(record.content) ?? record.content;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _infoBox(
        context,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Destination Domain', style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w600, color: context.muted)),
          const SizedBox(height: 3),
          Text(host, style: const TextStyle(fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.emerald)),
          const SizedBox(height: 4),
          Text(record.content,
              style: TextStyle(fontSize: 12, color: context.muted)),
        ]),
      ),
      _notice(context, Icons.shield_outlined, AppColors.amber,
          'Verify the domain before opening. Quick QR Scanner never opens links automatically.'),
      GradientButton(
        label: s.t('open_link'),
        icon: Icons.open_in_new,
        onPressed: () {
          openExternalUrl(context, ref, record.content);
          Navigator.pop(context);
        },
      ),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(flex: 2,
            child: SoftButton(label: s.t('copy'),
                icon: Icons.copy_rounded,
                onPressed: () =>
                    copyToClipboard(context, ref, record.content))),
        const SizedBox(width: 8),
        Expanded(child: SoftButton(label: s.t('share'),
            icon: Icons.share_rounded,
            onPressed: () async =>
            await SharePlus.instance.share(
              ShareParams(
                text: record.content,
              ),
            ))),
      ]),
    ]);
  }
}

// ------------------------------- WiFi --------------------------------------
class _WifiBody extends HookConsumerWidget {
  const _WifiBody({required this.record});

  final QrRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = QrParser.parseWifi(record.content);
    final reveal = useState(false);
    if (w == null) return _GenericBody(record: record);

    Widget row(String k, Widget v) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(k, style: TextStyle(fontSize: 12, color: context.muted)),
            v,
          ]),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _infoBox(
        context,
        child: Column(children: [
          row('Network (SSID)', Text(w.ssid, style: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.w800))),
          row('Security', Text(w.security, style: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.w600))),
          if (w.security != 'Open')
            row(
              'Password',
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text(reveal.value ? w.password : '••••••••••••',
                    style: const TextStyle(fontFamily: 'monospace',
                        fontWeight: FontWeight.w800,
                        fontSize: 12)),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => reveal.value = !reveal.value,
                  child: Text(reveal.value ? 'Hide' : 'Show',
                      style: const TextStyle(color: AppColors.indigo,
                          fontWeight: FontWeight.w700,
                          fontSize: 11)),
                ),
              ]),
            ),
        ]),
      ),
      _notice(context, Icons.lock_outline, const Color(0xFF818CF8),
          'WiFi passwords stay local and are never silently connected or uploaded.'),
      Row(children: [
        Expanded(
          child: GradientButton(
            label: 'Copy Password',
            icon: Icons.copy_rounded,
            onPressed: w.password.isEmpty ? null : () =>
                copyToClipboard(context, ref, w.password),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SoftButton(
            label: 'Copy SSID',
            icon: Icons.wifi,
            onPressed: () => copyToClipboard(context, ref, w.ssid),
          ),
        ),
      ]),
    ]);
  }
}

// ------------------------------ Contact ------------------------------------
class _ContactBody extends ConsumerWidget {
  const _ContactBody({required this.record});

  final QrRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = QrParser.parseContact(record.content);

    Future<void> save() async {
      try {
        await FlutterContacts.native.showCreator(
          contact: Contact(
            name: Name(first: c.name),
            phones: c.phone.isEmpty ? [] : [Phone(number: c.phone)],
            emails: c.email.isEmpty ? [] : [Email(address: c.email)],
            organizations: c.company.isEmpty && c.title.isEmpty
                ? []
                : [Organization(jobTitle: c.company, name: c.title)],
          ),
        );
      } catch (_) {
        if (context.mounted) {
          showToast(context, 'Could not open Contacts', type: ToastType.error);
        }
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _infoBox(
        context,
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(
                  colors: [Color(0xFF0EA5E9), AppColors.indigo]),
            ),
            child: Text(c.name.isEmpty ? '?' : c.name[0].toUpperCase(),
                style: const TextStyle(color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w800)),
              if (c.company.isNotEmpty) Text(c.company,
                  style: TextStyle(fontSize: 12, color: context.muted)),
              if (c.phone.isNotEmpty) Text(c.phone, style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.emerald,
                  fontWeight: FontWeight.w600)),
              if (c.email.isNotEmpty) Text(c.email,
                  style: TextStyle(fontSize: 12, color: context.muted)),
            ]),
          ),
        ]),
      ),
      Row(children: [
        Expanded(child: GradientButton(label: 'Save to Contacts',
            icon: Icons.person_add_alt_1,
            onPressed: save)),
        const SizedBox(width: 8),
        Expanded(
          child: SoftButton(
            label: 'Copy Phone',
            icon: Icons.copy_rounded,
            onPressed: c.phone.isEmpty ? null : () =>
                copyToClipboard(context, ref, c.phone),
          ),
        ),
      ]),
    ]);
  }
}

// ------------------- Text / Barcode / tel / mail / sms / geo ---------------
class _GenericBody extends ConsumerWidget {
  const _GenericBody({required this.record});

  final QrRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final isBarcode = record.type == QrType.barcode;
    final uri = primaryUri(record);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _infoBox(
        context,
        child: Column(children: [
          if (isBarcode && record.format != null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                  color: const Color(0xFFA855F7).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20)),
              child: Text(record.format!, style: const TextStyle(fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFA855F7))),
            ),
          SelectableText(
            record.content,
            textAlign: isBarcode ? TextAlign.center : TextAlign.start,
            style: isBarcode
                ? const TextStyle(fontFamily: 'monospace',
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: 2)
                : const TextStyle(fontSize: 13, height: 1.4),
          ),
        ]),
      ),
      Row(children: [
        Expanded(child: GradientButton(label: s.t('copy'),
            icon: Icons.copy_rounded,
            onPressed: () => copyToClipboard(context, ref, record.content))),
        const SizedBox(width: 8),
        Expanded(
          child: SoftButton(
            label: isBarcode ? 'Web Search' : (uri != null ? 'Open' : s.t(
                'share')),
            icon: isBarcode ? Icons.search : (uri != null
                ? Icons.open_in_new
                : Icons.share_rounded),
            onPressed: () async {
              if (isBarcode) {
                launchUrl(Uri.https(
                    'www.google.com', '/search', {'q': record.content}),
                    mode: LaunchMode.externalApplication);
              } else if (uri != null) {
                launchUrl(uri, mode: LaunchMode.externalApplication);
              } else {
                await SharePlus.instance.share(
                  ShareParams(
                    text: record.content,
                  ),
                );
              }
            },
          ),
        ),
      ]),
    ]);
  }
}
