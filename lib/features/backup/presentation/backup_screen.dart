import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../documents/application/documents_providers.dart';
import '../../lock/application/auth_controller.dart';
import '../application/backup_providers.dart';
import '../data/backup_crypto.dart';
import '../data/backup_service.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  void _msg(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<String?> _askPassword({required bool confirm}) {
    return showDialog<String>(
      context: context,
      builder: (_) => _PasswordDialog(confirm: confirm),
    );
  }

  Future<void> _export() async {
    final password = await _askPassword(confirm: true);
    if (password == null) return;
    setState(() => _busy = true);
    try {
      final service = await ref.read(backupServiceProvider.future);
      final files = ref.read(backupFilesProvider);
      final bytes = await service.export(password);
      final d = DateTime.now();
      final name =
          'laci-cadangan-${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}.laci';
      await ref.read(authControllerProvider.notifier).runExternal(() => files.share(bytes, name));
      _msg('Cadangan dibuat. Simpan file dan passwordnya di tempat terpisah.');
    } on BackupException catch (e) {
      _msg(e.message);
    } catch (_) {
      _msg('Gagal membuat cadangan');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    setState(() => _busy = true);
    try {
      final files = ref.read(backupFilesProvider);
      final bytes = await ref.read(authControllerProvider.notifier).runExternal(files.pick);
      if (bytes == null) return;
      final password = await _askPassword(confirm: false);
      if (password == null) return;
      final service = await ref.read(backupServiceProvider.future);
      final n = await service.import(bytes, password);
      ref.invalidate(documentsProvider);
      _msg('$n dokumen dipulihkan');
    } on BackupException catch (e) {
      _msg(e.message);
    } catch (_) {
      _msg('Gagal memulihkan cadangan');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Cadangan')),
      body: ListView(
        padding: const EdgeInsets.all(kGapM),
        children: [
          Text('Buat cadangan', style: t.titleMedium),
          const SizedBox(height: kGapS),
          const Text(
            'Semua dokumen dan foto dikemas dalam satu file terenkripsi dengan password '
            'cadangan. File ini tidak bisa dibuka tanpa password tersebut, dan password '
            'tidak bisa dipulihkan bila lupa.',
          ),
          const SizedBox(height: kGapM),
          FilledButton.icon(
            onPressed: _busy ? null : _export,
            icon: const Icon(Icons.upload_outlined),
            label: const Text('Ekspor cadangan'),
          ),
          const SizedBox(height: kGapL),
          Text('Pulihkan cadangan', style: t.titleMedium),
          const SizedBox(height: kGapS),
          const Text(
            'Dokumen dari file cadangan ditambahkan ke Laci ini. Dokumen yang sudah ada '
            'tidak diubah, jadi memulihkan file yang sama dua kali menggandakan dokumen.',
          ),
          const SizedBox(height: kGapM),
          OutlinedButton.icon(
            onPressed: _busy ? null : _import,
            icon: const Icon(Icons.download_outlined),
            label: const Text('Pulihkan dari file'),
          ),
          if (_busy) ...[
            const SizedBox(height: kGapM),
            const LinearProgressIndicator(),
          ],
        ],
      ),
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.confirm});
  final bool confirm;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  void _submit() {
    if (_a.text.length < kMinBackupPasswordLength) {
      setState(() => _error = 'Minimal $kMinBackupPasswordLength karakter');
      return;
    }
    if (widget.confirm && _a.text != _b.text) {
      setState(() => _error = 'Password tidak sama');
      return;
    }
    Navigator.of(context).pop(_a.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.confirm ? 'Password cadangan' : 'Masukkan password cadangan'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _a,
            obscureText: true,
            autofocus: true,
            enableSuggestions: false,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          if (widget.confirm)
            TextField(
              controller: _b,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Ulangi password'),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: kGapS),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Batal')),
        FilledButton(onPressed: _submit, child: const Text('Lanjut')),
      ],
    );
  }
}
