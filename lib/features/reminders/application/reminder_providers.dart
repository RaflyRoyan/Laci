import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../lock/application/auth_controller.dart';
import '../data/reminder_notifier.dart';
import '../data/reminder_service.dart';

final reminderNotifierProvider = Provider<ReminderNotifier>((ref) => LocalReminderNotifier());

/// Selama terbuka, jadwal pengingat disinkronkan tiap tabel dokumen berubah
/// (termasuk sekali saat dibuka). Notifikasi yang sudah terjadwal tetap
/// jalan saat aplikasi terkunci atau ditutup.
final reminderSyncProvider = FutureProvider<void>((ref) async {
  final unlocked = ref.watch(authControllerProvider.select((s) => s.phase == AuthPhase.unlocked));
  if (!unlocked) return;
  final db = await ref.watch(databaseProvider.future);
  final service = ReminderService(db, ref.watch(reminderNotifierProvider));
  final sub = db.select(db.documents).watch().listen((_) async {
    try {
      await service.sync();
    } catch (e) {
      // Pengingat gagal tidak boleh menjatuhkan aplikasi.
      debugPrint('Sinkron pengingat gagal: $e');
    }
  });
  ref.onDispose(sub.cancel);
});
