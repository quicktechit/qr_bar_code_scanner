import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../core/theme/quick_tech_app_theme.dart';
import '../../core/utils/quick_tech_qr_parser.dart';
import '../../core/utils/quick_tech_qr_type_meta.dart';
import '../../data/local/quick_tech_local_store.dart';
import '../../data/models/quick_tech_qr_record.dart';
import '../../providers/quick_tech_core_providers.dart';
import '../../providers/quick_tech_history_provider.dart';
import '../../providers/quick_tech_qr_style_provider.dart';
import '../../providers/quick_tech_settings_provider.dart';
import '../../widgets/quick_tech_common.dart';
import '../premium/quick_tech_premium_sheet.dart';
import 'quick_tech_qr_preview_screen.dart';

void openCreateForm(BuildContext context, QrType type) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => CreateFormScreen(type: type)));
}

/// Opens the preview/customizer for an already-saved generated record.
void openQrPreview(BuildContext context, WidgetRef ref, QrRecord record) {
  if (record.style != null) ref.read(qrStyleProvider.notifier).set(record.style!);
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => QrPreviewScreen(recordId: record.id)));
}

/// Step 2 of Create: type-specific form -> payload -> saved to Generated history.
class CreateFormScreen extends HookConsumerWidget {
  const CreateFormScreen({super.key, required this.type});
  final QrType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final meta = metaFor(type);
    final formKey = useMemoized(() => GlobalKey<FormState>());

    // Lazily created controllers, disposed together.
    final controllers = useMemoized(() => <String, TextEditingController>{});
    useEffect(() => () {
          for (final c in controllers.values) {
            c.dispose();
          }
        }, const []);
    TextEditingController ctl(String k, [String initial = '']) =>
        controllers.putIfAbsent(k, () => TextEditingController(text: initial));
    String v(String k) => controllers[k]?.text.trim() ?? '';

    final wifiSec = useState('WPA');
    final wifiHidden = useState(false);
    final eventDate = useState<DateTime?>(null);

