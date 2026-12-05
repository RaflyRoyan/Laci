import 'dart:convert';
import 'dart:typed_data';

import '../../documents/data/attachment_service.dart';
import '../../documents/data/document_repository.dart';
import '../../documents/domain/document_templates.dart';
import 'backup_crypto.dart';

const int kMinBackupPasswordLength = 8;

/// Ekspor dan impor semua dokumen, termasuk foto, dalam satu file terenkripsi.
/// Foto didekripsi dengan kunci perangkat lalu dienkripsi ulang dengan
/// password cadangan; saat impor dienkripsi lagi dengan kunci perangkat tujuan.
class BackupService {
  BackupService(this._repo, this._attachments, this._crypto);

  final DocumentRepository _repo;
  final AttachmentService _attachments;
  final BackupCrypto _crypto;

  static const _version = 1;

  Future<Uint8List> export(String password) async {
    _checkPassword(password);
    final docs = await _repo.watchAll().first;
    final out = <Map<String, Object?>>[];
    for (final d in docs) {
      final photos = <Map<String, Object?>>[];
      for (final a in await _repo.attachmentsOf(d.id)) {
        photos.add({
          'mime': a.mimeType,
          'data': base64Encode(await _attachments.read(a.fileName)),
        });
      }
      out.add({
        'template': d.templateKey,
        'title': d.title,
        'expiry': d.expiryDate?.toIso8601String(),
        'notes': d.notes,
        'fields': [
          for (final f in d.fields)
            {'key': f.key, 'label': f.label, 'value': f.value, 'sensitive': f.sensitive},
        ],
        'photos': photos,
      });
    }
    final json = jsonEncode({
      'version': _version,
      'createdAt': DateTime.now().toIso8601String(),
      'documents': out,
    });
    return _crypto.encrypt(Uint8List.fromList(utf8.encode(json)), password);
  }

  /// Tambahkan semua dokumen dari cadangan. Mengembalikan jumlah dokumen.
  /// Semua-atau-tidak: bila gagal di tengah, yang sudah ditambah dibatalkan.
  Future<int> import(Uint8List blob, String password) async {
    final plain = await _crypto.decrypt(blob, password);
    final parsed = _parse(plain);

    final created = <int>[];
    try {
      for (final p in parsed) {
        final id = await _repo.create(p.input);
        created.add(id);
        for (final ph in p.photos) {
          await _attachments.add(id, ph.bytes, ph.mime);
        }
      }
    } catch (_) {
      for (final id in created) {
        try {
          await _attachments.deleteDocument(id);
        } catch (_) {}
      }
      rethrow;
    }
    return created.length;
  }

  void _checkPassword(String p) {
    if (p.length < kMinBackupPasswordLength) {
      throw BackupException('Password minimal $kMinBackupPasswordLength karakter');
    }
  }

  List<_ParsedDoc> _parse(Uint8List plain) {
    try {
      final root = jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
      if (root['version'] != _version) {
        throw BackupException('Versi cadangan tidak didukung');
      }
      final result = <_ParsedDoc>[];
      for (final raw in root['documents'] as List) {
        final d = raw as Map<String, dynamic>;
        final key = d['template'] as String;
        final tplKey = kTemplates.any((t) => t.key == key) ? key : 'custom';
        result.add(
          _ParsedDoc(
            DocumentInput(
              templateKey: tplKey,
              title: d['title'] as String,
              expiryDate: d['expiry'] == null ? null : DateTime.parse(d['expiry'] as String),
              notes: d['notes'] as String?,
              fields: [
                for (final f in d['fields'] as List)
                  FieldInput(
                    key: (f as Map)['key'] as String,
                    label: f['label'] as String,
                    value: f['value'] as String,
                    sensitive: f['sensitive'] as bool,
                  ),
              ],
            ),
            [
              for (final p in d['photos'] as List)
                _ParsedPhoto(
                  base64Decode((p as Map)['data'] as String),
                  p['mime'] as String,
                ),
            ],
          ),
        );
      }
      return result;
    } on BackupException {
      rethrow;
    } catch (_) {
      throw BackupException('Isi cadangan rusak atau tidak dikenal');
    }
  }
}

class _ParsedDoc {
  _ParsedDoc(this.input, this.photos);
  final DocumentInput input;
  final List<_ParsedPhoto> photos;
}

class _ParsedPhoto {
  _ParsedPhoto(this.bytes, this.mime);
  final Uint8List bytes;
  final String mime;
}
