import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'secret_store.dart';

/// PIN atau recovery key salah.
class WrongSecretException implements Exception {
  const WrongSecretException();
  @override
  String toString() => 'WrongSecretException';
}

/// `key_manager` belum di-setup atau sedang terkunci.
class KeyManagerStateException implements Exception {
  const KeyManagerStateException(this.message);
  final String message;
  @override
  String toString() => 'KeyManagerStateException: $message';
}

/// Hasil setup awal. [recoveryKey] hanya ditampilkan sekali ke pengguna.
class SetupResult {
  const SetupResult({required this.recoveryKey, required this.masterKey});
  final String recoveryKey;
  final Uint8List masterKey;
}

/// Mengelola kunci master database (32 byte acak).
///
/// Kunci master tidak pernah disimpan polos. Ia dibungkus dua kali dengan
/// AES-256-GCM dan hanya hasil bungkusnya yang masuk ke [SecretStore]:
///  - bungkus PIN: kunci turunan PIN lewat Argon2id.
///  - bungkus recovery key: kunci turunan recovery key lewat HKDF
///    (recovery key sudah acak 256 bit, jadi tak perlu KDF lambat).
/// Salah PIN terdeteksi dari kegagalan autentikasi GCM.
class KeyManager {
  KeyManager(
    this._store, {
    int argonMemoryKib = 19456,
    int argonIterations = 2,
  }) : _argon = Argon2id(
         memory: argonMemoryKib,
         parallelism: 1,
         iterations: argonIterations,
         hashLength: 32,
       );

  static const _pinSlot = 'laci.wrap.pin';
  static const _recoverySlot = 'laci.wrap.recovery';
  static const _hkdfInfo = 'laci-recovery-wrap-v1';

  final SecretStore _store;
  final Argon2id _argon;
  final AesGcm _aes = AesGcm.with256bits();
  final Random _rng = Random.secure();

  Uint8List? _masterKey;

  bool get isUnlocked => _masterKey != null;

  /// Kunci master saat terbuka.
  Uint8List get masterKey {
    final k = _masterKey;
    if (k == null) throw const KeyManagerStateException('terkunci');
    return k;
  }

  Future<bool> get isSetUp async =>
      await _store.read(_pinSlot) != null &&
      await _store.read(_recoverySlot) != null;

  /// Setup awal: buat kunci master, bungkus dengan PIN dan recovery key.
  Future<SetupResult> setUp(String pin) async {
    if (await isSetUp) {
      throw const KeyManagerStateException('sudah di-setup');
    }
    final master = _randomBytes(32);
    final recovery = _randomBytes(32);
    await _storePinWrap(master, pin);
    await _store.write(
      _recoverySlot,
      await _wrap(master, await _recoveryKey(recovery)),
    );
    _masterKey = master;
    return SetupResult(
      recoveryKey: formatRecoveryKey(recovery),
      masterKey: master,
    );
  }

  Future<Uint8List> unlockWithPin(String pin) async {
    final blob = await _store.read(_pinSlot);
    if (blob == null) throw const KeyManagerStateException('belum di-setup');
    final map = jsonDecode(blob) as Map<String, dynamic>;
    final salt = base64Decode(map['salt'] as String);
    final key = await _argonKey(pin, salt);
    final master = await _unwrap(map['box'] as String, key);
    return _masterKey = master;
  }

  Future<Uint8List> unlockWithRecoveryKey(String recoveryKey) async {
    final blob = await _store.read(_recoverySlot);
    if (blob == null) throw const KeyManagerStateException('belum di-setup');
    final Uint8List raw;
    try {
      raw = parseRecoveryKey(recoveryKey);
    } on FormatException {
      throw const WrongSecretException();
    }
    final master = await _unwrap(blob, await _recoveryKey(raw));
    return _masterKey = master;
  }

  /// Ganti PIN (misalnya setelah membuka dengan recovery key). Butuh status terbuka.
  Future<void> changePin(String newPin) async {
    await _storePinWrap(masterKey, newPin);
  }

  /// Pakai kunci master yang sudah dibuka lewat jalur lain (biometrik).
  void adoptMasterKey(Uint8List key) {
    if (key.length != 32) throw ArgumentError('kunci master harus 32 byte');
    _masterKey = Uint8List.fromList(key);
  }

  /// Hapus kunci dari memori.
  void lock() {
    final k = _masterKey;
    if (k != null) {
      k.fillRange(0, k.length, 0);
      _masterKey = null;
    }
  }

  /// Kunci DB dalam bentuk hex, dipakai sebagai passphrase sqlite3mc.
  static String toHex(Uint8List bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static Uint8List fromHex(String hex) => Uint8List.fromList([
    for (var i = 0; i < hex.length; i += 2)
      int.parse(hex.substring(i, i + 2), radix: 16),
  ]);

  // Recovery key ditampilkan sebagai 8 kelompok hex 8 karakter.
  static String formatRecoveryKey(Uint8List raw) {
    final hex = toHex(raw).toUpperCase();
    return [for (var i = 0; i < hex.length; i += 8) hex.substring(i, i + 8)]
        .join('-');
  }

  static Uint8List parseRecoveryKey(String text) {
    final hex = text.replaceAll(RegExp(r'[\s-]'), '').toLowerCase();
    if (hex.length != 64 || !RegExp(r'^[0-9a-f]+$').hasMatch(hex)) {
      throw const FormatException('format recovery key salah');
    }
    return Uint8List.fromList([
      for (var i = 0; i < 64; i += 2) int.parse(hex.substring(i, i + 2), radix: 16),
    ]);
  }

  Future<void> _storePinWrap(Uint8List master, String pin) async {
    final salt = _randomBytes(16);
    final key = await _argonKey(pin, salt);
    final box = await _wrap(master, key);
    await _store.write(
      _pinSlot,
      jsonEncode({'salt': base64Encode(salt), 'box': box}),
    );
  }

  Future<SecretKey> _argonKey(String pin, List<int> salt) =>
      _argon.deriveKeyFromPassword(password: pin, nonce: salt);

  Future<SecretKey> _recoveryKey(List<int> raw) => Hkdf(
    hmac: Hmac.sha256(),
    outputLength: 32,
  ).deriveKey(
    secretKey: SecretKey(raw),
    nonce: const <int>[],
    info: utf8.encode(_hkdfInfo),
  );

  Future<String> _wrap(Uint8List master, SecretKey key) async {
    final box = await _aes.encrypt(master, secretKey: key);
    return base64Encode(box.concatenation());
  }

  Future<Uint8List> _unwrap(String b64, SecretKey key) async {
    try {
      final box = SecretBox.fromConcatenation(
        base64Decode(b64),
        nonceLength: _aes.nonceLength,
        macLength: _aes.macAlgorithm.macLength,
      );
      return Uint8List.fromList(await _aes.decrypt(box, secretKey: key));
    } on SecretBoxAuthenticationError {
      throw const WrongSecretException();
    }
  }

  Uint8List _randomBytes(int n) =>
      Uint8List.fromList(List<int>.generate(n, (_) => _rng.nextInt(256)));
}
