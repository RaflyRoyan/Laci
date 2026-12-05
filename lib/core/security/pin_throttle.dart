import 'dart:math';

import 'secret_store.dart';

/// Pembatas percobaan PIN: 5 percobaan gratis, lalu penundaan 30 detik yang
/// berlipat dua tiap kegagalan berikutnya, maksimal 1 jam.
///
/// Catatan: dicatat di Keystore, jadi menahan penebakan lewat UI. Penyerang
/// dengan akses root ke perangkat bisa mengulang kondisi ini; yang menahan
/// mereka adalah Argon2id pada PIN, bukan pembatas ini.
class PinThrottle {
  PinThrottle(this._store, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const freeAttempts = 5;
  static const baseDelay = Duration(seconds: 30);
  static const maxDelay = Duration(hours: 1);
  static const _failsKey = 'laci.pin.fails';
  static const _untilKey = 'laci.pin.until';

  final SecretStore _store;
  final DateTime Function() _now;

  static Duration delayFor(int failures) {
    if (failures < freeAttempts) return Duration.zero;
    final factor = pow(2, min(failures - freeAttempts, 20)).toInt();
    final d = baseDelay * factor;
    return d > maxDelay ? maxDelay : d;
  }

  Future<int> failures() async =>
      int.tryParse(await _store.read(_failsKey) ?? '') ?? 0;

  /// Sisa waktu terkunci; [Duration.zero] bila boleh mencoba.
  Future<Duration> remaining() async {
    final ms = int.tryParse(await _store.read(_untilKey) ?? '');
    if (ms == null) return Duration.zero;
    final left = DateTime.fromMillisecondsSinceEpoch(ms).difference(_now());
    return left.isNegative ? Duration.zero : left;
  }

  Future<void> recordFailure() async {
    final n = await failures() + 1;
    await _store.write(_failsKey, '$n');
    final d = delayFor(n);
    if (d > Duration.zero) {
      await _store.write(
        _untilKey,
        '${_now().add(d).millisecondsSinceEpoch}',
      );
    }
  }

  Future<void> reset() async {
    await _store.delete(_failsKey);
    await _store.delete(_untilKey);
  }
}
