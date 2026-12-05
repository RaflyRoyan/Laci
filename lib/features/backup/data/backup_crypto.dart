import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class BackupException implements Exception {
  BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Format: "LACIB1" + memKiB(u32) + iterasi(u8) + salt(16) + nonce(12)
/// + ciphertext + tag(16). Header ikut diautentikasi (AAD).
/// Kunci: Argon2id dari password cadangan, terpisah dari PIN.
class BackupCrypto {
  BackupCrypto({this.argonMemoryKib = 19456, this.argonIterations = 2});

  final int argonMemoryKib;
  final int argonIterations;

  static const _magic = [0x4c, 0x41, 0x43, 0x49, 0x42, 0x31]; // LACIB1
  static const _headerLen = 6 + 4 + 1 + 16;
  // Batas supaya file rekayasa tidak memaksa memori atau waktu berlebihan.
  static const _maxMemKib = 262144;
  static const _maxIterations = 10;

  final _aes = AesGcm.with256bits();

  Future<SecretKey> _key(String password, List<int> salt, int mem, int iter) =>
      Argon2id(memory: mem, parallelism: 1, iterations: iter, hashLength: 32)
          .deriveKeyFromPassword(password: password, nonce: salt);

  Future<Uint8List> encrypt(Uint8List plain, String password) async {
    final rnd = Random.secure();
    final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
    final header = BytesBuilder()
      ..add(_magic)
      ..add(
        (ByteData(4)..setUint32(0, argonMemoryKib)).buffer.asUint8List(),
      )
      ..addByte(argonIterations)
      ..add(salt);
    final headerBytes = header.toBytes();
    final key = await _key(password, salt, argonMemoryKib, argonIterations);
    final box = await _aes.encrypt(plain, secretKey: key, aad: headerBytes);
    return (BytesBuilder()
          ..add(headerBytes)
          ..add(box.nonce)
          ..add(box.cipherText)
          ..add(box.mac.bytes))
        .toBytes();
  }

  Future<Uint8List> decrypt(Uint8List blob, String password) async {
    if (blob.length < _headerLen + 12 + 16) {
      throw BackupException('Bukan file cadangan Laci');
    }
    for (var i = 0; i < _magic.length; i++) {
      if (blob[i] != _magic[i]) throw BackupException('Bukan file cadangan Laci');
    }
    final mem = ByteData.sublistView(blob, 6, 10).getUint32(0);
    final iter = blob[10];
    if (mem < 8 || mem > _maxMemKib || iter < 1 || iter > _maxIterations) {
      throw BackupException('File cadangan tidak valid');
    }
    final salt = blob.sublist(11, 27);
    final nonce = blob.sublist(_headerLen, _headerLen + 12);
    final ct = blob.sublist(_headerLen + 12, blob.length - 16);
    final tag = blob.sublist(blob.length - 16);
    final key = await _key(password, salt, mem, iter);
    try {
      final plain = await _aes.decrypt(
        SecretBox(ct, nonce: nonce, mac: Mac(tag)),
        secretKey: key,
        aad: blob.sublist(0, _headerLen),
      );
      return Uint8List.fromList(plain);
    } on SecretBoxAuthenticationError {
      throw BackupException('Password salah atau file rusak');
    }
  }
}