    Widget field(String key, String label,
        {bool required = false,
        String? hint,
        String initial = '',
        TextInputType? keyboard,
        int maxLines = 1,
        String? Function(String)? extra}) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(required ? '$label *' : label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          TextFormField(
            controller: ctl(key, initial),
            keyboardType: keyboard,
            maxLines: maxLines,
            style: const TextStyle(fontSize: 13),
            decoration: _inputDecoration(context, hint),
            validator: (val) {
              final t = (val ?? '').trim();
              if (required && t.isEmpty) return 'Required';
              return extra?.call(t);
            },
          ),
        ]),
      );
    }

    List<Widget> fields() {
      switch (type) {
        case QrType.url:
          return [field('url', 'Website URL', required: true, hint: 'https://example.com', initial: 'https://', keyboard: TextInputType.url)];
        case QrType.wifi:
          return [
            field('ssid', 'Network Name (SSID)', required: true, hint: 'My_WiFi_5G'),
            if (wifiSec.value != 'nopass') field('pass', 'Password', hint: 'Password'),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: DropdownButtonFormField<String>(
                initialValue: wifiSec.value,
                decoration: _inputDecoration(context, null).copyWith(labelText: 'Security Type'),
                items: const [
                  DropdownMenuItem(value: 'WPA', child: Text('WPA/WPA2')),
                  DropdownMenuItem(value: 'WEP', child: Text('WEP')),
                  DropdownMenuItem(value: 'nopass', child: Text('Open Network')),
                ],
                onChanged: (x) => wifiSec.value = x ?? 'WPA',
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: AppColors.emerald,
              value: wifiHidden.value,
              onChanged: (x) => wifiHidden.value = x ?? false,
              title: const Text('Hidden Network', style: TextStyle(fontSize: 12)),
            ),
          ];
        case QrType.contact:
          return [
            field('name', 'Full Name', required: true, hint: 'Tanvir Ahmed'),
            field('phone', 'Phone', required: true, hint: '+8801711000000', keyboard: TextInputType.phone),
            field('email', 'Email', hint: 'name@email.com', keyboard: TextInputType.emailAddress),
            field('company', 'Company', hint: 'QuickTech IT'),
            field('role', 'Job Title', hint: 'Product Manager'),
            field('web', 'Website', hint: 'https://quicktechit.com', keyboard: TextInputType.url),
            field('addr', 'Address', hint: 'Dhaka, Bangladesh'),
          ];
        case QrType.text:
          return [field('text', 'Plain Text', required: true, hint: 'Enter your message...', maxLines: 4)];
        case QrType.whatsapp:
          return [
            field('phone', 'WhatsApp Number (with country code)', required: true, hint: '8801711000000', keyboard: TextInputType.phone),
            field('msg', 'Pre-filled Message', hint: 'Hello! Interested in your service.'),
          ];
        case QrType.phone:
          return [field('phone', 'Phone Number', required: true, hint: '+8801711000000', keyboard: TextInputType.phone)];
        case QrType.email:
          return [
            field('email', 'Recipient Email', required: true, hint: 'support@quicktechit.com', keyboard: TextInputType.emailAddress,
                extra: (t) => t.contains('@') ? null : 'Enter a valid email'),
            field('subject', 'Subject', hint: 'Inquiry'),
            field('body', 'Message', hint: 'Hello...', maxLines: 3),
          ];
        case QrType.sms:
          return [
            field('phone', 'Phone Number', required: true, hint: '+8801711000000', keyboard: TextInputType.phone),
            field('msg', 'SMS Text', hint: 'Type message...', maxLines: 3),
          ];
        case QrType.location:
          String? numCheck(String t) => double.tryParse(t) == null ? 'Enter a number' : null;
          return [
            Row(children: [
              Expanded(child: field('lat', 'Latitude', required: true, initial: '23.8103', keyboard: const TextInputType.numberWithOptions(decimal: true, signed: true), extra: numCheck)),
              const SizedBox(width: 10),
              Expanded(child: field('lng', 'Longitude', required: true, initial: '90.4125', keyboard: const TextInputType.numberWithOptions(decimal: true, signed: true), extra: numCheck)),
            ]),
          ];
        case QrType.calendar:
          return [
            field('title', 'Event Title', required: true, hint: 'Product Launch'),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.event, size: 18),
                label: Text(eventDate.value == null
                    ? 'Pick date & time *'
                    : '${eventDate.value!.year}-${eventDate.value!.month.toString().padLeft(2, '0')}-${eventDate.value!.day.toString().padLeft(2, '0')}  '
                        '${eventDate.value!.hour.toString().padLeft(2, '0')}:${eventDate.value!.minute.toString().padLeft(2, '0')}'),
                onPressed: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(context: context, initialDate: now, firstDate: now.subtract(const Duration(days: 1)), lastDate: now.add(const Duration(days: 3650)));
                  if (d == null || !context.mounted) return;
                  final t = await showTimePicker(context: context, initialTime: TimeOfDay.now());
                  if (t == null) return;
                  eventDate.value = DateTime(d.year, d.month, d.day, t.hour, t.minute);
                },
              ),
            ),
            field('loc', 'Location', hint: 'Dhaka, BD'),
          ];
        case QrType.barcode:
          return const [];
      }
    }

    Future<void> submit() async {
      if (!formKey.currentState!.validate()) return;
      if (type == QrType.calendar && eventDate.value == null) {
        showToast(context, 'Pick a date & time', type: ToastType.error);
        return;
      }

      String payload;
      String title;
      switch (type) {
        case QrType.url:
          var u = v('url');
          if (!u.contains('://')) u = 'https://$u';
          payload = u;
          title = Uri.tryParse(u)?.host ?? u;
        case QrType.wifi:
          payload = QrParser.buildWifi(ssid: v('ssid'), pass: v('pass'), security: wifiSec.value, hidden: wifiHidden.value);
          title = 'WiFi: ${v('ssid')}';
        case QrType.contact:
          payload = QrParser.buildVCard(
            name: v('name'), phone: v('phone'), email: v('email'), company: v('company'),
            role: v('role'), web: v('web'), addr: v('addr'),
          );
          title = v('name');
        case QrType.text:
          payload = v('text');
          title = payload.length > 26 ? '${payload.substring(0, 26)}…' : payload;
        case QrType.whatsapp:
          final p = v('phone').replaceAll(RegExp(r'\D'), '');
          final m = v('msg');
          payload = 'https://wa.me/$p${m.isEmpty ? '' : '?text=${Uri.encodeComponent(m)}'}';
          title = 'WhatsApp: $p';
        case QrType.phone:
          payload = 'tel:${v('phone')}';
          title = v('phone');
        case QrType.email:
          final q = [
            if (v('subject').isNotEmpty) 'subject=${Uri.encodeComponent(v('subject'))}',
            if (v('body').isNotEmpty) 'body=${Uri.encodeComponent(v('body'))}',
          ].join('&');
          payload = 'mailto:${v('email')}${q.isEmpty ? '' : '?$q'}';
          title = v('email');
        case QrType.sms:
          payload = 'SMSTO:${v('phone')}:${v('msg')}';
          title = 'SMS: ${v('phone')}';
        case QrType.location:
          payload = 'geo:${v('lat')},${v('lng')}';
          title = 'Geo (${v('lat')}, ${v('lng')})';
        case QrType.calendar:
          payload = QrParser.buildEvent(title: v('title'), start: eventDate.value!, location: v('loc'));
          title = v('title');
        case QrType.barcode:
          return;
      }

      final settings = ref.read(settingsProvider);
      final history = ref.read(historyProvider);
      final totalCount = history.scanned.length + history.generated.length;

      if (!settings.isPro && totalCount >= settings.freeMaxScans) {
        if (context.mounted) {
          showToast(
            context,
            'Free limit of ${settings.freeMaxScans} items reached. Upgrade to Pro for unlimited QR creation!',
            type: ToastType.error,
          );
          await showPremiumSheet(context, ref);
        }
        return;
      }

      final record = QrRecord(
        id: QrParser.buildId(),
        type: type,
        title: title,
        content: payload,
        createdAt: DateTime.now(),
        source: ScanSource.generated,
        style: ref.read(qrStyleProvider),
      );
      await ref.read(historyProvider.notifier).add(Bucket.generated, record);
      ref.read(analyticsProvider).qrGenerated(type: type.name);

      if (!context.mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => QrPreviewScreen(recordId: record.id)));
    }

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
          children: [
            Row(children: [
              IconButton.filledTonal(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, size: 18)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(meta.name(s.isBn), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  Text('Enter details to generate QR', style: TextStyle(fontSize: 11, color: context.muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            AppCard(
              radius: 24,
              padding: const EdgeInsets.all(16),
              child: Form(
                key: formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...fields(),
                    const SizedBox(height: 4),
                    GradientButton(label: s.t('generate_btn'), icon: Icons.auto_awesome, onPressed: submit),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

InputDecoration _inputDecoration(BuildContext context, String? hint) => InputDecoration(
      hintText: hint,
      isDense: true,
      filled: true,
      fillColor: context.chipColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      hintStyle: TextStyle(fontSize: 12, color: context.muted.withValues(alpha:0.7)),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.borderColor)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.borderColor)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.emerald)),
    );
