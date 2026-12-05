import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laci/core/database/app_database.dart';
import 'package:laci/features/documents/data/document_repository.dart';

void main() {
  late AppDatabase db;
  late DocumentRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = DocumentRepository(db);
  });

  tearDown(() => db.close());

  const input = DocumentInput(
    templateKey: 'sim',
    title: 'SIM A',
    fields: [
      FieldInput(key: 'nomor_sim', label: 'Nomor SIM', value: '1234567890', sensitive: true),
      FieldInput(key: 'golongan', label: 'Golongan', value: 'A'),
      FieldInput(key: 'kosong', label: 'Kosong', value: '   '),
    ],
    notes: '  ',
  );

  test('create lalu get: field kosong dilewati, catatan kosong jadi null', () async {
    final id = await repo.create(DocumentInput(
      templateKey: input.templateKey,
      title: input.title,
      fields: input.fields,
      notes: input.notes,
      expiryDate: DateTime(2027, 1, 12),
    ));
    final doc = (await repo.get(id))!;
    expect(doc.title, 'SIM A');
    expect(doc.templateKey, 'sim');
    expect(doc.expiryDate, DateTime(2027, 1, 12));
    expect(doc.notes, isNull);
    expect(doc.fields.map((f) => f.key), ['nomor_sim', 'golongan']);
    expect(doc.primaryNumber, '1234567890');
  });

  test('jenis dokumen yang sama memakai satu baris DocumentType', () async {
    await repo.create(input);
    await repo.create(input);
    expect(await db.select(db.documentTypes).get(), hasLength(1));
    expect(await db.select(db.documents).get(), hasLength(2));
  });

  test('update mengganti field dan judul', () async {
    final id = await repo.create(input);
    await repo.update(
      id,
      const DocumentInput(
        templateKey: 'sim',
        title: 'SIM C',
        fields: [FieldInput(key: 'nomor_sim', label: 'Nomor SIM', value: '999', sensitive: true)],
        notes: 'perpanjang',
      ),
    );
    final doc = (await repo.get(id))!;
    expect(doc.title, 'SIM C');
    expect(doc.notes, 'perpanjang');
    expect(doc.fields, hasLength(1));
    expect(doc.fields.single.value, '999');
  });

  test('delete menghapus dokumen beserta field', () async {
    final id = await repo.create(input);
    await repo.delete(id);
    expect(await repo.get(id), isNull);
    expect(await db.select(db.documentFields).get(), isEmpty);
  });

  test('watchAll mengurutkan yang terbaru diubah di atas dan memperbarui stream', () async {
    final stream = repo.watchAll();
    final emissions = <List<String>>[];
    final sub = stream.listen((l) => emissions.add(l.map((d) => d.title).toList()));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await repo.create(const DocumentInput(templateKey: 'ktp', title: 'KTP', fields: []));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(emissions.last, ['KTP']);
    await sub.cancel();
  });
}
