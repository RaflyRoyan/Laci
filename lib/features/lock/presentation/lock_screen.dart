import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/laci_emblem.dart';
import '../../../app/theme.dart';
import '../../../core/security/auth_service.dart';
import '../../../core/security/key_manager.dart';
import '../application/auth_controller.dart';
import 'pin_field.dart';

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final _pin = TextEditingController();
  String? _error;
  bool _busy = false;
  Duration _lockout = Duration.zero;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _refreshLockout();
    if (ref.read(authControllerProvider).biometricEnabled) {
      // Tampilkan prompt biometrik otomatis; gagal berarti pakai PIN.
      WidgetsBinding.instance.addPostFrameCallback((_) => _biometric());
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _refreshLockout() async {
    final left = await ref.read(authControllerProvider.notifier).lockoutRemaining();
    if (!mounted) return;
    setState(() => _lockout = left);
    _tick?.cancel();
    if (left > Duration.zero) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        final next = _lockout - const Duration(seconds: 1);
        if (next <= Duration.zero) {
          _tick?.cancel();
          setState(() => _lockout = Duration.zero);
        } else {
          setState(() => _lockout = next);
        }
      });
    }
  }

  Future<void> _biometric() async {
    final ok = await ref.read(authControllerProvider.notifier).unlockWithBiometric();
    if (!ok && mounted) {
      setState(() => _error = 'Biometrik tidak dikenali. Masukkan PIN.');
    }
  }

  Future<void> _submit() async {
    if (_busy || _lockout > Duration.zero || _pin.text.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).unlockWithPin(_pin.text);
    } on LockedOutException catch (e) {
      _pin.clear();
      if (mounted) setState(() => _lockout = e.remaining);
      await _refreshLockout();
    } on WrongSecretException {
      _pin.clear();
      if (mounted) setState(() => _error = 'PIN salah');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return m > 0 ? '$m menit $s detik' : '$s detik';
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final bio = ref.watch(authControllerProvider.select((s) => s.biometricEnabled));
    final locked = _lockout > Duration.zero;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(kGapL),
          children: [
            const SizedBox(height: kGapL),
            const Center(child: LaciEmblem(size: 84)),
            const SizedBox(height: kGapM),
            Text('Laci', style: t.headlineMedium, textAlign: TextAlign.center),
            const SizedBox(height: kGapL),
            PinField(
              controller: _pin,
              label: 'Masukkan PIN',
              errorText: locked ? 'Terlalu banyak percobaan. Coba lagi dalam ${_fmt(_lockout)}.' : _error,
              enabled: !locked,
              autofocus: true,
              onSubmitted: _submit,
            ),
            const SizedBox(height: kGapM),
            FilledButton(
              onPressed: (_busy || locked) ? null : _submit,
              child: const Text('Buka'),
            ),
            if (bio) ...[
              const SizedBox(height: kGapS),
              OutlinedButton.icon(
                icon: const Icon(Icons.fingerprint),
                label: const Text('Biometrik'),
                onPressed: _biometric,
              ),
            ],
            const SizedBox(height: kGapS),
            TextButton(
              onPressed: () => context.push('/forgot'),
              child: const Text('Lupa PIN?'),
            ),
          ],
        ),
      ),
    );
  }
}
