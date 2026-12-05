import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

/// Status masa berlaku dokumen.
enum ExpiryStatus { safe, soon, overdue }

class ExpiryChip extends StatelessWidget {
  const ExpiryChip({super.key, required this.status, required this.label});

  final ExpiryStatus status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final (bg, fg) = switch (status) {
      ExpiryStatus.safe => (s.primaryContainer, s.onPrimaryContainer),
      ExpiryStatus.soon => (s.tertiaryContainer, s.onTertiaryContainer),
      ExpiryStatus.overdue => (s.errorContainer, s.onErrorContainer),
    };
    return Chip(
      label: Text(label),
      backgroundColor: bg,
      labelStyle: TextStyle(color: fg),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}

/// Nomor tersamar (`•••• 4821`); ketuk untuk membuka penuh, tombol salin
/// menghapus clipboard otomatis setelah 30 detik.
class MaskedField extends StatefulWidget {
  const MaskedField({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  State<MaskedField> createState() => _MaskedFieldState();
}

class _MaskedFieldState extends State<MaskedField> with WidgetsBindingObserver {
  bool _revealed = false;
  Timer? _clearTimer;

  String get _masked {
    final v = widget.value;
    final tail = v.length <= 4 ? v : v.substring(v.length - 4);
    return '•••• $tail';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clearTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _revealed) {
      setState(() => _revealed = false);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.value));
    _clearTimer?.cancel();
    _clearTimer = Timer(const Duration(seconds: 30), () async {
      final current = await Clipboard.getData(Clipboard.kTextPlain);
      if (current?.text == widget.value) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(kRadiusSmall),
      onTap: () => setState(() => _revealed = !_revealed),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: kGapS),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.label, style: t.labelMedium),
                  Text(
                    _revealed ? widget.value : _masked,
                    style: t.titleMedium?.merge(kNumberStyle),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Salin',
              icon: const Icon(Icons.copy_outlined),
              onPressed: _copy,
            ),
          ],
        ),
      ),
    );
  }
}

class DocumentCard extends StatelessWidget {
  const DocumentCard({
    super.key,
    required this.icon,
    required this.title,
    required this.maskedNumber,
    this.status,
    this.statusLabel,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String maskedNumber;
  final ExpiryStatus? status;
  final String? statusLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(kGapM),
          child: Row(
            children: [
              Icon(icon),
              const SizedBox(width: kGapM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: t.titleMedium),
                    Text(maskedNumber, style: t.bodyMedium?.merge(kNumberStyle)),
                  ],
                ),
              ),
              if (status != null && statusLabel != null)
                ExpiryChip(status: status!, label: statusLabel!),
            ],
          ),
        ),
      ),
    );
  }
}

/// Halaman contoh: kartu, field tersamar, tombol salin, tiga chip status.
class DesignPreviewPage extends StatelessWidget {
  const DesignPreviewPage({super.key, this.actions});

  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Laci'), actions: actions),
      body: ListView(
        padding: const EdgeInsets.all(kGapM),
        children: const [
          DocumentCard(
            icon: Icons.badge_outlined,
            title: 'KTP',
            maskedNumber: '•••• 4821',
            status: ExpiryStatus.safe,
            statusLabel: 'Aman',
          ),
          SizedBox(height: kGapS),
          DocumentCard(
            icon: Icons.credit_card_outlined,
            title: 'SIM',
            maskedNumber: '•••• 1234',
            status: ExpiryStatus.soon,
            statusLabel: 'Segera',
          ),
          SizedBox(height: kGapS),
          DocumentCard(
            icon: Icons.directions_car_outlined,
            title: 'STNK',
            maskedNumber: '•••• 5678',
            status: ExpiryStatus.overdue,
            statusLabel: 'Lewat',
          ),
          SizedBox(height: kGapL),
          MaskedField(label: 'Nomor rekening', value: '1234567890'),
          SizedBox(height: kGapM),
          FilledButton(onPressed: null, child: Text('Simpan')),
        ],
      ),
    );
  }
}
