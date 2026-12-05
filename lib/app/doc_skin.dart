import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Tampilan kartu: warna, corak, dan ciri khas tiap dokumen atau bank.
/// Terinspirasi kartu aslinya di Indonesia, bukan tiruan persis, dan tidak
/// memakai logo resmi.
enum SkinPattern { waves, hologram, hatch, passport, bniArc, bluOrbs, jatimStripe, gopayRings, plain }

class DocSkin {
  const DocSkin({
    required this.start,
    required this.end,
    required this.fg,
    required this.accent,
    required this.subtitle,
    this.wordmark,
    this.wordmarkStyle,
    this.pattern = SkinPattern.plain,
    this.chip = false,
  });

  final Color start;
  final Color end;

  /// Warna teks utama di atas kartu (putih atau tinta gelap).
  final Color fg;
  final Color accent;

  /// Nama jenis di bawah judul.
  final String subtitle;
  final String? wordmark;
  final TextStyle? wordmarkStyle;
  final SkinPattern pattern;

  /// Chip emas seperti kartu fisik.
  final bool chip;

  Color get fgMuted => fg.withValues(alpha: 0.72);
}

/// [bank] hanya dipakai untuk dokumen rekening.
DocSkin skinFor(String templateKey, {String? bank}) {
  switch (templateKey) {
    case 'ktp':
      // e-KTP: gradasi biru langit, tulisan gelap, chip emas, garis gelombang.
      return const DocSkin(
        start: Color(0xFF8FD3F4),
        end: Color(0xFF4C9EE0),
        fg: Color(0xFF0B2545),
        accent: Color(0xFFD9B24C),
        subtitle: 'Kartu Tanda Penduduk',
        wordmark: 'REPUBLIK INDONESIA',
        wordmarkStyle: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.2),
        pattern: SkinPattern.waves,
        chip: true,
      );
    case 'sim':
      // SIM: biru keunguan, hologram emas bulat.
      return const DocSkin(
        start: Color(0xFFB9C8F2),
        end: Color(0xFF7F93DB),
        fg: Color(0xFF14204D),
        accent: Color(0xFFE2B94F),
        subtitle: 'Surat Izin Mengemudi',
        wordmark: 'SIM',
        wordmarkStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 1.5),
        pattern: SkinPattern.hologram,
      );
    case 'stnk':
      // STNK: kertas merah muda dengan arsir halus dan pita merah.
      return const DocSkin(
        start: Color(0xFFF6DEDA),
        end: Color(0xFFE5ADA6),
        fg: Color(0xFF4A1512),
        accent: Color(0xFFC0392B),
        subtitle: 'Surat Tanda Nomor Kendaraan',
        wordmark: 'POLRI',
        wordmarkStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 2),
        pattern: SkinPattern.hatch,
      );
    case 'paspor':
      // Paspor: hijau tua bersampul emas.
      return const DocSkin(
        start: Color(0xFF14513D),
        end: Color(0xFF082E22),
        fg: Color(0xFFE9CE86),
        accent: Color(0xFFE9CE86),
        subtitle: 'Paspor Republik Indonesia',
        wordmark: 'PASPOR',
        wordmarkStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 2.5),
        pattern: SkinPattern.passport,
      );
    case 'rekening':
      return _bankSkin(bank);
    default:
      return const DocSkin(
        start: Color(0xFF5B6579),
        end: Color(0xFF363D4C),
        fg: Colors.white,
        accent: Color(0xFFC8A35A),
        subtitle: 'Dokumen',
      );
  }
}

DocSkin _bankSkin(String? bank) {
  switch (bank) {
    case 'Bank Negara Indonesia':
      // BNI: biru tosca dengan lengkung oranye.
      return const DocSkin(
        start: Color(0xFF007C85),
        end: Color(0xFF004F57),
        fg: Colors.white,
        accent: Color(0xFFF58220),
        subtitle: 'Bank Negara Indonesia',
        wordmark: 'BNI',
        wordmarkStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, letterSpacing: 0.5),
        pattern: SkinPattern.bniArc,
        chip: true,
      );
    case 'Blu Digital':
      // blu: biru kobalt mengilap dengan bulatan cahaya.
      return const DocSkin(
        start: Color(0xFF1F63EE),
        end: Color(0xFF0B3DB5),
        fg: Colors.white,
        accent: Color(0xFFBFD6FF),
        subtitle: 'Blu Digital',
        wordmark: 'blu',
        wordmarkStyle: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5),
        pattern: SkinPattern.bluOrbs,
      );
    case 'Bank Jawa Timur':
      // Bank Jatim: biru tua dengan pita miring oranye-merah.
      return const DocSkin(
        start: Color(0xFF1F5AAE),
        end: Color(0xFF0E2C66),
        fg: Colors.white,
        accent: Color(0xFFEE5A2B),
        subtitle: 'Bank Jawa Timur',
        wordmark: 'bank jatim',
        wordmarkStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: -0.2),
        pattern: SkinPattern.jatimStripe,
        chip: true,
      );
    case 'GoPay':
      // GoPay: biru langit dengan lingkaran konsentris.
      return const DocSkin(
        start: Color(0xFF0480B0),
        end: Color(0xFF05508F),
        fg: Colors.white,
        accent: Color(0xFFFFFFFF),
        subtitle: 'GoPay',
        wordmark: 'gopay',
        wordmarkStyle: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -0.6),
        pattern: SkinPattern.gopayRings,
      );
    default:
      return const DocSkin(
        start: Color(0xFF384056),
        end: Color(0xFF181C27),
        fg: Colors.white,
        accent: Color(0xFFC8A35A),
        subtitle: 'Rekening',
        pattern: SkinPattern.plain,
        chip: true,
      );
  }
}

