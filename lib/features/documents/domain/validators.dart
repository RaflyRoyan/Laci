import 'document_templates.dart';

/// Lolos uji Luhn (semua nomor kartu bank sah lolos).
bool passesLuhn(String digits) {
  var sum = 0;
  var alt = false;
  for (var i = digits.length - 1; i >= 0; i--) {
    var n = digits.codeUnitAt(i) - 48;
    if (alt) {
      n *= 2;
      if (n > 9) n -= 9;
    }
    sum += n;
    alt = !alt;
  }
  return sum % 10 == 0;
}

/// Ada deretan 13 sampai 19 angka (spasi dan tanda hubung diabaikan) yang
/// lolos uji Luhn, yaitu pola nomor kartu debit atau kredit lengkap.
bool containsCardNumber(String value) {
  final stripped = value.replaceAll(RegExp(r'[\s-]'), '');
  for (final m in RegExp(r'\d+').allMatches(stripped)) {
    final run = m[0]!;
    if (run.length >= 13 && run.length <= 19 && passesLuhn(run)) return true;
  }
  return false;
}

const kCardNumberMessage =
    'Nomor kartu lengkap tidak boleh disimpan. Simpan 4 digit terakhir saja.';

/// Label kustom yang menyiratkan data rahasia yang tidak boleh disimpan.
bool isSuspiciousLabel(String label) => RegExp(
  r'\b(pin|cvv|cvc|otp|password|kata sandi|sandi)\b',
  caseSensitive: false,
).hasMatch(label);

/// Pesan error untuk nilai field template; null bila valid.
String? validateField(FieldSpec spec, String value) {
  final v = value.trim();
  if (v.isEmpty) return spec.required ? 'Wajib diisi' : null;
  switch (spec.kind) {
    case FieldKind.last4:
      return RegExp(r'^\d{4}$').hasMatch(v) ? null : 'Isi tepat 4 angka';
    case FieldKind.date:
    case FieldKind.choice:
      return null;
    case FieldKind.text:
      if (!spec.allowLongDigits && containsCardNumber(v)) return kCardNumberMessage;
      return null;
  }
}

/// Untuk field bebas (kustom dan catatan).
String? validateFreeText(String value) =>
    containsCardNumber(value) ? kCardNumberMessage : null;
