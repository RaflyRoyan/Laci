import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_preview.dart';
import '../../../app/doc_card_face.dart';
import '../../../app/theme.dart';
import '../../../core/utils/date_helper.dart';
import '../../../core/utils/masking.dart';
import '../data/document_repository.dart';
import '../application/documents_providers.dart';
import '../domain/document_templates.dart';
import '../domain/expiry.dart';
import 'encrypted_image.dart';

class DocumentDetailScreen extends ConsumerWidget {
  const DocumentDetailScreen({super.key, required this.id});
  final int id;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus dokumen?'),
        content: const Text('Data dokumen ini dihapus permanen dan tidak bisa dikembalikan.'),
        actions: [
          TextButton(onPressed: () => ctx.pop(false), child: const Text('Batal')),
          FilledButton(onPressed: () => ctx.pop(true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    // Hapus baris dan semua file foto terenkripsinya.
    final svc = await ref.read(attachmentServiceProvider.future);
    await svc.deleteDocument(id);
    if (context.mounted) context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(documentProvider(id));
    return async.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) => const Scaffold(body: Center(child: Text('Gagal memuat dokumen'))),
      data: (doc) {
        if (doc == null) {
          return const Scaffold(body: Center(child: Text('Dokumen tidak ditemukan')));
        }
        final tpl = templateByKey(doc.templateKey);
        final t = Theme.of(context).textTheme;
        final exp = doc.expiryDate;
        return Scaffold(
          appBar: AppBar(
            title: Text(doc.title),
            actions: [
              IconButton(
                tooltip: 'Ubah',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => context.push('/document/$id/edit'),
              ),
              IconButton(
                tooltip: 'Hapus',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(context, ref),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(kGapM),
            children: [
              _hero(doc, tpl, exp),
              const SizedBox(height: kGapM),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final f in doc.fields)
                        if (f.sensitive)
                          MaskedField(label: f.label, value: f.value)
                        else
                          _PlainField(label: f.label, value: _display(tpl, f.key, f.value)),
                      if (exp != null) ...[
                        const SizedBox(height: kGapS),
                        Text(tpl.expiryLabel, style: t.labelMedium),
                        const SizedBox(height: kGapS),
                        Builder(
                          builder: (_) {
                            final s = expiryStatus(exp, DateTime.now(), soonDays: tpl.reminderDays ?? 30);
                            return ExpiryChip(status: s, label: expiryLabel(s, exp));
                          },
                        ),
                        const SizedBox(height: kGapS),
                      ],
                      if (doc.notes != null) _PlainField(label: 'Catatan', value: doc.notes!),
                    ],
                  ),
                ),
              ),
              _PhotoSection(documentId: id),
            ],
          ),
        );
      },
    );
  }

  Widget _hero(DocumentDetail doc, DocumentTemplate tpl, DateTime? exp) {
    ExpiryStatus? status;
    String? label;
    if (exp != null) {
      status = expiryStatus(exp, DateTime.now(), soonDays: tpl.reminderDays ?? 30);
      label = expiryLabel(status, exp);
    }
    return DocCardFace(
      templateKey: doc.templateKey,
      title: doc.title,
      maskedNumber: doc.primaryNumber == null ? '' : maskValue(doc.primaryNumber!),
      bank: doc.bank,
      status: status,
      statusLabel: label,
    );
  }

  String _display(DocumentTemplate tpl, String key, String value) {
    final spec = tpl.fields.where((s) => s.key == key).firstOrNull;
    if (spec?.kind == FieldKind.date) {
      final d = tryParseIsoDate(value);
      if (d != null) return formatDate(d);
    }
    return value;
  }
}

class _PlainField extends StatelessWidget {
  const _PlainField({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: kGapS),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(label, style: t.labelMedium), Text(value, style: t.titleMedium)],
      ),
    );
  }
}

class _PhotoSection extends ConsumerWidget {
  const _PhotoSection({required this.documentId});
  final int documentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(attachmentsProvider(documentId)).value ?? const [];
    if (photos.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: kGapM),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Foto dokumen', style: t.labelMedium),
          const SizedBox(height: kGapS),
          Wrap(
            spacing: kGapS,
            runSpacing: kGapS,
            children: [
              for (final a in photos)
                InkWell(
                  borderRadius: BorderRadius.circular(kRadiusSmall),
                  onTap: () => context.push('/document/$documentId/photo/${a.fileName}'),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(kRadiusSmall),
                    child: EncryptedImage(fileName: a.fileName, size: 104),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