/// Corak latar kartu.
class SkinPainter extends CustomPainter {
  SkinPainter(this.skin);
  final DocSkin skin;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    switch (skin.pattern) {
      case SkinPattern.waves:
        final p = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: 0.35);
        for (var k = 0; k < 6; k++) {
          final path = Path()..moveTo(0, h * (0.35 + k * 0.1));
          for (var x = 0.0; x <= w; x += 4) {
            path.lineTo(x, h * (0.35 + k * 0.1) + math.sin(x / w * math.pi * 3 + k * 0.7) * 10);
          }
          canvas.drawPath(path, p);
        }
        // Lingkaran samar di kanan, pengganti burung garuda.
        canvas.drawCircle(
          Offset(w * 0.82, h * 0.52),
          h * 0.28,
          Paint()..color = Colors.white.withValues(alpha: 0.12),
        );
      case SkinPattern.hologram:
        final c = Offset(w * 0.8, h * 0.58);
        canvas.drawCircle(
          c,
          34,
          Paint()
            ..shader = SweepGradient(
              colors: [
                skin.accent,
                Colors.white,
                const Color(0xFFB39DDB),
                skin.accent,
              ],
            ).createShader(Rect.fromCircle(center: c, radius: 34))
            ..color = Colors.white,
        );
        canvas.drawCircle(
          c,
          34,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = Colors.white.withValues(alpha: 0.7),
        );
        canvas.drawRect(
          Rect.fromLTWH(0, h - 14, w, 14),
          Paint()..color = const Color(0xFFD64545).withValues(alpha: 0.85),
        );
      case SkinPattern.hatch:
        final p = Paint()
          ..strokeWidth = 1
          ..color = const Color(0xFF9C4A44).withValues(alpha: 0.16);
        for (var x = -h; x < w; x += 9) {
          canvas.drawLine(Offset(x, h), Offset(x + h, 0), p);
        }
        canvas.drawRect(Rect.fromLTWH(0, 0, w, 9), Paint()..color = skin.accent);
      case SkinPattern.passport:
        final p = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = skin.accent.withValues(alpha: 0.4);
        final c = Offset(w * 0.8, h * 0.56);
        for (final r in [22.0, 36.0, 50.0]) {
          canvas.drawCircle(c, r, p);
        }
        // Simbol e-paspor: persegi panjang dengan lingkaran.
        final rect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(w * 0.8, h * 0.56), width: 34, height: 22),
          const Radius.circular(4),
        );
        canvas.drawRRect(rect, p..strokeWidth = 1.8);
        canvas.drawCircle(Offset(w * 0.8, h * 0.56), 5, p);
      case SkinPattern.bniArc:
        final arc = Paint()..color = skin.accent;
        canvas.drawArc(
          Rect.fromCircle(center: Offset(w * 1.02, h * 1.05), radius: h * 0.62),
          math.pi,
          math.pi / 2,
          true,
          arc,
        );
        canvas.drawArc(
          Rect.fromCircle(center: Offset(w * 1.02, h * 1.05), radius: h * 0.44),
          math.pi,
          math.pi / 2,
          true,
          Paint()..color = const Color(0xFF004F57),
        );
      case SkinPattern.bluOrbs:
        canvas.drawCircle(
          Offset(w * 0.9, h * 0.1),
          h * 0.5,
          Paint()..color = Colors.white.withValues(alpha: 0.14),
        );
        canvas.drawCircle(
          Offset(w * 0.1, h * 1.0),
          h * 0.42,
          Paint()..color = Colors.white.withValues(alpha: 0.10),
        );
        canvas.drawCircle(
          Offset(w * 0.62, h * 0.72),
          h * 0.16,
          Paint()..color = Colors.white.withValues(alpha: 0.09),
        );
      case SkinPattern.jatimStripe:
        final path = Path()
          ..moveTo(w * 0.62, h)
          ..lineTo(w * 0.78, 0)
          ..lineTo(w * 0.9, 0)
          ..lineTo(w * 0.74, h)
          ..close();
        canvas.drawPath(path, Paint()..color = skin.accent);
        final thin = Path()
          ..moveTo(w * 0.92, h)
          ..lineTo(w * 1.0, 0)
          ..lineTo(w * 1.03, 0)
          ..lineTo(w * 0.95, h)
          ..close();
        canvas.drawPath(thin, Paint()..color = skin.accent.withValues(alpha: 0.6));
      case SkinPattern.gopayRings:
        final p = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 18
          ..color = Colors.white.withValues(alpha: 0.10);
        final c = Offset(w * 0.95, h * 0.95);
        for (final r in [50.0, 92.0, 134.0]) {
          canvas.drawCircle(c, r, p);
        }
      case SkinPattern.plain:
        break;
    }
  }

  @override
  bool shouldRepaint(SkinPainter old) => old.skin != skin;
}

/// Chip emas kecil.
class GoldChip extends StatelessWidget {
  const GoldChip({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 30,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF1D98A), Color(0xFFB88A2E)],
        ),
        border: Border.all(color: const Color(0x33000000)),
      ),
      child: CustomPaint(painter: _ChipLines()),
    );
  }
}

class _ChipLines extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0x55000000);
    canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), p);
    canvas.drawLine(Offset(size.width / 3, 0), Offset(size.width / 3, size.height), p);
    canvas.drawLine(Offset(size.width * 2 / 3, 0), Offset(size.width * 2 / 3, size.height), p);
  }

  @override
  bool shouldRepaint(_ChipLines old) => false;
}
