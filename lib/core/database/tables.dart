import 'package:drift/drift.dart';

/// Skema mengikuti artifact Fase 2. Tidak ada kolom untuk PIN ATM, CVV,
/// password, OTP, atau nomor kartu lengkap.

class DocumentTypes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get templateKey => text()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Documents extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get typeId => integer().references(DocumentTypes, #id)();
  TextColumn get title => text()();
  DateTimeColumn get expiryDate => dateTime().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

class DocumentFields extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get documentId =>
      integer().references(Documents, #id, onDelete: KeyAction.cascade)();
  TextColumn get fieldKey => text()();
  TextColumn get label => text()();
  TextColumn get value => text()();
  BoolColumn get isSensitive => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

class Attachments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get documentId =>
      integer().references(Documents, #id, onDelete: KeyAction.cascade)();

  /// Nama file terenkripsi di folder privat aplikasi, bukan path galeri.
  TextColumn get fileName => text()();
  TextColumn get mimeType => text()();
  IntColumn get sizeBytes => integer()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Reminders extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get documentId =>
      integer().references(Documents, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get remindOn => dateTime()();
  IntColumn get offsetDays => integer()();
  IntColumn get notificationId => integer()();
  BoolColumn get isEnabled => boolean().withDefault(const Constant(true))();
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
