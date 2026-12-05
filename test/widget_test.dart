import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laci/features/reminders/application/reminder_providers.dart';
import 'package:laci/features/reminders/data/reminder_notifier.dart';
import 'package:laci/app/app.dart';
import 'package:laci/core/database/app_database.dart';
import 'package:laci/core/security/auth_service.dart';
import 'package:laci/core/security/biometric_vault.dart';
import 'package:laci/core/security/key_manager.dart';
import 'package:laci/core/security/pin_throttle.dart';
import 'package:laci/core/security/secret_store.dart';
import 'package:laci/features/lock/application/auth_controller.dart';

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 25; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('alur: buat PIN, recovery key, beranda, kunci, buka lagi', (tester) async {
    final store = MemorySecretStore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secretStoreProvider.overrideWithValue(store),
          reminderNotifierProvider.overrideWithValue(FakeReminderNotifier()),
          databaseProvider.overrideWith((ref) {
            final db = AppDatabase(NativeDatabase.memory());
            ref.onDispose(db.close);
            return db;
          }),
          biometricVaultProvider.overrideWithValue(FakeBiometricVault(available: false)),
          authServiceProvider.overrideWith(
            (ref) => AuthService(
              KeyManager(store, argonMemoryKib: 64, argonIterations: 1),
              PinThrottle(store),
              ref.watch(biometricVaultProvider),
            ),
          ),
        ],
        child: const LaciApp(),
      ),
    );
    await settle(tester);

    // Setup PIN
    expect(find.text('Buat PIN'), findsWidgets);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '482913');
    await tester.enterText(fields.at(1), '482913');
    await tester.tap(find.text('Lanjut'));
    await settle(tester);

    // Recovery key tampil, tombol Selesai nonaktif sampai dicentang
    expect(find.text('Recovery key'), findsWidgets);
    final finish = find.widgetWithText(FilledButton, 'Selesai');
    expect(tester.widget<FilledButton>(finish).onPressed, isNull);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(finish);
    await settle(tester);

    // Beranda kosong, lalu tambah KTP lewat template
    expect(find.text('Laci masih kosong'), findsOneWidget);
    await tester.tap(find.text('Tambah dokumen'));
    await settle(tester);
    await tester.tap(find.text('KTP'));
    await settle(tester);
    final form = find.byType(TextFormField);
    // Judul, NIK, Nama, Catatan
    await tester.enterText(form.at(1), '3173012345678901');
    await tester.enterText(form.at(2), 'Budi');
    await tester.tap(find.text('Simpan'));
    await settle(tester);
    expect(find.text('•••• 8901'), findsOneWidget);

    // Kunci manual lalu buka dengan PIN salah dan benar
    await tester.tap(find.byTooltip('Kunci sekarang'));
    await settle(tester);
    expect(find.text('Masukkan PIN'), findsWidgets);

    await tester.enterText(find.byType(TextField), '000001');
    await tester.tap(find.text('Buka'));
    await settle(tester);
    expect(find.text('PIN salah'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '482913');
    await tester.tap(find.text('Buka'));
    await settle(tester);
    expect(find.text('•••• 8901'), findsOneWidget);

    // Lepas pohon widget agar timer stream drift selesai.
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });
}
