import 'package:material_ui/material_ui.dart';

enum QrType {
  url,
  wifi,
  contact,
  text,
  barcode,
  whatsapp,
  phone,
  email,
  sms,
  location,
  calendar;

  static QrType parse(String? v) =>
      QrType.values.firstWhere((e) => e.name == v, orElse: () => QrType.text);
}

enum ScanSource {
  camera,
  gallery,
  generated;

  static ScanSource parse(String? v) =>
      ScanSource.values.firstWhere((e) => e.name == v, orElse: () => ScanSource.camera);
}

enum DotStyle { square, rounded, dots }

enum CenterLogo { none, qr, wifi, link, contact }

/// Visual style of a generated QR (colours are stored as ARGB ints).
@immutable
class QrStyle {
  const QrStyle({
    this.fg = 0xFF0F172A,
    this.bg = 0xFFFFFFFF,
    this.dots = DotStyle.rounded,
    this.logo = CenterLogo.none,
    this.res = 1024,
  });

  final int fg;
  final int bg;
  final DotStyle dots;
  final CenterLogo logo;
  final int res;

  Color get fgColor => Color(fg);
  Color get bgColor => Color(bg);

  QrStyle copyWith({int? fg, int? bg, DotStyle? dots, CenterLogo? logo, int? res}) => QrStyle(
        fg: fg ?? this.fg,
        bg: bg ?? this.bg,
        dots: dots ?? this.dots,
        logo: logo ?? this.logo,
        res: res ?? this.res,
      );

  Map<String, dynamic> toJson() => {
        'fg': fg,
        'bg': bg,
        'dots': dots.name,
        'logo': logo.name,
        'res': res,
      };

  factory QrStyle.fromJson(Map<String, dynamic> j) => QrStyle(
        fg: (j['fg'] as num?)?.toInt() ?? 0xFF0F172A,
        bg: (j['bg'] as num?)?.toInt() ?? 0xFFFFFFFF,
        dots: DotStyle.values.firstWhere((e) => e.name == j['dots'], orElse: () => DotStyle.rounded),
        logo: CenterLogo.values.firstWhere((e) => e.name == j['logo'], orElse: () => CenterLogo.none),
        res: (j['res'] as num?)?.toInt() ?? 1024,
      );
}

/// A single scanned or generated record persisted in SQLite.
@immutable
class QrRecord {
  const QrRecord({
    required this.id,
    required this.type,
    required this.title,
    required this.content,
    required this.createdAt,
    this.isFavorite = false,
    this.source = ScanSource.camera,
    this.format,
    this.style,
  });

  final String id;
  final QrType type;
  final String title;
  final String content;
  final DateTime createdAt;
  final bool isFavorite;
  final ScanSource source;
  final String? format; // e.g. EAN-13 for barcodes
  final QrStyle? style; // only for generated codes

  QrRecord copyWith({
    String? title,
    DateTime? createdAt,
    bool? isFavorite,
    ScanSource? source,
    String? format,
    QrStyle? style,
  }) =>
      QrRecord(
        id: id,
        type: type,
        title: title ?? this.title,
        content: content,
        createdAt: createdAt ?? this.createdAt,
        isFavorite: isFavorite ?? this.isFavorite,
        source: source ?? this.source,
        format: format ?? this.format,
        style: style ?? this.style,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'title': title,
        'content': content,
        'createdAt': createdAt.toIso8601String(),
        'isFavorite': isFavorite,
        'source': source.name,
        'format': format,
        'style': style?.toJson(),
      };

  factory QrRecord.fromJson(Map<String, dynamic> j) => QrRecord(
        id: j['id'] as String,
        type: QrType.parse(j['type'] as String?),
        title: (j['title'] as String?) ?? '',
        content: (j['content'] as String?) ?? '',
        createdAt: DateTime.tryParse((j['createdAt'] as String?) ?? '') ?? DateTime.now(),
        isFavorite: (j['isFavorite'] as bool?) ?? false,
        source: ScanSource.parse(j['source'] as String?),
        format: j['format'] as String?,
        style: j['style'] == null
            ? null
            : QrStyle.fromJson(Map<String, dynamic>.from(j['style'] as Map)),
      );
}

/// Persisted user preferences.
@immutable
class AppSettings {
  const AppSettings({
    this.darkMode = true,
    this.lang = 'en',
    this.vibrate = true,
    this.beep = true,
    this.isPro = false,
    this.analyticsEnabled = true,
    this.autoSync = true,
    this.freeMaxScans = 10,
  });

  final bool darkMode;
  final String lang;
  final bool vibrate;
  final bool beep;
  final bool isPro;
  final bool analyticsEnabled;
  final bool autoSync; // background cloud sync while signed in
  final int freeMaxScans;

  AppSettings copyWith({
    bool? darkMode,
    String? lang,
    bool? vibrate,
    bool? beep,
    bool? isPro,
    bool? analyticsEnabled,
    bool? autoSync,
    int? freeMaxScans,
  }) =>
      AppSettings(
        darkMode: darkMode ?? this.darkMode,
        lang: lang ?? this.lang,
        vibrate: vibrate ?? this.vibrate,
        beep: beep ?? this.beep,
        isPro: isPro ?? this.isPro,
        analyticsEnabled: analyticsEnabled ?? this.analyticsEnabled,
        autoSync: autoSync ?? this.autoSync,
        freeMaxScans: freeMaxScans ?? this.freeMaxScans,
      );

  Map<String, dynamic> toJson() => {
        'darkMode': darkMode,
        'lang': lang,
        'vibrate': vibrate,
        'beep': beep,
        'isPro': isPro,
        'analyticsEnabled': analyticsEnabled,
        'autoSync': autoSync,
        'freeMaxScans': freeMaxScans,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        darkMode: (j['darkMode'] as bool?) ?? true,
        lang: (j['lang'] as String?) ?? 'en',
        vibrate: (j['vibrate'] as bool?) ?? true,
        beep: (j['beep'] as bool?) ?? true,
        isPro: (j['isPro'] as bool?) ?? false,
        analyticsEnabled: (j['analyticsEnabled'] as bool?) ?? true,
        autoSync: (j['autoSync'] as bool?) ?? true,
        freeMaxScans: (j['freeMaxScans'] as int?) ?? 10,
      );
}
