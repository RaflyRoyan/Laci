// Membuat PNG logo: jalankan `flutter test tool/gen_brand_test.dart`.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laci/app/laci_mark.dart';
import 'package:laci/app/theme.dart';

Future<void> _png(String path, int px, void Function(Canvas, Size) draw) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  draw(canvas, Size(px.toDouble(), px.toDouble()));
  final img = await rec.endRecording().toImage(px, px);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  test('buat logo', () async {
    Directory('assets/brand').createSync(recursive: true);
    // Ikon penuh (legacy): latar tinta, sudut membulat.
    await _png('assets/brand/icon.png', 1024, (c, s) {
      final rr = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(s.width * 0.22));
      c.drawRRect(
        rr,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2E3C60), kInk],
          ).createShader(Offset.zero & s),
      );
      const LaciMarkPainter(scale: 0.92).paint(c, s);
    });
    // Latar ikon adaptif.
    await _png('assets/brand/icon_bg.png', 1024, (c, s) {
      c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2E3C60), kInk],
          ).createShader(Offset.zero & s),
      );
    });
    // Depan ikon adaptif: transparan, mark di zona aman (sekitar 60%).
    await _png('assets/brand/icon_fg.png', 1024, (c, s) {
      const LaciMarkPainter(scale: 0.62).paint(c, s);
    });
    // Mark untuk splash: transparan.
    await _png('assets/brand/splash_mark.png', 1024, (c, s) {
      const LaciMarkPainter(scale: 0.8).paint(c, s);
    });
    expect(File('assets/brand/icon.png').existsSync(), isTrue);
  });
}
