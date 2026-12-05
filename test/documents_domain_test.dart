import 'package:flutter_test/flutter_test.dart';
import 'package:laci/app/design_preview.dart' show ExpiryStatus;
import 'package:laci/core/utils/date_helper.dart';
import 'package:laci/core/utils/masking.dart';
import 'package:laci/features/documents/domain/document_templates.dart';
import 'package:laci/features/documents/domain/expiry.dart';
import 'package:laci/features/documents/domain/validators.dart';

void main() {
  group('maskValue', () {
    test('menyamarkan semua kecuali 4 digit terakhir', () {
      expect(maskValue('1234567890'), '•••• 7890');
    });
    test('nilai pendek disamarkan penuh, kosong tetap kosong', () {
      expect(maskValue('1234'), '••••');
      expect(maskValue(''), '');
    });
  });

  group('deteksi nomor kartu', () {
    test('nomor kartu uji lolos Luhn terdeteksi, dengan spasi atau tanda hubung', () {
      expect(containsCardNumber('4111111111111111'), isTrue);
      expect(containsCardNumber('4111 1111 1111 1111'), isTrue);
      expect(containsCardNumber('4111-1111-1111-1111'), isTrue);
      expect(containsCardNumber('kartu saya 5500005555555559 ya'), isTrue);
    });
    test('angka panjang yang bukan nomor kartu tidak ditolak', () {
      expect(containsCardNumber('1234567890123456'), isFalse); // gagal Luhn
      expect(containsCardNumber('081234567890'), isFalse); // 12 angka
      expect(containsCardNumber('NIK tidak di sini'), isFalse);
    });
  });

  group('validateField', () {
    const nik = FieldSpec('nik', 'NIK', sensitive: true, required: true, allowLongDigits: true);
    const nama = FieldSpec('nama', 'Nama', required: true);
    const last4 = FieldSpec('k', '4 digit', kind: FieldKind.last4);

    test('wajib diisi', () {
      expect(validateField(nama, ''), 'Wajib diisi');
      expect(validateField(nama, 'Budi'), isNull);
    });
    test('4 digit terakhir hanya menerima tepat 4 angka', () {
      expect(validateField(last4, ''), isNull);
      expect(validateField(last4, '4821'), isNull);
      expect(validateField(last4, '482'), isNotNull);
      expect(validateField(last4, '48211'), isNotNull);
      expect(validateField(last4, 'abcd'), isNotNull);
    });
    test('nomor kartu ditolak di field biasa, diizinkan di field nomor identitas', () {
      expect(validateField(nama, '4111111111111111'), kCardNumberMessage);
      expect(validateField(nik, '4111111111111111'), isNull);
    });
  });

  test('label mencurigakan terdeteksi', () {
    expect(isSuspiciousLabel('PIN ATM'), isTrue);
    expect(isSuspiciousLabel('cvv kartu'), isTrue);
    expect(isSuspiciousLabel('Password m-banking'), isTrue);
    expect(isSuspiciousLabel('Kode OTP'), isTrue);
    expect(isSuspiciousLabel('Nomor BPJS'), isFalse);
    expect(isSuspiciousLabel('Spinach'), isFalse);
  });

  group('expiryStatus', () {
    final now = DateTime(2026, 12, 4, 15);
    test('lewat, segera, aman', () {
      expect(expiryStatus(DateTime(2026, 12, 3), now, soonDays: 30), ExpiryStatus.overdue);
      expect(expiryStatus(DateTime(2026, 12, 4), now, soonDays: 30), ExpiryStatus.soon);
      expect(expiryStatus(DateTime(2027, 1, 3), now, soonDays: 30), ExpiryStatus.soon);
      expect(expiryStatus(DateTime(2027, 1, 4), now, soonDays: 30), ExpiryStatus.safe);
    });
  });

  test('format tanggal dan ISO bolak-balik', () {
    expect(formatDate(DateTime(2027, 1, 12)), '12 Jan 2027');
    expect(toIsoDate(DateTime(2027, 1, 2)), '2027-01-02');
    expect(tryParseIsoDate('2027-01-02'), DateTime(2027, 1, 2));
    expect(tryParseIsoDate('bukan'), isNull);
  });

  test('template: kunci unik, tidak ada template tanpa field selain kustom', () {
    final keys = kTemplates.map((t) => t.key).toSet();
    expect(keys.length, kTemplates.length);
    for (final t in kTemplates.where((t) => !t.isCustom)) {
      expect(t.fields, isNotEmpty, reason: t.key);
    }
    expect(templateByKey('tidak-ada').isCustom, isTrue);
  });
}
