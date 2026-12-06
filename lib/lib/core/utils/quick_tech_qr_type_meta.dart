import 'package:material_ui/material_ui.dart';

import '../../data/models/quick_tech_qr_record.dart';

/// Creator-grid metadata (10 offline QR types) - mirrors QR_TYPES in the prototype.
class QrTypeMeta {
  const QrTypeMeta(this.type, this.label, this.bn, this.icon, this.c1, this.c2);
  final QrType type;
  final String label;
  final String bn;
  final IconData icon;
  final Color c1;
  final Color c2;

  LinearGradient get gradient =>
      LinearGradient(colors: [c1, c2], begin: Alignment.topLeft, end: Alignment.bottomRight);

  String name(bool isBn) => isBn ? bn : label;
}

const createTypes = <QrTypeMeta>[
  QrTypeMeta(QrType.url, 'Website URL', 'ওয়েবসাইট', Icons.public, Color(0xFF10B981), Color(0xFF14B8A6)),
  QrTypeMeta(QrType.wifi, 'WiFi Network', 'ওয়াইফাই', Icons.wifi, Color(0xFF6366F1), Color(0xFF7C3AED)),
  QrTypeMeta(QrType.contact, 'Contact vCard', 'কন্টাক্ট', Icons.person, Color(0xFF0EA5E9), Color(0xFF2563EB)),
  QrTypeMeta(QrType.text, 'Plain Text', 'সাধারণ টেক্সট', Icons.notes, Color(0xFFF59E0B), Color(0xFFF97316)),
  QrTypeMeta(QrType.whatsapp, 'WhatsApp', 'হোয়াটসঅ্যাপ', Icons.chat_bubble, Color(0xFF22C55E), Color(0xFF059669)),
  QrTypeMeta(QrType.phone, 'Phone', 'ফোন নম্বর', Icons.phone, Color(0xFF06B6D4), Color(0xFF0D9488)),
  QrTypeMeta(QrType.email, 'Email', 'ইমেইল', Icons.mail, Color(0xFFF43F5E), Color(0xFFDB2777)),
  QrTypeMeta(QrType.sms, 'SMS', 'এসএমএস', Icons.sms, Color(0xFFA855F7), Color(0xFF4F46E5)),
  QrTypeMeta(QrType.location, 'Location', 'লোকেশন', Icons.place, Color(0xFFEF4444), Color(0xFFF97316)),
  QrTypeMeta(QrType.calendar, 'Calendar', 'ক্যালেন্ডার', Icons.event, Color(0xFFD946EF), Color(0xFF9333EA)),
];

QrTypeMeta metaFor(QrType t) =>
    createTypes.firstWhere((m) => m.type == t, orElse: () => createTypes[3]);

/// Small coloured badge used in lists / result sheet.
class TypeBadgeData {
  const TypeBadgeData(this.icon, this.color, this.label);
  final IconData icon;
  final Color color;
  final String label;
}

TypeBadgeData badgeFor(QrType t) {
  switch (t) {
    case QrType.url:
      return const TypeBadgeData(Icons.public, Color(0xFF10B981), 'URL');
    case QrType.wifi:
      return const TypeBadgeData(Icons.wifi, Color(0xFF6366F1), 'WiFi');
    case QrType.contact:
      return const TypeBadgeData(Icons.person, Color(0xFF0EA5E9), 'Contact');
    case QrType.text:
      return const TypeBadgeData(Icons.notes, Color(0xFFF59E0B), 'Text');
    case QrType.barcode:
      return const TypeBadgeData(Icons.view_week, Color(0xFFA855F7), 'Barcode');
    case QrType.whatsapp:
      return const TypeBadgeData(Icons.chat_bubble, Color(0xFF22C55E), 'WhatsApp');
    case QrType.phone:
      return const TypeBadgeData(Icons.phone, Color(0xFF06B6D4), 'Phone');
    case QrType.email:
      return const TypeBadgeData(Icons.mail, Color(0xFFF43F5E), 'Email');
    case QrType.sms:
      return const TypeBadgeData(Icons.sms, Color(0xFF8B5CF6), 'SMS');
    case QrType.location:
      return const TypeBadgeData(Icons.place, Color(0xFFEF4444), 'Location');
    case QrType.calendar:
      return const TypeBadgeData(Icons.event, Color(0xFFD946EF), 'Event');
  }
}
