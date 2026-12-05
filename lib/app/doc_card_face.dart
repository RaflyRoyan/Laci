import 'package:flutter/material.dart';

import '../features/documents/domain/document_templates.dart';
import 'design_preview.dart' show ExpiryStatus;
import 'doc_skin.dart';
import 'theme.dart';

const double kCardHeight = 196;

/// Wajah kartu dokumen. Strip atas (sekitar 88 px) memuat ikon, judul, jenis,
/// dan status; sisanya memuat chip, nomor tersamar, dan masa berlaku. Kartu
/// yang tertumpuk tetap terbaca dari strip atasnya.
class DocCardFace extends StatelessWidget {
  const DocCardFace({
    super.key,
    required this.templateKey,
    required this.title,
    required this.maskedNumber,
    this.bank,
    this.status,
    this.statusLabel,
    this.showOpenHint = false,
  });

  final String templateKey;
  final String title;
  final String maskedNumber;

  /// Hanya untuk rekening; menentukan tampilan bank.
  final String? bank;
  final ExpiryStatus? status;
  final String? statusLabel;
  final bool showOpenHint;

  @override
  Widget build(BuildContext context) {
    // Teks sistem besar tidak boleh merusak kartu berukuran tetap.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: _face(context, skinFor(templateKey, bank: bank)),
    );
  }

  Widget _face(BuildContext context, DocSkin skin) {
    final tpl = templateByKey(templateKey);
    final t = Theme.of(context).textTheme;
    final darkText = skin.fg.computeLuminance() < 0.4;
    return Container(
      height: kCardHeight,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kRadiusCard),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [skin.start, skin.end],
        ),
        boxShadow: [
          BoxShadow(
            color: skin.end.withValues(alpha: 0.5),
            blurRadius: 18,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(kRadiusCard),
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: SkinPainter(skin))),
            // Kilau tipis di tepi atas.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: Container(height: 1, color: Colors.white.withValues(alpha: 0.35)),
            ),
            if (skin.chip) const Positioned(left: 20, top: 86, child: GoldChip()),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: skin.fg.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ExcludeSemantics(child: Icon(tpl.icon, color: skin.fg)),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.titleMedium?.copyWith(
                                color: skin.fg,
                                fontWeight: FontWeight.w700,
                                fontSize: 18,
                              ),
                            ),
                            Text(
                              skin.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.bodySmall?.copyWith(color: skin.fgMuted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (skin.wordmark != null)
                            Text(
                              skin.wordmark!,
                              style: (skin.wordmarkStyle ?? const TextStyle()).copyWith(
                                color: skin.fg,
                                height: 1.1,
                              ),
                            ),
                          if (status != null) ...[
                            const SizedBox(height: 6),
                            _StatusPill(status!, skin: skin, darkText: darkText),
                          ],
                        ],
                      ),
                    ],
                  ),
                  const Spacer(),
                  if (maskedNumber.isNotEmpty)
                    Text(
                      maskedNumber,
                      style: kNumberStyle.copyWith(
                        color: skin.fg,
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 2.2,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (statusLabel != null)
                        Expanded(
                          child: Text(
                            statusLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyMedium?.copyWith(color: skin.fg),
                          ),
                        )
                      else
                        const Spacer(),
                      if (showOpenHint)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Buka',
                              style: TextStyle(color: skin.fg, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.arrow_forward_rounded, size: 18, color: skin.fg),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Status berupa titik berwarna plus kata, supaya tidak hanya mengandalkan warna.
class _StatusPill extends StatelessWidget {
  const _StatusPill(this.status, {required this.skin, required this.darkText});
  final ExpiryStatus status;
  final DocSkin skin;
  final bool darkText;

  @override
  Widget build(BuildContext context) {
    final (color, word) = switch (status) {
      ExpiryStatus.safe => (darkText ? const Color(0xFF0E7A45) : const Color(0xFF7BE0A8), 'Aman'),
      ExpiryStatus.soon => (darkText ? const Color(0xFFB36B00) : const Color(0xFFFFD166), 'Segera'),
      ExpiryStatus.overdue => (darkText ? const Color(0xFFB3261E) : const Color(0xFFFF8A80), 'Lewat'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: darkText
            ? Colors.white.withValues(alpha: 0.6)
            : Colors.black.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            word,
            style: TextStyle(color: skin.fg, fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
