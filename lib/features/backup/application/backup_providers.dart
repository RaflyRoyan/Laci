import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../documents/application/documents_providers.dart';
import '../data/backup_crypto.dart';
import '../data/backup_files.dart';
import '../data/backup_service.dart';

final backupFilesProvider = Provider<BackupFiles>((ref) => PlatformBackupFiles());

final backupCryptoProvider = Provider<BackupCrypto>((ref) => BackupCrypto());

final backupServiceProvider = FutureProvider<BackupService>((ref) async {
  final repo = await ref.watch(documentRepositoryProvider.future);
  final attachments = await ref.watch(attachmentServiceProvider.future);
  return BackupService(repo, attachments, ref.watch(backupCryptoProvider));
});
