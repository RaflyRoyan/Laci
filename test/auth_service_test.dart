import 'package:flutter_test/flutter_test.dart';
import 'package:laci/core/security/auth_service.dart';
import 'package:laci/core/security/biometric_vault.dart';
import 'package:laci/core/security/key_manager.dart';
import 'package:laci/core/security/pin_throttle.dart';
import 'package:laci/core/security/secret_store.dart';

class _Clock {
  DateTime now = DateTime(2026, 12, 4, 10);
}

(AuthService, MemorySecretStore, _Clock, FakeBiometricVault) _make() {
  final store = MemorySecretStore();
  final clock = _Clock();
  final bio = FakeBiometricVault();
  final svc = AuthService(
    KeyManager(store, argonMemoryKib: 64, argonIterations: 1),
    PinThrottle(store, now: () => clock.now),
    bio,
  );
  return (svc, store, clock, bio);
}

void main() {
  test('delayFor: 5 gratis, lalu 30 detik berlipat, maksimal 1 jam', () {
    expect(PinThrottle.delayFor(4), Duration.zero);
    expect(PinThrottle.delayFor(5), const Duration(seconds: 30));
    expect(PinThrottle.delayFor(6), const Duration(minutes: 1));
    expect(PinThrottle.delayFor(7), const Duration(minutes: 2));
    expect(PinThrottle.delayFor(50), const Duration(hours: 1));
  });

  test('isValidPin menolak PIN lemah', () {
    expect(AuthService.isValidPin('123456'), isTrue);
    expect(AuthService.isValidPin('12345'), isFalse);
    expect(AuthService.isValidPin('111111'), isFalse);
    expect(AuthService.isValidPin('12ab56'), isFalse);
    expect(AuthService.isValidPin('1' * 13), isFalse);
  });

  test('setUp menolak PIN lemah', () async {
    final (svc, _, _, _) = _make();
    await expectLater(svc.setUp('111111'), throwsA(isA<WeakPinException>()));
  });

  test('lima salah PIN memicu penundaan, benar setelah jeda membuka', () async {
    final (svc, _, clock, _) = _make();
    await svc.setUp('482913');
    svc.lock();

    for (var i = 0; i < 4; i++) {
      await expectLater(
        svc.unlockWithPin('000001'),
        throwsA(isA<WrongSecretException>()),
      );
    }
    // Percobaan ke-5 gagal dan mengunci.
    await expectLater(
      svc.unlockWithPin('000001'),
      throwsA(isA<LockedOutException>()),
    );
    // Selama terkunci, PIN benar pun ditolak.
    await expectLater(
      svc.unlockWithPin('482913'),
      throwsA(isA<LockedOutException>()),
    );
    expect(svc.isUnlocked, isFalse);

    clock.now = clock.now.add(const Duration(seconds: 31));
    await svc.unlockWithPin('482913');
    expect(svc.isUnlocked, isTrue);
    expect(await svc.lockoutRemaining(), Duration.zero);
  });

  test('recovery key membuka lalu PIN baru dipasang dan penundaan direset', () async {
    final (svc, _, _, _) = _make();
    final recovery = await svc.setUp('482913');
    svc.lock();
    await expectLater(
      svc.unlockWithPin('000001'),
      throwsA(isA<WrongSecretException>()),
    );

    await svc.unlockWithRecoveryKey(recovery);
    await svc.setNewPin('135790');
    svc.lock();
    await svc.unlockWithPin('135790');
    expect(svc.isUnlocked, isTrue);
  });

  test('biometrik: aktif membuka tanpa PIN, nonaktif tidak', () async {
    final (svc, _, _, bio) = _make();
    final key = (await svc.setUp('482913'));
    expect(key, isNotEmpty);
    expect(await svc.unlockWithBiometric(), isFalse); // belum diaktifkan

    final master = List<int>.of(svc.masterKey);
    await svc.enableBiometric();
    svc.lock();
    expect(await svc.unlockWithBiometric(), isTrue);
    expect(svc.masterKey, master);

    await svc.disableBiometric();
    svc.lock();
    expect(await svc.unlockWithBiometric(), isFalse);
    expect(await bio.isEnabled, isFalse);
  });
}
