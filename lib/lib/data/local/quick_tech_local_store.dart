import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/quick_tech_qr_record.dart';

enum Bucket { scanned, generated }

/// SQLite storage (sqflite). Everything stays on-device (local-first privacy).
///
/// Tables
///   records  (id PK, bucket, type, title, content, created_at, is_favorite, source, format, style)
///   settings (key PK, value)
///
/// [init] opens the DB and loads everything into memory once, so the Riverpod
/// providers can keep their synchronous `build()`. Writes update the in-memory
/// cache immediately and are persisted to SQLite asynchronously.
class LocalStore {
  static const _dbName = 'quick_qr.db';
  static const _dbVersion = 1;
  static const _settingsKey = 'app';

  static late Database _db;
  static final Map<Bucket, Map<String, QrRecord>> _cache = {
    Bucket.scanned: {},
    Bucket.generated: {},
  };
  static AppSettings _settings = const AppSettings();

  /// Call once from main() before runApp().
  static Future<void> init() async {
    final path = p.join(await getDatabasesPath(), _dbName);
    _db = await openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, v) async {
        await db.execute('''
          CREATE TABLE records (
            id TEXT PRIMARY KEY,
            bucket TEXT NOT NULL,
            type TEXT NOT NULL,
            title TEXT NOT NULL,
            content TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            is_favorite INTEGER NOT NULL DEFAULT 0,
            source TEXT NOT NULL,
            format TEXT,
            style TEXT
          )
        ''');
        await db.execute('CREATE INDEX idx_records_bucket_created ON records(bucket, created_at DESC)');
        await db.execute('CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
      },
    );

    // Load into memory.
    final rows = await _db.query('records', orderBy: 'created_at DESC');
    for (final row in rows) {
      try {
        final bucket = Bucket.values.firstWhere((b) => b.name == row['bucket']);
        final r = _fromRow(row);
        _cache[bucket]![r.id] = r;
      } catch (e) {
        debugPrint('Skipping corrupt row: $e');
      }
    }

    final s = await _db.query('settings', where: 'key = ?', whereArgs: [_settingsKey], limit: 1);
    if (s.isNotEmpty) {
      try {
        _settings = AppSettings.fromJson(jsonDecode(s.first['value'] as String) as Map<String, dynamic>);
      } catch (_) {}
    }
  }

  // ---------------- records ----------------
  List<QrRecord> readAll(Bucket b) {
    final list = _cache[b]!.values.toList()..sort((a, c) => c.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<void> put(Bucket b, QrRecord r) async {
    _cache[b]![r.id] = r;
    await _db.insert('records', _toRow(b, r), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> delete(Bucket b, String id) async {
    _cache[b]!.remove(id);
    await _db.delete('records', where: 'id = ? AND bucket = ?', whereArgs: [id, b.name]);
  }

  Future<void> clear(Bucket b) async {
    _cache[b]!.clear();
    await _db.delete('records', where: 'bucket = ?', whereArgs: [b.name]);
  }

  // ---------------- settings ----------------
  AppSettings readSettings() => _settings;

  Future<void> writeSettings(AppSettings s) async {
    _settings = s;
    await _db.insert(
      'settings',
      {'key': _settingsKey, 'value': jsonEncode(s.toJson())},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------- mapping ----------------
  static Map<String, Object?> _toRow(Bucket b, QrRecord r) => {
        'id': r.id,
        'bucket': b.name,
        'type': r.type.name,
        'title': r.title,
        'content': r.content,
        'created_at': r.createdAt.millisecondsSinceEpoch,
        'is_favorite': r.isFavorite ? 1 : 0,
        'source': r.source.name,
        'format': r.format,
        'style': r.style == null ? null : jsonEncode(r.style!.toJson()),
      };

  static QrRecord _fromRow(Map<String, Object?> row) => QrRecord(
        id: row['id'] as String,
        type: QrType.parse(row['type'] as String?),
        title: row['title'] as String,
        content: row['content'] as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
        isFavorite: (row['is_favorite'] as int) == 1,
        source: ScanSource.parse(row['source'] as String?),
        format: row['format'] as String?,
        style: row['style'] == null
            ? null
            : QrStyle.fromJson(jsonDecode(row['style'] as String) as Map<String, dynamic>),
      );
}
