import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/security/auth_service.dart';
import '../../../core/security/biometric_vault.dart';
import '../../../core/security/key_manager.dart';
import '../../../core/security/pin_throttle.dart';
import '../../../core/security/secret_store.dart';

final secretStoreProvider = Provider<SecretStore>((ref) => FlutterSecretStore());

final biometricVaultProvider = Provider<BiometricVault>(
  (ref) => SecureBiometricVault(ref.watch(secretStoreProvider)),
);

final authServiceProvider = Provider<AuthService>((ref) {
  final store = ref.watch(secretStoreProvider);
  return AuthService(
    KeyManager(store),
    PinThrottle(store),
    ref.watch(biometricVaultProvider),
  );
});

enum AuthPhase { loading, needsSetup, showRecoveryKey, locked, resetPin, unlocked }

@immutable
class AuthState {
  const AuthState(this.phase, {this.recoveryKey, this.biometricEnabled = false});

  final AuthPhase phase;

  /// Hanya terisi pada [AuthPhase.showRecoveryKey]; ditampilkan sekali.
  final String? recoveryKey;
  final bool biometricEnabled;

  AuthState copyWith({AuthPhase? phase, String? recoveryKey, bool? biometricEnabled}) =>
      AuthState(
        phase ?? this.phase,
        recoveryKey: recoveryKey,
        biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      );
}

class AuthController extends Notifier<AuthState> {
  /// Batas waktu di background sebelum aplikasi terkunci. Nol = langsung.
  Duration autoLockGrace = Duration.zero;
  DateTime? _backgroundedAt;

  AuthService get _svc => ref.read(authServiceProvider);

  @override
  AuthState build() {
    Future.microtask(_init);
    return const AuthState(AuthPhase.loading);
  }

  Future<void> _init() async {
    final setUp = await _svc.isSetUp;
    final bio = await _svc.biometricEnabled;
    state = AuthState(
      setUp ? AuthPhase.locked : AuthPhase.needsSetup,
      biometricEnabled: bio,
    );
  }

  Future<void> setUp(String pin) async {
    final recovery = await _svc.setUp(pin);
    state = state.copyWith(phase: AuthPhase.showRecoveryKey, recoveryKey: recovery);
  }

  /// Pengguna sudah menyimpan recovery key; masuk ke aplikasi.
  Future<void> finishSetup({required bool enableBiometric}) async {
    var bio = false;
    if (enableBiometric) {
      try {
        await _svc.enableBiometric();
        bio = true;
      } catch (_) {
        bio = false;
      }
    }
    state = AuthState(AuthPhase.unlocked, biometricEnabled: bio);
  }

  Future<void> unlockWithPin(String pin) async {
    await _svc.unlockWithPin(pin);
    state = state.copyWith(phase: AuthPhase.unlocked);
  }

  Future<bool> unlockWithBiometric() async {
    final ok = await _svc.unlockWithBiometric();
    if (ok) state = state.copyWith(phase: AuthPhase.unlocked);
    return ok;
  }

  Future<void> recover(String recoveryKey) async {
    await _svc.unlockWithRecoveryKey(recoveryKey);
    state = state.copyWith(phase: AuthPhase.resetPin);
  }

  Future<void> setNewPin(String pin) async {
    await _svc.setNewPin(pin);
    state = state.copyWith(phase: AuthPhase.unlocked);
  }

  Future<Duration> lockoutRemaining() => _svc.lockoutRemaining();

  void lock() {
    if (state.phase == AuthPhase.loading || state.phase == AuthPhase.needsSetup) {
      return;
    }
    _svc.lock();
    state = state.copyWith(phase: AuthPhase.locked);
  }

  int _external = 0;

  /// Jalankan aksi yang membuka aplikasi lain (kamera, galeri, pemilih file,
  /// share sheet). Selama itu, aplikasi yang masuk latar tidak auto-lock,
  /// kalau tidak form atau proses yang sedang berjalan akan hilang.
  Future<T> runExternal<T>(Future<T> Function() action) async {
    _external++;
    try {
      return await action();
    } finally {
      _external--;
      _backgroundedAt = null;
    }
  }

  /// Dipanggil dari observer siklus hidup aplikasi.
  void onLifecycle(AppLifecycleState s) {
    if (state.phase != AuthPhase.unlocked) return;
    if (_external > 0) return;
    switch (s) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _backgroundedAt ??= DateTime.now();
        if (autoLockGrace == Duration.zero) lock();
      case AppLifecycleState.resumed:
        final at = _backgroundedAt;
        _backgroundedAt = null;
        if (at != null && DateTime.now().difference(at) >= autoLockGrace) lock();
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

/// Database terenkripsi; hanya ada selama aplikasi terbuka.
final databaseProvider = FutureProvider<AppDatabase>((ref) async {
  final phase = ref.watch(authControllerProvider.select((s) => s.phase));
  if (phase != AuthPhase.unlocked) {
    throw StateError('database hanya tersedia saat terbuka');
  }
  final key = ref.read(authServiceProvider).masterKey;
  final File file = await AppDatabase.defaultFile();
  final db = AppDatabase.encrypted(file, key);
  ref.onDispose(db.close);
  return db;
});
