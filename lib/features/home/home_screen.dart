import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/doc_skin.dart';
import '../../app/theme.dart';
import '../documents/application/documents_providers.dart';
import '../documents/data/document_repository.dart';
import '../documents/domain/document_templates.dart';
import '../documents/domain/expiry.dart';
import '../lock/application/auth_controller.dart';
import 'wallet_stack.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docs = ref.watch(documentsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Laci'),
        actions: [
          IconButton(
            tooltip: 'Cadangan',
            icon: const Icon(Icons.backup_outlined),
            onPressed: () => context.push('/backup'),
          ),
          IconButton(
            tooltip: 'Kunci sekarang',
            icon: const Icon(Icons.lock_outline),
            onPressed: () => ref.read(authControllerProvider.notifier).lock(),
          ),
          const SizedBox(width: kGapS),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/document/new'),
        icon: const Icon(Icons.add),
        label: const Text('Tambah dokumen'),
      ),
      body: docs.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => const Center(child: Text('Gagal memuat dokumen')),
        data: (list) {
          if (list.isEmpty) return const _EmptyState();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Summary(docs: list),
              Expanded(
                child: WalletStack(
                  docs: list,
                  onOpen: (d) => context.push('/document/${d.id}'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Ringkasan satu baris: jumlah dokumen dan yang perlu perhatian.
class _Summary extends StatelessWidget {
  const _Summary({required this.docs});
  final List<DocumentDetail> docs;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    var attention = 0;
    for (final d in docs) {
      final exp = d.expiryDate;
      if (exp == null) continue;
      final tpl = templateByKey(d.templateKey);
      final s = expiryStatus(exp, now, soonDays: tpl.reminderDays ?? 30);
      if (s.name != 'safe') attention++;
    }
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final text = attention == 0
        ? '${docs.length} dokumen, semuanya aman'
        : '${docs.length} dokumen, $attention perlu perhatian';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Text(
        text,
        style: t.bodyLarge?.copyWith(
          color: attention == 0 ? cs.onSurfaceVariant : cs.error,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(kGapL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _GhostStack(),
            const SizedBox(height: kGapL),
            Text('Laci masih kosong', style: t.titleLarge),
            const SizedBox(height: kGapS),
            Text(
              'Tambahkan KTP, SIM, rekening, STNK, atau paspor.',
              style: t.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Tiga kartu kosong bertumpuk, petunjuk bentuk beranda saat sudah terisi.
class _GhostStack extends StatelessWidget {
  const _GhostStack();

  @override
  Widget build(BuildContext context) {
    const keys = ['ktp', 'sim', 'rekening'];
    return ExcludeSemantics(
      child: SizedBox(
        width: 220,
        height: 150,
        child: Stack(
          children: [
            for (var i = 0; i < keys.length; i++)
              Positioned(
                top: i * 26.0,
                left: 0,
                right: 0,
                child: Container(
                  height: 96,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(kRadiusCard),
                    gradient: LinearGradient(
                      colors: [skinFor(keys[i]).start, skinFor(keys[i]).end],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: skinFor(keys[i]).end.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
