import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laci/core/database/app_database.dart';
import 'package:laci/core/security/file_crypto.dart';
import 'package:laci/features/documents/data/attachment_service.dart';
import 'package:laci/features/documents/data/document_repository.dart';
import 'package:laci/features/documents/data/file_vault.dart';

Uint8List _key(int seed) =>
    Uint8List.fromList(List<int>.generate(32, (i) => (i * 5 + seed) & 0xff));

// Isi "foto" yang mudah dicari di byte mentah bila bocor.
Uint8List _photo() => Uint8List.fromList([
  ...List<int>.generate(64, (i) => i),
  ...'FOTO-KTP-RAHASIA-ABCDEFGHIJ'.codeUnits,
  ...List<int>.filled(256, 7),
]);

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

void main() {
  group('FileCrypto', () {
    test('enkripsi lalu dekripsi mengembalikan isi yang sama', () async {
      final c = FileCrypto(_key(1));
      final blob = await c.encrypt(_photo());
      expect(await c.decrypt(blob), _photo());
    });

    test('hasil enkripsi tidak memuat isi asli dan berbeda tiap kali (nonce acak)', () async {
      final c = FileCrypto(_key(1));
      final a = await c.encrypt(_photo());
      final b = await c.encrypt(_photo());
      expect(a, isNot(b));
      expect(_contains(a, 'FOTO-KTP-RAHASIA'.codeUnits), isFalse);
    });

    test('kunci salah, file diubah, atau bukan file Laci ditolak', () async {
      final blob = await FileCrypto(_key(1)).encrypt(_photo());
      await expectLater(FileCrypto(_key(2)).decrypt(blob), throwsA(isA<FileDecryptException>()));

      final tampered = Uint8List.fromList(blob)..[blob.length ~/ 2] ^= 0xff;
      await expectLater(FileCrypto(_key(1)).decrypt(tampered), throwsA(isA<FileDecryptException>()));

      await expectLater(
        FileCrypto(_key(1)).decrypt(Uint8List.fromList(List.filled(80, 1))),
        throwsA(isA<FileDecryptException>()),
      );
      await expectLater(FileCrypto(_key(1)).decrypt(Uint8List(3)), throwsA(isA<FileDecryptException>()));
    });
  });

  group('FileVault dan AttachmentService', () {
    late Directory dir;
    late AppDatabase db;
    late DocumentRepository repo;
    late AttachmentService svc;
    late FileVault vault;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('laci_att');
      db = AppDatabase(NativeDatabase.memory());
      repo = DocumentRepository(db);
      vault = FileVault(Directory('${dir.path}/attachments'), FileCrypto(_key(1)));
      svc = AttachmentService(repo, vault);
    });

    tearDown(() async {
      await db.close();
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    Future<int> newDoc() =>
        repo.create(const DocumentInput(templateKey: 'ktp', title: 'KTP', fields: []));

    List<File> filesOnDisk() => Directory('${dir.path}/attachments')
        .listSync()
        .whereType<File>()
        .toList();

    test('file di disk terenkripsi dan tanpa sisa file sementara', () async {
      final id = await newDoc();
      await svc.add(id, _photo(), 'image/jpeg');

      final files = filesOnDisk();
      expect(files, hasLength(1));
      expect(files.single.path.endsWith('.enc'), isTrue);
      final raw = files.single.readAsBytesSync();
      expect(_contains(raw, 'FOTO-KTP-RAHASIA'.codeUnits), isFalse);

      final att = (await repo.attachmentsOf(id)).single;
      expect(att.mimeType, 'image/jpeg');
      expect(att.sizeBytes, _photo().length);
      expect(await svc.read(att.fileName), _photo());
    });

    test('remove menghapus baris dan file', () async {
      final id = await newDoc();
      await svc.add(id, _photo(), 'image/jpeg');
      final att = (await repo.attachmentsOf(id)).single;
      await svc.remove(att.id);
      expect(await repo.attachmentsOf(id), isEmpty);
      expect(filesOnDisk(), isEmpty);
    });

    test('hapus dokumen menghapus semua fotonya dari disk', () async {
      final id = await newDoc();
      await svc.add(id, _photo(), 'image/jpeg');
      await svc.add(id, _photo(), 'image/png');
      expect(filesOnDisk(), hasLength(2));
      await svc.deleteDocument(id);
      expect(await repo.get(id), isNull);
      expect(filesOnDisk(), isEmpty);
      expect(await db.select(db.attachments).get(), isEmpty);
    });

    test('gagal menulis baris tidak meninggalkan file yatim', () async {
      // documentId tidak ada: foreign key menolak (foreign_keys aktif saat open).
      await db.customStatement('PRAGMA foreign_keys = ON');
      await expectLater(svc.add(9999, _photo(), 'image/jpeg'), throwsA(anything));
      expect(filesOnDisk(), isEmpty);
    });

    test('nama file dari DB yang berbahaya ditolak (path traversal)', () async {
      await expectLater(vault.read('../../etc/passwd'), throwsA(isA<ArgumentError>()));
      await expectLater(vault.delete(r'..\x.enc'), throwsA(isA<ArgumentError>()));
    });
  });
}
