import '../../../app/design_preview.dart' show ExpiryStatus;
import '../../../core/utils/date_helper.dart';

/// Status masa berlaku terhadap hari ini. [soonDays] = jendela "segera".
ExpiryStatus expiryStatus(DateTime expiry, DateTime now, {required int soonDays}) {
  final today = dateOnly(now);
  final exp = dateOnly(expiry);
  if (exp.isBefore(today)) return ExpiryStatus.overdue;
  if (exp.difference(today).inDays <= soonDays) return ExpiryStatus.soon;
  return ExpiryStatus.safe;
}

String expiryLabel(ExpiryStatus s, DateTime expiry) => switch (s) {
  ExpiryStatus.overdue => 'Lewat ${formatDate(expiry)}',
  ExpiryStatus.soon => 'Segera ${formatDate(expiry)}',
  ExpiryStatus.safe => 'Sampai ${formatDate(expiry)}',
};
