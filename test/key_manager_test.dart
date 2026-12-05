import 'package:flutter_test/flutter_test.dart';
import 'package:laci/core/security/key_manager.dart';
import 'package:laci/core/security/secret_store.dart';

// Parameter Argon2 kecil supaya tes cepat; produksi memakai nilai bawaan.
KeyManager _make(MemorySecretStore store) =>
    KeyManager(store, argonMemoryKib: 64, argonIterations: 1);

void main() {
  test('setUp lalu unlock dengan PIN memberi kunci master yang sama', () async {
    final store = MemorySecretStore();
    final km = _make(store);
    expect(await km.isSetUp, isFalse);

    final result = await km.setUp('123456');
    expect(await km.isSetUp, isTrue);
    expect(result.masterKey, hasLength(32));

    final km2 = _make(store);
    final key = await km2.unlockWithPin('123456');
    expect(key, result.masterKey);
  });

  test('PIN salah ditolak', () async {
    final store = MemorySecretStore();
    await _make(store).setUp('123456');
    final km = _make(store);
    await expectLater(
      km.unlockWithPin('000000'),
      throwsA(isA<WrongSecretException>()),
    );
    expect(km.isUnlocked, isFalse);
  });

  test('recovery key membuka, lalu PIN baru bisa dipasang', () async {
    final store = MemorySecretStore();
    final setup = await _make(store).setUp('123456');

    final km = _make(store);
    final key = await km.unlockWithRecoveryKey(setup.recoveryKey);
    expect(key, setup.masterKey);

    await km.changePin('654321');
    final km2 = _make(store);
    expect(await km2.unlockWithPin('654321'), setup.masterKey);
    await expectLater(
      km2.unlockWithPin('123456'),
      throwsA(isA<WrongSecretException>()),
    );
  });

  test('recovery key salah atau format salah ditolak', () async {
    final store = MemorySecretStore();
    await _make(store).setUp('123456');
    final km = _make(store);
    await expectLater(
      km.unlockWithRecoveryKey('bukan-recovery-key'),
      throwsA(isA<WrongSecretException>()),
    );
    await expectLater(
      km.unlockWithRecoveryKey('00000000-' * 7 + '00000000'),
      throwsA(isA<WrongSecretException>()),
    );
  });

  test('kunci master tidak tersimpan polos di store', () async {
    final store = MemorySecretStore();
    final setup = await _make(store).setUp('123456');
    final hex = KeyManager.toHex(setup.masterKey);
    final all = store.data.values.join();
    expect(all.contains(hex), isFalse);
    expect(store.data.keys, containsAll(['laci.wrap.pin', 'laci.wrap.recovery']));
  });

  test('lock menghapus kunci dari memori', () async {
    final km = _make(MemorySecretStore());
    await km.setUp('123456');
    expect(km.isUnlocked, isTrue);
    km.lock();
    expect(km.isUnlocked, isFalse);
    expect(() => km.masterKey, throwsA(isA<KeyManagerStateException>()));
  });

  test('format recovery key bisa di-parse balik', () async {
    final store = MemorySecretStore();
    final setup = await _make(store).setUp('123456');
    final parsed = KeyManager.parseRecoveryKey(setup.recoveryKey);
    expect(KeyManager.formatRecoveryKey(parsed), setup.recoveryKey);
    expect(setup.recoveryKey.split('-'), hasLength(8));
  });
}
