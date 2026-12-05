import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/security/file_crypto.dart';
import '../../lock/application/auth_controller.dart';
import '../data/attachment_service.dart';
import '../data/document_repository.dart';
import '../data/file_vault.dart';
import '../data/photo_picker.dart';

final documentRepositoryProvider = FutureProvider<DocumentRepository>((ref) async {
  final db = await ref.watch(databaseProvider.future);
  return DocumentRepository(db);
});

final documentsProvider = StreamProvider.autoDispose<List<DocumentDetail>>((ref) async* {
  final repo = await ref.watch(documentRepositoryProvider.future);
  yield* repo.watchAll();
});

final documentProvider = FutureProvider.autoDispose.family<DocumentDetail?, int>((ref, id) async {
  final repo = await ref.watch(documentRepositoryProvider.future);
  return repo.get(id);
});

final photoPickerProvider = Provider<PhotoPicker>((ref) => ImagePickerPhotoPicker());

/// Folder privat untuk foto terenkripsi; ditimpa di tes.
final attachmentsDirProvider = FutureProvider<Directory>((ref) async {
  final base = await getApplicationDocumentsDirectory();
  return Directory(p.join(base.path, 'attachments'));
});

final attachmentServiceProvider = FutureProvider<AttachmentService>((ref) async {
  final repo = await ref.watch(documentRepositoryProvider.future);
  final dir = await ref.watch(attachmentsDirProvider.future);
  // Dibangun ulang saat status kunci berubah, jadi kunci selalu yang terbaru.
  ref.watch(authControllerProvider.select((s) => s.phase));
  final crypto = FileCrypto(ref.read(authServiceProvider).masterKey);
  return AttachmentService(repo, FileVault(dir, crypto));
});

final attachmentsProvider = FutureProvider.autoDispose.family<List<StoredAttachment>, int>((ref, id) async {
  final repo = await ref.watch(documentRepositoryProvider.future);
  return repo.attachmentsOf(id);
});

/// Byte foto yang sudah didekripsi; hanya hidup selama layar menampilkannya.
final attachmentBytesProvider = FutureProvider.autoDispose.family<Uint8List, String>((ref, fileName) async {
  final svc = await ref.watch(attachmentServiceProvider.future);
  return svc.read(fileName);
});
