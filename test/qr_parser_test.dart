import 'package:flutter_test/flutter_test.dart';
import 'package:quick_qr_scanner/core/utils/quick_tech_qr_parser.dart';
import 'package:quick_qr_scanner/data/models/quick_tech_qr_record.dart';

void main() {
  test('parses a WiFi payload with escaped characters', () {
    final w = QrParser.parseWifi(r'WIFI:T:WPA;S:Cafe\;Dhaka;P:pa\:ss;H:true;;')!;
    expect(w.ssid, 'Cafe;Dhaka');
    expect(w.password, 'pa:ss');
    expect(w.hidden, isTrue);
    expect(w.security, 'WPA/WPA2');
  });

  test('buildWifi -> parseWifi round trip', () {
    final raw = QrParser.buildWifi(ssid: 'My;Net', pass: 'p:w', security: 'WPA');
    final w = QrParser.parseWifi(raw)!;
    expect(w.ssid, 'My;Net');
    expect(w.password, 'p:w');
  });

  test('detects record types', () {
    expect(QrParser.parse('https://quicktechit.com/x').type, QrType.url);
    expect(QrParser.parse('BEGIN:VCARD\nFN:Tanvir\nEND:VCARD').type, QrType.contact);
    expect(QrParser.parse('tel:+8801711000000').type, QrType.phone);
    expect(QrParser.parse('geo:23.8,90.4').type, QrType.location);
    expect(QrParser.parse('8941100310248', barcodeFormat: 'EAN-13').type, QrType.barcode);
    expect(QrParser.parse('just some text').type, QrType.text);
  });

  test('QrRecord json round trip', () {
    final r = QrParser.parse('https://quicktechit.com').copyWith(isFavorite: true);
    final back = QrRecord.fromJson(r.toJson());
    expect(back.id, r.id);
    expect(back.isFavorite, isTrue);
    expect(back.type, QrType.url);
  });
}
