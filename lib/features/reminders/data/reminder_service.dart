import '../../../core/database/app_database.dart';
import '../../documents/domain/document_templates.dart';
import '../domain/reminder_plan.dart';
import 'reminder_notifier.dart';

/// Menyelaraskan tabel Reminders dan notifikasi terjadwal dengan dokumen.
/// Dipanggil tiap dokumen berubah dan saat aplikasi dibuka.
class ReminderService {
  ReminderService(this._db, this._notifier, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final ReminderNotifier _notifier;
  final DateTime Function() _clock;
  Future<int> _tail = Future.value(0);

  /// Jalankan berurutan supaya dua perubahan beruntun tidak saling menimpa.
  Future<int> sync() {
    final next = _tail.then((_) => _sync(), onError: (_) => _sync());
    _tail = next.then((v) => v, onError: (_) => 0);
    return next;
  }

  Future<int> _sync() async {
    final now = _clock();
    final docs = await (_db.select(_db.documents)..where((d) => d.expiryDate.isNotNull())).get();
    final types = {
      for (final t in await _db.select(_db.documentTypes).get()) t.id: t.templateKey,
    };

    final plan = <({int docId, PlannedReminder r})>[];
    for (final d in docs) {
      final lead = templateByKey(types[d.typeId] ?? 'custom').reminderDays ?? 30;
      for (final r in planReminders(expiry: d.expiryDate!, leadDays: lead, now: now)) {
        plan.add((docId: d.id, r: r));
      }
    }

    // Kosongkan dulu: juga membersihkan pengingat dokumen yang sudah dihapus.
    await _notifier.cancelAll();
    await _db.transaction(() async {
      await _db.delete(_db.reminders).go();
      for (final p in plan) {
        await _db.into(_db.reminders).insert(
          RemindersCompanion.insert(
            documentId: p.docId,
            remindOn: p.r.remindOn,
            offsetDays: p.r.offsetDays,
            notificationId: notificationIdFor(p.docId, p.r.index),
          ),
        );
      }
    });

    if (plan.isEmpty) return 0;
    if (!await _notifier.ensurePermission()) return 0;
    for (final p in plan) {
      await _notifier.schedule(
        id: notificationIdFor(p.docId, p.r.index),
        when: p.r.remindOn,
        title: kReminderTitle,
        body: reminderBody(p.r.offsetDays),
      );
    }
    return plan.length;
  }
}
