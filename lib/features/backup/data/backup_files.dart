import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Memilih dan membagikan file cadangan. Salinan sementara selalu dihapus.
abstract class BackupFiles {
  Future<void> share(Uint8List bytes, String fileName);
  Future<Uint8List?> pick();
}

class PlatformBackupFiles implements BackupFiles {
  @override
  Future<void> share(Uint8List bytes, String fileName) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    try {
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
    } finally {
      try {
        await file.delete();
      } catch (_) {}
    }
  }

  @override
  Future<Uint8List?> pick() async {
    final result = await FilePicker.pickFiles();
    if (result.isEmpty) return null;
    final path = result.first.path;
    if (path == null) return null;
    final f = File(path);
    try {
      return await f.readAsBytes();
    } finally {
      try {
        await f.delete(); // salinan cache pemilih file
      } catch (_) {}
    }
  }
}
