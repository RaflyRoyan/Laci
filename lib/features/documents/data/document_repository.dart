import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/document_templates.dart';

class FieldInput {
  const FieldInput({
    required this.key,
    required this.label,
    required this.value,
    this.sensitive = false,
  });
  final String key;
  final String label;
  final String value;
  final bool sensitive;
}

class DocumentInput {
  const DocumentInput({
    required this.templateKey,
    required this.title,
    required this.fields,
    this.expiryDate,
    this.notes,
  });
  final String templateKey;
  final String title;
  final List<FieldInput> fields;
  final DateTime? expiryDate;
  final String? notes;
}

class StoredField {
  const StoredField({
    required this.key,
    required this.label,
    required this.value,
    required this.sensitive,
  });
  final String key;
  final String label;
  final String value;
  final bool sensitive;
}

class StoredAttachment {
  const StoredAttachment({
    required this.id,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
  });
  final int id;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
}

class DocumentDetail {
  const DocumentDetail({
    required this.id,
    required this.templateKey,
    required this.title,
    required this.fields,
    this.expiryDate,
    this.notes,
  });
  final int id;
  final String templateKey;
  final String title;
  final List<StoredField> fields;
  final DateTime? expiryDate;
  final String? notes;

  /// Nama bank untuk dokumen rekening; null bila tidak ada.
  String? get bank {
    for (final f in fields) {
      if (f.key == 'bank') return f.value;
    }
    return null;
  }

  /// Nilai field sensitif pertama (nomor utama), untuk pratinjau tersamar.
  String? get primaryNumber {
    for (final f in fields) {
      if (f.sensitive && f.value.isNotEmpty) return f.value;
    }
    return null;
  }
}

/// Akses data dokumen. Semua data ada di DB terenkripsi.
class DocumentRepository {
  DocumentRepository(this._db);

  final AppDatabase _db;

  Stream<List<DocumentDetail>> watchAll() {
    return (_db.select(_db.documents)
          ..orderBy([(d) => OrderingTerm.desc(d.updatedAt), (d) => OrderingTerm.desc(d.id)]))
        .watch()
        .asyncMap(_hydrate);
  }

  Future<List<DocumentDetail>> _hydrate(List<Document> docs) async {
    if (docs.isEmpty) return const [];
    final ids = docs.map((d) => d.id).toList();
    final types = {
      for (final t in await _db.select(_db.documentTypes).get()) t.id: t.templateKey,
    };
    final fields = await (_db.select(_db.documentFields)
          ..where((f) => f.documentId.isIn(ids))
          ..orderBy([(f) => OrderingTerm.asc(f.sortOrder)]))
        .get();
    return [
      for (final d in docs)
        DocumentDetail(
          id: d.id,
          templateKey: types[d.typeId] ?? 'custom',
          title: d.title,
          expiryDate: d.expiryDate,
          notes: d.notes,
          fields: [
            for (final f in fields.where((f) => f.documentId == d.id))
              StoredField(
                key: f.fieldKey,
                label: f.label,
                value: f.value,
                sensitive: f.isSensitive,
              ),
          ],
        ),
    ];
  }

  Future<DocumentDetail?> get(int id) async {
    final doc = await (_db.select(_db.documents)..where((d) => d.id.equals(id))).getSingleOrNull();
    if (doc == null) return null;
    return (await _hydrate([doc])).single;
  }

  Future<int> _typeId(String templateKey) async {
    final existing = await (_db.select(_db.documentTypes)
          ..where((t) => t.templateKey.equals(templateKey)))
        .getSingleOrNull();
    if (existing != null) return existing.id;
    return _db.into(_db.documentTypes).insert(
      DocumentTypesCompanion.insert(
        templateKey: templateKey,
        name: templateByKey(templateKey).name,
      ),
    );
  }

  Future<void> _writeFields(int documentId, List<FieldInput> fields) async {
    var order = 0;
    for (final f in fields) {
      if (f.value.trim().isEmpty) continue;
      await _db.into(_db.documentFields).insert(
        DocumentFieldsCompanion.insert(
          documentId: documentId,
          fieldKey: f.key,
          label: f.label,
          value: f.value.trim(),
          isSensitive: Value(f.sensitive),
          sortOrder: Value(order++),
        ),
      );
    }
  }

  Future<int> create(DocumentInput input) {
    return _db.transaction(() async {
      final typeId = await _typeId(input.templateKey);
      final id = await _db.into(_db.documents).insert(
        DocumentsCompanion.insert(
          typeId: typeId,
          title: input.title.trim(),
          expiryDate: Value(input.expiryDate),
          notes: Value(_blankToNull(input.notes)),
        ),
      );
      await _writeFields(id, input.fields);
      return id;
    });
  }

  Future<void> update(int id, DocumentInput input) {
    return _db.transaction(() async {
      final typeId = await _typeId(input.templateKey);
      await (_db.update(_db.documents)..where((d) => d.id.equals(id))).write(
        DocumentsCompanion(
          typeId: Value(typeId),
          title: Value(input.title.trim()),
          expiryDate: Value(input.expiryDate),
          notes: Value(_blankToNull(input.notes)),
          updatedAt: Value(DateTime.now()),
        ),
      );
      await (_db.delete(_db.documentFields)..where((f) => f.documentId.equals(id))).go();
      await _writeFields(id, input.fields);
    });
  }

  Future<void> delete(int id) =>
      (_db.delete(_db.documents)..where((d) => d.id.equals(id))).go();

  Future<List<StoredAttachment>> attachmentsOf(int documentId) async {
    final rows = await (_db.select(_db.attachments)
          ..where((a) => a.documentId.equals(documentId))
          ..orderBy([(a) => OrderingTerm.asc(a.id)]))
        .get();
    return [
      for (final a in rows)
        StoredAttachment(
          id: a.id,
          fileName: a.fileName,
          mimeType: a.mimeType,
          sizeBytes: a.sizeBytes,
        ),
    ];
  }

  Future<int> addAttachment(
    int documentId, {
    required String fileName,
    required String mimeType,
    required int sizeBytes,
  }) {
    return _db.into(_db.attachments).insert(
      AttachmentsCompanion.insert(
        documentId: documentId,
        fileName: fileName,
        mimeType: mimeType,
        sizeBytes: sizeBytes,
      ),
    );
  }

  /// Hapus baris lampiran; mengembalikan nama file untuk dihapus dari disk.
  Future<String?> deleteAttachment(int id) async {
    final row = await (_db.select(_db.attachments)..where((a) => a.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    await (_db.delete(_db.attachments)..where((a) => a.id.equals(id))).go();
    return row.fileName;
  }

  Future<List<String>> attachmentFileNames(int documentId) async => [
    for (final a in await attachmentsOf(documentId)) a.fileName,
  ];

  String? _blankToNull(String? s) {
    final t = s?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }
}
