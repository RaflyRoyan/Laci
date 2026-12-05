import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/doc_skin.dart';
import '../../../app/theme.dart';
import '../domain/document_templates.dart';

class TemplatePickerScreen extends StatelessWidget {
  const TemplatePickerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Pilih jenis dokumen')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Text(
              'Warna kartu mengikuti jenis dokumennya.',
              style: t.bodyMedium,
            ),
          ),
          for (final tpl in kTemplates)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _TemplateTile(tpl: tpl),
            ),
        ],
      ),
    );
  }
}

class _TemplateTile extends StatelessWidget {
  const _TemplateTile({required this.tpl});
  final DocumentTemplate tpl;

  @override
  Widget build(BuildContext context) {
    final skin = skinFor(tpl.key);
    return Semantics(
      button: true,
      label: tpl.name,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(kRadiusCard),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [skin.start, skin.end],
            ),
            boxShadow: [
              BoxShadow(
                color: skin.end.withValues(alpha: 0.35),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(kRadiusCard),
            onTap: () => context.pushReplacement('/document/new/${tpl.key}'),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 76),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: skin.fg.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(tpl.icon, color: skin.fg),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        tpl.name,
                        style: TextStyle(
                          color: skin.fg,

                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Icon(Icons.arrow_forward_rounded, color: skin.fg),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
