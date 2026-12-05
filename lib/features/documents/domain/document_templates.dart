import 'package:flutter/material.dart';

enum FieldKind { text, last4, date, choice }

class FieldSpec {
  const FieldSpec(
    this.key,
    this.label, {
    this.sensitive = false,
    this.required = false,
    this.kind = FieldKind.text,
    this.allowLongDigits = false,
    this.options = const [],
  });

  final String key;
  final String label;

  /// Tersamar di UI sampai diketuk.
  final bool sensitive;
  final bool required;
  final FieldKind kind;

  /// Nomor identitas sah (NIK, nomor rekening) boleh 13 sampai 19 angka.
  final bool allowLongDigits;

  /// Pilihan untuk [FieldKind.choice].
  final List<String> options;
}

/// Master bank. Tiap bank punya tampilan kartu sendiri; "Lainnya" memakai kartu netral.
const kBanks = <String>[
  'Bank Negara Indonesia',
  'Blu Digital',
  'Bank Jawa Timur',
  'GoPay',
  'Lainnya',
];

enum ExpiryRule { none, optional, required }

class DocumentTemplate {
  const DocumentTemplate({
    required this.key,
    required this.name,
    required this.icon,
    required this.fields,
    required this.expiry,
    this.expiryLabel = 'Masa berlaku',
    this.reminderDays,
  });

  final String key;
  final String name;
  final IconData icon;
  final List<FieldSpec> fields;
  final ExpiryRule expiry;
  final String expiryLabel;

  /// Jendela "segera berakhir" dan jarak pengingat awal; null = tanpa pengingat.
  final int? reminderDays;

  bool get isCustom => key == 'custom';
}

const kTemplates = <DocumentTemplate>[
  DocumentTemplate(
    key: 'ktp',
    name: 'KTP',
    icon: Icons.badge_outlined,
    fields: [
      FieldSpec('nik', 'NIK', sensitive: true, required: true, allowLongDigits: true),
      FieldSpec('nama', 'Nama', required: true),
    ],
    expiry: ExpiryRule.none,
  ),
  DocumentTemplate(
    key: 'sim',
    name: 'SIM',
    icon: Icons.credit_card_outlined,
    fields: [
      FieldSpec('nomor_sim', 'Nomor SIM', sensitive: true, required: true),
      FieldSpec('golongan', 'Golongan'),
      FieldSpec('nama', 'Nama', required: true),
    ],
    expiry: ExpiryRule.required,
    expiryLabel: 'Tanggal habis SIM',
    reminderDays: 30,
  ),
  DocumentTemplate(
    key: 'rekening',
    name: 'Rekening',
    icon: Icons.account_balance_outlined,
    fields: [
      FieldSpec('bank', 'Bank', required: true, kind: FieldKind.choice, options: kBanks),
      FieldSpec('nomor_rekening', 'Nomor rekening', sensitive: true, required: true, allowLongDigits: true),
      FieldSpec('nama_pemilik', 'Nama pemilik', required: true),
      FieldSpec('kartu_4_digit', '4 digit terakhir kartu', kind: FieldKind.last4),
    ],
    expiry: ExpiryRule.optional,
    expiryLabel: 'Kedaluwarsa kartu',
    reminderDays: 30,
  ),
  DocumentTemplate(
    key: 'stnk',
    name: 'STNK',
    icon: Icons.directions_car_outlined,
    fields: [
      FieldSpec('nomor_polisi', 'Nomor polisi', sensitive: true, required: true),
      FieldSpec('nomor_rangka', 'Nomor rangka', sensitive: true),
      FieldSpec('merek_tipe', 'Merek dan tipe'),
      FieldSpec('stnk_5_tahun', 'Tanggal STNK 5 tahunan', kind: FieldKind.date),
    ],
    expiry: ExpiryRule.required,
    expiryLabel: 'Pajak tahunan berikutnya',
    reminderDays: 30,
  ),
  DocumentTemplate(
    key: 'paspor',
    name: 'Paspor',
    icon: Icons.flight_outlined,
    fields: [
      FieldSpec('nomor_paspor', 'Nomor paspor', sensitive: true, required: true),
      FieldSpec('nama', 'Nama', required: true),
    ],
    expiry: ExpiryRule.required,
    expiryLabel: 'Tanggal habis paspor',
    reminderDays: 180,
  ),
  DocumentTemplate(
    key: 'custom',
    name: 'Kustom',
    icon: Icons.description_outlined,
    fields: [],
    expiry: ExpiryRule.optional,
    reminderDays: 30,
  ),
];

DocumentTemplate templateByKey(String key) =>
    kTemplates.firstWhere((t) => t.key == key, orElse: () => kTemplates.last);
