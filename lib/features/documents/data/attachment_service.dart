import 'dart:typed_data';

import 'document_repository.dart';
import 'file_vault.dart';

/// Menyatukan file terenkripsi di disk dengan barisnya di database.
class AttachmentService {
  AttachmentService(this._repo, this._vault);

  final DocumentRepository _repo;
  final FileVault _vault;

  Future<void> add(int documentId, Uint8List bytes, String mimeType) async {
    final name = await _vault.save(bytes);
    try {
      await _repo.addAttachment(
        documentId,
        fileName: name,
        mimeType: mimeType,
        sizeBytes: bytes.length,
      );
    } catch (_) {
      await _vault.delete(name); // jangan tinggalkan file yatim
      rethrow;
    }
  }

  Future<Uint8List> read(String fileName) => _vault.read(fileName);

  Future<void> remove(int attachmentId) async {
    final name = await _repo.deleteAttachment(attachmentId);
    if (name != null) await _vault.delete(name);
  }

  /// Hapus dokumen beserta semua file fotonya.
  Future<void> deleteDocument(int documentId) async {
    final names = await _repo.attachmentFileNames(documentId);
    await _repo.delete(documentId);
    for (final n in names) {
      await _vault.delete(n);
    }
  }
}
