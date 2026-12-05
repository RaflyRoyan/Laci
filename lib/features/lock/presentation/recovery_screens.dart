import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/security/auth_service.dart';
import '../../../core/security/key_manager.dart';
import '../application/auth_controller.dart';
import 'pin_field.dart';

/// Lupa PIN: buka dengan recovery key, lalu atur PIN baru.
class EnterRecoveryKeyScreen extends ConsumerStatefulWidget {
  const EnterRecoveryKeyScreen({super.key});

  @override
  ConsumerState<EnterRecoveryKeyScreen> createState() => _EnterRecoveryKeyScreenState();
}

class _EnterRecoveryKeyScreenState extends ConsumerState<EnterRecoveryKeyScreen> {
  final _key = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).recover(_key.text);
    } on WrongSecretException {
      if (mounted) setState(() => _error = 'Recovery key salah');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lupa PIN')),
      body: ListView(
        padding: const EdgeInsets.all(kGapL),
        children: [
          Text(
            'Masukkan recovery key yang kamu simpan saat membuat PIN.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: kGapL),
          TextField(
            controller: _key,
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            minLines: 2,
            maxLines: 3,
            decoration: InputDecoration(labelText: 'Recovery key', errorText: _error),
          ),
          const SizedBox(height: kGapL),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: const Text('Lanjut'),
          ),
        ],
      ),
    );
  }
}

/// PIN baru setelah recovery key berhasil.
class NewPinScreen extends ConsumerStatefulWidget {
  const NewPinScreen({super.key});

  @override
  ConsumerState<NewPinScreen> createState() => _NewPinScreenState();
}

class _NewPinScreenState extends ConsumerState<NewPinScreen> {
  final _pin = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;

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
    await ref.read(authControllerProvider.notifier).setNewPin(_pin.text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('PIN baru'), automaticallyImplyLeading: false),
      body: ListView(
        padding: const EdgeInsets.all(kGapL),
        children: [
          PinField(controller: _pin, label: 'PIN baru (6 sampai 12 angka)', autofocus: true),
          const SizedBox(height: kGapM),
          PinField(
            controller: _confirm,
            label: 'Ulangi PIN baru',
            errorText: _error,
            onSubmitted: _submit,
          ),
          const SizedBox(height: kGapL),
          FilledButton(onPressed: _submit, child: const Text('Simpan PIN')),
        ],
      ),
    );
  }
}
