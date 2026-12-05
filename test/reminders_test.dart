import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laci/core/database/app_database.dart';
import 'package:laci/features/documents/data/document_repository.dart';
import 'package:laci/features/reminders/data/reminder_notifier.dart';
import 'package:laci/features/reminders/data/reminder_service.dart';
import 'package:laci/features/reminders/domain/reminder_plan.dart';

void main() {
  group('planReminders', () {
    final now = DateTime(2026, 1, 1, 8);

    test('tiga pengingat: lead, 7 hari, hari H, jam 09:00', () {
      final plan = planReminders(expiry: DateTime(2026, 6, 30), leadDays: 30, now: now);
      expect(plan.map((p) => p.offsetDays), [30, 7, 0]);
      expect(plan[0].remindOn, DateTime(2026, 5, 31, 9));
      expect(plan[2].remindOn, DateTime(2026, 6, 30, 9));
    });

    test('yang sudah lewat dibuang, id tetap stabil', () {
      final plan = planReminders(expiry: DateTime(2026, 1, 5), leadDays: 30, now: now);
      expect(plan.map((p) => p.offsetDays), [0]);
      expect(plan.single.index, 2);
    });

    test('sudah kedaluwarsa tidak menghasilkan pengingat', () {
      expect(planReminders(expiry: DateTime(2025, 12, 1), leadDays: 30, now: now), isEmpty);
    });

    test('lead sama dengan 7 tidak ganda', () {
      final plan = planReminders(expiry: DateTime(2026, 6, 30), leadDays: 7, now: now);
      expect(plan.map((p) => p.offsetDays), [7, 0]);
    });

    test('teks notifikasi tidak memuat angka', () {
      for (final o in [180, 30, 7, 0]) {
        expect(reminderBody(o), isNot(matches(RegExp(r'\d'))));
      }
      expect(kReminderTitle, isNot(matches(RegExp(r'\d'))));
    });
  });

  group('ReminderService', () {
    late AppDatabase db;
    late DocumentRepository repo;
    late FakeReminderNotifier notifier;
    late ReminderService svc;
    final now = DateTime(2026, 1, 1, 8);

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = DocumentRepository(db);
      notifier = FakeReminderNotifier();
      svc = ReminderService(db, notifier, clock: () => now);
    });
    tearDown(() => db.close());

    Future<int> sim(DateTime? expiry) => repo.create(
      DocumentInput(templateKey: 'sim', title: 'SIM A', fields: const [], expiryDate: expiry),
    );

    test('menjadwalkan dan menyimpan baris Reminders', () async {
      final id = await sim(DateTime(2026, 6, 30));
      expect(await svc.sync(), 3);
      expect(notifier.scheduled, hasLength(3));
      final rows = await db.select(db.reminders).get();
      expect(rows, hasLength(3));
      expect(rows.every((r) => r.documentId == id), isTrue);
      expect(rows.map((r) => r.notificationId).toSet(), hasLength(3));
    });

    test('teks terjadwal tidak memuat angka atau judul dokumen', () async {
      await sim(DateTime(2026, 6, 30));
      await svc.sync();
      for (final c in notifier.scheduled) {
        expect('${c.title} ${c.body}', isNot(matches(RegExp(r'\d'))));
        expect(c.body.contains('SIM'), isFalse);
      }
    });

    test('dokumen tanpa masa berlaku tidak dijadwalkan dan izin tidak diminta', () async {
      await sim(null);
      expect(await svc.sync(), 0);
      expect(notifier.scheduled, isEmpty);
      expect(notifier.permissionAsks, 0);
    });

    test('sinkron ulang tidak menggandakan; ubah tanggal menggeser jadwal', () async {
      final id = await sim(DateTime(2026, 6, 30));
      await svc.sync();
      await svc.sync();
      expect(notifier.scheduled, hasLength(3));
      await repo.update(
        id,
        DocumentInput(
          templateKey: 'sim',
          title: 'SIM A',
          fields: const [],
          expiryDate: DateTime(2027, 6, 30),
        ),
      );
      await svc.sync();
      expect(notifier.scheduled.map((c) => c.when.year).toSet(), {2027});
      expect(await db.select(db.reminders).get(), hasLength(3));
    });

    test('hapus dokumen membatalkan jadwalnya', () async {
      final id = await sim(DateTime(2026, 6, 30));
      await svc.sync();
      await repo.delete(id);
      expect(await svc.sync(), 0);
      expect(notifier.scheduled, isEmpty);
      expect(await db.select(db.reminders).get(), isEmpty);
    });

    test('izin ditolak: baris tersimpan, tidak ada yang dijadwalkan', () async {
      notifier.permission = false;
      await sim(DateTime(2026, 6, 30));
      expect(await svc.sync(), 0);
      expect(notifier.scheduled, isEmpty);
      expect(await db.select(db.reminders).get(), hasLength(3));
    });
  });
}
