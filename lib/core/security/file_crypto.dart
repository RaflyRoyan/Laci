import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// File rusak, bukan file Laci, atau kunci salah.
class FileDecryptException implements Exception {
  const FileDecryptException();
  @override
  String toString() => 'FileDecryptException';
}

/// Enkripsi AES-256-GCM untuk file (foto dokumen).
///
/// Kunci file diturunkan dari kunci master lewat HKDF, jadi kunci master tidak
/// dipakai langsung. Format: `LACI1` + nonce (12) + ciphertext + tag (16).
class FileCrypto {
  FileCrypto(Uint8List masterKey) : _master = Uint8List.fromList(masterKey);

  static final _magic = utf8.encode('LACI1');
  static const _info = 'laci-file-v1';

  final Uint8List _master;
  final AesGcm _aes = AesGcm.with256bits();

  Future<SecretKey> _key() => Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
    secretKey: SecretKey(_master),
    nonce: const <int>[],
    info: utf8.encode(_info),
  );

  Future<Uint8List> encrypt(Uint8List plain) async {
    final box = await _aes.encrypt(plain, secretKey: await _key());
    return Uint8List.fromList([..._magic, ...box.concatenation()]);
  }

  Future<Uint8List> decrypt(Uint8List blob) async {
    final head = _magic.length;
    final min = head + _aes.nonceLength + _aes.macAlgorithm.macLength;
    if (blob.length < min) throw const FileDecryptException();
    for (var i = 0; i < head; i++) {
      if (blob[i] != _magic[i]) throw const FileDecryptException();
    }
    try {
      final box = SecretBox.fromConcatenation(
        blob.sublist(head),
        nonceLength: _aes.nonceLength,
        macLength: _aes.macAlgorithm.macLength,
      );
      return Uint8List.fromList(await _aes.decrypt(box, secretKey: await _key()));
    } on SecretBoxAuthenticationError {
      throw const FileDecryptException();
    }
  }
}
