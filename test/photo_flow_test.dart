import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
import 'package:laci/features/documents/application/documents_providers.dart';
import 'package:laci/features/documents/data/photo_picker.dart';
import 'package:laci/features/lock/application/auth_controller.dart';

// PNG 1x1 yang valid.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _FakePicker implements PhotoPicker {
  int calls = 0;
  @override
  Future<PickedPhoto?> pick(PhotoSource source) async {
    calls++;
    return PickedPhoto(Uint8List.fromList(_png), 'image/png');
  }
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 25; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('foto: tambah di form, tersimpan terenkripsi, tampil di detail, hilang saat dokumen dihapus', (tester) async {
    final store = MemorySecretStore();
    final tmp = Directory.systemTemp.createTempSync('laci_photo');
    final picker = _FakePicker();
    addTearDown(() => tmp.deleteSync(recursive: true));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secretStoreProvider.overrideWithValue(store),
          reminderNotifierProvider.overrideWithValue(FakeReminderNotifier()),
          biometricVaultProvider.overrideWithValue(FakeBiometricVault(available: false)),
          authServiceProvider.overrideWith(
            (ref) => AuthService(
              KeyManager(store, argonMemoryKib: 64, argonIterations: 1),
              PinThrottle(store),
              ref.watch(biometricVaultProvider),
            ),
          ),
          databaseProvider.overrideWith((ref) {
            final db = AppDatabase(NativeDatabase.memory());
            ref.onDispose(db.close);
            return db;
          }),
          attachmentsDirProvider.overrideWith((ref) async => Directory('${tmp.path}/att')),
          photoPickerProvider.overrideWithValue(picker),
        ],
        child: const LaciApp(),
      ),
    );
    await settle(tester);

    // Setup cepat
    final f = find.byType(TextField);
    await tester.enterText(f.at(0), '482913');
    await tester.enterText(f.at(1), '482913');
    await tester.tap(find.text('Lanjut'));
    await settle(tester);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Selesai'));
    await settle(tester);

    // Tambah KTP + foto lewat Kamera
    await tester.tap(find.text('Tambah dokumen'));
    await settle(tester);
    await tester.tap(find.text('KTP'));
    await settle(tester);
    final form = find.byType(TextFormField);
    await tester.enterText(form.at(1), '3173012345678901');
    await tester.enterText(form.at(2), 'Budi');
    await tester.scrollUntilVisible(find.text('Kamera'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Kamera'));
    await settle(tester);
    expect(picker.calls, 1);
    await tester.scrollUntilVisible(find.text('Simpan'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Simpan'));
    await settle(tester);

    // File terenkripsi ada di disk, dan tidak berupa PNG polos
    final files = Directory('${tmp.path}/att').listSync().whereType<File>().toList();
    expect(files, hasLength(1));
    final raw = files.single.readAsBytesSync();
    expect(raw.sublist(0, 5), 'LACI1'.codeUnits);
    expect(raw.length, greaterThan(_png.length));
    expect(String.fromCharCodes(raw).contains('PNG'), isFalse);

    // Detail menampilkan bagian foto
    await tester.tap(find.text('•••• 8901'));
    await settle(tester);
    expect(find.text('Foto dokumen'), findsOneWidget);
    expect(find.byType(Image), findsWidgets);

    // Hapus dokumen: file ikut hilang
    await tester.tap(find.byTooltip('Hapus'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await settle(tester);
    expect(Directory('${tmp.path}/att').listSync().whereType<File>(), isEmpty);
    expect(find.text('Laci masih kosong'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });
}
