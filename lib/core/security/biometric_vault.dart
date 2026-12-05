import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import 'key_manager.dart';
import 'secret_store.dart';

/// Menyimpan salinan kunci master yang hanya bisa dibaca setelah biometrik.
///
/// Pada implementasi asli, kunci pembungkus ada di Android Keystore dan
/// mewajibkan biometrik kuat PER OPERASI; jadi biometrik bukan sekadar gerbang
/// UI. Bila data biometrik perangkat berubah, Keystore membatalkan kunci dan
/// [read] mengembalikan null (pengguna kembali memakai PIN).
abstract class BiometricVault {
  Future<bool> get isAvailable;
  Future<bool> get isEnabled;
  Future<void> enable(Uint8List masterKey);
  Future<Uint8List?> read();
  Future<void> disable();
}

class SecureBiometricVault implements BiometricVault {
  SecureBiometricVault(this._flags, {LocalAuthentication? localAuth})
    : _localAuth = localAuth ?? LocalAuthentication();

  static const _enabledKey = 'laci.bio.enabled';
  static const _slot = 'laci.bio.master';

  final SecretStore _flags;
  final LocalAuthentication _localAuth;

  final FlutterSecureStorage _bio = const FlutterSecureStorage(
    aOptions: AndroidOptions.biometric(
      resetOnError: false,
      enforceBiometrics: true,
      requireBiometricsPerOperation: true,
      biometricType: AndroidBiometricType.strongBiometricOnly,
      storageNamespace: 'laci_bio',
      biometricPromptTitle: 'Buka Laci',
      biometricPromptSubtitle: 'Gunakan biometrik untuk membuka',
    ),
  );

  @override
  Future<bool> get isAvailable async {
    try {
      if (!await _localAuth.isDeviceSupported()) return false;
      final types = await _localAuth.getAvailableBiometrics();
      return types.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> get isEnabled async => await _flags.read(_enabledKey) == '1';

  @override
  Future<void> enable(Uint8List masterKey) async {
    await _bio.write(key: _slot, value: KeyManager.toHex(masterKey));
    await _flags.write(_enabledKey, '1');
  }

  @override
  Future<Uint8List?> read() async {
    try {
      final hex = await _bio.read(key: _slot);
      if (hex == null) return null;
      return KeyManager.fromHex(hex);
    } catch (_) {
      // Dibatalkan pengguna, kunci dibatalkan Keystore, atau biometrik berubah.
      return null;
    }
  }

  @override
  Future<void> disable() async {
    try {
      await _bio.delete(key: _slot);
    } catch (_) {}
    await _flags.delete(_enabledKey);
  }
}

/// Untuk tes.
class FakeBiometricVault implements BiometricVault {
  FakeBiometricVault({this.available = true});

  final bool available;
  Uint8List? _key;

  @override
  Future<bool> get isAvailable async => available;

  @override
  Future<bool> get isEnabled async => _key != null;

  @override
  Future<void> enable(Uint8List masterKey) async =>
      _key = Uint8List.fromList(masterKey);

  @override
  Future<Uint8List?> read() async => _key;

  @override
  Future<void> disable() async => _key = null;
}
