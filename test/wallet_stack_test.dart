import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laci/features/documents/data/document_repository.dart';
import 'package:laci/features/home/wallet_stack.dart';

DocumentDetail _doc(int id, String tpl, String title, String number) => DocumentDetail(
  id: id,
  templateKey: tpl,
  title: title,
  fields: [StoredField(key: 'n', label: 'Nomor', value: number, sensitive: true)],
);

void main() {
  testWidgets('kartu bertumpuk: ketuk melebarkan, ketuk lagi membuka detail', (tester) async {
    final opened = <int>[];
    final docs = [
      _doc(1, 'ktp', 'KTP Saya', '3201234567890001'),
      _doc(2, 'sim', 'SIM A', '123456789012'),
      _doc(3, 'rekening', 'Tabungan', '9876543210'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WalletStack(docs: docs, onOpen: (d) => opened.add(d.id)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Kartu paling depan lebar; strip kartu lain terlihat.
    final topOfFirst = tester.getTopLeft(find.text('KTP Saya')).dy;
    final topOfSecond = tester.getTopLeft(find.text('SIM A')).dy;
    expect(topOfSecond - topOfFirst, kPeekHeight);

    // Ketuk strip kartu pertama: melebar, belum membuka detail.
    await tester.tap(find.text('KTP Saya'));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    final secondAfter = tester.getTopLeft(find.text('SIM A')).dy;
    expect(secondAfter - tester.getTopLeft(find.text('KTP Saya')).dy, greaterThan(kPeekHeight));

    // Ketuk lagi: buka detail.
    await tester.tap(find.text('KTP Saya'));
    await tester.pumpAndSettle();
    expect(opened, [1]);
  });
}
