import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/laci_emblem.dart';
import '../../../app/theme.dart';
import '../../../core/security/auth_service.dart';
import '../application/auth_controller.dart';
import 'pin_field.dart';

/// Pembuatan PIN pertama kali (PIN + konfirmasi).
class SetupPinScreen extends ConsumerStatefulWidget {
  const SetupPinScreen({super.key});

  @override
  ConsumerState<SetupPinScreen> createState() => _SetupPinScreenState();
}

class _SetupPinScreenState extends ConsumerState<SetupPinScreen> {
  final _pin = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _pin.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!AuthService.isValidPin(_pin.text)) {
      setState(() => _error = 'PIN 6 sampai 12 angka, bukan angka yang sama semua');
      return;
    }
    if (_pin.text != _confirm.text) {
      setState(() => _error = 'Konfirmasi PIN tidak sama');
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await ref.read(authControllerProvider.notifier).setUp(_pin.text);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Gagal membuat PIN. Coba lagi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Buat PIN')),
      body: ListView(
        padding: const EdgeInsets.all(kGapL),
        children: [
          const Center(child: LaciEmblem(size: 72)),
          const SizedBox(height: kGapL),
          Text(
            'PIN melindungi semua dokumenmu. Data tetap di HP ini dan terenkripsi.',
            style: t.bodyLarge,
          ),
          const SizedBox(height: kGapL),
          PinField(controller: _pin, label: 'PIN (6 sampai 12 angka)', autofocus: true),
          const SizedBox(height: kGapM),
          PinField(
            controller: _confirm,
            label: 'Ulangi PIN',
            errorText: _error,
            onSubmitted: _submit,
          ),
          const SizedBox(height: kGapL),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Lanjut'),
          ),
        ],
      ),
    );
  }
}

/// Recovery key ditampilkan sekali setelah PIN dibuat.
class ShowRecoveryKeyScreen extends ConsumerStatefulWidget {
  const ShowRecoveryKeyScreen({super.key});

  @override
  ConsumerState<ShowRecoveryKeyScreen> createState() => _ShowRecoveryKeyScreenState();
}

class _ShowRecoveryKeyScreenState extends ConsumerState<ShowRecoveryKeyScreen> {
  bool _saved = false;
  bool _useBiometric = false;
  bool _bioAvailable = false;

  @override
  void initState() {
    super.initState();
    ref.read(authServiceProvider).biometricAvailable.then((v) {
      if (mounted) setState(() => _bioAvailable = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final key = ref.watch(authControllerProvider).recoveryKey ?? '';
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final groups = key.isEmpty ? <String>[] : key.split('-');
    return Scaffold(
      appBar: AppBar(title: const Text('Recovery key'), automaticallyImplyLeading: false),
      body: ListView(
        padding: const EdgeInsets.all(kGapL),
        children: [
          Text(
            'Simpan kunci ini di tempat aman di luar HP, misalnya dicatat di kertas. '
            'Kunci ini hanya tampil sekali. Jika kamu lupa PIN dan tidak punya kunci ini, '
            'data tidak bisa dipulihkan.',
            style: t.bodyLarge,
          ),
          const SizedBox(height: kGapM),
          Container(
            padding: const EdgeInsets.all(kGapM),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(kRadiusLarge),
            ),
            child: SelectableText(
              [for (var i = 0; i < groups.length; i += 2) groups.skip(i).take(2).join('  ')]
                  .join('\n'),
              style: t.titleMedium?.copyWith(
                fontFamily: 'monospace',
                fontFeatures: const [FontFeature.tabularFigures()],
                height: 1.6,
              ),
            ),
          ),
          const SizedBox(height: kGapS),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Salin (clipboard terhapus 30 detik)'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: key));
                Future.delayed(const Duration(seconds: 30), () async {
                  final cur = await Clipboard.getData(Clipboard.kTextPlain);
                  if (cur?.text == key) {
                    await Clipboard.setData(const ClipboardData(text: ''));
                  }
                });
              },
            ),
          ),
          const SizedBox(height: kGapM),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _saved,
            onChanged: (v) => setState(() => _saved = v ?? false),
            title: const Text('Saya sudah menyimpan recovery key'),
          ),
          if (_bioAvailable)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _useBiometric,
              onChanged: (v) => setState(() => _useBiometric = v),
              title: const Text('Buka dengan biometrik'),
            ),
          const SizedBox(height: kGapM),
          FilledButton(
            onPressed: _saved
                ? () => ref
                      .read(authControllerProvider.notifier)
                      .finishSetup(enableBiometric: _useBiometric)
                : null,
            child: const Text('Selesai'),
          ),
        ],
      ),
    );
  }
}
