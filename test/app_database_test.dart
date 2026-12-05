import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laci/core/database/app_database.dart';

Uint8List _key(int seed) =>
    Uint8List.fromList(List<int>.generate(32, (i) => (i * 7 + seed) & 0xff));

void main() {
  late Directory dir;
  late File file;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('laci_db_test');
    file = File('${dir.path}/laci.db');
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  const marker = 'PENANDA-RAHASIA-KTP-3173';

  Future<void> insertDoc(AppDatabase db) async {
    final typeId = await db
        .into(db.documentTypes)
        .insert(
          DocumentTypesCompanion.insert(templateKey: 'ktp', name: 'KTP'),
        );
    await db
        .into(db.documents)
        .insert(DocumentsCompanion.insert(typeId: typeId, title: marker));
  }

  test('file DB tidak terbaca sebagai SQLite biasa dan tanpa data polos', () async {
    final db = AppDatabase.encrypted(file, _key(1));
    await insertDoc(db);
    await db.close();

    final bytes = file.readAsBytesSync();
    expect(bytes.length, greaterThan(0));
    final header = String.fromCharCodes(bytes.take(15));
    expect(header, isNot('SQLite format 3'));
    expect(String.fromCharCodes(bytes).contains(marker), isFalse);
  });

  test('kunci benar bisa membaca data kembali', () async {
    var db = AppDatabase.encrypted(file, _key(1));
    await insertDoc(db);
    await db.close();

    db = AppDatabase.encrypted(file, _key(1));
    final docs = await db.select(db.documents).get();
    expect(docs.single.title, marker);
    await db.close();
  });

  test('kunci salah gagal membuka', () async {
    final db = AppDatabase.encrypted(file, _key(1));
    await insertDoc(db);
    await db.close();

    final wrong = AppDatabase.encrypted(file, _key(2));
    await expectLater(wrong.select(wrong.documents).get(), throwsA(anything));
    await wrong.close().catchError((_) {});
  });

  test('hapus dokumen ikut menghapus field (cascade)', () async {
    final db = AppDatabase.encrypted(file, _key(1));
    await insertDoc(db);
    final doc = (await db.select(db.documents).get()).single;
    await db
        .into(db.documentFields)
        .insert(
          DocumentFieldsCompanion.insert(
            documentId: doc.id,
            fieldKey: 'nik',
            label: 'NIK',
            value: '0000',
            isSensitive: const Value(true),
          ),
        );
    expect((await db.select(db.documentFields).get()), hasLength(1));

    await (db.delete(db.documents)..where((d) => d.id.equals(doc.id))).go();
    expect((await db.select(db.documentFields).get()), isEmpty);
    await db.close();
  });
}
