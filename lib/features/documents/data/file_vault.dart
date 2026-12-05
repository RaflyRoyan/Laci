import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../../core/security/file_crypto.dart';

/// Menyimpan file terenkripsi di folder privat aplikasi.
class FileVault {
  FileVault(this._dir, this._crypto);

  final Directory _dir;
  final FileCrypto _crypto;
  final Random _rng = Random.secure();

  /// Nama berasal dari DB; tolak apa pun yang bisa keluar dari folder.
  File _file(String name) {
    if (!RegExp(r'^[0-9a-f]{32}\.enc$').hasMatch(name)) {
      throw ArgumentError.value(name, 'name', 'nama file tidak valid');
    }
    return File(p.join(_dir.path, name));
  }

  Future<String> save(Uint8List plain) async {
    await _dir.create(recursive: true);
    final name = '${List.generate(16, (_) => _rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}.enc';
    final target = _file(name);
    final tmp = File('${target.path}.tmp');
    await tmp.writeAsBytes(await _crypto.encrypt(plain), flush: true);
    await tmp.rename(target.path);
    return name;
  }

  Future<Uint8List> read(String name) async =>
      _crypto.decrypt(await _file(name).readAsBytes());

  Future<void> delete(String name) async {
    final f = _file(name);
    if (await f.exists()) await f.delete();
  }
}
