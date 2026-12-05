import 'package:flutter/material.dart';

import 'theme.dart';

/// Lambang Laci: panel laci kuningan dengan lubang kunci, dan dua laci
/// bertumpuk di bawahnya. Digambar dalam kotak 1x1 lalu diskalakan.
class LaciMarkPainter extends CustomPainter {
  const LaciMarkPainter({this.scale = 1.0});

  /// Skala mark terhadap kotak (untuk zona aman ikon adaptif).
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.save();
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);
    canvas.translate(s * (1 - scale) / 2, s * (1 - scale) / 2);
    canvas.scale(s * scale);

    RRect r(double l, double t, double rr, double b, double rad) =>
        RRect.fromLTRBR(l, t, rr, b, Radius.circular(rad));

    final brass = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF0D58E), Color(0xFFC8A35A), Color(0xFFA67F2F)],
      ).createShader(const Rect.fromLTWH(0, 0, 1, 1));

    // Laci bertumpuk di belakang (lebih kecil dan pudar).
    canvas.drawRRect(
      r(0.30, 0.19, 0.70, 0.27, 0.035),
      Paint()..color = kBrass.withValues(alpha: 0.38),
    );
    canvas.drawRRect(
      r(0.25, 0.28, 0.75, 0.36, 0.04),
      Paint()..color = kBrass.withValues(alpha: 0.65),
    );
    // Panel utama.
    canvas.drawRRect(r(0.18, 0.39, 0.82, 0.81, 0.09), brass);
    // Kilau tepi atas.
    canvas.drawRRect(
      r(0.25, 0.41, 0.75, 0.428, 0.009),
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );
    // Lubang kunci.
    final hole = Paint()..color = kInk;
    canvas.drawCircle(const Offset(0.5, 0.55), 0.055, hole);
    final slot = Path()
      ..moveTo(0.472, 0.575)
      ..lineTo(0.528, 0.575)
      ..lineTo(0.546, 0.69)
      ..lineTo(0.454, 0.69)
      ..close();
    canvas.drawPath(slot, hole);
    canvas.restore();
  }

  @override
  bool shouldRepaint(LaciMarkPainter old) => old.scale != scale;
}

/// Mark di atas latar tinta membulat.
class LaciMark extends StatelessWidget {
  const LaciMark({super.key, this.size = 72, this.background = true});
  final double size;
  final bool background;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: background
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(size * 0.26),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF2E3C60), kInk],
                ),
                boxShadow: [
                  BoxShadow(
                    color: kInk.withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              )
            : null,
        child: CustomPaint(painter: LaciMarkPainter(scale: background ? 0.9 : 1)),
      ),
    );
  }
}
