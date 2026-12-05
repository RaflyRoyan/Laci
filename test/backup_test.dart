import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laci/core/database/app_database.dart';
import 'package:laci/core/security/file_crypto.dart';
import 'package:laci/features/backup/data/backup_crypto.dart';
import 'package:laci/features/backup/data/backup_service.dart';
import 'package:laci/features/documents/data/attachment_service.dart';
import 'package:laci/features/documents/data/document_repository.dart';
import 'package:laci/features/documents/data/file_vault.dart';

Uint8List _key(int seed) =>
    Uint8List.fromList(List<int>.generate(32, (i) => (i * 5 + seed) & 0xff));

BackupCrypto _fast() => BackupCrypto(argonMemoryKib: 64, argonIterations: 1);

bool _contains(Uint8List hay, List<int> needle) {
  for (var i = 0; i + needle.length <= hay.length; i++) {
    var ok = true;
    for (var j = 0; j < needle.length; j++) {
      if (hay[i + j] != needle[j]) {
        ok = false;
        break;
      }
    }
    if (ok) return true;
  }
  return false;
}

class _Env {
  _Env(int seed) {
    dir = Directory.systemTemp.createTempSync('laci_bak');
    db = AppDatabase(NativeDatabase.memory());
    repo = DocumentRepository(db);
    att = AttachmentService(repo, FileVault(Directory('${dir.path}/a'), FileCrypto(_key(seed))));
    svc = BackupService(repo, att, _fast());
  }
  late Directory dir;
  late AppDatabase db;
  late DocumentRepository repo;
  late AttachmentService att;
  late BackupService svc;
  Future<void> close() async {
    await db.close();
    dir.deleteSync(recursive: true);
  }
}

void main() {
  group('BackupCrypto', () {
    final plain = Uint8List.fromList(utf8.encode('NIK 3201234567890001 rahasia'));

    test('bolak-balik, dan tidak memuat isi asli', () async {
      final c = _fast();
      final blob = await c.encrypt(plain, 'password-bagus');
      expect(_contains(blob, utf8.encode('rahasia')), isFalse);
      expect(await c.decrypt(blob, 'password-bagus'), plain);
    });

    test('password salah dan file diubah ditolak', () async {
      final c = _fast();
      final blob = await c.encrypt(plain, 'password-bagus');
      await expectLater(c.decrypt(blob, 'salah-semua'), throwsA(isA<BackupException>()));
      final t1 = Uint8List.fromList(blob)..[blob.length - 1] ^= 1;
      await expectLater(c.decrypt(t1, 'password-bagus'), throwsA(isA<BackupException>()));
      // Header ikut diautentikasi.
      final t2 = Uint8List.fromList(blob)..[9] ^= 1;
      await expectLater(c.decrypt(t2, 'password-bagus'), throwsA(isA<BackupException>()));
    });

    test('bukan file Laci dan parameter berlebihan ditolak', () async {
      final c = _fast();
      await expectLater(c.decrypt(Uint8List(10), 'x'), throwsA(isA<BackupException>()));
      await expectLater(
        c.decrypt(Uint8List.fromList(List.filled(100, 1)), 'x'),
        throwsA(isA<BackupException>()),
      );
      final blob = await c.encrypt(plain, 'password-bagus');
      final huge = Uint8List.fromList(blob);
      huge[6] = 0x7f; // memori sangat besar
      await expectLater(c.decrypt(huge, 'password-bagus'), throwsA(isA<BackupException>()));
    });
  });

  group('BackupService', () {
    test('ekspor lalu impor di instalasi baru (kunci berbeda) memulihkan data dan foto', () async {
      final a = _Env(1);
      final b = _Env(2); // kunci master berbeda, seperti instalasi baru
      addTearDown(a.close);
      addTearDown(b.close);

      final photo = Uint8List.fromList(List<int>.generate(100, (i) => i));
      final id = await a.repo.create(
        DocumentInput(
          templateKey: 'sim',
          title: 'SIM A',
          expiryDate: DateTime(2030, 5, 17),
          notes: 'catatan',
          fields: const [
            FieldInput(key: 'nomor', label: 'Nomor SIM', value: '123456789012', sensitive: true),
          ],
        ),
      );
      await a.att.add(id, photo, 'image/png');

      final blob = await a.svc.export('password-cadangan');
      expect(_contains(blob, utf8.encode('123456789012')), isFalse);

      expect(await b.svc.import(blob, 'password-cadangan'), 1);
      final docs = await b.repo.watchAll().first;
      expect(docs, hasLength(1));
      final d = docs.single;
      expect(d.title, 'SIM A');
      expect(d.templateKey, 'sim');
      expect(d.expiryDate, DateTime(2030, 5, 17));
      expect(d.notes, 'catatan');
      expect(d.fields.single.value, '123456789012');
      expect(d.fields.single.sensitive, isTrue);
      final ph = (await b.repo.attachmentsOf(d.id)).single;
      expect(ph.mimeType, 'image/png');
      expect(await b.att.read(ph.fileName), photo);
    });

    test('password salah tidak mengubah data', () async {
      final a = _Env(1);
      final b = _Env(2);
      addTearDown(a.close);
      addTearDown(b.close);
      await a.repo.create(const DocumentInput(templateKey: 'ktp', title: 'KTP', fields: []));
      final blob = await a.svc.export('password-cadangan');
      await expectLater(b.svc.import(blob, 'password-salah!'), throwsA(isA<BackupException>()));
      expect(await b.repo.watchAll().first, isEmpty);
    });

    test('password ekspor terlalu pendek ditolak', () async {
      final a = _Env(1);
      addTearDown(a.close);
      await expectLater(a.svc.export('pendek'), throwsA(isA<BackupException>()));
    });

    test('isi rusak ditolak sebelum menulis apa pun', () async {
      final b = _Env(2);
      addTearDown(b.close);
      final bad = await _fast().encrypt(Uint8List.fromList(utf8.encode('{"version":1,"documents":[{"x":1}]}')), 'password-bagus');
      await expectLater(b.svc.import(bad, 'password-bagus'), throwsA(isA<BackupException>()));
      expect(await b.repo.watchAll().first, isEmpty);
    });
  });
}
