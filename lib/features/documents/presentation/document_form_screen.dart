import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/utils/date_helper.dart';
import '../../lock/application/auth_controller.dart';
import '../application/documents_providers.dart';
import '../data/document_repository.dart';
import '../data/photo_picker.dart';
import 'encrypted_image.dart';
import '../domain/document_templates.dart';
import '../domain/validators.dart';

class _CustomRow {
  _CustomRow({String label = '', String value = '', this.sensitive = false})
    : label = TextEditingController(text: label),
      value = TextEditingController(text: value);
  final TextEditingController label;
  final TextEditingController value;
  bool sensitive;

  void dispose() {
    label.dispose();
    value.dispose();
  }
}

/// Form tambah (templateKey) atau ubah (documentId) dokumen.
class DocumentFormScreen extends ConsumerStatefulWidget {
  const DocumentFormScreen({super.key, this.templateKey, this.documentId})
    : assert(templateKey != null || documentId != null);

  final String? templateKey;
  final int? documentId;

  @override
  ConsumerState<DocumentFormScreen> createState() => _DocumentFormScreenState();
}

class _DocumentFormScreenState extends ConsumerState<DocumentFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _notes = TextEditingController();
  final Map<String, TextEditingController> _values = {};
  final Map<String, DateTime?> _dates = {};
  final List<_CustomRow> _custom = [];
  DateTime? _expiry;
  late DocumentTemplate _tpl;
  bool _loaded = false;
  bool _saving = false;

  // Perubahan foto baru diterapkan saat Simpan; Batal tidak meninggalkan apa pun.
  List<StoredAttachment> _existing = [];
  final Set<int> _removeIds = {};
  final List<PickedPhoto> _newPhotos = [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    DocumentDetail? existing;
    if (widget.documentId != null) {
      existing = await ref.read(documentProvider(widget.documentId!).future);
      _existing = await ref.read(attachmentsProvider(widget.documentId!).future);
    }
    _tpl = templateByKey(existing?.templateKey ?? widget.templateKey!);
    final byKey = {for (final f in existing?.fields ?? <StoredField>[]) f.key: f};

    _title.text = existing?.title ?? _tpl.name;
    _notes.text = existing?.notes ?? '';
    _expiry = existing?.expiryDate;
    for (final spec in _tpl.fields) {
      final stored = byKey[spec.key]?.value ?? '';
      if (spec.kind == FieldKind.date) {
        _dates[spec.key] = tryParseIsoDate(stored);
      } else {
        _values[spec.key] = TextEditingController(text: stored);
      }
    }
    if (_tpl.isCustom) {
      for (final f in existing?.fields ?? <StoredField>[]) {
        _custom.add(_CustomRow(label: f.label, value: f.value, sensitive: f.sensitive));
      }
      if (_custom.isEmpty) _custom.add(_CustomRow());
    }
    if (mounted) setState(() => _loaded = true);
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    for (final c in _values.values) {
      c.dispose();
    }
    for (final r in _custom) {
      r.dispose();
    }
    super.dispose();
  }

  Future<DateTime?> _pickDate(DateTime? current) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(1950),
      lastDate: DateTime(2100),
    );
  }

  Future<bool> _confirmSuspicious(List<String> labels) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Data rahasia?'),
        content: Text(
          'Label ${labels.map((l) => '"$l"').join(', ')} terdengar seperti PIN, CVV, '
          'password, atau OTP. Data seperti itu sebaiknya tidak disimpan di sini. Tetap simpan?',
        ),
        actions: [
          TextButton(onPressed: () => ctx.pop(false), child: const Text('Batal')),
          FilledButton(onPressed: () => ctx.pop(true), child: const Text('Tetap simpan')),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_tpl.expiry == ExpiryRule.required && _expiry == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_tpl.expiryLabel} wajib diisi')),
      );
      return;
    }

    final fields = <FieldInput>[];
    for (final spec in _tpl.fields) {
      final value = spec.kind == FieldKind.date
          ? (_dates[spec.key] == null ? '' : toIsoDate(_dates[spec.key]!))
          : _values[spec.key]!.text;
      fields.add(FieldInput(key: spec.key, label: spec.label, value: value, sensitive: spec.sensitive));
    }
    final suspicious = <String>[];
    for (var i = 0; i < _custom.length; i++) {
      final r = _custom[i];
      final label = r.label.text.trim();
      if (label.isEmpty && r.value.text.trim().isEmpty) continue;
      if (isSuspiciousLabel(label)) suspicious.add(label);
      fields.add(FieldInput(key: 'custom_$i', label: label, value: r.value.text, sensitive: r.sensitive));
    }
    if (suspicious.isNotEmpty && !await _confirmSuspicious(suspicious)) return;

    setState(() => _saving = true);
    final input = DocumentInput(
      templateKey: _tpl.key,
      title: _title.text,
      fields: fields,
      expiryDate: _tpl.expiry == ExpiryRule.none ? null : _expiry,
      notes: _notes.text,
    );
    final repo = await ref.read(documentRepositoryProvider.future);
    final int docId;
    if (widget.documentId != null) {
      docId = widget.documentId!;
      await repo.update(docId, input);
      ref.invalidate(documentProvider(docId));
    } else {
      docId = await repo.create(input);
    }
    if (_removeIds.isNotEmpty || _newPhotos.isNotEmpty) {
      final svc = await ref.read(attachmentServiceProvider.future);
      for (final id in _removeIds) {
        await svc.remove(id);
      }
      for (final p in _newPhotos) {
        await svc.add(docId, p.bytes, p.mimeType);
      }
      ref.invalidate(attachmentsProvider(docId));
    }
    if (mounted) context.pop();
  }

  Future<void> _addPhoto(PhotoSource source) async {
    try {
      final picker = ref.read(photoPickerProvider);
      final photo = await ref
          .read(authControllerProvider.notifier)
          .runExternal(() => picker.pick(source));
      if (photo != null && mounted) setState(() => _newPhotos.add(photo));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto tidak bisa diambil')),
        );
      }
    }
  }

  Widget _photoSection() {
    final t = Theme.of(context).textTheme;
    final kept = _existing.where((a) => !_removeIds.contains(a.id)).toList();
    Widget thumb(Widget image, VoidCallback onRemove) => Stack(
      children: [
        ClipRRect(borderRadius: BorderRadius.circular(kRadiusSmall), child: image),
        Positioned(
          top: 0,
          right: 0,
          child: IconButton.filledTonal(
            visualDensity: VisualDensity.compact,
            tooltip: 'Hapus foto',
            icon: const Icon(Icons.close, size: 16),
            onPressed: onRemove,
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Foto dokumen (opsional)', style: t.labelMedium),
        const SizedBox(height: kGapS),
        if (kept.isNotEmpty || _newPhotos.isNotEmpty)
          Wrap(
            spacing: kGapS,
            runSpacing: kGapS,
            children: [
              for (final a in kept)
                thumb(
                  EncryptedImage(fileName: a.fileName, size: 104),
                  () => setState(() => _removeIds.add(a.id)),
                ),
              for (final p in _newPhotos)
                thumb(
                  Image.memory(p.bytes, width: 104, height: 104, fit: BoxFit.cover, cacheWidth: 300),
                  () => setState(() => _newPhotos.remove(p)),
                ),
            ],
          ),
        const SizedBox(height: kGapS),
        Row(
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Kamera'),
              onPressed: () => _addPhoto(PhotoSource.camera),
            ),
            const SizedBox(width: kGapS),
            OutlinedButton.icon(
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Galeri'),
              onPressed: () => _addPhoto(PhotoSource.gallery),
            ),
          ],
        ),
        const SizedBox(height: kGapS),
        Text(
          'Foto disimpan terenkripsi di Laci. Foto yang diambil dari galeri tidak ikut terhapus di galeri; hapus sendiri bila perlu.',
          style: t.bodySmall,
        ),
        const SizedBox(height: kGapM),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final editing = widget.documentId != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Ubah ${_tpl.name}' : 'Tambah ${_tpl.name}')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(kGapM),
          children: [
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Judul'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
            ),
            const SizedBox(height: kGapM),
            for (final spec in _tpl.fields) ...[_fieldFor(spec), const SizedBox(height: kGapM)],
            if (_tpl.isCustom) ..._customEditor(),
            if (_tpl.expiry != ExpiryRule.none) ...[
              _DateTile(
                label: _tpl.expiryLabel + (_tpl.expiry == ExpiryRule.required ? '' : ' (opsional)'),
                value: _expiry,
                onPick: () async {
                  final d = await _pickDate(_expiry);
                  if (d != null) setState(() => _expiry = d);
                },
                onClear: _tpl.expiry == ExpiryRule.optional && _expiry != null
                    ? () => setState(() => _expiry = null)
                    : null,
              ),
              const SizedBox(height: kGapM),
            ],
            _photoSection(),
            TextFormField(
              controller: _notes,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
              validator: (v) => v == null || v.isEmpty ? null : validateFreeText(v),
            ),
            const SizedBox(height: kGapL),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fieldFor(FieldSpec spec) {
    if (spec.kind == FieldKind.date) {
      return _DateTile(
        label: '${spec.label}${spec.required ? '' : ' (opsional)'}',
        value: _dates[spec.key],
        onPick: () async {
          final d = await _pickDate(_dates[spec.key]);
          if (d != null) setState(() => _dates[spec.key] = d);
        },
        onClear: _dates[spec.key] != null ? () => setState(() => _dates[spec.key] = null) : null,
      );
    }
    if (spec.kind == FieldKind.choice) {
      final ctrl = _values[spec.key]!;
      final current = spec.options.contains(ctrl.text) ? ctrl.text : null;
      return DropdownButtonFormField<String>(
        initialValue: current,
        isExpanded: true,
        decoration: InputDecoration(labelText: spec.label),
        items: [
          for (final o in spec.options) DropdownMenuItem(value: o, child: Text(o)),
        ],
        onChanged: (v) => ctrl.text = v ?? '',
        validator: (v) => (spec.required && (v == null || v.isEmpty)) ? 'Wajib dipilih' : null,
      );
    }
    final last4 = spec.kind == FieldKind.last4;
    return TextFormField(
      controller: _values[spec.key],
      keyboardType: last4 ? TextInputType.number : TextInputType.text,
      inputFormatters: last4
          ? [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)]
          : null,
      autocorrect: !spec.sensitive,
      enableSuggestions: !spec.sensitive,
      decoration: InputDecoration(
        labelText: spec.label + (spec.required ? '' : ' (opsional)'),
      ),
      validator: (v) => validateField(spec, v ?? ''),
    );
  }

  List<Widget> _customEditor() {
    return [
      Text('Field', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: kGapS),
      for (var i = 0; i < _custom.length; i++) ...[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(kGapM),
            child: Column(
              children: [
                TextFormField(
                  controller: _custom[i].label,
                  decoration: const InputDecoration(labelText: 'Label'),
                ),
                const SizedBox(height: kGapS),
                TextFormField(
                  controller: _custom[i].value,
                  decoration: const InputDecoration(labelText: 'Nilai'),
                  validator: (v) => v == null || v.isEmpty ? null : validateFreeText(v),
                ),
                Row(
                  children: [
                    Expanded(
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Sensitif (tersamar)'),
                        value: _custom[i].sensitive,
                        onChanged: (v) => setState(() => _custom[i].sensitive = v),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Hapus field',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => setState(() => _custom.removeAt(i).dispose()),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: kGapS),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Tambah field'),
          onPressed: () => setState(() => _custom.add(_CustomRow())),
        ),
      ),
      const SizedBox(height: kGapM),
    ];
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({required this.label, required this.value, required this.onPick, this.onClear});

  final String label;
  final DateTime? value;
  final VoidCallback onPick;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(kRadiusSmall),
      onTap: onPick,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: onClear == null
              ? const Icon(Icons.calendar_today_outlined)
              : IconButton(icon: const Icon(Icons.clear), tooltip: 'Kosongkan', onPressed: onClear),
        ),
        child: Text(value == null ? 'Pilih tanggal' : formatDate(value!)),
      ),
    );
  }
}
