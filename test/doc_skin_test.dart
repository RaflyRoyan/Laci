import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laci/app/doc_skin.dart';
import 'package:laci/features/documents/domain/document_templates.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('master bank: tiap bank punya tampilan sendiri, di luar daftar netral', () {
    final colors = <Color>{};
    for (final b in kBanks.where((b) => b != 'Lainnya')) {
      final s = skinFor('rekening', bank: b);
      expect(s.wordmark, isNotNull, reason: b);
      colors.add(s.start);
    }
    expect(colors, hasLength(4));
    expect(skinFor('rekening', bank: 'Lainnya').wordmark, isNull);
    expect(skinFor('rekening', bank: 'BCA lama').wordmark, isNull);
    expect(skinFor('rekening').wordmark, isNull);
  });

  test('field bank di template rekening adalah pilihan dari master bank', () {
    final spec = templateByKey('rekening').fields.firstWhere((f) => f.key == 'bank');
    expect(spec.kind, FieldKind.choice);
    expect(spec.options, kBanks);
  });

  test('kontras teks terhadap kedua ujung gradasi cukup terbaca', () {
    final cases = <(String, String?)>[
      ('ktp', null),
      ('sim', null),
      ('stnk', null),
      ('paspor', null),
      ('custom', null),
      for (final b in kBanks) ('rekening', b),
    ];
    for (final (key, bank) in cases) {
      final s = skinFor(key, bank: bank);
      expect(_contrast(s.fg, s.start), greaterThanOrEqualTo(4.0), reason: '$key $bank awal');
      expect(_contrast(s.fg, s.end), greaterThanOrEqualTo(4.0), reason: '$key $bank akhir');
    }
  });
}
