import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

import '../security/key_manager.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// Database tidak berenkripsi (build tanpa sqlite3mc) ditolak.
class EncryptionUnavailableException implements Exception {
  const EncryptionUnavailableException();
  @override
  String toString() =>
      'EncryptionUnavailableException: sqlite3mc tidak aktif; '
      'cek hooks.user_defines.sqlite3.source di pubspec.yaml';
}

@DriftDatabase(
  tables: [
    DocumentTypes,
    Documents,
    DocumentFields,
    Attachments,
    Reminders,
    AppSettings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// Buka (atau buat) file DB terenkripsi dengan [masterKey].
  factory AppDatabase.encrypted(File file, Uint8List masterKey) {
    final hex = KeyManager.toHex(masterKey);
    return AppDatabase(
      NativeDatabase(
        file,
        setup: (sql.Database raw) {
          _applyKey(raw, hex);
        },
      ),
    );
  }

  /// Lokasi bawaan: folder dokumen privat aplikasi.
  static Future<File> defaultFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File(p.join(dir.path, 'laci.db'));
  }

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  static void _applyKey(sql.Database raw, String hexKey) {
    // Kunci dipasang dulu: file terenkripsi tak bisa di-prepare tanpa kunci.
    raw.execute("PRAGMA key = '$hexKey'");
    // Pastikan build memuat SQLite3MultipleCiphers, bukan SQLite polos
    // (SQLite polos mengabaikan PRAGMA key dan menyimpan data tanpa enkripsi).
    try {
      raw.select('select sqlite3mc_version()');
    } on sql.SqliteException catch (e) {
      // Salah kunci: sqlite3mc ada tapi file tak terbaca; lempar apa adanya.
      if (e.message.contains('no such function')) {
        throw const EncryptionUnavailableException();
      }
      rethrow;
    }
    // Paksa verifikasi kunci: salah kunci gagal di sini, bukan nanti.
    raw.select('select count(*) from sqlite_master');
  }
}
