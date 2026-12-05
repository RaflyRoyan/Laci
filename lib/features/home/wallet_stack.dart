import 'package:flutter/material.dart';

import '../../app/design_preview.dart' show ExpiryStatus;
import '../../app/doc_card_face.dart';
import '../../core/utils/masking.dart';
import '../documents/data/document_repository.dart';
import '../documents/domain/document_templates.dart';
import '../documents/domain/expiry.dart';

/// Tinggi strip yang terlihat dari kartu yang tertumpuk.
const double kPeekHeight = 88;

/// Kartu dokumen bertumpuk rapat seperti dompet. Ketuk kartu untuk
/// melebarkannya; ketuk kartu yang sudah lebar untuk membuka detail.
class WalletStack extends StatefulWidget {
  const WalletStack({super.key, required this.docs, required this.onOpen, this.bottomPadding = 120});

  final List<DocumentDetail> docs;
  final void Function(DocumentDetail doc) onOpen;
  final double bottomPadding;

  @override
  State<WalletStack> createState() => _WalletStackState();
}

class _WalletStackState extends State<WalletStack> {
  /// Id dokumen yang sedang lebar; null berarti kartu terakhir (paling depan).
  int? _expandedId;

  int get _openIndex {
    final i = widget.docs.indexWhere((d) => d.id == _expandedId);
    return i >= 0 ? i : widget.docs.length - 1;
  }

  @override
  Widget build(BuildContext context) {
    final docs = widget.docs;
    final n = docs.length;
    final open = _openIndex;
    final reduce = MediaQuery.of(context).disableAnimations;
    final dur = reduce ? Duration.zero : const Duration(milliseconds: 340);

    double topOf(int i) => i * kPeekHeight + (i > open ? kCardHeight - kPeekHeight : 0);
    const cardH = kCardHeight;

    final total = topOf(n - 1) + cardH;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, widget.bottomPadding),
      child: SizedBox(
        height: total,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < n; i++)
              AnimatedPositioned(
                key: ValueKey(docs[i].id),
                duration: dur,
                curve: Curves.easeOutCubic,
                top: topOf(i),
                left: 0,
                right: 0,
                height: cardH,
                child: _StackItem(
                  doc: docs[i],
                  expanded: i == open,
                  onTap: () {
                    if (i == open) {
                      widget.onOpen(docs[i]);
                    } else {
                      setState(() => _expandedId = docs[i].id);
                    }
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StackItem extends StatelessWidget {
  const _StackItem({required this.doc, required this.expanded, required this.onTap});

  final DocumentDetail doc;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tpl = templateByKey(doc.templateKey);
    ExpiryStatus? status;
    String? label;
    final exp = doc.expiryDate;
    if (exp != null) {
      status = expiryStatus(exp, DateTime.now(), soonDays: tpl.reminderDays ?? 30);
      label = expiryLabel(status, exp);
    }
    final number = doc.primaryNumber;
    return Semantics(
      button: true,
      label: '${doc.title}, ${tpl.name}${label == null ? '' : ', $label'}',
      hint: expanded ? 'Ketuk dua kali untuk membuka detail' : 'Ketuk dua kali untuk melebarkan kartu',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: kCardHeight,
            maxHeight: kCardHeight,
            child: DocCardFace(
              templateKey: doc.templateKey,
              title: doc.title,
              maskedNumber: number == null ? '' : maskValue(number),
              bank: doc.bank,
              status: status,
              statusLabel: label,
              showOpenHint: expanded,
            ),
          ),
        ),
      ),
    );
  }
}
