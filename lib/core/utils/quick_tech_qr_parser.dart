import 'package:uuid/uuid.dart';

import '../../data/models/quick_tech_qr_record.dart';

const _uuid = Uuid();

/// Result of parsing a WIFI: payload.
class WifiInfo {
  const WifiInfo({required this.ssid, required this.password, required this.security, required this.hidden});
  final String ssid;
  final String password;
  final String security;
  final bool hidden;
}

class ContactInfo {
  const ContactInfo({required this.name, this.phone = '', this.email = '', this.company = '', this.title = ''});
  final String name;
  final String phone;
  final String email;
  final String company;
  final String title;
}

class QrParser {
  QrParser._();

  /// Turns a raw scanned string into a typed record.
  /// [barcodeFormat] is the human label (e.g. "EAN-13") for 1-D barcodes, or null for QR.
  static QrRecord parse(String raw, {String? barcodeFormat, ScanSource source = ScanSource.camera}) {
    final value = raw.trim();
    final lower = value.toLowerCase();
    var type = QrType.text;
    var title = value.length > 40 ? '${value.substring(0, 40)}…' : value;

    if (barcodeFormat != null) {
      type = QrType.barcode;
      title = '$barcodeFormat Barcode';
    } else if (lower.startsWith('wifi:')) {
      type = QrType.wifi;
      final w = parseWifi(value);
      title = w?.ssid ?? 'WiFi Network';
    } else if (lower.startsWith('begin:vcard')) {
      type = QrType.contact;
      title = parseContact(value).name;
    } else if (lower.startsWith('begin:vevent') || lower.startsWith('begin:vcalendar')) {
      type = QrType.calendar;
      title = _vField(value, 'SUMMARY') ?? 'Calendar Event';
    } else if (lower.startsWith('https://wa.me/') || lower.startsWith('https://api.whatsapp.com/')) {
      type = QrType.whatsapp;
      title = 'WhatsApp';
    } else if (lower.startsWith('http://') || lower.startsWith('https://')) {
      type = QrType.url;
      title = Uri.tryParse(value)?.host ?? title;
    } else if (lower.startsWith('tel:')) {
      type = QrType.phone;
      title = value.substring(4);
    } else if (lower.startsWith('mailto:')) {
      type = QrType.email;
      title = value.substring(7).split('?').first;
    } else if (lower.startsWith('smsto:') || lower.startsWith('sms:')) {
      type = QrType.sms;
      title = 'SMS';
    } else if (lower.startsWith('geo:')) {
      type = QrType.location;
      title = value.substring(4);
    }

    return QrRecord(
      id: _uuid.v4(),
      type: type,
      title: title.isEmpty ? 'Unknown' : title,
      content: value,
      createdAt: DateTime.now(),
      source: source,
      format: barcodeFormat,
    );
  }

  static String? hostOf(String url) => Uri.tryParse(url)?.host;

  /// WIFI:T:WPA;S:name;P:pass;H:true;;  (handles \\; \\: \\\\ escapes)
  static WifiInfo? parseWifi(String raw) {
    if (!raw.toUpperCase().startsWith('WIFI:')) return null;
    final body = raw.substring(5);

    // 1) split on unescaped ';' while un-escaping characters
    final segments = <String>[];
    final cur = StringBuffer();
    var escaped = false;
    for (final ch in body.split('')) {
      if (escaped) {
        cur.write(ch);
        escaped = false;
      } else if (ch == r'\') {
        escaped = true;
      } else if (ch == ';') {
        segments.add(cur.toString());
        cur.clear();
      } else {
        cur.write(ch);
      }
    }
    if (cur.isNotEmpty) segments.add(cur.toString());

    // 2) each segment is KEY:VALUE (split on the first ':')
    final fields = <String, String>{};
    for (final seg in segments) {
      final i = seg.indexOf(':');
      if (i <= 0) continue;
      fields[seg.substring(0, i).toUpperCase()] = seg.substring(i + 1);
    }

    final sec = (fields['T'] ?? 'WPA').toUpperCase();
    return WifiInfo(
      ssid: fields['S'] ?? '',
      password: fields['P'] ?? '',
      security: sec == 'NOPASS' ? 'Open' : (sec == 'WEP' ? 'WEP' : 'WPA/WPA2'),
      hidden: (fields['H'] ?? '').toLowerCase() == 'true',
    );
  }

  static ContactInfo parseContact(String raw) {
    return ContactInfo(
      name: _vField(raw, 'FN') ?? _vField(raw, 'N')?.replaceAll(';', ' ').trim() ?? 'Contact',
      phone: _vField(raw, 'TEL') ?? '',
      email: _vField(raw, 'EMAIL') ?? '',
      company: _vField(raw, 'ORG') ?? '',
      title: _vField(raw, 'TITLE') ?? '',
    );
  }

  /// Reads a vCard/vEvent field, tolerating parameters like TEL;TYPE=CELL:+880...
  static String? _vField(String raw, String name) {
    final re = RegExp('^$name(?:;[^:]*)?:(.*)\$', multiLine: true, caseSensitive: false);
    final m = re.firstMatch(raw);
    final v = m?.group(1)?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }

  // ---------------- Payload builders (Create flow) ----------------

  static String _wifiEscape(String s) => s.replaceAllMapped(RegExp(r'([\\;,:"])'), (m) => '\\${m[1]}');

  static String buildWifi({required String ssid, String pass = '', String security = 'WPA', bool hidden = false}) {
    final p = security == 'nopass' ? '' : 'P:${_wifiEscape(pass)};';
    return 'WIFI:T:$security;S:${_wifiEscape(ssid)};$p${hidden ? 'H:true;' : ''};';
  }

  static String buildVCard({
    required String name,
    required String phone,
    String email = '',
    String company = '',
    String role = '',
    String web = '',
    String addr = '',
  }) {
    final lines = <String>[
      'BEGIN:VCARD',
      'VERSION:3.0',
      'FN:$name',
      'TEL:$phone',
      if (email.isNotEmpty) 'EMAIL:$email',
      if (company.isNotEmpty) 'ORG:$company',
      if (role.isNotEmpty) 'TITLE:$role',
      if (web.isNotEmpty) 'URL:$web',
      if (addr.isNotEmpty) 'ADR:;;$addr;;;;',
      'END:VCARD',
    ];
    return lines.join('\n');
  }

  static String buildEvent({required String title, required DateTime start, String location = ''}) {
    String f(DateTime d) {
      String two(int n) => n.toString().padLeft(2, '0');
      return '${d.year}${two(d.month)}${two(d.day)}T${two(d.hour)}${two(d.minute)}00';
    }

    return [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'BEGIN:VEVENT',
      'SUMMARY:$title',
      'DTSTART:${f(start)}',
      'DTEND:${f(start.add(const Duration(hours: 1)))}',
      if (location.isNotEmpty) 'LOCATION:$location',
      'END:VEVENT',
      'END:VCALENDAR',
    ].join('\n');
  }

  static String buildId() => _uuid.v4();
}
