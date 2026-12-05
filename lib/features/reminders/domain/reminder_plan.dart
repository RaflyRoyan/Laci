/// Satu pengingat yang akan dijadwalkan untuk sebuah dokumen.
class PlannedReminder {
  const PlannedReminder({required this.index, required this.offsetDays, required this.remindOn});

  /// Urutan stabil (0..2) dipakai untuk id notifikasi.
  final int index;
  final int offsetDays;
  final DateTime remindOn;
}

/// Jam pengingat muncul (waktu lokal).
const int kReminderHour = 9;

/// Teks notifikasi sengaja generik: tidak memuat nomor, nama, atau jenis
/// dokumen karena notifikasi bisa terbaca dari layar kunci.
const String kReminderTitle = 'Laci';
const String kReminderBodySoon = 'Ada dokumen yang masa berlakunya segera berakhir.';
const String kReminderBodyToday = 'Ada dokumen yang masa berlakunya berakhir hari ini.';

String reminderBody(int offsetDays) => offsetDays == 0 ? kReminderBodyToday : kReminderBodySoon;

/// Id notifikasi yang stabil per dokumen dan urutan pengingat.
int notificationIdFor(int documentId, int index) => documentId * 4 + index;

/// Rencana pengingat: [leadDays] hari sebelum, 7 hari sebelum, dan hari H.
/// Hanya yang waktunya masih di masa depan.
List<PlannedReminder> planReminders({
  required DateTime expiry,
  required int leadDays,
  required DateTime now,
}) {
  final offsets = <int>{leadDays, 7, 0}.toList()..sort((a, b) => b.compareTo(a));
  final result = <PlannedReminder>[];
  for (var i = 0; i < offsets.length; i++) {
    final when = DateTime(expiry.year, expiry.month, expiry.day - offsets[i], kReminderHour);
    if (when.isAfter(now)) {
      result.add(PlannedReminder(index: i, offsetDays: offsets[i], remindOn: when));
    }
  }
  return result;
}
