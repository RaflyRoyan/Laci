import 'dart:typed_data';

import 'biometric_vault.dart';
import 'key_manager.dart';
import 'pin_throttle.dart';

/// Terlalu banyak percobaan PIN; coba lagi setelah [remaining].
class LockedOutException implements Exception {
  const LockedOutException(this.remaining);
  final Duration remaining;
  @override
  String toString() => 'LockedOutException($remaining)';
}

/// PIN yang ditolak karena tidak memenuhi aturan.
class WeakPinException implements Exception {
  const WeakPinException();
}

/// Menggabungkan [KeyManager], [PinThrottle], dan [BiometricVault].
class AuthService {
  AuthService(this._keys, this._throttle, this._bio);

  static const minPinLength = 6;
  static const maxPinLength = 12;

  final KeyManager _keys;
  final PinThrottle _throttle;
  final BiometricVault _bio;

  bool get isUnlocked => _keys.isUnlocked;
  Uint8List get masterKey => _keys.masterKey;

  /// PIN: hanya angka, 6 sampai 12 digit, bukan angka berulang semua.
  static bool isValidPin(String pin) =>
      RegExp(r'^\d{6,12}$').hasMatch(pin) && pin.split('').toSet().length > 1;

  Future<bool> get isSetUp => _keys.isSetUp;
  Future<bool> get biometricAvailable => _bio.isAvailable;
  Future<bool> get biometricEnabled => _bio.isEnabled;

  /// Setup awal; mengembalikan recovery key yang ditampilkan sekali.
  Future<String> setUp(String pin) async {
    if (!isValidPin(pin)) throw const WeakPinException();
    final result = await _keys.setUp(pin);
    await _throttle.reset();
    return result.recoveryKey;
  }

  Future<Duration> lockoutRemaining() => _throttle.remaining();

  /// Buka dengan PIN. Salah PIN dicatat dan menambah penundaan.
  Future<void> unlockWithPin(String pin) async {
    final left = await _throttle.remaining();
    if (left > Duration.zero) throw LockedOutException(left);
    try {
      await _keys.unlockWithPin(pin);
    } on WrongSecretException {
      await _throttle.recordFailure();
      final after = await _throttle.remaining();
      if (after > Duration.zero) throw LockedOutException(after);
      rethrow;
    }
    await _throttle.reset();
  }

  /// Buka dengan biometrik; false bila dibatalkan atau tidak tersedia.
  Future<bool> unlockWithBiometric() async {
    if (!await _bio.isEnabled) return false;
    final key = await _bio.read();
    if (key == null) return false;
    _keys.adoptMasterKey(key);
    return true;
  }

  /// Buka dengan recovery key (tanpa pembatas: kunci ini 256 bit acak).
  Future<void> unlockWithRecoveryKey(String recoveryKey) async {
    await _keys.unlockWithRecoveryKey(recoveryKey);
    await _throttle.reset();
  }

  /// Pasang PIN baru; butuh status terbuka (misalnya setelah recovery key).
  Future<void> setNewPin(String pin) async {
    if (!isValidPin(pin)) throw const WeakPinException();
    await _keys.changePin(pin);
    await _throttle.reset();
  }

  Future<void> enableBiometric() async {
    await _bio.enable(_keys.masterKey);
  }

  Future<void> disableBiometric() => _bio.disable();

  void lock() => _keys.lock();
}
